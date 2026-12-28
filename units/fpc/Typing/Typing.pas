unit Typing;

{ Typing - Pascal port of Python's typing module (subset).

  The object model: the module typing of the PyObjects model is a
  translation of Lib/typing.py of CPython 3.12.13 over the model
  (typing_model.inc, which says how the forms are kept): the special
  forms, the aliases of the built-in and collections.abc classes,
  _GenericAlias and its Union, Callable, Literal, Annotated and
  Concatenate subclasses, types.GenericAlias and types.UnionType,
  TypeVar, ParamSpec (with P.args, P.kwargs and its substitution),
  Generic, Protocol with _ProtocolMeta's runtime checks and
  runtime_checkable, TypedDict (_TypedDictMeta, Required, NotRequired,
  is_typeddict), NamedTuple (NamedTupleMeta and the namedtuple it makes),
  overload, get_overloads, clear_overloads, TypeVarTuple with Unpack and
  *Ts, override, no_type_check, assert_never, reveal_type, ForwardRef,
  NewType, the statement type X[T] = ..., type parameters of functions
  and classes (def f[T: int, *Ts, **P], class C[T]: __type_params__, the
  base Generic[T] and the scopes of PEP 695), get_origin, get_args,
  get_type_hints, cast, assert_type and final (typing_classes.inc has
  ParamSpec, TypedDict, NamedTuple, the protocol checks and overload),
  and isinstance and issubclass with a form. Every name of
  typing.__all__ is there. src/typing_goldens.py writes the Python
  source that the model runs: typing_source.inc is the docstring and
  those defs of typing.py, typing_classes_source.inc its classes
  SupportsInt ... SupportsRound, IO, BinaryIO and TextIO,
  collections_abc_source.inc the classes of Lib/_collections_abc.py and
  contextlib_source.inc and collections_source.inc those of contextlib
  and collections that typing has aliases of. deque, defaultdict,
  OrderedDict, re.Pattern and re.Match are C classes, whose attributes
  typing_c_classes.inc lists. Linking this unit gives the model its
  modules typing, collections.abc, and, with those classes only,
  collections, contextlib and re. Deviations:
  - the forms are kinds of the model, not instances of typing's classes;
  - types.UnionType is the model's own class;
  - the deprecated ByteString gives no DeprecationWarning, and
    ChainMap.__repr__ is not wrapped by reprlib.recursive_repr;
  - a ForwardRef that is not an expression raises Ast's ESyntaxError;
  - get_type_hints takes no globalns or localns; it evaluates in the
    module first, then in the class's namespace, as CPython's swap does;
  - the metaclasses _TypedDictMeta and NamedTupleMeta make the classes
    of class statements through the model's hook for a metaclass's
    native __new__; _ProtocolMeta.__new__'s check and __init__ (the
    __protocol_attrs__) run in Protocol.__init_subclass__;
  - _allow_reckless_class_checks is true while an ABCMeta subclass check
    runs (Abc's AbcInCheck), where CPython looks at the caller's module;
    getattr_static looks into the instance's dict, then along the MRO;
  - a namedtuple made here has __new__, __repr__, _make, _replace and
    _asdict, its fields kept in the instance (no _tuplegetter
    descriptors, __getnewargs__ or indexing); TypedDict's kwargs form
    gives no DeprecationWarning;
  - P.args and P.kwargs are made once with P (CPython makes them at each
    access; they compare equal either way);
  - of two objects with the same name, a type parameter of a function in
    a class hides the class's own name; CPython can take the latter when
    the function's body uses the parameter too.

  The TTypeExpr data model below (from the 2026-12-13 port):

  Ported from CPython 3.12 Lib/typing.py documented
  behaviour: type expressions as data (Any, named types,
  Union/Optional, List/Dict/Set/FrozenSet/Tuple, Callable,
  Literal, Annotated, Type, ClassVar, Final, TypeVar and
  the Sized/ByteString special forms) with CPython repr()
  strings, get_origin()/get_args() semantics, structural
  equality, and a MatchesValue isinstance-style check
  over TJsonValue.

  Documented gaps and adaptations:
  - This is a data model, not CPython's runtime typing
    machinery: no runtime subscription of real classes,
    no Protocols, no generic alias __class_getitem__
    against Pascal classes, no cast/no_type_check
    evaluation helpers beyond MatchesValue.
  - get_origin() returns origin name strings ('list',
    'dict', 'typing.Union', 'collections.abc.Callable',
    ...) instead of class objects.
  - Tuple/Set/FrozenSet matching uses jkArray as the
    stand-in container kind (the value model has no
    tuple/set kinds); bytes matching is not supported
    (no bytes kind - jkString matches str only).
  - Callable args are represented as a single
    TArgListExpr holding the parameter types, mirroring
    CPython's get_args() shape ([params], result). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, PyErrors, PyObjects;

type
  ETypingError = class(Exception);

  TTypeExpr = class;

  TTypeExprArray = array of TTypeExpr;
  TJsonValues = array of TJsonValue;

  TTypeExpr = class
  public
    function Repr: string; virtual; abstract;
    function Origin: string; virtual;
    function Args: TTypeExprArray; virtual;
  end;

  TAnyType = class(TTypeExpr)
  public
    function Repr: string; override;
  end;

  TNeverType = class(TTypeExpr)
  public
    function Repr: string; override;
  end;

  TNamedType = class(TTypeExpr)
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function Repr: string; override;
    property Name: string read FName;
  end;

  TValueExpr = class(TTypeExpr)
  private
    FValue: TJsonValue;
  public
    constructor Create(const AValue: TJsonValue);
    function Repr: string; override;
    property Value: TJsonValue read FValue;
  end;

  TArgListExpr = class(TTypeExpr)
  private
    FItems: TTypeExprArray;
  public
    constructor Create(const AItems: TTypeExprArray);
    function Repr: string; override;
    function Args: TTypeExprArray; override;
    property Items: TTypeExprArray read FItems;
  end;

  TUnionType = class(TTypeExpr)
  private
    FMembers: TTypeExprArray;
  public
    constructor Create(const AMembers: TTypeExprArray);
    function Repr: string; override;
    function Origin: string; override;
    function Args: TTypeExprArray; override;
    property Members: TTypeExprArray read FMembers;
  end;

  TGenericType = class(TTypeExpr)
  private
    FOriginName: string;
    FOriginLabel: string;
    FArgs: TTypeExprArray;
  public
    constructor Create(const AOriginName, AOriginLabel: string;
      const AArgs: TTypeExprArray);
    function Repr: string; override;
    function Origin: string; override;
    function Args: TTypeExprArray; override;
    property OriginName: string read FOriginName;
  end;

  TCallableType = class(TTypeExpr)
  private
    FParams: TTypeExprArray;
    FRet: TTypeExpr;
  public
    constructor Create(const AParams: TTypeExprArray;
      ARet: TTypeExpr);
    function Repr: string; override;
    function Origin: string; override;
    function Args: TTypeExprArray; override;
    property Params: TTypeExprArray read FParams;
    property RetType: TTypeExpr read FRet;
  end;

  TAnnotatedType = class(TTypeExpr)
  private
    FInner: TTypeExpr;
    FMeta: array of TJsonValue;
  public
    constructor Create(AInner: TTypeExpr;
      const AMeta: array of TJsonValue);
    function Repr: string; override;
    function Origin: string; override;
    function Args: TTypeExprArray; override;
    property Inner: TTypeExpr read FInner;
    property Meta: TJsonValues read FMeta;
  end;

  TSpecialForm = class(TTypeExpr)
  private
    FName: string;
    FOriginName: string;
  public
    constructor Create(const AName, AOriginName: string);
    function Repr: string; override;
    function Origin: string; override;
  end;

  TTypeVarType = class(TTypeExpr)
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function Repr: string; override;
    property Name: string read FName;
  end;

function AnyType: TTypeExpr;
function NeverType: TTypeExpr;
function NoneTypeExpr: TTypeExpr;
function NamedType(const Name: string): TTypeExpr;
function EllipsisType: TTypeExpr;
function UnionOf(const Members: array of TTypeExpr): TTypeExpr;
function OptionalOf(Inner: TTypeExpr): TTypeExpr;
function ListOf(Inner: TTypeExpr): TTypeExpr;
function DictOf(K, V: TTypeExpr): TTypeExpr;
function SetOf(Inner: TTypeExpr): TTypeExpr;
function FrozenSetOf(Inner: TTypeExpr): TTypeExpr;
function TupleOf(const Elems: array of TTypeExpr): TTypeExpr;
function TupleVariadic(Elem: TTypeExpr): TTypeExpr;
function CallableOf(const Params: array of TTypeExpr;
  Ret: TTypeExpr): TTypeExpr;
function LiteralOf(const Values: array of TJsonValue): TTypeExpr;
function AnnotatedOf(Inner: TTypeExpr;
  const Meta: array of TJsonValue): TTypeExpr;
function TypeOfExpr(Inner: TTypeExpr): TTypeExpr;
function ClassVarOf(Inner: TTypeExpr): TTypeExpr;
function FinalOf(Inner: TTypeExpr): TTypeExpr;
function TypeVarOf(const Name: string): TTypeExpr;
function SpecialFormOf(const Name: string): TTypeExpr;
function IterableOf(Inner: TTypeExpr): TTypeExpr;
function ExprRepr(E: TTypeExpr): string;
function ExprOrigin(E: TTypeExpr): string;
function ExprArgs(E: TTypeExpr): TTypeExprArray;
function ExprEqual(A, B: TTypeExpr): Boolean;
function MatchesValue(E: TTypeExpr;
  const V: TJsonValue): Boolean;

{ ---- the object model (see the header) ---- }

{ typing as the object model runs it }
function TypingModule: TPyObj;
{ typing.get_origin(Tp) and typing.get_args(Tp) }
function TypingGetOrigin(Tp: TPyObj): TPyObj;
function TypingGetArgs(Tp: TPyObj): TPyObj;
{ typing.get_type_hints(Obj, include_extras=IncludeExtras): a dict }
function TypingGetTypeHints(Obj: TPyObj; IncludeExtras: Boolean): TPyObj;
{ types.GenericAlias(Origin, Args), Args a tuple or one argument }
function TypingGenericAlias(Origin, Args: TPyObj): TPyObj;
{ A == B for the typing forms (and values and objects of the model) }
function TypingEq(A, B: TPyObj): Boolean;

implementation

uses
  StringX, Ast, Abc;

{$I typing_classes_source.inc}
{$I collections_abc_register.inc}
{$I typing_c_classes.inc}
{$I typing_model.inc}
{$I collections_abc_source.inc}
{$I collections_source.inc}
{$I contextlib_source.inc}

{ the defaults: a plain type has neither origin nor arguments }
function TTypeExpr.Origin: string;
begin
  Result := '';
end;

function TTypeExpr.Args: TTypeExprArray;
begin
  Result := nil;
end;

function TAnyType.Repr: string;
begin
  Result := 'typing.Any';
end;

{ also written NoReturn in other places }
function TNeverType.Repr: string;
begin
  Result := 'typing.Never';
end;

{ a type that is known by its name only }
constructor TNamedType.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TNamedType.Repr: string;
begin
  Result := FName;
end;

{ a value within a type, as in Literal }
constructor TValueExpr.Create(const AValue: TJsonValue);
begin
  inherited Create;
  FValue := AValue;
end;

function TValueExpr.Repr: string;
begin
  { as Python would write the value }
  Result := PythonReprOf(FValue);
end;

{ the parameters in brackets that Callable has }
constructor TArgListExpr.Create(const AItems: TTypeExprArray);
begin
  inherited Create;
  FItems := System.Copy(AItems);
end;

function TArgListExpr.Repr: string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(FItems) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + FItems[I].Repr;
  end;
  Result := Result + ']';
end;

function TArgListExpr.Args: TTypeExprArray;
begin
  Result := System.Copy(FItems);
end;

function JoinReprs(const Items: TTypeExprArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Items[I].Repr;
  end;
end;

{ types are equal if their texts are equal }
constructor TUnionType.Create(const AMembers: TTypeExprArray);
var
  I, J: Integer;
  Dup: Boolean;
begin
  inherited Create;
  FMembers := nil;
  for I := 0 to High(AMembers) do
  begin
    Dup := False;
    for J := 0 to High(FMembers) do
      if FMembers[J].Repr = AMembers[I].Repr then
        Dup := True;
    if Dup then
      Continue;
    { a union within the union gives its members }
    if AMembers[I] is TUnionType then
    begin
      for J := 0 to High(TUnionType(AMembers[I]).FMembers) do
      begin
        SetLength(FMembers, Length(FMembers) + 1);
        FMembers[High(FMembers)] :=
          TUnionType(AMembers[I]).FMembers[J];
      end;
      Continue;
    end;
    SetLength(FMembers, Length(FMembers) + 1);
    FMembers[High(FMembers)] := AMembers[I];
  end;
end;

function TUnionType.Repr: string;
var
  I: Integer;
  NoneCount: Integer;
begin
  { X or None is shown as Optional[X] }
  if Length(FMembers) = 2 then
  begin
    NoneCount := 0;
    for I := 0 to High(FMembers) do
      if FMembers[I] is TNamedType then
        if TNamedType(FMembers[I]).Name = 'NoneType' then
          Inc(NoneCount);
    if NoneCount = 1 then
    begin
      for I := 0 to High(FMembers) do
        { the member that is not None }
        if not ((FMembers[I] is TNamedType) and
          (TNamedType(FMembers[I]).Name = 'NoneType')) then
          Exit('typing.Optional[' + FMembers[I].Repr + ']');
    end;
  end;
  Result := 'typing.Union[' + JoinReprs(FMembers) + ']';
end;

function TUnionType.Origin: string;
begin
  Result := 'typing.Union';
end;

function TUnionType.Args: TTypeExprArray;
begin
  Result := System.Copy(FMembers);
end;

{ the first name is for get_origin, the second for the text }
constructor TGenericType.Create(const AOriginName,
  AOriginLabel: string;
  const AArgs: TTypeExprArray);
begin
  inherited Create;
  FOriginName := AOriginName;
  FOriginLabel := AOriginLabel;
  FArgs := System.Copy(AArgs);
end;

function TGenericType.Repr: string;
begin
  if Length(FArgs) = 0 then
    Result := 'typing.' + FOriginLabel
  else
    Result := 'typing.' + FOriginLabel + '[' +
      JoinReprs(FArgs) + ']';
end;

function TGenericType.Origin: string;
begin
  Result := FOriginName;
end;

function TGenericType.Args: TTypeExprArray;
begin
  Result := System.Copy(FArgs);
end;

{ the parameters and the type of the result }
constructor TCallableType.Create(
  const AParams: TTypeExprArray; ARet: TTypeExpr);
begin
  inherited Create;
  FParams := System.Copy(AParams);
  FRet := ARet;
end;

function TCallableType.Repr: string;
var
  List: TArgListExpr;
begin
  List := TArgListExpr.Create(FParams);
  try
    Result := 'typing.Callable[' + List.Repr + ', ' +
      FRet.Repr + ']';
  finally
    List.Free;
  end;
end;

function TCallableType.Origin: string;
begin
  Result := 'collections.abc.Callable';
end;

function TCallableType.Args: TTypeExprArray;
var
  List: TArgListExpr;
begin
  List := TArgListExpr.Create(FParams);
  Result := nil;
  SetLength(Result, 2);
  Result[0] := List;
  Result[1] := FRet;
end;

{ a type and further data about it }
constructor TAnnotatedType.Create(AInner: TTypeExpr;
  const AMeta: array of TJsonValue);
var
  I: Integer;
begin
  inherited Create;
  FInner := AInner;
  SetLength(FMeta, Length(AMeta));
  for I := 0 to High(AMeta) do
    FMeta[I] := AMeta[I];
end;

function TAnnotatedType.Repr: string;
var
  I: Integer;
begin
  Result := 'typing.Annotated[' + FInner.Repr;
  for I := 0 to High(FMeta) do
    Result := Result + ', ' + PythonReprOf(FMeta[I]);
  Result := Result + ']';
end;

function TAnnotatedType.Origin: string;
begin
  Result := 'typing.Annotated';
end;

{ the data come after the type, as values }
function TAnnotatedType.Args: TTypeExprArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FMeta) + 1);
  Result[0] := FInner;
  for I := 0 to High(FMeta) do
    Result[I + 1] := TValueExpr.Create(FMeta[I]);
end;

{ a form without arguments }
constructor TSpecialForm.Create(const AName,
  AOriginName: string);
begin
  inherited Create;
  FName := AName;
  FOriginName := AOriginName;
end;

{ in 3.12 a class, but shown in the same way }
function TSpecialForm.Repr: string;
begin
  Result := 'typing.' + FName;
end;

function TSpecialForm.Origin: string;
begin
  Result := FOriginName;
end;

constructor TTypeVarType.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TTypeVarType.Repr: string;
begin
  Result := FName;
end;

{ ---- constructors ---- }

{ made at the first use, shared by all, freed at the end of the program }
var
  GAny: TAnyType = nil;
  GNever: TNeverType = nil;
  GNone: TNamedType = nil;
  GEllipsis: TNamedType = nil;
  GText: TNamedType = nil;

function AnyType: TTypeExpr;
begin
  if GAny = nil then
    GAny := TAnyType.Create;
  Result := GAny;
end;

function NeverType: TTypeExpr;
begin
  if GNever = nil then
    GNever := TNeverType.Create;
  Result := GNever;
end;

function NoneTypeExpr: TTypeExpr;
begin
  if GNone = nil then
    GNone := TNamedType.Create('NoneType');
  Result := GNone;
end;

function NamedType(const Name: string): TTypeExpr;
begin
  { Text is another name for str }
  if Name = 'Text' then
  begin
    if GText = nil then
      GText := TNamedType.Create('str');
    Exit(GText);
  end;
  Result := TNamedType.Create(Name);
end;

{ the three points in Tuple[X, ...] }
function EllipsisType: TTypeExpr;
begin
  if GEllipsis = nil then
    GEllipsis := TNamedType.Create('...');
  Result := GEllipsis;
end;

function UnionOf(const Members: array of TTypeExpr): TTypeExpr;
var
  Arr: TTypeExprArray;
  I: Integer;
begin
  SetLength(Arr, Length(Members));
  for I := 0 to High(Members) do
    Arr[I] := Members[I];
  Result := TUnionType.Create(Arr);
end;

{ the same as Union[X, None] }
function OptionalOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := UnionOf([Inner, NoneTypeExpr]);
end;

function ListOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('list', 'List', [Inner]);
end;

function DictOf(K, V: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('dict', 'Dict', [K, V]);
end;

function SetOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('set', 'Set', [Inner]);
end;

function FrozenSetOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('frozenset', 'FrozenSet',
    [Inner]);
end;

function TupleOf(const Elems: array of TTypeExpr): TTypeExpr;
var
  Arr: TTypeExprArray;
  I: Integer;
begin
  SetLength(Arr, Length(Elems));
  for I := 0 to High(Elems) do
    Arr[I] := Elems[I];
  Result := TGenericType.Create('tuple', 'Tuple', Arr);
end;

{ any number of elements of one type }
function TupleVariadic(Elem: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('tuple', 'Tuple',
    [Elem, EllipsisType]);
end;

{ the parameters in order, then the result }
function CallableOf(const Params: array of TTypeExpr;
  Ret: TTypeExpr): TTypeExpr;
var
  Arr: TTypeExprArray;
  I: Integer;
begin
  SetLength(Arr, Length(Params));
  for I := 0 to High(Params) do
    Arr[I] := Params[I];
  Result := TCallableType.Create(Arr, Ret);
end;

{ the values are wrapped, so that they fit among the types }
function LiteralOf(const Values: array of TJsonValue): TTypeExpr;
var
  Arr: TTypeExprArray;
  I: Integer;
begin
  SetLength(Arr, Length(Values));
  for I := 0 to High(Values) do
    Arr[I] := TValueExpr.Create(Values[I]);
  Result := TGenericType.Create('typing.Literal', 'Literal', Arr);
end;

function AnnotatedOf(Inner: TTypeExpr;
  const Meta: array of TJsonValue): TTypeExpr;
begin
  Result := TAnnotatedType.Create(Inner, Meta);
end;

function TypeOfExpr(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('type', 'Type', [Inner]);
end;

function ClassVarOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('typing.ClassVar', 'ClassVar',
    [Inner]);
end;

function FinalOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('typing.Final', 'Final',
    [Inner]);
end;

function TypeVarOf(const Name: string): TTypeExpr;
begin
  Result := TTypeVarType.Create(Name);
end;

{ only these two have an origin }
function SpecialFormOf(const Name: string): TTypeExpr;
begin
  if Name = 'ByteString' then
    Result := TSpecialForm.Create('ByteString',
      'collections.abc.ByteString')
  else if Name = 'Sized' then
    Result := TSpecialForm.Create('Sized',
      'collections.abc.Sized')
  else
    Result := TSpecialForm.Create(Name, '');
end;

function IterableOf(Inner: TTypeExpr): TTypeExpr;
begin
  Result := TGenericType.Create('collections.abc.Iterable',
    'Iterable', [Inner]);
end;

{ nil stands for None }
function ExprRepr(E: TTypeExpr): string;
begin
  if E = nil then
    Exit('None');
  Result := E.Repr;
end;

function ExprOrigin(E: TTypeExpr): string;
begin
  if E = nil then
    Exit('');
  Result := E.Origin;
end;

function ExprArgs(E: TTypeExpr): TTypeExprArray;
begin
  if E = nil then
    Exit(nil);
  Result := E.Args;
end;

{ equal texts mean equal types }
function ExprEqual(A, B: TTypeExpr): Boolean;
begin
  if (A = nil) or (B = nil) then
    Exit(A = B);
  Result := A.Repr = B.Repr;
end;

function JsonValuesEqual(A, B: TJsonValue): Boolean;
begin
  { 1 and 1.0 are equal in Python }
  if (A.Kind = jkNumber) and (B.Kind = jkNumber) then
  begin
    if A.IsInt and B.IsInt then
      Exit(A.IntValue = B.IntValue);
    if A.IsInt then
      Exit(Double(A.IntValue) = B.NumberValue);
    if B.IsInt then
      Exit(A.NumberValue = Double(B.IntValue));
    Exit(A.NumberValue = B.NumberValue);
  end;
  if A.Kind <> B.Kind then
  begin
    { True is equal to 1 }
    if (A.Kind = jkBool) and (B.Kind = jkNumber) and B.IsInt then
      Exit(Ord(A.BoolValue) = B.IntValue);
    if (B.Kind = jkBool) and (A.Kind = jkNumber) and A.IsInt then
      Exit(Ord(B.BoolValue) = A.IntValue);
    Exit(False);
  end;
  case A.Kind of
    jkNull: Result := True;
    jkBool: Result := A.BoolValue = B.BoolValue;
    jkString: Result := A.StringValue = B.StringValue;
  else
    Result := False;
  end;
end;

{ the types that JSON values can have }
function MatchesNamed(const Name: string;
  const V: TJsonValue): Boolean;
begin
  if Name = 'int' then
    { bool is a kind of int }
    Exit((V.Kind = jkNumber) and V.IsInt or (V.Kind = jkBool));
  if Name = 'float' then
    Exit((V.Kind = jkNumber) and (not V.IsInt));
  if Name = 'bool' then
    Exit(V.Kind = jkBool);
  if Name = 'str' then
    Exit(V.Kind = jkString);
  if Name = 'NoneType' then
    Exit(V.Kind = jkNull);
  if Name = 'list' then
    Exit(V.Kind = jkArray);
  if Name = 'dict' then
    Exit(V.Kind = jkObject);
  if Name = 'object' then
    Exit(True);
  Result := False;
end;

{ does the value have this type, as far as JSON can show it }
function MatchesValue(E: TTypeExpr;
  const V: TJsonValue): Boolean;
var
  Args: TTypeExprArray;
  I: Integer;
  IsVariadic: Boolean;
begin
  if E = nil then
    Exit(False);
  if E is TAnyType then
    Exit(True);
  if E is TNeverType then
    Exit(False);
  if E is TNamedType then
    Exit(MatchesNamed(TNamedType(E).Name, V));
  if E is TUnionType then
  begin
    { one member is enough }
    for I := 0 to High(TUnionType(E).Members) do
      if MatchesValue(TUnionType(E).Members[I], V) then
        Exit(True);
    Exit(False);
  end;
  if E is TAnnotatedType then
    Exit(MatchesValue(TAnnotatedType(E).Inner, V));
  if E is TValueExpr then
    Exit(JsonValuesEqual(TValueExpr(E).Value, V));
  if E is TGenericType then
  begin
    { look at the container and at each element }
    Args := TGenericType(E).Args;
    case TGenericType(E).OriginName of
      { JSON has only one kind of sequence }
      'list', 'set', 'frozenset':
        begin
          if V.Kind <> jkArray then
            Exit(False);
          if Length(Args) = 0 then
            Exit(True);
          for I := 0 to High(V.Items) do
            if not MatchesValue(Args[0], V.Items[I]) then
              Exit(False);
          Exit(True);
        end;
      'dict':
        begin
          if V.Kind <> jkObject then
            Exit(False);
          if Length(Args) < 2 then
            Exit(True);
          { all keys and all values }
          for I := 0 to High(V.Keys) do
          begin
            if not MatchesValue(Args[0],
              JsonString(V.Keys[I])) then
              Exit(False);
            if not MatchesValue(Args[1], V.Values[I]) then
              Exit(False);
          end;
          Exit(True);
        end;
      'tuple':
        begin
          if V.Kind <> jkArray then
            Exit(False);
          { the form with the three points }
          IsVariadic := (Length(Args) = 2) and
            (Args[1] is TNamedType) and
            (TNamedType(Args[1]).Name = '...');
          if IsVariadic then
          begin
            for I := 0 to High(V.Items) do
              if not MatchesValue(Args[0], V.Items[I]) then
                Exit(False);
            Exit(True);
          end;
          { one type for each element }
          if Length(V.Items) <> Length(Args) then
            Exit(False);
          for I := 0 to High(Args) do
            if not MatchesValue(Args[I], V.Items[I]) then
              Exit(False);
          Exit(True);
        end;
      { one of the values }
      'typing.Literal':
        begin
          for I := 0 to High(Args) do
            if (Args[I] is TValueExpr) and
              JsonValuesEqual(TValueExpr(Args[I]).Value, V) then
              Exit(True);
          Exit(False);
        end;
      { anything that a for loop can go through }
      'collections.abc.Iterable':
        Exit((V.Kind = jkArray) or (V.Kind = jkString) or
          (V.Kind = jkObject));
    end;
    Exit(False);
  end;
  if E is TSpecialForm then
  begin
    { anything that has a length }
    if TSpecialForm(E).Origin = 'collections.abc.Sized' then
      Exit((V.Kind = jkArray) or (V.Kind = jkObject) or
        (V.Kind = jkString));
    Exit(False);
  end;
  Result := False;
end;

{ the source of both modules, loaded when first needed }
initialization
  PyRegisterModuleSource('collections.abc', '_collections_abc.py',
    COLLECTIONS_ABC_SOURCE, @AbcAfterLoad);
  PyObjects.PyRegisterModuleSource('collections', 'collections/__init__.py',
    COLLECTIONS_SOURCE, @CollectionsAfterLoad);
  PyObjects.PyRegisterModuleSource('contextlib', 'contextlib.py',
    CONTEXTLIB_SOURCE, @ContextlibAfterLoad);
  PyObjects.PyRegisterModuleSource('re', 're/__init__.py', '',
    @AddCClasses);
  PyRegisterModuleSource('typing', 'typing.py', TYPING_SOURCE,
    @TypingAfterLoad);
  { lets the object model handle X[...], X | Y and bases of classes }
  PyTypingSubscript := @TypingSubscript;
  PyTypingOr := @TypingOr;
  PyTypingIter := @TypingIter;
  PyMroEntries := @TypingMroEntries;
  PyTypingTypeAlias := @TypingTypeAlias;
  PyTypingTypeParams := @TypingTypeParams;
  PyTypingGenericBase := @TypingGenericBase;
  Abc.AbcFormCheck := @TypingFormCheck;
  GAny := nil;
  GNever := nil;
  GNone := nil;
  GEllipsis := nil;
  GText := nil;

finalization
  GAny.Free;
  GNever.Free;
  GNone.Free;
  GEllipsis.Free;
  GText.Free;

end.
