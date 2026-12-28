{ Tests of the units MockSpec and MockPatch, and of the parts of the unit
  Mock that a specification uses, against the answers of CPython 3.12.13
  (src/mockspec_goldens.py). }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, StrUtils, PyTypes, PyErrors, Json, Pickle, PyObjects, Inspect, Os,
  TestKit, PyArgs, Mock, UnitTestAsync, MockSpec, MockPatch, Re;

{$I mockspec_goldens.inc}

type
  {$PUSH}{$M+}
  IShop = interface
    ['{5B3F0B5E-2C0B-4F6E-9A53-6B0F0C3E7A11}']
    function Send(const Address: string; Amount: Integer): Boolean;
    procedure Close;
  end;
  ISpecialShop = interface(IShop)
    ['{5B3F0B5E-2C0B-4F6E-9A53-6B0F0C3E7A12}']
    procedure Gift(const Names: array of string);
    procedure Twice(A: Integer); overload;
    procedure Twice(const A, B: string); overload;
  end;
  {$POP}
  ISilent = interface
    ['{5B3F0B5E-2C0B-4F6E-9A53-6B0F0C3E7A13}']
    procedure Nothing;
  end;

{ the words of a new mock: kind, specification, flags and name }
function NewMock(Shop: TPyObj; const Text: string): TMock;
var
  Words: TStringArray;
  Kind: TMockClass;
  Spec: TPyObj;
  Part, Name: string;
begin
  Words := Text.Split([' ']);
  Name := IfThen(Words[3] = '-', '', Words[3]);
  Kind := nil;
  case Words[0] of
    'Mock': Kind := TMock;
    'NonCallableMock': Kind := TNonCallableMock;
    'MagicMock': Kind := TMagicMock;
    'NonCallableMagicMock': Kind := TNonCallableMagicMock;
    'PropertyMock': Kind := TPropertyMock;
    'AsyncMock': Kind := TAsyncMock;
  end;
  { without flags there is no specification }
  if Words[2] = '-' then
    Exit(Kind.Create(Name));
  Spec := Shop;
  if Words[1] = 'None' then
    Spec := PyObjects.PyNone
  else if Words[1] = 'len' then
    Spec := PyObjects.PyEval('len')
  else if Words[1] <> '-' then
    for Part in Words[1].Split(['.']) do
      Spec := PyObjects.PyGetAttr(Spec, Part);
  if Kind = nil then
    Result := MockSpec.CreateAutospec(Spec, Pos('s', Words[2]) > 0,
      Pos('i', Words[2]) > 0, Name)
  else
    Result := MockSpec.MockWithSpec(Spec, Kind, Pos('s', Words[2]) > 0,
      Name);
end;

function Follow(M: TMock; const Path: string): TMock;
var
  Part: string;
begin
  Result := M;
  if Path = '' then
    Exit;
  for Part in Path.Split(['.']) do
    if Part = '()' then
      Result := Result.ReturnMock
    else
      Result := Result[Part];
end;

function Decode(const V: TJsonValue): TPickleValue;
begin
  Result := PyArgs.PyFromJson(V);
  if (V.Kind = jkString) and (V.StringValue = '<ANY>') then
    Result := PyArgs.PyAny;
end;

function DecodeList(const V: TJsonValue): TPyValueArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := Decode(V.Items[I]);
end;

{ names and values in turns }
function DecodePairs(const V: TJsonValue): TPyValueArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 2 * Length(V.Keys));
  for I := 0 to High(V.Keys) do
  begin
    Result[2 * I] := Pickle.PickleStr(V.Keys[I]);
    Result[2 * I + 1] := Decode(V.Values[I]);
  end;
end;

function Kwarg(const Kwargs: TPyValueArray; const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to Length(Kwargs) div 2 - 1 do
    if Kwargs[2 * I].StringValue = Name then
      Exit(PyArgs.PyAsBool(Kwargs[2 * I + 1]));
  Result := False;
end;

function DoStep(Root: TMock; const Op, Path: string;
  const Args, Kwargs: TJsonValue): string;
var
  M: TMock;
  A, K: TPyValueArray;
  Calls: TMockCalls;
  I: Integer;
begin
  Result := 'None';
  A := DecodeList(Args);
  K := DecodePairs(Kwargs);
  M := Follow(Root, Path);
  case Op of
    'call': Result := PyArgs.PyRepr(M.Call(A, K));
    'repr': Result := M.Repr;
    'has': Result := BoolToStr(M.HasAttr(A[0].StringValue), 'True',
      'False');
    'mock_calls': Result := Mock.MockCallsRepr(M.MockCalls);
    'method_calls': Result := Mock.MockCallsRepr(M.MethodCalls);
    'call_args_list': Result := Mock.MockCallsRepr(M.CallArgsList);
    'return': M.ReturnValue := A[0];
    'set': M.Attr[A[0].StringValue] := A[1];
    'get': Result := PyArgs.PyRepr(M.Attr[A[0].StringValue]);
    'del': M.DeleteAttr(A[0].StringValue);
    'seal': M.Seal;
    'reset': M.ResetMock(Kwarg(K, 'return_value'), Kwarg(K, 'side_effect'));
    'assert_called_with': M.AssertCalledWith(A, K);
    'assert_called_once_with': M.AssertCalledOnceWith(A, K);
    'assert_any_call': M.AssertAnyCall(A, K);
    'assert_called_once': M.AssertCalledOnce;
    'assert_not_called': M.AssertNotCalled;
    'assert_awaited': (M as TAsyncMock).AssertAwaited;
    'assert_awaited_with': (M as TAsyncMock).AssertAwaitedWith(A, K);
    'assert_awaited_once_with':
      (M as TAsyncMock).AssertAwaitedOnceWith(A, K);
    'assert_any_await': (M as TAsyncMock).AssertAnyAwait(A, K);
    'assert_has_calls', 'assert_has_awaits':
      begin
        Calls := nil;
        SetLength(Calls, Length(Args.Items[0].Items));
        for I := 0 to High(Calls) do
          Calls[I] := Mock.MockCallOf(
            Args.Items[0].Items[I].Items[0].StringValue,
            DecodeList(Args.Items[0].Items[I].Items[1]),
            DecodePairs(Args.Items[0].Items[I].Items[2]));
        if Op = 'assert_has_calls' then
          M.AssertHasCalls(Calls, Kwarg(K, 'any_order'))
        else
          (M as TAsyncMock).AssertHasAwaits(Calls, Kwarg(K, 'any_order'));
      end;
  else
    Result := 'unknown step ' + Op;
  end;
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

{ the steps as strings show themselves: '...' is only in values }
procedure TestSteps;
var
  Shop: TPyObj;
  M: TMock;
  I: Integer;
  Answer, Last: string;
begin
  Shop := PyObjects.PyLoadModule('shop', 'shop.py', cShopSource);
  M := nil;
  Last := '';
  for I := 0 to High(cSpecSteps) do
  begin
    try
      if cSpecSteps[I, 0] = 'new' then
      begin
        FreeAndNil(M);
        Last := cSpecSteps[I, 1];
        M := NewMock(Shop, Last);
        Answer := 'ok';
      end
      else
        Answer := DoStep(M, cSpecSteps[I, 0], cSpecSteps[I, 1],
          Json.JsonParse(cSpecSteps[I, 2]),
          Json.JsonParse(cSpecSteps[I, 3]));
    except
      on E: Exception do
        Answer := ErrorText(E);
    end;
    Answer := Re.ReSub('id=''\d+''', 'id=''0''', Answer);
    Answer := Re.ReSub('MagicMock/([^/]*)/\d+', 'MagicMock/\1/0', Answer);
    TestKit.CheckStr(cSpecSteps[I, 4], Answer, Format('step %d: %s, %s %s ' +
      '%s %s', [I, Last, cSpecSteps[I, 0], cSpecSteps[I, 1],
      cSpecSteps[I, 2], cSpecSteps[I, 3]]));
  end;
  M.Free;
  PyObjects.PyObjectsReset;
end;

function Doubled(const ACall: TMockCall): TPickleValue;
begin
  Result := PyArgs.PyAsInt(ACall.Args[0]) * 2 +
    PyArgs.PyAsInt(Mock.MockKwarg(ACall, 'b', 0));
end;

{ the wrapped function decides }
function Pass(const ACall: TMockCall): TPickleValue;
begin
  Result := Mock.MockDefault;
end;

function IdsOut(const Text: string): string;
begin
  Result := Re.ReSub('id=''\d+''', 'id=''0''', Text);
end;

procedure TestWraps;
var
  M: TMock;
begin
  M := TMock.Create;
  M.SetWraps(@Doubled);
  TestKit.CheckStr('4', PyArgs.PyRepr(M.Call([2])), 'wraps');
  TestKit.CheckStr('7', PyArgs.PyRepr(M.Call([2], ['b', 3])),
    'wraps with a keyword');
  TestKit.CheckStr('sentinel.DEFAULT', PyArgs.PyRepr(M.ReturnValue),
    'no return value yet');
  M.SetSideEffect(@Pass);
  TestKit.CheckStr('8', PyArgs.PyRepr(M.Call([4])),
    'a side effect that gives DEFAULT');
  M.ReturnValue := 9;
  TestKit.CheckStr('9', PyArgs.PyRepr(M.Call([4])),
    'the return value goes first');
  TestKit.CheckInt(4, M.CallCount, 'all calls are recorded');
  M.Free;
end;

procedure TestProperty;
var
  M: TMock;
  Size: TPropertyMock;
begin
  M := TMagicMock.Create;
  Size := TPropertyMock.Create;
  Size.ReturnValue := 5;
  M.SetProperty('size', Size);
  TestKit.CheckStr('5', PyArgs.PyRepr(M.Attr['size']), 'reads the property');
  M.Attr['size'] := 9;
  TestKit.CheckStr('[call(), call(9)]', Mock.MockCallsRepr(Size.MockCalls),
    'calls of the property');
  TestKit.CheckStr('[]', Mock.MockCallsRepr(M.MockCalls),
    'calls of its owner');
  TestKit.CheckStr('<MagicMock name=''mock.x'' id=''0''>',
    IdsOut(Size['x'].Repr), 'attributes of the property');
  M.Free;
end;

procedure TestCallList;
begin
  TestKit.CheckStr('[call.a(1), call.a().b(2, k=3), call.a().b().c()]',
    Mock.MockCallsRepr(Mock.MockCallList([Mock.MockCallOf('a', [1]),
    Mock.MockCallOf('b', [2], ['k', 3]), Mock.MockCallOf('c', [])])),
    'call_list');
  TestKit.CheckStr('[call(1), call()(2)]',
    Mock.MockCallsRepr(Mock.MockCallList([Mock.MockCall([1]),
    Mock.MockCall([2])])), 'call_list of results');
  TestKit.CheckStr('[call(1), call().x(2)]',
    Mock.MockCallsRepr(Mock.MockCallList([Mock.MockCall([1]),
    Mock.MockCallOf('x', [2])])), 'call_list of an attribute');
end;

{ What Body raises }
function Raised(Body: TProcedure): string;
begin
  Result := 'nothing';
  try
    Body();
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

var
  Shared: TMock;

procedure CallTwoArguments;
begin
  Shared.Call([1, 2, 3]);
end;

procedure CallUnknownName;
begin
  Shared.Call([1], ['z', 1]);
end;

procedure BadSignature;
begin
  Mock.MockSignature('(a b)');
end;

procedure TestSignatureText;
var
  Sig: TMockSignature;
begin
  Shared := TMock.Create('send');
  Shared.SetSignature('(to, text: str = "a, b", *, cc=(1, 2)) -> int');
  Shared.Call([1], ['text', 'x']);
  Shared.AssertCalledWith([1, 'x']);
  TestKit.CheckStr('TypeError: too many positional arguments',
    Raised(@CallTwoArguments), 'cc needs its name');
  TestKit.CheckStr('TypeError: got an unexpected keyword argument ''z''',
    Raised(@CallUnknownName), 'an unknown name');
  TestKit.CheckInt(1, Shared.CallCount, 'wrong calls do not count');
  Shared.Free;
  Sig := Mock.MockSignature('a, /, b, *rest, c={"x": 1}, **more');
  TestKit.CheckInt(5, Length(Sig), 'parameters');
  TestKit.Check(Sig[0].Kind = mpPositionalOnly, 'a');
  TestKit.Check(Sig[1].Kind = mpPositionalOrKeyword, 'b');
  TestKit.Check(Sig[2].Kind = mpVarPositional, 'rest');
  TestKit.Check((Sig[3].Kind = mpKeywordOnly) and Sig[3].HasDefault, 'c');
  TestKit.Check(Sig[4].Kind = mpVarKeyword, 'more');
  TestKit.CheckInt(0, Length(Mock.MockSignature('()')), 'no parameters');
  TestKit.CheckStr('ValueError: ''(a b)'' has invalid signature',
    Raised(@BadSignature), 'a wrong text');
end;

procedure SendTooMuch;
begin
  Shared['Send'].Call(['ann', 3, 4]);
end;

procedure AskUnknown;
begin
  Shared['Open'].Call([]);
end;

procedure SetUnknown;
begin
  Shared.Attr['Open'] := 1;
end;

procedure WithoutMethods;
begin
  MockSpec.MockInterface(TypeInfo(ISilent));
end;

procedure NoInterface;
begin
  MockSpec.MockInterface(TypeInfo(Integer));
end;

procedure TestInterface;
begin
  Shared := MockSpec.MockInterface(TypeInfo(ISpecialShop), 'shop');
  TestKit.CheckStr('<NonCallableMagicMock name=''shop'' ' +
    'spec_set=''ISpecialShop'' id=''0''>', IdsOut(Shared.Repr), 'Repr');
  Shared['Send'].ReturnValue := True;
  TestKit.CheckStr('True', PyArgs.PyRepr(Shared['Send'].Call(['ann', 3])),
    'a method');
  { the parameters are known by their names }
  Shared['Send'].AssertCalledOnceWith([], ['Address', 'ann', 'Amount', 3]);
  TestKit.CheckStr('TypeError: too many positional arguments',
    Raised(@SendTooMuch), 'too many arguments');
  Shared['Close'].Call([]);
  { the length of the open array is not an argument }
  Shared['Gift'].Call([PyArgs.PyList(['a', 'b'])]);
  { two methods with this name }
  Shared['Twice'].Call([1]);
  Shared['Twice'].Call(['a', 'b']);
  TestKit.CheckStr('[call.Send(''ann'', 3),'#10' call.Close(),'#10 +
    ' call.Gift([''a'', ''b'']),'#10' call.Twice(1),'#10 +
    ' call.Twice(''a'', ''b'')]', Mock.MockCallsRepr(Shared.MethodCalls),
    'all calls');
  TestKit.CheckStr('AttributeError: Mock object has no attribute ''Open''',
    Raised(@AskUnknown), 'an unknown method');
  TestKit.CheckStr('AttributeError: Mock object has no attribute ''Open''',
    Raised(@SetUnknown), 'an unknown attribute');
  Shared.Free;
  TestKit.CheckStr('ValueError: ISilent has no information about its ' +
    'methods; declare it under {$M+}', Raised(@WithoutMethods),
    'an interface without $M+');
  TestKit.Check(Pos('TypeError: ', Raised(@NoInterface)) = 1,
    'no interface');
end;

procedure OddNames;
begin
  TPatchEnviron.Create(['MOCKPATCH_A']);
end;

procedure TestEnviron;
var
  Patch: TPatchEnviron;
  Before: string;
  Count: Integer;
begin
  Before := OsEnviron.Repr;
  Count := OsEnviron.Len;
  Patch := TPatchEnviron.Create(['MOCKPATCH_A', '1', 'MOCKPATCH_B', '2']);
  TestKit.CheckStr('1', OsEnviron.GetItem('MOCKPATCH_A'), 'a new variable');
  TestKit.CheckStr('2', OsEnviron.GetItem('MOCKPATCH_B'),
    'and another');
  TestKit.CheckInt(Count + 2, OsEnviron.Len, 'the others are still there');
  OsEnviron.SetItem('MOCKPATCH_C', 'set in the meantime');
  Patch.Free;
  TestKit.CheckStr(Before, OsEnviron.Repr, 'as before');
  Patch := TPatchEnviron.Create(['MOCKPATCH_A', '1'], True);
  TestKit.CheckInt(1, OsEnviron.Len, 'only the new variable');
  Patch.Stop;
  Patch.Stop;
  Patch.Free;
  TestKit.CheckStr(Before, OsEnviron.Repr, 'as before, after AClear');
  TestKit.CheckStr('ValueError: the variables are names and values in pairs',
    Raised(@OddNames), 'an odd number');
  TestKit.CheckStr(Before, OsEnviron.Repr, 'as before, after an error');
end;

procedure TestAsyncMagic;
var
  M: TMock;
begin
  M := TMagicMock.Create;
  TestKit.CheckStr('AsyncMock', Copy(M['__aenter__'].Repr, 2, 9),
    '__aenter__ is awaited');
  TestKit.CheckStr('False', PyArgs.PyRepr(M['__aexit__'].Call([])),
    '__aexit__');
  M.Free;
end;

begin
  TestSteps;
  TestWraps;
  TestProperty;
  TestCallList;
  TestSignatureText;
  TestInterface;
  TestEnviron;
  TestAsyncMagic;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
