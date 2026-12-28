unit SymbolicX;

{ SymbolicX - symbolic algebra after the Python package sympy (ported from
  its version 1.14.0, Copyright (c) 2006-2023 SymPy Development Team, BSD
  licence, LICENSE-sympy.txt; units/extras).

  This unit has the expressions themselves: numbers without rounding,
  symbols, sums, products, powers and functions; reading and writing them
  as text, putting values in, derivatives, and values as Double. The rest is
  in the units beside it:

    SymbolicPolys       Expand, Factor, Cancel, Together, Apart, ...
    SymbolicSimplify    Simplify, TrigSimp, ...
    SymbolicSolvers     Solve, SolveSystem, NRoots
    SymbolicIntegrals   Integrate, also between limits

    uses SymbolicX, SymbolicIntegrals;
    var X, F: TExpr;
    begin
      X := SymbolicX.Symbol('x');
      F := X ** 2 * SymbolicX.Sin(X);
      WriteLn(SymbolicX.Diff(F, X).ToString);     x**2*cos(x) + 2*x*sin(x)
      WriteLn(SymbolicIntegrals.Integrate(F, X).ToString);

  A TExpr is a value: it never changes, may be copied freely and needs no
  Free. The operators + - * / ** build expressions, also with whole numbers;
  there is none for Double, so that 1/2 (a Double in Pascal) is not taken by
  accident: write Rational(1, 2) or ParseExpr('1/2'). = tells whether two
  expressions are written the same, as == does in sympy, not whether they
  have the same value (SymbolicSimplify.SameValue).

  Sums, products, powers and functions are put in order when they are made,
  as sympy does it (Add.flatten, Mul.flatten, Pow, the eval of the
  functions), and ToString writes what str() gives in Python.

  Differences: numbers are whole numbers and fractions; 0.5 in a text is
  1/2, there are no rounded numbers (Float). A symbol can be real,
  positive, negative or a whole number; the other assumptions of sympy are
  missing. So are undefined functions f(x), matrices, sets, limits and
  series. The derivative of Abs(x) is sign(x), also when x is not known to be
  real. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, BigNum, Fractions, CMath;

type
  ESymbolicError = class(EArgumentException);
  { a text that is no expression }
  EExprParseError = class(ESymbolicError);

  { ekConstant: pi, E, I, oo, -oo, zoo and nan }
  TExprKind = (ekNumber, ekConstant, ekSymbol, ekPow, ekMul, ekAdd,
    ekIntegral, ekFunction);

  { what is known about a symbol. saPositive and saNegative mean real too,
    and so does saInteger }
  TAssumption = (saReal, saPositive, saNegative, saInteger);
  TAssumptions = set of TAssumption;

  { the signs that a value can have; sgOther: it is not real }
  TSign = (sgNegative, sgZero, sgPositive, sgOther);
  TSigns = set of TSign;

  TExprNode = class;
  IExprNode = interface
    function Node: TExprNode;
  end;

  TExpr = record
  private
    FNode: IExprNode;
  public
    function Kind: TExprKind;
    { of a symbol, a constant or a function; '' otherwise }
    function Name: string;
    { of a number; ESymbolicError for anything else }
    function Value: TFraction;
    { the parts: of a power the base and the exponent }
    function ArgCount: Integer;
    function Arg(I: Integer): TExpr;
    { str() of sympy }
    function ToString: string;
    function IsZero: Boolean;
    function IsOne: Boolean;
    { a number of any kind; IsInteger: a whole number }
    function IsNumber: Boolean;
    function IsInteger: Boolean;
    function IsAdd: Boolean;
    function IsMul: Boolean;
    function IsPow: Boolean;
    function IsSymbol: Boolean;
    { the function AName }
    function IsFunction(const AName: string): Boolean;
    { the constant AName }
    function IsConstant(const AName: string): Boolean;
    class operator := (V: Int64): TExpr;
    class operator + (const A, B: TExpr): TExpr;
    class operator - (const A, B: TExpr): TExpr;
    class operator * (const A, B: TExpr): TExpr;
    class operator / (const A, B: TExpr): TExpr;
    class operator ** (const A, B: TExpr): TExpr;
    class operator - (const A: TExpr): TExpr;
    class operator = (const A, B: TExpr): Boolean;
    class operator <> (const A, B: TExpr): Boolean;
  end;
  TExprArray = array of TExpr;

  { what is behind a TExpr; for the units of this directory }
  TExprNode = class(TInterfacedObject, IExprNode)
  public
    Kind: TExprKind;
    Number: TFraction;
    Name: string;
    Assumptions: TAssumptions;
    Args: TExprArray;
    Hash: UInt32;
    { there is a symbol inside }
    HasSymbols: Boolean;
    { found once, then kept }
    Signs: TSigns;
    SignsKnown: Boolean;
    function Node: TExprNode;
  end;

{ ---- making expressions ---- }

function Symbol(const Name: string; Assumptions: TAssumptions = []): TExpr;
{ symbols('x y z') }
function Symbols(const Names: string; Assumptions: TAssumptions = []):
  TExprArray;
function Whole(V: Int64): TExpr;
function Rational(P, Q: Int64): TExpr;
function Number(const V: TFraction): TExpr; overload;
function Number(const V: TBigNum): TExpr; overload;
{ sympify: a text as in Python; ^ means ** too. Symbols takes the place of
  the names in the text, others become symbols without assumptions }
function ParseExpr(const S: string): TExpr; overload;
function ParseExpr(const S: string; const Known: array of TExpr): TExpr;
  overload;

function Pi: TExpr;
{ the number e }
function E: TExpr;
{ the square root of -1 }
function I: TExpr;
{ oo, -oo, zoo (infinite in no direction) and nan }
function Infinity: TExpr;
function NegativeInfinity: TExpr;
function ComplexInfinity: TExpr;
function NotANumber: TExpr;

{ Add(*args), Mul(*args) and Pow }
function AddOf(const Terms: array of TExpr): TExpr;
function MulOf(const Factors: array of TExpr): TExpr;
function PowOf(const Base, Exponent: TExpr): TExpr;

function Sqrt(const X: TExpr): TExpr;
function Exp(const X: TExpr): TExpr;
function Log(const X: TExpr): TExpr;
function Sin(const X: TExpr): TExpr;
function Cos(const X: TExpr): TExpr;
function Tan(const X: TExpr): TExpr;
function Cot(const X: TExpr): TExpr;
function Sec(const X: TExpr): TExpr;
function Csc(const X: TExpr): TExpr;
function Asin(const X: TExpr): TExpr;
function Acos(const X: TExpr): TExpr;
function Atan(const X: TExpr): TExpr;
function Sinh(const X: TExpr): TExpr;
function Cosh(const X: TExpr): TExpr;
function Tanh(const X: TExpr): TExpr;
function Coth(const X: TExpr): TExpr;
function Asinh(const X: TExpr): TExpr;
function Acosh(const X: TExpr): TExpr;
function Atanh(const X: TExpr): TExpr;
function Abs(const X: TExpr): TExpr;
function Sign(const X: TExpr): TExpr;
function Erf(const X: TExpr): TExpr;
{ one of the functions above by its name in sympy ('sin') }
function Func(const Name: string; const X: TExpr): TExpr;
function IsFunctionName(const Name: string): Boolean;

{ ---- using them ---- }

{ the derivative by the symbol X, N times }
function Diff(const F, X: TExpr; N: Integer = 1): TExpr;
{ subs: Old, which can be any expression, becomes New }
function Subs(const F, Old, New: TExpr): TExpr; overload;
{ all at once: x and y can change places }
function Subs(const F: TExpr; const Old, New: array of TExpr): TExpr;
  overload;
{ the value as a Double; ESymbolicError when a symbol is left or the value is
  not real }
function Evaluate(const F: TExpr): Double; overload;
function Evaluate(const F, X: TExpr; V: Double): Double; overload;
function Evaluate(const F: TExpr; const X: array of TExpr;
  const V: array of Double): Double; overload;
{ the same for complex values }
function EvaluateComplex(const F: TExpr): TComplex; overload;
function EvaluateComplex(const F: TExpr; const X: array of TExpr;
  const V: array of TComplex): TComplex; overload;
{ free_symbols, in the order of their names }
function FreeSymbols(const F: TExpr): TExprArray;
{ whether Part is somewhere in F }
function Has(const F, Part: TExpr): Boolean;
function HasFunction(const F: TExpr; const Name: string): Boolean;
{ count_ops: how many operations F is written with }
function CountOps(const F: TExpr): Integer;

{ ---- for the units of this directory ---- }

function SignsOf(const F: TExpr): TSigns;
function IsPositive(const F: TExpr): Boolean;
function IsReal(const F: TExpr): Boolean;
function IsWhole(const F: TExpr): Boolean;
{ no symbols inside }
function IsConstantExpr(const F: TExpr): Boolean;
{ as they are, without putting them in order }
function RawAdd(const Terms: array of TExpr): TExpr;
function RawMul(const Factors: array of TExpr): TExpr;
function RawPow(const Base, Exponent: TExpr): TExpr;
function RawFunc(const Name: string; const X: TExpr): TExpr;
{ Integral(F, X) and Integral(F, (X, A, B)) }
function RawIntegral(const F, X: TExpr): TExpr; overload;
function RawIntegral(const F, X, A, B: TExpr): TExpr; overload;
{ _keep_coeff: C*F without multiplying a sum out }
function KeepCoeff(const C, F: TExpr): TExpr;
{ the number in front, and the rest. var, not out: F may be the variable that
  takes the result, and FPC would empty it first }
procedure AsCoeffMul(const F: TExpr; var Coeff, Rest: TExpr);
{ as_base_exp: also of exp(x), which is E to the power of x }
procedure AsBaseExp(const F: TExpr; var Base, Exponent: TExpr);
{ the terms of a sum, the factors of a product; one if it is none }
function TermsOf(const F: TExpr): TExprArray;
function FactorsOf(const F: TExpr): TExprArray;
{ make F again with other parts }
function Rebuild(const F: TExpr; const NewArgs: TExprArray): TExpr;
{ whether - can be taken out: x - y or y - x, but not both }
function CouldExtractMinus(const F: TExpr): Boolean;
{ Basic.compare, and the order in which sympy writes (sort_key) }
function CompareExpr(const A, B: TExpr): Integer;
function SortKeyCompare(const A, B: TExpr): Integer;
procedure AppendExpr(var List: TExprArray; const F: TExpr);
{ the exact sine and cosine rules etc. are off for a part of F: replaces every
  part for which Map gives True }
type
  TExprMap = function(const F: TExpr; out R: TExpr): Boolean;
function MapExpr(const F: TExpr; Map: TExprMap): TExpr;

implementation

uses
  Math, MathX;

const
  ALL_SIGNS = [sgNegative, sgZero, sgPositive, sgOther];
  REAL_SIGNS = [sgNegative, sgZero, sgPositive];
  { a number with more digits than this would only fill the memory }
  MAX_POWER_BITS = 4000000;

var
  { made once: they are used all the time }
  CZero, COne, CMinusOne, CHalf, CTwo, CPiConst, CEConst, CIConst, CInf,
    CNegInf, CZoo, CNan: TExpr;

{ ---- nodes ---- }

function TExprNode.Node: TExprNode;
begin
  Result := Self;
end;

{ the node behind an expression. A TExpr that was never set is 0 }
function N(const F: TExpr): TExprNode; inline;
begin
  if F.FNode = nil then
    Result := CZero.FNode.Node
  else
    Result := F.FNode.Node;
end;

{ FNV-1a, 32 bits }
{$PUSH}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
procedure HashAdd(var H: UInt32; V: UInt32); inline;
begin
  H := UInt32((UInt64(H xor V) * 16777619) and $FFFFFFFF);
end;

procedure HashText(var H: UInt32; const S: string);
var
  K: Integer;
begin
  for K := 1 to Length(S) do
    HashAdd(H, Ord(S[K]));
end;
{$POP}

function MakeNode(Kind: TExprKind; const Name: string;
  const Args: array of TExpr): TExprNode;
var
  K: Integer;
begin
  Result := TExprNode.Create;
  Result.Kind := Kind;
  Result.Name := Name;
  Result.HasSymbols := Kind = ekSymbol;
  Result.Hash := 2166136261;
  HashAdd(Result.Hash, Ord(Kind));
  HashText(Result.Hash, Name);
  SetLength(Result.Args, Length(Args));
  for K := 0 to High(Args) do
  begin
    Result.Args[K] := Args[K];
    if Args[K].FNode = nil then
      Result.Args[K] := CZero;
    HashAdd(Result.Hash, N(Args[K]).Hash);
    if N(Args[K]).HasSymbols then
      Result.HasSymbols := True;
  end;
end;

function Wrap(Node: TExprNode): TExpr; inline;
begin
  Result.FNode := Node;
end;

function Number(const V: TFraction): TExpr;
var
  Node: TExprNode;
  K: Integer;
begin
  Node := MakeNode(ekNumber, '', []);
  Node.Number := V;
  for K := 0 to High(V.Num.Limbs) do
    HashAdd(Node.Hash, V.Num.Limbs[K]);
  HashAdd(Node.Hash, Ord(V.Num.Negative));
  for K := 0 to High(V.Den.Limbs) do
    HashAdd(Node.Hash, V.Den.Limbs[K]);
  Result := Wrap(Node);
end;

function Number(const V: TBigNum): TExpr;
begin
  Result := Number(Fractions.FractionBig(V, BigNum.BigFromInt64(1)));
end;

function Whole(V: Int64): TExpr;
begin
  { the usual ones are there already; not while they are being made }
  if (V = 0) and (CZero.FNode <> nil) then
    Exit(CZero);
  if (V = 1) and (COne.FNode <> nil) then
    Exit(COne);
  if (V = -1) and (CMinusOne.FNode <> nil) then
    Exit(CMinusOne);
  if (V = 2) and (CTwo.FNode <> nil) then
    Exit(CTwo);
  Result := Number(Fractions.FractionInt(V));
end;

function Rational(P, Q: Int64): TExpr;
begin
  if Q = 0 then
    if P = 0 then
      Exit(CNan)
    else
      Exit(CZoo);
  Result := Number(Fractions.FractionInt(P, Q));
end;

function Symbol(const Name: string; Assumptions: TAssumptions): TExpr;
var
  Node: TExprNode;
  A: TAssumption;
begin
  if Name = '' then
    raise ESymbolicError.Create('a symbol needs a name');
  if (saPositive in Assumptions) and (saNegative in Assumptions) then
    raise ESymbolicError.Create('a symbol cannot be positive and negative');
  if Assumptions <> [] then
    Include(Assumptions, saReal);
  Node := MakeNode(ekSymbol, Name, []);
  Node.Assumptions := Assumptions;
  for A := Low(TAssumption) to High(TAssumption) do
    if A in Assumptions then
      HashAdd(Node.Hash, Ord(A) + 1);
  Result := Wrap(Node);
end;

function Symbols(const Names: string; Assumptions: TAssumptions):
  TExprArray;
var
  K, Start: Integer;
begin
  Result := nil;
  Start := 0;
  for K := 1 to Length(Names) + 1 do
    if (K > Length(Names)) or (Names[K] in [' ', ',', #9]) then
    begin
      if Start > 0 then
        AppendExpr(Result, Symbol(Copy(Names, Start, K - Start),
          Assumptions));
      Start := 0;
    end
    else if Start = 0 then
      Start := K;
end;

function Pi: TExpr;
begin
  Result := CPiConst;
end;

function E: TExpr;
begin
  Result := CEConst;
end;

function I: TExpr;
begin
  Result := CIConst;
end;

function Infinity: TExpr;
begin
  Result := CInf;
end;

function NegativeInfinity: TExpr;
begin
  Result := CNegInf;
end;

function ComplexInfinity: TExpr;
begin
  Result := CZoo;
end;

function NotANumber: TExpr;
begin
  Result := CNan;
end;

procedure AppendExpr(var List: TExprArray; const F: TExpr);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := F;
end;

{ ---- TExpr ---- }

function TExpr.Kind: TExprKind;
begin
  Result := N(Self).Kind;
end;

function TExpr.Name: string;
begin
  Result := N(Self).Name;
end;

function TExpr.Value: TFraction;
begin
  if N(Self).Kind <> ekNumber then
    raise ESymbolicError.Create(ToString + ' is not a number');
  Result := N(Self).Number;
end;

function TExpr.ArgCount: Integer;
begin
  Result := Length(N(Self).Args);
end;

function TExpr.Arg(I: Integer): TExpr;
begin
  if (I < 0) or (I >= Length(N(Self).Args)) then
    raise ESymbolicError.CreateFmt('there is no part %d', [I]);
  Result := N(Self).Args[I];
end;

function TExpr.IsZero: Boolean;
begin
  Result := (Kind = ekNumber) and (Length(N(Self).Number.Num.Limbs) = 0);
end;

{ whether a whole number is 1, or -1 when Negative }
function IsUnit(const V: TBigNum; Negative: Boolean): Boolean; inline;
begin
  Result := (Length(V.Limbs) = 1) and (V.Limbs[0] = 1) and
    (V.Negative = Negative);
end;

function TExpr.IsOne: Boolean;
begin
  Result := (Kind = ekNumber) and IsUnit(N(Self).Number.Num, False) and
    IsUnit(N(Self).Number.Den, False);
end;

function IsMinusOne(const F: TExpr): Boolean;
begin
  Result := (F.Kind = ekNumber) and IsUnit(N(F).Number.Num, True) and
    IsUnit(N(F).Number.Den, False);
end;

function TExpr.IsNumber: Boolean;
begin
  Result := Kind = ekNumber;
end;

function TExpr.IsInteger: Boolean;
begin
  Result := (Kind = ekNumber) and IsUnit(N(Self).Number.Den, False);
end;

function TExpr.IsAdd: Boolean;
begin
  Result := Kind = ekAdd;
end;

function TExpr.IsMul: Boolean;
begin
  Result := Kind = ekMul;
end;

function TExpr.IsPow: Boolean;
begin
  Result := Kind = ekPow;
end;

function TExpr.IsSymbol: Boolean;
begin
  Result := Kind = ekSymbol;
end;

function TExpr.IsFunction(const AName: string): Boolean;
begin
  Result := (Kind = ekFunction) and (N(Self).Name = AName);
end;

function TExpr.IsConstant(const AName: string): Boolean;
begin
  Result := (Kind = ekConstant) and (N(Self).Name = AName);
end;

class operator TExpr.:= (V: Int64): TExpr;
begin
  Result := Whole(V);
end;

class operator TExpr.+ (const A, B: TExpr): TExpr;
begin
  Result := AddOf([A, B]);
end;

class operator TExpr.- (const A, B: TExpr): TExpr;
var
  M: TExpr;
begin
  M := MulOf([CMinusOne, B]);
  Result := AddOf([A, M]);
end;

class operator TExpr.* (const A, B: TExpr): TExpr;
begin
  Result := MulOf([A, B]);
end;

class operator TExpr./ (const A, B: TExpr): TExpr;
var
  P: TExpr;
begin
  P := PowOf(B, CMinusOne);
  if A.IsOne then
    Result := P
  else
    Result := MulOf([A, P]);
end;

class operator TExpr.** (const A, B: TExpr): TExpr;
begin
  Result := PowOf(A, B);
end;

class operator TExpr.- (const A: TExpr): TExpr;
begin
  Result := MulOf([CMinusOne, A]);
end;

function SameNodes(A, B: TExprNode): Boolean;
var
  K: Integer;
begin
  if A = B then
    Exit(True);
  if (A.Hash <> B.Hash) or (A.Kind <> B.Kind) or
    (A.Assumptions <> B.Assumptions) or (Length(A.Args) <> Length(B.Args))
    or (A.Name <> B.Name) then
    Exit(False);
  if A.Kind = ekNumber then
    Exit(Fractions.FractionEqual(A.Number, B.Number));
  for K := 0 to High(A.Args) do
    if not SameNodes(N(A.Args[K]), N(B.Args[K])) then
      Exit(False);
  Result := True;
end;

class operator TExpr.= (const A, B: TExpr): Boolean;
begin
  Result := SameNodes(N(A), N(B));
end;

class operator TExpr.<> (const A, B: TExpr): Boolean;
begin
  Result := not SameNodes(N(A), N(B));
end;

{ ---- raw nodes ---- }

function RawAdd(const Terms: array of TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekAdd, '', Terms));
end;

function RawMul(const Factors: array of TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekMul, '', Factors));
end;

function RawPow(const Base, Exponent: TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekPow, '', [Base, Exponent]));
end;

function RawFunc(const Name: string; const X: TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekFunction, Name, [X]));
end;

function RawIntegral(const F, X: TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekIntegral, '', [F, X]));
end;

function RawIntegral(const F, X, A, B: TExpr): TExpr;
begin
  Result := Wrap(MakeNode(ekIntegral, '', [F, X, A, B]));
end;

function Constant(const Name: string): TExpr;
begin
  Result := Wrap(MakeNode(ekConstant, Name, []));
end;

function IsConstantExpr(const F: TExpr): Boolean;
begin
  Result := not N(F).HasSymbols;
end;

{ ---- numbers, with the infinities ---- }

{ oo, -oo and nan are numbers for sympy }
function IsInfinite(const F: TExpr): Boolean;
begin
  Result := F.IsConstant('oo') or F.IsConstant('-oo');
end;

function IsNumeric(const F: TExpr): Boolean;
begin
  Result := (F.Kind = ekNumber) or IsInfinite(F) or F.IsConstant('nan') or
    F.IsConstant('zoo');
end;

{ -1, 0 or 1 for a number, oo and -oo }
function NumberSign(const F: TExpr): Integer;
begin
  if F.Kind = ekNumber then
    Result := BigNum.BigSign(N(F).Number.Num)
  else if F.IsConstant('-oo') then
    Result := -1
  else
    Result := 1;
end;

function NumAdd(const A, B: TExpr): TExpr;
begin
  if (A.Kind = ekNumber) and (B.Kind = ekNumber) then
  begin
    if A.IsZero then
      Exit(B);
    if B.IsZero then
      Exit(A);
    Exit(Number(Fractions.FractionAdd(N(A).Number, N(B).Number)));
  end;
  if A.IsConstant('nan') or B.IsConstant('nan') then
    Exit(CNan);
  if A.Kind = ekNumber then
    Exit(B);
  if B.Kind = ekNumber then
    Exit(A);
  { two infinities }
  if (A = B) and not A.IsConstant('zoo') then
    Result := A
  else
    Result := CNan;
end;

function NumMul(const A, B: TExpr): TExpr;
begin
  if (A.Kind = ekNumber) and (B.Kind = ekNumber) then
  begin
    if A.IsOne then
      Exit(B);
    if B.IsOne then
      Exit(A);
    Exit(Number(Fractions.FractionMul(N(A).Number, N(B).Number)));
  end;
  if A.IsConstant('nan') or B.IsConstant('nan') or A.IsZero or B.IsZero then
    Exit(CNan);
  if A.IsConstant('zoo') or B.IsConstant('zoo') then
    Exit(CZoo);
  if NumberSign(A) * NumberSign(B) > 0 then
    Result := CInf
  else
    Result := CNegInf;
end;

{ a power with a whole exponent. An error when it would be too large }
function NumPower(const B: TFraction; const Exponent: TBigNum): TFraction;
var
  K: Int64;
begin
  if not BigNum.BigTryToInt64(Exponent, K) or
    (Double(System.Abs(Double(K))) * Double(Math.Max(
    BigNum.BigBitLength(B.Num), BigNum.BigBitLength(B.Den)) - 1) >
    MAX_POWER_BITS) then
    if (BigNum.BigBitLength(B.Num) > 1) or
      (BigNum.BigBitLength(B.Den) > 1) then
      raise ESymbolicError.Create('the number is too large')
    else
    begin
      { 1 or -1, or 0 }
      Result := B;
      if (Length(Exponent.Limbs) = 0) or not Odd(Exponent.Limbs[0]) then
        Result := Fractions.FractionMul(B, B);
      Exit;
    end;
  Result := Fractions.FractionPow(B, K);
end;

{ ---- order ---- }

function BigCmp(const A, B: TBigNum): Integer; inline;
begin
  Result := BigNum.BigCompare(A, B);
end;

{ the place of the class in ordering_of_classes; 100 when it is not there }
function ClassRank(const F: TExpr): Integer;
begin
  Result := 100;
  case F.Kind of
    ekNumber:
      if F.IsZero then
        Result := 0
      else if F.IsOne then
        Result := 1
      else if F = CHalf then
        Result := 2
      else if IsMinusOne(F) then
        Result := 5
      else if F.IsInteger then
        Result := 7
      else
        Result := 8;
    ekConstant:
      case F.Name of
        'oo': Result := 3;
        'nan': Result := 4;
        '-oo': Result := 6;
        'E': Result := 10;
        'pi': Result := 11;
        'I': Result := 12;
      end;
    ekSymbol: Result := 13;
    ekPow: Result := 15;
    ekMul: Result := 16;
    ekAdd: Result := 17;
    ekIntegral: Result := 19;
    ekFunction:
      if F.Name = 'Abs' then
        Result := 20;
  end;
end;

function CompareExpr(const A, B: TExpr): Integer;
var
  K: Integer;
  NA, NB: TExprNode;
begin
  NA := N(A);
  NB := N(B);
  if NA = NB then
    Exit(0);
  Result := ClassRank(A) - ClassRank(B);
  if Result <> 0 then
    Exit;
  if A.Kind = ekNumber then
  begin
    Result := BigCmp(NA.Number.Num, NB.Number.Num);
    if Result = 0 then
      Result := BigCmp(NA.Number.Den, NB.Number.Den);
    Exit;
  end;
  Result := CompareStr(NA.Name, NB.Name);
  if Result <> 0 then
    Exit;
  if A.Kind = ekSymbol then
    Exit(Integer(NA.Assumptions) - Integer(NB.Assumptions));
  Result := Length(NA.Args) - Length(NB.Args);
  if Result <> 0 then
    Exit;
  for K := 0 to High(NA.Args) do
  begin
    Result := CompareExpr(NA.Args[K], NB.Args[K]);
    if Result <> 0 then
      Exit;
  end;
end;

type
  TExprCompare = function(const A, B: TExpr): Integer;

{ merge sort: equal ones keep their order }
procedure SortExprs(var List: TExprArray; Compare: TExprCompare);
var
  Temp: TExprArray;

  procedure Sort(Lo, Hi: Integer);
  var
    Mid, P, Q, K: Integer;
    V: TExpr;
  begin
    if Hi - Lo < 8 then
    begin
      for P := Lo + 1 to Hi do
      begin
        V := List[P];
        Q := P - 1;
        while (Q >= Lo) and (Compare(List[Q], V) > 0) do
        begin
          List[Q + 1] := List[Q];
          Dec(Q);
        end;
        List[Q + 1] := V;
      end;
      Exit;
    end;
    Mid := (Lo + Hi) div 2;
    Sort(Lo, Mid);
    Sort(Mid + 1, Hi);
    for K := Lo to Hi do
      Temp[K] := List[K];
    P := Lo;
    Q := Mid + 1;
    for K := Lo to Hi do
      if (P <= Mid) and ((Q > Hi) or (Compare(Temp[P], Temp[Q]) <= 0)) then
      begin
        List[K] := Temp[P];
        Inc(P);
      end
      else
      begin
        List[K] := Temp[Q];
        Inc(Q);
      end;
  end;

begin
  SetLength(Temp, Length(List));
  Sort(0, High(List));
end;

{ ---- taking expressions apart ---- }

function SliceFrom(const List: TExprArray; First: Integer): TExprArray;
var
  K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(List) - First);
  for K := First to High(List) do
    Result[K - First] := List[K];
end;

procedure AsCoeffMul(const F: TExpr; var Coeff, Rest: TExpr);
var
  Args: TExprArray;
  This: TExpr;
begin
  { F may be the same variable as Coeff or Rest }
  This := F;
  if This.Kind = ekNumber then
  begin
    Coeff := This;
    Rest := COne;
    Exit;
  end;
  Coeff := COne;
  if This.Kind = ekMul then
  begin
    Args := N(This).Args;
    if IsNumeric(Args[0]) and not Args[0].IsConstant('zoo') then
    begin
      Coeff := Args[0];
      if Length(Args) = 2 then
        Rest := Args[1]
      else
        Rest := RawMul(SliceFrom(Args, 1));
      Exit;
    end;
  end;
  Rest := This;
end;

procedure AsBaseExp(const F: TExpr; var Base, Exponent: TExpr);
var
  This: TExpr;
begin
  This := F;
  if This.Kind = ekPow then
  begin
    Base := N(This).Args[0];
    Exponent := N(This).Args[1];
    { (1/2)**x is 2**(-x) }
    if (Base.Kind = ekNumber) and IsUnit(N(Base).Number.Num, False) and
      not IsUnit(N(Base).Number.Den, False) then
    begin
      Base := Number(N(Base).Number.Den);
      Exponent := MulOf([CMinusOne, Exponent]);
    end;
  end
  else if This.IsFunction('exp') then
  begin
    Base := CEConst;
    Exponent := N(This).Args[0];
  end
  else
  begin
    Base := This;
    Exponent := COne;
  end;
end;

function TermsOf(const F: TExpr): TExprArray;
begin
  if F.Kind = ekAdd then
    { a copy: writing to an element must not change F }
    Result := Copy(N(F).Args)
  else
  begin
    Result := nil;
    AppendExpr(Result, F);
  end;
end;

function FactorsOf(const F: TExpr): TExprArray;
begin
  if F.Kind = ekMul then
    { a copy: writing to an element must not change F }
    Result := Copy(N(F).Args)
  else
  begin
    Result := nil;
    AppendExpr(Result, F);
  end;
end;

{ the factor of Part in a product: 3*x of 3*x*pi. False when Part is not a
  factor }
function CoefficientOf(const F, Part: TExpr; out Coeff: TExpr): Boolean;
var
  K, J: Integer;
  Args, Rest: TExprArray;
begin
  Coeff := COne;
  if F = Part then
    Exit(True);
  Result := False;
  if F.Kind <> ekMul then
    Exit;
  Args := N(F).Args;
  for K := 0 to High(Args) do
    if Args[K] = Part then
    begin
      Rest := nil;
      for J := 0 to High(Args) do
        if J <> K then
          AppendExpr(Rest, Args[J]);
      Coeff := MulOf(Rest);
      Exit(True);
    end;
end;

{ the C of F = C*I, also of a sum: x - 1 of I*x - I }
function ImagCoeff(const F: TExpr; out C: TExpr): Boolean;
var
  K: Integer;
  Args: TExprArray;
begin
  if F.Kind <> ekAdd then
    Exit(CoefficientOf(F, CIConst, C));
  Args := nil;
  SetLength(Args, F.ArgCount);
  C := COne;
  for K := 0 to High(Args) do
    if not CoefficientOf(N(F).Args[K], CIConst, Args[K]) then
      Exit(False);
  C := AddOf(Args);
  Result := True;
end;

function KeepCoeff(const C, F: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
begin
  if F.IsOne then
    Exit(C);
  if C.IsOne then
    Exit(F);
  if F.Kind = ekAdd then
  begin
    if IsMinusOne(C) then
      Exit(MulOf([C, F]));
    Exit(RawMul([C, F]));
  end;
  if F.Kind = ekMul then
  begin
    Args := nil;
    if IsNumeric(N(F).Args[0]) then
    begin
      Args := Copy(N(F).Args);
      Args[0] := NumMul(Args[0], C);
      if Args[0].IsOne then
        Args := SliceFrom(Args, 1);
    end
    else
    begin
      SetLength(Args, F.ArgCount + 1);
      Args[0] := C;
      for K := 0 to F.ArgCount - 1 do
        Args[K + 1] := N(F).Args[K];
    end;
    if Length(Args) = 1 then
      Exit(Args[0]);
    Exit(RawMul(Args));
  end;
  Result := MulOf([C, F]);
end;

function CouldExtractMinus(const F: TExpr): Boolean;
var
  K, Negative: Integer;
  Args: TExprArray;
begin
  Result := False;
  case F.Kind of
    ekNumber:
      Result := NumberSign(F) < 0;
    ekConstant:
      Result := F.IsConstant('-oo');
    ekMul:
      Result := IsNumeric(N(F).Args[0]) and (NumberSign(N(F).Args[0]) < 0)
        and not N(F).Args[0].IsConstant('zoo');
    ekAdd:
      begin
        Args := N(F).Args;
        Negative := 0;
        for K := 0 to High(Args) do
          if CouldExtractMinus(Args[K]) then
            Inc(Negative);
        if 2 * Negative <> Length(Args) then
          Exit(2 * Negative > Length(Args));
        Result := SortKeyCompare(F, MulOf([CMinusOne, F])) < 0;
      end;
  end;
end;

{ ---- signs ---- }

function MulSigns(const A, B: TSigns): TSigns;
var
  X, Y: TSign;
begin
  Result := [];
  for X in A do
    for Y in B do
      if (X = sgZero) or (Y = sgZero) then
        Include(Result, sgZero)
      else if (X = sgOther) and (Y = sgOther) then
        Result := Result + [sgNegative, sgPositive, sgOther]
      else if (X = sgOther) or (Y = sgOther) then
        Include(Result, sgOther)
      else if X = Y then
        Include(Result, sgPositive)
      else
        Include(Result, sgNegative);
end;

function AddSigns(const A, B: TSigns): TSigns;
var
  X, Y: TSign;
begin
  Result := [];
  for X in A do
    for Y in B do
      if (X = sgOther) and (Y = sgOther) then
        Result := ALL_SIGNS
      else if (X = sgOther) or (Y = sgOther) then
        Include(Result, sgOther)
      else if (X = sgZero) or (X = Y) then
        Include(Result, Y)
      else if Y = sgZero then
        Include(Result, X)
      else
        Result := Result + REAL_SIGNS;
end;

function IsWhole(const F: TExpr): Boolean;
var
  K: Integer;
begin
  Result := False;
  case F.Kind of
    ekNumber:
      Result := F.IsInteger;
    ekSymbol:
      Result := saInteger in N(F).Assumptions;
    ekAdd, ekMul:
      begin
        for K := 0 to F.ArgCount - 1 do
          if not IsWhole(N(F).Args[K]) then
            Exit;
        Result := True;
      end;
    ekPow:
      Result := IsWhole(N(F).Args[0]) and IsWhole(N(F).Args[1]) and
        (SignsOf(N(F).Args[1]) <= [sgZero, sgPositive]);
  end;
end;

{ whether a whole number expression is even or odd: 2*n, n + ... }
function Parity(const F: TExpr; out IsOdd: Boolean): Boolean;
var
  K: Integer;
  Part: Boolean;
begin
  IsOdd := False;
  Result := False;
  case F.Kind of
    ekNumber:
      if F.IsInteger then
      begin
        IsOdd := not F.IsZero and Odd(N(F).Number.Num.Limbs[0]);
        Result := True;
      end;
    ekAdd:
      begin
        for K := 0 to F.ArgCount - 1 do
        begin
          if not Parity(N(F).Args[K], Part) then
            Exit;
          IsOdd := IsOdd xor Part;
        end;
        Result := True;
      end;
    ekMul:
      { a whole number times 2 }
      if IsWhole(F) then
        for K := 0 to F.ArgCount - 1 do
          if Parity(N(F).Args[K], Part) and not Part then
            Exit(True);
  end;
end;

function PowSigns(const Base, Exponent: TExpr): TSigns;
var
  S: TSigns;
  X: TSign;
  IsOdd, Known: Boolean;
begin
  S := SignsOf(Base);
  Result := [];
  if IsWhole(Exponent) then
  begin
    Known := Parity(Exponent, IsOdd);
    for X in S do
      case X of
        sgPositive: Include(Result, sgPositive);
        sgZero:
          if not (SignsOf(Exponent) <= [sgNegative]) then
            Include(Result, sgZero);
        sgNegative:
          if not Known then
            Result := Result + [sgNegative, sgPositive]
          else if IsOdd then
            Include(Result, sgNegative)
          else
            Include(Result, sgPositive);
        sgOther: Result := Result + [sgNegative, sgPositive, sgOther];
      end;
  end
  else if Exponent.Kind = ekNumber then
  begin
    for X in S do
      case X of
        sgPositive: Include(Result, sgPositive);
        sgZero:
          if NumberSign(Exponent) > 0 then
            Include(Result, sgZero);
        sgNegative: Include(Result, sgOther);
        sgOther:
          if BigNum.BigCompare(BigNum.BigAbs(N(Exponent).Number.Num),
            N(Exponent).Number.Den) < 0 then
            Include(Result, sgOther)
          else
            Result := Result + [sgNegative, sgPositive, sgOther];
      end;
  end
  else if S = [sgPositive] then
  begin
    if not (sgOther in SignsOf(Exponent)) then
      Result := [sgPositive]
    else
      Result := ALL_SIGNS - [sgZero];
  end
  else
    Result := ALL_SIGNS;
  if Result = [] then
    Result := ALL_SIGNS;
end;

{ the value of a constant expression, if that can be found }
function TryValue(const F: TExpr; out V: TComplex): Boolean;
begin
  Result := False;
  try
    V := EvaluateComplex(F);
    Result := not (Math.IsNan(V.Re) or Math.IsNan(V.Im) or
      Math.IsInfinite(V.Re) or Math.IsInfinite(V.Im));
  except
    on ESymbolicError do ;
  end;
end;

function FunctionSigns(const F: TExpr): TSigns;
var
  A: TSigns;
  V: TComplex;
  X: TExpr;
begin
  X := N(F).Args[0];
  A := SignsOf(X);
  Result := ALL_SIGNS;
  case F.Name of
    'exp':
      if not (sgOther in A) then
        Result := [sgPositive]
      else
        Result := ALL_SIGNS - [sgZero];
    'log':
      if A <= [sgPositive] then
        Result := REAL_SIGNS
      else if A <= [sgNegative] then
        Result := [sgOther];
    'sin', 'cos', 'tan', 'cot', 'sec', 'csc':
      if not (sgOther in A) then
        Result := REAL_SIGNS;
    { odd, and it grows }
    'sinh', 'tanh', 'atan', 'asinh', 'erf', 'sign':
      if not (sgOther in A) then
        Result := A;
    'cosh':
      if not (sgOther in A) then
        Result := [sgPositive];
    'Abs':
      begin
        Result := [];
        if sgZero in A then
          Include(Result, sgZero);
        if A <> [sgZero] then
          Include(Result, sgPositive);
      end;
    'asin', 'acos', 'atanh':
      if IsConstantExpr(X) and not (sgOther in A) and TryValue(X, V) and
        (System.Abs(V.Re) < 1) then
        Result := REAL_SIGNS;
    'acosh':
      if IsConstantExpr(X) and not (sgOther in A) and TryValue(X, V) and
        (V.Re > 1) then
        Result := [sgPositive];
  end;
end;

function SignsOf(const F: TExpr): TSigns;
var
  Node: TExprNode;
  K: Integer;
  V: TComplex;
begin
  Node := N(F);
  if Node.SignsKnown then
    Exit(Node.Signs);
  Result := ALL_SIGNS;
  case Node.Kind of
    ekNumber:
      case NumberSign(F) of
        -1: Result := [sgNegative];
        0: Result := [sgZero];
        1: Result := [sgPositive];
      end;
    ekConstant:
      case Node.Name of
        'pi', 'E', 'oo': Result := [sgPositive];
        '-oo': Result := [sgNegative];
        'I', 'zoo': Result := [sgOther];
      end;
    ekSymbol:
      if saPositive in Node.Assumptions then
        Result := [sgPositive]
      else if saNegative in Node.Assumptions then
        Result := [sgNegative]
      else if Node.Assumptions <> [] then
        Result := REAL_SIGNS;
    ekAdd:
      begin
        Result := [sgZero];
        for K := 0 to High(Node.Args) do
          Result := AddSigns(Result, SignsOf(Node.Args[K]));
      end;
    ekMul:
      begin
        Result := [sgPositive];
        for K := 0 to High(Node.Args) do
          Result := MulSigns(Result, SignsOf(Node.Args[K]));
      end;
    ekPow:
      Result := PowSigns(Node.Args[0], Node.Args[1]);
    ekFunction:
      Result := FunctionSigns(F);
  end;
  { without symbols the value itself can tell. A value close to 0 cannot }
  if not Node.HasSymbols and not (Node.Kind in [ekNumber, ekConstant]) and
    (Result <> [sgNegative]) and (Result <> [sgZero]) and
    (Result <> [sgPositive]) and (Result <> [sgOther]) then
    if TryValue(F, V) then
      if System.Abs(V.Im) > 1e-9 * (1 + System.Abs(V.Re)) then
        Result := [sgOther]
      else if not (sgOther in Result) and (System.Abs(V.Re) > 1e-9) then
        if V.Re > 0 then
          Result := [sgPositive]
        else
          Result := [sgNegative];
  Node.Signs := Result;
  Node.SignsKnown := True;
end;

function IsPositive(const F: TExpr): Boolean;
begin
  Result := SignsOf(F) = [sgPositive];
end;

function IsNegative(const F: TExpr): Boolean;
begin
  Result := SignsOf(F) = [sgNegative];
end;

function IsNonNegative(const F: TExpr): Boolean;
begin
  Result := SignsOf(F) <= [sgZero, sgPositive];
end;

function IsReal(const F: TExpr): Boolean;
begin
  Result := not (sgOther in SignsOf(F));
end;

{ ---- sums ---- }

function AddOf(const Terms: array of TExpr): TExpr;
type
  TTerm = record
    Rest, Coeff: TExpr;
  end;
var
  Coeff: TExpr;
  Rests, Coeffs, Order, Args: TExprArray;
  Count: Integer;

  procedure Take(const F: TExpr);
  var
    K: Integer;
    C, R: TExpr;
  begin
    if IsNumeric(F) then
    begin
      Coeff := NumAdd(Coeff, F);
      Exit;
    end;
    if F.Kind = ekAdd then
    begin
      for K := 0 to F.ArgCount - 1 do
        Take(N(F).Args[K]);
      Exit;
    end;
    AsCoeffMul(F, C, R);
    if Count = Length(Rests) then
    begin
      SetLength(Rests, 2 * Count + 4);
      SetLength(Coeffs, Length(Rests));
    end;
    Rests[Count] := R;
    Coeffs[Count] := C;
    Inc(Count);
  end;

  { put the terms with the same rest together. A table of hashes finds them }
  procedure Collect;
  var
    Table: array of Integer;
    K, J, Size, Kept: Integer;
  begin
    if Count < 2 then
      Exit;
    Size := 4;
    while Size < 2 * Count do
      Size := Size * 2;
    Table := nil;
    SetLength(Table, Size);
    Kept := 0;
    for K := 0 to Count - 1 do
    begin
      J := N(Rests[K]).Hash and UInt32(Size - 1);
      while (Table[J] <> 0) and (Rests[Table[J] - 1] <> Rests[K]) do
        J := (J + 1) and (Size - 1);
      if Table[J] <> 0 then
        Coeffs[Table[J] - 1] := NumAdd(Coeffs[Table[J] - 1], Coeffs[K])
      else
      begin
        Rests[Kept] := Rests[K];
        Coeffs[Kept] := Coeffs[K];
        Inc(Kept);
        Table[J] := Kept;
      end;
    end;
    Count := Kept;
  end;

var
  K: Integer;
  Again: Boolean;
begin
  Coeff := CZero;
  Rests := nil;
  Coeffs := nil;
  Count := 0;
  for K := 0 to High(Terms) do
    Take(Terms[K]);
  if Coeff.IsConstant('nan') then
    Exit(CNan);
  Collect;
  Order := nil;
  Again := False;
  for K := 0 to Count - 1 do
  begin
    if Coeffs[K].IsConstant('nan') then
      Exit(CNan);
    if Coeffs[K].IsZero then
      Continue;
    if Coeffs[K].IsOne then
    begin
      { 2*(x + 1) - (x + 1) }
      if Rests[K].Kind = ekAdd then
        Again := True;
      AppendExpr(Order, Rests[K]);
    end
    else
      AppendExpr(Order, KeepCoeff(Coeffs[K], Rests[K]));
  end;
  if Again then
  begin
    AppendExpr(Order, Coeff);
    Exit(AddOf(Order));
  end;
  { something finite does not change an infinity }
  if IsInfinite(Coeff) or Coeff.IsConstant('zoo') then
  begin
    Args := nil;
    for K := 0 to High(Order) do
      if not IsReal(Order[K]) and not (Coeff.IsConstant('zoo') and
        (SignsOf(Order[K]) = [sgOther])) then
        AppendExpr(Args, Order[K]);
    Order := Args;
  end;
  if Length(Order) = 0 then
    Exit(Coeff);
  if Length(Order) > 1 then
    SortExprs(Order, @CompareExpr);
  if Coeff.IsZero then
  begin
    if Length(Order) = 1 then
      Exit(Order[0]);
    Exit(RawAdd(Order));
  end;
  Args := nil;
  SetLength(Args, Length(Order) + 1);
  Args[0] := Coeff;
  for K := 0 to High(Order) do
    Args[K + 1] := Order[K];
  Result := RawAdd(Args);
end;

{ ---- products ---- }

type
  { bases with their exponents }
  TPowerList = record
    Bases, Exps: TExprArray;
  end;

procedure AddPower(var L: TPowerList; const Base, Exponent: TExpr);
begin
  AppendExpr(L.Bases, Base);
  AppendExpr(L.Exps, Exponent);
end;

{ _gather: x**(2*a) * x**(3*a) is x**(5*a), but x**a * x**b stays }
procedure Gather(var L: TPowerList);
var
  R, Coeffs: TPowerList;
  K, J: Integer;
  C, Rest: TExpr;
  Found: Boolean;
begin
  if Length(L.Bases) < 2 then
    Exit;
  R := Default(TPowerList);
  Coeffs := Default(TPowerList);
  for K := 0 to High(L.Bases) do
  begin
    AsCoeffMul(L.Exps[K], C, Rest);
    Found := False;
    for J := 0 to High(R.Bases) do
      if (R.Bases[J] = L.Bases[K]) and (R.Exps[J] = Rest) then
      begin
        Coeffs.Exps[J] := AddOf([Coeffs.Exps[J], C]);
        Found := True;
        Break;
      end;
    if not Found then
    begin
      AddPower(R, L.Bases[K], Rest);
      AddPower(Coeffs, L.Bases[K], C);
    end;
  end;
  for K := 0 to High(R.Bases) do
    R.Exps[K] := MulOf([Coeffs.Exps[K], R.Exps[K]]);
  L := R;
end;

function MulOf(const Factors: array of TExpr): TExpr;
var
  Coeff, Neg1E: TExpr;
  Parts: TExprArray;
  Powers, NumExp, NumRat: TPowerList;
  HasZoo: Boolean;

  procedure Take(const F: TExpr);
  var
    K: Integer;
    B, X: TExpr;
  begin
    if F.Kind = ekMul then
    begin
      for K := 0 to F.ArgCount - 1 do
        Take(N(F).Args[K]);
      Exit;
    end;
    if IsNumeric(F) then
    begin
      Coeff := NumMul(Coeff, F);
      Exit;
    end;
    if F.IsConstant('I') then
    begin
      Neg1E := NumAdd(Neg1E, CHalf);
      Exit;
    end;
    AsBaseExp(F, B, X);
    if (F.Kind = ekPow) and (B.Kind = ekNumber) then
    begin
      if X.Kind = ekNumber then
      begin
        if X.IsInteger or (NumberSign(X) < 0) then
        begin
          Take(PowOf(B, X));
          Exit;
        end;
        if NumberSign(B) < 0 then
        begin
          Neg1E := NumAdd(Neg1E, X);
          B := NumMul(B, CMinusOne);
        end;
        if not B.IsOne then
          AddPower(NumRat, B, X);
        Exit;
      end;
      if (NumberSign(B) > 0) or IsWhole(X) then
      begin
        AddPower(NumExp, B, X);
        Exit;
      end;
    end;
    AddPower(Powers, B, X);
  end;

  { x**a, and put them together again when a power has come apart }
  procedure MakePowers;
  var
    Round, K, J: Integer;
    New: TPowerList;
    P, B, X: TExpr;
    Changed, Double_: Boolean;
  begin
    for Round := 0 to 1 do
    begin
      New := Default(TPowerList);
      Parts := nil;
      Changed := False;
      for K := 0 to High(Powers.Bases) do
      begin
        B := Powers.Bases[K];
        X := Powers.Exps[K];
        if X.IsZero then
          Continue;
        if X.IsOne then
        begin
          if IsNumeric(B) then
          begin
            Coeff := NumMul(Coeff, B);
            Continue;
          end;
          P := B;
        end
        else
        begin
          P := PowOf(B, X);
          if (P.Kind = ekPow) and (B.Kind <> ekPow) then
          begin
            AsBaseExp(P, B, X);
            if B <> Powers.Bases[K] then
              Changed := True;
          end;
        end;
        AppendExpr(Parts, P);
        AddPower(New, B, X);
      end;
      if not Changed then
        Exit;
      Double_ := False;
      for K := 0 to High(New.Bases) do
        for J := 0 to K - 1 do
          if New.Bases[K] = New.Bases[J] then
            Double_ := True;
      if not Double_ then
        Exit;
      Gather(New);
      Powers := New;
    end;
  end;

  { 2**x * 3**x is 6**x }
  procedure MakeNumExp;
  var
    K, J: Integer;
    Used: array of Boolean;
    B: TExpr;
  begin
    Used := nil;
    SetLength(Used, Length(NumExp.Bases));
    for K := 0 to High(Used) do
      if not Used[K] and not NumExp.Exps[K].IsZero then
      begin
        B := NumExp.Bases[K];
        for J := K + 1 to High(Used) do
          if NumExp.Exps[J] = NumExp.Exps[K] then
          begin
            B := NumMul(B, NumExp.Bases[J]);
            Used[J] := True;
          end;
        AppendExpr(Parts, PowOf(B, NumExp.Exps[K]));
      end;
  end;

  { an exponent of a number below 1; what is above goes to Coeff }
  procedure Reduce(const B: TExpr; var X: TExpr);
  var
    W: TBigNum;
  begin
    W := Fractions.FractionFloor(N(X).Number);
    if BigNum.BigIsZero(W) then
      Exit;
    Coeff := NumMul(Coeff, Number(NumPower(N(B).Number, W)));
    X := NumAdd(X, Number(BigNum.BigNeg(W)));
  end;

  { sqrt(2)*sqrt(6) is 2*sqrt(3): roots of numbers, by their common
    divisors }
  procedure MakeNumRat;
  var
    Comb, New: TPowerList;
    K, J: Integer;
    G, X, B: TExpr;
    Found: Boolean;
    Pieces: TExprArray;

    procedure PutNew(const Base, Exponent: TExpr);
    var
      M: Integer;
    begin
      for M := 0 to High(New.Bases) do
        if New.Exps[M] = Exponent then
        begin
          New.Bases[M] := NumMul(New.Bases[M], Base);
          Exit;
        end;
      AddPower(New, Base, Exponent);
    end;

  begin
    { the same base }
    Comb := Default(TPowerList);
    for K := 0 to High(NumRat.Bases) do
    begin
      Found := False;
      for J := 0 to High(Comb.Bases) do
        if Comb.Bases[J] = NumRat.Bases[K] then
        begin
          Comb.Exps[J] := NumAdd(Comb.Exps[J], NumRat.Exps[K]);
          Found := True;
          Break;
        end;
      if not Found then
        AddPower(Comb, NumRat.Bases[K], NumRat.Exps[K]);
    end;
    { the same exponent }
    New := Default(TPowerList);
    for K := 0 to High(Comb.Bases) do
    begin
      X := Comb.Exps[K];
      PutNew(Comb.Bases[K], X);
    end;
    Comb := New;
    for K := 0 to High(Comb.Bases) do
      Reduce(Comb.Bases[K], Comb.Exps[K]);
    New := Default(TPowerList);
    K := 0;
    while K < Length(Comb.Bases) do
    begin
      if Comb.Bases[K].IsOne or Comb.Exps[K].IsZero then
      begin
        Inc(K);
        Continue;
      end;
      for J := K + 1 to High(Comb.Bases) do
      begin
        if not Comb.Bases[K].IsInteger or not Comb.Bases[J].IsInteger or
          Comb.Exps[J].IsZero then
          Continue;
        G := Number(BigNum.BigGCD(N(Comb.Bases[K]).Number.Num,
          N(Comb.Bases[J]).Number.Num));
        if G.IsOne then
          Continue;
        X := NumAdd(Comb.Exps[K], Comb.Exps[J]);
        Reduce(G, X);
        if not X.IsZero then
          AddPower(Comb, G, X);
        B := Number(Fractions.FractionDiv(N(G).Number,
          Fractions.FractionInt(1)));
        Comb.Bases[J] := Number(Fractions.FractionDiv(
          N(Comb.Bases[J]).Number, N(B).Number));
        Comb.Bases[K] := Number(Fractions.FractionDiv(
          N(Comb.Bases[K]).Number, N(B).Number));
        if Comb.Bases[K].IsOne then
          Break;
      end;
      if not Comb.Bases[K].IsOne then
      begin
        X := PowOf(Comb.Bases[K], Comb.Exps[K]);
        Pieces := FactorsOf(X);
        for J := 0 to High(Pieces) do
          if Pieces[J].Kind = ekNumber then
            Coeff := NumMul(Coeff, Pieces[J])
          else
            PutNew(N(Pieces[J]).Args[0], N(Pieces[J]).Args[1]);
      end;
      Inc(K);
    end;
    NumRat := New;
  end;

  { powers of -1, among them I }
  procedure MakeNeg1E;
  var
    W: TBigNum;
    K: Integer;
  begin
    if Neg1E.IsZero then
      Exit;
    W := Fractions.FractionFloor(N(Neg1E).Number);
    if not BigNum.BigIsZero(W) and Odd(W.Limbs[0]) then
      Coeff := NumMul(Coeff, CMinusOne);
    Neg1E := NumAdd(Neg1E, Number(BigNum.BigNeg(W)));
    if Neg1E.IsZero then
      Exit;
    if Neg1E = CHalf then
    begin
      AppendExpr(Parts, CIConst);
      Exit;
    end;
    for K := 0 to High(NumRat.Bases) do
      if NumRat.Exps[K] = Neg1E then
      begin
        NumRat.Bases[K] := NumMul(NumRat.Bases[K], CMinusOne);
        Exit;
      end;
    AppendExpr(Parts, RawPow(CMinusOne, Neg1E));
  end;

var
  K, J: Integer;
  C, R, P: TExpr;
  Args, Order, Pieces: TExprArray;
begin
  if Length(Factors) = 0 then
    Exit(COne);
  if Length(Factors) = 1 then
    Exit(Factors[0]);
  if Length(Factors) = 2 then
  begin
    if Factors[0].IsOne then
      Exit(Factors[1]);
    if Factors[1].IsOne then
      Exit(Factors[0]);
    { a number times a sum is multiplied out, unless the sum has a number in
      front of it already }
    K := 0;
    if Factors[1].Kind = ekNumber then
      K := 1;
    if (Factors[K].Kind = ekNumber) and not Factors[K].IsZero then
    begin
      AsCoeffMul(Factors[1 - K], C, R);
      if R.Kind = ekAdd then
        if not C.IsOne then
        begin
          C := NumMul(C, Factors[K]);
          if C.IsOne then
            Exit(R);
          Exit(RawMul([C, R]));
        end
        else
        begin
          Args := Copy(N(R).Args);
          for J := 0 to High(Args) do
            Args[J] := KeepCoeff(Factors[K], Args[J]);
          Exit(AddOf(Args));
        end;
    end;
  end;
  Coeff := COne;
  Neg1E := CZero;
  Powers := Default(TPowerList);
  NumExp := Default(TPowerList);
  NumRat := Default(TPowerList);
  Parts := nil;
  for K := 0 to High(Factors) do
    Take(Factors[K]);
  if Coeff.IsConstant('nan') then
    Exit(CNan);
  Gather(Powers);
  Gather(NumExp);
  MakePowers;
  MakeNumExp;
  MakeNumRat;
  MakeNeg1E;
  for K := 0 to High(NumRat.Bases) do
    AppendExpr(Parts, PowOf(NumRat.Bases[K], NumRat.Exps[K]));
  if Coeff.IsZero then
  begin
    HasZoo := False;
    for K := 0 to High(Parts) do
      if IsNumeric(Parts[K]) and (Parts[K].Kind <> ekNumber) then
        HasZoo := True;
    if HasZoo then
      Exit(CNan);
    Exit(CZero);
  end;
  { powers can have turned into products or numbers }
  Order := nil;
  for K := 0 to High(Parts) do
  begin
    Pieces := FactorsOf(Parts[K]);
    for J := 0 to High(Pieces) do
      if IsNumeric(Pieces[J]) then
        Coeff := NumMul(Coeff, Pieces[J])
      else
        AppendExpr(Order, Pieces[J]);
  end;
  if Coeff.IsConstant('nan') or Coeff.IsZero then
    Exit(Coeff);
  { an infinity takes in what has a known sign }
  if IsInfinite(Coeff) or Coeff.IsConstant('zoo') then
  begin
    Args := nil;
    for K := 0 to High(Order) do
      if IsPositive(Order[K]) or (Coeff.IsConstant('zoo') and
        (SignsOf(Order[K]) = [sgOther])) then
        Continue
      else if IsNegative(Order[K]) then
        Coeff := NumMul(Coeff, CMinusOne)
      else
        AppendExpr(Args, Order[K]);
    Order := Args;
  end;
  if Length(Order) = 0 then
    Exit(Coeff);
  if Length(Order) > 1 then
    SortExprs(Order, @CompareExpr);
  if Coeff.IsOne then
  begin
    if Length(Order) = 1 then
      Exit(Order[0]);
    Exit(RawMul(Order));
  end;
  if (Length(Order) = 1) and (Order[0].Kind = ekAdd) and
    (Coeff.Kind = ekNumber) then
  begin
    Args := Copy(N(Order[0]).Args);
    for J := 0 to High(Args) do
    begin
      P := Args[J];
      Args[J] := MulOf([Coeff, P]);
    end;
    Exit(AddOf(Args));
  end;
  SetLength(Args, Length(Order) + 1);
  Args[0] := Coeff;
  for K := 0 to High(Order) do
    Args[K + 1] := Order[K];
  Result := RawMul(Args);
end;

{ ---- powers ---- }

{ the primes below the square root of 2**30; more are not looked for, as
  sympy does it with its limit of 2**15 }
const
  FACTOR_LIMIT = 32768;

{ takes the factor D out of M as often as it goes }
function TakeOut(var M: TBigNum; D: UInt32): Integer;
var
  Q, R, B: TBigNum;
begin
  Result := 0;
  B := BigNum.BigFromUInt64(D);
  repeat
    BigNum.BigFloorDivMod(M, B, Q, R);
    if not BigNum.BigIsZero(R) then
      Exit;
    M := Q;
    Inc(Result);
  until False;
end;

{ the K-th root of A, if it is a whole number }
function ExactRoot(const A: TBigNum; K: Integer; out Root: TBigNum): Boolean;
var
  X, Y, P, Q, R, KB: TBigNum;
begin
  if K = 2 then
  begin
    Root := BigNum.BigISqrt(A);
    Exit(BigNum.BigEqual(BigNum.BigMul(Root, Root), A));
  end;
  if BigNum.BigIsZero(A) or (BigNum.BigBitLength(A) <= 1) then
  begin
    Root := A;
    Exit(True);
  end;
  { the method of Newton, from above }
  X := BigNum.BigShl(BigNum.BigFromInt64(1),
    (BigNum.BigBitLength(A) + K - 1) div K);
  KB := BigNum.BigFromInt64(K);
  repeat
    P := BigNum.BigPow(X, K - 1);
    BigNum.BigFloorDivMod(A, P, Q, R);
    Y := BigNum.BigAdd(BigNum.BigMul(X, BigNum.BigFromInt64(K - 1)), Q);
    BigNum.BigFloorDivMod(Y, KB, Q, R);
    if BigNum.BigCompare(Q, X) >= 0 then
      Break;
    X := Q;
  until False;
  Root := X;
  Result := BigNum.BigEqual(BigNum.BigPow(X, K), A);
end;

{ Integer._eval_power for a positive base and P/Q in lowest terms, P > 0:
  sqrt(12) is 2*sqrt(3) }
function IntegerRoot(const Base: TBigNum; const X: TExpr): TExpr;
var
  M, Root, OutInt, SqrInt: TBigNum;
  P, Q, D, G, SqrGcd, K, Whole, Rest: Int64;
  Primes: array of TBigNum;
  Counts: array of Int64;
  OutRad: TExpr;
  Changed: Boolean;

  procedure Note(const Prime: TBigNum; Count: Int64);
  begin
    SetLength(Primes, Length(Primes) + 1);
    Primes[High(Primes)] := Prime;
    SetLength(Counts, Length(Counts) + 1);
    Counts[High(Counts)] := Count;
  end;

begin
  if not BigNum.BigTryToInt64(N(X).Number.Num, P) or
    not BigNum.BigTryToInt64(N(X).Number.Den, Q) or (Q > 1000000) or
    (P > 1000000) then
    Exit(RawPow(Number(Base), X));
  if ExactRoot(Base, Q, Root) then
    Exit(Number(BigNum.BigPow(Root, P)));
  Primes := nil;
  Counts := nil;
  M := Base;
  { a square, a cube, ... of one number needs no search }
  D := 2;
  while D <= FACTOR_LIMIT do
  begin
    { M is a prime }
    if (Length(M.Limbs) = 1) and (UInt64(D) * UInt64(D) > M.Limbs[0]) then
      Break;
    K := TakeOut(M, D);
    if K > 0 then
      Note(BigNum.BigFromInt64(D), K);
    if D = 2 then
      D := 3
    else
      D := D + 2;
  end;
  if BigNum.BigBitLength(M) > 1 then
  begin
    { what is left may be a power itself }
    K := 1;
    for D := 5 downto 2 do
      while (BigNum.BigBitLength(M) > 1) and ExactRoot(M, D, Root) do
      begin
        M := Root;
        K := K * D;
      end;
    Note(M, K);
  end;
  OutInt := BigNum.BigFromInt64(1);
  OutRad := COne;
  SqrGcd := 0;
  Changed := False;
  for K := 0 to High(Primes) do
  begin
    Whole := Counts[K] * P div Q;
    Rest := Counts[K] * P mod Q;
    if Whole > 0 then
    begin
      OutInt := BigNum.BigMul(OutInt, BigNum.BigPow(Primes[K], Whole));
      Changed := True;
    end;
    Counts[K] := 0;
    if Rest > 0 then
    begin
      G := MathX.Gcd(Rest, Q);
      if G <> 1 then
      begin
        OutRad := MulOf([OutRad, PowOf(Number(Primes[K]),
          Rational(Rest div G, Q div G))]);
        Changed := True;
      end
      else
      begin
        Counts[K] := Rest;
        SqrGcd := MathX.Gcd(SqrGcd, Rest);
      end;
    end;
  end;
  SqrInt := BigNum.BigFromInt64(1);
  for K := 0 to High(Primes) do
    if Counts[K] > 0 then
      SqrInt := BigNum.BigMul(SqrInt, BigNum.BigPow(Primes[K],
        Counts[K] div SqrGcd));
  if not Changed and BigNum.BigEqual(SqrInt, Base) then
    Exit(RawPow(Number(Base), X));
  if SqrGcd = 0 then
    OutRad := MulOf([Number(OutInt), OutRad])
  else if BigNum.BigEqual(SqrInt, Base) and (SqrGcd = P) then
    OutRad := MulOf([Number(OutInt), OutRad, RawPow(Number(SqrInt), X)])
  else
    OutRad := MulOf([Number(OutInt), OutRad, PowOf(Number(SqrInt),
      Rational(SqrGcd, Q))]);
  Result := OutRad;
end;

{ a number to the power of a fraction }
function NumberRoot(const Base, X: TExpr): TExpr;
var
  B, V: TFraction;
  W: TBigNum;
  Minus, R: TExpr;
begin
  B := N(Base).Number;
  V := N(X).Number;
  if IsMinusOne(Base) then
  begin
    { (-1)**(7/3) is (-1)**(1/3) }
    W := Fractions.FractionFloor(V);
    if BigNum.BigIsZero(W) then
      if X = CHalf then
        Exit(CIConst)
      else
        Exit(RawPow(Base, X));
    R := PowOf(Base, Number(Fractions.FractionSub(V,
      Fractions.FractionBig(W, BigNum.BigFromInt64(1)))));
    if Odd(W.Limbs[0]) then
      R := MulOf([CMinusOne, R]);
    Exit(R);
  end;
  if BigNum.BigSign(V.Num) < 0 then
  begin
    { (3/4)**(-1/2) is (4/3)**(1/2) }
    R := Number(Fractions.FractionDiv(Fractions.FractionInt(1),
      Fractions.FractionAbs(B)));
    R := PowOf(R, Number(Fractions.FractionNeg(V)));
    if BigNum.BigSign(B.Num) < 0 then
      R := MulOf([PowOf(CMinusOne, X), R]);
    Exit(R);
  end;
  if BigNum.BigSign(B.Num) < 0 then
  begin
    Minus := PowOf(CMinusOne, X);
    R := PowOf(Number(Fractions.FractionNeg(B)), X);
    if (Minus.Kind = ekPow) and (R.Kind = ekPow) and (N(R).Args[1] = X) and
      (N(Minus).Args[1] = X) then
      Exit(RawPow(Base, X));
    Exit(MulOf([Minus, R]));
  end;
  if IsUnit(B.Den, False) then
    Exit(IntegerRoot(B.Num, X));
  { no root in the denominator: sqrt(2/3) is sqrt(6)/3 }
  W := BigNum.BigAdd(Fractions.FractionFloor(V), BigNum.BigFromInt64(1));
  R := PowOf(Number(B.Den), Number(Fractions.FractionSub(
    Fractions.FractionBig(W, BigNum.BigFromInt64(1)), V)));
  Result := MulOf([PowOf(Number(B.Num), X), R,
    Number(NumPower(Fractions.FractionBig(BigNum.BigFromInt64(1), B.Den),
    W))]);
end;

{ a sum of a number and a number times I; False when it is anything else }
function PureComplex(const F: TExpr; out Re, Im: TFraction): Boolean;
var
  C: TExpr;
begin
  Result := (F.Kind = ekAdd) and (F.ArgCount = 2) and
    (N(F).Args[0].Kind = ekNumber) and
    CoefficientOf(N(F).Args[1], CIConst, C) and (C.Kind = ekNumber);
  if Result then
  begin
    Re := N(N(F).Args[0]).Number;
    Im := N(C).Number;
  end;
end;

{ (B**Y)**X: when the exponents may be multiplied }
function PowerOfPower(const F, X: TExpr): TExpr;
var
  B, Y, Z: TExpr;
  S: TSigns;
  IsOdd, Half, Same: Boolean;
  V, W: TComplex;
  YV: Double;
  Turns: Int64;
begin
  AsBaseExp(F, B, Y);
  S := SignsOf(B);
  Same := IsWhole(X);
  Half := (X.Kind = ekNumber) and (Length(N(X).Number.Den.Limbs) = 1) and
    (N(X).Number.Den.Limbs[0] = 2);
  if not Same and IsReal(Y) then
  begin
    if IsMinusOne(Y) and Half then
    begin
      if S = [sgNegative] then
        Exit(MulOf([PowOf(CMinusOne, X), PowOf(MulOf([CMinusOne, B]),
          MulOf([CMinusOne, X]))]));
      if not (sgNegative in S) then
        Exit(PowOf(B, MulOf([CMinusOne, X])));
    end
    else if Parity(Y, IsOdd) and not IsOdd and not (sgOther in S) then
    begin
      B := Func('Abs', B);
      S := SignsOf(B);
    end;
    { floor(1/2 - Y*arg(B)/(2*pi)) is 0 }
    if S <= [sgZero, sgPositive] then
      Same := True
    else if Y.Kind = ekNumber then
    begin
      YV := System.Abs(Fractions.FractionToDouble(N(Y).Number));
      Same := (YV < 1) or Y.IsOne;
    end;
  end;
  if not Same and IsConstantExpr(F) and TryValue(B, V) and
    TryValue(Y, W) and ((V.Re <> 0) or (V.Im <> 0)) then
  begin
    { how often the exponent of e turns past pi }
    YV := 0.5 - CMath.CMul(W, CMath.CLog(V)).Im / (2 * System.Pi);
    { on the edge a rounded value cannot tell }
    if (System.Abs(YV - Round(YV)) > 1e-9) and (System.Abs(YV) < 1e9) then
    begin
      Turns := Floor64(YV);
      if Turns = 0 then
        Same := True
      else if Half then
      begin
        Z := PowOf(B, MulOf([Y, X]));
        if Odd(Turns) then
          Z := MulOf([CMinusOne, Z]);
        Exit(Z);
      end;
    end;
  end;
  if Same then
    Result := PowOf(B, MulOf([Y, X]))
  else
    Result := RawPow(F, X);
end;

{ Mul._eval_power: factors that are not negative come out of a root }
function PowerOfProduct(const F, X: TExpr): TExpr;
var
  Args, NonNeg, Neg, Other: TExprArray;
  K, Count: Integer;
  S: TSigns;
  C, V: TExpr;
  R: TFraction;
  P, Q: TBigNum;
  Minus: Boolean;
begin
  Args := Copy(N(F).Args);
  if X.IsInteger then
  begin
    for K := 0 to High(Args) do
      Args[K] := PowOf(Args[K], X);
    Exit(MulOf(Args));
  end;
  if X.Kind <> ekNumber then
    Exit(RawPow(F, X));
  { sqrt(2*I) is 1 + I }
  if (Length(N(X).Number.Den.Limbs) = 1) and (N(X).Number.Den.Limbs[0] = 2)
    and CoefficientOf(F, CIConst, C) and (C.Kind = ekNumber) then
  begin
    R := Fractions.FractionAbs(Fractions.FractionDiv(N(C).Number,
      Fractions.FractionInt(2)));
    if ExactRoot(R.Num, 2, P) and ExactRoot(R.Den, 2, Q) then
    begin
      V := CIConst;
      if NumberSign(C) < 0 then
        V := MulOf([CMinusOne, CIConst]);
      C := Number(Fractions.FractionMul(N(X).Number,
        Fractions.FractionInt(2)));
      V := PowOf(AddOf([COne, V]), C);
      C := PowOf(Number(Fractions.FractionBig(P, Q)), C);
      { not multiplied out }
      Exit(KeepCoeff(C, V));
    end;
  end;
  NonNeg := nil;
  Neg := nil;
  Other := nil;
  Count := 0;
  for K := 0 to High(Args) do
  begin
    S := SignsOf(Args[K]);
    if Args[K].IsConstant('I') then
      Inc(Count)
    else if S <= [sgZero, sgPositive] then
      AppendExpr(NonNeg, Args[K])
    else if S = [sgNegative] then
      AppendExpr(Neg, Args[K])
    else
      AppendExpr(Other, Args[K]);
  end;
  if Count > 0 then
    AppendExpr(Other, CIConst);
  if Length(Neg) > 1 then
  begin
    { two negative factors make a positive one }
    Minus := Odd(Length(Neg));
    for K := 0 to High(Neg) do
      AppendExpr(NonNeg, MulOf([CMinusOne, Neg[K]]));
    if Minus then
      AppendExpr(Other, CMinusOne);
  end
  else if Length(Neg) = 1 then
    if (Length(Other) > 0) and (Neg[0].Kind = ekNumber) and
      not IsMinusOne(Neg[0]) then
    begin
      AppendExpr(Other, CMinusOne);
      AppendExpr(NonNeg, NumMul(CMinusOne, Neg[0]));
    end
    else
      AppendExpr(Other, Neg[0]);
  if Length(NonNeg) = 0 then
    Exit(RawPow(F, X));
  Args := nil;
  for K := 0 to High(NonNeg) do
    { -sin(4) is positive, and a product: not once more }
    if NonNeg[K].Kind = ekMul then
      AppendExpr(Args, RawPow(NonNeg[K], X))
    else
      AppendExpr(Args, PowOf(NonNeg[K], X));
  if Length(Other) = 1 then
    AppendExpr(Args, PowOf(Other[0], X))
  else if Length(Other) > 1 then
  begin
    { they keep their order; the number of them is smaller now }
    V := MulOf(Other);
    AppendExpr(Args, PowOf(V, X));
  end;
  Result := MulOf(Args);
end;

{ Add._eval_power: 1/(1 + I) and sqrt(3 + 4*I) }
function PowerOfSum(const F, X: TExpr): TExpr;
var
  Re, Im, D, H: TFraction;
  P, Q: TBigNum;
  Root, V: TExpr;
begin
  Result := RawPow(F, X);
  if (X.Kind <> ekNumber) or not PureComplex(F, Re, Im) then
    Exit;
  D := Fractions.FractionAdd(Fractions.FractionMul(Re, Re),
    Fractions.FractionMul(Im, Im));
  if IsMinusOne(X) then
    Exit(KeepCoeff(Number(Fractions.FractionDiv(Fractions.FractionInt(1),
      D)), AddOf([Number(Re), MulOf([Number(Fractions.FractionNeg(Im)),
      CIConst])])));
  if (X <> CHalf) or not ExactRoot(D.Num, 2, P) or
    not ExactRoot(D.Den, 2, Q) then
    Exit;
  D := Fractions.FractionBig(P, Q);
  H := Fractions.FractionDiv(Fractions.FractionSub(D, Re),
    Fractions.FractionInt(2));
  Root := PowOf(Number(H), CHalf);
  V := CIConst;
  if BigNum.BigSign(Im.Num) < 0 then
    V := MulOf([CMinusOne, V]);
  V := AddOf([Number(Fractions.FractionDiv(Fractions.FractionAdd(D, Re),
    Fractions.FractionAbs(Im))), V]);
  Result := MulOf([Root, V]);
end;

{ the powers of 0 and of the infinities }
function PowerOfSpecial(const Base, X: TExpr): TExpr;
var
  S: TSigns;
  C, R: TExpr;
  IsOdd: Boolean;
begin
  S := SignsOf(X);
  Result := RawPow(Base, X);
  if Base.IsZero then
  begin
    if S = [sgPositive] then
      Exit(CZero);
    if S = [sgNegative] then
      Exit(CZoo);
    if S = [sgOther] then
      Exit(CNan);
    AsCoeffMul(X, C, R);
    if NumberSign(C) < 0 then
      Exit(RawPow(CZoo, R));
    if not C.IsOne then
      Exit(PowOf(Base, R));
  end
  else if Base.IsConstant('oo') then
  begin
    if S = [sgPositive] then
      Exit(CInf);
    if S = [sgNegative] then
      Exit(CZero);
  end
  else if Base.IsConstant('-oo') and (X.Kind = ekNumber) then
  begin
    if S = [sgNegative] then
      Exit(CZero);
    if Parity(X, IsOdd) then
      if IsOdd then
        Exit(CNegInf)
      else
        Exit(CInf);
    Exit(MulOf([PowOf(CMinusOne, X), CInf]));
  end
  else if Base.IsConstant('zoo') and (X.Kind = ekNumber) then
    if S = [sgPositive] then
      Exit(CZoo)
    else
      Exit(CZero);
end;

function PowOf(const Base, Exponent: TExpr): TExpr;
var
  IsOdd: Boolean;
  K, J: Integer;
  Args, Rest: TExprArray;
  L, W: TExpr;
  V: Integer;
begin
  if Exponent.IsConstant('zoo') or Exponent.IsConstant('nan') then
    Exit(CNan);
  if Exponent.IsZero then
    Exit(COne);
  if Exponent.IsOne then
    Exit(Base);
  if Base.IsConstant('nan') then
    Exit(CNan);
  if Base.IsOne then
    if IsInfinite(Exponent) then
      Exit(CNan)
    else
      Exit(COne);
  if Base.IsConstant('E') then
    Exit(Exp(Exponent));
  if IsInfinite(Exponent) then
  begin
    if Exponent.IsConstant('-oo') then
      Exit(PowOf(PowOf(Base, CMinusOne), CInf));
    if Base.IsConstant('oo') then
      Exit(CInf);
    { compare with 1 and -1 }
    if not (sgOther in SignsOf(Base)) then
    begin
      if IsPositive(AddOf([Base, CMinusOne])) then
        Exit(CInf);
      if IsPositive(AddOf([Base, COne])) and
        IsNegative(AddOf([Base, CMinusOne])) then
        Exit(CZero);
      if IsNegative(AddOf([Base, COne])) then
        Exit(CZoo);
    end;
    Exit(RawPow(Base, Exponent));
  end;
  if Base.IsZero or (IsNumeric(Base) and (Base.Kind <> ekNumber)) then
    Exit(PowerOfSpecial(Base, Exponent));
  if (Base.Kind = ekNumber) and (Exponent.Kind = ekNumber) then
  begin
    if Exponent.IsInteger then
      Exit(Number(NumPower(N(Base).Number, N(Exponent).Number.Num)));
    Exit(NumberRoot(Base, Exponent));
  end;
  { (-2)**(2*n) is 2**(2*n) }
  if (Base.Kind = ekNumber) and (NumberSign(Base) < 0) and
    Parity(Exponent, IsOdd) then
  begin
    W := PowOf(NumMul(Base, CMinusOne), Exponent);
    if IsOdd then
      W := MulOf([CMinusOne, W]);
    Exit(W);
  end;
  { x**(y/log(x)) is E**y }
  if Exponent.Kind in [ekMul, ekPow] then
  begin
    Args := FactorsOf(Exponent);
    for K := 0 to High(Args) do
      if (Args[K].Kind = ekPow) and IsMinusOne(N(Args[K]).Args[1]) and
        N(Args[K]).Args[0].IsFunction('log') and
        (N(N(Args[K]).Args[0]).Args[0] = Base) then
      begin
        Rest := nil;
        for J := 0 to High(Args) do
          if J <> K then
            AppendExpr(Rest, Args[J]);
        Exit(Exp(MulOf(Rest)));
      end;
  end;
  if Base.IsConstant('I') and (Exponent.Kind = ekNumber) then
  begin
    if Exponent.IsInteger then
    begin
      V := N(Exponent).Number.Num.Limbs[0] and 3;
      if N(Exponent).Number.Num.Negative then
        V := (4 - V) and 3;
      case V of
        0: Exit(COne);
        1: Exit(CIConst);
        2: Exit(CMinusOne);
      else
        Exit(MulOf([CMinusOne, CIConst]));
      end;
    end;
    { I**(5/2) is -sqrt(I) }
    L := Number(Fractions.FractionMod(N(Exponent).Number,
      Fractions.FractionInt(2)));
    W := Number(Fractions.FractionDiv(Fractions.FractionSub(
      N(Exponent).Number, N(L).Number), Fractions.FractionInt(2)));
    Result := RawPow(Base, L);
    if L.IsOne then
      Result := CIConst;
    if Parity(W, IsOdd) and IsOdd then
      Result := RawMul([CMinusOne, Result]);
    Exit;
  end;
  case Base.Kind of
    ekMul:
      Exit(PowerOfProduct(Base, Exponent));
    ekPow:
      Exit(PowerOfPower(Base, Exponent));
    ekAdd:
      Exit(PowerOfSum(Base, Exponent));
    ekFunction:
      if Base.Name = 'exp' then
      begin
        Result := PowerOfPower(Base, Exponent);
        Exit;
      end
      else if (Base.Name = 'Abs') and Exponent.IsInteger and
        IsReal(N(Base).Args[0]) then
      begin
        { Abs(x)**2 is x**2 }
        Parity(Exponent, IsOdd);
        if not IsOdd then
          Exit(PowOf(N(Base).Args[0], Exponent));
        if not IsMinusOne(Exponent) then
          Exit(MulOf([PowOf(N(Base).Args[0], NumAdd(Exponent, CMinusOne)),
            Base]));
      end;
  end;
  Result := RawPow(Base, Exponent);
end;

{ ---- functions ---- }

function Sqrt(const X: TExpr): TExpr;
begin
  Result := PowOf(X, CHalf);
end;

function Exp(const X: TExpr): TExpr;
var
  C, W, LogArg, V: TExpr;
  Args, Coeffs, Outs, Adds: TExprArray;
  K: Integer;
  F: TFraction;
  Changed: Boolean;
begin
  if X.IsZero then
    Exit(COne);
  if X.IsOne then
    Exit(CEConst);
  if X.IsConstant('oo') then
    Exit(CInf);
  if X.IsConstant('-oo') then
    Exit(CZero);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if X.IsFunction('log') then
    Exit(N(X).Args[0]);
  if X.Kind = ekMul then
  begin
    if CoefficientOf(X, CPiConst, W) and CoefficientOf(W, CIConst, C) and
      (C.Kind = ekNumber) then
    begin
      { exp(I*pi*c), c from -1 to 1 }
      F := Fractions.FractionMod(N(C).Number, Fractions.FractionInt(2));
      if Fractions.FractionIsInteger(F) then
        if BigNum.BigIsZero(F.Num) then
          Exit(COne)
        else
          Exit(CMinusOne);
      if Fractions.FractionEqual(F, Fractions.FractionInt(1, 2)) then
        Exit(CIConst);
      if Fractions.FractionEqual(F, Fractions.FractionInt(3, 2)) then
        Exit(MulOf([CMinusOne, CIConst]));
      if Fractions.FractionCompare(F, Fractions.FractionInt(1)) > 0 then
        F := Fractions.FractionSub(F, Fractions.FractionInt(2));
      if not Fractions.FractionEqual(F, N(C).Number) then
        Exit(RawFunc('exp', MulOf([Number(F), CPiConst, CIConst])));
    end;
    { exp(2*log(x)) is x**2 }
    Args := N(X).Args;
    Coeffs := nil;
    LogArg := CZero;
    for K := 0 to High(Args) do
      if Args[K].IsFunction('log') and LogArg.IsZero then
        LogArg := N(Args[K]).Args[0]
      else if IsConstantExpr(Args[K]) and IsReal(Args[K]) and
        not Args[K].IsFunction('log') and not IsInfinite(Args[K]) then
        AppendExpr(Coeffs, Args[K])
      else
        Exit(RawFunc('exp', X));
    if not LogArg.IsZero then
      Exit(PowOf(LogArg, MulOf(Coeffs)));
  end
  else if X.Kind = ekAdd then
  begin
    { exp(x + log(y)) is y*exp(x) }
    Args := N(X).Args;
    Outs := nil;
    Adds := nil;
    Changed := False;
    for K := 0 to High(Args) do
    begin
      if Args[K].IsOne then
      begin
        AppendExpr(Adds, Args[K]);
        Continue;
      end;
      V := Exp(Args[K]);
      if V.IsFunction('exp') then
      begin
        if N(V).Args[0] <> Args[K] then
          Changed := True;
        AppendExpr(Adds, N(V).Args[0]);
      end
      else
        AppendExpr(Outs, V);
    end;
    if (Length(Outs) > 0) or Changed then
    begin
      V := AddOf(Adds);
      if V.IsZero then
        V := COne
      else if V.IsOne then
        V := CEConst
      else
        V := RawFunc('exp', V);
      AppendExpr(Outs, V);
      Exit(MulOf(Outs));
    end;
  end;
  Result := RawFunc('exp', X);
end;

{ the exponent of a constant exp(R + S*I) with S from -pi to pi }
function FoldExponent(const X: TExpr; out R: TExpr): Boolean;
var
  Args: TExprArray;
  K: Integer;
  S, C: TExpr;
  V: TComplex;
  Turns: Int64;
begin
  Result := False;
  S := CZero;
  Args := TermsOf(X);
  for K := 0 to High(Args) do
    if CoefficientOf(Args[K], CIConst, C) then
      S := AddOf([S, C])
    else if not IsReal(Args[K]) then
      Exit;
  if S.IsZero or not IsReal(S) or not TryValue(S, V) or
    (System.Abs(V.Re) > 1e9) then
    Exit;
  Turns := Ceil64(V.Re / (2 * System.Pi) - 0.5);
  R := AddOf([X, MulOf([Whole(-2 * Turns), CPiConst, CIConst])]);
  Result := True;
end;

function Log(const X: TExpr): TExpr;
var
  C, T, Angle: TExpr;
  Re, Im: TFraction;
  D: TExpr;
begin
  if X.Kind = ekNumber then
  begin
    if X.IsZero then
      Exit(CZoo);
    if X.IsOne then
      Exit(CZero);
    if IsUnit(N(X).Number.Num, False) then
      Exit(MulOf([CMinusOne, Log(Number(N(X).Number.Den))]));
  end;
  if IsInfinite(X) then
    Exit(CInf);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(X);
  if X.IsConstant('E') then
    Exit(COne);
  if X.IsFunction('exp') and IsReal(N(X).Args[0]) then
    Exit(N(X).Args[0]);
  if IsConstantExpr(X) then
  begin
    { log(exp(12*I)) is 12*I - 4*I*pi }
    if X.IsFunction('exp') and FoldExponent(N(X).Args[0], T) then
      Exit(T);
    if IsNegative(X) then
      Exit(AddOf([MulOf([CPiConst, CIConst]), Log(MulOf([CMinusOne, X]))]));
    if CoefficientOf(X, CIConst, C) and (C.Kind = ekNumber) then
    begin
      T := MulOf([CPiConst, CIConst, CHalf]);
      if NumberSign(C) < 0 then
        Exit(AddOf([MulOf([CMinusOne, T]), Log(NumMul(CMinusOne, C))]));
      Exit(AddOf([T, Log(C)]));
    end;
    { log(1 + I) is log(sqrt(2)) + I*pi/4 }
    if PureComplex(X, Re, Im) and Fractions.FractionEqual(
      Fractions.FractionAbs(Re), Fractions.FractionAbs(Im)) then
    begin
      D := MulOf([Number(Fractions.FractionAbs(Re)), Sqrt(CTwo)]);
      Angle := Rational(1, 4);
      if BigNum.BigSign(Re.Num) < 0 then
        Angle := Rational(3, 4);
      if BigNum.BigSign(Im.Num) < 0 then
        Angle := NumMul(CMinusOne, Angle);
      Exit(AddOf([Log(D), MulOf([Angle, CPiConst, CIConst])]));
    end;
  end;
  Result := RawFunc('log', X);
end;

{ the K of F = K*pi; False when there is no pi in F }
function PiCoeff(const F: TExpr; out K: TExpr): Boolean;
begin
  K := CZero;
  Result := F.IsZero or CoefficientOf(F, CPiConst, K);
end;

{ the number K without the whole multiples of M }
function ModNumber(const K: TExpr; M: Int64): TExpr;
begin
  Result := Number(Fractions.FractionMod(N(K).Number,
    Fractions.FractionInt(M)));
end;

{ _peeloff_pi: x + 3*pi/2 is x and 3/2, in halves. False when there is
  nothing to take off }
function PeelOffPi(const F: TExpr; out Rest, M: TExpr): Boolean;
var
  K: Integer;
  C, Sum: TExpr;
  Args: TExprArray;
  M1: TFraction;
begin
  Result := False;
  if F.Kind <> ekAdd then
    Exit;
  Sum := CZero;
  Args := nil;
  for K := 0 to F.ArgCount - 1 do
    if CoefficientOf(N(F).Args[K], CPiConst, C) and (C.Kind = ekNumber) then
      Sum := NumAdd(Sum, C)
    else
      AppendExpr(Args, N(F).Args[K]);
  if Sum.IsZero then
    Exit;
  M1 := Fractions.FractionMod(N(Sum).Number, Fractions.FractionInt(1, 2));
  M := Number(Fractions.FractionSub(N(Sum).Number, M1));
  if M.IsZero then
    Exit;
  AppendExpr(Args, MulOf([Number(M1), CPiConst]));
  Rest := AddOf(Args);
  Result := True;
end;

{ cos(p*pi/q) with roots; False for the angles that sympy leaves as they
  are }
function CosPi(const K: TExpr; out R: TExpr): Boolean;
const
  { an angle as the difference of two others }
  TABLE: array[0..7, 0..2] of Integer = ((12, 3, 4), (20, 4, 5), (30, 5, 6),
    (15, 6, 10), (24, 6, 8), (40, 8, 10), (60, 20, 30), (120, 40, 60));
var
  P, Q, T: Int64;
  A, B, SA, SB, H: TExpr;
begin
  Result := False;
  if not BigNum.BigTryToInt64(N(ModNumber(K, 2)).Number.Num, P) or
    not BigNum.BigTryToInt64(N(K).Number.Den, Q) then
    Exit;
  if P > Q then
  begin
    { cos(a - pi) = -cos(a) }
    Result := CosPi(Rational(P - Q, Q), R);
    if Result then
      R := MulOf([CMinusOne, R]);
    Exit;
  end;
  if 2 * P > Q then
  begin
    Result := CosPi(Rational(Q - P, Q), R);
    if Result then
      R := MulOf([CMinusOne, R]);
    Exit;
  end;
  R := CZero;
  case Q of
    1: R := COne;
    2: ;
    3: R := CHalf;
    5:
      begin
        { (1 + sqrt(5))/4 for 1, (-1 + sqrt(5))/4 for 2 }
        R := AddOf([Rational(3 - 2 * P, 4), MulOf([Rational(1, 4),
          Sqrt(Whole(5))])]);
      end;
  else
    for T := 0 to High(TABLE) do
      if TABLE[T, 0] = Q then
      begin
        { cos(a - b) = cos(a)*cos(b) + sin(a)*sin(b) }
        if not CosPi(Rational(P, TABLE[T, 1]), A) or
          not CosPi(Rational(P, TABLE[T, 2]), B) or
          not CosPi(NumAdd(CHalf, Rational(-P, TABLE[T, 1])), SA) or
          not CosPi(NumAdd(CHalf, Rational(-P, TABLE[T, 2])), SB) then
          Exit;
        R := AddOf([MulOf([A, B]), MulOf([SA, SB])]);
        Exit(True);
      end;
    if Odd(Q) or (Q > 12) then
      Exit;
    { cos(a/2) = sqrt((1 + cos(a))/2) }
    if not CosPi(Rational(2 * P, Q), H) then
      Exit;
    R := Sqrt(MulOf([CHalf, AddOf([COne, H])]));
  end;
  Result := True;
end;

{ sin(x) or cos(x) of x = K*pi: exact, or the angle between 0 and pi/2 }
function TrigPi(const Name: string; const K, X: TExpr): TExpr;
var
  R, V: TExpr;
  Minus: Boolean;
begin
  V := ModNumber(K, 2);
  if Name = 'sin' then
  begin
    { sin(a) = cos(pi/2 - a) }
    if CosPi(NumAdd(CHalf, NumMul(CMinusOne, V)), R) then
      Exit(R);
    Minus := Fractions.FractionCompare(N(V).Number,
      Fractions.FractionInt(1)) > 0;
    if Minus then
      V := NumAdd(V, CMinusOne);
    if Fractions.FractionCompare(N(V).Number,
      Fractions.FractionInt(1, 2)) > 0 then
      V := NumAdd(COne, NumMul(CMinusOne, V));
  end
  else
  begin
    if CosPi(V, R) then
      Exit(R);
    Minus := False;
    if Fractions.FractionCompare(N(V).Number,
      Fractions.FractionInt(1)) > 0 then
    begin
      V := NumAdd(V, CMinusOne);
      Minus := not Minus;
    end;
    if Fractions.FractionCompare(N(V).Number,
      Fractions.FractionInt(1, 2)) > 0 then
    begin
      V := NumAdd(COne, NumMul(CMinusOne, V));
      Minus := not Minus;
    end;
  end;
  Result := RawFunc(Name, MulOf([V, CPiConst]));
  if Minus then
    Result := MulOf([CMinusOne, Result]);
end;

{ 1 + x**2 and 1 - x**2 under a root }
function RootOnePlus(const X: TExpr; Sign: Integer): TExpr;
begin
  Result := Sqrt(AddOf([COne, MulOf([Whole(Sign), PowOf(X, CTwo)])]));
end;

function Sin(const X: TExpr): TExpr;
var
  C, Rest: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if IsNumeric(X) and (X.Kind <> ekNumber) then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Sin(MulOf([CMinusOne, X]))]));
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Sinh(C)]));
  if PiCoeff(X, C) then
    if IsWhole(C) then
      Exit(CZero)
    else if C.Kind = ekNumber then
      Exit(TrigPi('sin', C, X));
  if PeelOffPi(X, Rest, C) then
  begin
    C := MulOf([C, CPiConst]);
    Exit(AddOf([MulOf([Sin(C), Cos(Rest)]), MulOf([Cos(C), Sin(Rest)])]));
  end;
  if X.Kind = ekFunction then
  begin
    C := N(X).Args[0];
    case X.Name of
      'asin': Exit(C);
      'acos': Exit(RootOnePlus(C, -1));
      'atan': Exit(MulOf([C, PowOf(RootOnePlus(C, 1), CMinusOne)]));
    end;
  end;
  Result := RawFunc('sin', X);
end;

function Cos(const X: TExpr): TExpr;
var
  C, Rest: TExpr;
  IsOdd: Boolean;
begin
  if X.IsZero then
    Exit(COne);
  if IsNumeric(X) and (X.Kind <> ekNumber) then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(Cos(MulOf([CMinusOne, X])));
  if ImagCoeff(X, C) then
    Exit(Cosh(C));
  if PiCoeff(X, C) then
    if C.Kind = ekNumber then
      Exit(TrigPi('cos', C, X))
    else if IsWhole(C) then
      if Parity(C, IsOdd) and not IsOdd then
        Exit(COne)
      else
        Exit(PowOf(CMinusOne, C));
  if PeelOffPi(X, Rest, C) then
  begin
    C := MulOf([C, CPiConst]);
    Exit(AddOf([MulOf([Cos(C), Cos(Rest)]), MulOf([CMinusOne, Sin(C),
      Sin(Rest)])]));
  end;
  if X.Kind = ekFunction then
  begin
    C := N(X).Args[0];
    case X.Name of
      'acos': Exit(C);
      'asin': Exit(RootOnePlus(C, -1));
      'atan': Exit(PowOf(RootOnePlus(C, 1), CMinusOne));
    end;
  end;
  Result := RawFunc('cos', X);
end;

{ tan(k*pi) or cot(k*pi) of a number k }
function TanPi(const Name: string; const K: TExpr): TExpr;
var
  V, S, C, T: TExpr;
  Minus, Known: Boolean;
begin
  V := ModNumber(K, 1);
  if V.IsZero then
    if Name = 'tan' then
      Exit(CZero)
    else
      Exit(CZoo);
  { between 0 and pi/2 }
  Minus := Fractions.FractionCompare(N(V).Number,
    Fractions.FractionInt(1, 2)) > 0;
  if Minus then
    V := NumAdd(COne, NumMul(CMinusOne, V));
  if V = CHalf then
    if Name = 'tan' then
      Exit(CZoo)
    else
      Exit(CZero);
  T := CZero;
  Known := False;
  if Name = 'cot' then
    V := NumAdd(CHalf, NumMul(CMinusOne, V));
  if BigNum.BigEqual(N(V).Number.Den, BigNum.BigFromInt64(5)) or
    BigNum.BigEqual(N(V).Number.Den, BigNum.BigFromInt64(10)) then
  begin
    { tan(pi/10) = sqrt(1 - 2*sqrt(5)/5), tan(pi/5) = sqrt(5 - 2*sqrt(5)) }
    if BigNum.BigEqual(N(V).Number.Den, BigNum.BigFromInt64(5)) then
    begin
      S := Whole(5);
      C := CTwo;
    end
    else
    begin
      S := COne;
      C := Rational(2, 5);
    end;
    if BigNum.BigEqual(N(V).Number.Num, BigNum.BigFromInt64(1)) then
      C := NumMul(C, CMinusOne);
    T := Sqrt(AddOf([S, MulOf([C, Sqrt(Whole(5))])]));
    Known := True;
  end
  else
  begin
    { tan(a) = (1 - cos(2a))/sin(2a) }
    S := NumMul(CTwo, V);
    T := NumAdd(CHalf, NumMul(CMinusOne, S));
    if CosPi(S, C) and CosPi(T, S) then
    begin
      T := AddOf([PowOf(S, CMinusOne), MulOf([CMinusOne, C,
        PowOf(S, CMinusOne)])]);
      Known := True;
    end;
  end;
  if not Known then
  begin
    if Name = 'cot' then
      V := NumAdd(CHalf, NumMul(CMinusOne, V));
    T := RawFunc(Name, MulOf([V, CPiConst]));
  end;
  if Minus then
    T := MulOf([CMinusOne, T]);
  Result := T;
end;

function Tan(const X: TExpr): TExpr;
var
  C, Rest: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if IsNumeric(X) and (X.Kind <> ekNumber) then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Tan(MulOf([CMinusOne, X]))]));
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Tanh(C)]));
  if PiCoeff(X, C) then
    if IsWhole(C) then
      Exit(CZero)
    else if C.Kind = ekNumber then
      Exit(TanPi('tan', C));
  if PeelOffPi(X, Rest, C) then
    if C.IsInteger then
      Exit(Tan(Rest))
    else
      Exit(MulOf([CMinusOne, Cot(Rest)]));
  if X.Kind = ekFunction then
  begin
    C := N(X).Args[0];
    case X.Name of
      'atan': Exit(C);
      'asin': Exit(MulOf([C, PowOf(RootOnePlus(C, -1), CMinusOne)]));
      'acos': Exit(MulOf([RootOnePlus(C, -1), PowOf(C, CMinusOne)]));
    end;
  end;
  Result := RawFunc('tan', X);
end;

function Cot(const X: TExpr): TExpr;
var
  C, Rest: TExpr;
begin
  if X.IsZero then
    Exit(CZoo);
  if IsNumeric(X) and (X.Kind <> ekNumber) then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Cot(MulOf([CMinusOne, X]))]));
  if ImagCoeff(X, C) then
    Exit(MulOf([CMinusOne, CIConst, Coth(C)]));
  if PiCoeff(X, C) then
    if IsWhole(C) then
      Exit(CZoo)
    else if C.Kind = ekNumber then
      Exit(TanPi('cot', C));
  if PeelOffPi(X, Rest, C) then
    if C.IsInteger then
      Exit(Cot(Rest))
    else
      Exit(MulOf([CMinusOne, Tan(Rest)]));
  if X.Kind = ekFunction then
  begin
    C := N(X).Args[0];
    case X.Name of
      'atan': Exit(PowOf(C, CMinusOne));
      'asin': Exit(MulOf([RootOnePlus(C, -1), PowOf(C, CMinusOne)]));
      'acos': Exit(MulOf([C, PowOf(RootOnePlus(C, -1), CMinusOne)]));
    end;
  end;
  Result := RawFunc('cot', X);
end;

{ sec and csc: 1/cos(x) and 1/sin(x) when these are not left as they are }
function Reciprocal(const Name, Of_: string; const X: TExpr): TExpr;
var
  V, C, R: TExpr;
begin
  if Of_ = 'cos' then
    V := Cos(X)
  else
    V := Sin(X);
  AsCoeffMul(V, C, R);
  if R.Kind = ekFunction then
    if R.Name = 'cos' then
      Exit(MulOf([PowOf(C, CMinusOne), RawFunc('sec', N(R).Args[0])]))
    else if R.Name = 'sin' then
      Exit(MulOf([PowOf(C, CMinusOne), RawFunc('csc', N(R).Args[0])]));
  Result := PowOf(V, CMinusOne);
end;

function Sec(const X: TExpr): TExpr;
begin
  Result := Reciprocal('sec', 'cos', X);
end;

function Csc(const X: TExpr): TExpr;
begin
  Result := Reciprocal('csc', 'sin', X);
end;

{ the angle K*pi, K = P/120, at which sin (or tan) has the value X; False
  when there is none among the known ones }
function KnownAngle(const Name: string; const X: TExpr; out Angle: TExpr):
  Boolean;
var
  V: TComplex;
  A: Double;
  P: Int64;
  T: TExpr;
begin
  Result := False;
  if not IsConstantExpr(X) or not IsReal(X) or not TryValue(X, V) then
    Exit;
  if Name = 'sin' then
  begin
    if System.Abs(V.Re) > 1 then
      Exit;
    A := ArcSin(V.Re)
  end
  else
    A := ArcTan(V.Re);
  A := A / System.Pi * 120;
  P := Round(A);
  if System.Abs(A - P) > 1e-7 then
    Exit;
  Angle := MulOf([Rational(P, 120), CPiConst]);
  if Name = 'sin' then
    T := Sin(Angle)
  else
    T := Tan(Angle);
  if T <> X then
  begin
    { the same number can be written in more than one way: both are square
      roots of the same }
    T := AddOf([PowOf(T, CTwo), MulOf([CMinusOne, PowOf(X, CTwo)])]);
    if not T.IsZero then
      Exit;
  end;
  Result := True;
end;

{ asin(sin(3)) is pi - 3: a constant Angle brought into the range that the
  inverse function has. Period in units of pi }
function FoldAngle(const Angle: TExpr; const Name: string; out R: TExpr):
  Boolean;
var
  V: TComplex;
  Turns: Int64;
  A: Double;
begin
  Result := False;
  if not IsConstantExpr(Angle) or not IsReal(Angle) or
    not TryValue(Angle, V) or (System.Abs(V.Re) > 1e9) then
    Exit;
  A := V.Re / System.Pi;
  if Name = 'cos' then
  begin
    Turns := Floor64(A);
    R := AddOf([Angle, MulOf([Whole(-Turns), CPiConst])]);
    if Odd(Turns) then
      R := AddOf([CPiConst, MulOf([CMinusOne, R])]);
  end
  else
  begin
    Turns := Floor64(A + 0.5);
    R := AddOf([Angle, MulOf([Whole(-Turns), CPiConst])]);
    if Odd(Turns) and (Name = 'sin') then
      R := MulOf([CMinusOne, R]);
  end;
  Result := True;
end;

function Asin(const X: TExpr): TExpr;
var
  C, R: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsOne then
    Exit(MulOf([CHalf, CPiConst]));
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(X);
  if X.IsConstant('oo') then
    Exit(MulOf([CNegInf, CIConst]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Asin(MulOf([CMinusOne, X]))]));
  if KnownAngle('sin', X, R) then
    Exit(R);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Asinh(C)]));
  if X.IsFunction('sin') and FoldAngle(N(X).Args[0], 'sin', R) then
    Exit(R);
  if X.IsFunction('cos') and FoldAngle(N(X).Args[0], 'cos', R) then
    Exit(AddOf([MulOf([CHalf, CPiConst]), MulOf([CMinusOne, R])]));
  Result := RawFunc('asin', X);
end;

function Acos(const X: TExpr): TExpr;
var
  R: TExpr;
begin
  if X.IsZero then
    Exit(MulOf([CHalf, CPiConst]));
  if X.IsOne then
    Exit(CZero);
  if IsMinusOne(X) then
    Exit(CPiConst);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(X);
  if X.IsConstant('oo') then
    Exit(MulOf([CInf, CIConst]));
  if X.IsConstant('-oo') then
    Exit(MulOf([CNegInf, CIConst]));
  if KnownAngle('sin', X, R) then
    Exit(AddOf([MulOf([CHalf, CPiConst]), MulOf([CMinusOne, R])]));
  if ImagCoeff(X, R) then
    Exit(AddOf([MulOf([CHalf, CPiConst]), MulOf([CMinusOne, Asin(X)])]));
  if X.IsFunction('cos') and FoldAngle(N(X).Args[0], 'cos', R) then
    Exit(R);
  if X.IsFunction('sin') and FoldAngle(N(X).Args[0], 'sin', R) then
    Exit(AddOf([MulOf([CHalf, CPiConst]), MulOf([CMinusOne, R])]));
  Result := RawFunc('acos', X);
end;

function Atan(const X: TExpr): TExpr;
var
  C, R: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsConstant('oo') then
    Exit(MulOf([CHalf, CPiConst]));
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Atan(MulOf([CMinusOne, X]))]));
  if KnownAngle('tan', X, R) then
    Exit(R);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Atanh(C)]));
  if X.IsFunction('tan') and FoldAngle(N(X).Args[0], 'tan', R) then
    Exit(R);
  Result := RawFunc('atan', X);
end;

{ for the hyperbolic functions: x of asinh(x), acosh(x) or atanh(x) }
function InverseOf(const F: TExpr; out Name: string; out X: TExpr): Boolean;
begin
  Result := (F.Kind = ekFunction) and ((F.Name = 'asinh') or
    (F.Name = 'acosh') or (F.Name = 'atanh'));
  if Result then
  begin
    Name := F.Name;
    X := N(F).Args[0];
  end;
end;

{ sqrt(x - 1)*sqrt(x + 1), which is not sqrt(x**2 - 1) for every x }
function RootBoth(const X: TExpr): TExpr;
begin
  Result := MulOf([Sqrt(AddOf([X, CMinusOne])), Sqrt(AddOf([X, COne]))]);
end;

function Sinh(const X: TExpr): TExpr;
var
  C: TExpr;
  Name: string;
begin
  if X.IsZero then
    Exit(CZero);
  if IsInfinite(X) then
    Exit(X);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Sin(C)]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Sinh(MulOf([CMinusOne, X]))]));
  if InverseOf(X, Name, C) then
    case Name of
      'asinh': Exit(C);
      'acosh': Exit(RootBoth(C));
      'atanh': Exit(MulOf([C, PowOf(RootOnePlus(C, -1), CMinusOne)]));
    end;
  Result := RawFunc('sinh', X);
end;

function Cosh(const X: TExpr): TExpr;
var
  C: TExpr;
  Name: string;
begin
  if X.IsZero then
    Exit(COne);
  if IsInfinite(X) then
    Exit(CInf);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if ImagCoeff(X, C) then
    Exit(Cos(C));
  if CouldExtractMinus(X) then
    Exit(Cosh(MulOf([CMinusOne, X])));
  if InverseOf(X, Name, C) then
    case Name of
      'asinh': Exit(RootOnePlus(C, 1));
      'acosh': Exit(C);
      'atanh': Exit(PowOf(RootOnePlus(C, -1), CMinusOne));
    end;
  Result := RawFunc('cosh', X);
end;

function Tanh(const X: TExpr): TExpr;
var
  C: TExpr;
  Name: string;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsConstant('oo') then
    Exit(COne);
  if X.IsConstant('-oo') then
    Exit(CMinusOne);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Tan(C)]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Tanh(MulOf([CMinusOne, X]))]));
  if InverseOf(X, Name, C) then
    case Name of
      'asinh': Exit(MulOf([C, PowOf(RootOnePlus(C, 1), CMinusOne)]));
      'acosh': Exit(MulOf([RootBoth(C), PowOf(C, CMinusOne)]));
      'atanh': Exit(C);
    end;
  Result := RawFunc('tanh', X);
end;

function Coth(const X: TExpr): TExpr;
var
  C: TExpr;
  Name: string;
begin
  if X.IsZero then
    Exit(CZoo);
  if X.IsConstant('oo') then
    Exit(COne);
  if X.IsConstant('-oo') then
    Exit(CMinusOne);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if ImagCoeff(X, C) then
    Exit(MulOf([CMinusOne, CIConst, Cot(C)]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Coth(MulOf([CMinusOne, X]))]));
  if InverseOf(X, Name, C) then
    case Name of
      'asinh': Exit(MulOf([RootOnePlus(C, 1), PowOf(C, CMinusOne)]));
      'acosh': Exit(MulOf([C, PowOf(RootBoth(C), CMinusOne)]));
      'atanh': Exit(PowOf(C, CMinusOne));
    end;
  Result := RawFunc('coth', X);
end;

function Asinh(const X: TExpr): TExpr;
var
  C: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsOne then
    Exit(Log(AddOf([Sqrt(CTwo), COne])));
  if IsMinusOne(X) then
    Exit(Log(AddOf([Sqrt(CTwo), CMinusOne])));
  if IsInfinite(X) or X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(X);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Asin(C)]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Asinh(MulOf([CMinusOne, X]))]));
  if X.IsFunction('sinh') and IsConstantExpr(X) and
    IsReal(N(X).Args[0]) then
    Exit(N(X).Args[0]);
  Result := RawFunc('asinh', X);
end;

function Acosh(const X: TExpr): TExpr;
var
  R: TExpr;
begin
  if X.IsZero then
    Exit(MulOf([CHalf, CPiConst, CIConst]));
  if X.IsOne then
    Exit(CZero);
  if IsMinusOne(X) then
    Exit(MulOf([CPiConst, CIConst]));
  if IsInfinite(X) then
    Exit(CInf);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(X);
  { cos(a) between -1 and 1 }
  if KnownAngle('sin', X, R) then
    Exit(MulOf([CIConst, Acos(X)]));
  if X.IsFunction('cosh') and IsConstantExpr(X) and
    IsReal(N(X).Args[0]) then
    Exit(Abs(N(X).Args[0]));
  Result := RawFunc('acosh', X);
end;

function Atanh(const X: TExpr): TExpr;
var
  C: TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsOne then
    Exit(CInf);
  if IsMinusOne(X) then
    Exit(CNegInf);
  if X.IsConstant('oo') then
    Exit(MulOf([Rational(-1, 2), CPiConst, CIConst]));
  if X.IsConstant('-oo') then
    Exit(MulOf([CHalf, CPiConst, CIConst]));
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if ImagCoeff(X, C) then
    Exit(MulOf([CIConst, Atan(C)]));
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Atanh(MulOf([CMinusOne, X]))]));
  if X.IsFunction('tanh') and IsConstantExpr(X) and
    IsReal(N(X).Args[0]) then
    Exit(N(X).Args[0]);
  Result := RawFunc('atanh', X);
end;

function Abs(const X: TExpr): TExpr;
var
  S: TSigns;
  K: Integer;
  Known, Unknown: TExprArray;
  A, B: TExpr;
  Re, Im: TFraction;
  IsOdd: Boolean;
begin
  if IsInfinite(X) or X.IsConstant('zoo') then
    Exit(CInf);
  if X.IsConstant('nan') then
    Exit(X);
  if X.IsConstant('I') then
    Exit(COne);
  S := SignsOf(X);
  if S <= [sgZero, sgPositive] then
    Exit(X);
  if S <= [sgZero, sgNegative] then
    Exit(MulOf([CMinusOne, X]));
  if X.IsFunction('Abs') then
    Exit(X);
  if X.Kind = ekMul then
  begin
    { what is known comes out }
    Known := nil;
    Unknown := nil;
    for K := 0 to X.ArgCount - 1 do
    begin
      B := N(X).Args[K];
      if (B.Kind = ekPow) and IsWhole(N(B).Args[1]) and
        IsNegative(N(B).Args[1]) then
      begin
        A := Abs(N(B).Args[0]);
        if A.IsFunction('Abs') then
          AppendExpr(Unknown, B)
        else
          AppendExpr(Known, PowOf(A, N(B).Args[1]));
        Continue;
      end;
      A := Abs(B);
      if A.IsFunction('Abs') then
        AppendExpr(Unknown, B)
      else
        AppendExpr(Known, A);
    end;
    if Length(Unknown) > 0 then
      AppendExpr(Known, RawFunc('Abs', MulOf(Unknown)));
    Exit(MulOf(Known));
  end;
  if (X.Kind = ekPow) and IsReal(N(X).Args[0]) and
    IsWhole(N(X).Args[1]) then
  begin
    if Parity(N(X).Args[1], IsOdd) and not IsOdd then
      Exit(X);
    Exit(PowOf(Abs(N(X).Args[0]), N(X).Args[1]));
  end;
  if PureComplex(X, Re, Im) then
    Exit(Sqrt(Number(Fractions.FractionAdd(Fractions.FractionMul(Re, Re),
      Fractions.FractionMul(Im, Im)))));
  { Abs(1 - x) is Abs(x - 1) }
  if CouldExtractMinus(X) then
    Exit(RawFunc('Abs', MulOf([CMinusOne, X])));
  Result := RawFunc('Abs', X);
end;

function Sign(const X: TExpr): TExpr;
var
  S: TSigns;
  C, R: TExpr;
begin
  S := SignsOf(X);
  if S = [sgZero] then
    Exit(CZero);
  if S = [sgPositive] then
    Exit(COne);
  if S = [sgNegative] then
    Exit(CMinusOne);
  if X.IsConstant('I') then
    Exit(X);
  AsCoeffMul(X, C, R);
  if not C.IsOne and (C.Kind = ekNumber) then
    Exit(MulOf([Whole(NumberSign(C)), Sign(R)]));
  Result := RawFunc('sign', X);
end;

function Erf(const X: TExpr): TExpr;
begin
  if X.IsZero then
    Exit(CZero);
  if X.IsConstant('oo') then
    Exit(COne);
  if X.IsConstant('-oo') then
    Exit(CMinusOne);
  if X.IsConstant('nan') or X.IsConstant('zoo') then
    Exit(CNan);
  if CouldExtractMinus(X) then
    Exit(MulOf([CMinusOne, Erf(MulOf([CMinusOne, X]))]));
  Result := RawFunc('erf', X);
end;

type
  TFunctionEntry = record
    Name: string;
    Make: function(const X: TExpr): TExpr;
  end;

const
  FUNCTION_TABLE: array[0..21] of TFunctionEntry = (
    (Name: 'exp'; Make: @Exp), (Name: 'log'; Make: @Log),
    (Name: 'sin'; Make: @Sin), (Name: 'cos'; Make: @Cos),
    (Name: 'tan'; Make: @Tan), (Name: 'cot'; Make: @Cot),
    (Name: 'sec'; Make: @Sec), (Name: 'csc'; Make: @Csc),
    (Name: 'asin'; Make: @Asin), (Name: 'acos'; Make: @Acos),
    (Name: 'atan'; Make: @Atan), (Name: 'sinh'; Make: @Sinh),
    (Name: 'cosh'; Make: @Cosh), (Name: 'tanh'; Make: @Tanh),
    (Name: 'asinh'; Make: @Asinh), (Name: 'acosh'; Make: @Acosh),
    (Name: 'atanh'; Make: @Atanh), (Name: 'Abs'; Make: @Abs),
    (Name: 'sign'; Make: @Sign), (Name: 'erf'; Make: @Erf),
    (Name: 'sqrt'; Make: @Sqrt), (Name: 'coth'; Make: @Coth));

function IsFunctionName(const Name: string): Boolean;
var
  K: Integer;
begin
  for K := 0 to High(FUNCTION_TABLE) do
    if FUNCTION_TABLE[K].Name = Name then
      Exit(True);
  Result := (Name = 'ln') or (Name = 'abs');
end;

function Func(const Name: string; const X: TExpr): TExpr;
var
  K: Integer;
begin
  for K := 0 to High(FUNCTION_TABLE) do
    if FUNCTION_TABLE[K].Name = Name then
      Exit(FUNCTION_TABLE[K].Make(X));
  { other names of Python }
  if Name = 'ln' then
    Exit(Log(X));
  if Name = 'abs' then
    Exit(Abs(X));
  raise ESymbolicError.Create('unknown function ' + Name);
end;

function Rebuild(const F: TExpr; const NewArgs: TExprArray): TExpr;
var
  K: Integer;
  Same: Boolean;
begin
  Same := True;
  for K := 0 to High(NewArgs) do
    if NewArgs[K] <> N(F).Args[K] then
      Same := False;
  { nothing has changed: keep it, also when it is not in order }
  if Same then
    Exit(F);
  case F.Kind of
    ekAdd: Result := AddOf(NewArgs);
    ekMul: Result := MulOf(NewArgs);
    ekPow: Result := PowOf(NewArgs[0], NewArgs[1]);
    ekFunction: Result := Func(F.Name, NewArgs[0]);
    ekIntegral:
      Result := Wrap(MakeNode(ekIntegral, '', NewArgs));
  else
    Result := F;
  end;
end;

function MapExpr(const F: TExpr; Map: TExprMap): TExpr;
var
  Args: TExprArray;
  K: Integer;
  R: TExpr;
begin
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    Args[K] := MapExpr(N(F).Args[K], Map);
  Result := Rebuild(F, Args);
  if Map(Result, R) then
    Result := R;
end;

{ ---- writing ---- }

{ sort_key: an expression as a tuple of its class, its parts, its exponent
  and its coefficient }
type
  TSortKey = record
    ClassA, ClassB: Integer;
    ClassName: string;
    { the parts, or the text when there are none }
    Count: Integer;
    Text: string;
    Parts: TExprArray;
    Exponent, Coeff: TExpr;
  end;

function OrderedTerms(const F: TExpr): TExprArray; forward;
function OrderedFactors(const F: TExpr): TExprArray; forward;

function FunctionRank(const Name: string): Integer;
begin
  case Name of
    'exp': Result := 10;
    'log': Result := 11;
    'sin': Result := 20;
    'cos': Result := 21;
    'tan': Result := 22;
    'cot': Result := 23;
    'sinh': Result := 30;
    'cosh': Result := 31;
    'tanh': Result := 32;
    'coth': Result := 33;
  else
    Result := 10000;
  end;
end;

{ oo, -oo and nan sort like numbers }
function IsSortNumber(const F: TExpr): Boolean;
begin
  Result := (F.Kind = ekNumber) or IsInfinite(F) or F.IsConstant('nan');
end;

function MakeSortKey(const F: TExpr): TSortKey;
var
  C, B, X: TExpr;
begin
  Result := Default(TSortKey);
  Result.Exponent := COne;
  if IsSortNumber(F) then
  begin
    Result.ClassA := 1;
    Result.ClassName := 'Number';
    Result.Coeff := F;
    Exit;
  end;
  AsCoeffMul(F, C, B);
  Result.Coeff := C;
  if B.Kind = ekPow then
  begin
    AsBaseExp(B, B, X);
    Result.Exponent := X;
  end;
  Result.Count := 1;
  case B.Kind of
    ekNumber:
      begin
        Result.ClassA := 1;
        Result.ClassName := 'Number';
        Result.Text := B.ToString;
      end;
    ekConstant:
      begin
        Result.ClassA := 2;
        Result.Text := B.Name;
        case B.Name of
          'pi': Result.ClassName := 'Pi';
          'E': Result.ClassName := 'Exp1';
          'I': Result.ClassName := 'ImaginaryUnit';
          'zoo': Result.ClassName := 'ComplexInfinity';
        else
          Result.ClassA := 1;
          Result.ClassName := 'Number';
        end;
      end;
    ekSymbol:
      begin
        Result.ClassA := 2;
        Result.ClassName := 'Symbol';
        Result.Text := B.Name;
      end;
    ekMul:
      begin
        Result.ClassA := 3;
        Result.ClassName := 'Mul';
        Result.Parts := OrderedFactors(B);
      end;
    ekAdd:
      begin
        Result.ClassA := 3;
        Result.ClassB := 1;
        Result.ClassName := 'Add';
        Result.Parts := OrderedTerms(B);
      end;
    ekPow:
      begin
        Result.ClassA := 3;
        Result.ClassB := 2;
        Result.ClassName := 'Pow';
        Result.Parts := N(B).Args;
      end;
    ekFunction:
      begin
        Result.ClassA := 4;
        Result.ClassB := FunctionRank(B.Name);
        Result.ClassName := B.Name;
        Result.Parts := N(B).Args;
      end;
    ekIntegral:
      begin
        Result.ClassA := 5;
        Result.ClassName := 'Integral';
        Result.Parts := N(B).Args;
      end;
  end;
  if Length(Result.Parts) > 0 then
    Result.Count := Length(Result.Parts);
end;

function CompareNumbers(const A, B: TExpr): Integer;
begin
  if (A.Kind = ekNumber) and (B.Kind = ekNumber) then
    Exit(Fractions.FractionCompare(N(A).Number, N(B).Number));
  if A = B then
    Exit(0);
  if IsInfinite(A) then
    Exit(NumberSign(A));
  if IsInfinite(B) then
    Exit(-NumberSign(B));
  Result := 0;
end;

function SortKeyCompare(const A, B: TExpr): Integer;
var
  KA, KB: TSortKey;
  K: Integer;
begin
  if A = B then
    Exit(0);
  KA := MakeSortKey(A);
  KB := MakeSortKey(B);
  Result := KA.ClassA - KB.ClassA;
  if Result = 0 then
    Result := KA.ClassB - KB.ClassB;
  if Result = 0 then
    Result := CompareStr(KA.ClassName, KB.ClassName);
  if Result = 0 then
    Result := KA.Count - KB.Count;
  if Result <> 0 then
    Exit;
  if KA.Count > 0 then
  begin
    Result := CompareStr(KA.Text, KB.Text);
    if Result <> 0 then
      Exit;
    for K := 0 to High(KA.Parts) do
    begin
      Result := SortKeyCompare(KA.Parts[K], KB.Parts[K]);
      if Result <> 0 then
        Exit;
    end;
    Result := SortKeyCompare(KA.Exponent, KB.Exponent);
    if Result <> 0 then
      Exit;
  end;
  Result := CompareNumbers(KA.Coeff, KB.Coeff);
end;

function OrderedFactors(const F: TExpr): TExprArray;
begin
  Result := Copy(FactorsOf(F));
  SortExprs(Result, @SortKeyCompare);
end;

{ decompose_power: exp(2*y/3) is exp(y/3) and 2 }
procedure DecomposePower(const F: TExpr; out Base: TExpr;
  out Power: TBigNum);
var
  B, X, C, Tail: TExpr;
begin
  AsBaseExp(F, B, X);
  Power := BigNum.BigFromInt64(1);
  Base := F;
  if X.Kind = ekNumber then
  begin
    Power := N(X).Number.Num;
    Base := B;
    if not X.IsInteger then
      Base := PowOf(B, Number(Fractions.FractionBig(
        BigNum.BigFromInt64(1), N(X).Number.Den)));
    Exit;
  end;
  if IsNumeric(X) then
    Exit;
  AsCoeffMul(X, C, Tail);
  if (C.Kind <> ekNumber) or C.IsOne then
    Exit;
  Power := N(C).Number.Num;
  Tail := KeepCoeff(Number(Fractions.FractionBig(BigNum.BigFromInt64(1),
    N(C).Number.Den)), Tail);
  Base := PowOf(B, Tail);
end;

type
  { a term as a monomial: the exponents of the generators, and the value of
    the coefficient }
  TTermKey = record
    Term: TExpr;
    Bases: TExprArray;
    Powers: array of TBigNum;
    Coeff: TComplex;
    Monomial: array of TBigNum;
  end;

{ as_ordered_terms: the highest powers first, as in a polynomial }
function OrderedTerms(const F: TExpr): TExprArray;
var
  Args, Pair, Gens: TExprArray;
  Keys: array of TTermKey;
  Order: array of Integer;
  K, J, M, T: Integer;
  C, R: TExpr;
  Parts: TExprArray;
  V: TComplex;

  function IsFirst(const X: TExpr): Boolean;
  begin
    Result := (X.Kind = ekNumber) or X.IsConstant('pi') or
      X.IsConstant('E') or IsInfinite(X);
  end;

  function CompareKeys(const A, B: TTermKey): Integer;
  var
    P: Integer;
  begin
    for P := 0 to High(A.Monomial) do
    begin
      Result := BigNum.BigCompare(B.Monomial[P], A.Monomial[P]);
      if Result <> 0 then
        Exit;
    end;
    { real numbers before the others }
    Result := Ord(A.Coeff.Im <> 0) - Ord(B.Coeff.Im <> 0);
    if Result <> 0 then
      Exit;
    if A.Coeff.Im <> B.Coeff.Im then
      if A.Coeff.Im < B.Coeff.Im then
        Exit(-1)
      else
        Exit(1);
    if A.Coeff.Re < B.Coeff.Re then
      Result := -1
    else if A.Coeff.Re > B.Coeff.Re then
      Result := 1;
  end;

begin
  Args := TermsOf(F);
  if Length(Args) < 2 then
    Exit(Args);
  { 1 - x, not -x + 1 }
  if Length(Args) = 2 then
  begin
    Pair := Copy(Args);
    if IsFirst(Pair[1]) and not IsFirst(Pair[0]) then
    begin
      R := Pair[0];
      Pair[0] := Pair[1];
      Pair[1] := R;
    end;
    if IsFirst(Pair[0]) and (Pair[1].Kind = ekMul) and
      (Pair[1].ArgCount = 2) and (SignsOf(Pair[0]) = [sgPositive]) and
      (N(Pair[1]).Args[0].Kind = ekNumber) and
      (NumberSign(N(Pair[1]).Args[0]) < 0) then
      Exit(Pair);
  end;
  Keys := nil;
  SetLength(Keys, Length(Args));
  Gens := nil;
  for K := 0 to High(Args) do
  begin
    Keys[K].Term := Args[K];
    AsCoeffMul(Args[K], C, R);
    Keys[K].Coeff := CMath.ComplexFrom(1, 0);
    if TryValue(C, V) then
      Keys[K].Coeff := V;
    if R.IsOne then
      Continue;
    Parts := FactorsOf(R);
    for J := 0 to High(Parts) do
    begin
      if IsConstantExpr(Parts[J]) and TryValue(Parts[J], V) then
      begin
        Keys[K].Coeff := CMath.CMul(Keys[K].Coeff, V);
        Continue;
      end;
      if IsNumeric(Parts[J]) then
      begin
        { zoo comes last }
        Keys[K].Coeff := CMath.ComplexFrom(0, 0);
        Continue;
      end;
      M := Length(Keys[K].Powers);
      SetLength(Keys[K].Powers, M + 1);
      DecomposePower(Parts[J], C, Keys[K].Powers[M]);
      AppendExpr(Keys[K].Bases, C);
      T := High(Gens);
      while (T >= 0) and (Gens[T] <> C) do
        Dec(T);
      if T < 0 then
        AppendExpr(Gens, C);
    end;
  end;
  SortExprs(Gens, @SortKeyCompare);
  for K := 0 to High(Keys) do
  begin
    SetLength(Keys[K].Monomial, Length(Gens));
    for J := 0 to High(Keys[K].Bases) do
      for T := 0 to High(Gens) do
        if Gens[T] = Keys[K].Bases[J] then
          Keys[K].Monomial[T] := Keys[K].Powers[J];
  end;
  { the longest sums that are written have some thousand terms }
  Order := nil;
  SetLength(Order, Length(Keys));
  for K := 0 to High(Keys) do
  begin
    M := 0;
    T := K;
    while M < T do
    begin
      J := (M + T) div 2;
      if CompareKeys(Keys[Order[J]], Keys[K]) <= 0 then
        M := J + 1
      else
        T := J;
    end;
    for J := K downto M + 1 do
      Order[J] := Order[J - 1];
    Order[M] := K;
  end;
  Result := nil;
  SetLength(Result, Length(Keys));
  for K := 0 to High(Keys) do
    Result[K] := Keys[Order[K]].Term;
end;

const
  PREC_ADD = 40;
  PREC_MUL = 50;
  PREC_POW = 60;
  PREC_FUNC = 70;
  PREC_ATOM = 1000;

function Precedence(const F: TExpr): Integer;
begin
  Result := PREC_ATOM;
  case F.Kind of
    ekNumber:
      if NumberSign(F) < 0 then
        Result := PREC_ADD
      else if not F.IsInteger then
        Result := PREC_MUL;
    ekConstant:
      if F.IsConstant('-oo') then
        Result := PREC_ADD;
    ekAdd: Result := PREC_ADD;
    ekMul:
      if CouldExtractMinus(F) then
        Result := PREC_ADD
      else
        Result := PREC_MUL;
    ekPow: Result := PREC_POW;
    ekFunction: Result := PREC_FUNC;
  end;
end;

{ in brackets when it binds no stronger than Level }
function InBrackets(const F: TExpr; Level: Integer): string;
begin
  Result := F.ToString;
  if Precedence(F) <= Level then
    Result := '(' + Result + ')';
end;

function PowToString(const Base, Exponent: TExpr): string;
var
  H: TExpr;
begin
  if Exponent = CHalf then
    Exit('sqrt(' + Base.ToString + ')');
  if Exponent.Kind = ekNumber then
  begin
    H := NumMul(Exponent, CMinusOne);
    if H = CHalf then
      Exit('1/sqrt(' + Base.ToString + ')');
    if H.IsOne then
      Exit('1/' + InBrackets(Base, PREC_POW));
  end;
  Result := InBrackets(Base, PREC_POW) + '**' +
    InBrackets(Exponent, PREC_POW);
end;

function AddToString(const F: TExpr): string;
var
  Terms: TExprArray;
  K: Integer;
  T: string;
  Minus: Boolean;
begin
  Terms := OrderedTerms(F);
  Result := '';
  for K := 0 to High(Terms) do
  begin
    T := Terms[K].ToString;
    Minus := (T <> '') and (T[1] = '-') and (Terms[K].Kind <> ekAdd);
    if Minus then
      Delete(T, 1, 1);
    if Terms[K].Kind = ekAdd then
      T := '(' + T + ')';
    if K = 0 then
    begin
      if Minus then
        Result := '-';
    end
    else if Minus then
      Result := Result + ' - '
    else
      Result := Result + ' + ';
    Result := Result + T;
  end;
end;

function MulToString(const F: TExpr): string;
var
  C, R, B, X, XC, XR: TExpr;
  Factors: TExprArray;
  Above, Below, Text: string;
  K, CountBelow, Prec: Integer;

  procedure PutAbove(const S: string);
  begin
    if Above <> '' then
      Above := Above + '*';
    Above := Above + S;
  end;

  procedure PutBelow(const S: string);
  begin
    if Below <> '' then
      Below := Below + '*';
    Below := Below + S;
    Inc(CountBelow);
  end;

begin
  Prec := Precedence(F);
  AsCoeffMul(F, C, R);
  Result := '';
  if NumberSign(C) < 0 then
  begin
    Result := '-';
    C := NumMul(C, CMinusOne);
  end;
  Above := '';
  Below := '';
  CountBelow := 0;
  if C.Kind = ekNumber then
  begin
    if not IsUnit(N(C).Number.Num, False) then
      PutAbove(BigNum.BigToString(N(C).Number.Num));
    if not IsUnit(N(C).Number.Den, False) then
      PutBelow(BigNum.BigToString(N(C).Number.Den));
  end
  else
    PutAbove(C.ToString);
  Factors := OrderedFactors(R);
  for K := 0 to High(Factors) do
  begin
    B := Factors[K];
    if B.Kind = ekPow then
    begin
      AsCoeffMul(N(B).Args[1], XC, XR);
      if NumberSign(XC) < 0 then
      begin
        { a negative exponent: below the line }
        X := KeepCoeff(NumMul(XC, CMinusOne), XR);
        if IsMinusOne(N(B).Args[1]) then
        begin
          B := N(B).Args[0];
          Text := InBrackets(B, Prec);
          if (B.Kind in [ekMul, ekPow]) and (Text[1] <> '(') then
            Text := '(' + Text + ')';
          PutBelow(Text);
        end
        else
        begin
          AsBaseExp(B, B, XC);
          if X <> MulOf([CMinusOne, XC]) then
            B := N(Factors[K]).Args[0];
          PutBelow(InBrackets(RawPow(B, X), Prec));
        end;
        Continue;
      end;
    end;
    PutAbove(InBrackets(B, Prec));
  end;
  if Above = '' then
    Above := '1';
  Result := Result + Above;
  if CountBelow = 1 then
    Result := Result + '/' + Below
  else if CountBelow > 1 then
    Result := Result + '/(' + Below + ')';
end;

function TExpr.ToString: string;
var
  Node: TExprNode;
begin
  Node := N(Self);
  case Node.Kind of
    ekNumber: Result := Fractions.FractionToString(Node.Number);
    ekConstant, ekSymbol: Result := Node.Name;
    ekPow: Result := PowToString(Node.Args[0], Node.Args[1]);
    ekMul: Result := MulToString(Self);
    ekAdd: Result := AddToString(Self);
    ekFunction: Result := Node.Name + '(' + Node.Args[0].ToString + ')';
    ekIntegral:
      begin
        Result := 'Integral(' + Node.Args[0].ToString + ', ';
        if Length(Node.Args) = 2 then
          Result := Result + Node.Args[1].ToString + ')'
        else
          Result := Result + '(' + Node.Args[1].ToString + ', ' +
            Node.Args[2].ToString + ', ' + Node.Args[3].ToString + '))';
      end;
  end;
end;

{ ---- reading ---- }

const
  { deeper than this no text is that somebody has written }
  MAX_DEPTH = 500;

type
  { the grammar of expressions in Python, by recursive descent }
  TExprParser = record
    Text: string;
    Pos: Integer;
    Depth: Integer;
    Known: TExprArray;
    procedure Fail(const What: string);
    procedure Skip;
    { the next character that is no space, #0 at the end }
    function Peek: Char;
    function Accept(const S: string): Boolean;
    procedure Expect(const S: string);
    function Sum: TExpr;
    function Product: TExpr;
    function Unary: TExpr;
    function Power: TExpr;
    function Atom: TExpr;
    function NumberAtom: TExpr;
    function NameAtom: TExpr;
  end;

procedure TExprParser.Fail(const What: string);
begin
  raise EExprParseError.CreateFmt('%s at position %d of "%s"',
    [What, Pos, Text]);
end;

procedure TExprParser.Skip;
begin
  while (Pos <= Length(Text)) and (Text[Pos] in [' ', #9, #10, #13]) do
    Inc(Pos);
end;

function TExprParser.Peek: Char;
begin
  Skip;
  if Pos > Length(Text) then
    Result := #0
  else
    Result := Text[Pos];
end;

function TExprParser.Accept(const S: string): Boolean;
begin
  Skip;
  Result := Copy(Text, Pos, Length(S)) = S;
  if Result then
    Inc(Pos, Length(S));
end;

procedure TExprParser.Expect(const S: string);
begin
  if not Accept(S) then
    Fail(S + ' expected');
end;

function TExprParser.Sum: TExpr;
var
  R: TExpr;
begin
  Inc(Depth);
  if Depth > MAX_DEPTH then
    Fail('too many brackets');
  Result := Product();
  repeat
    if Accept('+') then
    begin
      R := Product();
      Result := Result + R;
    end
    else if Accept('-') then
    begin
      R := Product();
      Result := Result - R;
    end
    else
      Break;
  until False;
  Dec(Depth);
end;

function TExprParser.Product: TExpr;
var
  R: TExpr;
begin
  Result := Unary;
  repeat
    { ** has been read by Power already }
    if Accept('*') then
    begin
      R := Unary();
      Result := Result * R;
    end
    else if Accept('/') then
    begin
      if Peek = '/' then
        Fail('// is not supported');
      R := Unary();
      Result := Result / R;
    end
    else
      Break;
  until False;
end;

function TExprParser.Unary: TExpr;
var
  R: TExpr;
begin
  Inc(Depth);
  if Depth > MAX_DEPTH then
    Fail('too many signs');
  if Accept('-') then
  begin
    R := Unary();
    Result := -R;
  end
  else if Accept('+') then
    Result := Unary()
  else
    Result := Power;
  Dec(Depth);
end;

function TExprParser.Power: TExpr;
var
  R: TExpr;
begin
  Result := Atom;
  if Accept('**') or Accept('^') then
  begin
    { from the right: 2**3**2 is 2**9, and 2**-1 is allowed }
    R := Unary();
    Result := Result ** R;
  end;
end;

function TExprParser.NumberAtom: TExpr;
var
  Start, ExpStart: Integer;
begin
  Start := Pos;
  while (Pos <= Length(Text)) and (Text[Pos] in ['0'..'9', '.']) do
    Inc(Pos);
  { an exponent, as in 1.5e-3 }
  if (Pos < Length(Text)) and (Text[Pos] in ['e', 'E']) and
    ((Text[Pos + 1] in ['0'..'9']) or ((Text[Pos + 1] in ['+', '-']) and
    (Pos + 1 < Length(Text)) and (Text[Pos + 2] in ['0'..'9']))) then
  begin
    Inc(Pos, 2);
    ExpStart := Pos;
    while (Pos <= Length(Text)) and (Text[Pos] in ['0'..'9']) do
      Inc(Pos);
    { 1e999999999 would fill the memory }
    if Pos - ExpStart > 6 then
      Fail('the number is too large');
  end;
  try
    Result := Number(Fractions.FractionFromString(Copy(Text, Start,
      Pos - Start)));
  except
    on EArgumentException do
      Fail('not a number');
  end;
  if (Pos <= Length(Text)) and (Text[Pos] in ['A'..'Z', 'a'..'z', '_',
    #128..#255]) then
    Fail('* expected');
end;

function TExprParser.NameAtom: TExpr;
var
  Start, K: Integer;
  Name: string;
begin
  Start := Pos;
  while (Pos <= Length(Text)) and (Text[Pos] in ['A'..'Z', 'a'..'z', '_',
    '0'..'9', #128..#255]) do
    Inc(Pos);
  Name := Copy(Text, Start, Pos - Start);
  if Peek = '(' then
  begin
    if not IsFunctionName(Name) then
    begin
      Pos := Start;
      Fail('unknown function ' + Name);
    end;
    Expect('(');
    Result := Sum();
    if (Name = 'log') and Accept(',') then
      { log(x, base) }
      Result := Log(Result) / Log(Sum)
    else
      Result := Func(Name, Result);
    Expect(')');
    Exit;
  end;
  for K := 0 to High(Known) do
    if Known[K].Name = Name then
      Exit(Known[K]);
  case Name of
    'pi': Result := CPiConst;
    'E': Result := CEConst;
    'I': Result := CIConst;
    'oo': Result := CInf;
    'zoo': Result := CZoo;
    'nan': Result := CNan;
  else
    Result := Symbol(Name);
  end;
end;

function TExprParser.Atom: TExpr;
begin
  case Peek of
    '0'..'9', '.':
      Result := NumberAtom;
    'A'..'Z', 'a'..'z', '_', #128..#255:
      Result := NameAtom;
    '(':
      begin
        Expect('(');
        Result := Sum();
        Expect(')');
      end;
    #0:
      Fail('the expression ends too early');
  else
    Fail('unexpected ' + Peek);
  end;
end;

function ParseExpr(const S: string; const Known: array of TExpr): TExpr;
var
  P: TExprParser;
  K: Integer;
begin
  P := Default(TExprParser);
  P.Text := S;
  P.Pos := 1;
  for K := 0 to High(Known) do
    AppendExpr(P.Known, Known[K]);
  Result := P.Sum;
  if P.Peek <> #0 then
    P.Fail('unexpected ' + P.Peek);
end;

function ParseExpr(const S: string): TExpr;
begin
  Result := ParseExpr(S, []);
end;

{ ---- derivatives ---- }

{ the derivative of the function F by its argument }
function FunctionSlope(const F: TExpr): TExpr;
var
  X, S: TExpr;
begin
  X := N(F).Args[0];
  case F.Name of
    'exp': Result := F;
    'log': Result := PowOf(X, CMinusOne);
    'sin': Result := Cos(X);
    'cos': Result := MulOf([CMinusOne, Sin(X)]);
    'tan': Result := AddOf([COne, PowOf(F, CTwo)]);
    'cot': Result := AddOf([CMinusOne, MulOf([CMinusOne,
      PowOf(F, CTwo)])]);
    'sec': Result := MulOf([Tan(X), F]);
    'csc': Result := MulOf([CMinusOne, Cot(X), F]);
    'asin': Result := PowOf(RootOnePlus(X, -1), CMinusOne);
    'acos': Result := MulOf([CMinusOne, PowOf(RootOnePlus(X, -1),
      CMinusOne)]);
    'atan': Result := PowOf(AddOf([COne, PowOf(X, CTwo)]), CMinusOne);
    'sinh': Result := Cosh(X);
    'cosh': Result := Sinh(X);
    'tanh': Result := AddOf([COne, MulOf([CMinusOne, PowOf(F, CTwo)])]);
    'coth': Result := MulOf([CMinusOne, PowOf(Sinh(X), Whole(-2))]);
    'asinh': Result := PowOf(RootOnePlus(X, 1), CMinusOne);
    'acosh': Result := PowOf(RootBoth(X), CMinusOne);
    'atanh': Result := PowOf(AddOf([COne, MulOf([CMinusOne,
      PowOf(X, CTwo)])]), CMinusOne);
    'Abs': Result := Sign(X);
    { it is constant between its steps }
    'sign': Result := CZero;
    'erf':
      begin
        S := PowOf(Sqrt(CPiConst), CMinusOne);
        Result := MulOf([CTwo, Exp(MulOf([CMinusOne, PowOf(X, CTwo)])), S]);
      end;
  else
    raise ESymbolicError.Create('no derivative of ' + F.Name);
  end;
end;

function DiffOnce(const F, X: TExpr): TExpr;
var
  Args, Terms, Rest: TExprArray;
  K: Integer;
  D, P, DB, DX, T: TExpr;
begin
  if F = X then
    Exit(COne);
  if not N(F).HasSymbols then
    Exit(CZero);
  Result := CZero;
  Args := N(F).Args;
  case F.Kind of
    ekAdd:
      begin
        Terms := nil;
        SetLength(Terms, Length(Args));
        for K := 0 to High(Args) do
          Terms[K] := DiffOnce(Args[K], X);
        Result := AddOf(Terms);
      end;
    ekMul:
      begin
        Terms := nil;
        for K := 0 to High(Args) do
        begin
          D := DiffOnce(Args[K], X);
          if D.IsZero then
            Continue;
          { all factors at once: a number is not multiplied into a sum }
          Rest := Copy(Args);
          Rest[K] := D;
          P := MulOf(Rest);
          AppendExpr(Terms, P);
        end;
        Result := AddOf(Terms);
      end;
    ekPow:
      begin
        DB := DiffOnce(Args[0], X);
        DX := DiffOnce(Args[1], X);
        if DB.IsZero and DX.IsZero then
          Exit;
        T := CZero;
        if not DX.IsZero then
          T := MulOf([DX, Log(Args[0])]);
        if not DB.IsZero then
          T := AddOf([T, MulOf([MulOf([DB, Args[1]]),
            PowOf(Args[0], CMinusOne)])]);
        Result := MulOf([F, T]);
      end;
    ekFunction:
      begin
        D := DiffOnce(Args[0], X);
        if D.IsZero then
          Exit;
        Result := MulOf([D, FunctionSlope(F)]);
      end;
    ekIntegral:
      begin
        if Length(Args) = 2 then
        begin
          if Args[1] = X then
            Exit(Args[0]);
          D := DiffOnce(Args[0], X);
          if not D.IsZero then
            Result := RawIntegral(D, Args[1]);
          Exit;
        end;
        { the rule of Leibniz }
        Terms := nil;
        D := DiffOnce(Args[3], X);
        if not D.IsZero then
          AppendExpr(Terms, MulOf([D, Subs(Args[0], Args[1], Args[3])]));
        D := DiffOnce(Args[2], X);
        if not D.IsZero then
          AppendExpr(Terms, MulOf([CMinusOne, D, Subs(Args[0], Args[1],
            Args[2])]));
        if Args[1] <> X then
        begin
          D := DiffOnce(Args[0], X);
          if not D.IsZero then
            AppendExpr(Terms, RawIntegral(D, Args[1], Args[2], Args[3]));
        end;
        Result := AddOf(Terms);
      end;
  end;
end;

function Diff(const F, X: TExpr; N: Integer): TExpr;
var
  K: Integer;
begin
  if X.Kind <> ekSymbol then
    raise ESymbolicError.Create('the derivative is by a symbol, not by ' +
      X.ToString);
  if N < 0 then
    raise ESymbolicError.Create('the order of a derivative is not negative');
  Result := F;
  for K := 1 to N do
    Result := DiffOnce(Result, X);
end;

{ ---- putting something in ---- }

{ whether A is B times a whole number, K }
function WholeRatio(const A, B: TExpr; out K: TExpr): Boolean;
var
  CA, RA, CB, RB: TExpr;
begin
  AsCoeffMul(A, CA, RA);
  AsCoeffMul(B, CB, RB);
  Result := (CA.Kind = ekNumber) and (CB.Kind = ekNumber) and
    not CB.IsZero and (RA = RB);
  if Result then
  begin
    K := Number(Fractions.FractionDiv(N(CA).Number, N(CB).Number));
    Result := K.IsInteger;
  end;
end;

{ x**4 with y for x**2 is y**2 }
function SubsPower(const F, Old, New: TExpr; out R: TExpr): Boolean;
var
  B, X, OB, OX, K: TExpr;
begin
  AsBaseExp(F, B, X);
  AsBaseExp(Old, OB, OX);
  Result := not OX.IsOne and (B = OB) and WholeRatio(X, OX, K);
  if Result then
    R := PowOf(New, K);
end;

{ x*y*z with t for x*y is t*z, and x**2*y**2 is t**2 }
function SubsProduct(const F, Old, New: TExpr; out R: TExpr): Boolean;
var
  Args, OldArgs, Left: TExprArray;
  Used: array of TBigNum;
  K, J: Integer;
  B, X, OB, OX, Q: TExpr;
  Times, T: TBigNum;
  Found: Boolean;
begin
  Result := False;
  Args := FactorsOf(F);
  OldArgs := FactorsOf(Old);
  Times := BigNum.BigZero;
  Used := nil;
  SetLength(Used, Length(OldArgs));
  for K := 0 to High(OldArgs) do
  begin
    AsBaseExp(OldArgs[K], OB, OX);
    Found := False;
    for J := 0 to High(Args) do
    begin
      AsBaseExp(Args[J], B, X);
      if OldArgs[K].Kind = ekNumber then
      begin
        { a number in front must be the same }
        if Args[J] <> OldArgs[K] then
          Continue;
        T := BigNum.BigFromInt64(1);
      end
      else if B <> OB then
        Continue
      else if WholeRatio(X, OX, Q) then
        T := N(Q).Number.Num
      else
      begin
        { x**3 has x**2 in it once }
        if (X.Kind <> ekNumber) or (OX.Kind <> ekNumber) or
          not X.IsInteger or not OX.IsInteger then
          Continue;
        T := Fractions.FractionTrunc(Fractions.FractionDiv(N(X).Number,
          N(OX).Number));
      end;
      if BigNum.BigSign(T) <= 0 then
        Continue;
      if BigNum.BigIsZero(Times) or (BigNum.BigCompare(T, Times) < 0) then
        Times := T;
      Found := True;
      Break;
    end;
    if not Found then
      Exit;
  end;
  if OldArgs[0].Kind = ekNumber then
    Times := BigNum.BigFromInt64(1);
  Left := nil;
  AppendExpr(Left, F);
  AppendExpr(Left, PowOf(Old, Number(BigNum.BigNeg(Times))));
  AppendExpr(Left, PowOf(New, Number(Times)));
  R := MulOf(Left);
  Result := True;
end;

{ x + y + z with t for x + y is t + z }
function SubsSum(const F, Old, New: TExpr; out R: TExpr): Boolean;
var
  Args, OldArgs: TExprArray;
  K, J: Integer;
  Found: Boolean;
begin
  Result := False;
  Args := N(F).Args;
  OldArgs := N(Old).Args;
  if Length(OldArgs) >= Length(Args) then
    Exit;
  for K := 0 to High(OldArgs) do
  begin
    Found := False;
    for J := 0 to High(Args) do
      if Args[J] = OldArgs[K] then
        Found := True;
    if not Found then
      Exit;
  end;
  R := AddOf([F, MulOf([CMinusOne, Old]), New]);
  Result := True;
end;

function Subs(const F, Old, New: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
  R: TExpr;
begin
  if F = Old then
    Exit(New);
  if F.ArgCount = 0 then
    Exit(F);
  { the variable of an integral is not free }
  if (F.Kind = ekIntegral) and (N(F).Args[1] = Old) then
  begin
    if F.ArgCount = 2 then
      raise ESymbolicError.Create('cannot put a value into ' + F.ToString);
    Args := Copy(N(F).Args);
    Args[2] := Subs(Args[2], Old, New);
    Args[3] := Subs(Args[3], Old, New);
    Exit(Rebuild(F, Args));
  end;
  Args := nil;
  SetLength(Args, F.ArgCount);
  R := F;
  if (Old.Kind = ekPow) or Old.IsFunction('exp') then
    if ((F.Kind = ekPow) or F.IsFunction('exp')) and
      SubsPower(F, Old, New, R) then
      Exit(R);
  if (Old.Kind = ekMul) and (F.Kind = ekMul) and
    SubsProduct(F, Old, New, R) then
    Exit(R);
  if (Old.Kind = ekAdd) and (F.Kind = ekAdd) and
    SubsSum(F, Old, New, R) then
    Exit(R);
  for K := 0 to High(Args) do
    Args[K] := Subs(N(F).Args[K], Old, New);
  Result := Rebuild(F, Args);
end;

function Subs(const F: TExpr; const Old, New: array of TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
begin
  if Length(Old) <> Length(New) then
    raise ESymbolicError.Create('as many new expressions as old ones');
  for K := 0 to High(Old) do
    if F = Old[K] then
      Exit(New[K]);
  if F.ArgCount = 0 then
    Exit(F);
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    if (F.Kind = ekIntegral) and (K < 2) then
      Args[K] := N(F).Args[K]
    else
      Args[K] := Subs(N(F).Args[K], Old, New);
  Result := Rebuild(F, Args);
end;

{ ---- values ---- }

function EvalNode(const F: TExpr; const X: array of TExpr;
  const V: array of TComplex): TComplex;
var
  K: Integer;
  A, B: TComplex;
  Args: TExprArray;
  D: Int64;
  Done: Boolean;
begin
  for K := 0 to High(X) do
    if F = X[K] then
      Exit(V[K]);
  Args := N(F).Args;
  Result := CMath.ComplexFrom(0, 0);
  case F.Kind of
    ekNumber:
      Result.Re := Fractions.FractionToDouble(N(F).Number);
    ekConstant:
      case F.Name of
        'pi': Result.Re := CMathPi;
        'E': Result.Re := CMathE;
        'I': Result.Im := 1;
      else
        raise ESymbolicError.Create(F.Name + ' has no value');
      end;
    ekSymbol:
      raise ESymbolicError.Create('no value for ' + F.Name);
    ekAdd:
      for K := 0 to High(Args) do
        Result := CMath.CAdd(Result, EvalNode(Args[K], X, V));
    ekMul:
      begin
        Result.Re := 1;
        for K := 0 to High(Args) do
        begin
          B := EvalNode(Args[K], X, V);
          { without rounding zeros into the other part }
          if (Result.Im = 0) and (B.Im = 0) then
            Result.Re := Result.Re * B.Re
          else
            Result := CMath.CMul(Result, B);
        end;
      end;
    ekPow:
      begin
        A := EvalNode(Args[0], X, V);
        if Args[1] = CHalf then
          Exit(CMath.CSqrt(A));
        { a small whole exponent: by multiplying }
        Done := False;
        if Args[1].IsInteger and
          BigNum.BigTryToInt64(N(Args[1]).Number.Num, D) and
          (System.Abs(D) <= 64) then
        begin
          if (A.Re = 0) and (A.Im = 0) and (D < 0) then
            raise ESymbolicError.Create('division by zero');
          Result.Re := 1;
          for K := 1 to System.Abs(D) do
            Result := CMath.CMul(Result, A);
          if D < 0 then
            Result := CMath.CDiv(CMath.ComplexFrom(1, 0), Result);
          Done := True;
        end;
        if not Done then
        begin
          B := EvalNode(Args[1], X, V);
          if (A.Im = 0) and (B.Im = 0) and (A.Re > 0) then
            Result.Re := MathX.Pow(A.Re, B.Re)
          else
            Result := CMath.CPow(A, B);
        end;
      end;
    ekFunction:
      begin
        A := EvalNode(Args[0], X, V);
        B := CMath.ComplexFrom(1, 0);
        { asin(2) is pi/2 - 1.32*I for sympy: the value from below, which C
          and Python take for the zero with a minus. For numbers below -1 it
          is the value from above }
        if (A.Im = 0) and (A.Re > 1) and ((F.Name = 'asin') or
          (F.Name = 'acos') or (F.Name = 'atanh')) then
          A.Im := -A.Im;
        case F.Name of
          'exp': Result := CMath.CExp(A);
          'log': Result := CMath.CLog(A);
          'sin': Result := CMath.CSin(A);
          'cos': Result := CMath.CCos(A);
          'tan': Result := CMath.CTan(A);
          'cot': Result := CMath.CDiv(CMath.CCos(A), CMath.CSin(A));
          'sec': Result := CMath.CDiv(B, CMath.CCos(A));
          'csc': Result := CMath.CDiv(B, CMath.CSin(A));
          'asin': Result := CMath.CAsin(A);
          'acos': Result := CMath.CAcos(A);
          'atan': Result := CMath.CAtan(A);
          'sinh': Result := CMath.CSinh(A);
          'cosh': Result := CMath.CCosh(A);
          'tanh': Result := CMath.CTanh(A);
          'coth': Result := CMath.CDiv(CMath.CCosh(A), CMath.CSinh(A));
          'asinh': Result := CMath.CAsinh(A);
          'acosh': Result := CMath.CAcosh(A);
          'atanh': Result := CMath.CAtanh(A);
          'Abs': Result.Re := CMath.CAbs(A);
          'sign':
            if (A.Re <> 0) or (A.Im <> 0) then
              Result := CMath.CDiv(A,
                CMath.ComplexFrom(CMath.CAbs(A), 0));
          'erf':
            if A.Im <> 0 then
              raise ESymbolicError.Create('erf only of a real number')
            else
              Result.Re := MathX.Erf(A.Re);
        end;
      end;
    ekIntegral:
      raise ESymbolicError.Create('no value for ' + F.ToString);
  end;
end;

function EvaluateComplex(const F: TExpr; const X: array of TExpr;
  const V: array of TComplex): TComplex;
begin
  if Length(X) <> Length(V) then
    raise ESymbolicError.Create('as many values as symbols');
  try
    Result := EvalNode(F, X, V);
  except
    { log(0), 1/0 or a number beyond Double }
    on Ex: EMathError do
      raise ESymbolicError.Create(Ex.Message);
    on Ex: EArgumentException do
      if Ex is ESymbolicError then
        raise
      else
        raise ESymbolicError.Create(Ex.Message);
  end;
end;

function EvaluateComplex(const F: TExpr): TComplex;
begin
  Result := EvaluateComplex(F, [], []);
end;

function Evaluate(const F: TExpr; const X: array of TExpr;
  const V: array of Double): Double;
var
  C: TComplex;
  Values: array of TComplex;
  K: Integer;
begin
  Values := nil;
  SetLength(Values, Length(V));
  for K := 0 to High(V) do
    Values[K] := CMath.ComplexFrom(V[K], 0);
  C := EvaluateComplex(F, X, Values);
  { roots of cubic equations pass through complex numbers: what is left of
    them there is rounding }
  if System.Abs(C.Im) > 1e-12 * (1 + System.Abs(C.Re)) then
    raise ESymbolicError.Create('the value is not real');
  Result := C.Re;
end;

function Evaluate(const F, X: TExpr; V: Double): Double;
begin
  Result := Evaluate(F, [X], [V]);
end;

function Evaluate(const F: TExpr): Double;
begin
  Result := Evaluate(F, [], []);
end;

{ ---- looking into expressions ---- }

procedure CollectSymbols(const F: TExpr; var List: TExprArray);
var
  K: Integer;
begin
  if not N(F).HasSymbols then
    Exit;
  if F.Kind = ekSymbol then
  begin
    for K := 0 to High(List) do
      if List[K] = F then
        Exit;
    AppendExpr(List, F);
    Exit;
  end;
  for K := 0 to F.ArgCount - 1 do
    { the variable of an integral from A to B is not free }
    if not ((F.Kind = ekIntegral) and (F.ArgCount = 4) and (K < 2)) then
      CollectSymbols(N(F).Args[K], List);
end;

function FreeSymbols(const F: TExpr): TExprArray;
var
  Inner: TExprArray;
  K: Integer;
begin
  Result := nil;
  CollectSymbols(F, Result);
  if (F.Kind = ekIntegral) and (F.ArgCount = 4) then
  begin
    Inner := FreeSymbols(N(F).Args[0]);
    for K := 0 to High(Inner) do
      if Inner[K] <> N(F).Args[1] then
        CollectSymbols(Inner[K], Result);
  end;
  SortExprs(Result, @CompareExpr);
end;

function Has(const F, Part: TExpr): Boolean;
var
  K: Integer;
begin
  if F = Part then
    Exit(True);
  Result := False;
  if (Part.Kind = ekSymbol) and not N(F).HasSymbols then
    Exit;
  for K := 0 to F.ArgCount - 1 do
    if Has(N(F).Args[K], Part) then
      Exit(True);
end;

function HasFunction(const F: TExpr; const Name: string): Boolean;
var
  K: Integer;
begin
  if F.IsFunction(Name) then
    Exit(True);
  Result := False;
  for K := 0 to F.ArgCount - 1 do
    if HasFunction(N(F).Args[K], Name) then
      Exit(True);
end;

{ the numerator and the denominator as they stand: fraction() }
procedure FractionParts(const F: TExpr; out Above, Below: TExpr);
var
  Up, Down, Args: TExprArray;
  K: Integer;
  B, X, C, R: TExpr;
begin
  Up := nil;
  Down := nil;
  Args := FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    if Args[K].Kind = ekNumber then
    begin
      AppendExpr(Up, Number(N(Args[K]).Number.Num));
      if not Args[K].IsInteger then
        AppendExpr(Down, Number(N(Args[K]).Number.Den));
      Continue;
    end;
    AsBaseExp(Args[K], B, X);
    AsCoeffMul(X, C, R);
    if NumberSign(C) < 0 then
      AppendExpr(Down, PowOf(B, MulOf([CMinusOne, X])))
    else
      AppendExpr(Up, Args[K]);
  end;
  Above := MulOf(Up);
  Below := MulOf(Down);
end;

function CountOps(const F: TExpr): Integer;
var
  K, Minus: Integer;
  Args: TExprArray;
  A, Above, Below: TExpr;

  function IsNegativeTerm(const T: TExpr): Boolean;
  begin
    Result := ((T.Kind = ekNumber) and (NumberSign(T) < 0)) or
      ((T.Kind = ekMul) and IsNumeric(N(T).Args[0]) and
      (NumberSign(N(T).Args[0]) < 0));
  end;

begin
  Result := 0;
  case F.Kind of
    ekNumber:
      Result := Ord(NumberSign(F) < 0) + Ord(not F.IsInteger);
    ekConstant:
      Result := Ord(F.IsConstant('E'));
    ekMul:
      begin
        A := F;
        if IsNegativeTerm(F) then
        begin
          Result := 1;
          A := MulOf([CMinusOne, F]);
          if A.Kind <> ekMul then
            Exit(Result + CountOps(A));
        end;
        FractionParts(A, Above, Below);
        if Above.IsInteger then
          Exit(Result + 1 + CountOps(Below));
        if not Below.IsOne then
          Exit(Result + 1 + CountOps(Above) + CountOps(Below));
        Args := N(A).Args;
        Inc(Result, High(Args));
        for K := 0 to High(Args) do
          Inc(Result, CountOps(Args[K]));
      end;
    ekAdd:
      begin
        Args := N(F).Args;
        Minus := 0;
        Result := High(Args);
        for K := 0 to High(Args) do
          if IsNegativeTerm(Args[K]) then
          begin
            Inc(Minus);
            Inc(Result, CountOps(MulOf([CMinusOne, Args[K]])));
          end
          else
            Inc(Result, CountOps(Args[K]));
        if Minus = Length(Args) then
          Inc(Result);
      end;
    ekPow:
      if IsMinusOne(N(F).Args[1]) then
        Result := 1 + CountOps(N(F).Args[0])
      else
        Result := 1 + CountOps(N(F).Args[0]) + CountOps(N(F).Args[1]);
    ekFunction, ekIntegral:
      begin
        Result := 1;
        for K := 0 to F.ArgCount - 1 do
          Inc(Result, CountOps(N(F).Args[K]));
      end;
  end;
end;

initialization
  CZero := Number(Fractions.FractionInt(0));
  COne := Number(Fractions.FractionInt(1));
  CMinusOne := Number(Fractions.FractionInt(-1));
  CHalf := Number(Fractions.FractionInt(1, 2));
  CTwo := Number(Fractions.FractionInt(2));
  CPiConst := Constant('pi');
  CEConst := Constant('E');
  CIConst := Constant('I');
  CInf := Constant('oo');
  CNegInf := Constant('-oo');
  CZoo := Constant('zoo');
  CNan := Constant('nan');
end.
