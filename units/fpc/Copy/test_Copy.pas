program test_Copy;

{ Console test runner for Copy. Expected values from real
  CPython 3.12 copy output probed 2026-12-12; the steps of
  copy_goldens.inc have the answers of real CPython 3.12
  (src/copy_goldens.py) for the object model. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, Json, StringX, TestKit, ServerKit,
  PyObjects, CopyReg, Copy;

{$I copy_goldens.inc}

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  Shared, V, Sh, DP, A, B, MemoVal: TJsonValue;
  Memo: TCopyMemo;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
end;

function Dump(const V: TJsonValue): string;
begin
  Result := JsonDump(V, -1, True);
end;

{ ---- the object model: copy_goldens.inc ---- }

const
  DIR = '/tmp/copy_goldens';

var
  Vars: TPyNamespace;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I, N: Integer;
begin
  Parts := Path.Split(['.']);
  if NsFind(Vars, Parts[0], Result) then
  else if Parts[0] = 'builtins' then
    Result := PyBuiltins
  else
    Result := PyModule(Parts[0]);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Parts[0]));
  for I := 1 to High(Parts) do
    if TryStrToInt(Parts[I], N) then
    begin
      if Result.Kind = okTuple then
        Result := Result.Items[N]
      else
        Result := PyData(Result.Value.Items[N]);
    end
    else
      Result := PyGetAttr(Result, Parts[I]);
end;

{ ---- the methods of the module hk, in Pascal ---- }

function Attr(const Args: TPyObjArray; const Name: string): TPyObj;
begin
  Result := PyObjects.PyGetAttr(Args[0], Name);
end;

function TagOf(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Attr(Args, 'tag');
end;

function GetState(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyObjects.PyTupleOf([PyObjects.PyStr('state'), Attr(Args, 'x')]);
end;

function SetState(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.NsSet(Args[0].Dict, 'got', Args[1]);
  Result := PyNone;
end;

function NewArgs(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Names: TPyObjArray;
  I: Integer;
begin
  Names := nil;
  for I := 0 to High(Kwargs.Names) do
    PyObjects.AddObj(Names, PyObjects.PyStr(Kwargs.Names[I]));
  Result := PyObjects.PyNewInstance(Args[0]);
  if Length(Args) > 1 then
    PyObjects.NsSet(Result.Dict, 'args',
      PyObjects.PyTupleOf(System.Copy(Args, 1, MaxInt)));
  if Length(Names) > 0 then
    PyObjects.NsSet(Result.Dict, 'names', PyObjects.PyTupleOf(Names));
end;

function GetNewArgs(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Attr(Args, 'new');
end;

function GetNewArgsEx(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Attr(Args, 'newex');
end;

function ReductionOf(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Attr(Args, 'rv');
end;

{ self.items += (Item,) }
procedure AddItem(Self, Item: TPyObj);
var
  Old: TPyObj;
  Items: TPyObjArray;
begin
  Old := PyObjects.PyGetAttr(Self, 'items');
  Items := nil;
  { the attribute of the class is the empty tuple, a value }
  if Old.Kind = okTuple then
    Items := System.Copy(Old.Items);
  PyObjects.AddObj(Items, Item);
  PyObjects.NsSet(Self.Dict, 'items', PyObjects.PyTupleOf(Items));
end;

function Append(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  AddItem(Args[0], Args[1]);
  Result := PyNone;
end;

function SetItem(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  AddItem(Args[0], PyObjects.PyTupleOf([Args[1], Args[2]]));
  Result := PyNone;
end;

procedure SetHooks(M: TPyObj);

  procedure Hook(const ClassName, Method: string; Func: TPyNativeFunc);
  var
    C, F: TPyObj;
  begin
    C := PyObjects.PyGetAttr(M, ClassName);
    if not PyObjects.NsFind(C.Dict, Method, F) then
      raise Exception.Create('no method ' + Method);
    { __new__ is a static method }
    if F.Kind = okStaticMethod then
      F := F.Func;
    F.Native := Func;
  end;

begin
  Hook('Copies', '__copy__', @TagOf);
  Hook('Copies', '__deepcopy__', @TagOf);
  Hook('State', '__getstate__', @GetState);
  Hook('State', '__setstate__', @SetState);
  Hook('Args', '__new__', @NewArgs);
  Hook('Args', '__getnewargs__', @GetNewArgs);
  Hook('ArgsEx', '__getnewargs_ex__', @GetNewArgsEx);
  Hook('Reduces', '__reduce_ex__', @ReductionOf);
  Hook('Reduces', 'append', @Append);
  Hook('Reduces', '__setitem__', @SetItem);
  Hook('Reduces0', '__reduce__', @ReductionOf);
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  X, Y: TPyObj;
  Items: TPyObjArray;
  I: Integer;
begin
  Result := '';
  if Verb = '' then
    Exit;
  if Verb = 'module' then
  begin
    PyObjects.PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1]);
    if A[0] = 'hk' then
      SetHooks(PyObjects.PyModule(A[0]));
  end
  else if Verb = 'new' then
    NsSet(Vars, A[0], PyNewInstance(Resolve(A[1])))
  else if Verb = 'set' then
    NsSet(Resolve(A[0]).Dict, A[1], PyEval(A[2]))
  else if Verb = 'setp' then
    NsSet(Resolve(A[0]).Dict, A[1], Resolve(A[2]))
  else if Verb = 'lit' then
    NsSet(Vars, A[0], PyEval(A[1]))
  else if Verb = 'tuple' then
  begin
    Items := nil;
    for I := 1 to High(A) do
      AddObj(Items, Resolve(A[I]));
    NsSet(Vars, A[0], PyTupleOf(Items));
  end
  else if (Verb = 'copy') or (Verb = 'deep') then
  begin
    X := Resolve(A[1]);
    if Verb = 'copy' then
      Y := PyCall(PyGetAttr(CopyModule, 'copy'), TPyObjArray.Create(X),
        Default(TPyNamespace))
    else
      Y := PyCall(PyGetAttr(CopyModule, 'deepcopy'), TPyObjArray.Create(X),
        Default(TPyNamespace));
    NsSet(Vars, A[0], Y);
    Result := PyRepr(Y) + #10 + BoolRepr(X = Y);
  end
  else if Verb = 'get' then
    Result := PyRepr(Resolve(A[0]))
  else if Verb = 'same' then
    Result := BoolRepr(Resolve(A[0]) = Resolve(A[1]))
  else if Verb = 'reduce' then
    Result := PyRepr(CrObjectReduceEx(Resolve(A[0]), StrToInt(A[1])))
  else if Verb = 'nargs' then
  begin
    Items := nil;
    for I := 1 to StrToInt(A[1]) do
      AddObj(Items, PyNone);
    PyCall(PyGetAttr(CopyModule, A[0]), Items, Default(TPyNamespace));
  end
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

procedure TestModel;
begin
  TestKit.PassCount := 0;
  TestKit.FailCount := 0;
  Vars := Default(TPyNamespace);
  KitRun(STEPS, @Step);
  Inc(PassCount, TestKit.PassCount);
  Inc(FailCount, TestKit.FailCount);
  PyObjectsReset;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { atomic values }
  CheckStr('5', Dump(CopyValue(JsonInt(5))), 'copy int');
  CheckStr('"abc"', Dump(CopyValue(JsonString('abc'))), 'copy str');
  CheckStr('null', Dump(DeepCopyValue(JsonNull)), 'deepcopy none');
  CheckStr('true', Dump(DeepCopyValue(JsonBool(True))), 'deepcopy bool');
  CheckStr('2.5', Dump(DeepCopyValue(JsonNumber(2.5))), 'deepcopy float');

  { shallow copy: equal, distinct top storage, shared nested }
  Shared := JsonArray([JsonInt(1), JsonInt(2)]);
  V := JsonArray([JsonInt(1), Shared,
    JsonObject(SA(['k']), [JsonArray([JsonInt(4)])])]);
  Sh := CopyValue(V);
  CheckStr(Dump(V), Dump(Sh), 'shallow eq');
  Check(@Sh.Items[0] <> @V.Items[0], 'shallow top distinct');
  Check(@Sh.Items[1].Items[0] = @Shared.Items[0],
    'shallow nested shared');
  Check(@Sh.Items[2].Values[0] = @V.Items[2].Values[0],
    'shallow dict value shared');

  { deep copy: equal, distinct everywhere }
  DP := DeepCopyValue(V);
  CheckStr(Dump(V), Dump(DP), 'deep eq');
  Check(@DP.Items[1].Items[0] <> @Shared.Items[0],
    'deep nested distinct');
  Check(@DP.Items[2].Values[0] <> @V.Items[2].Values[0],
    'deep dict value distinct');
  DP.Items[1].Items[0].IntValue := 99;
  Check(V.Items[1].Items[0].IntValue = 1, 'deep mutation independent');
  Check(Shared.Items[0].IntValue = 1, 'deep source untouched');

  { shared subtree identity preserved by deepcopy memo }
  V := JsonArray([Shared, Shared]);
  DP := DeepCopyValue(V);
  Check(@DP.Items[0].Items[0] = @DP.Items[1].Items[0],
    'deep shared preserved');
  Check(@DP.Items[0].Items[0] <> @Shared.Items[0],
    'deep shared is copy');

  { shared subtree through dict values }
  V := JsonObject(SA(['a', 'b']), [Shared, Shared]);
  DP := DeepCopyValue(V);
  Check(@DP.Values[0].Items[0] = @DP.Values[1].Items[0],
    'deep dict shared preserved');

  { caller-supplied memo reuse }
  Memo := TCopyMemo.Create;
  A := DeepCopyValue(Shared, Memo);
  B := DeepCopyValue(Shared, Memo);
  Check(@A.Items[0] = @B.Items[0], 'memo reuse identity');
  Check(Memo.Count >= 1, 'memo populated');
  Memo.Clear;
  Check(Memo.Count = 0, 'memo clear');
  MemoVal := DeepCopyValue(Shared, Memo);
  Check(@MemoVal.Items[0] <> @A.Items[0], 'memo after clear recopies');
  Memo.Free;

  { empty containers }
  CheckStr('[]', Dump(DeepCopyValue(JsonArray([]))), 'deepcopy empty list');
  CheckStr('{}', Dump(DeepCopyValue(JsonObject([], []))), 'deepcopy empty dict');
  CheckStr('[]', Dump(CopyValue(JsonArray([]))), 'copy empty list');

  { nested dict/list mix roundtrip equality }
  V := JsonObject(SA(['x', 'y']),
    [JsonArray([JsonInt(1), JsonArray([JsonInt(2)])]),
     JsonObject(SA(['z']), [JsonString('s')])]);
  CheckStr(Dump(V), Dump(DeepCopyValue(V)), 'deepcopy mixed eq');
  CheckStr(Dump(V), Dump(CopyValue(V)), 'copy mixed eq');

  TestModel;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
