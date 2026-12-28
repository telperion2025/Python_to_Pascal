unit MockSpec;

{ MockSpec - mocks after a specification: create_autospec and the spec
  argument of unittest.mock of CPython 3.12 (Lib/unittest/mock.py).

  Copyright (C) 2007-2012 Michael Foord & the mock team and the Python
  Software Foundation (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  The specification is one of two things:

  - An object of the unit PyObjects, so a class, a function or a module of
    Python source:

      M := PyObjects.PyLoadModule('shop', 'shop.py', Source);
      Order := MockSpec.CreateAutospec(PyObjects.PyGetAttr(M, 'Order'));

    The mock has the attributes of the class, its methods check their
    arguments, and what a call of it returns is the mock of an instance.

  - The type information of a Pascal interface that was declared under
    $M+:

      Gateway := MockSpec.MockInterface(TypeInfo(IGateway));

    The mock has a mock for each method, which checks the number and the
    names of the arguments. This is an addition for Pascal.

  Adaptations:
  - Attributes of the specification that are no functions become mocks when
    they are asked for, as in Python. The objects of the unit PyObjects
    must live until then: PyObjectsReset ends them.
  - create_autospec of a function gives a function in Python, with the mock
    in its attribute mock. Here it gives the mock.
  - dir() of an object is made of the attributes that the unit PyObjects
    knows, so a few of the built-in classes are missing there.
  - An async function needs the unit UnitTestAsync in the program. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, TypInfo, PyTypes, PyErrors, PyObjects, Inspect, Mock;

{ create_autospec(Spec). Instance: Spec is a class, and the mock stands for
  an object of it. The caller frees the mock. }
function CreateAutospec(Spec: TPyObj; SpecSet: Boolean = False;
  Instance: Boolean = False; const Name: string = ''): TMock;

{ MockClass(spec=Spec): the names of Spec without checked calls. The
  assertions compare by the parameters of Spec. }
function MockWithSpec(Spec: TPyObj; MockClass: TMockClass;
  SpecSet: Boolean = False; const Name: string = ''): TMock;

{ inspect.signature(Func); False if it has none }
function SpecSignature(Func: TPyObj; out Sig: TMockSignature): Boolean;

{ dir(Obj) }
function SpecNames(Obj: TPyObj): TStringArray;

{ A mock with the methods of a Pascal interface and of its ancestors }
function MockInterface(Info: PTypeInfo; const Name: string = ''): TMock;

implementation

uses
  Classes, StrUtils;

type
  { _SpecState: the attributes that are not made yet }
  TSpecMaker = class(TMockMaker)
  private
    FNames: TStringArray;
    FSpecs: TPyObjArray;
    FSpecSet: Boolean;
  public
    function Make(Parent: TMock; const AttrName: string): TMock; override;
    function Names: TStringArray; override;
  end;

{ type(create_autospec) and type(ANY.__eq__) }
function IsFunctionType(Obj: TPyObj): Boolean;
begin
  Result := Obj.Kind in [okFunction, okMethod];
end;

function IsType(Obj: TPyObj): Boolean;
begin
  Result := Inspect.IsClass(Obj);
end;

function SpecNames(Obj: TPyObj): TStringArray;
var
  Names: TStringList;
  Cls: TPyObj;

  procedure Take(const NS: TPyNamespace);
  var
    Name: string;
  begin
    for Name in NS.Names do
      Names.Add(Name);
  end;

begin
  Names := TStringList.Create;
  try
    { sorted by bytes, each name once }
    Names.CaseSensitive := True;
    Names.UseLocale := False;
    Names.Duplicates := dupIgnore;
    Names.Sorted := True;
    if Obj.Kind in [okInstance, okModule, okFunction] then
      Take(Obj.Dict);
    if Obj.Kind <> okModule then
    begin
      Cls := Obj;
      if not IsType(Obj) then
        Cls := PyObjects.PyTypeOf(Obj);
      for Cls in PyObjects.ComputeMro(Cls) do
        Take(Cls.Dict);
    end;
    Result := Names.ToStringArray;
  finally
    Names.Free;
  end;
end;

function SpecSignature(Func: TPyObj; out Sig: TMockSignature): Boolean;
const
  cKinds: array[TParamKind] of TMockParamKind = (mpPositionalOnly,
    mpPositionalOrKeyword, mpVarPositional, mpKeywordOnly, mpVarKeyword);
var
  S: TSignature;
  I: Integer;
begin
  Sig := nil;
  try
    S := Inspect.Signature(Func);
  except
    { some callables have no signature, or the model does not know it }
    on E: Exception do
      if (E is EPyValueError) or (E is EPyTypeError) or
        (E is EPyObjectsError) then
        Exit(False)
      else
        raise;
  end;
  SetLength(Sig, Length(S.Parameters));
  for I := 0 to High(Sig) do
  begin
    Sig[I].Name := S.Parameters[I].Name;
    Sig[I].Kind := cKinds[S.Parameters[I].Kind];
    Sig[I].HasDefault := S.Parameters[I].Default <> nil;
  end;
  Result := True;
end;

{ _get_signature_object }
function SignatureOf(Func: TPyObj; AsInstance, EatSelf: Boolean;
  out Sig: TMockSignature): Boolean;
begin
  Sig := nil;
  if IsType(Func) and not AsInstance then
  begin
    { a class is called with the arguments of __init__ }
    Func := PyObjects.PyGetAttr(Func, '__init__');
    EatSelf := True;
  end
  else if Func.Kind in [okClassMethod, okStaticMethod] then
  begin
    { without the cls of a class method }
    if Func.Kind = okClassMethod then
      EatSelf := True;
    Func := Func.Func;
  end
  else if not IsFunctionType(Func) then
  begin
    { an instance is called through __call__ }
    Func := PyObjects.PyGetAttrDef(Func, '__call__', nil);
    if Func = nil then
      Exit(False);
  end;
  Result := SpecSignature(Func, Sig);
  if not (Result and EatSelf) then
    Exit;
  { functools.partial(func, None): the first argument is taken }
  if (Sig = nil) or (Sig[0].Kind in [mpKeywordOnly, mpVarKeyword]) then
  begin
    Sig := nil;
    Result := False;
  end
  else if Sig[0].Kind <> mpVarPositional then
    Delete(Sig, 0, 1);
end;

{ _callable }
function IsCallable(Obj: TPyObj): Boolean;
begin
  if Obj.Kind in [okClassMethod, okStaticMethod] then
    Exit(IsCallable(Obj.Func));
  Result := IsType(Obj) or
    (PyObjects.PyGetAttrDef(Obj, '__call__', nil) <> nil);
end;

{ _instance_callable, for a class }
function InstanceCallable(Cls: TPyObj): Boolean;
var
  Base, Found: TPyObj;
begin
  for Base in PyObjects.ComputeMro(Cls) do
    if PyObjects.NsFind(Base.Dict, '__call__', Found) and
      not PyObjects.IsNone(Found) then
      Exit(True);
  Result := False;
end;

{ _must_skip: whether the first parameter of an attribute is self }
function MustSkip(Spec: TPyObj; const Entry: string;
  SpecIsType: Boolean): Boolean;
var
  Base, Found: TPyObj;
begin
  if not IsType(Spec) then
  begin
    { a function in the instance or the module itself has no self }
    if (Spec.Kind in [okInstance, okModule, okFunction]) and
      PyObjects.NsFind(Spec.Dict, Entry, Found) then
      Exit(False);
    Spec := PyObjects.PyTypeOf(Spec);
  end;
  for Base in PyObjects.ComputeMro(Spec) do
    if PyObjects.NsFind(Base.Dict, Entry, Found) then
      { a method, looked up in the class }
      Exit(SpecIsType and IsFunctionType(Found));
  Result := SpecIsType;
end;

{ _mock_add_spec }
procedure AddSpec(M: TMock; Spec: TPyObj; SpecSet, AsInstance,
  EatSelf: Boolean);
var
  Names, Asyncs: TStringArray;
  Name, ClassName: string;
  Sig: TMockSignature;
  Value: TPyObj;
begin
  Names := SpecNames(Spec);
  Asyncs := nil;
  for Name in Names do
  begin
    Value := PyObjects.PyGetAttrDef(Spec, Name, nil);
    if (Value <> nil) and Inspect.IsCoroutineFunction(Value) then
      PyObjects.AddStr(Asyncs, Name);
  end;
  if IsType(Spec) then
    ClassName := Spec.Name
  else
    ClassName := PyObjects.PyTypeOf(Spec).Name;
  M.MockAddSpec(Names, SpecSet, ClassName, Asyncs);
  if SignatureOf(Spec, AsInstance, EatSelf, Sig) then
    M.SetSignature(Sig, False, True);
end;

{ _check_signature }
procedure CheckSignature(M: TMock; Func: TPyObj; SkipFirst,
  Instance: Boolean);
var
  Sig: TMockSignature;
begin
  if SignatureOf(Func, Instance, SkipFirst, Sig) then
    M.SetSignature(Sig, True, False);
end;

function AsyncClass: TMockClass;
begin
  Result := AsyncMockClass;
  if Result = nil then
    raise EPyTypeError.Create('an async function needs the unit ' +
      'UnitTestAsync in the program');
end;

function IsMagic(const Name: string): Boolean;
begin
  Result := (Length(Name) > 4) and AnsiStartsStr('__', Name) and
    AnsiEndsStr('__', Name);
end;

function Autospec(Spec: TPyObj; SpecSet, Instance: Boolean; Parent: TMock;
  const Name: string): TMock;
var
  SpecIsType, HasSpec, IsAsync, SkipFirst: Boolean;
  Kind: TMockClass;
  Entry, NewName: string;
  Original: TPyObj;
  Child: TMock;
  Maker: TSpecMaker;
  N: Integer;
begin
  { a list would be taken for a list of names }
  if (Spec.Kind = okTuple) or ((Spec.Kind = okData) and
    (PyObjects.PyTypeOf(Spec).Name = 'list')) then
    Spec := PyObjects.PyTypeOf(Spec);
  SpecIsType := IsType(Spec);
  IsAsync := IsFunctionType(Spec) and Inspect.IsCoroutineFunction(Spec);
  { None stands for no specification, and the value of a descriptor is not
    known }
  HasSpec := not PyObjects.IsNone(Spec) and
    not Inspect.IsDataDescriptor(Spec);
  Kind := TMagicMock;
  if Inspect.IsDataDescriptor(Spec) then
    Kind := TMagicMock
  else if IsAsync then
  begin
    if Instance then
      raise EPyRuntimeError.Create('Instance can not be True when ' +
        'create_autospec is mocking an async function');
    Kind := AsyncClass;
  end
  else if not IsCallable(Spec) then
    Kind := TNonCallableMagicMock
  else if SpecIsType and Instance and not InstanceCallable(Spec) then
    Kind := TNonCallableMagicMock;
  { the name at the top is not part of the chain of names }
  NewName := '';
  if Parent <> nil then
    NewName := Name;
  Result := Kind.CreateLinked(Name, NewName, Parent, Parent);
  try
    if HasSpec then
      AddSpec(Result, Spec, SpecSet, Instance, Parent <> nil);
    if IsFunctionType(Spec) then
    begin
      { _set_signature, which asks for the return value }
      CheckSignature(Result, Spec, False, False);
      Result.ReturnMock.ResetMock;
    end
    else
      CheckSignature(Result, Spec, SpecIsType, Instance);
    { calling a class gives an instance }
    if SpecIsType and not Instance then
      Result.ReturnMock := Autospec(Spec, SpecSet, True, Result, '()');
    Maker := TSpecMaker.Create;
    Result.SetMaker(Maker);
    Maker.FSpecSet := SpecSet;
    for Entry in SpecNames(Spec) do
    begin
      { a magic mock makes the magic methods }
      if IsMagic(Entry) then
        Continue;
      Original := PyObjects.PyGetAttrDef(Spec, Entry, nil);
      if Original = nil then
        Continue;
      if not IsFunctionType(Original) then
      begin
        N := Length(Maker.FNames);
        SetLength(Maker.FNames, N + 1);
        SetLength(Maker.FSpecs, N + 1);
        Maker.FNames[N] := Entry;
        Maker.FSpecs[N] := Original;
        Continue;
      end;
      SkipFirst := MustSkip(Spec, Entry, SpecIsType);
      Kind := TMagicMock;
      if Inspect.IsCoroutineFunction(Original) then
        Kind := AsyncClass;
      Child := Kind.CreateLinked(Entry, Entry, Result, Result);
      Result.PutChild(Entry, Child);
      AddSpec(Child, Original, SpecSet, False, SkipFirst);
      { made now, as in Python, so that it is there after Seal }
      Child.ReturnMock.ResetMock;
      CheckSignature(Child, Original, SkipFirst, False);
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TSpecMaker.Make(Parent: TMock; const AttrName: string): TMock;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FNames) do
    if FNames[I] = AttrName then
      Exit(Autospec(FSpecs[I], FSpecSet, False, Parent, AttrName));
end;

function TSpecMaker.Names: TStringArray;
begin
  Result := FNames;
end;

function CreateAutospec(Spec: TPyObj; SpecSet, Instance: Boolean;
  const Name: string): TMock;
begin
  Result := Autospec(Spec, SpecSet, Instance, nil, Name);
end;

function MockWithSpec(Spec: TPyObj; MockClass: TMockClass; SpecSet: Boolean;
  const Name: string): TMock;
begin
  if IsFunctionType(Spec) and Inspect.IsCoroutineFunction(Spec) and
    not MockClass.InheritsFrom(AsyncClass) then
  begin
    { NonCallableMock.__new__ makes the mock awaitable }
    Result := AsyncClass.Create(Name);
    Result.SetShownKind(Copy(MockClass.ClassName, 2, MaxInt));
  end
  else
    Result := MockClass.Create(Name);
  try
    AddSpec(Result, Spec, SpecSet, False, False);
  except
    Result.Free;
    raise;
  end;
end;

function MockInterface(Info: PTypeInfo; const Name: string): TMock;
var
  Names: TStringArray;
  Signatures: array of TMockSignature;
  Overloaded: array of Boolean;
  Parent: PPTypeInfo;
  Methods: PIntfMethodTable;
  Method: PIntfMethodEntry;
  Param: PVmtMethodParam;
  Sig: TMockSignature;
  At: PTypeInfo;
  I, J, N: Integer;
  Child: TMock;
begin
  if not (Info^.Kind in [tkInterface, tkInterfaceRaw]) then
    raise EPyTypeError.Create(Info^.Name + ' is not an interface');
  Names := nil;
  Signatures := nil;
  Overloaded := nil;
  At := Info;
  { the methods of the ancestors too }
  while (At <> nil) and not SameText(At^.Name, 'IUnknown') and
    not SameText(At^.Name, 'IInterface') do
  begin
    { COM and CORBA interfaces are described differently }
    if At^.Kind = tkInterface then
    begin
      Parent := PInterfaceData(GetTypeData(At))^.Parent;
      Methods := PInterfaceData(GetTypeData(At))^.MethodTable;
    end
    else
    begin
      Parent := PInterfaceRawData(GetTypeData(At))^.Parent;
      Methods := PInterfaceRawData(GetTypeData(At))^.MethodTable;
    end;
    if (Methods^.Count > 0) and (Methods^.RTTICount = $FFFF) then
      raise EPyValueError.Create(At^.Name + ' has no information about its ' +
        'methods; declare it under {$M+}');
    for I := 0 to Integer(Methods^.Count) - 1 do
    begin
      Method := Methods^.Method[I];
      Sig := nil;
      for J := 0 to Integer(Method^.ParamCount) - 1 do
      begin
        Param := Method^.Param[J];
        { Self, the result and the length of an open array }
        if AnsiStartsStr('$', Param^.Name) or
          (Param^.Flags * [pfSelf, pfVmt, pfResult, pfHigh, pfHidden] <> [])
        then
          Continue;
        N := Length(Sig);
        SetLength(Sig, N + 1);
        Sig[N].Name := Param^.Name;
        Sig[N].Kind := mpPositionalOrKeyword;
      end;
      N := High(Names);
      while (N >= 0) and not SameText(Names[N], Method^.Name) do
        Dec(N);
      if N >= 0 then
        { more than one list of parameters: nothing is checked }
        Overloaded[N] := True
      else
      begin
        N := Length(Names);
        SetLength(Names, N + 1);
        SetLength(Signatures, N + 1);
        SetLength(Overloaded, N + 1);
        Names[N] := Method^.Name;
        Signatures[N] := Sig;
      end;
    end;
    if Parent = nil then
      Break;
    At := Parent^;
  end;
  Result := TNonCallableMagicMock.Create(Name);
  try
    Result.MockAddSpec(Names, True, Info^.Name);
    for I := 0 to High(Names) do
    begin
      Child := Result[Names[I]];
      if not Overloaded[I] then
        Child.SetSignature(Signatures[I], True, True);
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
