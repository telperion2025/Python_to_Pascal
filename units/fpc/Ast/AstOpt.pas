unit AstOpt;

{ AstOpt - Free Pascal port of CPython's AST optimizer.

  Translated from CPython 3.12 Python/ast_opt.c. The compiler of CPython
  runs it over the tree that the parser made, before it looks for its own
  errors and warnings: operations on constants, tuples of constants and
  indexing a constant become one Constant; "not a is b" becomes "a is not
  b"; the list or set of constants after "in" and "for" becomes a tuple or
  a frozenset; "..." % (...) becomes an f-string; __debug__ becomes True.

  The tree is the TJsonValue model of the unit Ast. The value of a folded
  Constant node is in the literal model of the unit Ast (AstLiteralEval),
  with these additions: a whole number of any size is a number of the unit
  Json, and a frozenset is an object tagged '_lit' = 'frozenset' ('items',
  in the order of the source and with items that are equal kept once).

  Adaptations:
  - The recursion limit of the C stack is not modelled.
  - In CPython folding "~True" and "~False" gives a DeprecationWarning for
    the line of the program that called compile(). Here it gives none.
  - sys.flags.optimize is not known here: Optimize is an argument. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Json;

{ _PyAST_Optimize: a copy of Tree with the constants folded; Tree itself is
  not changed. With FutureAnnotations (from __future__ import annotations)
  annotations are left as they are. Optimize is that of compile(): from 1
  on __debug__ is False. }
function AstOptimize(const Tree: TJsonValue;
  FutureAnnotations: Boolean = False; Optimize: Integer = 0): TJsonValue;

{ the value of a Constant node, folded or not }
function AstConstValue(const Node: TJsonValue): TJsonValue;
{ the name of the type of such a value }
function AstConstTypeName(const V: TJsonValue): string;
{ repr() of such a value }
function AstConstRepr(const V: TJsonValue): string;
{ == of two such values }
function AstConstEqual(const A, B: TJsonValue): Boolean;

implementation

uses
  SysUtils, BigNum, StringX, PyStr, PyOperator, Ast;

const
  { limits for the size of a folded constant }
  MAX_INT_SIZE = 128;        { bits }
  MAX_COLLECTION_SIZE = 256; { items }
  MAX_STR_SIZE = 4096;       { characters }
  MAX_TOTAL_ITEMS = 1024;    { with the items inside items }

  LIT_BYTES = 'bytes';
  LIT_FROZENSET = 'frozenset';

type
  { folding failed: the node stays as it is }
  ENoConst = class(Exception);

  TOptimizer = class
  private
    FFutureAnnotations: Boolean;
    FOptimize: Integer;
    function FoldSeq(const V: TJsonValue): TJsonValue;
    procedure FoldBody(var Node: TJsonValue);
  public
    function Fold(const N: TJsonValue): TJsonValue;
  end;

{ ---- the values of constants ---- }

{ the tag of a value that JSON has no kind for, or '' }
function TagOf(const V: TJsonValue): string;
begin
  Result := '';
  if (V.Kind = jkObject) and (Length(V.Keys) > 0) and
    (V.Keys[0] = StringX.PyValueTag) then
    Result := V.Values[0].StringValue;
end;

function Tagged(const Tag, Key: string; const V: TJsonValue): TJsonValue;
begin
  Result := Json.JsonObject([StringX.PyValueTag, Key],
    [Json.JsonString(Tag), V]);
end;

function BytesOf(const V: TJsonValue): string;
begin
  Result := V.Values[1].StringValue;
end;

function MakeBytes(const S: string): TJsonValue;
begin
  Result := Tagged(LIT_BYTES, 'v', Json.JsonString(S));
end;

function AstConstValue(const Node: TJsonValue): TJsonValue;
begin
  Result := Ast.AstConstantValue(Node);
  { a number beyond 64 bits }
  if TagOf(Result) = 'int' then
    Result := Json.JsonBigInt(Result.Values[1].StringValue);
end;

function AstConstTypeName(const V: TJsonValue): string;
begin
  Result := TagOf(V);
  if Result <> '' then
    Exit;
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt or (V.IntText <> '') then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
  else
    Result := 'tuple';
  end;
end;

function AstConstRepr(const V: TJsonValue): string;
var
  T: string;
  I: Integer;
  Items: TStringArray;
begin
  T := TagOf(V);
  if T = LIT_BYTES then
    Exit(StringX.PythonReprBytes(BytesOf(V)));
  if T = 'ellipsis' then
    Exit('Ellipsis');
  if T = LIT_FROZENSET then
  begin
    if Length(V.Values[1].Items) = 0 then
      Exit('frozenset()');
    Items := nil;
    SetLength(Items, Length(V.Values[1].Items));
    for I := 0 to High(Items) do
      Items[I] := AstConstRepr(V.Values[1].Items[I]);
    Exit('frozenset({' + PyStr.Join(', ', Items) + '})');
  end;
  if V.Kind <> jkArray then
    Exit(StringX.PythonReprOf(V));
  { a tuple }
  Items := nil;
  SetLength(Items, Length(V.Items));
  for I := 0 to High(Items) do
    Items[I] := AstConstRepr(V.Items[I]);
  Result := '(' + PyStr.Join(', ', Items);
  if Length(Items) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function AstConstEqual(const A, B: TJsonValue): Boolean;
var
  I: Integer;
begin
  if (A.Kind = jkArray) and (B.Kind = jkArray) then
  begin
    if Length(A.Items) <> Length(B.Items) then
      Exit(False);
    for I := 0 to High(A.Items) do
      if not AstConstEqual(A.Items[I], B.Items[I]) then
        Exit(False);
    Exit(True);
  end;
  Result := PyOperator.OpEq(A, B);
end;

{ isinstance(V, int): a bool is one too }
function IsInt(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or
    ((V.Kind = jkNumber) and (V.IsInt or (V.IntText <> '')));
end;

function IsBytes(const V: TJsonValue): Boolean;
begin
  Result := TagOf(V) = LIT_BYTES;
end;

{ V <> 0 for an int }
function NotZero(const V: TJsonValue): Boolean;
begin
  Result := PyOperator.OpTruth(V);
end;

{ an int as a TBigNum }
function BigOf(const V: TJsonValue): TBigNum;
begin
  if (V.Kind = jkNumber) and (V.IntText <> '') then
    Result := BigNum.BigFromString(V.IntText)
  else
    Result := BigNum.BigFromInt64(PyOperator.OpIndex(V));
end;

{ _PyLong_NumBits }
function NumBits(const V: TJsonValue): Int64;
begin
  Result := BigNum.BigBitLength(BigOf(V));
end;

{ an int that must lie between 0 and Limit; anything else cannot be folded }
function SmallCount(const V: TJsonValue; Limit: Int64): Int64;
begin
  if not BigNum.BigTryToInt64(BigOf(V), Result) or (Result < 0) or
    (Result > Limit) then
    raise ENoConst.Create('limit');
end;

{ ---- operations with limits ---- }

{ Check whether a collection does not contain too many items, with those
  inside its items: the limit less the number of items, negative for too
  many }
function CheckComplexity(const V: TJsonValue; Limit: Int64): Int64;
var
  I: Integer;
begin
  Result := Limit;
  if V.Kind <> jkArray then
    Exit;
  Result := Result - Length(V.Items);
  for I := 0 to High(V.Items) do
  begin
    if Result < 0 then
      Exit;
    Result := CheckComplexity(V.Items[I], Result);
  end;
end;

function SafeMultiply(const V, W: TJsonValue): TJsonValue;
var
  Size, N, I: Int64;
  S: string;
begin
  if IsInt(V) and IsInt(W) then
  begin
    if NotZero(V) and NotZero(W) and
      (NumBits(V) + NumBits(W) > MAX_INT_SIZE) then
      raise ENoConst.Create('limit');
  end
  else if IsInt(V) and (W.Kind = jkArray) then
  begin
    Size := Length(W.Items);
    if Size > 0 then
    begin
      N := SmallCount(V, MAX_COLLECTION_SIZE div Size);
      if (N > 0) and (CheckComplexity(W, MAX_TOTAL_ITEMS div N) < 0) then
        raise ENoConst.Create('limit');
    end;
  end
  else if IsInt(V) and ((W.Kind = jkString) or IsBytes(W)) then
  begin
    if IsBytes(W) then
      Size := Length(BytesOf(W))
    else
      Size := PyStr.Len(W.StringValue);
    N := 0;
    if Size > 0 then
      N := SmallCount(V, MAX_STR_SIZE div Size)
    else if not BigNum.BigTryToInt64(BigOf(V), N) then
      raise ENoConst.Create('OverflowError');
    if IsBytes(W) then
    begin
      S := '';
      if Size = 0 then
        N := 0;
      for I := 1 to N do
        S := S + BytesOf(W);
      Exit(MakeBytes(S));
    end;
  end
  else if IsInt(W) and
    ((V.Kind in [jkArray, jkString]) or IsBytes(V)) then
    Exit(SafeMultiply(W, V));
  { a sequence of bytes times something else is an error }
  if IsBytes(V) or IsBytes(W) then
    raise ENoConst.Create('type');
  Result := PyOperator.OpMul(V, W);
end;

function SafePower(const V, W: TJsonValue): TJsonValue;
var
  N: Int64;
begin
  if IsInt(V) and IsInt(W) and NotZero(V) and
    (BigNum.BigSign(BigOf(W)) > 0) then
  begin
    N := SmallCount(W, High(Int64));
    if NumBits(V) > MAX_INT_SIZE div N then
      raise ENoConst.Create('limit');
  end;
  Result := PyOperator.OpPow(V, W);
end;

function SafeLShift(const V, W: TJsonValue): TJsonValue;
var
  N: Int64;
begin
  if IsInt(V) and IsInt(W) and NotZero(V) and NotZero(W) then
  begin
    N := SmallCount(W, MAX_INT_SIZE);
    if NumBits(V) > MAX_INT_SIZE - N then
      raise ENoConst.Create('limit');
  end;
  Result := PyOperator.OpLShift(V, W);
end;

{ V[W] }
function GetItem(const V, W: TJsonValue): TJsonValue;
var
  N: Int64;
begin
  { only an int can be an index of a constant }
  if not IsInt(W) or not BigNum.BigTryToInt64(BigOf(W), N) then
    raise ENoConst.Create('index');
  if not IsBytes(V) then
    Exit(PyOperator.OpGetItem(V, PyOperator.IntKeyOf(N)));
  if N < 0 then
    Inc(N, Length(BytesOf(V)));
  if (N < 0) or (N >= Length(BytesOf(V))) then
    raise ENoConst.Create('index');
  Result := Json.JsonInt(Ord(BytesOf(V)[N + 1]));
end;

function UnaryValue(const Op: string; const V: TJsonValue): TJsonValue;
begin
  if Op = 'Not' then
  begin
    if IsBytes(V) then
      Result := Json.JsonBool(BytesOf(V) = '')
    else
      Result := Json.JsonBool(PyOperator.OpNot(V));
  end
  else if Op = 'Invert' then
    Result := PyOperator.OpInvert(V)
  else if Op = 'UAdd' then
    Result := PyOperator.OpPos(V)
  else
    Result := PyOperator.OpNeg(V);
end;

function BinaryValue(const Op: string; const L, R: TJsonValue): TJsonValue;
var
  A, B: Boolean;
begin
  if Op = 'Mult' then
    Exit(SafeMultiply(L, R));
  A := IsBytes(L);
  B := IsBytes(R);
  if (Op = 'Add') and A and B then
    Exit(MakeBytes(BytesOf(L) + BytesOf(R)));
  { every other operation fails for these; Mod of a text is not tried }
  if A or B or ((Op = 'Mod') and (L.Kind = jkString)) or
    (TagOf(L) = 'ellipsis') or (TagOf(R) = 'ellipsis') then
    raise ENoConst.Create('type');
  case Op of
    'Add': Result := PyOperator.OpAdd(L, R);
    'Sub': Result := PyOperator.OpSub(L, R);
    'Div': Result := PyOperator.OpTrueDiv(L, R);
    'FloorDiv': Result := PyOperator.OpFloorDiv(L, R);
    'Mod': Result := PyOperator.OpMod(L, R);
    'Pow': Result := SafePower(L, R);
    'LShift': Result := SafeLShift(L, R);
    'RShift': Result := PyOperator.OpRShift(L, R);
    'BitOr': Result := PyOperator.OpOr(L, R);
    'BitXor': Result := PyOperator.OpXor(L, R);
    'BitAnd': Result := PyOperator.OpAnd(L, R);
  else
    { no constant has the operator @ }
    raise ENoConst.Create('type');
  end;
end;

{ ---- nodes ---- }

function KindOf(const N: TJsonValue): string;
begin
  Result := '';
  if Ast.AstIsNode(N) then
    Result := Ast.AstNodeType(N);
end;

function Field(const N: TJsonValue; const Name: string): TJsonValue;
begin
  Result := Ast.AstGetField(N, Name);
end;

{ make_const: Node becomes the Constant V, at the same place }
procedure MakeConst(var Node: TJsonValue; const V: TJsonValue);
var
  C: TJsonValue;
begin
  C := Ast.AstConstant(V);
  Ast.AstCopyLocation(C, Node);
  Node := C;
end;

function HasStarred(const Elts: TJsonValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Elts.Items) do
    if KindOf(Elts.Items[I]) = 'Starred' then
      Exit(True);
end;

{ make_const_tuple: False when an item is no constant }
function ConstTuple(const Elts: TJsonValue; out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  V := StringX.PyTuple([]);
  SetLength(V.Items, Length(Elts.Items));
  for I := 0 to High(Elts.Items) do
  begin
    if KindOf(Elts.Items[I]) <> 'Constant' then
      Exit(False);
    V.Items[I] := AstConstValue(Elts.Items[I]);
  end;
  Result := True;
end;

procedure FoldUnaryOp(var Node: TJsonValue);
var
  Arg, Ops, V: TJsonValue;
  Op, Cmp: string;
begin
  Arg := Field(Node, 'operand');
  Op := KindOf(Field(Node, 'op'));
  if KindOf(Arg) <> 'Constant' then
  begin
    { fold "not" into a comparison. The other comparisons cannot be turned
      round safely, as a class can define them on their own. }
    if (Op <> 'Not') or (KindOf(Arg) <> 'Compare') then
      Exit;
    Ops := Field(Arg, 'ops');
    if Length(Ops.Items) <> 1 then
      Exit;
    case KindOf(Ops.Items[0]) of
      'Is': Cmp := 'IsNot';
      'IsNot': Cmp := 'Is';
      'In': Cmp := 'NotIn';
      'NotIn': Cmp := 'In';
    else
      Exit;
    end;
    { the node of the comparison replaces that of the "not", with its place }
    Node := Arg;
    Ast.AstSetField(Node, 'ops',
      Json.JsonArray([Ast.AstNew(Cmp, [])]));
    Exit;
  end;
  try
    V := UnaryValue(Op, AstConstValue(Arg));
  except
    on EOperatorError do
      Exit;
    on ENoConst do
      Exit;
  end;
  MakeConst(Node, V);
end;

{ parse_literal: the text up to the next format, with '%%' as one '%'; Pos
  counts from 1 }
function ParseLiteral(const Fmt: string; var P: Integer): string;
begin
  Result := '';
  while P <= Length(Fmt) do
  begin
    if Fmt[P] <> '%' then
    begin
      Result := Result + Fmt[P];
      Inc(P);
    end
    else if (P < Length(Fmt)) and (Fmt[P + 1] = '%') then
    begin
      Result := Result + '%';
      Inc(P, 2);
    end
    else
      Break;
  end;
end;

{ simple_format_arg_parse and parse_format: the FormattedValue for the format
  at P, or False when f-strings have none like it }
function ParseFormat(const Fmt: string; var P: Integer;
  const Arg: TJsonValue; out Node: TJsonValue): Boolean;
const
  MAXDIGITS = 3;
var
  Ch: Char;
  Left: Boolean;
  Spec: string;
  Width, Prec: Integer;
  SpecNode: TJsonValue;

  function NextCh: Boolean;
  begin
    Result := P <= Length(Fmt);
    if Result then
    begin
      Ch := Fmt[P];
      Inc(P);
    end;
  end;

  function Number(out N: Integer): Boolean;
  var
    Digits: Integer;
  begin
    N := 0;
    Digits := 0;
    while Ch in ['0'..'9'] do
    begin
      N := N * 10 + Ord(Ch) - Ord('0');
      if not NextCh then
        Exit(False);
      Inc(Digits);
      if Digits >= MAXDIGITS then
        Exit(False);
    end;
    Result := True;
  end;

begin
  Result := False;
  Node := Json.JsonNull;
  Left := False;
  Width := -1;
  Prec := -1;
  { the flags; only '-' matters for a text }
  repeat
    if not NextCh then
      Exit;
    if Ch = '-' then
      Left := True;
  until not (Ch in ['-', '+', ' ', '#', '0']);
  if (Ch in ['0'..'9']) and not Number(Width) then
    Exit;
  if Ch = '.' then
  begin
    if not NextCh then
      Exit;
    if not Number(Prec) then
      Exit;
  end;
  if not (Ch in ['s', 'r', 'a']) then
    Exit;
  Spec := '';
  if (not Left) and (Width > 0) then
    Spec := '>';
  if Width >= 0 then
    Spec := Spec + IntToStr(Width);
  if Prec >= 0 then
    Spec := Spec + '.' + IntToStr(Prec);
  SpecNode := Json.JsonNull;
  if Spec <> '' then
    SpecNode := Ast.AstConstant(Json.JsonString(Spec));
  Node := Ast.AstNew('FormattedValue',
    [Arg, Json.JsonInt(Ord(Ch)), SpecNode]);
  Ast.AstCopyLocation(Node, Arg);
  Result := True;
end;

{ optimize_format: "..." % (...) as a JoinedStr }
procedure OptimizeFormat(var Node: TJsonValue; const Fmt: string;
  const Elts: TJsonValue);
var
  P, Cnt: Integer;
  Lit: string;
  Seq, Part: TJsonValue;

  procedure Add(const V: TJsonValue);
  begin
    SetLength(Seq.Items, Length(Seq.Items) + 1);
    Seq.Items[High(Seq.Items)] := V;
  end;

begin
  P := 1;
  Cnt := 0;
  Seq := Json.JsonArray([]);
  while True do
  begin
    Lit := ParseLiteral(Fmt, P);
    if Lit <> '' then
      Add(Ast.AstConstant(Json.JsonString(Lit)));
    if P > Length(Fmt) then
      Break;
    { more formats than items }
    if Cnt >= Length(Elts.Items) then
      Exit;
    Inc(P);
    if not ParseFormat(Fmt, P, Elts.Items[Cnt], Part) then
      Exit;
    Inc(Cnt);
    Add(Part);
  end;
  { more items than formats }
  if Cnt < Length(Elts.Items) then
    Exit;
  Part := Ast.AstNew('JoinedStr', [Seq]);
  Ast.AstCopyLocation(Part, Node);
  Node := Part;
end;

procedure FoldBinOp(var Node: TJsonValue);
var
  L, R, LV, V: TJsonValue;
  Op: string;
begin
  L := Field(Node, 'left');
  R := Field(Node, 'right');
  if KindOf(L) <> 'Constant' then
    Exit;
  LV := AstConstValue(L);
  Op := KindOf(Field(Node, 'op'));
  if (Op = 'Mod') and (KindOf(R) = 'Tuple') and (LV.Kind = jkString) and
    not HasStarred(Field(R, 'elts')) then
  begin
    OptimizeFormat(Node, LV.StringValue, Field(R, 'elts'));
    Exit;
  end;
  if KindOf(R) <> 'Constant' then
    Exit;
  try
    V := BinaryValue(Op, LV, AstConstValue(R));
  except
    on EOperatorError do
      Exit;
    on ENoConst do
      Exit;
  end;
  MakeConst(Node, V);
end;

procedure FoldTuple(var Node: TJsonValue);
var
  V: TJsonValue;
begin
  if (KindOf(Field(Node, 'ctx')) = 'Load') and
    ConstTuple(Field(Node, 'elts'), V) then
    MakeConst(Node, V);
end;

procedure FoldSubscript(var Node: TJsonValue);
var
  Arg, Idx, V: TJsonValue;
begin
  Arg := Field(Node, 'value');
  Idx := Field(Node, 'slice');
  if (KindOf(Field(Node, 'ctx')) <> 'Load') or
    (KindOf(Arg) <> 'Constant') or (KindOf(Idx) <> 'Constant') then
    Exit;
  try
    V := AstConstValue(Arg);
    { None, numbers and Ellipsis have no items }
    if not ((V.Kind in [jkString, jkArray]) or IsBytes(V)) then
      Exit;
    V := GetItem(V, AstConstValue(Idx));
  except
    on EOperatorError do
      Exit;
    on ENoConst do
      Exit;
  end;
  MakeConst(Node, V);
end;

{ fold_iter: change a list or set of constants into a constant tuple or
  frozenset, and any other list into a tuple. Used for the right operand of
  "in" and "not in" and for what "for" goes through. }
procedure FoldIter(var Arg: TJsonValue);
var
  V, T: TJsonValue;
  I, J: Integer;
  Twice: Boolean;
begin
  if KindOf(Arg) = 'List' then
  begin
    if HasStarred(Field(Arg, 'elts')) then
      Exit;
    T := Ast.AstNew('Tuple', [Field(Arg, 'elts'), Field(Arg, 'ctx')]);
    Ast.AstCopyLocation(T, Arg);
    Arg := T;
    if ConstTuple(Field(Arg, 'elts'), V) then
      MakeConst(Arg, V);
  end
  else if (KindOf(Arg) = 'Set') and ConstTuple(Field(Arg, 'elts'), V) then
  begin
    T := Json.JsonArray([]);
    for I := 0 to High(V.Items) do
    begin
      Twice := False;
      for J := 0 to High(T.Items) do
        Twice := Twice or AstConstEqual(T.Items[J], V.Items[I]);
      if Twice then
        Continue;
      SetLength(T.Items, Length(T.Items) + 1);
      T.Items[High(T.Items)] := V.Items[I];
    end;
    MakeConst(Arg, Tagged(LIT_FROZENSET, 'items', T));
  end;
end;

{ the "iter" of a "for" and of a comprehension }
procedure FoldIterField(var Node: TJsonValue);
var
  It: TJsonValue;
begin
  It := Field(Node, 'iter');
  FoldIter(It);
  Ast.AstSetField(Node, 'iter', It);
end;

procedure FoldCompare(var Node: TJsonValue);
var
  Ops, Args: TJsonValue;
  Op: string;
begin
  Ops := Field(Node, 'ops');
  Args := Field(Node, 'comparators');
  Op := KindOf(Ops.Items[High(Ops.Items)]);
  if (Op <> 'In') and (Op <> 'NotIn') then
    Exit;
  Args.Items := Copy(Args.Items);
  FoldIter(Args.Items[High(Args.Items)]);
  Ast.AstSetField(Node, 'comparators', Args);
end;

{ ---- the walk ---- }

{ _PyAST_GetDocString: is the first statement a text? }
function HasDocString(const Body: TJsonValue): Boolean;
var
  E: TJsonValue;
begin
  if (Length(Body.Items) = 0) or (KindOf(Body.Items[0]) <> 'Expr') then
    Exit(False);
  E := Field(Body.Items[0], 'value');
  if KindOf(E) <> 'Constant' then
    Exit(False);
  Result := AstConstValue(E).Kind = jkString;
end;

{ each item of an array, folded }
function TOptimizer.FoldSeq(const V: TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Result := V;
  Result.Items := Copy(V.Items);
  for I := 0 to High(Result.Items) do
    Result.Items[I] := Fold(Result.Items[I]);
end;

{ astfold_body: a text that only folding made is no docstring, so it becomes
  an f-string }
procedure TOptimizer.FoldBody(var Node: TJsonValue);
var
  Old, Body, St, J: TJsonValue;
begin
  Old := Field(Node, 'body');
  Body := FoldSeq(Old);
  if HasDocString(Body) and not HasDocString(Old) then
  begin
    St := Body.Items[0];
    J := Ast.AstNew('JoinedStr', [Json.JsonArray([Field(St, 'value')])]);
    Ast.AstCopyLocation(J, St);
    Ast.AstSetField(St, 'value', J);
    Body.Items[0] := St;
  end;
  Ast.AstSetField(Node, 'body', Body);
end;

function TOptimizer.Fold(const N: TJsonValue): TJsonValue;
var
  K, F: string;
  I: Integer;
  WithBody: Boolean;
begin
  Result := N;
  if N.Kind = jkArray then
    Exit(FoldSeq(N));
  K := KindOf(N);
  { a plain value, and nodes with nothing to fold }
  if (K = '') or (K = 'Constant') or (K = 'FunctionType') then
    Exit;
  if K = 'Name' then
  begin
    if (Field(N, 'id').StringValue = '__debug__') and
      (KindOf(Field(N, 'ctx')) = 'Load') then
      MakeConst(Result, Json.JsonBool(FOptimize <= 0));
    Exit;
  end;
  { the parts first }
  Result.Values := Copy(N.Values);
  WithBody := (K = 'Module') or (K = 'FunctionDef') or
    (K = 'AsyncFunctionDef') or (K = 'ClassDef');
  for I := 0 to High(Result.Keys) do
  begin
    if not (Result.Values[I].Kind in [jkArray, jkObject]) then
      Continue;
    F := Result.Keys[I];
    { those of the future are texts and are not looked at }
    if FFutureAnnotations and ((F = 'annotation') or (F = 'returns')) then
      Continue;
    if WithBody and (F = 'body') then
      Continue;
    Result.Values[I] := Fold(Result.Values[I]);
  end;
  if WithBody then
    FoldBody(Result);
  { then the node itself }
  if K = 'BinOp' then
    FoldBinOp(Result)
  else if K = 'UnaryOp' then
    FoldUnaryOp(Result)
  else if K = 'Compare' then
    FoldCompare(Result)
  else if K = 'Subscript' then
    FoldSubscript(Result)
  else if K = 'Tuple' then
    FoldTuple(Result)
  else if (K = 'comprehension') or (K = 'For') then
    FoldIterField(Result);
end;

function AstOptimize(const Tree: TJsonValue;
  FutureAnnotations: Boolean; Optimize: Integer): TJsonValue;
var
  O: TOptimizer;
begin
  O := TOptimizer.Create;
  try
    O.FFutureAnnotations := FutureAnnotations;
    O.FOptimize := Optimize;
    Result := O.Fold(Tree);
  finally
    O.Free;
  end;
end;

end.
