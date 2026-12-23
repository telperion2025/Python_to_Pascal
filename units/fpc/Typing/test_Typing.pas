program test_Typing;

{ Console test runner for Typing. Expected values from
  real CPython 3.12 typing probed 2026-12-13; the steps of
  typing_goldens.inc have the answers of real CPython 3.12
  (src/typing_goldens.py) for the object model.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, Json, StringX, TestKit, ServerKit,
  PyObjects, Abc, Typing;

{$I typing_goldens.inc}

var
  PassCount, FailCount: Integer;
  IntT, StrT, BoolT, FloatT: TTypeExpr;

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

function ArgsRepr(E: TTypeExpr): string;
var
  Args: TTypeExprArray;
  I: Integer;
begin
  Args := ExprArgs(E);
  Result := '';
  for I := 0 to High(Args) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ExprRepr(Args[I]);
  end;
end;

{ ---- the object model: typing_goldens.inc ---- }

const
  DIR = '/tmp/typing_goldens';

var
  NsMod: TPyObj = nil;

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

procedure SortNs(var NS: TPyNamespace);
var
  I, J: Integer;
  N: string;
  O: TPyObj;
begin
  for I := 1 to High(NS.Names) do
  begin
    N := NS.Names[I];
    O := NS.Objs[I];
    J := I - 1;
    while (J >= 0) and (NS.Names[J] > N) do
    begin
      NS.Names[J + 1] := NS.Names[J];
      NS.Objs[J + 1] := NS.Objs[J];
      Dec(J);
    end;
    NS.Names[J + 1] := N;
    NS.Objs[J + 1] := O;
  end;
end;

function Hints(const S: string; Extras: Boolean): string;
var
  D: TPyObj;
begin
  D := TypingGetTypeHints(Ev(S), Extras);
  SortNs(D.Dict);
  Result := PyRepr(D);
end;

{ repr(sorted(S)) of a set of str }
function SortedRepr(S: TPyObj): string;
var
  NS: TPyNamespace;
  Parts: TStringArray;
  I: Integer;
begin
  NS := Default(TPyNamespace);
  for I := 0 to High(S.Items) do
    NsSet(NS, S.Items[I].Value.StringValue, S.Items[I]);
  SortNs(NS);
  Parts := nil;
  for I := 0 to High(NS.Names) do
    AddStr(Parts, PyRepr(NS.Objs[I]));
  Result := '[' + JoinStr(Parts, ', ') + ']';
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  M: TPyObj;
begin
  Result := '';
  if Verb = '' then
    Exit;
  if Verb = 'module' then
  begin
    M := PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1]);
    NsMod := M;
  end
  else if Verb = 'eval' then
    Result := PyRepr(Ev(A[0]))
  else if Verb = 'origin' then
    Result := PyRepr(TypingGetOrigin(Ev(A[0])))
  else if Verb = 'args' then
    Result := PyRepr(TypingGetArgs(Ev(A[0])))
  else if Verb = 'eq' then
    Result := BoolRepr(TypingEq(Ev(A[0]), Ev(A[1])))
  else if Verb = 'attr' then
    Result := PyRepr(PyGetAttr(Ev(A[0]), A[1]))
  else if Verb = 'hints' then
    Result := Hints(A[0], False)
  else if Verb = 'hintsx' then
    Result := Hints(A[0], True)
  else if Verb = 'sorted' then
    Result := SortedRepr(Ev(A[0]))
  else if Verb = 'type' then
    Result := PyRepr(PyTypeOf(Ev(A[0])))
  else if Verb = 'isinst' then
    Result := BoolRepr(PyIsInstance(Ev(A[0]), Ev(A[1])))
  else if Verb = 'issub' then
    Result := BoolRepr(PyIsSubclass(Ev(A[0]), Ev(A[1])))
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

procedure TestModel;
begin
  TestKit.PassCount := 0;
  TestKit.FailCount := 0;
  KitRun(STEPS, @Step);
  Inc(PassCount, TestKit.PassCount);
  Inc(FailCount, TestKit.FailCount);
  PyObjectsReset;
end;

begin
  PassCount := 0;
  FailCount := 0;
  IntT := NamedType('int');
  StrT := NamedType('str');
  BoolT := NamedType('bool');
  FloatT := NamedType('float');

  CheckStr('typing.Any', ExprRepr(AnyType), 'any repr golden');
  CheckStr('', ExprOrigin(AnyType), 'any origin golden');
  Check(Length(ExprArgs(AnyType)) = 0, 'any args golden');

  CheckStr('typing.Optional[int]',
    ExprRepr(OptionalOf(IntT)), 'optional repr golden');
  CheckStr('typing.Union',
    ExprOrigin(OptionalOf(IntT)), 'optional origin golden');
  CheckStr('int, NoneType', ArgsRepr(OptionalOf(IntT)),
    'optional args golden');

  CheckStr('typing.Union[int, str]',
    ExprRepr(UnionOf([IntT, StrT])), 'union repr golden');
  CheckStr('typing.Union[int, str]',
    ExprRepr(UnionOf([IntT, StrT, IntT])), 'union dedup golden');

  CheckStr('typing.List[int]', ExprRepr(ListOf(IntT)), 'list repr golden');
  CheckStr('list', ExprOrigin(ListOf(IntT)), 'list origin golden');
  CheckStr('int', ArgsRepr(ListOf(IntT)), 'list args golden');

  CheckStr('typing.Dict[str, int]',
    ExprRepr(DictOf(StrT, IntT)), 'dict repr golden');
  CheckStr('dict', ExprOrigin(DictOf(StrT, IntT)), 'dict origin golden');
  CheckStr('str, int', ArgsRepr(DictOf(StrT, IntT)), 'dict args golden');

  CheckStr('typing.Set[str]', ExprRepr(SetOf(StrT)), 'set repr golden');
  CheckStr('typing.FrozenSet[int]',
    ExprRepr(FrozenSetOf(IntT)), 'frozenset repr golden');
  CheckStr('typing.Tuple[int, str]',
    ExprRepr(TupleOf([IntT, StrT])), 'tuple repr golden');
  CheckStr('typing.Tuple[int, ...]',
    ExprRepr(TupleVariadic(IntT)), 'tuple variadic repr golden');
  CheckStr('int, ...', ArgsRepr(TupleVariadic(IntT)),
    'tuple variadic args golden');

  CheckStr('typing.Callable[[int, str], bool]',
    ExprRepr(CallableOf([IntT, StrT], BoolT)), 'callable repr golden');
  CheckStr('collections.abc.Callable',
    ExprOrigin(CallableOf([IntT], BoolT)), 'callable origin golden');
  CheckStr('[int, str], bool',
    ArgsRepr(CallableOf([IntT, StrT], BoolT)), 'callable args golden');

  CheckStr('typing.Literal[1, 2, ''x'']',
    ExprRepr(LiteralOf([JsonInt(1), JsonInt(2),
      JsonString('x')])), 'literal repr golden');
  CheckStr('typing.Literal',
    ExprOrigin(LiteralOf([JsonInt(1)])), 'literal origin golden');

  CheckStr('typing.Annotated[int, ''meta'']',
    ExprRepr(AnnotatedOf(IntT, [JsonString('meta')])),
    'annotated repr golden');
  CheckStr('typing.Annotated',
    ExprOrigin(AnnotatedOf(IntT, [JsonString('meta')])),
    'annotated origin golden');

  CheckStr('typing.Type[int]', ExprRepr(TypeOfExpr(IntT)),
    'type repr golden');
  CheckStr('type', ExprOrigin(TypeOfExpr(IntT)), 'type origin golden');
  CheckStr('typing.ClassVar[int]',
    ExprRepr(ClassVarOf(IntT)), 'classvar repr golden');
  CheckStr('typing.Final[int]', ExprRepr(FinalOf(IntT)),
    'final repr golden');
  CheckStr('T', ExprRepr(TypeVarOf('T')), 'typevar repr golden');
  CheckStr('typing.ByteString',
    ExprRepr(SpecialFormOf('ByteString')), 'bytestring repr golden');
  CheckStr('collections.abc.ByteString',
    ExprOrigin(SpecialFormOf('ByteString')), 'bytestring origin golden');
  CheckStr('typing.Sized',
    ExprRepr(SpecialFormOf('Sized')), 'sized repr golden');
  CheckStr('typing.Iterable[int]',
    ExprRepr(IterableOf(IntT)), 'iterable repr golden');
  CheckStr('collections.abc.Iterable',
    ExprOrigin(IterableOf(IntT)), 'iterable origin golden');

  { equality }
  Check(ExprEqual(ListOf(IntT), ListOf(IntT)), 'equal lists golden');
  Check(ExprEqual(OptionalOf(IntT), UnionOf([IntT, NoneTypeExpr])),
    'optional union equal golden');
  Check(not ExprEqual(ListOf(IntT), ListOf(StrT)), 'unequal golden');

  { MatchesValue }
  Check(MatchesValue(AnyType, JsonNull), 'match any golden');
  Check(MatchesValue(IntT, JsonInt(5)), 'match int golden');
  Check(MatchesValue(IntT, JsonBool(True)), 'match bool as int golden');
  Check(not MatchesValue(IntT, JsonNumber(2.5)), 'match float not int golden');
  Check(MatchesValue(FloatT, JsonInt(5)) = False,
    'match int not float golden');
  Check(MatchesValue(FloatT, JsonNumber(2.5)), 'match float golden');
  Check(MatchesValue(StrT, JsonString('x')), 'match str golden');
  Check(MatchesValue(OptionalOf(IntT), JsonNull), 'match optional none golden');
  Check(MatchesValue(OptionalOf(IntT), JsonInt(3)), 'match optional int golden');
  Check(not MatchesValue(OptionalOf(IntT), JsonString('x')),
    'match optional mismatch golden');
  Check(MatchesValue(ListOf(IntT),
    JsonArray([JsonInt(1), JsonInt(2)])), 'match list golden');
  Check(not MatchesValue(ListOf(IntT),
    JsonArray([JsonInt(1), JsonString('x')])),
    'match list mismatch golden');
  Check(MatchesValue(DictOf(StrT, IntT),
    JsonObject(SA(['a']), [JsonInt(1)])), 'match dict golden');
  Check(not MatchesValue(DictOf(StrT, IntT),
    JsonObject(SA(['a']), [JsonString('x')])),
    'match dict mismatch golden');
  Check(MatchesValue(LiteralOf([JsonInt(1), JsonString('x')]),
    JsonString('x')), 'match literal golden');
  Check(not MatchesValue(LiteralOf([JsonInt(1)]), JsonInt(2)),
    'match literal mismatch golden');
  Check(MatchesValue(TupleVariadic(IntT),
    JsonArray([JsonInt(1), JsonInt(2), JsonInt(3)])),
    'match tuple variadic golden');
  Check(not MatchesValue(TupleOf([IntT, StrT]),
    JsonArray([JsonInt(1)])), 'match tuple len golden');
  Check(MatchesValue(SpecialFormOf('Sized'), JsonString('abc')),
    'match sized golden');
  Check(MatchesValue(AnnotatedOf(IntT, [JsonString('m')]),
    JsonInt(4)), 'match annotated golden');

  TestModel;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
