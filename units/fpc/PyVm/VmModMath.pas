unit VmModMath;

{ VmModMath - the modules that CPython has in C: math, _struct, _sre,
  marshal, _typing (the types of Objects/typevarobject.c, which VmModSys
  puts into its _typing module), _contextvars, _imp, _warnings, _random,
  _opcode, _heapq, _bisect and _json.

  A translation of Modules/mathmodule.c, Modules/_struct.c,
  Modules/_sre/sre.c with Modules/_sre/sre_lib.h, Python/marshal.c,
  Objects/typevarobject.c, Python/context.c, Python/import.c (the _imp
  module), Python/_warnings.c, Modules/_randommodule.c, Modules/_opcode.c,
  Modules/_heapqmodule.c, Modules/_bisectmodule.c and Modules/_json.c of
  CPython v3.12.15, as far as a program can see them.

  Adaptations:
  - math is built over the unit MathX, which is itself a translation of
    mathmodule.c: the elementary functions come from MathX (Fdlibm and
    the FPC RTL), and MathX raises EMathValueError, EMathOverflowError
    and EMathZeroDivisionError with CPython's messages where C sets
    errno and is_error raises. This unit converts them to the Python
    exceptions. Where MathX and the C library of the reference machine
    differ in the last bits, the header of MathX documents by how much.
  - math.fsum and math.sumprod run their own loops here, as
    mathmodule.c does, so that an error is raised at the same item as
    in C; the double-length helpers dl_sum, dl_mul (Dekker splitting
    for the fma of C), tl_fma and tl_to_d are copied from MathX, which
    keeps its own copies private.
  - math.prod skips the C fast paths that keep a temporary product in
    a C long or double: the generic loop of math_prod_impl gives the
    same results and the same errors.
  - math.gcd and math.lcm index every argument in order, as C does,
    and compute with BigGcdAll and BigLcmAll of MathX, which give the
    same result as the incremental _PyLong_GCD and long_lcm of C.
  - math.factorial, math.comb, math.perm, math.isqrt, math.ceil,
    math.floor and math.trunc compute with the Big* routines of MathX,
    which give Python's result of any size; their argument checks and
    messages are those of mathmodule.c, and MathX raises them with the
    same texts.
  - math.nextafter with steps uses MathX.Nextafter, which ports the
    bit algorithm of math_nextafter_impl; for a steps count above
    Int64 MathX walks the count in two parts, which reaches the same
    neighbour, as no two doubles are further apart than 2**64 ulps.
  - math.ldexp keeps the checks of math_ldexp_impl here (the int
    argument, the clamp of the exponent, INT_MAX and INT_MIN) and
    calls MathX.Ldexp for the computation.
  - _struct is built over the unit Struct, which is itself a port of
    _struct.c. This unit adds the Python face of it: the Struct type
    with its methods and getsets, the module functions with the cache
    of _struct.c, the unpack_iterator and struct.error. The values of
    a pack call are converted here one by one, in the order of the
    format, so that an error is raised at the same value as in C;
    Struct.PackOne checks the same limits again, which can then never
    fire. The region of a pack_into is zeroed first, as
    s_pack_internal memsets it, and when a value fails the fields
    before it are packed all the same, as C has already written them.
  - _struct deviations of the unit Struct are inherited: a native
    format has the sizes of a 64-bit Linux, and packing '0p' writes
    no byte, where C writes its count byte behind the field (which
    can lie outside the packed region).
  - The unpack_iterator keeps the buffer object and asks for its
    bytes on every next(), where C holds one exported buffer: a
    bytearray that is changed during the iteration is seen here as
    in C, but a resize that C refuses with a BufferError is not
    refused (the VM does not count buffer exports).
  - C reads freed memory when a Struct whose __init__ did not run is
    used (a subclass can do that); this port raises a SystemError
    instead. The size getset gives -1, as C does.
  - marshal is built over the unit Marshal, which translates
    Python/marshal.c but works on the compiler constants of PyCodes
    (TPyConst), not on the objects of the machine. This unit converts
    the objects to constants and back (VmFunc.ConstObj). What that
    model cannot carry is documented in the header of Marshal and
    shows here as: the reference flag and the references of version 3
    follow the value model of Marshal (a value that nothing else
    refers to is written without FLAG_REF, and equal values are not
    merged), where C decides by the identity and the reference count
    of the object at call time, so the bytes of a call can differ
    from CPython, in general CPython flags more; a container that
    contains itself, which C writes through a reference, raises
    ValueError 'object too deeply nested to marshal' here; whether a
    string is written as interned follows the rule of Marshal (empty,
    one Latin-1 character, or name-like inside a code object), not
    the interned flag of the string; and load() gives back equal
    objects where C gives back the same object for a reference.
    A UnicodeDecodeError of a loads has the five arguments of C and
    its text; the object argument is rebuilt from the message of the
    Codecs error, not the field itself.
  - The text float of Marshal reads 'nan' as Math.NaN of FPC, whose
    sign bit is set (FFF8...), where CPython reads the positive quiet
    nan (7FF8...); a nan that was written as text comes back with the
    other sign bit, and its binary bytes differ. This is a fault of
    the unit Marshal (its FloatOf), not of this unit.
  - _random is built over the unit RandomX, whose MT19937 core is
    bit-identical to C. The int.__abs__ that random_seed calls for
    an int subclass is here the absolute value of the int value,
    which is what int.__abs__ computes, so an overridden __abs__ of
    the subclass is not called, as in C. seed(None) takes its words
    from the operating system through RandomX; when that fails, the
    fallback seeds from the clock with 0 for the process id, as C
    does on a platform without getpid. getrandbits builds its int
    from the 32-bit words through BigNum. The Random type is made
    with the dotted name '_random.Random' and without the heap flag,
    though C's type is a heap type: __name__, __module__, the repr,
    the mutability of the type, and that instances have no __dict__
    and no weak reference all match, but __flags__ lacks the
    HEAPTYPE bit. The methods check their argument counts themselves
    (mkAny), because the count checks of VmCore print the dotted
    type name where CPython prints the qualname ('Random.random()',
    not '_random.Random.random()').
  - marshal.load reads through the readinto method of the file, as
    r_string of C does: every read asks for exactly the bytes needed,
    with a memoryview over a bytearray as the buffer, where C has a
    memoryview over its own buffer. An empty field, which C reads
    with a readinto call of zero bytes, is not read here at all (the
    reader of Marshal asks the stream only for non-empty fields).
  - _opcode is built over the unit Opcode, whose OpStackEffect is
    checked against the stack effects of CPython 3.12 by the golden
    test of that unit. The wrapper here ports _PyArg_UnpackKeywords
    for the signature of stack_effect (one required and one optional
    positional-only argument, the keyword-only jump) with the
    messages of getargs.c, because the count checks of VmCore would
    phrase them differently. The (int) cast of oparg keeps the low
    32 bits, as C does. HAS_ARG is the macro of opcode.h: every
    instruction from HAVE_ARGUMENT on except the pseudo instructions,
    plus the seven pseudo instructions that take an argument, so a
    pseudo instruction asks for an oparg only when C does.
    get_specialization_stats returns None, as C does in a build
    without Py_STATS.
  - _heapq translates Modules/_heapqmodule.c itself, not the unit
    Heap: that unit works on arrays of Double, and the C module
    compares Python objects through their __lt__, re-reads the items
    after every comparison and checks that the list did not change
    size, none of which a Double array can carry. The sift routines
    here follow the C file step for step, with VmCore.CompareBool for
    PyObject_RichCompareBool; they raise, where C returns -1. The
    module doc and __about__ are the strings of the C file.
}

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

function MakeMath: TRef;
function MakeStruct: TRef;
function MakeMarshal: TRef;
function MakeRandom: TRef;
function MakeOpcode: TRef;
function MakeHeapq: TRef;
{ registers the modules with VmEval.RegisterModule }
procedure Register;
{ makes the types of the modules, once }
procedure InitModMath;

implementation

uses
  Math, BigNum, MathX, Struct, Classes, PyErrors, Codecs, Marshal, PyCodes,
  RandomX, Opcode, VmTypes, VmNum, VmText, VmSeq, VmExc, VmFunc, VmEval;

{ ---- small helpers ---- }

{ a module function with its doc, as VmModColl does }
procedure AddModFunc(M: TVmObj; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min, Max: Integer; const Doc: string);
var
  F: TRef;
begin
  F := VmCore.NewNative(Name, Fn, Kind, Min, Max, M,
    VmCore.Intern(VmTypes.ModuleName(M)));
  TVmNative(VmCore.Ob(F)).Doc := Doc;
  VmCore.InstDict(M).PutS(Name, VmCore.Ob(F));
end;

{ the lines of a doc string, joined with newlines }
function Doc(const Lines: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
end;

{ MathX raises its own errors with CPython's messages; they become
  the Python exceptions here }
type
  TMath1 = function(X: Double): Double;
  TMath2 = function(X, Y: Double): Double;
  TBig1 = function(X: Double): BigNum.TBigNum;
  TBigN1 = function(const N: BigNum.TBigNum): BigNum.TBigNum;
  TBigN2 = function(const N, K: BigNum.TBigNum): BigNum.TBigNum;

procedure MathRaise(E: EMathError);
begin
  if E is EMathValueError then
    raise VmCore.ValueErr(E.Message);
  if E is EMathZeroDivisionError then
    raise VmCore.ErrOf(VmCore.exZeroDivisionError, E.Message);
  raise VmCore.OverflowErr(E.Message);
end;

function Run1(F: TMath1; X: Double): Double;
begin
  try
    Result := F(X);
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

function Run2(F: TMath2; X, Y: Double): Double;
begin
  try
    Result := F(X, Y);
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

function RunBig1(F: TBig1; X: Double): TRef;
begin
  try
    Result := VmCore.NewBig(F(X));
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

function RunBigN1(F: TBigN1; const N: BigNum.TBigNum): TRef;
begin
  try
    Result := VmCore.NewBig(F(N));
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

function RunBigN2(F: TBigN2; const N, K: BigNum.TBigNum): TRef;
begin
  try
    Result := VmCore.NewBig(F(N, K));
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

{ the overloaded routines of MathX under unambiguous names }
function MLog(X: Double): Double;
begin
  Result := MathX.Log(X);
end;

function MLog2(X: Double): Double;
begin
  Result := MathX.Log2(X);
end;

function MLog10(X: Double): Double;
begin
  Result := MathX.Log10(X);
end;

function MNext2(X, Y: Double): Double;
begin
  Result := MathX.Nextafter(X, Y);
end;

function BigFactN(const N: BigNum.TBigNum): BigNum.TBigNum;
begin
  Result := MathX.BigFactorial(N);
end;

function BigIsqrtN(const N: BigNum.TBigNum): BigNum.TBigNum;
begin
  Result := MathX.BigIsqrt(N);
end;

function BigCombN(const N, K: BigNum.TBigNum): BigNum.TBigNum;
begin
  Result := MathX.BigComb(N, K);
end;

function BigPermN(const N, K: BigNum.TBigNum): BigNum.TBigNum;
begin
  Result := MathX.BigPerm(N, K);
end;

{ METH_FASTCALL rejects keywords with the qualified name of the
  function, as cfunction_check_kwargs does with _PyObject_FunctionStr }
procedure NoKw(S: TVmObj; const Name: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(VmTypes.ModuleName(S) + '.' + Name +
      '() takes no keyword arguments');
end;

{ ==== math: Modules/mathmodule.c ==== }

{ the functions that math_1 wraps (FUNC1 and FUNC1A) }

function MathAcos(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Acos, VmCore.FloatVal(A.Arg(0))));
end;

function MathAcosh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Acosh, VmCore.FloatVal(A.Arg(0))));
end;

function MathAsin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Asin, VmCore.FloatVal(A.Arg(0))));
end;

function MathAsinh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Asinh, VmCore.FloatVal(A.Arg(0))));
end;

function MathAtan(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Atan, VmCore.FloatVal(A.Arg(0))));
end;

function MathAtanh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Atanh, VmCore.FloatVal(A.Arg(0))));
end;

function MathCbrt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Cbrt, VmCore.FloatVal(A.Arg(0))));
end;

function MathCos(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Cos, VmCore.FloatVal(A.Arg(0))));
end;

function MathCosh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Cosh, VmCore.FloatVal(A.Arg(0))));
end;

function MathErf(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Erf, VmCore.FloatVal(A.Arg(0))));
end;

function MathErfc(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Erfc, VmCore.FloatVal(A.Arg(0))));
end;

function MathExp(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Exp, VmCore.FloatVal(A.Arg(0))));
end;

function MathExp2(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Exp2, VmCore.FloatVal(A.Arg(0))));
end;

function MathExpm1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Expm1, VmCore.FloatVal(A.Arg(0))));
end;

function MathFabs(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Fabs, VmCore.FloatVal(A.Arg(0))));
end;

function MathGamma(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Gamma, VmCore.FloatVal(A.Arg(0))));
end;

function MathLgamma(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Lgamma, VmCore.FloatVal(A.Arg(0))));
end;

function MathLog1p(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Log1p, VmCore.FloatVal(A.Arg(0))));
end;

function MathSin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Sin, VmCore.FloatVal(A.Arg(0))));
end;

function MathSinh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Sinh, VmCore.FloatVal(A.Arg(0))));
end;

function MathSqrt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Sqrt, VmCore.FloatVal(A.Arg(0))));
end;

function MathTan(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Tan, VmCore.FloatVal(A.Arg(0))));
end;

function MathTanh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Tanh, VmCore.FloatVal(A.Arg(0))));
end;

function MathDegrees(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Degrees,
    VmCore.FloatVal(A.Arg(0))));
end;

function MathRadians(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Radians,
    VmCore.FloatVal(A.Arg(0))));
end;

function MathUlp(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(Run1(@MathX.Ulp, VmCore.FloatVal(A.Arg(0))));
end;

{ the functions that math_2 wraps (FUNC2), and fmod and pow }

function MathAtan2(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(Run2(@MathX.Atan2, X, Y));
end;

function MathCopysign(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(Run2(@MathX.Copysign, X, Y));
end;

function MathRemainder(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(Run2(@MathX.Remainder, X, Y));
end;

function MathFmod(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(Run2(@MathX.Fmod, X, Y));
end;

function MathPow(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(Run2(@MathX.Pow, X, Y));
end;

{ math.ceil, math.floor and math.trunc look for the special method
  first, as mathmodule.c does }

function MathCeil(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  M: TRef;
begin
  O := A.Arg(0);
  if O.Typ <> VmCore.tyFloat then
  begin
    M := VmCore.LookupSpecial(O, '__ceil__');
    if M <> nil then
      Exit(VmCore.Call0(VmCore.Ob(M)));
  end;
  Result := RunBig1(@MathX.BigCeil, VmCore.FloatVal(O));
end;

function MathFloor(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  M: TRef;
  X: Double;
begin
  O := A.Arg(0);
  if O.Typ = VmCore.tyFloat then
    X := TVmFloat(O).V
  else
  begin
    M := VmCore.LookupSpecial(O, '__floor__');
    if M <> nil then
      Exit(VmCore.Call0(VmCore.Ob(M)));
    X := VmCore.FloatVal(O);
  end;
  Result := RunBig1(@MathX.BigFloor, X);
end;

function MathTrunc(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  M: TRef;
begin
  O := A.Arg(0);
  if O.Typ = VmCore.tyFloat then
    Exit(VmCore.Unary(O, nbInt));
  M := VmCore.LookupSpecial(O, '__trunc__');
  if M = nil then
    raise VmCore.TypeErr('type ' + O.Typ.Name +
      ' doesn''t define __trunc__ method');
  Result := VmCore.Call0(VmCore.Ob(M));
end;

{ math.factorial and math.isqrt: the argument is an index; MathX
  keeps the checks and the messages of C }

function MathFactorial(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  R := VmCore.Index(A.Arg(0));
  Result := RunBigN1(@BigFactN, VmCore.BigOf(VmCore.Ob(R)));
end;

function MathIsqrt(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  R := VmCore.Index(A.Arg(0));
  Result := RunBigN1(@BigIsqrtN, VmCore.BigOf(VmCore.Ob(R)));
end;

{ math.frexp and math.modf }

function MathFrexp(S: TVmObj; const A: TArgs): TRef;
var
  X, M: Double;
  E: Integer;
  R1, R2: TRef;
begin
  X := VmCore.FloatVal(A.Arg(0));
  MathX.Frexp(X, M, E);
  R1 := VmCore.NewFloat(M);
  R2 := VmCore.NewInt(E);
  Result := VmCore.Tuple2(VmCore.Ob(R1), VmCore.Ob(R2));
end;

function MathModf(S: TVmObj; const A: TArgs): TRef;
var
  X, F, I: Double;
  R1, R2: TRef;
begin
  X := VmCore.FloatVal(A.Arg(0));
  MathX.Modf(X, F, I);
  R1 := VmCore.NewFloat(F);
  R2 := VmCore.NewFloat(I);
  Result := VmCore.Tuple2(VmCore.Ob(R1), VmCore.Ob(R2));
end;

{ math.ldexp: math_ldexp_impl with its own checks }

function MathLdexp(S: TVmObj; const A: TArgs): TRef;
var
  X: Double;
  I: TVmObj;
  E: Int64;
  R: TRef;
begin
  X := VmCore.FloatVal(A.Arg(0));
  I := A.Arg(1);
  if not VmCore.IsInt(I) then
    raise VmCore.TypeErr('Expected an int as second argument to ldexp.');
  { PyLong_AsLongAndOverflow, with the clamp of C }
  R := VmCore.Index(I);
  with TVmInt(VmCore.Ob(R)) do
    if IsBig then
      if Big.Negative then
        E := Low(Int64)
      else
        E := High(Int64)
    else
      E := V;
  if (X = 0.0) or MathX.IsNaN(X) or MathX.IsInf(X) then
    Exit(VmCore.NewFloat(X));
  if E > 2147483647 then
    raise VmCore.OverflowErr('math range error');
  if E < -2147483648 then
    Exit(VmCore.NewFloat(MathX.Copysign(0.0, X)));
  try
    Result := VmCore.NewFloat(MathX.Ldexp(X, E));
  except
    on E2: EMathError do
      MathRaise(E2);
  end;
end;

{ math.log, math.log2 and math.log10: loghelper of mathmodule.c }

function LogHelper(O: TVmObj; Which: Integer): TRef;
var
  X: Double;
begin
  if VmCore.IsInt(O) then
  begin
    { an int: MathX keeps the _PyLong_Frexp path for a huge one }
    try
      case Which of
        0: X := MathX.Log(VmCore.BigOf(O));
        1: X := MathX.Log2(VmCore.BigOf(O));
      else
        X := MathX.Log10(VmCore.BigOf(O));
      end;
    except
      on E: EMathError do
        MathRaise(E);
    end;
    Exit(VmCore.NewFloat(X));
  end;
  X := VmCore.FloatVal(O);
  case Which of
    0: X := Run1(@MLog, X);
    1: X := Run1(@MLog2, X);
  else
    X := Run1(@MLog10, X);
  end;
  Result := VmCore.NewFloat(X);
end;

function MathLog(S: TVmObj; const A: TArgs): TRef;
var
  Num, Den: TRef;
begin
  Num := LogHelper(A.Arg(0), 0);
  if A.N = 1 then
    Exit(Num);
  Den := LogHelper(A.Arg(1), 0);
  Result := VmCore.Binary(VmCore.Ob(Num), VmCore.Ob(Den), nbTrueDiv);
end;

function MathLog2(S: TVmObj; const A: TArgs): TRef;
begin
  Result := LogHelper(A.Arg(0), 1);
end;

function MathLog10(S: TVmObj; const A: TArgs): TRef;
begin
  Result := LogHelper(A.Arg(0), 2);
end;

{ math.gcd and math.lcm: math_gcd and math_lcm of mathmodule.c }

function MathGcd(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
  R, X: TRef;
  Values: array of BigNum.TBigNum;
begin
  NoKw(S, 'gcd', A);
  if A.N = 0 then
    Exit(VmCore.NewInt(0));
  R := VmCore.Index(A.Arg(0));
  if A.N = 1 then
    Exit(VmCore.Unary(VmCore.Ob(R), nbAbs));
  SetLength(Values, A.N);
  Values[0] := VmCore.BigOf(VmCore.Ob(R));
  for I := 1 to A.N - 1 do
  begin
    X := VmCore.Index(A.Arg(I));
    Values[I] := VmCore.BigOf(VmCore.Ob(X));
  end;
  try
    Result := VmCore.NewBig(MathX.BigGcdAll(Values));
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

function MathLcm(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
  R, X: TRef;
  Values: array of BigNum.TBigNum;
begin
  NoKw(S, 'lcm', A);
  if A.N = 0 then
    Exit(VmCore.NewInt(1));
  R := VmCore.Index(A.Arg(0));
  if A.N = 1 then
    Exit(VmCore.Unary(VmCore.Ob(R), nbAbs));
  SetLength(Values, A.N);
  Values[0] := VmCore.BigOf(VmCore.Ob(R));
  for I := 1 to A.N - 1 do
  begin
    X := VmCore.Index(A.Arg(I));
    Values[I] := VmCore.BigOf(VmCore.Ob(X));
  end;
  try
    Result := VmCore.NewBig(MathX.BigLcmAll(Values));
  except
    on E: EMathError do
      MathRaise(E);
  end;
end;

{ math.hypot: the coordinates through vector_norm }

function MathHypot(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
  Coords: array of Double;
  V: Double;
begin
  NoKw(S, 'hypot', A);
  SetLength(Coords, A.N);
  for I := 0 to A.N - 1 do
    Coords[I] := VmCore.FloatVal(A.Arg(I));
  V := MathX.Hypot(Coords);
  Result := VmCore.NewFloat(V);
end;

{ math.dist: math_dist_impl, with the length check before the items }

function MathDist(S: TVmObj; const A: TArgs): TRef;
var
  P, Q: TRefs;
  DP, DQ: array of Double;
  I: Integer;
  V: Double;
begin
  P := VmCore.ToRefs(A.Arg(0));
  Q := VmCore.ToRefs(A.Arg(1));
  if Length(P) <> Length(Q) then
    raise VmCore.ValueErr('both points must have the same number of ' +
      'dimensions');
  SetLength(DP, Length(P));
  SetLength(DQ, Length(Q));
  for I := 0 to High(P) do
  begin
    DP[I] := VmCore.FloatVal(VmCore.Ob(P[I]));
    DQ[I] := VmCore.FloatVal(VmCore.Ob(Q[I]));
  end;
  try
    V := MathX.Dist(DP, DQ);
  except
    on E: EMathError do
      MathRaise(E);
  end;
  Result := VmCore.NewFloat(V);
end;

{ math.fsum: math_fsum of mathmodule.c, item by item }

function MathFsum(S: TVmObj; const A: TArgs): TRef;
var
  It, Item: TRef;
  Partials: array of Double;
  N, M, I, J: Integer;
  X, Y, T, Hi, Yr, Lo, XSave, SpecialSum, InfSum: Double;
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
  try
    It := VmCore.Iter(A.Arg(0));
    M := 32;
    SetLength(Partials, M);
    N := 0;
    SpecialSum := 0.0;
    InfSum := 0.0;
    Lo := 0.0;
    while True do
    begin
      Item := VmCore.IterNext(VmCore.Ob(It));
      if Item = nil then
        Break;
      X := VmCore.FloatVal(VmCore.Ob(Item));
      XSave := X;
      I := 0;
      J := 0;
      while J < N do
      begin
        Y := Partials[J];
        if System.Abs(X) < System.Abs(Y) then
        begin
          T := X;
          X := Y;
          Y := T;
        end;
        Hi := X + Y;
        Yr := Hi - X;
        Lo := Y - Yr;
        if Lo <> 0.0 then
        begin
          Partials[I] := Lo;
          Inc(I);
        end;
        X := Hi;
        Inc(J);
      end;
      N := I;
      if X <> 0.0 then
      begin
        if not MathX.IsFinite(X) then
        begin
          if MathX.IsFinite(XSave) then
            raise VmCore.OverflowErr('intermediate overflow in fsum');
          if MathX.IsInf(XSave) then
            InfSum := InfSum + XSave;
          SpecialSum := SpecialSum + XSave;
          N := 0;
        end
        else
        begin
          if N >= M then
          begin
            M := M * 2;
            SetLength(Partials, M);
          end;
          Partials[N] := X;
          Inc(N);
        end;
      end;
    end;
    if SpecialSum <> 0.0 then
    begin
      if MathX.IsNaN(InfSum) then
        raise VmCore.ValueErr('-inf + inf in fsum');
      Exit(VmCore.NewFloat(SpecialSum));
    end;
    Hi := 0.0;
    if N > 0 then
    begin
      Dec(N);
      Hi := Partials[N];
      while N > 0 do
      begin
        X := Hi;
        Dec(N);
        Y := Partials[N];
        Hi := X + Y;
        Yr := Hi - X;
        Lo := Y - Yr;
        if Lo <> 0.0 then
          Break;
      end;
      if (N > 0) and (((Lo < 0.0) and (Partials[N - 1] < 0.0)) or
        ((Lo > 0.0) and (Partials[N - 1] > 0.0))) then
      begin
        Y := Lo * 2.0;
        X := Hi + Y;
        Yr := X - Hi;
        if Y = Yr then
          Hi := X;
      end;
    end;
    Result := VmCore.NewFloat(Hi);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

{ math.sumprod: math_sumprod_impl of mathmodule.c }

type
  TDoubleLength = record
    Hi, Lo: Double;
  end;
  TTripleLength = record
    Hi, Lo, Tiny: Double;
  end;

{ dl_sum of mathmodule.c }
function DlSum(A, B: Double): TDoubleLength;
var
  X, Z: Double;
begin
  X := A + B;
  Z := X - A;
  Result.Hi := X;
  Result.Lo := (A - (X - Z)) + (B - Z);
end;

{ dl_split of mathmodule.c (Dekker) }
function DlSplit(X: Double): TDoubleLength;
var
  T: Double;
begin
  T := X * 134217729.0;
  Result.Hi := T - (T - X);
  Result.Lo := X - Result.Hi;
end;

{ dl_mul of mathmodule.c: X * Y = Hi + Lo, with Dekker splitting for
  the fma of C, as MathX does }
function DlMul(X, Y: Double): TDoubleLength;
var
  XX, YY: TDoubleLength;
  MX, MY, P: Double;
  EX, EY: Integer;
begin
  Result.Hi := X * Y;
  Result.Lo := 0.0;
  if (Result.Hi = 0.0) or not MathX.IsFinite(Result.Hi) then
    Exit;
  if (System.Abs(Result.Hi) > 1e-250) and (System.Abs(X) < 1e250) and
    (System.Abs(Y) < 1e250) then
  begin
    MX := X;
    MY := Y;
    EX := 0;
    EY := 0;
  end
  else
  begin
    if System.Abs(Result.Hi) < 2.2250738585072014e-308 then
      Exit;
    MathX.Frexp(X, MX, EX);
    MathX.Frexp(Y, MY, EY);
  end;
  XX := DlSplit(MX);
  YY := DlSplit(MY);
  P := MX * MY;
  Result.Lo := ((XX.Hi * YY.Hi - P) + XX.Hi * YY.Lo + XX.Lo * YY.Hi) +
    XX.Lo * YY.Lo;
  if EX + EY <> 0 then
    Result.Lo := MathX.Ldexp(Result.Lo, EX + EY);
end;

{ tl_fma of mathmodule.c }
function TlFma(X, Y: Double; const Total: TTripleLength): TTripleLength;
var
  Pr, Sm, R1, R2: TDoubleLength;
begin
  Pr := DlMul(X, Y);
  Sm := DlSum(Total.Hi, Pr.Hi);
  R1 := DlSum(Total.Lo, Pr.Lo);
  R2 := DlSum(R1.Hi, Sm.Lo);
  Result.Hi := Sm.Hi;
  Result.Lo := R2.Hi;
  Result.Tiny := Total.Tiny + R1.Lo + R2.Lo;
end;

{ tl_to_d of mathmodule.c }
function TlToD(const Total: TTripleLength): Double;
var
  Last: TDoubleLength;
begin
  Last := DlSum(Total.Lo, Total.Hi);
  Result := Total.Tiny + Last.Lo + Last.Hi;
end;

{ _check_long_mult_overflow of mathmodule.c; the product wraps, as
  the unsigned multiply of C does }
function LongMultOverflows(A, B: Int64): Boolean;
var
  LongProd: Int64;
  DoubleProd, DblLong, Diff, ADiff, AProd: Double;
begin
  LongProd := Int64(QWord(A) * QWord(B));
  DoubleProd := Double(A) * Double(B);
  DblLong := LongProd;
  if DblLong = DoubleProd then
    Exit(False);
  Diff := DblLong - DoubleProd;
  ADiff := System.Abs(Diff);
  AProd := System.Abs(DoubleProd);
  Result := not (32.0 * ADiff <= AProd);
end;

{ long_add_would_overflow of mathmodule.c }
function LongAddOverflows(A, B: Int64): Boolean;
begin
  if A > 0 then
    Result := B > High(Int64) - A
  else
    Result := B < Low(Int64) - A;
end;

function MathSumprod(S: TVmObj; const A: TArgs): TRef;
var
  PIt, QIt, PI, QI, Term, NewTotal, Total: TRef;
  PStopped, QStopped, Finished, FltOk: Boolean;
  IntPath, IntInUse, FltPath, FltInUse: Boolean;
  IntTotal, IntP, IntQ, IntProd: Int64;
  FltTotal, NewFlt: TTripleLength;
  FltP, FltQ: Double;
  PTypeFloat, QTypeFloat: Boolean;
  OldMask: TFPUExceptionMask;

  { the int path ends: what it has goes into the total }
  procedure FinalizeInt;
  begin
    IntPath := False;
    if IntInUse then
    begin
      Term := VmCore.NewInt(IntTotal);
      NewTotal := VmCore.Binary(VmCore.Ob(Total), VmCore.Ob(Term), nbAdd);
      Total := NewTotal;
      IntTotal := 0;
      IntInUse := False;
    end;
  end;

  { the float path ends likewise }
  procedure FinalizeFlt;
  begin
    FltPath := False;
    if FltInUse then
    begin
      Term := VmCore.NewFloat(TlToD(FltTotal));
      NewTotal := VmCore.Binary(VmCore.Ob(Total), VmCore.Ob(Term), nbAdd);
      Total := NewTotal;
      FltTotal.Hi := 0.0;
      FltTotal.Lo := 0.0;
      FltTotal.Tiny := 0.0;
      FltInUse := False;
    end;
  end;

begin
  OldMask := GetExceptionMask;
  SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
  try
    PIt := VmCore.Iter(A.Arg(0));
    QIt := VmCore.Iter(A.Arg(1));
    Total := VmCore.NewInt(0);
    IntPath := True;
    IntInUse := False;
    IntTotal := 0;
    FltPath := True;
    FltInUse := False;
    FltTotal.Hi := 0.0;
    FltTotal.Lo := 0.0;
    FltTotal.Tiny := 0.0;
    while True do
    begin
      PI := VmCore.IterNext(VmCore.Ob(PIt));
      PStopped := PI = nil;
      QI := VmCore.IterNext(VmCore.Ob(QIt));
      QStopped := QI = nil;
      if PStopped <> QStopped then
        raise VmCore.ValueErr('Inputs are not the same length');
      Finished := PStopped and QStopped;
      if IntPath then
      begin
        if not Finished and
          (VmCore.Ob(PI).Typ = VmCore.tyInt) and
          (VmCore.Ob(QI).Typ = VmCore.tyInt) and
          not TVmInt(VmCore.Ob(PI)).IsBig and
          not TVmInt(VmCore.Ob(QI)).IsBig then
        begin
          IntP := TVmInt(VmCore.Ob(PI)).V;
          IntQ := TVmInt(VmCore.Ob(QI)).V;
          if LongMultOverflows(IntP, IntQ) then
            FinalizeInt
          else
          begin
            IntProd := Int64(QWord(IntP) * QWord(IntQ));
            if LongAddOverflows(IntTotal, IntProd) then
              FinalizeInt
            else
            begin
              IntTotal := IntTotal + IntProd;
              IntInUse := True;
              PI := nil;
              QI := nil;
              Continue;
            end;
          end;
        end
        else
          FinalizeInt;
      end;
      if FltPath then
      begin
        FltOk := False;
        if not Finished then
        begin
          PTypeFloat := VmCore.Ob(PI).Typ = VmCore.tyFloat;
          QTypeFloat := VmCore.Ob(QI).Typ = VmCore.tyFloat;
          if PTypeFloat and QTypeFloat then
          begin
            FltP := TVmFloat(VmCore.Ob(PI)).V;
            FltQ := TVmFloat(VmCore.Ob(QI)).V;
            FltOk := True;
          end
          else if PTypeFloat and
            ((VmCore.Ob(QI).Typ = VmCore.tyInt) or
            (VmCore.Ob(QI).Typ = VmCore.tyBool)) then
          begin
            FltP := TVmFloat(VmCore.Ob(PI)).V;
            try
              FltQ := VmCore.FloatVal(VmCore.Ob(QI));
              FltOk := True;
            except
              on E: EVmError do
                if not VmCore.ErrIs(E, VmCore.exOverflowError) then
                  raise;
            end;
          end
          else if QTypeFloat and
            ((VmCore.Ob(PI).Typ = VmCore.tyInt) or
            (VmCore.Ob(PI).Typ = VmCore.tyBool)) then
          begin
            FltQ := TVmFloat(VmCore.Ob(QI)).V;
            try
              FltP := VmCore.FloatVal(VmCore.Ob(PI));
              FltOk := True;
            except
              on E: EVmError do
                if not VmCore.ErrIs(E, VmCore.exOverflowError) then
                  raise;
            end;
          end;
          if FltOk then
          begin
            NewFlt := TlFma(FltP, FltQ, FltTotal);
            if MathX.IsFinite(NewFlt.Hi) then
            begin
              FltTotal := NewFlt;
              FltInUse := True;
              PI := nil;
              QI := nil;
              Continue;
            end;
          end;
        end;
        FinalizeFlt;
      end;
      if Finished then
        Break;
      Term := VmCore.Binary(VmCore.Ob(PI), VmCore.Ob(QI), nbMul);
      NewTotal := VmCore.Binary(VmCore.Ob(Total), VmCore.Ob(Term), nbAdd);
      Total := NewTotal;
    end;
    Result := Total;
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

{ math.prod: the generic loop of math_prod_impl }

function MathProd(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  It, Item, Res: TRef;
begin
  P := VmCore.ParseKw('prod', A, ['iterable', 'start'], 1, 1, 1);
  It := VmCore.Iter(P[0]);
  if P[1] = nil then
    Res := VmCore.NewInt(1)
  else
    Res := P[1];
  while True do
  begin
    Item := VmCore.IterNext(VmCore.Ob(It));
    if Item = nil then
      Break;
    Res := VmCore.Binary(VmCore.Ob(Res), VmCore.Ob(Item), nbMul);
  end;
  Result := Res;
end;

{ math.perm and math.comb: the checks of C, the computation of MathX }

function MathPerm(S: TVmObj; const A: TArgs): TRef;
var
  N, K: TVmObj;
  RN, RK: TRef;
begin
  N := A.Arg(0);
  if A.N < 2 then
    K := VmCore.NoneO
  else
    K := A.Arg(1);
  if K = VmCore.NoneO then
    Exit(MathFactorial(S, A));
  RN := VmCore.Index(N);
  RK := VmCore.Index(K);
  Result := RunBigN2(@BigPermN, VmCore.BigOf(VmCore.Ob(RN)),
    VmCore.BigOf(VmCore.Ob(RK)));
end;

function MathComb(S: TVmObj; const A: TArgs): TRef;
var
  RN, RK: TRef;
begin
  RN := VmCore.Index(A.Arg(0));
  RK := VmCore.Index(A.Arg(1));
  Result := RunBigN2(@BigCombN, VmCore.BigOf(VmCore.Ob(RN)),
    VmCore.BigOf(VmCore.Ob(RK)));
end;

{ math.nextafter }

function MathNextafter(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  X, Y, Res: Double;
  St: TVmObj;
  R: TRef;
begin
  P := VmCore.ParseKw('nextafter', A, ['x', 'y', 'steps'], 2, 2, 2);
  X := VmCore.FloatVal(P[0]);
  Y := VmCore.FloatVal(P[1]);
  St := P[2];
  if (St = nil) or (St = VmCore.NoneO) then
    Exit(VmCore.NewFloat(Run2(@MNext2, X, Y)));
  R := VmCore.Index(St);
  if not TVmInt(VmCore.Ob(R)).IsBig then
  begin
    try
      Res := MathX.Nextafter(X, Y, TVmInt(VmCore.Ob(R)).V);
    except
      on E: EMathError do
        MathRaise(E);
    end;
    Exit(VmCore.NewFloat(Res));
  end;
  try
    Res := MathX.Nextafter(X, Y, TVmInt(VmCore.Ob(R)).Big);
  except
    on E: EMathError do
      MathRaise(E);
  end;
  Result := VmCore.NewFloat(Res);
end;

{ math.isclose }

function MathIsClose(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  AV, BV, RelTol, AbsTol: Double;
  B: Boolean;
begin
  P := VmCore.ParseKw('isclose', A, ['a', 'b', 'rel_tol', 'abs_tol'],
    2, 0, 2);
  AV := VmCore.FloatVal(P[0]);
  BV := VmCore.FloatVal(P[1]);
  RelTol := 1e-09;
  if P[2] <> nil then
    RelTol := VmCore.FloatVal(P[2]);
  AbsTol := 0.0;
  if P[3] <> nil then
    AbsTol := VmCore.FloatVal(P[3]);
  try
    B := MathX.IsClose(AV, BV, RelTol, AbsTol);
  except
    on E: EMathError do
      MathRaise(E);
  end;
  Result := VmCore.NewBool(B);
end;

{ math.isfinite, math.isnan and math.isinf }

function MathIsFinite(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(MathX.IsFinite(VmCore.FloatVal(A.Arg(0))));
end;

function MathIsNan(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(MathX.IsNaN(VmCore.FloatVal(A.Arg(0))));
end;

function MathIsInf(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(MathX.IsInf(VmCore.FloatVal(A.Arg(0))));
end;

{ the module }

function MakeMath: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('math');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'This module provides access to the mathematical functions' +
    #10 + 'defined by the C standard.')));
  AddModFunc(Mo, 'acos', @MathAcos, mkOne, 1, 1,
    'acos($module, x, /)'#10'--'#10#10 +
    'Return the arc cosine (measured in radians) of x.'#10#10 +
    'The result is between 0 and pi.');
  AddModFunc(Mo, 'acosh', @MathAcosh, mkOne, 1, 1,
    'acosh($module, x, /)'#10'--'#10#10 +
    'Return the inverse hyperbolic cosine of x.');
  AddModFunc(Mo, 'asin', @MathAsin, mkOne, 1, 1,
    'asin($module, x, /)'#10'--'#10#10 +
    'Return the arc sine (measured in radians) of x.'#10#10 +
    'The result is between -pi/2 and pi/2.');
  AddModFunc(Mo, 'asinh', @MathAsinh, mkOne, 1, 1,
    'asinh($module, x, /)'#10'--'#10#10 +
    'Return the inverse hyperbolic sine of x.');
  AddModFunc(Mo, 'atan', @MathAtan, mkOne, 1, 1,
    'atan($module, x, /)'#10'--'#10#10 +
    'Return the arc tangent (measured in radians) of x.'#10#10 +
    'The result is between -pi/2 and pi/2.');
  AddModFunc(Mo, 'atan2', @MathAtan2, mkPos, 2, 2,
    'atan2($module, y, x, /)'#10'--'#10#10 +
    'Return the arc tangent (measured in radians) of y/x.'#10#10 +
    'Unlike atan(y/x), the signs of both x and y are considered.');
  AddModFunc(Mo, 'atanh', @MathAtanh, mkOne, 1, 1,
    'atanh($module, x, /)'#10'--'#10#10 +
    'Return the inverse hyperbolic tangent of x.');
  AddModFunc(Mo, 'cbrt', @MathCbrt, mkOne, 1, 1,
    'cbrt($module, x, /)'#10'--'#10#10'Return the cube root of x.');
  AddModFunc(Mo, 'ceil', @MathCeil, mkOne, 1, 1,
    'ceil($module, x, /)'#10'--'#10#10 +
    'Return the ceiling of x as an Integral.'#10#10 +
    'This is the smallest integer >= x.');
  AddModFunc(Mo, 'copysign', @MathCopysign, mkPos, 2, 2,
    'copysign($module, x, y, /)'#10'--'#10#10 +
    'Return a float with the magnitude (absolute value) of x but the ' +
    'sign of y.'#10#10 +
    'On platforms that support signed zeros, copysign(1.0, -0.0)'#10 +
    'returns -1.0.'#10);
  AddModFunc(Mo, 'cos', @MathCos, mkOne, 1, 1,
    'cos($module, x, /)'#10'--'#10#10 +
    'Return the cosine of x (measured in radians).');
  AddModFunc(Mo, 'cosh', @MathCosh, mkOne, 1, 1,
    'cosh($module, x, /)'#10'--'#10#10 +
    'Return the hyperbolic cosine of x.');
  AddModFunc(Mo, 'degrees', @MathDegrees, mkOne, 1, 1,
    'degrees($module, x, /)'#10'--'#10#10 +
    'Convert angle x from radians to degrees.');
  AddModFunc(Mo, 'dist', @MathDist, mkPos, 2, 2,
    'dist($module, p, q, /)'#10'--'#10#10 +
    'Return the Euclidean distance between two points p and q.'#10#10 +
    'The points should be specified as sequences (or iterables) of'#10 +
    'coordinates.  Both inputs must have the same dimension.'#10#10 +
    'Roughly equivalent to:'#10 +
    '    sqrt(sum((px - qx) ** 2.0 for px, qx in zip(p, q)))');
  AddModFunc(Mo, 'erf', @MathErf, mkOne, 1, 1,
    'erf($module, x, /)'#10'--'#10#10'Error function at x.');
  AddModFunc(Mo, 'erfc', @MathErfc, mkOne, 1, 1,
    'erfc($module, x, /)'#10'--'#10#10 +
    'Complementary error function at x.');
  AddModFunc(Mo, 'exp', @MathExp, mkOne, 1, 1,
    'exp($module, x, /)'#10'--'#10#10'Return e raised to the power of x.');
  AddModFunc(Mo, 'exp2', @MathExp2, mkOne, 1, 1,
    'exp2($module, x, /)'#10'--'#10#10 +
    'Return 2 raised to the power of x.');
  AddModFunc(Mo, 'expm1', @MathExpm1, mkOne, 1, 1,
    'expm1($module, x, /)'#10'--'#10#10'Return exp(x)-1.'#10#10 +
    'This function avoids the loss of precision involved in the direct ' +
    'evaluation of exp(x)-1 for small x.');
  AddModFunc(Mo, 'fabs', @MathFabs, mkOne, 1, 1,
    'fabs($module, x, /)'#10'--'#10#10 +
    'Return the absolute value of the float x.');
  AddModFunc(Mo, 'factorial', @MathFactorial, mkOne, 1, 1,
    'factorial($module, n, /)'#10'--'#10#10'Find n!.'#10#10 +
    'Raise a ValueError if x is negative or non-integral.');
  AddModFunc(Mo, 'floor', @MathFloor, mkOne, 1, 1,
    'floor($module, x, /)'#10'--'#10#10 +
    'Return the floor of x as an Integral.'#10#10 +
    'This is the largest integer <= x.');
  AddModFunc(Mo, 'fmod', @MathFmod, mkPos, 2, 2,
    'fmod($module, x, y, /)'#10'--'#10#10 +
    'Return fmod(x, y), according to platform C.'#10#10 +
    'x % y may differ.');
  AddModFunc(Mo, 'frexp', @MathFrexp, mkOne, 1, 1,
    'frexp($module, x, /)'#10'--'#10#10 +
    'Return the mantissa and exponent of x, as pair (m, e).'#10#10 +
    'm is a float and e is an int, such that x = m * 2.**e.'#10 +
    'If x is 0, m and e are both 0.  Else 0.5 <= abs(m) < 1.0.');
  AddModFunc(Mo, 'fsum', @MathFsum, mkOne, 1, 1,
    'fsum($module, seq, /)'#10'--'#10#10 +
    'Return an accurate floating-point sum of values in the iterable ' +
    'seq.'#10#10 +
    'Assumes IEEE-754 floating-point arithmetic.');
  AddModFunc(Mo, 'gamma', @MathGamma, mkOne, 1, 1,
    'gamma($module, x, /)'#10'--'#10#10'Gamma function at x.');
  AddModFunc(Mo, 'gcd', @MathGcd, mkAny, 0, -1,
    'gcd($module, *integers)'#10'--'#10#10'Greatest Common Divisor.');
  AddModFunc(Mo, 'hypot', @MathHypot, mkAny, 0, -1,
    'hypot(*coordinates) -> value'#10#10 +
    'Multidimensional Euclidean distance from the origin to a point.' +
    #10#10 +
    'Roughly equivalent to:'#10 +
    '    sqrt(sum(x**2 for x in coordinates))'#10#10 +
    'For a two dimensional point (x, y), gives the hypotenuse'#10 +
    'using the Pythagorean theorem:  sqrt(x*x + y*y).'#10#10 +
    'For example, the hypotenuse of a 3/4/5 right triangle is:'#10#10 +
    '    >>> hypot(3.0, 4.0)'#10'    5.0'#10);
  AddModFunc(Mo, 'isclose', @MathIsClose, mkAny, 0, -1,
    'isclose($module, /, a, b, *, rel_tol=1e-09, abs_tol=0.0)'#10 +
    '--'#10#10 +
    'Determine whether two floating-point numbers are close in value.' +
    #10#10 +
    '  rel_tol'#10 +
    '    maximum difference for being considered "close", relative to ' +
    'the'#10 +
    '    magnitude of the input values'#10 +
    '  abs_tol'#10 +
    '    maximum difference for being considered "close", regardless ' +
    'of the'#10 +
    '    magnitude of the input values'#10#10 +
    'Return True if a is close in value to b, and False otherwise.' +
    #10#10 +
    'For the values to be considered close, the difference between ' +
    'them'#10 +
    'must be smaller than at least one of the tolerances.'#10#10 +
    '-inf, inf and NaN behave similarly to the IEEE 754 Standard.  ' +
    'That'#10 +
    'is, NaN is not close to anything, even itself.  inf and -inf are' +
    #10 +
    'only close to themselves.');
  AddModFunc(Mo, 'isfinite', @MathIsFinite, mkOne, 1, 1,
    'isfinite($module, x, /)'#10'--'#10#10 +
    'Return True if x is neither an infinity nor a NaN, and False ' +
    'otherwise.');
  AddModFunc(Mo, 'isinf', @MathIsInf, mkOne, 1, 1,
    'isinf($module, x, /)'#10'--'#10#10 +
    'Return True if x is a positive or negative infinity, and False ' +
    'otherwise.');
  AddModFunc(Mo, 'isnan', @MathIsNan, mkOne, 1, 1,
    'isnan($module, x, /)'#10'--'#10#10 +
    'Return True if x is a NaN (not a number), and False otherwise.');
  AddModFunc(Mo, 'isqrt', @MathIsqrt, mkOne, 1, 1,
    'isqrt($module, n, /)'#10'--'#10#10 +
    'Return the integer part of the square root of the input.');
  AddModFunc(Mo, 'lcm', @MathLcm, mkAny, 0, -1,
    'lcm($module, *integers)'#10'--'#10#10'Least Common Multiple.');
  AddModFunc(Mo, 'ldexp', @MathLdexp, mkPos, 2, 2,
    'ldexp($module, x, i, /)'#10'--'#10#10'Return x * (2**i).'#10#10 +
    'This is essentially the inverse of frexp().');
  AddModFunc(Mo, 'lgamma', @MathLgamma, mkOne, 1, 1,
    'lgamma($module, x, /)'#10'--'#10#10 +
    'Natural logarithm of absolute value of Gamma function at x.');
  AddModFunc(Mo, 'log', @MathLog, mkPos, 1, 2,
    'log(x, [base=math.e])'#10 +
    'Return the logarithm of x to the given base.'#10#10 +
    'If the base is not specified, returns the natural logarithm ' +
    '(base e) of x.');
  AddModFunc(Mo, 'log1p', @MathLog1p, mkOne, 1, 1,
    'log1p($module, x, /)'#10'--'#10#10 +
    'Return the natural logarithm of 1+x (base e).'#10#10 +
    'The result is computed in a way which is accurate for x near zero.');
  AddModFunc(Mo, 'log10', @MathLog10, mkOne, 1, 1,
    'log10($module, x, /)'#10'--'#10#10 +
    'Return the base 10 logarithm of x.');
  AddModFunc(Mo, 'log2', @MathLog2, mkOne, 1, 1,
    'log2($module, x, /)'#10'--'#10#10'Return the base 2 logarithm of x.');
  AddModFunc(Mo, 'modf', @MathModf, mkOne, 1, 1,
    'modf($module, x, /)'#10'--'#10#10 +
    'Return the fractional and integer parts of x.'#10#10 +
    'Both results carry the sign of x and are floats.');
  AddModFunc(Mo, 'nextafter', @MathNextafter, mkAny, 0, -1,
    'nextafter($module, x, y, /, *, steps=None)'#10'--'#10#10 +
    'Return the floating-point value the given number of steps after ' +
    'x towards y.'#10#10 +
    'If steps is not specified or is None, it defaults to 1.'#10#10 +
    'Raises a TypeError, if x or y is not a double, or if steps is not ' +
    'an integer.'#10 +
    'Raises ValueError if steps is negative.');
  AddModFunc(Mo, 'perm', @MathPerm, mkPos, 1, 2,
    'perm($module, n, k=None, /)'#10'--'#10#10 +
    'Number of ways to choose k items from n items without repetition ' +
    'and with order.'#10#10 +
    'Evaluates to n! / (n - k)! when k <= n and evaluates'#10 +
    'to zero when k > n.'#10#10 +
    'If k is not specified or is None, then k defaults to n'#10 +
    'and the function returns n!.'#10#10 +
    'Raises TypeError if either of the arguments are not integers.'#10 +
    'Raises ValueError if either of the arguments are negative.');
  AddModFunc(Mo, 'comb', @MathComb, mkPos, 2, 2,
    'comb($module, n, k, /)'#10'--'#10#10 +
    'Number of ways to choose k items from n items without repetition ' +
    'and without order.'#10#10 +
    'Evaluates to n! / (k! * (n - k)!) when k <= n and evaluates'#10 +
    'to zero when k > n.'#10#10 +
    'Also called the binomial coefficient because it is equivalent'#10 +
    'to the coefficient of k-th term in polynomial expansion of the'#10 +
    'expression (1 + x)**n.'#10#10 +
    'Raises TypeError if either of the arguments are not integers.'#10 +
    'Raises ValueError if either of the arguments are negative.');
  AddModFunc(Mo, 'pow', @MathPow, mkPos, 2, 2,
    'pow($module, x, y, /)'#10'--'#10#10 +
    'Return x**y (x to the power of y).');
  AddModFunc(Mo, 'prod', @MathProd, mkAny, 0, -1,
    'prod($module, iterable, /, *, start=1)'#10'--'#10#10 +
    'Calculate the product of all the elements in the input iterable.' +
    #10#10 +
    'The default start value for the product is 1.'#10#10 +
    'When the iterable is empty, return the start value.  This ' +
    'function is'#10 +
    'intended specifically for use with numeric values and may reject' +
    #10 +
    'non-numeric types.');
  AddModFunc(Mo, 'radians', @MathRadians, mkOne, 1, 1,
    'radians($module, x, /)'#10'--'#10#10 +
    'Convert angle x from degrees to radians.');
  AddModFunc(Mo, 'remainder', @MathRemainder, mkPos, 2, 2,
    'remainder($module, x, y, /)'#10'--'#10#10 +
    'Difference between x and the closest integer multiple of y.'#10#10 +
    'Return x - n*y where n*y is the closest integer multiple of y.'#10 +
    'In the case where x is exactly halfway between two multiples of'#10 +
    'y, the nearest even value of n is used. The result is always exact.');
  AddModFunc(Mo, 'sin', @MathSin, mkOne, 1, 1,
    'sin($module, x, /)'#10'--'#10#10 +
    'Return the sine of x (measured in radians).');
  AddModFunc(Mo, 'sinh', @MathSinh, mkOne, 1, 1,
    'sinh($module, x, /)'#10'--'#10#10 +
    'Return the hyperbolic sine of x.');
  AddModFunc(Mo, 'sqrt', @MathSqrt, mkOne, 1, 1,
    'sqrt($module, x, /)'#10'--'#10#10'Return the square root of x.');
  AddModFunc(Mo, 'sumprod', @MathSumprod, mkPos, 2, 2,
    'sumprod($module, p, q, /)'#10'--'#10#10 +
    'Return the sum of products of values from two iterables p and q.' +
    #10#10 +
    'Roughly equivalent to:'#10#10 +
    '    sum(itertools.starmap(operator.mul, zip(p, q, strict=True)))' +
    #10#10 +
    'For float and mixed int/float inputs, the intermediate products'#10 +
    'and sums are computed with extended precision.');
  AddModFunc(Mo, 'tan', @MathTan, mkOne, 1, 1,
    'tan($module, x, /)'#10'--'#10#10 +
    'Return the tangent of x (measured in radians).');
  AddModFunc(Mo, 'tanh', @MathTanh, mkOne, 1, 1,
    'tanh($module, x, /)'#10'--'#10#10 +
    'Return the hyperbolic tangent of x.');
  AddModFunc(Mo, 'trunc', @MathTrunc, mkOne, 1, 1,
    'trunc($module, x, /)'#10'--'#10#10 +
    'Truncates the Real x to the nearest Integral toward 0.'#10#10 +
    'Uses the __trunc__ magic method.');
  AddModFunc(Mo, 'ulp', @MathUlp, mkOne, 1, 1,
    'ulp($module, x, /)'#10'--'#10#10 +
    'Return the value of the least significant bit of the float x.');
  D.PutS('pi', VmCore.Ob(VmCore.NewFloat(MathX.Pi)));
  D.PutS('e', VmCore.Ob(VmCore.NewFloat(MathX.E)));
  D.PutS('tau', VmCore.Ob(VmCore.NewFloat(MathX.Tau)));
  D.PutS('inf', VmCore.Ob(VmCore.NewFloat(MathX.Inf)));
  D.PutS('nan', VmCore.Ob(VmCore.NewFloat(MathX.NaN)));
  Result := M;
end;

{ ---- _struct ---- }

type
  { _struct.Struct: the bytes of the format and the compiled format;
    Eng is nil until __init__ has run }
  TVmStruct = class(TVmObj)
  public
    Format: TRef;
    Eng: Struct.TStruct;
    { the value codes of the compiled format, their number and
      whether it is native; they belong to Eng, not to Format, which
      a failed __init__ has already replaced, as in C }
    Codes: TCharArray;
    NCodes: Int64;
    Native: Boolean;
    destructor Destroy; override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _struct.unpack_iterator: the Struct, the buffer object and the
    position in it; So is nil when the iterator is through }
  TVmStructIter = class(TVmObj)
  public
    So: TRef;
    Buf: TRef;
    Index: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  TCharArray = array of Char;

var
  tyStruct, tyStructIter, exStructError: TVmType;
  { the module state: the cache of the compiled formats }
  StructCache: TRef;

procedure TVmStruct.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Format <> nil then
    V(VmCore.Ob(Format));
end;

procedure TVmStruct.ClearRefs;
begin
  inherited ClearRefs;
  Format := nil;
end;

destructor TVmStruct.Destroy;
begin
  Eng.Free;
  inherited Destroy;
end;

procedure TVmStructIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if So <> nil then
    V(VmCore.Ob(So));
  if Buf <> nil then
    V(VmCore.Ob(Buf));
end;

procedure TVmStructIter.ClearRefs;
begin
  inherited ClearRefs;
  So := nil;
  Buf := nil;
end;

{ struct.error with the message }
procedure StructErr(const Msg: string);
begin
  raise VmCore.ErrOf(exStructError, Msg);
end;

{ C reads freed memory when __init__ did not run; this port raises }
procedure NeedEng(SS: TVmStruct);
begin
  if SS.Eng = nil then
    raise VmCore.SystemErr('_struct.Struct object is not initialized');
end;

function EngOf(SS: TVmStruct): Struct.TStruct;
begin
  NeedEng(SS);
  Result := SS.Eng;
end;

{ the bytes as a Pascal string, byte for byte }
function BytesToStr(const B: RawByteString): string;
begin
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[1], Result[1], Length(B));
end;

{ the bits of a double }
function BitsOf(X: Double): UInt64;
begin
  Move(X, Result, SizeOf(X));
end;

function AbsBitsOf(X: Double): UInt64;
begin
  Result := BitsOf(X) and UInt64($7FFFFFFFFFFFFFFF);
end;

{ the low 64 bits of a big number that fits into a UInt64 }
function BigToUInt64(const B: BigNum.TBigNum): UInt64;
begin
  Result := 0;
  if Length(B.Limbs) > 0 then
    Result := B.Limbs[0];
  if Length(B.Limbs) > 1 then
    Result := Result or (UInt64(B.Limbs[1]) shl 32);
end;

{ the size of an int code; 0 for a code that is none }
function CodeSizeOf(Code: Char; Native: Boolean): Integer;
begin
  case Code of
    'b', 'B': Result := 1;
    'h', 'H': Result := 2;
    'i', 'I': Result := 4;
    'l', 'L': if Native then Result := 8 else Result := 4;
    'q', 'Q': Result := 8;
    'n', 'N', 'P': if Native then Result := 8 else Result := 0;
    else Result := 0;
  end;
end;

function SignedLo(Size: Integer): Int64;
begin
  if Size >= 8 then
    Result := Low(Int64)
  else
    Result := -((Int64(1) shl (8 * Size - 1)) - 1) - 1;
end;

function SignedHi(Size: Integer): Int64;
begin
  if Size >= 8 then
    Result := High(Int64)
  else
    Result := (Int64(1) shl (8 * Size - 1)) - 1;
end;

function UnsignedHi(Size: Integer): UInt64;
begin
  Result := High(UInt64) shr (64 - 8 * Size);
end;

{ _range_error }
procedure RangeSigned(Code: Char; Size: Integer);
begin
  StructErr('''' + Code + ''' format requires ' + IntToStr(SignedLo(Size)) +
    ' <= number <= ' + IntToStr(SignedHi(Size)));
end;

procedure RangeUnsigned(Code: Char; Size: Integer);
begin
  StructErr('''' + Code + ''' format requires 0 <= number <= ' +
    UIntToStr(UnsignedHi(Size)));
end;

{ the overflow of PyFloat_Pack2 and PyFloat_Pack4; in C the
  OverflowError becomes struct.error when the argument is an int }
procedure FloatTooLarge(Code: Char; WasInt: Boolean);
begin
  if WasInt then
    StructErr('int too large to convert');
  raise VmCore.OverflowErr('float too large to pack with ' + Code +
    ' format');
end;

{ _PyArg_UnpackKeywords: the arguments by position and by name. Names
  are all the parameters, the first PosOnly positional-only, MinPos
  are required and MaxPos is the last that may come by position }
function UnpackKw(const Fn: string; const A: TArgs;
  const Names: array of string; PosOnly, MinPos, MaxPos: Integer): TObjs;
var
  I, J, MaxArgs, MinPosOnly, Remaining: Integer;
  K: string;
  Found: Boolean;
  V: TVmObj;
begin
  Result := nil;
  MaxArgs := Length(Names);
  MinPosOnly := PosOnly;
  if MinPos < MinPosOnly then
    MinPosOnly := MinPos;
  SetLength(Result, MaxArgs);
  for I := 0 to MaxArgs - 1 do
    Result[I] := nil;
  if A.Total > MaxArgs then
  begin
    K := 'keyword ';
    if A.N > 0 then
      K := '';
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fn, MaxArgs, K, VmCore.Plural(MaxArgs), A.Total]));
  end;
  if A.N > MaxPos then
  begin
    if MaxPos = 0 then
      raise VmCore.TypeErr(Fn + '() takes no positional arguments');
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fn,
      BoolToStr(MinPos < MaxPos, 'at most', 'exactly'), MaxPos,
      VmCore.Plural(MaxPos), A.N]));
  end;
  if A.N < MinPosOnly then
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fn,
      BoolToStr(MinPosOnly < MaxPos, 'at least', 'exactly'), MinPosOnly,
      VmCore.Plural(MinPosOnly), A.N]));
  for I := 0 to A.N - 1 do
    Result[I] := A.Arg(I);
  Remaining := A.NKw;
  I := A.N;
  if I < PosOnly then
    I := PosOnly;
  while I < MaxArgs do
  begin
    Found := False;
    V := nil;
    if Remaining > 0 then
    begin
      K := Names[I];
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = K then
        begin
          Found := True;
          V := A.Arg(A.N + J);
          Break;
        end;
    end
    else if I >= MinPos then
      Break;
    if Found then
    begin
      Result[I] := V;
      Dec(Remaining);
    end
    else if I < MinPos then
      raise VmCore.TypeErr(Format('%s() missing required argument ' +
        '''%s'' (pos %d)', [Fn, Names[I], I + 1]));
    Inc(I);
  end;
  if Remaining > 0 then
  begin
    for I := PosOnly to A.N - 1 do
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
          raise VmCore.TypeErr(Format('argument for %s() given by name ' +
            '(''%s'') and position (%d)', [Fn, Names[I], I + 1]));
    for J := 0 to A.NKw - 1 do
    begin
      K := VmCore.SOf(A.Kw.Item(J));
      Found := False;
      for I := PosOnly to MaxArgs - 1 do
        if Names[I] = K then
        begin
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
          'argument for ' + Fn + '()');
    end;
  end;
end;

{ PyNumber_AsSsize_t with PyExc_IndexError }
function AsSsizeIndex(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(VmCore.Ob(R)) do
    if IsBig then
      raise VmCore.ErrOf(VmCore.exIndexError,
        'cannot fit ''int'' into an index-sized integer')
    else
      Result := V;
end;

{ the Py_ssize_t converter of the clinic: _PyNumber_Index and
  PyLong_AsSsize_t }
function AsSsizeClinic(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(VmCore.Ob(R)) do
    if IsBig then
      raise VmCore.OverflowErr('Python int too large to convert to ' +
        'C ssize_t')
    else
      Result := V;
end;

{ the first pass of prepare_s: the codes of the values, the number
  of formatcodes and whether the format is native; the format must be
  valid, for the Struct exists }
procedure ScanFormat(const Fmt: RawByteString; out Codes: TCharArray;
  out NCodes: Int64; out Native: Boolean);
var
  P: Integer;
  Num, N: Int64;
  C: Char;
begin
  Codes := nil;
  NCodes := 0;
  Native := (Fmt = '') or not (Fmt[1] in ['=', '<', '>', '!']);
  P := 1;
  if (Fmt <> '') and (Fmt[1] in ['@', '=', '<', '>', '!']) then
    P := 2;
  while P <= Length(Fmt) do
  begin
    C := Fmt[P];
    Inc(P);
    if C in [' ', #9, #10, #11, #12, #13] then
      Continue;
    Num := 1;
    if C in ['0'..'9'] then
    begin
      Num := Ord(C) - Ord('0');
      while (P <= Length(Fmt)) and (Fmt[P] in ['0'..'9']) do
      begin
        Num := Num * 10 + Ord(Fmt[P]) - Ord('0');
        Inc(P);
      end;
      C := Fmt[P];
      Inc(P);
    end;
    case C of
      's', 'p':
        begin
          SetLength(Codes, Length(Codes) + 1);
          Codes[High(Codes)] := C;
          Inc(NCodes);
        end;
      'x': ;
      else
      begin
        if Num > 0 then
          Inc(NCodes);
        for N := 1 to Num do
        begin
          SetLength(Codes, Length(Codes) + 1);
          Codes[High(Codes)] := C;
        end;
      end;
    end;
  end;
end;

{ one value of a pack call as Struct.pas wants it; raises the error
  that _struct.c raises for this value, so that the errors come in
  the order of the values }
function ConvertValue(O: TVmObj; Code: Char; Native: Boolean):
  Struct.TStructValue;
var
  R: TRef;
  I: TVmInt;
  V: Int64;
  B: BigNum.TBigNum;
  X: Double;
  Size: Integer;
  Data: Struct.TByteArray;
  Buf: VmCore.TBufInfo;
  WasInt: Boolean;
begin
  case Code of
    'b', 'B', 'h', 'H', 'i', 'I', 'l', 'L', 'q', 'Q', 'n', 'N':
      begin
        { get_pylong }
        if O is TVmInt then
          I := TVmInt(O)
        else if VmCore.HasIndex(O) then
        begin
          R := VmCore.Index(O);
          I := TVmInt(VmCore.Ob(R));
        end
        else
          StructErr('required argument is not an integer');
        Size := CodeSizeOf(Code, Native);
        if Code in ['b', 'h', 'i', 'l', 'q', 'n'] then
        begin
          { signed: every value outside the field is the range error,
            whether the C long or the field is too small }
          if I.IsBig then
            RangeSigned(Code, Size);
          V := I.V;
          if (V < SignedLo(Size)) or (V > SignedHi(Size)) then
            RangeSigned(Code, Size);
          Result := Struct.Int(V);
        end
        else if I.IsBig then
        begin
          B := I.Big;
          if B.Negative or
            (BigNum.BigCompare(B,
             BigNum.BigFromUInt64(UnsignedHi(Size))) > 0) then
            RangeUnsigned(Code, Size);
          Result := Struct.UInt(BigToUInt64(B));
        end
        else
        begin
          V := I.V;
          if V < 0 then
            RangeUnsigned(Code, Size);
          if UInt64(V) > UnsignedHi(Size) then
            RangeUnsigned(Code, Size);
          Result := Struct.Int(V);
        end;
      end;
    'P':
      begin
        { get_pylong, then PyLong_AsVoidPtr: -2^63 .. 2^64-1 }
        if O is TVmInt then
          I := TVmInt(O)
        else if VmCore.HasIndex(O) then
        begin
          R := VmCore.Index(O);
          I := TVmInt(VmCore.Ob(R));
        end
        else
          StructErr('required argument is not an integer');
        WasInt := O is TVmInt;
        if not I.IsBig then
          Result := Struct.Int(I.V)
        else
        begin
          B := I.Big;
          if B.Negative then
            if WasInt then
              StructErr('int too large to convert')
            else
              raise VmCore.OverflowErr('Python int too large to ' +
                'convert to C long');
          if BigNum.BigCompare(B,
            BigNum.BigFromUInt64(High(UInt64))) > 0 then
            if WasInt then
              StructErr('int too large to convert')
            else
              raise VmCore.OverflowErr('Python int too large to ' +
                'convert to C unsigned long');
          Result := Struct.UInt(BigToUInt64(B));
        end;
      end;
    '?':
      Result := Struct.Bool(VmCore.Truth(O));
    'e', 'f', 'd':
      begin
        try
          X := VmCore.FloatVal(O);
        except
          on E: EVmError do
            StructErr('required argument is not a float');
        end;
        WasInt := O is TVmInt;
        Result := Struct.Float(X);
        { the overflows of PyFloat_Pack2 and PyFloat_Pack4, whose
          thresholds are the bit patterns of 65520.0 and of
          2^128 - 2^103 }
        if (Code = 'e') and MathX.IsFinite(X) and
          (AbsBitsOf(X) >= UInt64($40EFFE0000000000)) then
          FloatTooLarge(Code, WasInt)
        else if (Code = 'f') and not Native and MathX.IsFinite(X) and
          (AbsBitsOf(X) >= UInt64($47EFFFFFF0000000)) then
          FloatTooLarge(Code, WasInt);
      end;
    'c':
      begin
        if not O.Typ.IsSub(VmCore.tyBytes) or
          O.Typ.IsSub(VmText.tyByteArray) then
          StructErr('char format requires a bytes object of length 1');
        if not VmCore.GetBuffer(O, Buf) or (Buf.Len <> 1) then
          StructErr('char format requires a bytes object of length 1');
        Data := nil;
        SetLength(Data, 1);
        Data[0] := Buf.P^;
        Result := Struct.Bytes(Data);
      end;
    's', 'p':
      begin
        if not (O.Typ.IsSub(VmCore.tyBytes) or
          O.Typ.IsSub(VmText.tyByteArray)) then
          StructErr('argument for ''' + Code + ''' must be a bytes ' +
            'object');
        if not VmCore.GetBuffer(O, Buf) then
          StructErr('argument for ''' + Code + ''' must be a bytes ' +
            'object');
        Data := nil;
        SetLength(Data, Buf.Len);
        if Buf.Len > 0 then
          Move(Buf.P^, Data[0], Buf.Len);
        Result := Struct.Bytes(Data);
      end;
    else
      StructErr('bad char in struct format');
  end;
end;

{ a value that packs to zero bytes, for the fields after a failing
  one: C has zeroed the region and not written them yet }
function ZeroValue(Code: Char): Struct.TStructValue;
var
  Data: Struct.TByteArray;
begin
  case Code of
    '?': Result := Struct.Bool(False);
    'e', 'f', 'd': Result := Struct.Float(0);
    'c':
      begin
        Data := nil;
        SetLength(Data, 1);
        Data[0] := 0;
        Result := Struct.Bytes(Data);
      end;
    's', 'p': Result := Struct.Bytes(nil);
    else Result := Struct.Int(0);
  end;
end;

{ the values from Start, converted in the order of the format }
function ConvertAll(SS: TVmStruct; const A: TArgs; Start: Integer):
  Struct.TStructValues;
var
  Codes: TCharArray;
  Native: Boolean;
  I: Integer;
begin
  Result := nil;
  Codes := SS.Codes;
  Native := SS.Native;
  SetLength(Result, Length(Codes));
  for I := 0 to High(Codes) do
    Result[I] := ConvertValue(A.Arg(Start + I), Codes[I], Native);
end;

{ a value of an unpack call as a Python object }
function ValueToPython(const V: Struct.TStructValue): TRef;
var
  B: RawByteString;
begin
  case V.Kind of
    Struct.skInt:
      if V.Negative or (V.Bits <= UInt64(High(Int64))) then
        Result := VmCore.NewInt(Int64(V.Bits))
      else
        Result := VmCore.NewBig(BigNum.BigFromUInt64(V.Bits));
    Struct.skFloat:
      Result := VmCore.NewFloat(V.Float);
    Struct.skBytes:
      begin
        SetLength(B, Length(V.Bytes));
        if Length(V.Bytes) > 0 then
          Move(V.Bytes[0], B[1], Length(V.Bytes));
        Result := VmCore.NewBytes(B);
      end;
    Struct.skBool:
      Result := VmCore.NewBool(V.Bits <> 0);
    else
      Result := VmCore.None;
  end;
end;

{ the values of an unpack call as a tuple }
function ValuesTuple(const Values: Struct.TStructValues): TRef;
var
  Refs: TRefs;
  I: Integer;
begin
  SetLength(Refs, Length(Values));
  for I := 0 to High(Values) do
    Refs[I] := ValueToPython(Values[I]);
  Result := VmCore.NewTuple(Refs);
end;

{ Eng.PackValues with the errors of C }
function PackValuesOf(Eng: Struct.TStruct;
  const Values: Struct.TStructValues): Struct.TByteArray;
begin
  try
    Result := Eng.PackValues(Values);
  except
    on E: Struct.EStructOverflow do
      raise VmCore.OverflowErr(E.Message);
    on E: Struct.EStructError do
      StructErr(E.Message);
  end;
end;

{ Eng.Unpack with the errors of C }
function UnpackOf(Eng: Struct.TStruct;
  const Data: Struct.TByteArray): Struct.TStructValues;
begin
  try
    Result := Eng.Unpack(Data);
  except
    on E: Struct.EStructError do
      StructErr(E.Message);
  end;
end;

{ Eng.UnpackFrom with the errors of C; Locate does the boundary
  checks with the messages of Struct_unpack_from_impl }
function UnpackFromOf(Eng: Struct.TStruct;
  const Data: Struct.TByteArray; Offset: Int64): Struct.TStructValues;
begin
  try
    Result := Eng.UnpackFrom(Data, Offset);
  except
    on E: Struct.EStructError do
      StructErr(E.Message);
  end;
end;

{ cache_struct_converter: the compiled format of a format object,
  through the cache of the module state }
function CacheStruct(Fmt: TVmObj): TVmStruct;
var
  R: TRef;
  D: TVmDict;
begin
  if StructCache = nil then
    StructCache := VmCore.NewDict;
  D := TVmDict(VmCore.Ob(StructCache));
  R := D.Get(Fmt);
  if R <> nil then
    Exit(TVmStruct(VmCore.Ob(R)));
  R := VmCore.Call1(tyStruct, Fmt);
  if D.Count >= 100 then
    D.Clear;
  { the attempt to cache the result is ignored, as PyErr_Clear does }
  try
    D.Put(Fmt, VmCore.Ob(R));
  except
    on E: EVmError do ;
  end;
  Result := TVmStruct(VmCore.Ob(R));
end;

{ the boundary checks of s_pack_into; Offset becomes the position }
procedure CheckPackOffset(Size, Len: Int64; var Offset: Int64);
begin
  if Offset < 0 then
  begin
    if Offset + Size > 0 then
      StructErr(Format('no space to pack %d bytes at offset %d',
        [Size, Offset]));
    if Offset + Len < 0 then
      StructErr(Format('offset %d out of range for %d-byte buffer',
        [Offset, Len]));
    Inc(Offset, Len);
  end;
  if Len - Offset < Size then
    StructErr(Format('pack_into requires a buffer of at least %u ' +
      'bytes for packing %d bytes at offset %d (actual buffer size ' +
      'is %d)', [UInt64(Size) + UInt64(Offset), Size, Offset, Len]));
end;

{ s_pack: the values from Start, as a new bytes object }
function PackBytes(SS: TVmStruct; const A: TArgs; Start: Integer): TRef;
var
  Eng: Struct.TStruct;
  Values: Struct.TStructValues;
  Data: Struct.TByteArray;
  B: RawByteString;
begin
  Eng := EngOf(SS);
  if A.N - Start <> Eng.Count then
    StructErr(Format('pack expected %d items for packing (got %d)',
      [Eng.Count, A.N - Start]));
  Values := ConvertAll(SS, A, Start);
  Data := PackValuesOf(Eng, Values);
  SetLength(B, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], B[1], Length(Data));
  Result := VmCore.NewBytes(B);
end;

{ packs the values and moves the bytes to Dest }
procedure PackMove(Eng: Struct.TStruct;
  const Values: Struct.TStructValues; Dest: PByte);
var
  Data: Struct.TByteArray;
begin
  Data := PackValuesOf(Eng, Values);
  if Length(Data) > 0 then
    Move(Data[0], Dest^, Length(Data));
end;

{ s_pack_into: the buffer at Start, the offset at Start + 1, the
  values from Start + 2 }
function PackIntoBuffer(SS: TVmStruct; const A: TArgs;
  Start: Integer): TRef;
var
  Eng: Struct.TStruct;
  Buf: VmCore.TBufInfo;
  Offset: Int64;
  Codes: TCharArray;
  Values: Struct.TStructValues;
  Native: Boolean;
  I, J, N: Integer;
begin
  Eng := EngOf(SS);
  N := A.N - Start;
  if N <> Eng.Count + 2 then
  begin
    if N = 0 then
      StructErr('pack_into expected buffer argument')
    else if N = 1 then
      StructErr('pack_into expected offset argument')
    else
      StructErr(Format('pack_into expected %d items for packing ' +
        '(got %d)', [Eng.Count, N - 2]));
  end;
  { w*: a writable buffer }
  if not VmCore.GetBuffer(A.Arg(Start), Buf) or Buf.ReadOnly then
    raise VmCore.TypeErr('argument must be read-write bytes-like ' +
      'object, not ' + A.Arg(Start).Typ.Name);
  Offset := AsSsizeIndex(A.Arg(Start + 1));
  CheckPackOffset(Eng.Size, Buf.Len, Offset);
  { s_pack_internal memsets the whole region first }
  if Eng.Size > 0 then
    FillChar(Buf.P[Offset], Eng.Size, 0);
  Codes := SS.Codes;
  Native := SS.Native;
  SetLength(Values, Length(Codes));
  I := 0;
  while I < Length(Codes) do
  begin
    try
      Values[I] := ConvertValue(A.Arg(Start + 2 + I), Codes[I], Native);
    except
      on E: EVmError do
      begin
        { C has already written the fields before the failing value }
        for J := I to High(Codes) do
          Values[J] := ZeroValue(Codes[J]);
        PackMove(Eng, Values, Buf.P + Offset);
        raise;
      end;
    end;
    Inc(I);
  end;
  PackMove(Eng, Values, Buf.P + Offset);
  Result := VmCore.None;
end;

{ Struct_unpack_impl: the buffer must have exactly the size }
function UnpackExact(SS: TVmStruct; O: TVmObj): TRef;
var
  Eng: Struct.TStruct;
  Buf: VmCore.TBufInfo;
  Data: Struct.TByteArray;
begin
  Eng := EngOf(SS);
  if not VmCore.GetBuffer(O, Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      O.Typ.Name + '''');
  if Buf.Len <> Eng.Size then
    StructErr(Format('unpack requires a buffer of %d bytes', [Eng.Size]));
  SetLength(Data, Buf.Len);
  if Buf.Len > 0 then
    Move(Buf.P^, Data[0], Buf.Len);
  Result := ValuesTuple(UnpackOf(Eng, Data));
end;

{ Struct_unpack_from_impl }
function UnpackFromObj(SS: TVmStruct; BufferObj, OffsetObj: TVmObj): TRef;
var
  Eng: Struct.TStruct;
  Buf: VmCore.TBufInfo;
  Offset: Int64;
  Data: Struct.TByteArray;
begin
  Eng := EngOf(SS);
  if not VmCore.GetBuffer(BufferObj, Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      BufferObj.Typ.Name + '''');
  if OffsetObj <> nil then
    Offset := AsSsizeClinic(OffsetObj)
  else
    Offset := 0;
  SetLength(Data, Buf.Len);
  if Buf.Len > 0 then
    Move(Buf.P^, Data[0], Buf.Len);
  Result := ValuesTuple(UnpackFromOf(Eng, Data, Offset));
end;

{ Struct_iter_unpack }
function MakeIter(SS: TVmStruct; BufferObj: TVmObj): TRef;
var
  Eng: Struct.TStruct;
  Buf: VmCore.TBufInfo;
  It: TVmStructIter;
begin
  Eng := EngOf(SS);
  if Eng.Size = 0 then
    StructErr('cannot iteratively unpack with a struct of length 0');
  if not VmCore.GetBuffer(BufferObj, Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      BufferObj.Typ.Name + '''');
  if Buf.Len mod Eng.Size <> 0 then
    StructErr(Format('iterative unpacking requires a buffer of a ' +
      'multiple of %d bytes', [Eng.Size]));
  It := TVmStructIter.Create(tyStructIter);
  Result := It;
  It.So := SS;
  It.Buf := BufferObj;
  It.Index := 0;
  It.Track;
end;

{ ---- the methods of Struct ---- }

{ s_new: an empty Struct; the arguments are ignored, __init__ does
  the work }
function StructNew(T: TVmType; const A: TArgs): TRef;
var
  S: TVmStruct;
begin
  S := TVmStruct.Create(T);
  Result := S;
  S.Format := VmCore.None;
  S.Eng := nil;
  S.Codes := nil;
  S.NCodes := 0;
  S.Native := False;
  S.Track;
end;

{ Struct___init__: the format, a str (ascii) or a bytes object }
procedure StructInit(S: TVmObj; const A: TArgs);
var
  O: TObjs;
  F: TVmObj;
  R: TRef;
  SS: TVmStruct;
  Eng: Struct.TStruct;
begin
  O := UnpackKw('Struct', A, ['format'], 0, 1, 1);
  F := O[0];
  if F.Typ.IsSub(VmCore.tyStr) then
  begin
    R := VmText.EncodeStr(F, 'ascii', 'strict');
    F := VmCore.Ob(R);
  end;
  if not F.Typ.IsSub(VmCore.tyBytes) or
    F.Typ.IsSub(VmText.tyByteArray) then
    raise VmCore.TypeErr('Struct() argument 1 must be a str or bytes ' +
      'object, not ' + VmCore.TypeQualName(F.Typ));
  SS := TVmStruct(S);
  { Py_SETREF keeps the new format even when prepare_s fails, and
    the old codes with it }
  SS.Format := F;
  Eng := nil;
  try
    Eng := Struct.TStruct.Create(BytesToStr(TVmBytes(F).S));
  except
    on E: Struct.EStructError do
      StructErr(E.Message);
  end;
  SS.Eng.Free;
  SS.Eng := Eng;
  ScanFormat(TVmBytes(F).S, SS.Codes, SS.NCodes, SS.Native);
end;

{ s_get_format: the format bytes, decoded as UTF-8 }
function StructGetFormat(S: TVmObj): TRef;
var
  SS: TVmStruct;
begin
  SS := TVmStruct(S);
  if (SS.Format = nil) or (VmCore.Ob(SS.Format) = VmCore.NoneO) then
    { C reads the None as a bytes object here, which is undefined }
    raise VmCore.SystemErr('Struct.format of an uninitialized Struct');
  Result := VmText.DecodeBytes(TVmBytes(VmCore.Ob(SS.Format)).S,
    'utf-8', 'strict');
end;

{ s_get_size: -1 before __init__ }
function StructGetSize(S: TVmObj): TRef;
begin
  if TVmStruct(S).Eng = nil then
    Result := VmCore.NewInt(-1)
  else
    Result := VmCore.NewInt(TVmStruct(S).Eng.Size);
end;

{ s_pack }
function StructPackM(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Struct.pack() takes no keyword arguments');
  Result := PackBytes(TVmStruct(S), A, 0);
end;

{ s_pack_into }
function StructPackIntoM(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Struct.pack_into() takes no keyword ' +
      'arguments');
  Result := PackIntoBuffer(TVmStruct(S), A, 0);
end;

{ Struct.unpack }
function StructUnpackM(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Struct.unpack() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('Struct.unpack() takes exactly one ' +
      'argument (%d given)', [A.N]));
  Result := UnpackExact(TVmStruct(S), A.Arg(0));
end;

{ Struct.unpack_from }
function StructUnpackFromM(S: TVmObj; const A: TArgs): TRef;
var
  O: TObjs;
begin
  O := UnpackKw('unpack_from', A, ['buffer', 'offset'], 0, 1, 2);
  Result := UnpackFromObj(TVmStruct(S), O[0], O[1]);
end;

{ Struct.iter_unpack }
function StructIterUnpackM(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Struct.iter_unpack() takes no keyword ' +
      'arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('Struct.iter_unpack() takes exactly ' +
      'one argument (%d given)', [A.N]));
  Result := MakeIter(TVmStruct(S), A.Arg(0));
end;

{ s_sizeof: _PyObject_SIZE of the type plus sizeof(formatcode) for
  every code and the end mark }
function StructSizeOfM(S: TVmObj; const A: TArgs): TRef;
var
  SS: TVmStruct;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Struct.__sizeof__() takes no keyword ' +
      'arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('Struct.__sizeof__() takes no ' +
      'arguments (%d given)', [A.N]));
  SS := TVmStruct(S);
  NeedEng(SS);
  Result := VmCore.NewInt(56 + 32 * (SS.NCodes + 1));
end;

{ ---- the unpack_iterator ---- }

{ unpackiter_iternext }
function StructIterNext(S: TVmObj): TRef;
var
  It: TVmStructIter;
  SS: TVmStruct;
  Eng: Struct.TStruct;
  Buf: VmCore.TBufInfo;
  Data: Struct.TByteArray;
begin
  It := TVmStructIter(S);
  if It.So = nil then
    Exit(nil);
  SS := TVmStruct(VmCore.Ob(It.So));
  Eng := SS.Eng;
  if not VmCore.GetBuffer(VmCore.Ob(It.Buf), Buf) then
    raise VmCore.SystemErr('unpack_iterator lost its buffer');
  if (It.Index >= Buf.Len) or (It.Index + Eng.Size > Buf.Len) then
  begin
    { exhausted; the second check cannot happen in C, where a resize
      of the buffer is refused while the iterator holds it }
    It.So := nil;
    It.Buf := nil;
    Exit(nil);
  end;
  SetLength(Data, Eng.Size);
  Move(Buf.P[It.Index], Data[0], Eng.Size);
  Result := ValuesTuple(UnpackOf(Eng, Data));
  Inc(It.Index, Eng.Size);
end;

{ unpackiter_len }
function StructIterLenHint(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmStructIter;
  Buf: VmCore.TBufInfo;
  Len: Int64;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('unpack_iterator.__length_hint__() takes no ' +
      'keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('unpack_iterator.__length_hint__() ' +
      'takes no arguments (%d given)', [A.N]));
  It := TVmStructIter(S);
  if It.So = nil then
    Len := 0
  else
  begin
    if not VmCore.GetBuffer(VmCore.Ob(It.Buf), Buf) then
      raise VmCore.SystemErr('unpack_iterator lost its buffer');
    Len := (Buf.Len - It.Index) div
      TVmStruct(VmCore.Ob(It.So)).Eng.Size;
  end;
  Result := VmCore.NewInt(Len);
end;

{ ---- the module functions ---- }

{ pack }
function ModPack(S: TVmObj; const A: TArgs): TRef;
var
  SS: TVmStruct;
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw('_struct.pack', A);
  if A.N = 0 then
    raise VmCore.TypeErr('missing format argument');
  SS := CacheStruct(A.Arg(0));
  Result := PackBytes(SS, A, 1);
end;

{ pack_into }
function ModPackInto(S: TVmObj; const A: TArgs): TRef;
var
  SS: TVmStruct;
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw('_struct.pack_into', A);
  if A.N = 0 then
    raise VmCore.TypeErr('missing format argument');
  SS := CacheStruct(A.Arg(0));
  Result := PackIntoBuffer(SS, A, 1);
end;

{ unpack }
function ModUnpack(S: TVmObj; const A: TArgs): TRef;
begin
  Result := UnpackExact(CacheStruct(A.Arg(0)), A.Arg(1));
end;

{ unpack_from }
function ModUnpackFrom(S: TVmObj; const A: TArgs): TRef;
var
  O: TObjs;
begin
  O := UnpackKw('unpack_from', A, ['format', 'buffer', 'offset'],
    1, 2, 3);
  Result := UnpackFromObj(CacheStruct(O[0]), O[1], O[2]);
end;

{ iter_unpack }
function ModIterUnpack(S: TVmObj; const A: TArgs): TRef;
begin
  Result := MakeIter(CacheStruct(A.Arg(0)), A.Arg(1));
end;

{ calcsize }
function ModCalcsize(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(EngOf(CacheStruct(A.Arg(0))).Size);
end;

{ _clearcache }
function ModClearCache(S: TVmObj; const A: TArgs): TRef;
begin
  StructCache := nil;
  Result := VmCore.None;
end;

{ ---- the module ---- }

function MakeStruct: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_struct');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(Doc([
      'Functions to convert between Python values and C structs.',
      'Python bytes objects are used to hold the data representing the C' +
      ' struct',
      'and also as format strings (explained below) to describe the' +
      ' layout of data',
      'in the C struct.',
      '',
      'The optional first format char indicates byte order, size and' +
      ' alignment:',
      '  @: native order, size & alignment (default)',
      '  =: native order, std. size & alignment',
      '  <: little-endian, std. size & alignment',
      '  >: big-endian, std. size & alignment',
      '  !: same as >',
      '',
      'The remaining chars indicate types of args and must match exactly;',
      'these can be preceded by a decimal repeat count:',
      '  x: pad byte (no data); c:char; b:signed byte; B:unsigned byte;',
      '  ?: _Bool (requires C99; if not available, char is used instead)',
      '  h:short; H:unsigned short; i:int; I:unsigned int;',
      '  l:long; L:unsigned long; f:float; d:double; e:half-float.',
      'Special cases (preceding decimal count indicates length):',
      '  s:string (array of char); p: pascal string (with count byte).',
      'Special cases (only available in native format):',
      '  n:ssize_t; N:size_t;',
      '  P:an integer type that is wide enough to hold a pointer.',
      'Special case (not in native mode unless ''long long'' in platform' +
      ' C):',
      '  q:long long; Q:unsigned long long',
      'Whitespace between formats is ignored.',
      '',
      'The variable struct.error is an exception raised on errors.',
      ''
    ]))));
  AddModFunc(Mo, 'pack', @ModPack, mkAny, 0, -1, Doc([
        'pack(format, v1, v2, ...) -> bytes',
        '',
        'Return a bytes object containing the values v1, v2, ... packed' +
        ' according',
        'to the format string.  See help(struct) for more on format' +
        ' strings.'
      ]));
  AddModFunc(Mo, 'pack_into', @ModPackInto, mkAny, 0, -1, Doc([
        'pack_into(format, buffer, offset, v1, v2, ...)',
        '',
        'Pack the values v1, v2, ... according to the format string and' +
        ' write',
        'the packed bytes into the writable buffer buf starting at offset. ' +
        ' Note',
        'that the offset is a required argument.  See help(struct) for more',
        'on format strings.'
      ]));
  AddModFunc(Mo, 'unpack', @ModUnpack, mkPos, 2, 2, Doc([
        'unpack($module, format, buffer, /)',
        '--',
        '',
        'Return a tuple containing values unpacked according to the format' +
        ' string.',
        '',
        'The buffer''s size in bytes must be calcsize(format).',
        '',
        'See help(struct) for more on format strings.'
      ]));
  AddModFunc(Mo, 'unpack_from', @ModUnpackFrom, mkAny, 0, -1, Doc([
        'unpack_from($module, format, /, buffer, offset=0)',
        '--',
        '',
        'Return a tuple containing values unpacked according to the format' +
        ' string.',
        '',
        'The buffer''s size, minus offset, must be at least' +
        ' calcsize(format).',
        '',
        'See help(struct) for more on format strings.'
      ]));
  AddModFunc(Mo, 'iter_unpack', @ModIterUnpack, mkPos, 2, 2, Doc([
        'iter_unpack($module, format, buffer, /)',
        '--',
        '',
        'Return an iterator yielding tuples unpacked from the given bytes.',
        '',
        'The bytes are unpacked according to the format string, like',
        'a repeated invocation of unpack_from().',
        '',
        'Requires that the bytes length be a multiple of the format struct' +
        ' size.'
      ]));
  AddModFunc(Mo, 'calcsize', @ModCalcsize, mkOne, 1, 1, Doc([
        'calcsize($module, format, /)',
        '--',
        '',
        'Return size in bytes of the struct described by the format string.'
      ]));
  AddModFunc(Mo, '_clearcache', @ModClearCache, mkNoArgs, 0, 0, Doc([
        '_clearcache($module, /)',
        '--',
        '',
        'Clear the internal cache.'
      ]));
  D.PutS('Struct', tyStruct);
  D.PutS('error', exStructError);
  Result := M;
end;

procedure InitModStruct;
var
  T: TVmType;
  N: TVmNative;
  G: TVmObj;
begin
  { struct.error, an exception like any other }
  exStructError := VmCore.NewStatic('struct.error', VmCore.exException,
    TVmExc, [tfBase, tfDict]);
  VmCore.ReadyType(exStructError);

  { _struct.Struct }
  tyStruct := VmCore.NewStatic('_struct.Struct', nil, TVmStruct,
    [tfBase, tfWeak, tfImmutable]);
  T := tyStruct;
  T.S[sNew] := @StructNew;
  T.S[sInit] := @StructInit;
  VmCore.AddGet(T, 'format', @StructGetFormat, nil);
  G := T.Dict.GetS('format');
  if G is TVmGetSet then
    TVmGetSet(G).Doc := 'struct format string';
  VmCore.AddGet(T, 'size', @StructGetSize, nil);
  G := T.Dict.GetS('size');
  if G is TVmGetSet then
    TVmGetSet(G).Doc := 'struct size in bytes';
  N := VmCore.AddMethod(T, 'pack', @StructPackM, mkAny);
  N.Doc := Doc([
      'S.pack(v1, v2, ...) -> bytes',
      '',
      'Return a bytes object containing values v1, v2, ... packed' +
      ' according',
      'to the format string S.format.  See help(struct) for more on' +
      ' format',
      'strings.'
    ]);
  N := VmCore.AddMethod(T, 'pack_into', @StructPackIntoM, mkAny);
  N.Doc := Doc([
      'S.pack_into(buffer, offset, v1, v2, ...)',
      '',
      'Pack the values v1, v2, ... according to the format string' +
      ' S.format',
      'and write the packed bytes into the writable buffer buf starting' +
      ' at',
      'offset.  Note that the offset is a required argument.  See',
      'help(struct) for more on format strings.'
    ]);
  N := VmCore.AddMethod(T, 'unpack', @StructUnpackM, mkAny);
  N.Doc := Doc([
      'unpack($self, buffer, /)',
      '--',
      '',
      'Return a tuple containing unpacked values.',
      '',
      'Unpack according to the format string Struct.format. The buffer''s' +
      ' size',
      'in bytes must be Struct.size.',
      '',
      'See help(struct) for more on format strings.'
    ]);
  N := VmCore.AddMethod(T, 'unpack_from', @StructUnpackFromM, mkAny);
  N.Doc := Doc([
      'unpack_from($self, /, buffer, offset=0)',
      '--',
      '',
      'Return a tuple containing unpacked values.',
      '',
      'Values are unpacked according to the format string Struct.format.',
      '',
      'The buffer''s size in bytes, starting at position offset, must be',
      'at least Struct.size.',
      '',
      'See help(struct) for more on format strings.'
    ]);
  N := VmCore.AddMethod(T, 'iter_unpack', @StructIterUnpackM, mkAny);
  N.Doc := Doc([
      'iter_unpack($self, buffer, /)',
      '--',
      '',
      'Return an iterator yielding tuples.',
      '',
      'Tuples are unpacked from the given bytes source, like a repeated',
      'invocation of unpack_from().',
      '',
      'Requires that the bytes length be a multiple of the struct size.'
    ]);
  N := VmCore.AddMethod(T, '__sizeof__', @StructSizeOfM, mkAny);
  N.Doc := Doc([
      'S.__sizeof__() -> size of S in memory, in bytes'
    ]);
  T.Doc := Doc([
    'Struct(fmt) --> compiled struct object',
    '',
    ''
  ]);
  VmCore.ReadyType(T);

  { _struct.unpack_iterator; it is not in the module }
  tyStructIter := VmCore.NewStatic('_struct.unpack_iterator', nil,
    TVmStructIter, [tfImmutable]);
  T := tyStructIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StructIterNext;
  N := VmCore.AddMethod(T, '__length_hint__', @StructIterLenHint, mkAny);
  VmCore.ReadyType(T);
end;

{ ---- marshal ---- }

const
  { MAX_MARSHAL_STACK_DEPTH of marshal.c }
  MARSHAL_MAX_DEPTH = 2000;

{ an object as a constant of PyCodes, for the writer of Marshal: the
  types that w_object and w_complex_object of marshal.c write, with
  the exact type checks of C; anything else is unmarshallable. Depth
  is the nesting of the object, as p->depth of C counts it. }
function ConstOf(O: TVmObj; Depth: Integer): TPyConst;
var
  Items: TPyConstArray;
  I, N: Integer;
  T: TVmTuple;
  L: TVmList;
  D: TVmDict;
  S: TVmSet;
  K: TVmObj;
  Pos: Int64;
  Int: TVmInt;
  B: TBufInfo;
  Bytes: RawByteString;
begin
  Inc(Depth);
  if Depth > MARSHAL_MAX_DEPTH then
    raise VmCore.ValueErr('object too deeply nested to marshal');
  if O = VmCore.NoneO then
    Exit(PyCodes.ConstNone);
  if O = VmCore.Ob(VmCore.exStopIteration) then
  begin
    Result := Default(TPyConst);
    Result.Kind := pcStopIteration;
    Exit;
  end;
  if O = VmCore.EllipsisO then
    Exit(PyCodes.ConstEllipsis);
  if O.Typ = VmCore.tyBool then
    Exit(PyCodes.ConstBool(O = VmCore.TrueO));
  if O.Typ = VmCore.tyInt then
  begin
    Int := TVmInt(O);
    if Int.IsBig then
    begin
      Result := Default(TPyConst);
      Result.Kind := pcInt;
      Result.Text := BigNum.BigToString(Int.Big);
    end
    else
      Result := PyCodes.ConstInt(Int.V);
    Exit;
  end;
  if O.Typ = VmCore.tyFloat then
    Exit(PyCodes.ConstFloat(TVmFloat(O).V));
  if O.Typ = VmNum.tyComplex then
    Exit(PyCodes.ConstComplex(TVmComplex(O).Re, TVmComplex(O).Im));
  if O.Typ = VmCore.tyBytes then
    Exit(PyCodes.ConstBytes(TVmBytes(O).S));
  if O.Typ = VmCore.tyStr then
    Exit(PyCodes.ConstStr(TVmStr(O).S));
  if O.Typ = VmCore.tyTuple then
  begin
    T := TVmTuple(O);
    SetLength(Items, T.Count);
    for I := 0 to T.Count - 1 do
      Items[I] := ConstOf(T.Item(I), Depth);
    Exit(PyCodes.ConstTuple(Items));
  end;
  if O.Typ = VmCore.tyList then
  begin
    L := TVmList(O);
    SetLength(Items, L.Count);
    for I := 0 to L.Count - 1 do
      Items[I] := ConstOf(VmCore.Ob(L.A[I]), Depth);
    Exit(PyCodes.ConstItems(pcList, Items));
  end;
  if O.Typ = VmCore.tyDict then
  begin
    D := TVmDict(O);
    N := 0;
    SetLength(Items, D.Count * 2);
    for I := 0 to D.EntryCount - 1 do
      if D.Entries[I].Key <> nil then
      begin
        Items[N] := ConstOf(VmCore.Ob(D.Entries[I].Key), Depth);
        Items[N + 1] := ConstOf(VmCore.Ob(D.Entries[I].Value), Depth);
        Inc(N, 2);
      end;
    SetLength(Items, N);
    Exit(PyCodes.ConstItems(pcDict, Items));
  end;
  if (O.Typ = VmSeq.tySet) or (O.Typ = VmSeq.tyFrozenSet) then
  begin
    S := TVmSet(O);
    N := 0;
    Pos := 0;
    SetLength(Items, S.Used);
    while S.Next(Pos, K) do
    begin
      Items[N] := ConstOf(K, Depth);
      Inc(N);
    end;
    SetLength(Items, N);
    if O.Typ = VmSeq.tyFrozenSet then
      Exit(PyCodes.ConstFrozenSet(Items));
    Exit(PyCodes.ConstItems(pcSet, Items));
  end;
  if O is TVmCode then
    Exit(PyCodes.ConstCode(TVmCode(O).Code.Clone));
  { any other buffer object is written as a bytes object; a buffer
    that refuses, C replaces with the unmarshallable error }
  try
    if VmCore.GetBuffer(O, B) then
    begin
      SetLength(Bytes, B.Len);
      if B.Len > 0 then
        Move(B.P^, Bytes[1], B.Len);
      Exit(PyCodes.ConstBytes(Bytes));
    end;
  except
    on E: EVmError do
      raise VmCore.ValueErr('unmarshallable object');
  end;
  raise VmCore.ValueErr('unmarshallable object');
end;

{ _PyLong_AsInt: an int that fits a C int, by index if it is not one }
function AsCInt(O: TVmObj): Integer;
var
  R: TRef;
  Int: TVmInt;
begin
  R := VmCore.Index(O);
  Int := TVmInt(VmCore.Ob(R));
  if Int.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  if (Int.V > 2147483647) or (Int.V < -2147483648) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Integer(Int.V);
end;

{ PyNumber_AsSsize_t with ValueError on overflow }
function AsSsizeValueErr(O: TVmObj): Int64;
var
  R: TRef;
  Int: TVmInt;
begin
  R := VmCore.Index(O);
  Int := TVmInt(VmCore.Ob(R));
  if Int.IsBig then
    raise VmCore.ValueErr('cannot fit ''int'' into an index-sized ' +
      'integer');
  Result := Int.V;
end;

type
  { the file of a load call as a stream: every read calls the
    readinto method of the file for exactly the bytes needed, as
    r_string of marshal.c does, with a memoryview over a bytearray as
    the buffer. A short read is returned, not raised, so that the
    reader gives its own EOF text at the start of an object; after a
    short read no further readinto call is made, and the read buffer
    of TStream, which asks for the rest, gets 0 and raises
    EReadError, which the load call turns into the EOF text of
    r_string. The size is not known, so Seek from the end reports a
    huge size and the length check of the reader never fires. }
  TPyReadStream = class(TStream)
  private
    FFile: TRef;
    FPos: Int64;
    FShort: Boolean;
  public
    constructor Create(AFile: TVmObj);
    function Read(var Buffer; Count: LongInt): Integer; override;
    function Write(const Buffer; Count: LongInt): Integer; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
      override;
  end;

constructor TPyReadStream.Create(AFile: TVmObj);
begin
  inherited Create;
  FFile := AFile;
  FPos := 0;
  FShort := False;
end;

function TPyReadStream.Read(var Buffer; Count: LongInt): Integer;
var
  BA, MV, R: TRef;
  Z: RawByteString;
  V: Int64;
  B: TBufInfo;
begin
  if (Count <= 0) or FShort then
    Exit(0);
  SetLength(Z, Count);
  FillChar(Z[1], Count, 0);
  BA := VmText.NewByteArray(Z);
  MV := VmText.NewMemoryView(VmCore.Ob(BA));
  R := VmCore.CallMethod(VmCore.Ob(FFile), 'readinto',
    [VmCore.Ob(MV)]);
  V := AsSsizeValueErr(VmCore.Ob(R));
  if V > Count then
    raise VmCore.ValueErr(Format('read() returned too much data: ' +
      '%d bytes requested, %d returned', [Count, V]));
  if V < 0 then
    V := 0;
  if (V > 0) and VmCore.GetBuffer(VmCore.Ob(BA), B) then
  begin
    Move(B.P^, Buffer, V);
    FPos := FPos + V;
  end;
  if V < Count then
    FShort := True;
  Result := V;
end;

function TPyReadStream.Write(const Buffer; Count: LongInt): Integer;
begin
  Result := 0;
end;

function TPyReadStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
const
  FAKE_SIZE = Int64($7FFFFFFFFFFFF000);
begin
  case Ord(Origin) of
    0: FPos := Offset;
    1: FPos := FPos + Offset;
  else
    { soFromEnd, only ever asked with Offset 0 by the size getter }
    Exit(FAKE_SIZE + Offset);
  end;
  Result := FPos;
end;

{ all_name_chars(s): true iff s matches [a-zA-Z0-9_]* }
function NameChars(const S: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if not (C in ['a'..'z', 'A'..'Z', '0'..'9', '_']) then
      Exit(False);
  end;
  Result := True;
end;

{ a constant of PyCodes as an object, as VmFunc.ConstObj does it,
  which is private to VmFunc. A name-like string comes back interned,
  as the constants of a code object do; C interns only what the data
  says was interned, which the constant cannot carry. }
function ObjOfConst(const C: TPyConst): TRef;

  function ItemsOf(const Items: TPyConstArray): TRefs;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(Items));
    for I := 0 to High(Items) do
      Result[I] := ObjOfConst(Items[I]);
  end;

var
  Items: TRefs;
  I: Integer;
  S: TVmSet;
begin
  Result := nil;
  case C.Kind of
    pcNone:
      Result := VmCore.NoneO;
    pcEllipsis:
      Result := VmCore.EllipsisO;
    pcBool:
      Result := VmCore.NewBool(C.Bool);
    pcInt:
      Result := VmNum.IntFromText(C.Text, 10);
    pcFloat:
      Result := VmCore.NewFloat(C.Num);
    pcComplex:
      Result := VmNum.NewComplex(C.Num, C.Imag);
    pcStr:
      if NameChars(C.Text) then
        Result := VmCore.Intern(C.Text)
      else
        Result := VmCore.NewStr(C.Text);
    pcBytes:
      Result := VmCore.NewBytes(C.Text);
    pcTuple:
      Result := VmCore.NewTuple(ItemsOf(C.Items));
    pcList:
      Result := VmCore.ListOf(ItemsOf(C.Items));
    pcSet, pcFrozenSet:
      begin
        Result := VmSeq.NewSet(C.Kind = pcFrozenSet);
        S := TVmSet(VmCore.Ob(Result));
        Items := ItemsOf(C.Items);
        for I := 0 to High(Items) do
          S.Add(VmCore.Ob(Items[I]));
      end;
    pcDict:
      begin
        Result := VmCore.NewDict;
        Items := ItemsOf(C.Items);
        I := 0;
        while I + 1 < Length(Items) do
        begin
          VmCore.DictOf(Result).Put(VmCore.Ob(Items[I]),
            VmCore.Ob(Items[I + 1]));
          Inc(I, 2);
        end;
      end;
    pcCode:
      Result := VmFunc.NewCode(C.Code.Clone, True);
    pcStopIteration:
      Result := VmCore.exStopIteration;
  end;
end;

{ the UnicodeDecodeError of a failed UTF-8 decode of a string field,
  with the five arguments of C. The message of the Codecs error
  carries the encoding, the bad byte and the reason, and the error
  its positions; the object argument is rebuilt from them, so it is
  not the field itself, but the text of the exception is CPython's }
function DecodeErrorOf(E: Codecs.ECodecsUnicodeDecodeError): EVmError;
var
  Msg, Enc, Reason: string;
  P, Q, Bad: Integer;
  A: TRefs;
  R: TRef;
  B: RawByteString;
begin
  Msg := E.Message;
  { the encoding stands between the first two quotes }
  P := Pos('''', Msg);
  Q := Pos('''', Copy(Msg, P + 1, MaxInt));
  Enc := Copy(Msg, P + 1, Q - 1);
  { the reason stands behind the last colon }
  P := Length(Msg);
  while (P > 1) and (Msg[P] <> ':') do
    Dec(P);
  Reason := Copy(Msg, P + 2, MaxInt);
  { the object: enough bytes for the positions, with the bad byte
    that the message names, at its place }
  SetLength(B, E.EndPos);
  if (E.EndPos > E.StartPos) and (E.StartPos >= 0) then
  begin
    Bad := 0;
    P := Pos('0x', Msg);
    if P > 0 then
      Bad := StrToInt('$' + Copy(Msg, P + 2, 2));
    if E.StartPos < Length(B) then
      B[E.StartPos + 1] := Chr(Bad);
  end;
  SetLength(A, 5);
  A[0] := VmCore.NewStr(Enc);
  A[1] := VmCore.NewBytes(B);
  A[2] := VmCore.NewInt(E.StartPos);
  A[3] := VmCore.NewInt(E.EndPos);
  A[4] := VmCore.NewStr(Reason);
  R := VmCore.CallRefs(VmCore.exUnicodeDecodeError, A);
  Result := VmCore.ErrExc(VmCore.Ob(R));
end;

{ marshal.dumps_impl }
function ModDumps(S: TVmObj; const A: TArgs): TRef;
var
  C: TPyConst;
  Ver: Integer;
  Data: RawByteString;
begin
  Ver := Marshal.MARSHAL_VERSION;
  if A.N > 1 then
    Ver := AsCInt(A.Arg(1));
  C := ConstOf(A.Arg(0), 0);
  try
    Data := Marshal.Dumps(C, Ver);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  Result := VmCore.NewBytes(Data);
end;

{ marshal_dump_impl: the bytes first, then file.write(bytes), whose
  result is the result of the call }
function ModDump(S: TVmObj; const A: TArgs): TRef;
var
  C: TPyConst;
  Ver: Integer;
  Data: RawByteString;
  B: TRef;
begin
  Ver := Marshal.MARSHAL_VERSION;
  if A.N > 2 then
    Ver := AsCInt(A.Arg(2));
  C := ConstOf(A.Arg(0), 0);
  try
    Data := Marshal.Dumps(C, Ver);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
  end;
  B := VmCore.NewBytes(Data);
  Result := VmCore.CallMethod(A.Arg(1), 'write', [VmCore.Ob(B)]);
end;

{ marshal_loads_impl }
function ModLoads(S: TVmObj; const A: TArgs): TRef;
var
  B: TBufInfo;
  Data: RawByteString;
  C: TPyConst;
begin
  if not VmCore.GetBuffer(A.Arg(0), B) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      A.Arg(0).Typ.Name + '''');
  SetLength(Data, B.Len);
  if B.Len > 0 then
    Move(B.P^, Data[1], B.Len);
  try
    C := Marshal.Loads(Data);
  except
    on E: EPyError do
      raise VmExc.FromPascal(E);
    on E: Codecs.ECodecsUnicodeDecodeError do
      raise DecodeErrorOf(E);
  end;
  Result := ObjOfConst(C);
end;

{ marshal_load }
function ModLoad(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  Ro: TVmObj;
  Stream: TPyReadStream;
  C: TPyConst;
begin
  { the read(0) probe of marshal_load: the object must have a read
    method that returns bytes }
  R := VmCore.CallMethod(A.Arg(0), 'read',
    [VmCore.Ob(VmCore.NewInt(0))]);
  Ro := VmCore.Ob(R);
  if not Ro.Typ.IsSub(VmCore.tyBytes) then
    raise VmCore.TypeErr('file.read() returned not bytes but ' +
      Copy(Ro.Typ.Name, 1, 100));
  Stream := TPyReadStream.Create(A.Arg(0));
  try
    try
      C := Marshal.Load(Stream);
    except
      on E: EPyError do
        raise VmExc.FromPascal(E);
      { a short read inside an object: the read buffer of TStream
        asked for the rest, got 0 and raised EReadError; r_string of
        C gives this text }
      on E: EReadError do
        raise VmExc.FromPascal(
          EPyEOFError.Create('EOF read where not expected'));
      on E: Codecs.ECodecsUnicodeDecodeError do
        raise DecodeErrorOf(E);
    end;
  finally
    Stream.Free;
  end;
  Result := ObjOfConst(C);
end;

function MakeMarshal: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('marshal');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(Doc([
    'This module contains functions that can read and write Python ' +
    'values in',
    'a binary format. The format is specific to Python, but ' +
    'independent of',
    'machine architecture issues.',
    '',
    'Not all Python object types are supported; in general, only ' +
    'objects',
    'whose value is independent from a particular invocation of ' +
    'Python can be',
    'written and read by this module. The following types are ' +
    'supported:',
    'None, integers, floating-point numbers, strings, bytes, ' +
    'bytearrays,',
    'tuples, lists, sets, dictionaries, and code objects, where it',
    'should be understood that tuples, lists and dictionaries are ' +
    'only',
    'supported as long as the values contained therein are ' +
    'themselves',
    'supported; and recursive lists and dictionaries should not be ' +
    'written',
    '(they will cause infinite loops).',
    '',
    'Variables:',
    '',
    'version -- indicates the format that the module uses. Version ' +
    '0 is the',
    '    historical format, version 1 shares interned strings and ' +
    'version 2',
    '    uses a binary format for floating-point numbers.',
    '    Version 3 shares common object references (New in version ' +
    '3.4).',
    '',
    'Functions:',
    '',
    'dump() -- write value to a file',
    'load() -- read value from a file',
    'dumps() -- marshal value as a bytes object',
    'loads() -- read value from a bytes-like object']))));
  D.PutS('version', VmCore.Ob(VmCore.NewInt(Marshal.MARSHAL_VERSION)));
  AddModFunc(Mo, 'dump', @ModDump, mkPos, 2, 3, Doc([
    'dump($module, value, file, version=version, /)', '--', '',
    'Write the value on the open file.', '',
    '  value', '    Must be a supported type.',
    '  file', '    Must be a writeable binary file.',
    '  version', '    Indicates the data format that dump should use.',
    '',
    'If the value has (or contains an object that has) an ' +
    'unsupported type, a',
    'ValueError exception is raised - but garbage data will also be ' +
    'written',
    'to the file. The object will not be properly read back by ' +
    'load().']));
  AddModFunc(Mo, 'load', @ModLoad, mkOne, 1, 1, Doc([
    'load($module, file, /)', '--', '',
    'Read one value from the open file and return it.', '',
    '  file', '    Must be readable binary file.', '',
    'If no valid value is read (e.g. because the data has a ' +
    'different Python',
    'version''s incompatible marshal format), raise EOFError, ' +
    'ValueError or',
    'TypeError.', '',
    'Note: If an object containing an unsupported type was ' +
    'marshalled with',
    'dump(), load() will substitute None for the unmarshallable ' +
    'type.']));
  AddModFunc(Mo, 'dumps', @ModDumps, mkPos, 1, 2, Doc([
    'dumps($module, value, version=version, /)', '--', '',
    'Return the bytes object that would be written to a file by ' +
    'dump(value, file).', '',
    '  value', '    Must be a supported type.',
    '  version', '    Indicates the data format that dumps should ' +
    'use.', '',
    'Raise a ValueError exception if value has (or contains an ' +
    'object that has) an',
    'unsupported type.']));
  AddModFunc(Mo, 'loads', @ModLoads, mkOne, 1, 1, Doc([
    'loads($module, bytes, /)', '--', '',
    'Convert the bytes-like object to a value.', '',
    'If no valid value is found, raise EOFError, ValueError or ' +
    'TypeError.  Extra',
    'bytes in the input are ignored.']));
  Result := M;
end;

{ ---- _random ---- }

type
  { RandomObject of _randommodule.c: the MT19937 state and the index.
    The gauss fields of the RandomX state are not used: they belong
    to the Random class of Lib/random.py, not to the C type }
  TVmRandom = class(TVmObj)
  public
    State: RandomX.TRandomState;
  end;

var
  tyRandom: TVmType;

{ RandomX raises its own errors with CPython's messages; they become
  the Python exceptions here }
function RandomErrorOf(E: RandomX.ERandomError): EVmError;
begin
  if E is RandomX.ERandomIndexError then
    Exit(VmCore.ErrOf(VmCore.exIndexError, E.Message));
  if E is RandomX.ERandomTypeError then
    Exit(VmCore.ErrOf(VmCore.exTypeError, E.Message));
  if E is RandomX.ERandomZeroDivisionError then
    Exit(VmCore.ErrOf(VmCore.exZeroDivisionError, E.Message));
  if E is RandomX.ERandomNotImplementedError then
    Exit(VmCore.ErrOf(VmCore.exNotImplementedError, E.Message));
  Result := VmCore.ErrOf(VmCore.exValueError, E.Message);
end;

{ the 32-bit words of a non-negative number, least significant
  first, as random_seed of C chunks the absolute value: keyused is
  1 for zero, else (bits - 1) / 32 + 1 }
function WordsOfBig(const B: BigNum.TBigNum): RandomX.TUInt32Array;
var
  Bits, KeyUsed, I: Integer;
begin
  Result := nil;
  Bits := BigNum.BigBitLength(B);
  if Bits = 0 then
    KeyUsed := 1
  else
    KeyUsed := (Bits - 1) div 32 + 1;
  SetLength(Result, KeyUsed);
  for I := 0 to KeyUsed - 1 do
    if I < Length(B.Limbs) then
      Result[I] := B.Limbs[I]
    else
      Result[I] := 0;
end;

{ the absolute value of an int as a big number; PyNumber_Absolute
  and the int.__abs__ that random_seed calls for an int subclass
  both compute this, whatever __abs__ the subclass may override }
function AbsBigOf(Int: TVmInt): BigNum.TBigNum;
begin
  if Int.IsBig then
    Exit(BigNum.BigAbs(Int.Big));
  if Int.V >= 0 then
    Exit(BigNum.BigFromInt64(Int.V));
  if Int.V = Low(Int64) then
    Exit(BigNum.BigFromUInt64(UInt64(1) shl 63));
  Exit(BigNum.BigFromInt64(-Int.V));
end;

{ random_seed_time_pid of C, the fallback when the operating
  system's entropy fails: the system clock, 0 for the process id
  (as C has on a platform without getpid) and the monotonic clock }
procedure SeedTimePid(Rnd: TVmRandom);
var
  Key: array[0..4] of UInt32;
  D: Double;
  Secs: Int64;
  Tick: UInt64;
begin
  D := (Now - 25569.0) * 86400.0;
  Secs := Trunc(D);
  Key[0] := UInt32(Secs and $FFFFFFFF);
  Key[1] := UInt32(Trunc((D - Secs) * 1000000000.0));
  Key[2] := 0;
  Tick := GetTickCount64;
  Key[3] := UInt32(Tick and $FFFFFFFF);
  Key[4] := UInt32(Tick shr 32);
  RandomX.SeedByWords(Rnd.State, Key);
end;

{ random_seed of C: the argument becomes the words that
  init_by_array takes. Arg is nil when no argument was given }
procedure SeedOf(Rnd: TVmRandom; Arg: TVmObj);
var
  B: BigNum.TBigNum;
  H: Int64;
begin
  if (Arg = nil) or (Arg = VmCore.NoneO) then
  begin
    try
      RandomX.SeedNone(Rnd.State);
    except
      on E: Exception do
        SeedTimePid(Rnd);
    end;
    Exit;
  end;
  if Arg.Typ.IsSub(VmCore.tyInt) then
    { exact ints and int subclasses alike: the absolute value }
    B := AbsBigOf(TVmInt(Arg))
  else
  begin
    { any other object: PyLong_FromSize_t((size_t)hash), the bits
      of the hash read as an unsigned number }
    H := VmCore.HashOf(Arg);
    B := BigNum.BigFromUInt64(UInt64(H));
  end;
  RandomX.SeedByWords(Rnd.State, WordsOfBig(B));
end;

{ PyLong_AsUnsignedLong: an int or int subclass, no __index__;
  negative and too large are overflow, and the value is read
  modulo 2^64 }
function AsULong(O: TVmObj): UInt64;
var
  Int: TVmInt;
  L: Integer;
begin
  if not O.Typ.IsSub(VmCore.tyInt) then
    raise VmCore.TypeErr('an integer is required');
  Int := TVmInt(O);
  if not Int.IsBig then
  begin
    if Int.V < 0 then
      raise VmCore.OverflowErr(
        'can''t convert negative value to unsigned int');
    Exit(UInt64(Int.V));
  end;
  if Int.Big.Negative then
    raise VmCore.OverflowErr(
      'can''t convert negative value to unsigned int');
  L := Length(Int.Big.Limbs);
  if L > 2 then
    raise VmCore.OverflowErr(
      'Python int too large to convert to C unsigned long');
  Result := 0;
  if L >= 1 then
    Result := UInt64(Int.Big.Limbs[0]);
  if L = 2 then
    Result := Result or (UInt64(Int.Big.Limbs[1]) shl 32);
end;

{ PyLong_AsLong: an int that fits a C long, by __index__ if it is
  not one }
function AsLong(O: TVmObj): Int64;
var
  R: TRef;
  Int: TVmInt;
begin
  R := VmCore.Index(O);
  Int := TVmInt(VmCore.Ob(R));
  if Int.IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to C long');
  Result := Int.V;
end;

{ an int from 32-bit words, least significant first, as
  _PyLong_FromByteArray unsigned little-endian builds it }
function IntOfWords(const W: RandomX.TUInt32Array): TRef;
var
  B: BigNum.TBigNum;
  I: Integer;
  V: Int64;
begin
  if Length(W) = 0 then
    Exit(VmCore.NewInt(0));
  B := BigNum.BigFromUInt64(W[High(W)]);
  for I := High(W) - 1 downto 0 do
    B := BigNum.BigAdd(BigNum.BigShl(B, 32),
      BigNum.BigFromUInt64(W[I]));
  if BigNum.BigTryToInt64(B, V) then
    Exit(VmCore.NewInt(V));
  Exit(VmCore.NewBig(B));
end;

{ s_new: PyType_GenericNew, an all-zero state; __init__ seeds it }
function RandomNew(T: TVmType; const A: TArgs): TRef;
var
  Rnd: TVmRandom;
begin
  Rnd := TVmRandom.Create(T);
  Result := Rnd;
  Rnd.Track;
end;

{ random_init: no keywords when the type has this init, 0 or 1
  argument, then random_seed }
procedure RandomInit(S: TVmObj; const A: TArgs);
var
  Rnd: TVmRandom;
begin
  Rnd := TVmRandom(S);
  if ((S.Typ = tyRandom) or
    (S.Typ.S[sInit] = CodePointer(@RandomInit))) and (A.NKw > 0) then
    raise VmCore.TypeErr('Random() takes no keyword arguments');
  if A.N > 1 then
    raise VmCore.TypeErr('Random() requires 0 or 1 argument');
  if A.N = 1 then
    SeedOf(Rnd, A.Arg(0))
  else
    SeedOf(Rnd, nil);
end;

{ METH_NOARGS and METH_O with the qualname that CPython gives; the
  VM's own count checks would print the dotted type name }
procedure RandomNoArgs(const Fn: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Fn + '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [Fn, A.N]));
end;

procedure RandomOneArg(const Fn: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Fn + '() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s() takes exactly one argument ' +
      '(%d given)', [Fn, A.N]));
end;

{ _random_Random_random_impl }
function RandomRandomM(S: TVmObj; const A: TArgs): TRef;
var
  D: Double;
begin
  RandomNoArgs('Random.random', A);
  try
    D := RandomX.Random(TVmRandom(S).State);
  except
    on E: RandomX.ERandomError do
      raise RandomErrorOf(E);
  end;
  Result := VmCore.NewFloat(D);
end;

{ _random_Random_seed_impl }
function RandomSeedM(S: TVmObj; const A: TArgs): TRef;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('Random.seed() takes no keyword arguments');
  if A.N > 1 then
    raise VmCore.TypeErr(Format('seed expected at most 1 argument, ' +
      'got %d', [A.N]));
  if A.N = 0 then
    SeedOf(TVmRandom(S), nil)
  else
    SeedOf(TVmRandom(S), A.Arg(0));
  Result := VmCore.NoneO;
end;

{ _random_Random_getstate_impl: the 624 words and the index }
function RandomGetStateM(S: TVmObj; const A: TArgs): TRef;
var
  Rnd: TVmRandom;
  Items: TRefs;
  I: Integer;
begin
  RandomNoArgs('Random.getstate', A);
  Rnd := TVmRandom(S);
  SetLength(Items, 625);
  for I := 0 to 623 do
    Items[I] := VmCore.NewInt(Rnd.State.MT[I]);
  Items[624] := VmCore.NewInt(Rnd.State.Index);
  Result := VmCore.NewTuple(Items);
end;

{ _random_Random_setstate }
function RandomSetStateM(S: TVmObj; const A: TArgs): TRef;
var
  Rnd: TVmRandom;
  T: TVmTuple;
  NewMT: array[0..623] of UInt32;
  Idx: Int64;
  I: Integer;
begin
  RandomOneArg('Random.setstate', A);
  Rnd := TVmRandom(S);
  if not A.Arg(0).Typ.IsSub(VmCore.tyTuple) then
    raise VmCore.TypeErr('state vector must be a tuple');
  T := TVmTuple(A.Arg(0));
  if T.Count <> 625 then
    raise VmCore.ValueErr('state vector is the wrong size');
  for I := 0 to 623 do
    NewMT[I] := UInt32(AsULong(T.Item(I)) and $FFFFFFFF);
  Idx := AsLong(T.Item(624));
  if (Idx < 0) or (Idx > 624) then
    raise VmCore.ValueErr('invalid state');
  Rnd.State.Index := Idx;
  for I := 0 to 623 do
    Rnd.State.MT[I] := NewMT[I];
  Result := VmCore.NoneO;
end;

{ _random_Random_getrandbits_impl }
function RandomGetRandBitsM(S: TVmObj; const A: TArgs): TRef;
var
  K: Integer;
  W: RandomX.TUInt32Array;
begin
  RandomOneArg('Random.getrandbits', A);
  K := AsCInt(A.Arg(0));
  try
    W := RandomX.GetRandBitsWords(TVmRandom(S).State, K);
  except
    on E: RandomX.ERandomError do
      raise RandomErrorOf(E);
    on EOutOfMemory do
      raise VmCore.ErrOf(VmCore.exMemoryError, '');
  end;
  Result := IntOfWords(W);
end;

{ the type of the module, once }
procedure InitModRandom;
var
  T: TVmType;
  N: TVmNative;
begin
  tyRandom := VmCore.NewStatic('_random.Random', nil, TVmRandom,
    [tfBase]);
  T := tyRandom;
  T.S[sNew] := @RandomNew;
  T.S[sInit] := @RandomInit;
  T.Doc := 'Random() -> create a random number generator with its ' +
    'own internal state.';
  N := VmCore.AddMethod(T, 'random', @RandomRandomM, mkAny);
  N.Doc := Doc(['random($self, /)', '--', '',
    'random() -> x in the interval [0, 1).']);
  N := VmCore.AddMethod(T, 'seed', @RandomSeedM, mkAny);
  N.Doc := Doc(['seed($self, n=None, /)', '--', '',
    'seed([n]) -> None.', '',
    'Defaults to use urandom and falls back to a combination',
    'of the current time and the process identifier.']);
  N := VmCore.AddMethod(T, 'getstate', @RandomGetStateM, mkAny);
  N.Doc := Doc(['getstate($self, /)', '--', '',
    'getstate() -> tuple containing the current state.']);
  N := VmCore.AddMethod(T, 'setstate', @RandomSetStateM, mkAny);
  N.Doc := Doc(['setstate($self, state, /)', '--', '',
    'setstate(state) -> None.  Restores generator state.']);
  N := VmCore.AddMethod(T, 'getrandbits', @RandomGetRandBitsM, mkAny);
  N.Doc := Doc(['getrandbits($self, k, /)', '--', '',
    'getrandbits(k) -> x.  Generates an int with k random bits.']);
  VmCore.ReadyType(T);
end;

function MakeRandom: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_random');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Module implements the Mersenne Twister random number ' +
    'generator.')));
  D.PutS('Random', VmCore.Ob(tyRandom));
  Result := M;
end;

{ ---- _opcode, over the unit Opcode ---- }

{ the (int) cast of C: the low 32 bits, read as a signed int }
function TruncInt(V: Int64): Integer;
var
  W: LongInt;
begin
  Move(V, W, SizeOf(W));
  Result := W;
end;

{ HAS_ARG of opcode.h: every instruction from HAVE_ARGUMENT on, except
  the pseudo instructions, and the seven pseudo instructions that take
  an argument }
function OpTakesArg(Op: Integer): Boolean;
begin
  if (Op >= Opcode.HAVE_ARGUMENT) and
    ((Op < Opcode.MIN_PSEUDO_OPCODE) or (Op > Opcode.MAX_PSEUDO_OPCODE)) then
    Exit(True);
  Result := (Op = Opcode.opJUMP) or (Op = Opcode.opJUMP_NO_INTERRUPT) or
    (Op = Opcode.opLOAD_METHOD) or (Op = Opcode.opLOAD_SUPER_METHOD) or
    (Op = Opcode.opLOAD_ZERO_SUPER_METHOD) or
    (Op = Opcode.opLOAD_ZERO_SUPER_ATTR) or
    (Op = Opcode.opSTORE_FAST_MAYBE_NULL);
end;

{ _opcode_stack_effect: the clinic wrapper, which is _PyArg_UnpackKeywords
  with minpos 1, maxpos 2, two positional-only arguments and the
  keyword-only jump, and then _opcode_stack_effect_impl }
function OpcodeStackEffectM(S: TVmObj; const A: TArgs): TRef;
var
  Op, OpArgInt, JumpInt, Effect, I, NKW: Integer;
  OpArg, Jump: TVmObj;
  KwName: string;
begin
  NKW := A.NKw;
  if A.N + NKW > 3 then
  begin
    if A.N = 0 then
      raise VmCore.TypeErr(Format('stack_effect() takes at most 3 ' +
        'keyword arguments (%d given)', [A.N + NKW]))
    else
      raise VmCore.TypeErr(Format('stack_effect() takes at most 3 ' +
        'arguments (%d given)', [A.N + NKW]));
  end;
  if A.N > 2 then
    raise VmCore.TypeErr(Format('stack_effect() takes at most 2 ' +
      'positional arguments (%d given)', [A.N]));
  if A.N < 1 then
    raise VmCore.TypeErr(Format('stack_effect() takes at least 1 ' +
      'positional argument (%d given)', [A.N]));
  for I := 0 to NKW - 1 do
  begin
    KwName := TVmStr(A.Kw.Item(I)).S;
    if KwName <> 'jump' then
      raise VmCore.TypeErr('''' + KwName +
        ''' is an invalid keyword argument for stack_effect()');
  end;
  Op := AsCInt(A.Arg(0));
  if A.N >= 2 then
    OpArg := A.Arg(1)
  else
    OpArg := VmCore.NoneO;
  Jump := VmCore.NoneO;
  if NKW > 0 then
  begin
    Jump := A.KwArg('jump');
    if Jump = nil then
      Jump := VmCore.NoneO;
  end;
  { _opcode_stack_effect_impl }
  OpArgInt := 0;
  if OpTakesArg(Op) then
  begin
    if OpArg = VmCore.NoneO then
      raise VmCore.ValueErr('stack_effect: opcode requires oparg but ' +
        'oparg was not specified');
    OpArgInt := TruncInt(AsLong(OpArg));
  end
  else if OpArg <> VmCore.NoneO then
    raise VmCore.ValueErr('stack_effect: opcode does not permit oparg ' +
      'but oparg was specified');
  if Jump = VmCore.NoneO then
    JumpInt := -1
  else if Jump = VmCore.TrueO then
    JumpInt := 1
  else if Jump = VmCore.FalseO then
    JumpInt := 0
  else
    raise VmCore.ValueErr('stack_effect: jump must be False, True or ' +
      'None');
  Effect := Opcode.OpStackEffect(Op, OpArgInt, JumpInt);
  if Effect = Opcode.INVALID_STACK_EFFECT then
    raise VmCore.ValueErr('invalid opcode or oparg');
  Result := VmCore.NewInt(Effect);
end;

{ _opcode_get_specialization_stats_impl: this build has no Py_STATS }
function OpcodeGetSpecStatsM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
end;

function MakeOpcode: TRef;
var
  M: TRef;
  Mo: TVmObj;
begin
  M := VmTypes.NewModule('_opcode');
  Mo := VmCore.Ob(M);
  VmCore.InstDict(Mo).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Opcode support module.')));
  AddModFunc(Mo, 'stack_effect', @OpcodeStackEffectM, mkAny, 0, -1,
    'stack_effect($module, opcode, oparg=None, /, *, jump=None)'#10 +
    '--'#10#10'Compute the stack effect of the opcode.');
  AddModFunc(Mo, 'get_specialization_stats', @OpcodeGetSpecStatsM,
    mkNoArgs, 0, 0,
    'get_specialization_stats($module, /)'#10'--'#10#10 +
    'Return the specialization stats');
  Result := M;
end;

const
  HEAPQ_MODULE_DOC =
    'Heap queue algorithm (a.k.a. priority queue).' + #10 + '' + #10 +
    'Heaps are arrays for which a[k] <= a[2*k+1] and a[k] <= ' +
    'a[2*k+2] for' + #10 +
    'all k, counting elements from 0.  For the sake of ' +
    'comparison,' + #10 +
    'non-existing elements are considered to be infinite.  The ' +
    'interesting' + #10 +
    'property of a heap is that a[0] is always its smallest ' +
    'element.' + #10 + '' + #10 + 'Usage:' + #10 + '' + #10 +
    'heap = []            # creates an empty heap' + #10 +
    'heappush(heap, item) # pushes a new item on the heap' + #10 +
    'item = heappop(heap) # pops the smallest item from the heap' + #10 +
    'item = heap[0]       # smallest item on the heap without ' +
    'popping it' + #10 +
    'heapify(x)           # transforms list into a heap, ' +
    'in-place, in linear time' + #10 +
    'item = heapreplace(heap, item) # pops and returns smallest ' +
    'item, and adds' + #10 +
    '                               # new item; the heap size is ' +
    'unchanged' + #10 + '' + #10 +
    'Our API differs from textbook heap algorithms as follows:' + #10 +
    '' + #10 + '- We use 0-based indexing.  This makes the relationship ' +
    'between the' + #10 +
    '  index for a node and the indexes for its children slightly ' +
    'less' + #10 +
    '  obvious, but is more suitable since Python uses 0-based ' +
    'indexing.' + #10 + '' + #10 +
    '- Our heappop() method returns the smallest item, not the ' +
    'largest.' + #10 + '' + #10 +
    'These two make it possible to view the heap as a regular ' +
    'Python list' + #10 +
    'without surprises: heap[0] is the smallest item, and ' +
    'heap.sort()' + #10 + 'maintains the heap invariant!' + #10 + '';

const
  HEAPQ_ABOUT =
    'Heap queues' + #10 + '' + #10 + '[explanation by François Pinard]' + #10 +
    '' + #10 + 'Heaps are arrays for which a[k] <= a[2*k+1] and a[k] <= ' +
    'a[2*k+2] for' + #10 +
    'all k, counting elements from 0.  For the sake of ' +
    'comparison,' + #10 +
    'non-existing elements are considered to be infinite.  The ' +
    'interesting' + #10 +
    'property of a heap is that a[0] is always its smallest ' +
    'element.' + #10 + '' + #10 +
    'The strange invariant above is meant to be an efficient ' +
    'memory' + #10 +
    'representation for a tournament.  The numbers below are ' +
    '`k'', not a[k]:' + #10 + '' + #10 +
    '                                   0' + #10 + '' + #10 +
    '                  1                                 2' + #10 + '' + #10 +
    '          3               4                5               6' + #10 +
    '' + #10 +
    '      7       8       9       10      11      12      13     ' +
    ' 14' + #10 + '' + #10 +
    '    15 16   17 18   19 20   21 22   23 24   25 26   27 28   ' +
    '29 30' + #10 + '' + #10 + '' + #10 +
    'In the tree above, each cell `k'' is topping `2*k+1'' and ' +
    '`2*k+2''.  In' + #10 +
    'a usual binary tournament we see in sports, each cell is the ' +
    'winner' + #10 +
    'over the two cells it tops, and we can trace the winner down ' +
    'the tree' + #10 +
    'to see all opponents s/he had.  However, in many computer ' +
    'applications' + #10 +
    'of such tournaments, we do not need to trace the history of ' +
    'a winner.' + #10 +
    'To be more memory efficient, when a winner is promoted, we ' +
    'try to' + #10 +
    'replace it by something else at a lower level, and the rule ' +
    'becomes' + #10 + 'that a cell and the two cells it tops contain three ' +
    'different items,' + #10 +
    'but the top cell "wins" over the two topped cells.' + #10 + '' + #10 +
    'If this heap invariant is protected at all time, index 0 is ' +
    'clearly' + #10 +
    'the overall winner.  The simplest algorithmic way to remove ' +
    'it and' + #10 +
    'find the "next" winner is to move some loser (let''s say ' +
    'cell 30 in the' + #10 +
    'diagram above) into the 0 position, and then percolate this ' +
    'new 0 down' + #10 +
    'the tree, exchanging values, until the invariant is ' +
    're-established.' + #10 +
    'This is clearly logarithmic on the total number of items in ' +
    'the tree.' + #10 +
    'By iterating over all items, you get an O(n ln n) sort.' + #10 +
    '' + #10 + 'A nice feature of this sort is that you can efficiently ' +
    'insert new' + #10 +
    'items while the sort is going on, provided that the inserted ' +
    'items are' + #10 +
    'not "better" than the last 0''th element you extracted.  ' +
    'This is' + #10 +
    'especially useful in simulation contexts, where the tree ' +
    'holds all' + #10 +
    'incoming events, and the "win" condition means the smallest ' +
    'scheduled' + #10 +
    'time.  When an event schedule other events for execution, ' +
    'they are' + #10 +
    'scheduled into the future, so they can easily go into the ' +
    'heap.  So, a' + #10 +
    'heap is a good structure for implementing schedulers (this ' +
    'is what I' + #10 + 'used for my MIDI sequencer :-).' + #10 + '' + #10 +
    'Various structures for implementing schedulers have been ' +
    'extensively' + #10 +
    'studied, and heaps are good for this, as they are reasonably ' +
    'speedy,' + #10 +
    'the speed is almost constant, and the worst case is not much ' +
    'different' + #10 + 'than the average case.  However, there are other ' +
    'representations which' + #10 +
    'are more efficient overall, yet the worst cases might be ' +
    'terrible.' + #10 + '' + #10 +
    'Heaps are also very useful in big disk sorts.  You most ' +
    'probably all' + #10 +
    'know that a big sort implies producing "runs" (which are ' +
    'pre-sorted' + #10 +
    'sequences, which size is usually related to the amount of ' +
    'CPU memory),' + #10 +
    'followed by a merging passes for these runs, which merging ' +
    'is often' + #10 +
    'very cleverly organised[1].  It is very important that the ' +
    'initial' + #10 +
    'sort produces the longest runs possible.  Tournaments are a ' +
    'good way' + #10 +
    'to that.  If, using all the memory available to hold a ' +
    'tournament, you' + #10 +
    'replace and percolate items that happen to fit the current ' +
    'run, you''ll' + #10 +
    'produce runs which are twice the size of the memory for ' +
    'random input,' + #10 +
    'and much better for input fuzzily ordered.' + #10 + '' + #10 +
    'Moreover, if you output the 0''th item on disk and get an ' +
    'input which' + #10 +
    'may not fit in the current tournament (because the value ' +
    '"wins" over' + #10 +
    'the last output value), it cannot fit in the heap, so the ' +
    'size of the' + #10 +
    'heap decreases.  The freed memory could be cleverly reused ' +
    'immediately' + #10 +
    'for progressively building a second heap, which grows at ' +
    'exactly the' + #10 +
    'same rate the first heap is melting.  When the first heap ' +
    'completely' + #10 +
    'vanishes, you switch heaps and start a new run.  Clever and ' +
    'quite' + #10 + 'effective!' + #10 + '' + #10 +
    'In a word, heaps are useful memory structures to know.  I ' +
    'use them in' + #10 +
    'a few applications, and I think it is good to keep a `heap'' ' +
    'module' + #10 + 'around. :-)' + #10 + '' + #10 +
    '--------------------' + #10 +
    '[1] The disk balancing algorithms which are current, ' +
    'nowadays, are' + #10 +
    'more annoying than clever, and this is a consequence of the ' +
    'seeking' + #10 +
    'capabilities of the disks.  On devices which cannot seek, ' +
    'like big' + #10 +
    'tape drives, the story was quite different, and one had to ' +
    'be very' + #10 +
    'clever to ensure (far in advance) that each tape movement ' +
    'will be the' + #10 +
    'most effective possible (that is, will best participate at' + #10 +
    '"progressing" the merge).  Some tapes were even able to read' + #10 +
    'backwards, and this was also used to avoid the rewinding ' +
    'time.' + #10 +
    'Believe me, real good tape sorts were quite spectacular to ' +
    'watch!' + #10 +
    'From all times, sorting has always been a Great Art! :-)' + #10 + '';

{ ---- _heapq, after Modules/_heapqmodule.c ---- }

type
  { the siftup of the C file, passed as a parameter like C does; it
    raises on error, where C returns -1 }
  TSiftUpFn = procedure(L: TVmList; Pos: Int64);

{ _PyArg_BadArgument of getargs.c }
procedure HeapBadArgument(const Fn, Display: string; Arg: TVmObj);
var
  TName: string;
begin
  if Arg = VmCore.NoneO then
    TName := 'None'
  else
    TName := Copy(Arg.Typ.Name, 1, 50);
  raise VmCore.TypeErr(Fn + '() ' + Display + ' must be list, not ' +
    TName);
end;

{ siftdown: the parents move down until newitem fits }
procedure HeapSiftDown(L: TVmList; StartPos, Pos: Int64);
var
  NewItem, Parent: TRef;
  ParentPos, Size: Int64;
  Cmp: Boolean;
begin
  Size := L.Count;
  if Pos >= Size then
    raise VmCore.IndexErr('index out of range');
  NewItem := L.A[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := L.A[ParentPos];
    Cmp := VmCore.CompareBool(VmCore.Ob(NewItem), VmCore.Ob(Parent),
      VmCore.opLt);
    if Size <> L.Count then
      raise VmCore.RuntimeErr('list changed size during iteration');
    if not Cmp then
      Break;
    Parent := L.A[ParentPos];
    NewItem := L.A[Pos];
    L.A[ParentPos] := NewItem;
    L.A[Pos] := Parent;
    Pos := ParentPos;
  end;
end;

{ siftdown_max: the same with the comparison the other way round }
procedure HeapSiftDownMax(L: TVmList; StartPos, Pos: Int64);
var
  NewItem, Parent: TRef;
  ParentPos, Size: Int64;
  Cmp: Boolean;
begin
  Size := L.Count;
  if Pos >= Size then
    raise VmCore.IndexErr('index out of range');
  NewItem := L.A[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := L.A[ParentPos];
    Cmp := VmCore.CompareBool(VmCore.Ob(Parent), VmCore.Ob(NewItem),
      VmCore.opLt);
    if Size <> L.Count then
      raise VmCore.RuntimeErr('list changed size during iteration');
    if not Cmp then
      Break;
    Parent := L.A[ParentPos];
    NewItem := L.A[Pos];
    L.A[ParentPos] := NewItem;
    L.A[Pos] := Parent;
    Pos := ParentPos;
  end;
end;

{ siftup: the smaller child moves up, then siftdown restores the rest }
procedure HeapSiftUp(L: TVmList; Pos: Int64);
var
  StartPos, EndPos, ChildPos, Limit: Int64;
  Tmp1, Tmp2: TRef;
  Cmp: Boolean;
begin
  EndPos := L.Count;
  StartPos := Pos;
  if Pos >= EndPos then
    raise VmCore.IndexErr('index out of range');
  Limit := EndPos shr 1;
  while Pos < Limit do
  begin
    ChildPos := 2 * Pos + 1;
    if ChildPos + 1 < EndPos then
    begin
      Cmp := VmCore.CompareBool(L.Item(ChildPos), L.Item(ChildPos + 1),
        VmCore.opLt);
      if not Cmp then
        Inc(ChildPos);
      if EndPos <> L.Count then
        raise VmCore.RuntimeErr('list changed size during iteration');
    end;
    Tmp1 := L.A[ChildPos];
    Tmp2 := L.A[Pos];
    L.A[ChildPos] := Tmp2;
    L.A[Pos] := Tmp1;
    Pos := ChildPos;
  end;
  HeapSiftDown(L, StartPos, Pos);
end;

{ siftup_max: the larger child moves up }
procedure HeapSiftUpMax(L: TVmList; Pos: Int64);
var
  StartPos, EndPos, ChildPos, Limit: Int64;
  Tmp1, Tmp2: TRef;
  Cmp: Boolean;
begin
  EndPos := L.Count;
  StartPos := Pos;
  if Pos >= EndPos then
    raise VmCore.IndexErr('index out of range');
  Limit := EndPos shr 1;
  while Pos < Limit do
  begin
    ChildPos := 2 * Pos + 1;
    if ChildPos + 1 < EndPos then
    begin
      Cmp := VmCore.CompareBool(L.Item(ChildPos + 1), L.Item(ChildPos),
        VmCore.opLt);
      if not Cmp then
        Inc(ChildPos);
      if EndPos <> L.Count then
        raise VmCore.RuntimeErr('list changed size during iteration');
    end;
    Tmp1 := L.A[ChildPos];
    Tmp2 := L.A[Pos];
    L.A[ChildPos] := Tmp2;
    L.A[Pos] := Tmp1;
    Pos := ChildPos;
  end;
  HeapSiftDownMax(L, StartPos, Pos);
end;

{ heappop_internal }
function HeapPopInternal(L: TVmList; SiftUp: TSiftUpFn): TRef;
var
  N: Int64;
  LastElt, ReturnItem: TRef;
begin
  N := L.Count;
  if N = 0 then
    raise VmCore.IndexErr('index out of range');
  LastElt := L.A[N - 1];
  L.Delete(N - 1, 1);
  Dec(N);
  if N = 0 then
    Exit(LastElt);
  ReturnItem := L.A[0];
  L.A[0] := LastElt;
  SiftUp(L, 0);
  Result := ReturnItem;
end;

{ heapreplace_internal }
function HeapReplaceInternal(L: TVmList; Item: TVmObj;
  SiftUp: TSiftUpFn): TRef;
var
  ReturnItem: TRef;
begin
  if L.Count = 0 then
    raise VmCore.IndexErr('index out of range');
  ReturnItem := L.A[0];
  L.A[0] := Item;
  SiftUp(L, 0);
  Result := ReturnItem;
end;

{ keep_top_bit }
function KeepTopBit(N: Int64): Int64;
var
  I: Integer;
begin
  I := 0;
  while N > 1 do
  begin
    N := N shr 1;
    Inc(I);
  end;
  Result := N shl I;
end;

{ cache_friendly_heapify }
procedure HeapCacheFriendlyHeapify(L: TVmList; SiftUp: TSiftUpFn);
var
  I, J, M, MHalf, LeftMost: Int64;
begin
  M := L.Count shr 1;
  LeftMost := KeepTopBit(M + 1) - 1;
  MHalf := M shr 1;
  I := LeftMost - 1;
  while I >= MHalf do
  begin
    J := I;
    while True do
    begin
      SiftUp(L, J);
      if (J and 1) = 0 then
        Break;
      J := J shr 1;
    end;
    Dec(I);
  end;
  I := M - 1;
  while I >= LeftMost do
  begin
    J := I;
    while True do
    begin
      SiftUp(L, J);
      if (J and 1) = 0 then
        Break;
      J := J shr 1;
    end;
    Dec(I);
  end;
end;

{ heapify_internal }
procedure HeapHeapifyInternal(L: TVmList; SiftUp: TSiftUpFn);
var
  I, N: Int64;
begin
  N := L.Count;
  if N > 2500 then
  begin
    HeapCacheFriendlyHeapify(L, SiftUp);
    Exit;
  end;
  I := (N shr 1) - 1;
  while I >= 0 do
  begin
    SiftUp(L, I);
    Dec(I);
  end;
end;

{ the list of the argument, or the BadArgument error of the clinic }
function HeapListOf(const Fn, Display: string; O: TVmObj): TVmList;
begin
  if not VmCore.IsList(O) then
    HeapBadArgument(Fn, Display, O);
  Result := TVmList(O);
end;

{ _heapq_heappush_impl }
function HeapqHeappushM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
begin
  L := HeapListOf('heappush', 'argument 1', A.Arg(0));
  L.Append(A.Arg(1));
  HeapSiftDown(L, 0, L.Count - 1);
  Result := VmCore.NoneO;
end;

{ _heapq_heappop_impl }
function HeapqHeappopM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := HeapPopInternal(HeapListOf('heappop', 'argument', A.Arg(0)),
    @HeapSiftUp);
end;

{ _heapq_heapreplace_impl }
function HeapqHeapreplaceM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := HeapReplaceInternal(HeapListOf('heapreplace', 'argument 1',
    A.Arg(0)), A.Arg(1), @HeapSiftUp);
end;

{ _heapq_heappushpop_impl }
function HeapqHeappushpopM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  ReturnItem: TRef;
begin
  L := HeapListOf('heappushpop', 'argument 1', A.Arg(0));
  if L.Count = 0 then
    Exit(A.Arg(1));
  if not VmCore.CompareBool(L.Item(0), A.Arg(1), VmCore.opLt) then
    Exit(A.Arg(1));
  if L.Count = 0 then
    raise VmCore.IndexErr('index out of range');
  ReturnItem := L.A[0];
  L.A[0] := A.Arg(1);
  HeapSiftUp(L, 0);
  Result := ReturnItem;
end;

{ _heapq_heapify_impl }
function HeapqHeapifyM(S: TVmObj; const A: TArgs): TRef;
begin
  HeapHeapifyInternal(HeapListOf('heapify', 'argument', A.Arg(0)),
    @HeapSiftUp);
  Result := VmCore.NoneO;
end;

{ _heapq__heappop_max_impl }
function HeapqHeappopMaxM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := HeapPopInternal(HeapListOf('_heappop_max', 'argument',
    A.Arg(0)), @HeapSiftUpMax);
end;

{ _heapq__heapreplace_max_impl }
function HeapqHeapreplaceMaxM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := HeapReplaceInternal(HeapListOf('_heapreplace_max',
    'argument 1', A.Arg(0)), A.Arg(1), @HeapSiftUpMax);
end;

{ _heapq__heapify_max_impl }
function HeapqHeapifyMaxM(S: TVmObj; const A: TArgs): TRef;
begin
  HeapHeapifyInternal(HeapListOf('_heapify_max', 'argument', A.Arg(0)),
    @HeapSiftUpMax);
  Result := VmCore.NoneO;
end;

function MakeHeapq: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_heapq');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(HEAPQ_MODULE_DOC)));
  D.PutS('__about__', VmCore.Ob(VmCore.NewStr(HEAPQ_ABOUT)));
  AddModFunc(Mo, 'heappush', @HeapqHeappushM, mkPos, 2, 2,
    'heappush($module, heap, item, /)'#10'--'#10#10 +
    'Push item onto heap, maintaining the heap invariant.');
  AddModFunc(Mo, 'heappop', @HeapqHeappopM, mkOne, 1, 1,
    'heappop($module, heap, /)'#10'--'#10#10 +
    'Pop the smallest item off the heap, maintaining the heap ' +
    'invariant.');
  AddModFunc(Mo, 'heapreplace', @HeapqHeapreplaceM, mkPos, 2, 2,
    'heapreplace($module, heap, item, /)'#10'--'#10#10 +
    'Pop and return the current smallest value, and add the new ' +
    'item.'#10#10 +
    'This is more efficient than heappop() followed by heappush(), ' +
    'and can be'#10 +
    'more appropriate when using a fixed-size heap.  Note that the ' +
    'value'#10 +
    'returned may be larger than item!  That constrains reasonable ' +
    'uses of'#10 +
    'this routine unless written as part of a conditional ' +
    'replacement:'#10#10 +
    '    if item > heap[0]:'#10 +
    '        item = heapreplace(heap, item)');
  AddModFunc(Mo, 'heappushpop', @HeapqHeappushpopM, mkPos, 2, 2,
    'heappushpop($module, heap, item, /)'#10'--'#10#10 +
    'Push item on the heap, then pop and return the smallest item ' +
    'from the heap.'#10#10 +
    'The combined action runs more efficiently than heappush() ' +
    'followed by'#10 +
    'a separate call to heappop().');
  AddModFunc(Mo, 'heapify', @HeapqHeapifyM, mkOne, 1, 1,
    'heapify($module, heap, /)'#10'--'#10#10 +
    'Transform list into a heap, in-place, in O(len(heap)) time.');
  AddModFunc(Mo, '_heappop_max', @HeapqHeappopMaxM, mkOne, 1, 1,
    '_heappop_max($module, heap, /)'#10'--'#10#10 +
    'Maxheap variant of heappop.');
  AddModFunc(Mo, '_heapreplace_max', @HeapqHeapreplaceMaxM, mkPos, 2, 2,
    '_heapreplace_max($module, heap, item, /)'#10'--'#10#10 +
    'Maxheap variant of heapreplace.');
  AddModFunc(Mo, '_heapify_max', @HeapqHeapifyMaxM, mkOne, 1, 1,
    '_heapify_max($module, heap, /)'#10'--'#10#10 +
    'Maxheap variant of heapify.');
  Result := M;
end;

procedure Register;
begin
  VmEval.RegisterModule('math', @MakeMath);
  VmEval.RegisterModule('_struct', @MakeStruct);
  VmEval.RegisterModule('marshal', @MakeMarshal);
  VmEval.RegisterModule('_random', @MakeRandom);
  VmEval.RegisterModule('_opcode', @MakeOpcode);
  VmEval.RegisterModule('_heapq', @MakeHeapq);
end;

procedure InitModMath;
begin
  InitModStruct;
  InitModRandom;
end;

end.
