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
    mathmodule.c. On a UNIX system the elementary functions call the
    libm of the system directly (external 'm'), with the checks of
    math_1, math_1a, math_2 and is_error of mathmodule.c and with the
    m_* wrappers that mathmodule.c puts in front of libm ported here:
    m_atan2, m_remainder, m_log, m_log2, m_log10, _Py_log1p, m_sinpi,
    m_tgamma, m_lgamma (with the Lanczos coefficients of mathmodule.c),
    math_fmod_impl, math_pow_impl, the ldexp call of math_ldexp_impl,
    math_frexp_impl, math_modf_impl and vector_norm for hypot and dist
    (dl_mul is the fma of libm there, as in C on a platform with a
    reliable fma). This gives the last digit that python3.12 prints on
    the same machine, which MathX (Fdlibm and the FPC RTL) can miss by
    an ulp. On other systems (Windows) the MathX routines are used
    instead, and this unit converts the EMathValueError,
    EMathOverflowError and EMathZeroDivisionError that MathX raises,
    with CPython's messages, to the Python exceptions. errno is read
    through __errno_location on Linux and __error on Darwin and the
    BSDs; EDOM is 33 and ERANGE 34 there. The unexpected-errno branch
    of is_error raises ValueError with the text of PyErr_SetFromErrno
    ('[Errno N] ...'), which no libm of these systems reaches.
  - math.log, math.log2 and math.log10 keep loghelper of mathmodule.c:
    for an int the value is converted to a double, and when that
    overflows the _PyLong_Frexp path runs (BigScaleToDouble and
    BigBitLength of BigNum, as MathX does) and the logarithm is
    func(mantissa) + func(2.0) * exponent; under UNIX func is the m_*
    wrapper over libm, elsewhere the MathX routine.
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
  - _struct deviations of the unit Struct are inherited: packing '0p'
    writes no byte, where C writes its count byte behind the field
    (which can lie outside the packed region; a write past the end of
    the buffer of a pack, which C does, is not reproduced). A native
    format has the sizes of the C of the system that this compiles
    for, as Struct.CodeSize gives them: long has 8 bytes on 64-bit
    UNIX and 4 on 64-bit Windows, and n, N and P have the size of a
    pointer; the alignment of a native value is its size. The codes of
    a format are kept one per group with their repeat count, as the
    formatcode array of _struct.c keeps them, so a repeat count is
    never expanded and a huge count costs no memory.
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
  - _typing has the types of Objects/typevarobject.c as classes of
    their own, with the intrinsics of pycore_intrinsics.h that the
    compiler emits for def f[T](), class C[T] and type X = ...; the
    hook VmEval.TypeParamIntrinsic carries them, and VmModSys puts
    the types into its _typing module with _idfunc. The types are
    static, with the dotted tp_name of C ('typing.TypeVar' and so
    on), so that __name__, __module__, __qualname__, the repr and
    the exception messages match CPython letter by letter; what
    does not match is __flags__: the HEAPTYPE bit that CPython sets
    for six of the seven types (TypeAliasType is static in C too)
    is missing, as it is for _random.Random and the _json types.
    The helpers that C routes through the module typing
    (call_typing_func_object: _type_check, _make_union,
    _typevar_subst, _paramspec_subst, _paramspec_prepare_subst,
    _typevartuple_prepare_subst, _GenericAlias, Unpack,
    _generic_class_getitem, _generic_init_subclass) are called here
    the same way, by importing the Lib module typing; that import
    needs the rest of Lib (re and _sre) to be present.
  - _contextvars keeps the HAMT of Python/hamt.c as invisible objects
    of their own classes, and the current context as a variable of
    this unit, which is the ts->context of C. Context.run enters and
    leaves the context with try/finally, because FPC frees a caught
    exception object at the end of its except block, so the error of
    the call cannot be caught and raised again later. The hash of a
    ContextVar mixes the address of the object with the hash of its
    name, as _Py_HashPointer does, so it changes from run to run, as
    it does in CPython.
  - _imp has no frozen modules and no dynamic loading, as a CPython
    built without them: extension_suffixes and _frozen_module_names
    return empty lists, find_frozen and init_frozen return None,
    is_frozen returns False, and is_frozen_package and get_frozen_object
    without data raise ImportError. create_dynamic and exec_dynamic
    are not registered. The import lock is a recursive counter of
    this unit, which is the per-interpreter lock of C for the one
    thread of the machine. is_builtin and create_builtin read the
    builtin table as sys.builtin_module_names shows it, because
    VmModSys keeps its list private; create_builtin makes a module
    through the importer of the machine and takes it out of
    sys.modules again, because the makers of VmEval are private to
    it, so the module is already initialized where CPython
    initializes it in exec_builtin, which here always returns 0. A
    builtin name that the machine cannot make gives None, where
    CPython would run an init function. get_frozen_object with data
    unmarshals it with the unit Marshal, as unmarshal_frozen_code
    does. _fix_co_filename replaces co_filename in the code and in
    the nested codes of its constants, as update_code_filenames
    does. source_hash is _Py_KeyedHash, the SipHash-1-3 of PyHash
    with the key as k0 and 0 as k1, as 8 bytes little-endian; on
    Windows the key is checked against the 32 bits of a C long
    there. The __doc__ of source_hash is the empty string, where
    CPython gives None, because VmCore.TextOfDoc does not map an
    empty text behind a signature to None.
  - _json translates Modules/_json.c itself. The Scanner and Encoder
    types are static types with the dotted names '_json.Scanner' and
    '_json.Encoder' and without the heap flag, though C makes them
    with PyType_FromSpec: __name__, __module__, the repr, the
    members, and that they are not acceptable base types and have no
    __dict__ and no weak reference all match, but __flags__ lacks
    the HEAPTYPE bit. The module puts the types in as make_scanner
    and make_encoder, as C does, and has no Scanner or Encoder
    attribute. raise_errmsg imports json.decoder and reads
    JSONDecodeError from the module that the import gives back,
    which is the front package for a dotted name, as PyImport_Import
    gives it; json/__init__ re-exports the class, so the attribute
    is found all the same, and an import error replaces the scan
    error, as in C. The output-size overflow check of
    ascii_escape_unicode and escape_unicode ('string is too long to
    escape') is not ported: a string of this machine cannot approach
    PY_SSIZE_T_MAX. The writer of the encoder keeps the finished
    pieces and joins them once, where _PyUnicodeWriter grows one
    buffer; the text is the same. PySequence_Fast materializes a
    list or tuple subclass through its iterator, as C does, so an
    overridden __iter__ is seen, and the size is re-read for every
    item, as PySequence_Fast_GET_SIZE is in the loop of C.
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
function MakeBisect: TRef;
function MakeContextVars: TRef;
function MakeImp: TRef;
function MakeWarnings: TRef;
function MakeJson: TRef;
{ registers the modules with VmEval.RegisterModule }
procedure Register;
{ makes the types of the modules, once }
procedure InitModMath;

implementation

uses
  Math, BigNum, MathX, Struct, Classes, PyErrors, Codecs, Marshal, PyCodes,
  RandomX, Opcode, VmTypes, VmNum, VmText, VmSeq, VmExc, VmFunc, VmEval,
  VmModSys, PyHash, PyStr;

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

{ the too-many-positional check of _PyArg_UnpackKeywords of getargs.c.
  VmCore.ParseKw phrases it with "at most" where C says "exactly" when
  min = max, because it compares Min with the number of names instead of
  with MaxPos (a fault of VmCore.ParseKw, reported); this check fires
  only when the total-count check does not fire first, and then
  VmCore.ParseKw is not reached with too many positional arguments }
procedure PosMaxCheck(const Fn: string; const A: TArgs;
  NameCount, Min, MaxPos: Integer);
begin
  if (A.Total <= NameCount) and (A.N > MaxPos) then
  begin
    if MaxPos = 0 then
      raise VmCore.TypeErr(Fn + '() takes no positional arguments');
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fn,
      BoolToStr(Min < MaxPos, 'at most', 'exactly'), MaxPos,
      VmCore.Plural(MaxPos), A.N]));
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

{$IFDEF UNIX}
{ ---- libm: the C library of the system, as mathmodule.c calls it ----

  CPython calls the libm of the system for the elementary functions,
  and python3.12 prints the last digit that libm gives. MathX uses
  Fdlibm and the RTL, which can differ by an ulp, so under UNIX the
  routines below call libm directly, with the checks of math_1,
  math_1a, math_2 and is_error of mathmodule.c and with the m_*
  wrappers that mathmodule.c puts in front of libm. On other systems
  (Windows) the MathX routines are used instead, through Run1, Run2
  and the try/except blocks that convert the EMathError of MathX. }

{ errno: Linux keeps it behind __errno_location, Darwin and the BSDs
  behind __error }
{$IFDEF LINUX}
function ErrnoPtr: PLongInt; cdecl; external name '__errno_location';
{$ELSE}
function ErrnoPtr: PLongInt; cdecl; external name '__error';
{$ENDIF}

const
  { EDOM and ERANGE of errno.h on Darwin, Linux and the BSDs }
  cEDOM = 33;
  cERANGE = 34;
  { DBL_MIN of float.h }
  cDblMin: Double = 2.2250738585072014e-308;

function cAcos(X: Double): Double; cdecl; external 'm' name 'acos';
function cAcosh(X: Double): Double; cdecl; external 'm' name 'acosh';
function cAsin(X: Double): Double; cdecl; external 'm' name 'asin';
function cAsinh(X: Double): Double; cdecl; external 'm' name 'asinh';
function cAtan(X: Double): Double; cdecl; external 'm' name 'atan';
function cAtan2(Y, X: Double): Double; cdecl; external 'm' name 'atan2';
function cAtanh(X: Double): Double; cdecl; external 'm' name 'atanh';
function cCbrt(X: Double): Double; cdecl; external 'm' name 'cbrt';
function cCopysign(X, Y: Double): Double; cdecl;
  external 'm' name 'copysign';
function cCos(X: Double): Double; cdecl; external 'm' name 'cos';
function cCosh(X: Double): Double; cdecl; external 'm' name 'cosh';
function cErf(X: Double): Double; cdecl; external 'm' name 'erf';
function cErfc(X: Double): Double; cdecl; external 'm' name 'erfc';
function cExp(X: Double): Double; cdecl; external 'm' name 'exp';
function cExp2(X: Double): Double; cdecl; external 'm' name 'exp2';
function cExpm1(X: Double): Double; cdecl; external 'm' name 'expm1';
function cFabs(X: Double): Double; cdecl; external 'm' name 'fabs';
function cFloor(X: Double): Double; cdecl; external 'm' name 'floor';
function cFma(X, Y, Z: Double): Double; cdecl; external 'm' name 'fma';
function cFmod(X, Y: Double): Double; cdecl; external 'm' name 'fmod';
function cFrexp(X: Double; var E: LongInt): Double; cdecl;
  external 'm' name 'frexp';
function cLdexp(X: Double; E: LongInt): Double; cdecl;
  external 'm' name 'ldexp';
function cLog(X: Double): Double; cdecl; external 'm' name 'log';
function cLog10(X: Double): Double; cdecl; external 'm' name 'log10';
function cLog1p(X: Double): Double; cdecl; external 'm' name 'log1p';
function cLog2(X: Double): Double; cdecl; external 'm' name 'log2';
function cModf(X: Double; var Y: Double): Double; cdecl;
  external 'm' name 'modf';
function cPow(X, Y: Double): Double; cdecl; external 'm' name 'pow';
function cSin(X: Double): Double; cdecl; external 'm' name 'sin';
function cSinh(X: Double): Double; cdecl; external 'm' name 'sinh';
function cSqrt(X: Double): Double; cdecl; external 'm' name 'sqrt';
function cTan(X: Double): Double; cdecl; external 'm' name 'tan';
function cTanh(X: Double): Double; cdecl; external 'm' name 'tanh';

type
  { the libm functions and the m_* wrappers under one calling
    convention, so that a pointer to either can be passed to the
    wrappers below }
  TCLib1 = function(X: Double): Double; cdecl;
  TCLib2 = function(X, Y: Double): Double; cdecl;

{ the FP exceptions are masked around the libm calls, as MathX does,
  so that a hardware trap cannot escape as a Pascal exception }
function LibEnter: TFPUExceptionMask;
begin
  Result := GetExceptionMask;
  SetExceptionMask(Result + [exInvalidOp, exZeroDivide, exOverflow,
    exDenormalized, exUnderflow, exPrecision]);
end;

procedure LibLeave(Old: TFPUExceptionMask);
begin
  ClearExceptions(False);
  SetExceptionMask(Old);
end;

{ a libm call with the exceptions masked; errno is left alone }
function Raw1(F: TCLib1; X: Double): Double;
var
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    Result := F(X);
  finally
    LibLeave(Old);
  end;
end;

function Raw2(F: TCLib2; X, Y: Double): Double;
var
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    Result := F(X, Y);
  finally
    LibLeave(Old);
  end;
end;

procedure RawFrexp(X: Double; out M: Double; out E: LongInt);
var
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    M := cFrexp(X, E);
  finally
    LibLeave(Old);
  end;
end;

procedure RawModf(X: Double; out F, I: Double);
var
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    F := cModf(X, I);
  finally
    LibLeave(Old);
  end;
end;

{ is_error of mathmodule.c, with the errno value that the call left.
  It raises the Python exception that C sets, and returns False only
  for an ERANGE that is an underflow, which C ignores. }
function LibError(E: Integer; X: Double): Boolean;
begin
  Result := True;
  if E = cEDOM then
    raise VmCore.ValueErr('math domain error');
  if E = cERANGE then
  begin
    { an underflow to zero or a subnormal is not an error }
    if System.Abs(X) < 1.5 then
      Exit(False);
    raise VmCore.OverflowErr('math range error');
  end;
  { the unexpected error: PyErr_SetFromErrno(PyExc_ValueError) }
  raise VmCore.ValueErr('[Errno ' + IntToStr(E) + '] ' +
    SysErrorMessage(E));
end;

{ math_1 of mathmodule.c: FUNC1 wraps its function with this }
function Lib1(F: TCLib1; X: Double; CanOverflow: Boolean): Double;
var
  R: Double;
  E: Integer;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    ErrnoPtr^ := 0;
    R := F(X);
    E := ErrnoPtr^;
  finally
    LibLeave(Old);
  end;
  if MathX.IsNaN(R) and not MathX.IsNaN(X) then
    raise VmCore.ValueErr('math domain error');
  if MathX.IsInf(R) and MathX.IsFinite(X) then
  begin
    if CanOverflow then
      raise VmCore.OverflowErr('math range error')
    else
      raise VmCore.ValueErr('math domain error');
  end;
  if MathX.IsFinite(R) and (E <> 0) then
    LibError(E, R);
  Result := R;
end;

{ math_1a of mathmodule.c: FUNC1A wraps its function with this }
function Lib1A(F: TCLib1; X: Double): Double;
var
  R: Double;
  E: Integer;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    ErrnoPtr^ := 0;
    R := F(X);
    E := ErrnoPtr^;
  finally
    LibLeave(Old);
  end;
  if E <> 0 then
    LibError(E, R);
  Result := R;
end;

{ math_2 of mathmodule.c: FUNC2 wraps its function with this }
function Lib2(F: TCLib2; X, Y: Double): Double;
var
  R: Double;
  E: Integer;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    ErrnoPtr^ := 0;
    R := F(X, Y);
    E := ErrnoPtr^;
  finally
    LibLeave(Old);
  end;
  if MathX.IsNaN(R) then
  begin
    if not MathX.IsNaN(X) and not MathX.IsNaN(Y) then
      E := cEDOM
    else
      E := 0;
  end
  else if MathX.IsInf(R) then
  begin
    if MathX.IsFinite(X) and MathX.IsFinite(Y) then
      E := cERANGE
    else
      E := 0;
  end;
  if E <> 0 then
    LibError(E, R);
  Result := R;
end;

{ m_atan2 of mathmodule.c: the special cases, then libm atan2 }
function MAtan2C(Y, X: Double): Double; cdecl;
begin
  if MathX.IsNaN(X) or MathX.IsNaN(Y) then
    Exit(MathX.NaN);
  if MathX.IsInf(Y) then
  begin
    if MathX.IsInf(X) then
    begin
      if MathX.Copysign(1.0, X) = 1.0 then
        Exit(MathX.Copysign(0.25 * MathX.Pi, Y))
      else
        Exit(MathX.Copysign(0.75 * MathX.Pi, Y));
    end;
    Exit(MathX.Copysign(0.5 * MathX.Pi, Y));
  end;
  if MathX.IsInf(X) or (Y = 0.0) then
  begin
    if MathX.Copysign(1.0, X) = 1.0 then
      Exit(MathX.Copysign(0.0, Y))
    else
      Exit(MathX.Copysign(MathX.Pi, Y));
  end;
  Result := Raw2(@cAtan2, Y, X);
end;

{ m_remainder of mathmodule.c }
function MRemC(X, Y: Double): Double; cdecl;
var
  AbsX, AbsY, C, M, R: Double;
begin
  if MathX.IsFinite(X) and MathX.IsFinite(Y) then
  begin
    if Y = 0.0 then
      Exit(MathX.NaN);
    AbsX := System.Abs(X);
    AbsY := System.Abs(Y);
    M := Raw2(@cFmod, AbsX, AbsY);
    C := AbsY - M;
    if M < C then
      R := M
    else if M > C then
      R := -C
    else
      { absx is halfway between two multiples of absy: the even one }
      R := M - 2.0 * Raw2(@cFmod, 0.5 * (AbsX - M), AbsY);
    Exit(MathX.Copysign(1.0, X) * R);
  end;
  if MathX.IsNaN(X) then
    Exit(X);
  if MathX.IsNaN(Y) then
    Exit(Y);
  if MathX.IsInf(X) then
    Exit(MathX.NaN);
  Result := X;
end;

{ m_log of mathmodule.c }
function MLogC(X: Double): Double; cdecl;
begin
  if MathX.IsFinite(X) then
  begin
    if X > 0.0 then
      Exit(Raw1(@cLog, X));
    ErrnoPtr^ := cEDOM;
    if X = 0.0 then
      Exit(-MathX.Inf)
    else
      Exit(MathX.NaN);
  end;
  if MathX.IsNaN(X) then
    Exit(X);
  if X > 0.0 then
    Exit(X);
  ErrnoPtr^ := cEDOM;
  Result := MathX.NaN;
end;

{ m_log2 of mathmodule.c }
function MLog2C(X: Double): Double; cdecl;
begin
  if not MathX.IsFinite(X) then
  begin
    if MathX.IsNaN(X) then
      Exit(X);
    if X > 0.0 then
      Exit(X);
    ErrnoPtr^ := cEDOM;
    Exit(MathX.NaN);
  end;
  if X > 0.0 then
    Exit(Raw1(@cLog2, X));
  ErrnoPtr^ := cEDOM;
  if X = 0.0 then
    Result := -MathX.Inf
  else
    Result := MathX.NaN;
end;

{ m_log10 of mathmodule.c }
function MLog10C(X: Double): Double; cdecl;
begin
  if MathX.IsFinite(X) then
  begin
    if X > 0.0 then
      Exit(Raw1(@cLog10, X));
    ErrnoPtr^ := cEDOM;
    if X = 0.0 then
      Exit(-MathX.Inf)
    else
      Exit(MathX.NaN);
  end;
  if MathX.IsNaN(X) then
    Exit(X);
  if X > 0.0 then
    Exit(X);
  ErrnoPtr^ := cEDOM;
  Result := MathX.NaN;
end;

{ _Py_log1p of Modules/_math.h, which m_log1p names }
function MLog1pC(X: Double): Double; cdecl;
begin
  { the sign of zero is kept here, as _Py_log1p does on all platforms }
  if X = 0.0 then
    Exit(X);
  Result := Raw1(@cLog1p, X);
end;

{ round of C for a non-negative argument: half away from zero }
function CRoundPos(X: Double): LongInt;
var
  F: Double;
begin
  F := Trunc(X);
  if X - F >= 0.5 then
    Result := Trunc(F) + 1
  else
    Result := Trunc(F);
end;

{ m_sinpi of mathmodule.c: sin(pi * x), accurate near whole numbers }
function MSinpiC(X: Double): Double; cdecl;
var
  Y, R: Double;
begin
  Y := Raw2(@cFmod, System.Abs(X), 2.0);
  case CRoundPos(2.0 * Y) of
    0: R := Raw1(@cSin, MathX.Pi * Y);
    1: R := Raw1(@cCos, MathX.Pi * (Y - 0.5));
    { not -sin(pi * (Y - 1)): that would give -0.0 for Y = 1 }
    2: R := Raw1(@cSin, MathX.Pi * (1.0 - Y));
    3: R := -Raw1(@cCos, MathX.Pi * (Y - 1.5));
  else
    R := Raw1(@cSin, MathX.Pi * (Y - 2.0));
  end;
  Result := MathX.Copysign(1.0, X) * R;
end;

{ the Lanczos coefficients of mathmodule.c, for m_tgamma and
  m_lgamma }
const
  cLanczosG: Double = 6.024680040776729583740234375;
  cLanczosGMinusHalf: Double = 5.524680040776729583740234375;
  cLogPi: Double = 1.144729885849400174143427351353058711647;
  cLanczosNum: array[0..12] of Double = (
    23531376880.410759688572007674451636754734846804940,
    42919803642.649098768957899047001988850926355848959,
    35711959237.355668049440185451547166705960488635843,
    17921034426.037209699919755754458931112671403265390,
    6039542586.3520280050642916443072979210699388420708,
    1439720407.3117216736632230727949123939715485786772,
    248874557.86205415651146038641322942321632125127801,
    31426415.585400194380614231628318205362874684987640,
    2876370.6289353724412254090516208496135991145378768,
    186056.26539522349504029498971604569928220784236328,
    8071.6720023658162106380029022722506138218516325024,
    210.82427775157934587250973392071336271166969580291,
    2.5066282746310002701649081771338373386264310793408);
  { the denominator is x * (x + 1) * ... * (x + 11) }
  cLanczosDen: array[0..12] of Double = (
    0.0, 39916800.0, 120543840.0, 150917976.0, 105258076.0, 45995730.0,
    13339535.0, 2637558.0, 357423.0, 32670.0, 1925.0, 66.0, 1.0);
  { gamma for the small positive integers, 1 to 23 }
  cGammaIntegral: array[1..23] of Double = (
    1.0, 1.0, 2.0, 6.0, 24.0, 120.0, 720.0, 5040.0, 40320.0, 362880.0,
    3628800.0, 39916800.0, 479001600.0, 6227020800.0, 87178291200.0,
    1307674368000.0, 20922789888000.0, 355687428096000.0,
    6402373705728000.0, 121645100408832000.0, 2432902008176640000.0,
    51090942171709440000.0, 1124000727777607680000.0);

{ lanczos_sum of mathmodule.c, for x above 0 }
function LanczosSumC(X: Double): Double;
var
  Num, Den: Double;
  I: Integer;
begin
  Num := 0.0;
  Den := 0.0;
  { for large x the plain way could overflow: then count in 1 / x }
  if X < 5.0 then
    for I := 12 downto 0 do
    begin
      Num := Num * X + cLanczosNum[I];
      Den := Den * X + cLanczosDen[I];
    end
  else
    for I := 0 to 12 do
    begin
      Num := Num / X + cLanczosNum[I];
      Den := Den / X + cLanczosDen[I];
    end;
  Result := Num / Den;
end;

{ m_tgamma of mathmodule.c: CPython's own gamma, over libm. It sets
  errno where C sets it and returns a value; math_1a, which wraps it,
  raises the error. }
function MTgammaC(X: Double): Double; cdecl;
var
  AbsX, Y, Z, Q, R, SqrtPow: Double;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    if not MathX.IsFinite(X) then
    begin
      if MathX.IsNaN(X) or (X > 0.0) then
        Exit(X);
      ErrnoPtr^ := cEDOM;
      Exit(MathX.NaN);
    end;
    if X = 0.0 then
    begin
      ErrnoPtr^ := cEDOM;
      Exit(MathX.Copysign(MathX.Inf, X));
    end;
    if X = Raw1(@cFloor, X) then
    begin
      if X < 0.0 then
      begin
        ErrnoPtr^ := cEDOM;
        Exit(MathX.NaN);
      end;
      if X <= 23.0 then
        Exit(cGammaIntegral[Trunc(X)]);
    end;
    AbsX := System.Abs(X);
    { tiny arguments: tgamma(x) is about 1 / x }
    if AbsX < 1e-20 then
    begin
      R := 1.0 / X;
      if MathX.IsInf(R) then
        ErrnoPtr^ := cERANGE;
      Exit(R);
    end;
    { large arguments: overflow above 200, underflow below -200 }
    if AbsX > 200.0 then
    begin
      if X < 0.0 then
        Exit(0.0 / MSinpiC(X));
      ErrnoPtr^ := cERANGE;
      Exit(MathX.Inf);
    end;
    Y := AbsX + cLanczosGMinusHalf;
    { the error of this sum }
    if AbsX > cLanczosGMinusHalf then
    begin
      Q := Y - AbsX;
      Z := Q - cLanczosGMinusHalf;
    end
    else
    begin
      Q := Y - cLanczosGMinusHalf;
      Z := Q - AbsX;
    end;
    Z := Z * cLanczosG / Y;
    if X < 0.0 then
    begin
      { the reflection formula leads to the positive side }
      R := -MathX.Pi / MSinpiC(AbsX) / AbsX * Raw1(@cExp, Y) /
        LanczosSumC(AbsX);
      R := R - Z * R;
      if AbsX < 140.0 then
        R := R / Raw2(@cPow, Y, AbsX - 0.5)
      else
      begin
        { in two steps, as the whole power would overflow }
        SqrtPow := Raw2(@cPow, Y, AbsX / 2.0 - 0.25);
        R := R / SqrtPow;
        R := R / SqrtPow;
      end;
    end
    else
    begin
      R := LanczosSumC(AbsX) / Raw1(@cExp, Y);
      R := R + Z * R;
      if AbsX < 140.0 then
        R := R * Raw2(@cPow, Y, AbsX - 0.5)
      else
      begin
        SqrtPow := Raw2(@cPow, Y, AbsX / 2.0 - 0.25);
        R := R * SqrtPow;
        R := R * SqrtPow;
      end;
    end;
    if MathX.IsInf(R) then
      ErrnoPtr^ := cERANGE;
    Result := R;
  finally
    LibLeave(Old);
  end;
end;

{ m_lgamma of mathmodule.c, over libm; see MTgammaC }
function MLgammaC(X: Double): Double; cdecl;
var
  AbsX, R: Double;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    if not MathX.IsFinite(X) then
    begin
      if MathX.IsNaN(X) then
        Exit(X);
      Exit(MathX.Inf);
    end;
    if (X = Raw1(@cFloor, X)) and (X <= 2.0) then
    begin
      if X <= 0.0 then
      begin
        ErrnoPtr^ := cEDOM;
        Exit(MathX.Inf);
      end;
      { lgamma(1) = lgamma(2) = 0 }
      Exit(0.0);
    end;
    AbsX := System.Abs(X);
    if AbsX < 1e-20 then
      Exit(-Raw1(@cLog, AbsX));
    R := Raw1(@cLog, LanczosSumC(AbsX)) - cLanczosG;
    R := R + (AbsX - 0.5) *
      (Raw1(@cLog, AbsX + cLanczosG - 0.5) - 1.0);
    if X < 0.0 then
      { the reflection formula }
      R := cLogPi - Raw1(@cLog, System.Abs(MSinpiC(AbsX))) -
        Raw1(@cLog, AbsX) - R;
    if MathX.IsInf(R) then
      ErrnoPtr^ := cERANGE;
    Result := R;
  finally
    LibLeave(Old);
  end;
end;

{ math_fmod_impl of mathmodule.c }
function FFmodC(X, Y: Double): Double;
var
  R: Double;
  E: Integer;
  Old: TFPUExceptionMask;
begin
  { fmod(x, +/-inf) returns x for finite x }
  if MathX.IsInf(Y) and MathX.IsFinite(X) then
    Exit(X);
  Old := LibEnter;
  try
    ErrnoPtr^ := 0;
    R := cFmod(X, Y);
    E := ErrnoPtr^;
  finally
    LibLeave(Old);
  end;
  if MathX.IsNaN(R) then
  begin
    if not MathX.IsNaN(X) and not MathX.IsNaN(Y) then
      E := cEDOM
    else
      E := 0;
  end;
  if E <> 0 then
    LibError(E, R);
  Result := R;
end;

{ math_pow_impl of mathmodule.c }
function FPowC(X, Y: Double): Double;
var
  R: Double;
  E: Integer;
  OddY: Boolean;
  Old: TFPUExceptionMask;
begin
  E := 0;
  R := 0.0;
  if not MathX.IsFinite(X) or not MathX.IsFinite(Y) then
  begin
    { the IEEE specials, to cope with platforms whose libm does not
      match C99 }
    if MathX.IsNaN(X) then
      { NaN**0 = 1 }
      if Y = 0.0 then
        R := 1.0
      else
        R := X
    else if MathX.IsNaN(Y) then
      { 1**NaN = 1 }
      if X = 1.0 then
        R := 1.0
      else
        R := Y
    else if MathX.IsInf(X) then
    begin
      OddY := MathX.IsFinite(Y) and
        (Raw2(@cFmod, System.Abs(Y), 2.0) = 1.0);
      if Y > 0.0 then
        if OddY then
          R := X
        else
          R := System.Abs(X)
      else if Y = 0.0 then
        R := 1.0
      else if OddY then
        R := MathX.Copysign(0.0, X)
      else
        R := 0.0;
    end
    else
    begin
      { y is infinite }
      if System.Abs(X) = 1.0 then
        R := 1.0
      else if (Y > 0.0) and (System.Abs(X) > 1.0) then
        R := Y
      else if (Y < 0.0) and (System.Abs(X) < 1.0) then
        R := -Y
      else
        R := 0.0;
    end;
  end
  else
  begin
    { let libm handle finite**finite }
    Old := LibEnter;
    try
      ErrnoPtr^ := 0;
      R := cPow(X, Y);
      E := ErrnoPtr^;
    finally
      LibLeave(Old);
    end;
    if not MathX.IsFinite(R) then
    begin
      if MathX.IsNaN(R) then
        { (-ve)**(finite non-integer) }
        E := cEDOM
      else if MathX.IsInf(R) then
      begin
        { (+/-0.)**negative, or the overflow of x**y }
        if X = 0.0 then
          E := cEDOM
        else
          E := cERANGE;
      end;
    end;
  end;
  if E <> 0 then
    LibError(E, R);
  Result := R;
end;

{ the ldexp call of math_ldexp_impl, after the checks that the
  wrapper here keeps }
function FLdexpC(X: Double; E: LongInt): Double;
var
  R: Double;
  Err: Integer;
  Old: TFPUExceptionMask;
begin
  Old := LibEnter;
  try
    ErrnoPtr^ := 0;
    R := cLdexp(X, E);
    Err := ErrnoPtr^;
  finally
    LibLeave(Old);
  end;
  if MathX.IsInf(R) then
    Err := cERANGE;
  if Err <> 0 then
    LibError(Err, R);
  Result := R;
end;

{ vector_norm of mathmodule.c, for hypot and dist. dl_mul is the fma
  of libm here, as it is in C on a platform with a reliable fma; the
  Dekker splitting of DlMul gives the same pair. }
function VectorNormC(const InVec: array of Double; Max: Double;
  FoundNan: Boolean): Double;
var
  Vec: array of Double;
  I, N, MaxE: LongInt;
  X, Z, Scale, CSum, Frac1, Frac2, H, PrLo: Double;
  Old: TFPUExceptionMask;
begin
  N := Length(InVec);
  if MathX.IsInf(Max) then
    Exit(Max);
  if FoundNan then
    Exit(MathX.NaN);
  if (Max = 0.0) or (N <= 1) then
    Exit(Max);
  Old := LibEnter;
  try
    SetLength(Vec, N);
    for I := 0 to N - 1 do
      Vec[I] := InVec[I];
    X := cFrexp(Max, MaxE);
    if MaxE < -1023 then
    begin
      { ldexp(1.0, -MaxE) would overflow: make the subnormals
        normal first }
      for I := 0 to N - 1 do
        Vec[I] := Vec[I] / cDblMin;
      Result := cDblMin * VectorNormC(Vec, Max / cDblMin, FoundNan);
      Exit;
    end;
    Scale := cLdexp(1.0, -MaxE);
    CSum := 1.0;
    Frac1 := 0.0;
    Frac2 := 0.0;
    for I := 0 to N - 1 do
    begin
      X := Vec[I] * Scale;
      Z := X * X;
      { dl_mul(X, X) and dl_fast_sum(CSum, Z) }
      PrLo := cFma(X, X, -Z);
      X := CSum + Z;
      Frac2 := Frac2 + ((CSum - X) + Z);
      CSum := X;
      Frac1 := Frac1 + PrLo;
    end;
    H := cSqrt(CSum - 1.0 + (Frac1 + Frac2));
    Z := -H * H;
    PrLo := cFma(-H, H, -Z);
    X := CSum + Z;
    Frac2 := Frac2 + ((CSum - X) + Z);
    CSum := X;
    Frac1 := Frac1 + PrLo;
    X := CSum - 1.0 + (Frac1 + Frac2);
    H := H + X / (2.0 * H);
    Result := H / Scale;
  finally
    LibLeave(Old);
  end;
end;

{ math_hypot of mathmodule.c }
function HypotNormC(const Coords: array of Double): Double;
var
  Vals: array of Double;
  I: Integer;
  Max, X: Double;
  FoundNan: Boolean;
begin
  Max := 0.0;
  FoundNan := False;
  SetLength(Vals, Length(Coords));
  for I := 0 to High(Coords) do
  begin
    X := System.Abs(Coords[I]);
    Vals[I] := X;
    if MathX.IsNaN(X) then
      FoundNan := True;
    if X > Max then
      Max := X;
  end;
  Result := VectorNormC(Vals, Max, FoundNan);
end;

{ the vector_norm part of math_dist_impl of mathmodule.c }
function DistNormC(const DP, DQ: array of Double): Double;
var
  Diffs: array of Double;
  I: Integer;
  Max, X: Double;
  FoundNan: Boolean;
begin
  Max := 0.0;
  FoundNan := False;
  SetLength(Diffs, Length(DP));
  for I := 0 to High(DP) do
  begin
    X := System.Abs(DP[I] - DQ[I]);
    Diffs[I] := X;
    if MathX.IsNaN(X) then
      FoundNan := True;
    if X > Max then
      Max := X;
  end;
  Result := VectorNormC(Diffs, Max, FoundNan);
end;

{ the m_* wrapper that loghelper calls for the float and the int
  path, by which log (0), log2 (1) and log10 (2) }
function LogFuncC(Which: Integer; X: Double): Double;
begin
  case Which of
    0: Result := MLogC(X);
    1: Result := MLog2C(X);
  else
    Result := MLog10C(X);
  end;
end;
{$ENDIF}

{ ---- the elementary functions, chosen per system ----

  Each F* routine has the contract of the Math* wrapper that calls
  it: it returns the Double or raises the Python exception. Under
  UNIX it is the port of the mathmodule.c wrapper over libm; on
  other systems it is the MathX routine, with its EMathError
  converted by Run1, Run2 or MathRaise. }

{ FUNC1(acos, acos, 0) }
function FAcos(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAcos, X, False);
  {$ELSE}
  Result := Run1(@MathX.Acos, X);
  {$ENDIF}
end;

{ FUNC1(acosh, acosh, 0) }
function FAcosh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAcosh, X, False);
  {$ELSE}
  Result := Run1(@MathX.Acosh, X);
  {$ENDIF}
end;

{ FUNC1(asin, asin, 0) }
function FAsin(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAsin, X, False);
  {$ELSE}
  Result := Run1(@MathX.Asin, X);
  {$ENDIF}
end;

{ FUNC1(asinh, asinh, 0) }
function FAsinh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAsinh, X, False);
  {$ELSE}
  Result := Run1(@MathX.Asinh, X);
  {$ENDIF}
end;

{ FUNC1(atan, atan, 0) }
function FAtan(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAtan, X, False);
  {$ELSE}
  Result := Run1(@MathX.Atan, X);
  {$ENDIF}
end;

{ FUNC1(atanh, atanh, 0) }
function FAtanh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cAtanh, X, False);
  {$ELSE}
  Result := Run1(@MathX.Atanh, X);
  {$ENDIF}
end;

{ FUNC1(cbrt, cbrt, 0) }
function FCbrt(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cCbrt, X, False);
  {$ELSE}
  Result := Run1(@MathX.Cbrt, X);
  {$ENDIF}
end;

{ FUNC1(cos, cos, 0) }
function FCos(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cCos, X, False);
  {$ELSE}
  Result := Run1(@MathX.Cos, X);
  {$ENDIF}
end;

{ FUNC1(cosh, cosh, 1) }
function FCosh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cCosh, X, True);
  {$ELSE}
  Result := Run1(@MathX.Cosh, X);
  {$ENDIF}
end;

{ FUNC1A(erf, erf) }
function FErf(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1A(@cErf, X);
  {$ELSE}
  Result := Run1(@MathX.Erf, X);
  {$ENDIF}
end;

{ FUNC1A(erfc, erfc) }
function FErfc(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1A(@cErfc, X);
  {$ELSE}
  Result := Run1(@MathX.Erfc, X);
  {$ENDIF}
end;

{ FUNC1(exp, exp, 1) }
function FExp(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cExp, X, True);
  {$ELSE}
  Result := Run1(@MathX.Exp, X);
  {$ENDIF}
end;

{ FUNC1(exp2, exp2, 1) }
function FExp2(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cExp2, X, True);
  {$ELSE}
  Result := Run1(@MathX.Exp2, X);
  {$ENDIF}
end;

{ FUNC1(expm1, expm1, 1) }
function FExpm1(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cExpm1, X, True);
  {$ELSE}
  Result := Run1(@MathX.Expm1, X);
  {$ENDIF}
end;

{ FUNC1(fabs, fabs, 0) }
function FFabs(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cFabs, X, False);
  {$ELSE}
  Result := Run1(@MathX.Fabs, X);
  {$ENDIF}
end;

{ FUNC1A(gamma, m_tgamma) }
function FGamma(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1A(@MTgammaC, X);
  {$ELSE}
  Result := Run1(@MathX.Gamma, X);
  {$ENDIF}
end;

{ FUNC1A(lgamma, m_lgamma) }
function FLgamma(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1A(@MLgammaC, X);
  {$ELSE}
  Result := Run1(@MathX.Lgamma, X);
  {$ENDIF}
end;

{ FUNC1(log1p, m_log1p, 0) }
function FLog1p(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@MLog1pC, X, False);
  {$ELSE}
  Result := Run1(@MathX.Log1p, X);
  {$ENDIF}
end;

{ FUNC1(sin, sin, 0) }
function FSin(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cSin, X, False);
  {$ELSE}
  Result := Run1(@MathX.Sin, X);
  {$ENDIF}
end;

{ FUNC1(sinh, sinh, 1) }
function FSinh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cSinh, X, True);
  {$ELSE}
  Result := Run1(@MathX.Sinh, X);
  {$ENDIF}
end;

{ FUNC1(sqrt, sqrt, 0) }
function FSqrt(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cSqrt, X, False);
  {$ELSE}
  Result := Run1(@MathX.Sqrt, X);
  {$ENDIF}
end;

{ FUNC1(tan, tan, 0) }
function FTan(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cTan, X, False);
  {$ELSE}
  Result := Run1(@MathX.Tan, X);
  {$ENDIF}
end;

{ FUNC1(tanh, tanh, 0) }
function FTanh(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@cTanh, X, False);
  {$ELSE}
  Result := Run1(@MathX.Tanh, X);
  {$ENDIF}
end;

{ FUNC2(atan2, m_atan2): the arguments are (y, x) }
function FAtan2(Y, X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib2(@MAtan2C, Y, X);
  {$ELSE}
  Result := Run2(@MathX.Atan2, Y, X);
  {$ENDIF}
end;

{ FUNC2(copysign, copysign) }
function FCopysign(X, Y: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib2(@cCopysign, X, Y);
  {$ELSE}
  Result := Run2(@MathX.Copysign, X, Y);
  {$ENDIF}
end;

{ FUNC2(remainder, m_remainder) }
function FRem(X, Y: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib2(@MRemC, X, Y);
  {$ELSE}
  Result := Run2(@MathX.Remainder, X, Y);
  {$ENDIF}
end;

{ math_fmod_impl }
function FFmod(X, Y: Double): Double;
begin
  {$IFDEF UNIX}
  Result := FFmodC(X, Y);
  {$ELSE}
  Result := Run2(@MathX.Fmod, X, Y);
  {$ENDIF}
end;

{ math_pow_impl }
function FPow(X, Y: Double): Double;
begin
  {$IFDEF UNIX}
  Result := FPowC(X, Y);
  {$ELSE}
  Result := Run2(@MathX.Pow, X, Y);
  {$ENDIF}
end;

{ loghelper of mathmodule.c for a float: math_1(arg, m_log, 0) }
function FLog(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@MLogC, X, False);
  {$ELSE}
  Result := Run1(@MLog, X);
  {$ENDIF}
end;

function FLog2(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@MLog2C, X, False);
  {$ELSE}
  Result := Run1(@MLog2, X);
  {$ENDIF}
end;

function FLog10(X: Double): Double;
begin
  {$IFDEF UNIX}
  Result := Lib1(@MLog10C, X, False);
  {$ELSE}
  Result := Run1(@MLog10, X);
  {$ENDIF}
end;

{ math_frexp_impl }
procedure FFrexp(X: Double; out M: Double; out E: LongInt);
begin
  {$IFDEF UNIX}
  { the special cases directly, to sidestep platform differences }
  if MathX.IsNaN(X) or MathX.IsInf(X) or (X = 0.0) then
  begin
    M := X;
    E := 0;
    Exit;
  end;
  RawFrexp(X, M, E);
  {$ELSE}
  MathX.Frexp(X, M, E);
  {$ENDIF}
end;

{ math_modf_impl }
procedure FModf(X: Double; out F, I: Double);
begin
  {$IFDEF UNIX}
  { the special cases directly, as math_modf_impl does }
  if not MathX.IsFinite(X) then
  begin
    if MathX.IsInf(X) then
    begin
      F := MathX.Copysign(0.0, X);
      I := X;
    end
    else
    begin
      F := X;
      I := X;
    end;
    Exit;
  end;
  RawModf(X, F, I);
  {$ELSE}
  MathX.Modf(X, F, I);
  {$ENDIF}
end;

{ the ldexp call of math_ldexp_impl, after its checks }
function FLdexpRun(X: Double; E: LongInt): Double;
begin
  {$IFDEF UNIX}
  Result := FLdexpC(X, E);
  {$ELSE}
  try
    Result := MathX.Ldexp(X, E);
  except
    on E2: EMathError do
      MathRaise(E2);
  end;
  {$ENDIF}
end;

{ math_hypot }
function FHypot(const Coords: array of Double): Double;
begin
  {$IFDEF UNIX}
  Result := HypotNormC(Coords);
  {$ELSE}
  Result := MathX.Hypot(Coords);
  {$ENDIF}
end;

{ math_dist_impl, after its length check }
function FDist(const DP, DQ: array of Double): Double;
begin
  {$IFDEF UNIX}
  Result := DistNormC(DP, DQ);
  {$ELSE}
  try
    Result := MathX.Dist(DP, DQ);
  except
    on E: EMathError do
      MathRaise(E);
  end;
  {$ENDIF}
end;

{ ==== math: Modules/mathmodule.c ==== }

{ the functions that math_1 wraps (FUNC1 and FUNC1A) }

function MathAcos(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAcos(VmCore.FloatVal(A.Arg(0))));
end;

function MathAcosh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAcosh(VmCore.FloatVal(A.Arg(0))));
end;

function MathAsin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAsin(VmCore.FloatVal(A.Arg(0))));
end;

function MathAsinh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAsinh(VmCore.FloatVal(A.Arg(0))));
end;

function MathAtan(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAtan(VmCore.FloatVal(A.Arg(0))));
end;

function MathAtanh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FAtanh(VmCore.FloatVal(A.Arg(0))));
end;

function MathCbrt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FCbrt(VmCore.FloatVal(A.Arg(0))));
end;

function MathCos(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FCos(VmCore.FloatVal(A.Arg(0))));
end;

function MathCosh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FCosh(VmCore.FloatVal(A.Arg(0))));
end;

function MathErf(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FErf(VmCore.FloatVal(A.Arg(0))));
end;

function MathErfc(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FErfc(VmCore.FloatVal(A.Arg(0))));
end;

function MathExp(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FExp(VmCore.FloatVal(A.Arg(0))));
end;

function MathExp2(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FExp2(VmCore.FloatVal(A.Arg(0))));
end;

function MathExpm1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FExpm1(VmCore.FloatVal(A.Arg(0))));
end;

function MathFabs(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FFabs(VmCore.FloatVal(A.Arg(0))));
end;

function MathGamma(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FGamma(VmCore.FloatVal(A.Arg(0))));
end;

function MathLgamma(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FLgamma(VmCore.FloatVal(A.Arg(0))));
end;

function MathLog1p(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FLog1p(VmCore.FloatVal(A.Arg(0))));
end;

function MathSin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FSin(VmCore.FloatVal(A.Arg(0))));
end;

function MathSinh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FSinh(VmCore.FloatVal(A.Arg(0))));
end;

function MathSqrt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FSqrt(VmCore.FloatVal(A.Arg(0))));
end;

function MathTan(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FTan(VmCore.FloatVal(A.Arg(0))));
end;

function MathTanh(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewFloat(FTanh(VmCore.FloatVal(A.Arg(0))));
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
  Result := VmCore.NewFloat(FAtan2(X, Y));
end;

function MathCopysign(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(FCopysign(X, Y));
end;

function MathRemainder(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(FRem(X, Y));
end;

function MathFmod(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(FFmod(X, Y));
end;

function MathPow(S: TVmObj; const A: TArgs): TRef;
var
  X, Y: Double;
begin
  X := VmCore.FloatVal(A.Arg(0));
  Y := VmCore.FloatVal(A.Arg(1));
  Result := VmCore.NewFloat(FPow(X, Y));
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
  E: LongInt;
  R1, R2: TRef;
begin
  X := VmCore.FloatVal(A.Arg(0));
  FFrexp(X, M, E);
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
  FModf(X, F, I);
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
  Result := VmCore.NewFloat(FLdexpRun(X, LongInt(E)));
end;

{ math.log, math.log2 and math.log10: loghelper of mathmodule.c }

function LogHelper(O: TVmObj; Which: Integer): TRef;
var
  X, M: Double;
  E: Integer;
  B: BigNum.TBigNum;
begin
  if VmCore.IsInt(O) then
  begin
    { loghelper of mathmodule.c for an int }
    B := VmCore.BigOf(O);
    if BigNum.BigSign(B) <= 0 then
      raise VmCore.ValueErr('math domain error');
    {$IFDEF UNIX}
    M := BigNum.BigScaleToDouble(B, 0);
    if not MathX.IsInf(M) then
      X := LogFuncC(Which, M)
    else
    begin
      { the conversion overflowed: the _PyLong_Frexp path of C }
      E := BigNum.BigBitLength(B);
      M := BigNum.BigScaleToDouble(B, -E);
      if M = 1.0 then
      begin
        M := 0.5;
        Inc(E);
      end;
      X := LogFuncC(Which, M) + LogFuncC(Which, 2.0) * E;
    end;
    {$ELSE}
    try
      case Which of
        0: X := MathX.Log(B);
        1: X := MathX.Log2(B);
      else
        X := MathX.Log10(B);
      end;
    except
      on E2: EMathError do
        MathRaise(E2);
    end;
    {$ENDIF}
    Exit(VmCore.NewFloat(X));
  end;
  X := VmCore.FloatVal(O);
  case Which of
    0: X := FLog(X);
    1: X := FLog2(X);
  else
    X := FLog10(X);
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
  V := FHypot(Coords);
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
  V := FDist(DP, DQ);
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
  PosMaxCheck('prod', A, 2, 1, 1);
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
  PosMaxCheck('nextafter', A, 3, 2, 2);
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
  PosMaxCheck('isclose', A, 4, 2, 2);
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
    { the codes of the compiled format, one per group with its repeat
      count, as the formatcode array of _struct.c keeps them, their
      number and whether it is native; they belong to Eng, not to
      Format, which a failed __init__ has already replaced, as in C }
    Codes: TCharArray;
    Repeats: TInt64Array;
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
  TInt64Array = array of Int64;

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
{ sizeof(long) of the C of the system, as Struct.CNativeLong;
  declared here too, because that constant is private to Struct }
const
  {$IF Defined(CPU64) and not Defined(WINDOWS)}
  CNativeLong = 8;
  {$ELSE}
  CNativeLong = 4;
  {$ENDIF}

function CodeSizeOf(Code: Char; Native: Boolean): Integer;
begin
  case Code of
    'b', 'B': Result := 1;
    'h', 'H': Result := 2;
    'i', 'I': Result := 4;
    'l', 'L': if Native then Result := CNativeLong else Result := 4;
    'q', 'Q': Result := 8;
    'n', 'N', 'P':
      if Native then
        Result := SizeOf(Pointer)
      else
        Result := 0;
    else
      Result := 0;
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

{ the first pass of prepare_s: the codes of the format, one per group
  with its repeat count as the formatcode array of _struct.c keeps
  them, the number of formatcodes and whether the format is native;
  the format must be valid, for the Struct exists. A repeat count is
  not expanded, so a huge count costs no memory, as in C }
procedure ScanFormat(const Fmt: RawByteString; out Codes: TCharArray;
  out Repeats: TInt64Array; out NCodes: Int64; out Native: Boolean);
var
  P: Integer;
  Num: Int64;
  C: Char;
begin
  Codes := nil;
  Repeats := nil;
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
          { the count is the length, and there is one value }
          SetLength(Codes, Length(Codes) + 1);
          Codes[High(Codes)] := C;
          SetLength(Repeats, Length(Repeats) + 1);
          Repeats[High(Repeats)] := 1;
          Inc(NCodes);
        end;
      'x': ;
      else
        if Num > 0 then
        begin
          SetLength(Codes, Length(Codes) + 1);
          Codes[High(Codes)] := C;
          SetLength(Repeats, Length(Repeats) + 1);
          Repeats[High(Repeats)] := Num;
          Inc(NCodes);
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

{ the values from the index V on as zeros, for the error path of a
  pack_into: C has already written the fields before the failing
  value and leaves the rest as the memset made them }
procedure ZeroFrom(SS: TVmStruct; var Values: Struct.TStructValues;
  V: Integer);
var
  G: Integer;
  R, Base: Int64;
begin
  Base := 0;
  for G := 0 to High(SS.Codes) do
  begin
    R := 0;
    while R < SS.Repeats[G] do
    begin
      if Base + R >= V then
        Values[Base + R] := ZeroValue(SS.Codes[G]);
      Inc(R);
    end;
    Base := Base + SS.Repeats[G];
  end;
end;

{ the values from Start, converted in the order of the format; the
  caller has checked the count against Eng.Count, so the indices stay
  in range }
function ConvertAll(SS: TVmStruct; const A: TArgs; Start: Integer):
  Struct.TStructValues;
var
  Codes: TCharArray;
  Repeats: TInt64Array;
  Native: Boolean;
  G, R, V: Integer;
begin
  Result := nil;
  Codes := SS.Codes;
  Repeats := SS.Repeats;
  Native := SS.Native;
  SetLength(Result, A.N - Start);
  V := 0;
  for G := 0 to High(Codes) do
  begin
    R := 0;
    while R < Repeats[G] do
    begin
      Result[V] := ConvertValue(A.Arg(Start + V), Codes[G], Native);
      Inc(V);
      Inc(R);
    end;
  end;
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
  Repeats: TInt64Array;
  Values: Struct.TStructValues;
  Native: Boolean;
  G, R, V, N: Integer;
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
  Repeats := SS.Repeats;
  Native := SS.Native;
  SetLength(Values, N - 2);
  V := 0;
  for G := 0 to High(Codes) do
  begin
    R := 0;
    while R < Repeats[G] do
    begin
      try
        Values[V] := ConvertValue(A.Arg(Start + 2 + V), Codes[G],
          Native);
      except
        on E: EVmError do
        begin
          { C has already written the fields before the failing
            value }
          ZeroFrom(SS, Values, V);
          PackMove(Eng, Values, Buf.P + Offset);
          raise;
        end;
      end;
      Inc(V);
      Inc(R);
    end;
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
  S.Repeats := nil;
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
  ScanFormat(TVmBytes(F).S, SS.Codes, SS.Repeats, SS.NCodes,
    SS.Native);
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

{ ==== _bisect: Modules/_bisectmodule.c ==== }

{ get_sq_item of _bisectmodule.c: the sq_item slot of the type, or the
  TypeError that C raises for a type without it }
function BisectSqItem(O: TVmObj): TItemFn;
var
  N: string;
begin
  Result := TItemFn(O.Typ.S[sqItem]);
  if Result <> nil then
    Exit;
  N := Copy(O.Typ.Name, 1, 200);
  if O.Typ.S[mpSub] <> nil then
    raise VmCore.TypeErr(N + ' is not a sequence');
  raise VmCore.TypeErr('''' + N + ''' object does not support indexing');
end;

{ the lo argument of the clinic code: _PyNumber_Index and then
  PyLong_AsSsize_t, whose overflow message this is }
function BisectLo(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  with TVmInt(VmCore.Ob(R)) do
    if IsBig then
      raise VmCore.OverflowErr('Python int too large to convert to C ' +
        'ssize_t')
    else
      Result := V;
end;

{ the hi argument: _Py_convert_optional_to_ssize_t of modsupport.c.
  None leaves the default -1; an index goes through PyNumber_AsSsize_t,
  which is VmCore.IndexInt with its overflow message }
function BisectHi(O: TVmObj): Int64;
begin
  if O = VmCore.NoneO then
    Exit(-1);
  if not VmCore.HasIndex(O) then
    raise VmCore.TypeErr('argument should be integer or None, not ''' +
      Copy(O.Typ.Name, 1, 200) + '''');
  Result := VmCore.IndexInt(O);
end;

{ the arguments of the four functions, as the clinic code parses them:
  a and x required, lo = 0, hi = None, key = None keyword-only }
procedure BisectArgs(const Fn: string; const A: TArgs;
  out AO, XO, KeyO: TVmObj; out Lo, Hi: Int64);
var
  P: TObjs;
begin
  P := VmCore.ParseKw(Fn, A, ['a', 'x', 'lo', 'hi', 'key'], 2, 0, 4);
  AO := P[0];
  XO := P[1];
  if P[2] = nil then
    Lo := 0
  else
    Lo := BisectLo(P[2]);
  if P[3] = nil then
    Hi := -1
  else
    Hi := BisectHi(P[3]);
  if P[4] = nil then
    KeyO := VmCore.NoneO
  else
    KeyO := P[4];
end;

{ internal_bisect_right of _bisectmodule.c }
function BisectRightInner(List, Item: TVmObj; Lo, Hi: Int64;
  Key: TVmObj): Int64;
var
  SqItem: TItemFn;
  LItem, R: TRef;
  Mid: Int64;
  Res: Boolean;
  Tp: TVmType;
  Cmp: CodePointer;
  LI: TVmObj;
begin
  if Lo < 0 then
    raise VmCore.ValueErr('lo must be non-negative');
  if Hi = -1 then
    Hi := VmCore.LenOf(List);
  SqItem := BisectSqItem(List);
  VmCore.EnterCall(' in _bisect.bisect_right');
  try
    Tp := Item.Typ;
    Cmp := Tp.S[sRich];
    while Lo < Hi do
    begin
      { the unsigned addition of C, which cannot overflow }
      Mid := Int64((UInt64(Lo) + UInt64(Hi)) div 2);
      LItem := SqItem(List, Mid);
      LI := VmCore.Ob(LItem);
      if Key <> VmCore.NoneO then
      begin
        LItem := VmCore.Call1(Key, LI);
        LI := VmCore.Ob(LItem);
      end;
      { if item < key(list[mid]): hi = mid; else: lo = mid + 1 }
      if (Cmp <> nil) and (LI.Typ = Tp) then
      begin
        { the fast path for two objects of the same type }
        R := TRichFn(Cmp)(Item, LI, VmCore.opLt);
        if VmCore.Ob(R) = VmCore.TrueO then
        begin
          R := nil;
          LItem := nil;
          Hi := Mid;
          Continue;
        end;
        if VmCore.Ob(R) = VmCore.FalseO then
        begin
          R := nil;
          LItem := nil;
          Lo := Mid + 1;
          Continue;
        end;
        if VmCore.Ob(R) = VmCore.NotImplO then
        begin
          R := nil;
          Cmp := nil;
          Res := VmCore.CompareBool(Item, LI, VmCore.opLt);
        end
        else
        begin
          Res := VmCore.Truth(VmCore.Ob(R));
          R := nil;
        end;
      end
      else
        Res := VmCore.CompareBool(Item, LI, VmCore.opLt);
      LItem := nil;
      if Res then
        Hi := Mid
      else
        Lo := Mid + 1;
    end;
    Result := Lo;
  finally
    VmCore.LeaveCall;
  end;
end;

{ internal_bisect_left of _bisectmodule.c }
function BisectLeftInner(List, Item: TVmObj; Lo, Hi: Int64;
  Key: TVmObj): Int64;
var
  SqItem: TItemFn;
  LItem, R: TRef;
  Mid: Int64;
  Res: Boolean;
  Tp: TVmType;
  Cmp: CodePointer;
  LI: TVmObj;
begin
  if Lo < 0 then
    raise VmCore.ValueErr('lo must be non-negative');
  if Hi = -1 then
    Hi := VmCore.LenOf(List);
  SqItem := BisectSqItem(List);
  VmCore.EnterCall(' in _bisect.bisect_left');
  try
    Tp := Item.Typ;
    Cmp := Tp.S[sRich];
    while Lo < Hi do
    begin
      Mid := Int64((UInt64(Lo) + UInt64(Hi)) div 2);
      LItem := SqItem(List, Mid);
      LI := VmCore.Ob(LItem);
      if Key <> VmCore.NoneO then
      begin
        LItem := VmCore.Call1(Key, LI);
        LI := VmCore.Ob(LItem);
      end;
      { if key(list[mid]) < item: lo = mid + 1; else: hi = mid }
      if (Cmp <> nil) and (LI.Typ = Tp) then
      begin
        R := TRichFn(Cmp)(LI, Item, VmCore.opLt);
        if VmCore.Ob(R) = VmCore.TrueO then
        begin
          R := nil;
          LItem := nil;
          Lo := Mid + 1;
          Continue;
        end;
        if VmCore.Ob(R) = VmCore.FalseO then
        begin
          R := nil;
          LItem := nil;
          Hi := Mid;
          Continue;
        end;
        if VmCore.Ob(R) = VmCore.NotImplO then
        begin
          R := nil;
          Cmp := nil;
          Res := VmCore.CompareBool(LI, Item, VmCore.opLt);
        end
        else
        begin
          Res := VmCore.Truth(VmCore.Ob(R));
          R := nil;
        end;
      end
      else
        Res := VmCore.CompareBool(LI, Item, VmCore.opLt);
      LItem := nil;
      if Res then
        Lo := Mid + 1
      else
        Hi := Mid;
    end;
    Result := Lo;
  finally
    VmCore.LeaveCall;
  end;
end;

{ the insert of insort_right and insort_left, after the index is known:
  PyList_Insert for a list exactly, the insert method otherwise }
procedure BisectInsert(AO, XO: TVmObj; Index: Int64);
var
  L: TVmList;
  IX, R: TRef;
begin
  if AO.Typ = VmCore.tyList then
  begin
    L := TVmList(AO);
    { PyList_Insert clamps the index to the size of the list }
    if Index > L.Count then
      L.Insert(L.Count, XO)
    else
      L.Insert(Integer(Index), XO);
    Exit;
  end;
  IX := VmCore.NewInt(Index);
  R := VmCore.CallMethod(AO, 'insert', [VmCore.Ob(IX), XO]);
  if R <> nil then
    R := nil;
end;

{ _bisect_bisect_right_impl }
function BisectBisectRightM(S: TVmObj; const A: TArgs): TRef;
var
  AO, XO, KeyO: TVmObj;
  Lo, Hi: Int64;
begin
  BisectArgs('bisect_right', A, AO, XO, KeyO, Lo, Hi);
  Result := VmCore.NewInt(BisectRightInner(AO, XO, Lo, Hi, KeyO));
end;

{ _bisect_bisect_left_impl }
function BisectBisectLeftM(S: TVmObj; const A: TArgs): TRef;
var
  AO, XO, KeyO: TVmObj;
  Lo, Hi: Int64;
begin
  BisectArgs('bisect_left', A, AO, XO, KeyO, Lo, Hi);
  Result := VmCore.NewInt(BisectLeftInner(AO, XO, Lo, Hi, KeyO));
end;

{ _bisect_insort_right_impl }
function BisectInsortRightM(S: TVmObj; const A: TArgs): TRef;
var
  AO, XO, KeyO: TVmObj;
  Lo, Hi, Index: Int64;
  R: TRef;
begin
  BisectArgs('insort_right', A, AO, XO, KeyO, Lo, Hi);
  if KeyO = VmCore.NoneO then
    Index := BisectRightInner(AO, XO, Lo, Hi, KeyO)
  else
  begin
    R := VmCore.Call1(KeyO, XO);
    Index := BisectRightInner(AO, VmCore.Ob(R), Lo, Hi, KeyO);
    R := nil;
  end;
  BisectInsert(AO, XO, Index);
  Result := VmCore.NoneO;
end;

{ _bisect_insort_left_impl }
function BisectInsortLeftM(S: TVmObj; const A: TArgs): TRef;
var
  AO, XO, KeyO: TVmObj;
  Lo, Hi, Index: Int64;
  R: TRef;
begin
  BisectArgs('insort_left', A, AO, XO, KeyO, Lo, Hi);
  if KeyO = VmCore.NoneO then
    Index := BisectLeftInner(AO, XO, Lo, Hi, KeyO)
  else
  begin
    R := VmCore.Call1(KeyO, XO);
    Index := BisectLeftInner(AO, VmCore.Ob(R), Lo, Hi, KeyO);
    R := nil;
  end;
  BisectInsert(AO, XO, Index);
  Result := VmCore.NoneO;
end;

function MakeBisect: TRef;
var
  M: TRef;
  Mo: TVmObj;
begin
  M := VmTypes.NewModule('_bisect');
  Mo := VmCore.Ob(M);
  VmCore.InstDict(Mo).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Bisection algorithms.'#10#10 +
    'This module provides support for maintaining a list in sorted ' +
    'order without'#10 +
    'having to sort the list after each insertion. For long lists of ' +
    'items with'#10 +
    'expensive comparison operations, this can be an improvement over ' +
    'the more'#10 +
    'common approach.'#10)));
  AddModFunc(Mo, 'bisect_right', @BisectBisectRightM, mkAny, 0, -1,
    'bisect_right($module, /, a, x, lo=0, hi=None, *, key=None)'#10 +
    '--'#10#10 +
    'Return the index where to insert item x in list a, assuming a is ' +
    'sorted.'#10#10 +
    'The return value i is such that all e in a[:i] have e <= x, and ' +
    'all e in'#10 +
    'a[i:] have e > x.  So if x already appears in the list, ' +
    'a.insert(i, x) will'#10 +
    'insert just after the rightmost x already there.'#10#10 +
    'Optional args lo (default 0) and hi (default len(a)) bound the'#10 +
    'slice of a to be searched.'#10#10 +
    'A custom key function can be supplied to customize the sort order.');
  AddModFunc(Mo, 'insort_right', @BisectInsortRightM, mkAny, 0, -1,
    'insort_right($module, /, a, x, lo=0, hi=None, *, key=None)'#10 +
    '--'#10#10 +
    'Insert item x in list a, and keep it sorted assuming a is sorted.'#10#10 +
    'If x is already in a, insert it to the right of the rightmost x.'#10#10 +
    'Optional args lo (default 0) and hi (default len(a)) bound the'#10 +
    'slice of a to be searched.'#10#10 +
    'A custom key function can be supplied to customize the sort order.');
  AddModFunc(Mo, 'bisect_left', @BisectBisectLeftM, mkAny, 0, -1,
    'bisect_left($module, /, a, x, lo=0, hi=None, *, key=None)'#10 +
    '--'#10#10 +
    'Return the index where to insert item x in list a, assuming a is ' +
    'sorted.'#10#10 +
    'The return value i is such that all e in a[:i] have e < x, and ' +
    'all e in'#10 +
    'a[i:] have e >= x.  So if x already appears in the list, ' +
    'a.insert(i, x) will'#10 +
    'insert just before the leftmost x already there.'#10#10 +
    'Optional args lo (default 0) and hi (default len(a)) bound the'#10 +
    'slice of a to be searched.'#10#10 +
    'A custom key function can be supplied to customize the sort order.');
  AddModFunc(Mo, 'insort_left', @BisectInsortLeftM, mkAny, 0, -1,
    'insort_left($module, /, a, x, lo=0, hi=None, *, key=None)'#10 +
    '--'#10#10 +
    'Insert item x in list a, and keep it sorted assuming a is sorted.'#10#10 +
    'If x is already in a, insert it to the left of the leftmost x.'#10#10 +
    'Optional args lo (default 0) and hi (default len(a)) bound the'#10 +
    'slice of a to be searched.'#10#10 +
    'A custom key function can be supplied to customize the sort order.');
  Result := M;
end;

{ ==== _typing: Objects/typevarobject.c ==== }

const
  { typevar_new__doc__ }
  DocTypeVarNew =
    'typevar(name, *constraints, *, bound=None, covariant=False,' + #10 +
      '        contravariant=False, infer_variance=False)' + #10 + '--' +
      #10#10 + 'Create a TypeVar.';
  { typevar_typing_subst__doc__ }
  DocTypingSubst =
    '__typing_subst__($self, /, arg)' + #10 + '--' + #10#10;
  { typevar_reduce__doc__ }
  DocReduce =
    '__reduce__($self, /)' + #10 + '--' + #10#10;
  { paramspecargs_new__doc__ }
  DocParamSpecArgsNew =
    'paramspecargs(origin)' + #10 + '--' + #10#10 +
      'Create a ParamSpecArgs object.';
  { paramspeckwargs_new__doc__ }
  DocParamSpecKwargsNew =
    'paramspeckwargs(origin)' + #10 + '--' + #10#10 +
      'Create a ParamSpecKwargs object.';
  { paramspec_new__doc__ }
  DocParamSpecNew =
    'paramspec(name, *, bound=None, covariant=False, ' +
      'contravariant=False,' + #10 + '          infer_variance=False)' +
      #10 + '--' + #10#10 + 'Create a ParamSpec object.';
  { paramspec_typing_prepare_subst__doc__ }
  DocTypingPrepareSubst =
    '__typing_prepare_subst__($self, /, alias, args)' + #10 + '--' +
      #10#10;
  { typevartuple__doc__ }
  DocTypeVarTupleNew =
    'typevartuple(name)' + #10 + '--' + #10#10 +
      'Create a new TypeVarTuple with the given name.';
  { typealias_new__doc__ }
  DocTypeAliasNew =
    'typealias(name, value, *, type_params=<unrepresentable>)' + #10 +
      '--' + #10#10 + 'Create a TypeAliasType.';
  { typevar_doc }
  DocTypeVar =
    'Type variable.' + #10#10 +
      'The preferred way to construct a type variable is via the ' +
      'dedicated' + #10 +
      'syntax for generic functions, classes, and type aliases::' + #10#10 +
      '    class Sequence[T]:  # T is a TypeVar' + #10 + '        ...' +
      #10#10 +
      'This syntax can also be used to create bound and constrained ' +
      'type' + #10 + 'variables::' + #10#10 +
      '    # S is a TypeVar bound to str' + #10 +
      '    class StrSequence[S: str]:' + #10 + '        ...' + #10#10 +
      '    # A is a TypeVar constrained to str or bytes' + #10 +
      '    class StrOrBytesSequence[A: (str, bytes)]:' + #10 +
      '        ...' + #10#10 +
      'However, if desired, reusable type variables can also be ' +
      'constructed' + #10 + 'manually, like so::' + #10#10 +
      '   T = TypeVar(''T'')  # Can be anything' + #10 +
      '   S = TypeVar(''S'', bound=str)  # Can be any subtype of str' +
      #10 + '   A = TypeVar(''A'', str, bytes)  # Must be exactly str or ' +
      'bytes' + #10#10 +
      'Type variables exist primarily for the benefit of static ' + 'type' +
      #10 +
      'checkers.  They serve as the parameters for generic types as ' +
      'well' + #10 + 'as for generic function and type alias definitions.' +
      #10#10 +
      'The variance of type variables is inferred by type checkers ' +
      'when they' + #10 +
      'are created through the type parameter syntax and when' + #10 +
      '``infer_variance=True`` is passed. Manually created type ' +
      'variables may' + #10 +
      'be explicitly marked covariant or contravariant by passing' + #10 +
      '``covariant=True`` or ``contravariant=True``. By default, ' +
      'manually' + #10 +
      'created type variables are invariant. See PEP 484 and PEP ' +
      '695 for more' + #10 + 'details.' + #10;
  { paramspec_doc }
  DocParamSpec =
    'Parameter specification variable.' + #10#10 +
      'The preferred way to construct a parameter specification is ' +
      'via the' + #10 +
      'dedicated syntax for generic functions, classes, and type ' +
      'aliases,' + #10 +
      'where the use of ''**'' creates a parameter specification::' +
      #10#10 + '    type IntFunc[**P] = Callable[P, int]' + #10#10 +
      'For compatibility with Python 3.11 and earlier, ParamSpec ' +
      'objects' + #10 + 'can also be created as follows::' + #10#10 +
      '    P = ParamSpec(''P'')' + #10#10 +
      'Parameter specification variables exist primarily for the ' +
      'benefit of' + #10 +
      'static type checkers.  They are used to forward the ' +
      'parameter types of' + #10 +
      'one callable to another callable, a pattern commonly found ' + 'in' +
      #10 + 'higher-order functions and decorators.  They are only valid ' +
      'when used' + #10 +
      'in ``Concatenate``, or as the first argument to ' +
      '``Callable``, or as' + #10 +
      'parameters for user-defined Generics. See class Generic for ' +
      'more' + #10 + 'information on generic types.' + #10#10 +
      'An example for annotating a decorator::' + #10#10 +
      '    def add_logging[**P, T](f: Callable[P, T]) -> ' +
      'Callable[P, T]:' + #10 +
      '        ''''''A type-safe decorator to add logging to a ' +
      'function.''''''' + #10 +
      '        def inner(*args: P.args, **kwargs: P.kwargs) -> T:' + #10 +
      '            logging.info(f''{f.__name__} was called'')' + #10 +
      '            return f(*args, **kwargs)' + #10 +
      '        return inner' + #10#10 + '    @add_logging' + #10 +
      '    def add_two(x: float, y: float) -> float:' + #10 +
      '        ''''''Add two numbers together.''''''' + #10 +
      '        return x + y' + #10#10 +
      'Parameter specification variables can be introspected. ' + 'e.g.::' +
      #10#10 + '    >>> P = ParamSpec("P")' + #10 + '    >>> P.__name__' +
      #10 + '    ''P''' + #10#10 +
      'Note that only parameter specification variables defined in ' +
      'the global' + #10 + 'scope can be pickled.' + #10;
  { typevartuple_doc }
  DocTypeVarTuple =
    'Type variable tuple. A specialized form of type variable ' +
      'that enables' + #10 + 'variadic generics.' + #10#10 +
      'The preferred way to construct a type variable tuple is via ' +
      'the' + #10 +
      'dedicated syntax for generic functions, classes, and type ' +
      'aliases,' + #10 +
      'where a single ''*'' indicates a type variable tuple::' + #10#10 +
      '    def move_first_element_to_last[T, *Ts](tup: tuple[T, ' +
      '*Ts]) -> tuple[*Ts, T]:' + #10 +
      '        return (*tup[1:], tup[0])' + #10#10 +
      'For compatibility with Python 3.11 and earlier, TypeVarTuple ' +
      'objects' + #10 + 'can also be created as follows::' + #10#10 +
      '    Ts = TypeVarTuple(''Ts'')  # Can be given any name' + #10#10 +
      'Just as a TypeVar (type variable) is a placeholder for a ' +
      'single type,' + #10 +
      'a TypeVarTuple is a placeholder for an *arbitrary* number of ' +
      'types. For' + #10 +
      'example, if we define a generic class using a TypeVarTuple::' +
      #10#10 + '    class C[*Ts]: ...' + #10#10 +
      'Then we can parameterize that class with an arbitrary number ' +
      'of type' + #10 + 'arguments::' + #10#10 + '    C[int]       # Fine' +
      #10 + '    C[int, str]  # Also fine' + #10 +
      '    C[()]        # Even this is fine' + #10#10 +
      'For more details, see PEP 646.' + #10#10 +
      'Note that only TypeVarTuples defined in the global scope can ' +
      'be' + #10 + 'pickled.' + #10;
  { typealias_doc }
  DocTypeAlias =
    'Type alias.' + #10#10 +
      'Type aliases are created through the type statement::' + #10#10 +
      '    type Alias = int' + #10#10 +
      'In this example, Alias and int will be treated equivalently ' +
      'by static' + #10 + 'type checkers.' + #10#10 +
      'At runtime, Alias is an instance of TypeAliasType. The ' +
      '__name__' + #10 +
      'attribute holds the name of the type alias. The value of the ' +
      'type alias' + #10 +
      'is stored in the __value__ attribute. It is evaluated ' +
      'lazily, so the' + #10 +
      'value is computed only if the attribute is accessed.' + #10#10 +
      'Type aliases can also be generic::' + #10#10 +
      '    type ListOrSet[T] = list[T] | set[T]' + #10#10 +
      'In this case, the type parameters of the alias are stored in ' +
      'the' + #10 + '__type_params__ attribute.' + #10#10 +
      'See PEP 695 for more information.' + #10;
  { generic_doc }
  DocGeneric =
    'Abstract base class for generic types.' + #10#10 +
      'On Python 3.12 and newer, generic classes implicitly inherit ' +
      'from' + #10 +
      'Generic when they declare a parameter list after the class''s ' +
      'name::' + #10#10 + '    class Mapping[KT, VT]:' + #10 +
      '        def __getitem__(self, key: KT) -> VT:' + #10 +
      '            ...' + #10 + '        # Etc.' + #10#10 +
      'On older versions of Python, however, generic classes have ' + 'to' +
      #10 + 'explicitly inherit from Generic.' + #10#10 +
      'After a class has been declared to be generic, it can then ' +
      'be used as' + #10 + 'follows::' + #10#10 +
      '    def lookup_name[KT, VT](mapping: Mapping[KT, VT], key: ' +
      'KT, default: VT) -> VT:' + #10 + '        try:' + #10 +
      '            return mapping[key]' + #10 + '        except KeyError:' +
      #10 + '            return default' + #10;
  { generic_class_getitem_doc }
  DocGenericGetItem =
    'Parameterizes a generic class.' + #10#10 +
      'At least, parameterizing a generic class is the *main* thing ' +
      'this' + #10 +
      'method does. For example, for some generic class `Foo`, this ' +
      'is called' + #10 +
      'when we do `Foo[int]` - there, with `cls=Foo` and ' +
      '`params=int`.' + #10#10 +
      'However, note that this method is also called when defining ' +
      'generic' + #10 +
      'classes in the first place with `class Foo[T]: ...`.' + #10;
  { paramspecargs_doc }
  DocParamSpecArgs =
    'The args for a ParamSpec object.' + #10#10 +
      'Given a ParamSpec object P, P.args is an instance of ' +
      'ParamSpecArgs.' + #10#10 +
      'ParamSpecArgs objects have a reference back to their ' +
      'ParamSpec::' + #10#10 + '    >>> P = ParamSpec("P")' + #10 +
      '    >>> P.args.__origin__ is P' + #10 + '    True' + #10#10 +
      'This type is meant for runtime introspection and has no ' +
      'special meaning' + #10 + 'to static type checkers.' + #10;
  { paramspeckwargs_doc }
  DocParamSpecKwargs =
    'The kwargs for a ParamSpec object.' + #10#10 +
      'Given a ParamSpec object P, P.kwargs is an instance of ' +
      'ParamSpecKwargs.' + #10#10 +
      'ParamSpecKwargs objects have a reference back to their ' +
      'ParamSpec::' + #10#10 + '    >>> P = ParamSpec("P")' + #10 +
      '    >>> P.kwargs.__origin__ is P' + #10 + '    True' + #10#10 +
      'This type is meant for runtime introspection and has no ' +
      'special meaning' + #10 + 'to static type checkers.' + #10;

type
  { typevarobject }
  TVmTypeVar = class(TVmObj)
  public
    Name, Bound, EvaluateBound: TRef;
    Constraints, EvaluateConstraints: TRef;
    Covariant, Contravariant, InferVariance: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { typevartupleobject }
  TVmTypeVarTuple = class(TVmObj)
  public
    Name: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { paramspecobject }
  TVmParamSpec = class(TVmObj)
  public
    Name, Bound: TRef;
    Covariant, Contravariant, InferVariance: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { paramspecattrobject }
  TVmParamSpecAttr = class(TVmObj)
  public
    Origin: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { typealiasobject }
  TVmTypeAlias = class(TVmObj)
  public
    Name, TypeParams, ComputeValue, Value, Module: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

procedure TVmTypeVar.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Name <> nil then
    VmCore.PyVisit(V, Name);
  if Bound <> nil then
    VmCore.PyVisit(V, Bound);
  if EvaluateBound <> nil then
    VmCore.PyVisit(V, EvaluateBound);
  if Constraints <> nil then
    VmCore.PyVisit(V, Constraints);
  if EvaluateConstraints <> nil then
    VmCore.PyVisit(V, EvaluateConstraints);
end;

procedure TVmTypeVar.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Bound := nil;
  EvaluateBound := nil;
  Constraints := nil;
  EvaluateConstraints := nil;
end;

procedure TVmTypeVarTuple.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Name <> nil then
    VmCore.PyVisit(V, Name);
end;

procedure TVmTypeVarTuple.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
end;

procedure TVmParamSpec.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Name <> nil then
    VmCore.PyVisit(V, Name);
  if Bound <> nil then
    VmCore.PyVisit(V, Bound);
end;

procedure TVmParamSpec.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Bound := nil;
end;

procedure TVmParamSpecAttr.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Origin <> nil then
    VmCore.PyVisit(V, Origin);
end;

procedure TVmParamSpecAttr.ClearRefs;
begin
  inherited ClearRefs;
  Origin := nil;
end;

procedure TVmTypeAlias.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Name <> nil then
    VmCore.PyVisit(V, Name);
  if TypeParams <> nil then
    VmCore.PyVisit(V, TypeParams);
  if ComputeValue <> nil then
    VmCore.PyVisit(V, ComputeValue);
  if Value <> nil then
    VmCore.PyVisit(V, Value);
  if Module <> nil then
    VmCore.PyVisit(V, Module);
end;

procedure TVmTypeAlias.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  TypeParams := nil;
  ComputeValue := nil;
  Value := nil;
  Module := nil;
end;

{ call_typing_func_object: the attribute Name of the module typing,
  called with Args }
function CallTypingFunc(const Name: string;
  const Args: array of TVmObj): TRef;
var
  M, F: TRef;
  Ar: TRefs;
  A: TArgs;
  I: Integer;
begin
  M := VmEval.ImportName('typing');
  F := VmCore.GetAttrS(VmCore.Ob(M), Name);
  SetLength(Ar, Length(Args));
  for I := 0 to High(Args) do
    Ar[I] := Args[I];
  A.P := Pointer(Ar);
  A.N := Length(Ar);
  A.Kw := nil;
  Result := VmCore.Call(VmCore.Ob(F), A);
end;

{ call_typing_args_kwargs: typing.Name(cls, *A, **A.Kw) }
function CallTypingArgsKwargs(const Name: string; Cls: TVmObj;
  const A: TArgs): TRef;
var
  M, F: TRef;
  Ar: TRefs;
  B: TArgs;
  I: Integer;
begin
  M := VmEval.ImportName('typing');
  F := VmCore.GetAttrS(VmCore.Ob(M), Name);
  SetLength(Ar, A.N + 1 + A.NKw);
  Ar[0] := Cls;
  for I := 0 to A.N - 1 do
    Ar[I + 1] := A.Arg(I);
  for I := 0 to A.NKw - 1 do
    Ar[A.N + 1 + I] := A.Arg(A.N + I);
  B.P := Pointer(Ar);
  B.N := A.N + 1;
  B.Kw := A.Kw;
  Result := VmCore.Call(VmCore.Ob(F), B);
end;

{ caller: the __module__ of the function whose frame runs right now,
  or None, as caller of typevarobject.c }
function TypingCaller: TRef;
var
  Fr: TVmFrame;
  Fun: TVmObj;
begin
  Fr := VmFunc.RunningFrame();
  if Fr = nil then
    Exit(VmCore.NoneO);
  Fun := VmCore.Ob(Fr.Func);
  if not (Fun is TVmFunction) then
    Exit(VmCore.NoneO);
  Result := TVmFunction(Fun).Module;
  if Result = nil then
    Result := VmCore.NoneO;
end;

{ type_check: None becomes its own type, anything else goes through
  typing._type_check }
function TypingTypeCheck(Arg: TVmObj; const Msg: string): TRef;
var
  S: TRef;
begin
  if Arg = VmCore.NoneO then
    Exit(Arg.Typ);
  S := VmCore.NewStr(Msg);
  Result := CallTypingFunc('_type_check', [Arg, VmCore.Ob(S)]);
end;

{ make_union: the nb_or of TypeVar and ParamSpec }
function TypingMakeUnion(A, B: TVmObj): TRef;
begin
  Result := CallTypingFunc('_make_union', [A, B]);
end;

{ typevartuple_unpack: typing.Unpack[tvt] }
function TypeVarTupleUnpack(Tvt: TVmObj): TRef;
var
  M, U: TRef;
begin
  M := VmEval.ImportName('typing');
  U := VmCore.GetAttrS(VmCore.Ob(M), 'Unpack');
  Result := VmCore.GetItem(VmCore.Ob(U), Tvt);
end;

{ contains_typevartuple }
function ContainsTypeVarTuple(Params: TVmTuple): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to Params.Count - 1 do
    if Params.Item(I).Typ = VmModSys.tyTypeVarTuple then
      Exit(True);
end;

{ unpack_typevartuples }
function UnpackTypeVarTuples(Params: TVmObj): TRef;
var
  T: TVmTuple;
  Arr: TRefs;
  I: Integer;
  P: TVmObj;
begin
  T := TVmTuple(Params);
  if not ContainsTypeVarTuple(T) then
    Exit(Params);
  SetLength(Arr, T.Count);
  for I := 0 to T.Count - 1 do
  begin
    P := T.Item(I);
    if P.Typ = VmModSys.tyTypeVarTuple then
      Arr[I] := TypeVarTupleUnpack(P)
    else
      Arr[I] := P;
  end;
  Result := VmCore.NewTuple(Arr);
end;

{ _PyArg_BadArgument of getargs.c }
procedure BadArgument(const Fname, Display, Expected: string; O: TVmObj);
var
  NotWhat: string;
begin
  if O = VmCore.NoneO then
    NotWhat := 'None'
  else
    NotWhat := O.Typ.Name;
  raise VmCore.TypeErr(Fname + '() ' + Display + ' must be ' + Expected +
    ', not ' + NotWhat);
end;

{ error_unexpected_keyword_arg of getargs.c }
procedure UnexpectedKw(const Fname: string; const A: TArgs;
  const Names: array of string);
var
  I, J: Integer;
  K: string;
  InTuple: Boolean;
begin
  for I := 0 to A.NKw - 1 do
  begin
    K := VmCore.SOf(A.Kw.Item(I));
    InTuple := False;
    for J := 0 to High(Names) do
      if Names[J] = K then
      begin
        InTuple := True;
        Break;
      end;
    if not InTuple then
      raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
        'argument for ' + Fname + '()');
  end;
  raise VmCore.TypeErr('invalid keyword argument for ' + Fname + '()');
end;

{ _PyArg_UnpackKeywords of getargs.c, as the parsers of this unit use
  it: no positional-only arguments (pos = 0) and no required keyword-only
  arguments (minkw = 0, so reqlimit = Min). Names is the kwtuple; the
  result has one entry per name, nil for an argument not given }
function UnpackKw(const Fname: string; const A: TArgs;
  const Names: array of string; Min, MaxPos: Integer): TRefs;
var
  I, J, Nkw, MaxArgs: Integer;
  Found: Boolean;
begin
  MaxArgs := Length(Names);
  Result := nil;
  SetLength(Result, MaxArgs);
  for I := 0 to MaxArgs - 1 do
    Result[I] := nil;
  Nkw := A.NKw;
  if A.N + Nkw > MaxArgs then
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fname, MaxArgs,
      BoolToStr(A.N = 0, 'keyword ', ''), VmCore.Plural(MaxArgs),
      A.N + Nkw]));
  if A.N > MaxPos then
  begin
    if MaxPos = 0 then
      raise VmCore.TypeErr(Fname + '() takes no positional arguments');
    raise VmCore.TypeErr(Format('%s() takes %s %d positional ' +
      'argument%s (%d given)', [Fname,
      BoolToStr(Min < MaxPos, 'at most', 'exactly'), MaxPos,
      VmCore.Plural(MaxPos), A.N]));
  end;
  { nargs < minposonly cannot fire: minposonly = min(0, Min) = 0 }
  for I := 0 to A.N - 1 do
    Result[I] := A.Arg(I);
  for I := A.N to MaxArgs - 1 do
  begin
    Found := False;
    if Nkw > 0 then
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
        begin
          Result[I] := A.Arg(A.N + J);
          Found := True;
          Dec(Nkw);
          Break;
        end;
    if not Found then
      if (I < Min) or ((MaxPos <= I) and (I < Min)) then
        raise VmCore.TypeErr(Format('%s() missing required argument ' +
          '''%s'' (pos %d)', [Fname, Names[I], I + 1]));
  end;
  if Nkw > 0 then
  begin
    { an argument given by name and by position }
    for I := 0 to A.N - 1 do
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
          raise VmCore.TypeErr(Format('argument for %s() given by name ' +
            '(''%s'') and position (%d)', [Fname, Names[I], I + 1]));
    UnexpectedKw(Fname, A, Names);
  end;
end;

{ _PyArg_UnpackKeywordsWithVararg of getargs.c, as the parser of
  typevar.__new__ uses it: Min = MaxPos = VarArg = 1, no positional-only
  arguments, minkw = 0. Names is the kwtuple; the result has
  Length(Names) + 1 entries and the tuple of the extra positional
  arguments sits at Result[VarArg] }
function UnpackKwVararg(const Fname: string; const A: TArgs;
  const Names: array of string; Min, MaxPos, VarArg: Integer): TRefs;
var
  I, J, Nkw, MaxArgs, VarSize: Integer;
  Found: Boolean;
  Arr: TRefs;
begin
  MaxArgs := Length(Names);
  Result := nil;
  SetLength(Result, MaxArgs + 1);
  for I := 0 to MaxArgs do
    Result[I] := nil;
  Nkw := A.NKw;
  VarSize := A.N - MaxPos;
  if VarSize < 0 then
    VarSize := 0;
  SetLength(Arr, VarSize);
  for I := 0 to VarSize - 1 do
    Arr[I] := A.Arg(MaxPos + I);
  Result[VarArg] := VmCore.NewTuple(Arr);
  for I := 0 to A.N - 1 do
    if I < VarArg then
      Result[I] := A.Arg(I);
  I := A.N - VarSize;
  while I < MaxArgs do
  begin
    Found := False;
    if Nkw > 0 then
      for J := 0 to A.NKw - 1 do
        if VmCore.SOf(A.Kw.Item(J)) = Names[I] then
        begin
          if I < VarArg then
            Result[I] := A.Arg(A.N + J)
          else
            Result[I + 1] := A.Arg(A.N + J);
          Found := True;
          Dec(Nkw);
          Break;
        end;
    if not Found then
      if (I < Min) or ((MaxPos <= I) and (I < Min)) then
        raise VmCore.TypeErr(Format('%s() missing required argument ' +
          '''%s'' (pos %d)', [Fname, Names[I], I + 1]));
    Inc(I);
  end;
  if Nkw > 0 then
    UnexpectedKw(Fname, A, Names);
end;

{ the count checks of a METH_O method, with the name that
  _PyObject_FunctionStr gives it: the qualname, without the module }
procedure CheckMethO(const Qual: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Qual + '() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s() takes exactly one argument ' +
      '(%d given)', [Qual, A.N]));
end;

{ the count checks of a METH_NOARGS method }
procedure CheckMethNoArgs(const Qual: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Qual + '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [Qual, A.N]));
end;

{ ---- the allocators ---- }

{ typevar_alloc: the type is always the cached typevar_type }
function TypeVarAlloc(Name, Bound, EvaluateBound, Constraints,
  EvaluateConstraints: TRef; Covariant, Contravariant,
  InferVariance: Boolean; Module: TRef): TRef;
var
  R: TRef;
  TV: TVmTypeVar;
begin
  R := VmCore.Alloc(VmModSys.tyTypeVar);
  TV := TVmTypeVar(VmCore.Ob(R));
  TV.Name := Name;
  TV.Bound := Bound;
  TV.EvaluateBound := EvaluateBound;
  TV.Constraints := Constraints;
  TV.EvaluateConstraints := EvaluateConstraints;
  TV.Covariant := Covariant;
  TV.Contravariant := Contravariant;
  TV.InferVariance := InferVariance;
  VmCore.Ob(R).Track;
  if Module <> nil then
    VmCore.SetAttrS(VmCore.Ob(R), '__module__', VmCore.Ob(Module));
  Result := R;
end;

{ paramspec_alloc }
function ParamSpecAlloc(Name, Bound: TRef; Covariant, Contravariant,
  InferVariance: Boolean; Module: TRef): TRef;
var
  R: TRef;
  PS: TVmParamSpec;
begin
  R := VmCore.Alloc(VmModSys.tyParamSpec);
  PS := TVmParamSpec(VmCore.Ob(R));
  PS.Name := Name;
  PS.Bound := Bound;
  PS.Covariant := Covariant;
  PS.Contravariant := Contravariant;
  PS.InferVariance := InferVariance;
  VmCore.Ob(R).Track;
  if Module <> nil then
    VmCore.SetAttrS(VmCore.Ob(R), '__module__', VmCore.Ob(Module));
  Result := R;
end;

{ typevartuple_alloc }
function TypeVarTupleAlloc(Name, Module: TRef): TRef;
var
  R: TRef;
begin
  R := VmCore.Alloc(VmModSys.tyTypeVarTuple);
  TVmTypeVarTuple(VmCore.Ob(R)).Name := Name;
  VmCore.Ob(R).Track;
  if Module <> nil then
    VmCore.SetAttrS(VmCore.Ob(R), '__module__', VmCore.Ob(Module));
  Result := R;
end;

{ paramspecattr_new: it uses the type it is given }
function ParamSpecAttrNew(Tp: TVmType; Origin: TVmObj): TRef;
var
  R: TRef;
begin
  R := VmCore.Alloc(Tp);
  TVmParamSpecAttr(VmCore.Ob(R)).Origin := Origin;
  VmCore.Ob(R).Track;
  Result := R;
end;

{ typealias_alloc: the type is always _PyTypeAlias_Type }
function TypeAliasAlloc(Name, TypeParams, ComputeValue, Value,
  Module: TRef): TRef;
var
  R: TRef;
  TA: TVmTypeAlias;
begin
  R := VmCore.Alloc(VmModSys.tyTypeAliasType);
  TA := TVmTypeAlias(VmCore.Ob(R));
  TA.Name := Name;
  if (TypeParams = nil) or (VmCore.Ob(TypeParams) = VmCore.NoneO) or
    (VmCore.IsTuple(VmCore.Ob(TypeParams)) and
    (TVmTuple(VmCore.Ob(TypeParams)).Count = 0)) then
    TA.TypeParams := nil
  else
    TA.TypeParams := TypeParams;
  TA.ComputeValue := ComputeValue;
  TA.Value := Value;
  TA.Module := Module;
  VmCore.Ob(R).Track;
  Result := R;
end;

{ ---- the reprs ---- }

function TypeVarRepr(S: TVmObj): TRef;
var
  TV: TVmTypeVar;
  C: Char;
begin
  TV := TVmTypeVar(S);
  if TV.InferVariance then
    Exit(TV.Name);
  if TV.Covariant then
    C := '+'
  else if TV.Contravariant then
    C := '-'
  else
    C := '~';
  Result := VmCore.NewStr(C + VmCore.SOf(VmCore.Ob(TV.Name)));
end;

function ParamSpecRepr(S: TVmObj): TRef;
var
  PS: TVmParamSpec;
  C: Char;
begin
  PS := TVmParamSpec(S);
  if PS.InferVariance then
    Exit(PS.Name);
  if PS.Covariant then
    C := '+'
  else if PS.Contravariant then
    C := '-'
  else
    C := '~';
  Result := VmCore.NewStr(C + VmCore.SOf(VmCore.Ob(PS.Name)));
end;

function TypeVarTupleRepr(S: TVmObj): TRef;
begin
  Result := TVmTypeVarTuple(S).Name;
end;

function TypeAliasRepr(S: TVmObj): TRef;
begin
  Result := TVmTypeAlias(S).Name;
end;

{ paramspecargs_repr and paramspeckwargs_repr }
function ParamSpecAttrRepr(S: TVmObj; const Suffix: string): TRef;
var
  PSA: TVmParamSpecAttr;
  O: TVmObj;
  R: TRef;
begin
  PSA := TVmParamSpecAttr(S);
  O := VmCore.Ob(PSA.Origin);
  if O.Typ = VmModSys.tyParamSpec then
    Result := VmCore.NewStr(VmCore.SOf(
      VmCore.Ob(TVmParamSpec(O).Name)) + Suffix)
  else
  begin
    R := VmCore.Repr(O);
    Result := VmCore.NewStr(VmCore.SOf(VmCore.Ob(R)) + Suffix);
  end;
end;

function ParamSpecArgsRepr(S: TVmObj): TRef;
begin
  Result := ParamSpecAttrRepr(S, '.args');
end;

function ParamSpecKwargsRepr(S: TVmObj): TRef;
begin
  Result := ParamSpecAttrRepr(S, '.kwargs');
end;

{ ---- the members and getsets ---- }

function TypeVarGetName(S: TVmObj): TRef;
begin
  Result := TVmTypeVar(S).Name;
end;

function TypeVarGetCovariant(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTypeVar(S).Covariant);
end;

function TypeVarGetContravariant(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTypeVar(S).Contravariant);
end;

function TypeVarGetInfer(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTypeVar(S).InferVariance);
end;

{ typevar_bound }
function TypeVarGetBound(S: TVmObj): TRef;
var
  TV: TVmTypeVar;
  B: TRef;
begin
  TV := TVmTypeVar(S);
  if TV.Bound <> nil then
    Exit(TV.Bound);
  if TV.EvaluateBound = nil then
    Exit(VmCore.NoneO);
  B := VmCore.Call0(VmCore.Ob(TV.EvaluateBound));
  TV.Bound := B;
  Result := B;
end;

{ typevar_constraints }
function TypeVarGetConstraints(S: TVmObj): TRef;
var
  TV: TVmTypeVar;
  C: TRef;
  Arr: TRefs;
begin
  TV := TVmTypeVar(S);
  if TV.Constraints <> nil then
    Exit(TV.Constraints);
  if TV.EvaluateConstraints = nil then
  begin
    Arr := nil;
    Exit(VmCore.NewTuple(Arr));
  end;
  C := VmCore.Call0(VmCore.Ob(TV.EvaluateConstraints));
  TV.Constraints := C;
  Result := C;
end;

function ParamSpecGetName(S: TVmObj): TRef;
begin
  Result := TVmParamSpec(S).Name;
end;

{ the __bound__ member of ParamSpec: NULL reads as None, as member_get
  of structmember.c does }
function ParamSpecGetBound(S: TVmObj): TRef;
begin
  Result := VmTypes.NoneIfNil(TVmParamSpec(S).Bound);
end;

function ParamSpecGetCovariant(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmParamSpec(S).Covariant);
end;

function ParamSpecGetContravariant(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmParamSpec(S).Contravariant);
end;

function ParamSpecGetInfer(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmParamSpec(S).InferVariance);
end;

{ paramspec_args and paramspec_kwargs }
function ParamSpecGetArgs(S: TVmObj): TRef;
begin
  Result := ParamSpecAttrNew(VmModSys.tyParamSpecArgs, S);
end;

function ParamSpecGetKwargs(S: TVmObj): TRef;
begin
  Result := ParamSpecAttrNew(VmModSys.tyParamSpecKwargs, S);
end;

function ParamSpecAttrGetOrigin(S: TVmObj): TRef;
begin
  Result := TVmParamSpecAttr(S).Origin;
end;

function TypeVarTupleGetName(S: TVmObj): TRef;
begin
  Result := TVmTypeVarTuple(S).Name;
end;

function TypeAliasGetName(S: TVmObj): TRef;
begin
  Result := TVmTypeAlias(S).Name;
end;

{ typealias_get_value }
function TypeAliasGetValue(S: TVmObj): TRef;
var
  TA: TVmTypeAlias;
  V: TRef;
begin
  TA := TVmTypeAlias(S);
  if TA.Value <> nil then
    Exit(TA.Value);
  V := VmCore.Call0(VmCore.Ob(TA.ComputeValue));
  TA.Value := V;
  Result := V;
end;

{ typealias_parameters }
function TypeAliasGetParams(S: TVmObj): TRef;
var
  TA: TVmTypeAlias;
  Arr: TRefs;
begin
  TA := TVmTypeAlias(S);
  if TA.TypeParams = nil then
  begin
    Arr := nil;
    Exit(VmCore.NewTuple(Arr));
  end;
  Result := UnpackTypeVarTuples(VmCore.Ob(TA.TypeParams));
end;

{ typealias_type_params }
function TypeAliasGetTypeParams(S: TVmObj): TRef;
var
  TA: TVmTypeAlias;
  Arr: TRefs;
begin
  TA := TVmTypeAlias(S);
  if TA.TypeParams = nil then
  begin
    Arr := nil;
    Exit(VmCore.NewTuple(Arr));
  end;
  Result := TA.TypeParams;
end;

{ typealias_module }
function TypeAliasGetModule(S: TVmObj): TRef;
var
  TA: TVmTypeAlias;
  Fun: TVmObj;
begin
  TA := TVmTypeAlias(S);
  if TA.Module <> nil then
    Exit(TA.Module);
  Fun := VmCore.Ob(TA.ComputeValue);
  if Fun is TVmFunction then
  begin
    Result := TVmFunction(Fun).Module;
    if Result <> nil then
      Exit;
  end;
  Result := VmCore.NoneO;
end;

{ paramspecattr_richcompare }
function ParamSpecAttrRich(A, B: TVmObj; Op: Integer): TRef;
begin
  if A.Typ <> B.Typ then
    Exit(VmCore.NotImplO);
  if (Op <> VmCore.opEq) and (Op <> VmCore.opNe) then
    Exit(VmCore.NotImplO);
  Result := VmCore.RichCompare(VmCore.Ob(TVmParamSpecAttr(A).Origin),
    VmCore.Ob(TVmParamSpecAttr(B).Origin), Op);
end;

{ ---- the methods ---- }

{ typevar_typing_subst }
function TypeVarTypingSubst(S: TVmObj; const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('__typing_subst__', A, ['arg'], 1, 1);
  Result := CallTypingFunc('_typevar_subst', [S, VmCore.Ob(R[0])]);
end;

function TypeVarReduce(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs('TypeVar.__reduce__', A);
  Result := TVmTypeVar(S).Name;
end;

function TypeVarMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethO('TypeVar.__mro_entries__', A);
  Result := VmCore.NoneO;
  raise VmCore.TypeErr('Cannot subclass an instance of TypeVar');
end;

{ paramspec_typing_subst }
function ParamSpecTypingSubst(S: TVmObj; const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('__typing_subst__', A, ['arg'], 1, 1);
  Result := CallTypingFunc('_paramspec_subst', [S, VmCore.Ob(R[0])]);
end;

{ paramspec_typing_prepare_subst }
function ParamSpecTypingPrepareSubst(S: TVmObj; const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('__typing_prepare_subst__', A, ['alias', 'args'], 2, 2);
  Result := CallTypingFunc('_paramspec_prepare_subst',
    [S, VmCore.Ob(R[0]), VmCore.Ob(R[1])]);
end;

function ParamSpecReduce(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs('ParamSpec.__reduce__', A);
  Result := TVmParamSpec(S).Name;
end;

function ParamSpecMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethO('ParamSpec.__mro_entries__', A);
  Result := VmCore.NoneO;
  raise VmCore.TypeErr('Cannot subclass an instance of ParamSpec');
end;

function ParamSpecArgsMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethO('ParamSpecArgs.__mro_entries__', A);
  Result := VmCore.NoneO;
  raise VmCore.TypeErr('Cannot subclass an instance of ParamSpecArgs');
end;

function ParamSpecKwargsMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethO('ParamSpecKwargs.__mro_entries__', A);
  Result := VmCore.NoneO;
  raise VmCore.TypeErr('Cannot subclass an instance of ParamSpecKwargs');
end;

{ typevartuple_typing_subst: the clinic parser runs before the error }
function TypeVarTupleTypingSubst(S: TVmObj; const A: TArgs): TRef;
var
  R: TRefs;
begin
  { the clinic parser runs before the error of the impl; the argument
    itself is not used }
  R := UnpackKw('__typing_subst__', A, ['arg'], 1, 1);
  Result := R[0];
  raise VmCore.TypeErr('Substitution of bare TypeVarTuple is not ' +
    'supported');
end;

{ typevartuple_typing_prepare_subst }
function TypeVarTupleTypingPrepareSubst(S: TVmObj;
  const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('__typing_prepare_subst__', A, ['alias', 'args'], 2, 2);
  Result := CallTypingFunc('_typevartuple_prepare_subst',
    [S, VmCore.Ob(R[0]), VmCore.Ob(R[1])]);
end;

function TypeVarTupleReduce(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs('TypeVarTuple.__reduce__', A);
  Result := TVmTypeVarTuple(S).Name;
end;

function TypeVarTupleMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethO('TypeVarTuple.__mro_entries__', A);
  Result := VmCore.NoneO;
  raise VmCore.TypeErr('Cannot subclass an instance of TypeVarTuple');
end;

{ typevartuple_iter }
function TypeVarTupleIter(S: TVmObj): TRef;
var
  U, T: TRef;
begin
  U := TypeVarTupleUnpack(S);
  T := VmCore.Tuple1(VmCore.Ob(U));
  Result := VmCore.Iter(VmCore.Ob(T));
end;

function TypeAliasReduce(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs('TypeAliasType.__reduce__', A);
  Result := TVmTypeAlias(S).Name;
end;

{ typealias_subscript }
function TypeAliasSubscript(S, K: TVmObj): TRef;
begin
  if TVmTypeAlias(S).TypeParams = nil then
    raise VmCore.TypeErr('Only generic type aliases are subscriptable');
  Result := VmTypes.NewAlias(S, K);
end;

{ generic_class_getitem and generic_init_subclass }
function GenericClassGetItem(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallTypingArgsKwargs('_generic_class_getitem', S, A);
end;

function GenericInitSubclass(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallTypingArgsKwargs('_generic_init_subclass', S, A);
end;

{ ---- the __new__ methods ---- }

{ typevar_new with typevar_new_impl }
function TypeVarNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
  Name, Bound, Cons, M: TRef;
  Cov, Contra, Infer: Boolean;
begin
  R := UnpackKwVararg('typevar', A,
    ['name', 'bound', 'covariant', 'contravariant', 'infer_variance'],
    1, 1, 1);
  if not VmCore.IsStr(VmCore.Ob(R[0])) then
    BadArgument('typevar', 'argument ''name''', 'str', VmCore.Ob(R[0]));
  Name := R[0];
  Cons := R[1];
  Cov := False;
  Contra := False;
  Infer := False;
  if R[3] <> nil then
    Cov := VmCore.Truth(VmCore.Ob(R[3]));
  if R[4] <> nil then
    Contra := VmCore.Truth(VmCore.Ob(R[4]));
  if R[5] <> nil then
    Infer := VmCore.Truth(VmCore.Ob(R[5]));
  { typevar_new_impl }
  if Cov and Contra then
    raise VmCore.ValueErr('Bivariant types are not supported.');
  if Infer and (Cov or Contra) then
    raise VmCore.ValueErr('Variance cannot be specified with ' +
      'infer_variance.');
  if (R[2] = nil) or (VmCore.Ob(R[2]) = VmCore.NoneO) then
    Bound := nil
  else
    Bound := TypingTypeCheck(VmCore.Ob(R[2]), 'Bound must be a type.');
  { the vararg is always a tuple, so "constraints must be a tuple"
    cannot fire }
  if TVmTuple(VmCore.Ob(Cons)).Count = 1 then
    raise VmCore.TypeErr('A single constraint is not allowed');
  if TVmTuple(VmCore.Ob(Cons)).Count = 0 then
    Cons := nil
  else if Bound <> nil then
    raise VmCore.TypeErr('Constraints cannot be combined with bound=...');
  M := TypingCaller;
  Result := TypeVarAlloc(Name, Bound, nil, Cons, nil, Cov, Contra,
    Infer, M);
end;

{ paramspec_new with paramspec_new_impl }
function ParamSpecNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
  Bound, M: TRef;
  Cov, Contra, Infer: Boolean;
begin
  R := UnpackKw('paramspec', A,
    ['name', 'bound', 'covariant', 'contravariant', 'infer_variance'],
    1, 1);
  if not VmCore.IsStr(VmCore.Ob(R[0])) then
    BadArgument('paramspec', 'argument ''name''', 'str', VmCore.Ob(R[0]));
  Cov := False;
  Contra := False;
  Infer := False;
  if R[2] <> nil then
    Cov := VmCore.Truth(VmCore.Ob(R[2]));
  if R[3] <> nil then
    Contra := VmCore.Truth(VmCore.Ob(R[3]));
  if R[4] <> nil then
    Infer := VmCore.Truth(VmCore.Ob(R[4]));
  { paramspec_new_impl }
  if Cov and Contra then
    raise VmCore.ValueErr('Bivariant types are not supported.');
  if Infer and (Cov or Contra) then
    raise VmCore.ValueErr('Variance cannot be specified with ' +
      'infer_variance.');
  { unlike typevar_new_impl, None is not turned into NULL here:
    type_check(None) gives NoneType }
  if R[1] = nil then
    Bound := TypingTypeCheck(VmCore.NoneO, 'Bound must be a type.')
  else
    Bound := TypingTypeCheck(VmCore.Ob(R[1]), 'Bound must be a type.');
  M := TypingCaller;
  Result := ParamSpecAlloc(R[0], Bound, Cov, Contra, Infer, M);
end;

{ paramspecargs_new and paramspeckwargs_new }
function ParamSpecArgsNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('paramspecargs', A, ['origin'], 1, 1);
  Result := ParamSpecAttrNew(T, VmCore.Ob(R[0]));
end;

function ParamSpecKwargsNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
begin
  R := UnpackKw('paramspeckwargs', A, ['origin'], 1, 1);
  Result := ParamSpecAttrNew(T, VmCore.Ob(R[0]));
end;

{ typevartuple.__new__ }
function TypeVarTupleNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
  M: TRef;
begin
  R := UnpackKw('typevartuple', A, ['name'], 1, 1);
  if not VmCore.IsStr(VmCore.Ob(R[0])) then
    BadArgument('typevartuple', 'argument ''name''', 'str',
      VmCore.Ob(R[0]));
  M := TypingCaller;
  Result := TypeVarTupleAlloc(R[0], M);
end;

{ typealias_new with typealias_new_impl }
function TypeAliasNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRefs;
  M: TRef;
begin
  R := UnpackKw('typealias', A, ['name', 'value', 'type_params'], 2, 2);
  if not VmCore.IsStr(VmCore.Ob(R[0])) then
    BadArgument('typealias', 'argument ''name''', 'str', VmCore.Ob(R[0]));
  if (R[2] <> nil) and not VmCore.IsTuple(VmCore.Ob(R[2])) then
    raise VmCore.TypeErr('type_params must be a tuple');
  M := TypingCaller;
  Result := TypeAliasAlloc(R[0], R[2], nil, R[1], M);
end;

{ ---- the intrinsics of the interpreter loop ---- }

{ _Py_make_typevar(name, evaluate_bound, evaluate_constraints) }
function MakeTypeVarIntrinsic(Name, EvaluateBound,
  EvaluateConstraints: TVmObj): TRef;
begin
  Result := TypeVarAlloc(Name, nil, EvaluateBound, nil,
    EvaluateConstraints, False, False, True, nil);
end;

{ _Py_make_paramspec(v) }
function MakeParamSpecIntrinsic(V: TVmObj): TRef;
begin
  Result := ParamSpecAlloc(V, nil, False, False, True, nil);
end;

{ _Py_make_typevartuple(v) }
function MakeTypeVarTupleIntrinsic(V: TVmObj): TRef;
begin
  Result := TypeVarTupleAlloc(V, nil);
end;

{ _Py_subscript_generic(params) }
function SubscriptGenericIntrinsic(Params: TVmObj): TRef;
var
  P: TRef;
begin
  P := UnpackTypeVarTuples(Params);
  if VmModSys.tyGeneric = nil then
    raise VmCore.SystemErr('Cannot find Generic type');
  Result := CallTypingFunc('_GenericAlias',
    [VmModSys.tyGeneric, VmCore.Ob(P)]);
end;

{ _Py_make_typealias(args): a 3-tuple (name, type_params, compute_value) }
function MakeTypeAliasIntrinsic(Args: TVmObj): TRef;
var
  T: TVmTuple;
begin
  T := TVmTuple(Args);
  Result := TypeAliasAlloc(T.Item(0), T.Item(1), T.Item(2), nil, nil);
end;

{ the hook that VmEval calls for the type-parameter intrinsics; Op is
  the number of pycore_intrinsics.h, A the lower and B the upper stack
  value (B = nil for CALL_INTRINSIC_1) }
function TypingIntrinsic(Op: Integer; A, B: TVmObj): TRef;
begin
  case Op of
    7:  { INTRINSIC_TYPEVAR }
      Result := MakeTypeVarIntrinsic(A, nil, nil);
    8:  { INTRINSIC_PARAMSPEC }
      Result := MakeParamSpecIntrinsic(A);
    9:  { INTRINSIC_TYPEVARTUPLE }
      Result := MakeTypeVarTupleIntrinsic(A);
    10: { INTRINSIC_SUBSCRIPT_GENERIC }
      Result := SubscriptGenericIntrinsic(A);
    11: { INTRINSIC_TYPEALIAS }
      Result := MakeTypeAliasIntrinsic(A);
    2:  { INTRINSIC_TYPEVAR_WITH_BOUND }
      Result := MakeTypeVarIntrinsic(A, B, nil);
    3:  { INTRINSIC_TYPEVAR_WITH_CONSTRAINTS }
      Result := MakeTypeVarIntrinsic(A, nil, B);
  else
    raise VmCore.SystemErr('invalid intrinsic function');
  end;
end;

{ is_unionable of unionobject.c also accepts a TypeAliasType }
var
  OldMoreUnionable: function(O: TVmObj): Boolean;

function TypingMoreUnionable(O: TVmObj): Boolean;
begin
  Result := O.Typ = VmModSys.tyTypeAliasType;
  if not Result and Assigned(OldMoreUnionable) then
    Result := OldMoreUnionable(O);
end;

{ ---- making the types ---- }

{ puts __module__ into the dict of a heap type, as type_new does }
procedure InitModTyping;
var
  T: TVmType;
  N: TVmNative;
  G: TVmGetSet;
begin
  { typing.TypeVar: PyType_FromSpec with MANAGED_DICT and
    MANAGED_WEAKREF, so tfDict and tfWeak. The type is static here
    with the dotted tp_name of C, so that the exception messages
    carry 'typing.TypeVar' as CPython's do; the HEAPTYPE bit of
    __flags__ is missing, see the header }
  T := VmCore.NewStatic('typing.TypeVar', nil, TVmTypeVar,
    [tfImmutable, tfDict, tfWeak]);
  VmModSys.tyTypeVar := T;
  T.S[sNew] := @TypeVarNew;
  T.S[sRepr] := @TypeVarRepr;
  T.S[nbOr] := @TypingMakeUnion;
  VmCore.AddGet(T, '__name__', @TypeVarGetName, nil, True);
  VmCore.AddGet(T, '__covariant__', @TypeVarGetCovariant, nil, True);
  VmCore.AddGet(T, '__contravariant__', @TypeVarGetContravariant, nil,
    True);
  VmCore.AddGet(T, '__infer_variance__', @TypeVarGetInfer, nil, True);
  VmCore.AddGet(T, '__bound__', @TypeVarGetBound);
  VmCore.AddGet(T, '__constraints__', @TypeVarGetConstraints);
  N := VmCore.AddMethod(T, '__typing_subst__', @TypeVarTypingSubst,
    mkAny);
  N.Doc := DocTypingSubst;
  N := VmCore.AddMethod(T, '__reduce__', @TypeVarReduce, mkAny);
  N.Doc := DocReduce;
  N := VmCore.AddMethod(T, '__mro_entries__', @TypeVarMroEntries, mkAny);
  T.Doc := DocTypeVar;
  VmCore.ReadyType(T);

  { typing.ParamSpec }
  T := VmCore.NewStatic('typing.ParamSpec', nil, TVmParamSpec,
    [tfImmutable, tfDict, tfWeak]);
  VmModSys.tyParamSpec := T;
  T.S[sNew] := @ParamSpecNew;
  T.S[sRepr] := @ParamSpecRepr;
  T.S[nbOr] := @TypingMakeUnion;
  VmCore.AddGet(T, '__name__', @ParamSpecGetName, nil, True);
  VmCore.AddGet(T, '__bound__', @ParamSpecGetBound, nil, True);
  VmCore.AddGet(T, '__covariant__', @ParamSpecGetCovariant, nil, True);
  VmCore.AddGet(T, '__contravariant__', @ParamSpecGetContravariant, nil,
    True);
  VmCore.AddGet(T, '__infer_variance__', @ParamSpecGetInfer, nil, True);
  VmCore.AddGet(T, 'args', @ParamSpecGetArgs);
  G := TVmGetSet(T.Dict.GetS('args'));
  G.Doc := 'Represents positional arguments.';
  VmCore.AddGet(T, 'kwargs', @ParamSpecGetKwargs);
  G := TVmGetSet(T.Dict.GetS('kwargs'));
  G.Doc := 'Represents keyword arguments.';
  N := VmCore.AddMethod(T, '__typing_subst__', @ParamSpecTypingSubst,
    mkAny);
  N.Doc := DocTypingSubst;
  N := VmCore.AddMethod(T, '__typing_prepare_subst__',
    @ParamSpecTypingPrepareSubst, mkAny);
  N.Doc := DocTypingPrepareSubst;
  N := VmCore.AddMethod(T, '__reduce__', @ParamSpecReduce, mkAny);
  N.Doc := DocReduce;
  N := VmCore.AddMethod(T, '__mro_entries__', @ParamSpecMroEntries,
    mkAny);
  T.Doc := DocParamSpec;
  VmCore.ReadyType(T);

  { typing.ParamSpecArgs: MANAGED_WEAKREF without MANAGED_DICT }
  T := VmCore.NewStatic('typing.ParamSpecArgs', nil, TVmParamSpecAttr,
    [tfImmutable, tfWeak]);
  VmModSys.tyParamSpecArgs := T;
  T.S[sNew] := @ParamSpecArgsNew;
  T.S[sRepr] := @ParamSpecArgsRepr;
  T.S[sRich] := @ParamSpecAttrRich;
  VmCore.AddGet(T, '__origin__', @ParamSpecAttrGetOrigin, nil, True);
  N := VmCore.AddMethod(T, '__mro_entries__', @ParamSpecArgsMroEntries,
    mkAny);
  T.Doc := DocParamSpecArgs;
  VmCore.ReadyType(T);

  { typing.ParamSpecKwargs }
  T := VmCore.NewStatic('typing.ParamSpecKwargs', nil, TVmParamSpecAttr,
    [tfImmutable, tfWeak]);
  VmModSys.tyParamSpecKwargs := T;
  T.S[sNew] := @ParamSpecKwargsNew;
  T.S[sRepr] := @ParamSpecKwargsRepr;
  T.S[sRich] := @ParamSpecAttrRich;
  VmCore.AddGet(T, '__origin__', @ParamSpecAttrGetOrigin, nil, True);
  N := VmCore.AddMethod(T, '__mro_entries__',
    @ParamSpecKwargsMroEntries, mkAny);
  T.Doc := DocParamSpecKwargs;
  VmCore.ReadyType(T);

  { typing.TypeVarTuple }
  T := VmCore.NewStatic('typing.TypeVarTuple', nil, TVmTypeVarTuple,
    [tfImmutable, tfDict, tfWeak]);
  VmModSys.tyTypeVarTuple := T;
  T.S[sNew] := @TypeVarTupleNew;
  T.S[sRepr] := @TypeVarTupleRepr;
  T.S[sIter] := @TypeVarTupleIter;
  VmCore.AddGet(T, '__name__', @TypeVarTupleGetName, nil, True);
  N := VmCore.AddMethod(T, '__typing_subst__',
    @TypeVarTupleTypingSubst, mkAny);
  N.Doc := DocTypingSubst;
  N := VmCore.AddMethod(T, '__typing_prepare_subst__',
    @TypeVarTupleTypingPrepareSubst, mkAny);
  N.Doc := DocTypingPrepareSubst;
  N := VmCore.AddMethod(T, '__reduce__', @TypeVarTupleReduce, mkAny);
  N.Doc := DocReduce;
  N := VmCore.AddMethod(T, '__mro_entries__', @TypeVarTupleMroEntries,
    mkAny);
  T.Doc := DocTypeVarTuple;
  VmCore.ReadyType(T);

  { typing.Generic: BASETYPE, mutable, instantiable through
    object.__new__ }
  T := VmCore.NewStatic('typing.Generic', nil, nil, [tfBase]);
  VmModSys.tyGeneric := T;
  T.S[sNew] := @VmTypes.ObjectNew;
  VmCore.AddClassMethod(T, '__class_getitem__', @GenericClassGetItem,
    mkAny);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := DocGenericGetItem;
  VmCore.AddClassMethod(T, '__init_subclass__', @GenericInitSubclass,
    mkAny);
  N := TVmNative(T.Dict.GetS('__init_subclass__'));
  N.Doc := 'Function to initialize subclasses.';
  T.Doc := DocGeneric;
  VmCore.ReadyType(T);

  { typing.TypeAliasType: a static type in C, without the heap flag }
  T := VmCore.NewStatic('typing.TypeAliasType', nil, TVmTypeAlias,
    [tfImmutable]);
  VmModSys.tyTypeAliasType := T;
  T.S[sNew] := @TypeAliasNew;
  T.S[sRepr] := @TypeAliasRepr;
  T.S[nbOr] := @VmTypes.UnionOr;
  T.S[mpSub] := @TypeAliasSubscript;
  VmCore.AddGet(T, '__name__', @TypeAliasGetName, nil, True);
  VmCore.AddGet(T, '__parameters__', @TypeAliasGetParams);
  VmCore.AddGet(T, '__type_params__', @TypeAliasGetTypeParams);
  VmCore.AddGet(T, '__value__', @TypeAliasGetValue);
  VmCore.AddGet(T, '__module__', @TypeAliasGetModule);
  N := VmCore.AddMethod(T, '__reduce__', @TypeAliasReduce, mkAny);
  N.Doc := DocReduce;
  T.Doc := DocTypeAlias;
  VmCore.ReadyType(T);

  { the hooks: the intrinsics of the loop and is_unionable }
  VmEval.TypeParamIntrinsic := @TypingIntrinsic;
  OldMoreUnionable := VmTypes.MoreUnionable;
  VmTypes.MoreUnionable := @TypingMoreUnionable;
end;

{ ==== _contextvars: Python/context.c with the HAMT of Python/hamt.c ==== }

type
  { the nodes of the HAMT and the HAMT itself are objects of the machine
    that no Python code sees; they are TVmObj, so that the references they
    hold are counted and the collector finds the cycles through them }
  THamtNode = class(TVmObj)
  end;

  { a bitmap node: Bitmap says which of the 32 places are taken, and Keys
    and Vals hold one entry per taken place; Keys[I] = nil means that
    Vals[I] is a subnode, as b_array of C holds it in two slots }
  THamtBitmapNode = class(THamtNode)
    Bitmap: UInt32;
    Keys: TRefs;
    Vals: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { an array node: 32 places for subnodes, used above 16 entries }
  THamtArrayNode = class(THamtNode)
    Slots: TRefs;
    Count: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { a collision node: all keys have the same hash }
  THamtCollisionNode = class(THamtNode)
    Hash: Int32;
    Keys: TRefs;
    Vals: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { the immutable mapping itself: the root node and the number of items }
  THamt = class(TVmObj)
    Root: TRef;
    Count: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _contextvars.Context: the variables, the context that was current when
    this one was entered (C borrows it; here it is a counted reference,
    which keeps the same objects alive), and the entered flag }
  TVmContext = class(TVmObj)
    Vars: TRef;
    Prev: TRef;
    Entered: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _contextvars.ContextVar: the name, the default (nil for none) and the
    hash that contextvar_generate_hash gives it }
  TVmContextVar = class(TVmObj)
    Name: TRef;
    Default: TRef;
    Hash: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _contextvars.Token: the context and the variable of the set that made
    it, the old value (nil for none) and the used flag }
  TVmToken = class(TVmObj)
    Ctx: TRef;
    Var_: TRef;
    OldVal: TRef;
    Used: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { Token.MISSING, the singleton that old_value gives for a variable that
    had no value }
  TVmTokenMissing = class(TVmObj)
  end;

  { the iterator over a HAMT: the mapping (which keeps every node on the
    stack alive, as in C), the stack of nodes and positions, and what to
    yield: 0 the key, 1 the value, 2 a tuple of both }
  TVmHamtIter = class(TVmObj)
    Hamt: TRef;
    Mode: Integer;
    Nodes: array[0..7] of THamtNode;
    Pos: array[0..7] of Int64;
    Level: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyContext, tyContextVar, tyToken, tyTokenMissing: TVmType;
  tyHamt, tyHamtBitmapNode, tyHamtArrayNode, tyHamtCollisionNode: TVmType;
  tyHamtKeys, tyHamtValues, tyHamtItems: TVmType;
  { the singleton of Token.MISSING }
  TokenMissingObj: TRef;
  { ts->context and ts->context_ver of C: the current context of the one
    thread, nil before the first context is made }
  CurContext: TRef;
  ContextVer: Int64;

procedure THamtBitmapNode.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(Keys) do
  begin
    VmCore.PyVisit(V, Keys[I]);
    VmCore.PyVisit(V, Vals[I]);
  end;
end;

procedure THamtBitmapNode.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(Keys) do
  begin
    Keys[I] := nil;
    Vals[I] := nil;
  end;
end;

procedure THamtArrayNode.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(Slots) do
    VmCore.PyVisit(V, Slots[I]);
end;

procedure THamtArrayNode.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(Slots) do
    Slots[I] := nil;
end;

procedure THamtCollisionNode.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(Keys) do
  begin
    VmCore.PyVisit(V, Keys[I]);
    VmCore.PyVisit(V, Vals[I]);
  end;
end;

procedure THamtCollisionNode.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(Keys) do
  begin
    Keys[I] := nil;
    Vals[I] := nil;
  end;
end;

procedure THamt.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Root);
end;

procedure THamt.ClearRefs;
begin
  inherited ClearRefs;
  Root := nil;
end;

procedure TVmContext.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Vars);
  VmCore.PyVisit(V, Prev);
end;

procedure TVmContext.ClearRefs;
begin
  inherited ClearRefs;
  Vars := nil;
  Prev := nil;
end;

procedure TVmContextVar.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Name);
  VmCore.PyVisit(V, Default);
end;

procedure TVmContextVar.ClearRefs;
begin
  inherited ClearRefs;
  Name := nil;
  Default := nil;
end;

procedure TVmToken.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Ctx);
  VmCore.PyVisit(V, Var_);
  VmCore.PyVisit(V, OldVal);
end;

procedure TVmToken.ClearRefs;
begin
  inherited ClearRefs;
  Ctx := nil;
  Var_ := nil;
  OldVal := nil;
end;

procedure TVmHamtIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Hamt);
end;

procedure TVmHamtIter.ClearRefs;
begin
  inherited ClearRefs;
  Hamt := nil;
end;

{ ---- the HAMT, after Python/hamt.c ---- }

function PopCnt32(X: UInt32): Integer;
begin
  Result := 0;
  while X <> 0 do
  begin
    X := X and (X - 1);
    Inc(Result);
  end;
end;

{ hamt_hash: PyObject_Hash, reduced to 32 bits by the XOR of the halves }
function HamtHash(O: TVmObj): Int32;
var
  H: Int64;
  X: Int32;
begin
  H := VmCore.HashOf(O);
  X := Int32(H and UInt64($FFFFFFFF)) xor Int32(H shr 32);
  if X = -1 then
    X := -2;
  Result := X;
end;

function HamtMask(Hash: Int32; Shift: UInt32): UInt32;
begin
  Result := (UInt32(Hash) shr Shift) and $1F;
end;

function HamtBitpos(Hash: Int32; Shift: UInt32): UInt32;
begin
  Result := UInt32(1) shl HamtMask(Hash, Shift);
end;

function HamtBitindex(Bitmap, Bit: UInt32): UInt32;
begin
  Result := PopCnt32(Bitmap and (Bit - 1));
end;

{ hamt_node_bitmap_new: a bitmap node with room for Size pairs }
function BitmapNew(Size: Integer): TRef;
var
  N: THamtBitmapNode;
begin
  N := THamtBitmapNode.Create(tyHamtBitmapNode);
  Result := N;
  SetLength(N.Keys, Size);
  SetLength(N.Vals, Size);
  N.Bitmap := 0;
  N.Track;
end;

{ hamt_node_array_new }
function ArrayNew(Count: Int64): TRef;
var
  N: THamtArrayNode;
begin
  N := THamtArrayNode.Create(tyHamtArrayNode);
  Result := N;
  SetLength(N.Slots, 32);
  N.Count := Count;
  N.Track;
end;

{ hamt_node_collision_new: Size is the number of array slots of C, that
  is twice the number of pairs }
function CollisionNew(Hash: Int32; Size: Integer): TRef;
var
  N: THamtCollisionNode;
begin
  N := THamtCollisionNode.Create(tyHamtCollisionNode);
  Result := N;
  SetLength(N.Keys, Size div 2);
  SetLength(N.Vals, Size div 2);
  N.Hash := Hash;
  N.Track;
end;

{ hamt_node_bitmap_clone }
function BitmapClone(Node: THamtBitmapNode): TRef;
var
  N: THamtBitmapNode;
  I: Integer;
begin
  Result := BitmapNew(Length(Node.Keys));
  N := THamtBitmapNode(Ob(Result));
  for I := 0 to High(Node.Keys) do
  begin
    N.Keys[I] := Node.Keys[I];
    N.Vals[I] := Node.Vals[I];
  end;
  N.Bitmap := Node.Bitmap;
end;

{ hamt_node_bitmap_clone_without: the clone without the pair at Bit }
function BitmapCloneWithout(Node: THamtBitmapNode; Bit: UInt32): TRef;
var
  N: THamtBitmapNode;
  Idx, I, J: Integer;
begin
  Result := BitmapNew(Length(Node.Keys) - 1);
  N := THamtBitmapNode(Ob(Result));
  Idx := HamtBitindex(Node.Bitmap, Bit);
  J := 0;
  for I := 0 to High(Node.Keys) do
    if I <> Idx then
    begin
      N.Keys[J] := Node.Keys[I];
      N.Vals[J] := Node.Vals[I];
      Inc(J);
    end;
  N.Bitmap := Node.Bitmap and not Bit;
end;

{ hamt_node_array_clone }
function ArrayClone(Node: THamtArrayNode): TRef;
var
  N: THamtArrayNode;
  I: Integer;
begin
  Result := ArrayNew(Node.Count);
  N := THamtArrayNode(Ob(Result));
  for I := 0 to 31 do
    N.Slots[I] := Node.Slots[I];
end;

function NodeAssoc(Node: TRef; Shift: UInt32; Hash: Int32;
  Key, Val: TVmObj; var AddedLeaf: Boolean): TRef; forward;

{ hamt_node_new_bitmap_or_collision: a node for two pairs whose hashes
  are equal (a collision node) or not (a bitmap node) }
function NewBitmapOrCollision(Shift: UInt32; Key1, Val1: TVmObj;
  Hash2: Int32; Key2, Val2: TVmObj): TRef;
var
  Hash1: Int32;
  N, N2: TRef;
  CN: THamtCollisionNode;
  Added: Boolean;
begin
  Hash1 := HamtHash(Key1);
  if Hash1 = Hash2 then
  begin
    Result := CollisionNew(Hash1, 4);
    CN := THamtCollisionNode(Ob(Result));
    CN.Keys[0] := Key1;
    CN.Vals[0] := Val1;
    CN.Keys[1] := Key2;
    CN.Vals[1] := Val2;
    Exit;
  end;
  Added := False;
  N := BitmapNew(0);
  N2 := NodeAssoc(N, Shift, Hash1, Key1, Val1, Added);
  Result := NodeAssoc(N2, Shift, Hash2, Key2, Val2, Added);
end;

{ hamt_node_bitmap_assoc }
function BitmapAssoc(Self: THamtBitmapNode; Shift: UInt32; Hash: Int32;
  Key, Val: TVmObj; var AddedLeaf: Boolean): TRef;
var
  Bit, Idx: UInt32;
  I, N, J: Integer;
  Sub, Ret, Empty: TRef;
  RN: THamtBitmapNode;
  AN: THamtArrayNode;
  Rehash: Int32;
begin
  Bit := HamtBitpos(Hash, Shift);
  Idx := HamtBitindex(Self.Bitmap, Bit);
  if (Self.Bitmap and Bit) <> 0 then
  begin
    if Self.Keys[Idx] = nil then
    begin
      { the value is a subnode: assoc into it }
      Sub := NodeAssoc(Self.Vals[Idx], Shift + 5, Hash, Key, Val,
        AddedLeaf);
      if Pointer(Sub) = Pointer(Self.Vals[Idx]) then
      begin
        Result := Self;
        Exit;
      end;
      Ret := BitmapClone(Self);
      RN := THamtBitmapNode(Ob(Ret));
      RN.Vals[Idx] := Sub;
      Exit(Ret);
    end;
    { one key with this (shift, hash): compare }
    if VmCore.EqBool(Key, Ob(Self.Keys[Idx])) then
    begin
      if Val = Ob(Self.Vals[Idx]) then
      begin
        Result := Self;
        Exit;
      end;
      Ret := BitmapClone(Self);
      RN := THamtBitmapNode(Ob(Ret));
      RN.Vals[Idx] := Val;
      Exit(Ret);
    end;
    { a new key with the same place: a subnode for both }
    Sub := NewBitmapOrCollision(Shift + 5, Ob(Self.Keys[Idx]),
      Ob(Self.Vals[Idx]), Hash, Key, Val);
    Ret := BitmapClone(Self);
    RN := THamtBitmapNode(Ob(Ret));
    RN.Keys[Idx] := nil;
    RN.Vals[Idx] := Sub;
    AddedLeaf := True;
    Exit(Ret);
  end;
  { no key with this (shift, hash) yet }
  N := PopCnt32(Self.Bitmap);
  if N >= 16 then
  begin
    { above 16 entries the node becomes an array node }
    Ret := ArrayNew(N + 1);
    AN := THamtArrayNode(Ob(Ret));
    Empty := BitmapNew(0);
    AN.Slots[HamtMask(Hash, Shift)] :=
      NodeAssoc(Empty, Shift + 5, Hash, Key, Val, AddedLeaf);
    J := 0;
    for I := 0 to 31 do
      if ((Self.Bitmap shr I) and 1) <> 0 then
      begin
        if Self.Keys[J] = nil then
          AN.Slots[I] := Self.Vals[J]
        else
        begin
          Rehash := HamtHash(Ob(Self.Keys[J]));
          AN.Slots[I] := NodeAssoc(Empty, Shift + 5, Rehash,
            Ob(Self.Keys[J]), Ob(Self.Vals[J]), AddedLeaf);
        end;
        Inc(J);
      end;
    Exit(Ret);
  end;
  { a new bitmap node with the pair added }
  AddedLeaf := True;
  Ret := BitmapNew(N + 1);
  RN := THamtBitmapNode(Ob(Ret));
  for I := 0 to Idx - 1 do
  begin
    RN.Keys[I] := Self.Keys[I];
    RN.Vals[I] := Self.Vals[I];
  end;
  RN.Keys[Idx] := Key;
  RN.Vals[Idx] := Val;
  for I := Idx to High(Self.Keys) do
  begin
    RN.Keys[I + 1] := Self.Keys[I];
    RN.Vals[I + 1] := Self.Vals[I];
  end;
  RN.Bitmap := Self.Bitmap or Bit;
  Result := Ret;
end;

{ hamt_node_collision_assoc }
function CollisionAssoc(Self: THamtCollisionNode; Shift: UInt32;
  Hash: Int32; Key, Val: TVmObj; var AddedLeaf: Boolean): TRef;
var
  I, KeyIdx: Integer;
  Ret: TRef;
  RN: THamtCollisionNode;
  BN: THamtBitmapNode;
  Found: Boolean;
begin
  if Hash = Self.Hash then
  begin
    KeyIdx := -1;
    Found := False;
    for I := 0 to High(Self.Keys) do
      if VmCore.EqBool(Key, Ob(Self.Keys[I])) then
      begin
        KeyIdx := I;
        Found := True;
        Break;
      end;
    if not Found then
    begin
      Ret := CollisionNew(Self.Hash, 2 * (Length(Self.Keys) + 1));
      RN := THamtCollisionNode(Ob(Ret));
      for I := 0 to High(Self.Keys) do
      begin
        RN.Keys[I] := Self.Keys[I];
        RN.Vals[I] := Self.Vals[I];
      end;
      RN.Keys[High(RN.Keys)] := Key;
      RN.Vals[High(RN.Vals)] := Val;
      AddedLeaf := True;
      Exit(Ret);
    end;
    if Val = Ob(Self.Vals[KeyIdx]) then
    begin
      Result := Self;
      Exit;
    end;
    Ret := CollisionNew(Self.Hash, 2 * Length(Self.Keys));
    RN := THamtCollisionNode(Ob(Ret));
    for I := 0 to High(Self.Keys) do
    begin
      RN.Keys[I] := Self.Keys[I];
      RN.Vals[I] := Self.Vals[I];
    end;
    RN.Vals[KeyIdx] := Val;
    Exit(Ret);
  end;
  { a different hash: a bitmap node with the collision node and the pair }
  Ret := BitmapNew(1);
  BN := THamtBitmapNode(Ob(Ret));
  BN.Bitmap := HamtBitpos(Self.Hash, Shift);
  BN.Vals[0] := Self;
  Result := BitmapAssoc(BN, Shift, Hash, Key, Val, AddedLeaf);
end;

{ hamt_node_array_assoc }
function ArrayAssoc(Self: THamtArrayNode; Shift: UInt32; Hash: Int32;
  Key, Val: TVmObj; var AddedLeaf: Boolean): TRef;
var
  Idx: UInt32;
  Child, Ret, Empty: TRef;
  AN: THamtArrayNode;
  I: Integer;
begin
  Idx := HamtMask(Hash, Shift);
  if Self.Slots[Idx] = nil then
  begin
    Empty := BitmapNew(0);
    Child := BitmapAssoc(THamtBitmapNode(Ob(Empty)), Shift + 5, Hash,
      Key, Val, AddedLeaf);
    Ret := ArrayNew(Self.Count + 1);
    AN := THamtArrayNode(Ob(Ret));
    for I := 0 to 31 do
      AN.Slots[I] := Self.Slots[I];
    AN.Slots[Idx] := Child;
    Exit(Ret);
  end;
  Child := NodeAssoc(Self.Slots[Idx], Shift + 5, Hash, Key, Val, AddedLeaf);
  if Pointer(Child) = Pointer(Self.Slots[Idx]) then
  begin
    Result := Self;
    Exit;
  end;
  Ret := ArrayClone(Self);
  AN := THamtArrayNode(Ob(Ret));
  AN.Slots[Idx] := Child;
  Result := Ret;
end;

{ hamt_node_assoc }
function NodeAssoc(Node: TRef; Shift: UInt32; Hash: Int32;
  Key, Val: TVmObj; var AddedLeaf: Boolean): TRef;
var
  O: TVmObj;
begin
  O := Ob(Node);
  if O is THamtBitmapNode then
    Result := BitmapAssoc(THamtBitmapNode(O), Shift, Hash, Key, Val,
      AddedLeaf)
  else if O is THamtArrayNode then
    Result := ArrayAssoc(THamtArrayNode(O), Shift, Hash, Key, Val,
      AddedLeaf)
  else
    Result := CollisionAssoc(THamtCollisionNode(O), Shift, Hash, Key, Val,
      AddedLeaf);
end;

type
  { the result of hamt_node_without; an error raises, as the design of
    the machine has it }
  THamtWithout = (wNotFound, wEmpty, wNewNode);

function NodeWithout(Node: TRef; Shift: UInt32; Hash: Int32; Key: TVmObj;
  out NewNode: TRef): THamtWithout; forward;

{ hamt_node_bitmap_without }
function BitmapWithout(Self: THamtBitmapNode; Shift: UInt32; Hash: Int32;
  Key: TVmObj; out NewNode: TRef): THamtWithout;
var
  Bit, Idx: UInt32;
  Sub, Ret: TRef;
  Res: THamtWithout;
  RN, SN: THamtBitmapNode;
begin
  NewNode := nil;
  Bit := HamtBitpos(Hash, Shift);
  if (Self.Bitmap and Bit) = 0 then
    Exit(wNotFound);
  Idx := HamtBitindex(Self.Bitmap, Bit);
  if Self.Keys[Idx] = nil then
  begin
    Res := NodeWithout(Self.Vals[Idx], Shift + 5, Hash, Key, Sub);
    case Res of
      wNotFound:
        Exit(wNotFound);
      wEmpty:
        { cannot fire: a bitmap child is never a single pair, as C
          explains }
        raise VmCore.SystemErr('hamt: unexpected empty subnode');
      wNewNode:
        begin
          if Ob(Sub) is THamtBitmapNode then
          begin
            SN := THamtBitmapNode(Ob(Sub));
            if (Length(SN.Keys) = 1) and (SN.Keys[0] <> nil) then
            begin
              { a subnode with one pair is merged into this node }
              Ret := BitmapClone(Self);
              RN := THamtBitmapNode(Ob(Ret));
              RN.Keys[Idx] := SN.Keys[0];
              RN.Vals[Idx] := SN.Vals[0];
              NewNode := Ret;
              Exit(wNewNode);
            end;
          end;
          Ret := BitmapClone(Self);
          RN := THamtBitmapNode(Ob(Ret));
          RN.Vals[Idx] := Sub;
          NewNode := Ret;
          Exit(wNewNode);
        end;
    end;
  end;
  { a regular key/value pair }
  if not VmCore.EqBool(Ob(Self.Keys[Idx]), Key) then
    Exit(wNotFound);
  if Length(Self.Keys) = 1 then
    Exit(wEmpty);
  NewNode := BitmapCloneWithout(Self, Bit);
  Result := wNewNode;
end;

{ hamt_node_collision_without }
function CollisionWithout(Self: THamtCollisionNode; Shift: UInt32;
  Hash: Int32; Key: TVmObj; out NewNode: TRef): THamtWithout;
var
  I, KeyIdx, NewCount: Integer;
  Ret: TRef;
  RN: THamtCollisionNode;
  BN: THamtBitmapNode;
begin
  NewNode := nil;
  if Hash <> Self.Hash then
    Exit(wNotFound);
  KeyIdx := -1;
  for I := 0 to High(Self.Keys) do
    if VmCore.EqBool(Key, Ob(Self.Keys[I])) then
    begin
      KeyIdx := I;
      Break;
    end;
  if KeyIdx < 0 then
    Exit(wNotFound);
  NewCount := Length(Self.Keys) - 1;
  if NewCount = 0 then
    Exit(wEmpty);
  if NewCount = 1 then
  begin
    { one pair would remain: a bitmap node instead of a collision node }
    Ret := BitmapNew(1);
    BN := THamtBitmapNode(Ob(Ret));
    if KeyIdx = 0 then
    begin
      BN.Keys[0] := Self.Keys[1];
      BN.Vals[0] := Self.Vals[1];
    end
    else
    begin
      BN.Keys[0] := Self.Keys[0];
      BN.Vals[0] := Self.Vals[0];
    end;
    BN.Bitmap := HamtBitpos(Hash, Shift);
    NewNode := Ret;
    Exit(wNewNode);
  end;
  Ret := CollisionNew(Self.Hash, 2 * NewCount);
  RN := THamtCollisionNode(Ob(Ret));
  for I := 0 to KeyIdx - 1 do
  begin
    RN.Keys[I] := Self.Keys[I];
    RN.Vals[I] := Self.Vals[I];
  end;
  for I := KeyIdx + 1 to High(Self.Keys) do
  begin
    RN.Keys[I - 1] := Self.Keys[I];
    RN.Vals[I - 1] := Self.Vals[I];
  end;
  NewNode := Ret;
  Result := wNewNode;
end;

{ hamt_node_array_without }
function ArrayWithout(Self: THamtArrayNode; Shift: UInt32; Hash: Int32;
  Key: TVmObj; out NewNode: TRef): THamtWithout;
var
  Idx: UInt32;
  Sub, Ret: TRef;
  Res: THamtWithout;
  AN: THamtArrayNode;
  BN: THamtBitmapNode;
  NewCount, NewI, I: Integer;
  Bitmap: UInt32;
  Child: THamtBitmapNode;
begin
  NewNode := nil;
  Idx := HamtMask(Hash, Shift);
  if Self.Slots[Idx] = nil then
    Exit(wNotFound);
  Res := NodeWithout(Self.Slots[Idx], Shift + 5, Hash, Key, Sub);
  case Res of
    wNotFound:
      Exit(wNotFound);
    wNewNode:
      begin
        Ret := ArrayClone(Self);
        AN := THamtArrayNode(Ob(Ret));
        AN.Slots[Idx] := Sub;
        NewNode := Ret;
        Exit(wNewNode);
      end;
    wEmpty:
      begin
        NewCount := Self.Count - 1;
        if NewCount = 0 then
          Exit(wEmpty);
        if NewCount >= 16 then
        begin
          Ret := ArrayClone(Self);
          AN := THamtArrayNode(Ob(Ret));
          AN.Count := NewCount;
          AN.Slots[Idx] := nil;
          NewNode := Ret;
          Exit(wNewNode);
        end;
        { below 16 entries the array node becomes a bitmap node }
        Ret := BitmapNew(NewCount);
        BN := THamtBitmapNode(Ob(Ret));
        Bitmap := 0;
        NewI := 0;
        for I := 0 to 31 do
        begin
          if (I = Idx) or (Self.Slots[I] = nil) then
            Continue;
          Bitmap := Bitmap or (UInt32(1) shl I);
          if Ob(Self.Slots[I]) is THamtBitmapNode then
          begin
            Child := THamtBitmapNode(Ob(Self.Slots[I]));
            if (Length(Child.Keys) = 1) and (Child.Keys[0] <> nil) then
            begin
              BN.Keys[NewI] := Child.Keys[0];
              BN.Vals[NewI] := Child.Vals[0];
            end
            else
            begin
              BN.Keys[NewI] := nil;
              BN.Vals[NewI] := Self.Slots[I];
            end;
          end
          else
          begin
            BN.Keys[NewI] := nil;
            BN.Vals[NewI] := Self.Slots[I];
          end;
          Inc(NewI);
        end;
        BN.Bitmap := Bitmap;
        NewNode := Ret;
        Exit(wNewNode);
      end;
  end;
  Result := wNotFound;
end;

{ hamt_node_without }
function NodeWithout(Node: TRef; Shift: UInt32; Hash: Int32; Key: TVmObj;
  out NewNode: TRef): THamtWithout;
var
  O: TVmObj;
begin
  O := Ob(Node);
  if O is THamtBitmapNode then
    Result := BitmapWithout(THamtBitmapNode(O), Shift, Hash, Key, NewNode)
  else if O is THamtArrayNode then
    Result := ArrayWithout(THamtArrayNode(O), Shift, Hash, Key, NewNode)
  else
    Result := CollisionWithout(THamtCollisionNode(O), Shift, Hash, Key,
      NewNode);
end;

function NodeFind(Node: TRef; Shift: UInt32; Hash: Int32; Key: TVmObj;
  out Val: TRef): Boolean; forward;

{ hamt_node_bitmap_find: True when found, Val is then the value }
function BitmapFind(Self: THamtBitmapNode; Shift: UInt32; Hash: Int32;
  Key: TVmObj; out Val: TRef): Boolean;
var
  Bit, Idx: UInt32;
begin
  Val := nil;
  Bit := HamtBitpos(Hash, Shift);
  if (Self.Bitmap and Bit) = 0 then
    Exit(False);
  Idx := HamtBitindex(Self.Bitmap, Bit);
  if Self.Keys[Idx] = nil then
    Exit(NodeFind(Self.Vals[Idx], Shift + 5, Hash, Key, Val));
  if VmCore.EqBool(Key, Ob(Self.Keys[Idx])) then
  begin
    Val := Self.Vals[Idx];
    Exit(True);
  end;
  Result := False;
end;

{ hamt_node_collision_find }
function CollisionFind(Self: THamtCollisionNode; Shift: UInt32;
  Hash: Int32; Key: TVmObj; out Val: TRef): Boolean;
var
  I: Integer;
begin
  Val := nil;
  Result := False;
  for I := 0 to High(Self.Keys) do
    if VmCore.EqBool(Key, Ob(Self.Keys[I])) then
    begin
      Val := Self.Vals[I];
      Exit(True);
    end;
end;

{ hamt_node_array_find }
function ArrayFind(Self: THamtArrayNode; Shift: UInt32; Hash: Int32;
  Key: TVmObj; out Val: TRef): Boolean;
var
  Idx: UInt32;
begin
  Val := nil;
  Idx := HamtMask(Hash, Shift);
  if Self.Slots[Idx] = nil then
    Exit(False);
  Result := NodeFind(Self.Slots[Idx], Shift + 5, Hash, Key, Val);
end;

{ hamt_node_find }
function NodeFind(Node: TRef; Shift: UInt32; Hash: Int32; Key: TVmObj;
  out Val: TRef): Boolean;
var
  O: TVmObj;
begin
  O := Ob(Node);
  if O is THamtBitmapNode then
    Result := BitmapFind(THamtBitmapNode(O), Shift, Hash, Key, Val)
  else if O is THamtArrayNode then
    Result := ArrayFind(THamtArrayNode(O), Shift, Hash, Key, Val)
  else
    Result := CollisionFind(THamtCollisionNode(O), Shift, Hash, Key, Val);
end;

{ _PyHamt_New: an empty mapping }
function HamtNew: TRef;
var
  H: THamt;
begin
  H := THamt.Create(tyHamt);
  Result := H;
  H.Root := BitmapNew(0);
  H.Count := 0;
  H.Track;
end;

{ hamt_find: False when the key is not there }
function HamtFind(H: TRef; Key: TVmObj; out Val: TRef): Boolean;
var
  HH: THamt;
begin
  Val := nil;
  HH := THamt(Ob(H));
  if HH.Count = 0 then
    Exit(False);
  Result := NodeFind(HH.Root, 0, HamtHash(Key), Key, Val);
end;

{ _PyHamt_Assoc: a new mapping with the pair set; the same mapping when
  the pair was already there }
function HamtAssoc(H: TRef; Key, Val: TVmObj): TRef;
var
  HH: THamt;
  Added: Boolean;
  NewRoot: TRef;
  NH: THamt;
begin
  HH := THamt(Ob(H));
  Added := False;
  NewRoot := NodeAssoc(HH.Root, 0, HamtHash(Key), Key, Val, Added);
  if Pointer(NewRoot) = Pointer(HH.Root) then
    Exit(H);
  NH := THamt.Create(tyHamt);
  Result := NH;
  NH.Root := NewRoot;
  if Added then
    NH.Count := HH.Count + 1
  else
    NH.Count := HH.Count;
  NH.Track;
end;

{ _PyHamt_Without: a new mapping without the key; the same mapping when
  the key is not there }
function HamtWithout(H: TRef; Key: TVmObj): TRef;
var
  HH: THamt;
  NewRoot: TRef;
  Res: THamtWithout;
  NH: THamt;
begin
  HH := THamt(Ob(H));
  Res := NodeWithout(HH.Root, 0, HamtHash(Key), Key, NewRoot);
  case Res of
    wNotFound:
      Exit(H);
    wEmpty:
      Exit(HamtNew);
    wNewNode:
      begin
        NH := THamt.Create(tyHamt);
        Result := NH;
        NH.Root := NewRoot;
        NH.Count := HH.Count - 1;
        NH.Track;
      end;
  end;
end;

{ hamt_iterator_next: the next pair, or False at the end; Pos counts
  pairs in a bitmap or collision node and slots in an array node }
function HamtIterNext(It: TVmHamtIter; out Key, Val: TRef): Boolean;
var
  Level, NextLevel, I: Integer;
  Node: THamtNode;
  BN: THamtBitmapNode;
  AN: THamtArrayNode;
  CN: THamtCollisionNode;
begin
  Key := nil;
  Val := nil;
  while It.Level >= 0 do
  begin
    Level := It.Level;
    Node := It.Nodes[Level];
    if Node is THamtBitmapNode then
    begin
      BN := THamtBitmapNode(Node);
      if It.Pos[Level] >= Int64(Length(BN.Keys)) then
      begin
        Dec(It.Level);
        Continue;
      end;
      if BN.Keys[It.Pos[Level]] = nil then
      begin
        NextLevel := Level + 1;
        It.Nodes[NextLevel] := THamtNode(Ob(BN.Vals[It.Pos[Level]]));
        It.Pos[Level] := It.Pos[Level] + 1;
        It.Pos[NextLevel] := 0;
        It.Level := NextLevel;
        Continue;
      end;
      Key := BN.Keys[It.Pos[Level]];
      Val := BN.Vals[It.Pos[Level]];
      It.Pos[Level] := It.Pos[Level] + 1;
      Exit(True);
    end;
    if Node is THamtCollisionNode then
    begin
      CN := THamtCollisionNode(Node);
      if It.Pos[Level] >= Int64(Length(CN.Keys)) then
      begin
        Dec(It.Level);
        Continue;
      end;
      Key := CN.Keys[It.Pos[Level]];
      Val := CN.Vals[It.Pos[Level]];
      It.Pos[Level] := It.Pos[Level] + 1;
      Exit(True);
    end;
    { an array node }
    AN := THamtArrayNode(Node);
    I := It.Pos[Level];
    while I < 32 do
    begin
      if AN.Slots[I] <> nil then
      begin
        NextLevel := Level + 1;
        It.Nodes[NextLevel] := THamtNode(Ob(AN.Slots[I]));
        It.Pos[Level] := I + 1;
        It.Pos[NextLevel] := 0;
        It.Level := NextLevel;
        Break;
      end;
      Inc(I);
    end;
    if I >= 32 then
      Dec(It.Level);
  end;
  Result := False;
end;

{ a new iterator over the mapping: Mode is 0 for keys, 1 for values and
  2 for items; Tp is the type of the iterator }
function HamtIterNew(Tp: TVmType; H: TRef; Mode: Integer): TRef;
var
  It: TVmHamtIter;
begin
  It := TVmHamtIter.Create(Tp);
  Result := It;
  It.Hamt := H;
  It.Mode := Mode;
  It.Level := 0;
  It.Nodes[0] := THamtNode(Ob(THamt(Ob(H)).Root));
  It.Pos[0] := 0;
  It.Track;
end;

{ _PyHamt_Eq: the same items, compared with == }
function HamtEq(V, W: TRef): Boolean;
var
  HV, HW: THamt;
  It: TRef;
  Key, VVal, WVal: TRef;
begin
  if Pointer(V) = Pointer(W) then
    Exit(True);
  HV := THamt(Ob(V));
  HW := THamt(Ob(W));
  if HV.Count <> HW.Count then
    Exit(False);
  It := HamtIterNew(tyHamtKeys, V, 0);
  while HamtIterNext(TVmHamtIter(Ob(It)), Key, VVal) do
  begin
    if not HamtFind(W, Ob(Key), WVal) then
      Exit(False);
    if not VmCore.EqBool(Ob(VVal), Ob(WVal)) then
      Exit(False);
  end;
  Result := True;
end;

{ tp_iternext of the iterators }
function HamtIterNextM(S: TVmObj): TRef;
var
  It: TVmHamtIter;
  Key, Val: TRef;
begin
  It := TVmHamtIter(S);
  if not HamtIterNext(It, Key, Val) then
    Exit(nil);
  case It.Mode of
    0: Result := Key;
    1: Result := Val;
    else
      Result := VmCore.Tuple2(Ob(Key), Ob(Val));
  end;
end;

{ the length of an iterator is the size of its mapping }
function HamtIterLen(S: TVmObj): Int64;
begin
  Result := THamt(Ob(TVmHamtIter(S).Hamt)).Count;
end;

{ ---- the current context ---- }

{ context_get: the current context, made empty when there is none }
function ContextGet: TVmContext;
var
  C: TVmContext;
begin
  if CurContext = nil then
  begin
    C := TVmContext.Create(tyContext);
    CurContext := C;
    C.Vars := HamtNew;
    C.Track;
  end;
  Result := TVmContext(Ob(CurContext));
end;

{ context_new_empty }
function ContextNewEmpty: TRef;
var
  C: TVmContext;
begin
  C := TVmContext.Create(tyContext);
  Result := C;
  C.Vars := HamtNew;
  C.Track;
end;

{ context_new_from_vars: a context that shares the mapping }
function ContextNewFromVars(Vars: TRef): TRef;
var
  C: TVmContext;
begin
  C := TVmContext.Create(tyContext);
  Result := C;
  C.Vars := Vars;
  C.Track;
end;

{ _PyContext_Enter }
procedure ContextEnter(C: TVmContext);
begin
  if C.Entered then
    raise VmCore.RuntimeErr('cannot enter context: ' + VmCore.ReprS(C) +
      ' is already entered');
  C.Prev := CurContext;
  C.Entered := True;
  CurContext := C;
  Inc(ContextVer);
end;

{ _PyContext_Exit }
procedure ContextExit(C: TVmContext);
begin
  if not C.Entered then
    raise VmCore.RuntimeErr('cannot exit context: ' + VmCore.ReprS(C) +
      ' has not been entered');
  if Ob(CurContext) <> C then
    raise VmCore.RuntimeErr('cannot exit context: thread state ' +
      'references a different context object');
  CurContext := C.Prev;
  Inc(ContextVer);
  C.Prev := nil;
  C.Entered := False;
end;

{ context_check_key_type }
procedure ContextCheckKey(Key: TVmObj);
begin
  if Key.Typ <> tyContextVar then
    raise VmCore.TypeErr('a ContextVar key was expected, got ' +
      VmCore.ReprS(Key));
end;

{ contextvar_generate_hash: the hash of the name XOR the hash of the
  address, as _Py_HashPointer gives it }
function ContextVarHashOf(Var_: TVmContextVar): Int64;
var
  NameHash, AddrHash, Res: Int64;
  Y: UInt64;
begin
  NameHash := VmCore.HashOf(Ob(Var_.Name));
  Y := UInt64(PtrUInt(Var_));
  { _Py_HashPointerRaw: rotate right by 4 }
  Y := (Y shr 4) or (Y shl (8 * SizeOf(Pointer) - 4));
  AddrHash := Int64(Y);
  if AddrHash = -1 then
    AddrHash := -2;
  Res := AddrHash xor NameHash;
  if Res = -1 then
    Res := -2;
  Result := Res;
end;

{ contextvar_new }
function ContextVarNew(Name, Def: TVmObj): TRef;
var
  V: TVmContextVar;
begin
  if not VmCore.IsStr(Name) then
    raise VmCore.TypeErr('context variable name must be a str');
  V := TVmContextVar.Create(tyContextVar);
  Result := V;
  V.Name := Name;
  if Def <> nil then
    V.Default := Def;
  V.Hash := ContextVarHashOf(V);
  V.Track;
end;

{ contextvar_set: assoc into the current context }
procedure ContextVarSet(Var_: TVmContextVar; Val: TVmObj);
var
  C: TVmContext;
begin
  C := ContextGet;
  C.Vars := HamtAssoc(C.Vars, Var_, Val);
end;

{ contextvar_del: without from the current context; LookupError when the
  variable had no value }
procedure ContextVarDel(Var_: TVmContextVar);
var
  C: TVmContext;
  NewVars: TRef;
begin
  C := ContextGet;
  NewVars := HamtWithout(C.Vars, Var_);
  if Pointer(NewVars) = Pointer(C.Vars) then
    raise VmCore.ErrVal(VmCore.exLookupError, Var_);
  C.Vars := NewVars;
end;

{ token_new }
function TokenNew(Ctx: TVmContext; Var_: TVmContextVar;
  OldVal: TVmObj): TRef;
var
  T: TVmToken;
begin
  T := TVmToken.Create(tyToken);
  Result := T;
  T.Ctx := Ctx;
  T.Var_ := Var_;
  if OldVal <> nil then
    T.OldVal := OldVal;
  T.Used := False;
  T.Track;
end;

{ PyContextVar_Get: the value of the variable in the current context;
  Def is the default of the call (nil when not given); False when there
  is no value at all }
function ContextVarGet(Var_: TVmContextVar; Def: TVmObj;
  out Val: TRef): Boolean;
var
  C: TVmContext;
begin
  Val := nil;
  if CurContext <> nil then
  begin
    C := TVmContext(Ob(CurContext));
    if HamtFind(C.Vars, Var_, Val) then
      Exit(True);
  end;
  if Def <> nil then
  begin
    Val := Def;
    Exit(True);
  end;
  if Var_.Default <> nil then
  begin
    Val := Var_.Default;
    Exit(True);
  end;
  Result := False;
end;

{ PyContextVar_Set: a token with the old value, and the new value set }
function ContextVarSetToken(Var_: TVmContextVar; Val: TVmObj): TRef;
var
  C: TVmContext;
  OldVal: TRef;
begin
  C := ContextGet;
  if not HamtFind(C.Vars, Var_, OldVal) then
    OldVal := nil;
  Result := TokenNew(C, Var_, Ob(OldVal));
  ContextVarSet(Var_, Val);
end;

{ PyContextVar_Reset }
procedure ContextVarReset(Var_: TVmContextVar; Tok: TVmToken);
var
  C: TVmContext;
begin
  if Tok.Used then
    raise VmCore.RuntimeErr(VmCore.ReprS(Tok) + ' has already been used ' +
      'once');
  if Ob(Tok.Var_) <> Var_ then
    raise VmCore.ValueErr(VmCore.ReprS(Tok) + ' was created by a ' +
      'different ContextVar');
  C := ContextGet;
  if Ob(Tok.Ctx) <> C then
    raise VmCore.ValueErr(VmCore.ReprS(Tok) + ' was created in a ' +
      'different Context');
  Tok.Used := True;
  if Tok.OldVal = nil then
    ContextVarDel(Var_)
  else
    ContextVarSet(Var_, Ob(Tok.OldVal));
end;

{ ---- the argument checks of the methods, as the C call machinery and
  the clinic parsers give them ---- }

{ the keyword check of a method descriptor, with the qualname that
  _PyObject_FunctionStr gives it (the module is not in it) }
procedure MethodNoKw(const Qual: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(Qual + '() takes no keyword arguments');
end;

{ _PyArg_CheckPositional, without its own keyword check }
procedure CheckPositional(const Name: string; N, Min, Max: Integer);
begin
  if N < Min then
  begin
    if Min = Max then
      raise VmCore.TypeErr(Format('%s expected %d argument%s, got %d',
        [Name, Min, VmCore.Plural(Min), N]));
    raise VmCore.TypeErr(Format('%s expected at least %d argument%s, ' +
      'got %d', [Name, Min, VmCore.Plural(Min), N]));
  end;
  if N > Max then
  begin
    if Min = Max then
      raise VmCore.TypeErr(Format('%s expected %d argument%s, got %d',
        [Name, Max, VmCore.Plural(Max), N]));
    raise VmCore.TypeErr(Format('%s expected at most %d argument%s, ' +
      'got %d', [Name, Max, VmCore.Plural(Max), N]));
  end;
end;

{ the count check of a METH_O method }
procedure CheckMethO2(const Qual: string; const A: TArgs);
begin
  MethodNoKw(Qual, A);
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s() takes exactly one argument ' +
      '(%d given)', [Qual, A.N]));
end;

{ the count check of a METH_NOARGS method }
procedure CheckMethNoArgs2(const Qual: string; const A: TArgs);
begin
  MethodNoKw(Qual, A);
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s() takes no arguments (%d given)',
      [Qual, A.N]));
end;

{ ---- the types of _contextvars ---- }

{ context_tp_new }
function ContextNew(T: TVmType; const A: TArgs): TRef;
begin
  if (A.N <> 0) or (A.NKw <> 0) then
    raise VmCore.TypeErr('Context() does not accept any arguments');
  Result := ContextNewEmpty;
end;

{ context_tp_iter }
function ContextIter(S: TVmObj): TRef;
begin
  Result := HamtIterNew(tyHamtKeys, TVmContext(S).Vars, 0);
end;

{ context_tp_richcompare }
function ContextRich(A, B: TVmObj; Op: Integer): TRef;
var
  Eq: Boolean;
begin
  if (A.Typ <> tyContext) or (B.Typ <> tyContext) or
    ((Op <> VmCore.opEq) and (Op <> VmCore.opNe)) then
  begin
    Result := VmCore.NotImplO;
    Exit;
  end;
  Eq := HamtEq(TVmContext(A).Vars, TVmContext(B).Vars);
  if Op = VmCore.opNe then
    Eq := not Eq;
  Result := VmCore.NewBool(Eq);
end;

{ context_tp_len }
function ContextLen(S: TVmObj): Int64;
begin
  Result := THamt(Ob(TVmContext(S).Vars)).Count;
end;

{ context_tp_subscript }
function ContextSubscript(S, K: TVmObj): TRef;
var
  Val: TRef;
begin
  ContextCheckKey(K);
  if not HamtFind(TVmContext(S).Vars, K, Val) then
    raise VmCore.KeyErr(K);
  Result := Val;
end;

{ context_tp_contains }
function ContextContains(S, K: TVmObj): Boolean;
var
  Val: TRef;
begin
  ContextCheckKey(K);
  Result := HamtFind(TVmContext(S).Vars, K, Val);
end;

{ Context.get: METH_FASTCALL with _PyArg_CheckPositional("get", 1, 2) }
function ContextGetM(S: TVmObj; const A: TArgs): TRef;
var
  Key, Def: TVmObj;
  Val: TRef;
begin
  MethodNoKw('Context.get', A);
  CheckPositional('get', A.N, 1, 2);
  Key := A.Arg(0);
  if A.N >= 2 then
    Def := A.Arg(1)
  else
    Def := VmCore.NoneO;
  ContextCheckKey(Key);
  if HamtFind(TVmContext(S).Vars, Key, Val) then
    Exit(Val);
  Result := Def;
end;

{ Context.items, Context.keys, Context.values, Context.copy: METH_NOARGS }
function ContextItemsM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs2('Context.items', A);
  Result := HamtIterNew(tyHamtItems, TVmContext(S).Vars, 2);
end;

function ContextKeysM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs2('Context.keys', A);
  Result := HamtIterNew(tyHamtKeys, TVmContext(S).Vars, 0);
end;

function ContextValuesM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs2('Context.values', A);
  Result := HamtIterNew(tyHamtValues, TVmContext(S).Vars, 1);
end;

function ContextCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckMethNoArgs2('Context.copy', A);
  Result := ContextNewFromVars(TVmContext(S).Vars);
end;

{ context_run }
function ContextRunM(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmContext;
begin
  if A.N < 1 then
    raise VmCore.TypeErr('run() missing 1 required positional argument');
  C := TVmContext(S);
  ContextEnter(C);
  { C exits even when the call raised; an error of the exit replaces the
    result and the error of the call, as the finally of Pascal does }
  try
    Result := VmCore.Call(A.Arg(0), A.Skip(1));
  finally
    ContextExit(C);
  end;
end;

{ contextvar_tp_new: vgetargskeywords with the format "O|$O:ContextVar"
  and the keyword list ("", "default"), that is pos = 1, len = 2, and
  min = max = 1 once the '|' and the '$' are seen }
function ContextVarNewT(T: TVmType; const A: TArgs): TRef;
var
  Name, Def: TVmObj;
  I: Integer;
  K: string;
begin
  if A.Total > 2 then
    raise VmCore.TypeErr(Format('ContextVar() takes at most 2 ' +
      '%sargument%s (%d given)', [BoolToStr(A.N = 0, 'keyword ', ''),
      VmCore.Plural(2), A.Total]));
  Name := nil;
  Def := nil;
  { i = 0: the name, positional-only; when it is missing the error is
    deferred, as vgetargskeywords does with skip }
  if A.N >= 1 then
    Name := A.Arg(0);
  { i = 1: the '|' sets min = 1 and the '$' sets max = 1 }
  if A.N > 1 then
    raise VmCore.TypeErr(Format('ContextVar() takes at most 1 positional ' +
      'argument (%d given)', [A.N]));
  if Name = nil then
    raise VmCore.TypeErr(Format('ContextVar() takes exactly 1 positional ' +
      'argument (%d given)', [A.N]));
  { the default, keyword-only }
  if A.NKw > 0 then
  begin
    for I := 0 to A.NKw - 1 do
    begin
      K := VmCore.SOf(A.Kw.Item(I));
      if K = 'default' then
        Def := A.Arg(A.N + I)
      else
        raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
          'argument for ContextVar()');
    end;
  end;
  Result := ContextVarNew(Name, Def);
end;

{ contextvar_tp_hash }
function ContextVarHashM(S: TVmObj): Int64;
begin
  Result := TVmContextVar(S).Hash;
end;

{ contextvar_tp_repr }
function ContextVarReprM(S: TVmObj): TRef;
var
  V: TVmContextVar;
  T: string;
begin
  V := TVmContextVar(S);
  T := '<ContextVar name=' + VmCore.ReprS(Ob(V.Name));
  if V.Default <> nil then
    T := T + ' default=' + VmCore.ReprS(Ob(V.Default));
  T := T + ' at ' + VmTypes.Hex(Pointer(V)) + '>';
  Result := VmCore.NewStr(T);
end;

{ ContextVar.get: METH_FASTCALL with _PyArg_CheckPositional("get", 0, 1) }
function ContextVarGetM(S: TVmObj; const A: TArgs): TRef;
var
  Val: TRef;
  Def: TVmObj;
begin
  if S.Typ <> tyContextVar then
    raise VmCore.TypeErr('an instance of ContextVar was expected');
  MethodNoKw('ContextVar.get', A);
  CheckPositional('get', A.N, 0, 1);
  if A.N = 0 then
    Def := nil
  else
    Def := A.Arg(0);
  if not ContextVarGet(TVmContextVar(S), Def, Val) then
    raise VmCore.ErrVal(VmCore.exLookupError, S);
  Result := Val;
end;

{ ContextVar.set: METH_O }
function ContextVarSetM(S: TVmObj; const A: TArgs): TRef;
begin
  if S.Typ <> tyContextVar then
    raise VmCore.TypeErr('an instance of ContextVar was expected');
  CheckMethO2('ContextVar.set', A);
  Result := ContextVarSetToken(TVmContextVar(S), A.Arg(0));
end;

{ ContextVar.reset: METH_O }
function ContextVarResetM(S: TVmObj; const A: TArgs): TRef;
var
  Tok: TVmObj;
begin
  CheckMethO2('ContextVar.reset', A);
  Tok := A.Arg(0);
  if Tok.Typ <> tyToken then
    raise VmCore.TypeErr('expected an instance of Token, got ' +
      VmCore.ReprS(Tok));
  ContextVarReset(TVmContextVar(S), TVmToken(Tok));
  Result := VmCore.None;
end;

{ the member name of ContextVar }
function ContextVarGetName(S: TVmObj): TRef;
begin
  Result := TVmContextVar(S).Name;
end;

{ token_tp_new }
function TokenNewT(T: TVmType; const A: TArgs): TRef;
begin
  Result := nil;
  raise VmCore.RuntimeErr('Tokens can only be created by ContextVars');
end;

{ token_tp_repr }
function TokenReprM(S: TVmObj): TRef;
var
  T: TVmToken;
  X: string;
begin
  T := TVmToken(S);
  X := '<Token';
  if T.Used then
    X := X + ' used';
  X := X + ' var=' + VmCore.ReprS(Ob(T.Var_));
  X := X + ' at ' + VmTypes.Hex(Pointer(T)) + '>';
  Result := VmCore.NewStr(X);
end;

{ token_get_var }
function TokenGetVar(S: TVmObj): TRef;
begin
  Result := TVmToken(S).Var_;
end;

{ token_get_old_value }
function TokenGetOldValue(S: TVmObj): TRef;
begin
  if TVmToken(S).OldVal = nil then
    Result := TokenMissingObj
  else
    Result := TVmToken(S).OldVal;
end;

{ the repr of Token.MISSING }
function TokenMissingRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr('<Token.MISSING>');
end;

{ _contextvars.copy_context: PyContext_CopyCurrent }
function CopyContextM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ContextNewFromVars(ContextGet.Vars);
end;

{ ---- making the types and the module ---- }

procedure InitModContextVars;
var
  T: TVmType;
  N: TVmNative;
begin
  { the types of the HAMT, which no Python code sees }
  tyHamt := VmCore.NewStatic('hamt', nil, THamt, [tfNoNew]);
  VmCore.ReadyType(tyHamt);
  tyHamtBitmapNode := VmCore.NewStatic('hamt_bitmap_node', nil,
    THamtBitmapNode, [tfNoNew]);
  VmCore.ReadyType(tyHamtBitmapNode);
  tyHamtArrayNode := VmCore.NewStatic('hamt_array_node', nil,
    THamtArrayNode, [tfNoNew]);
  VmCore.ReadyType(tyHamtArrayNode);
  tyHamtCollisionNode := VmCore.NewStatic('hamt_collision_node', nil,
    THamtCollisionNode, [tfNoNew]);
  VmCore.ReadyType(tyHamtCollisionNode);

  { the iterators over a mapping: 'keys', 'values' and 'items' }
  tyHamtKeys := VmCore.NewStatic('keys', nil, TVmHamtIter, [tfNoNew]);
  T := tyHamtKeys;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @HamtIterNextM;
  T.S[mpLen] := @HamtIterLen;
  VmCore.ReadyType(T);
  tyHamtValues := VmCore.NewStatic('values', nil, TVmHamtIter, [tfNoNew]);
  T := tyHamtValues;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @HamtIterNextM;
  T.S[mpLen] := @HamtIterLen;
  VmCore.ReadyType(T);
  tyHamtItems := VmCore.NewStatic('items', nil, TVmHamtIter, [tfNoNew]);
  T := tyHamtItems;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @HamtIterNextM;
  T.S[mpLen] := @HamtIterLen;
  VmCore.ReadyType(T);

  { _contextvars.Context }
  T := VmCore.NewStatic('_contextvars.Context', nil, TVmContext,
    [tfBase, tfWeak]);
  tyContext := T;
  T.S[sNew] := @ContextNew;
  T.S[sIter] := @ContextIter;
  T.S[sRich] := @ContextRich;
  T.S[sHash] := @VmCore.HashNotImpl;
  T.S[mpLen] := @ContextLen;
  T.S[mpSub] := @ContextSubscript;
  T.S[sqContains] := @ContextContains;
  N := VmCore.AddMethod(T, 'get', @ContextGetM, mkAny);
  N.Doc := 'get($self, key, default=None, /)'#10'--'#10#10 +
    'Return the value for `key` if `key` has the value in the context ' +
    'object.'#10#10 +
    'If `key` does not exist, return `default`. If `default` is not ' +
    'given,'#10 +
    'return None.';
  N := VmCore.AddMethod(T, 'items', @ContextItemsM, mkAny);
  N.Doc := 'items($self, /)'#10'--'#10#10 +
    'Return all variables and their values in the context object.'#10#10 +
    'The result is returned as a list of 2-tuples (variable, value).';
  N := VmCore.AddMethod(T, 'keys', @ContextKeysM, mkAny);
  N.Doc := 'keys($self, /)'#10'--'#10#10 +
    'Return a list of all variables in the context object.';
  N := VmCore.AddMethod(T, 'values', @ContextValuesM, mkAny);
  N.Doc := 'values($self, /)'#10'--'#10#10 +
    'Return a list of all variables'' values in the context object.';
  N := VmCore.AddMethod(T, 'copy', @ContextCopyM, mkAny);
  N.Doc := 'copy($self, /)'#10'--'#10#10 +
    'Return a shallow copy of the context object.';
  VmCore.AddMethod(T, 'run', @ContextRunM, mkAny);
  VmCore.ReadyType(T);

  { _contextvars.ContextVar }
  T := VmCore.NewStatic('_contextvars.ContextVar', nil, TVmContextVar,
    [tfBase]);
  tyContextVar := T;
  T.S[sNew] := @ContextVarNewT;
  T.S[sRepr] := @ContextVarReprM;
  T.S[sHash] := @ContextVarHashM;
  VmCore.AddGet(T, 'name', @ContextVarGetName, nil, True);
  N := VmCore.AddMethod(T, 'get', @ContextVarGetM, mkAny);
  N.Doc := 'get($self, default=<unrepresentable>, /)'#10'--'#10#10 +
    'Return a value for the context variable for the current context.'#10#10 +
    'If there is no value for the variable in the current context, the ' +
    'method will:'#10 +
    ' * return the value of the default argument of the method, if ' +
    'provided; or'#10 +
    ' * return the default value for the context variable, if it was ' +
    'created'#10 +
    '   with one; or'#10 +
    ' * raise a LookupError.';
  N := VmCore.AddMethod(T, 'set', @ContextVarSetM, mkAny);
  N.Doc := 'set($self, value, /)'#10'--'#10#10 +
    'Call to set a new value for the context variable in the current ' +
    'context.'#10#10 +
    'The required value argument is the new value for the context ' +
    'variable.'#10#10 +
    'Returns a Token object that can be used to restore the variable to ' +
    'its previous'#10 +
    'value via the `ContextVar.reset()` method.';
  N := VmCore.AddMethod(T, 'reset', @ContextVarResetM, mkAny);
  N.Doc := 'reset($self, token, /)'#10'--'#10#10 +
    'Reset the context variable.'#10#10 +
    'The variable is reset to the value it had before the ' +
    '`ContextVar.set()` that'#10 +
    'created the token was used.';
  VmCore.AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem,
    mkOne);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  VmCore.ReadyType(T);

  { _contextvars.Token }
  T := VmCore.NewStatic('_contextvars.Token', nil, TVmToken, [tfBase]);
  tyToken := T;
  T.S[sNew] := @TokenNewT;
  T.S[sRepr] := @TokenReprM;
  T.S[sHash] := @VmCore.HashNotImpl;
  VmCore.AddGet(T, 'var', @TokenGetVar);
  VmCore.AddGet(T, 'old_value', @TokenGetOldValue);
  VmCore.AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem,
    mkOne);
  N := TVmNative(T.Dict.GetS('__class_getitem__'));
  N.Doc := 'See PEP 585';
  VmCore.ReadyType(T);

  { Token.MISSING and its singleton, which _PyContext_Init puts into the
    dict of the Token type }
  T := VmCore.NewStatic('Token.MISSING', nil, TVmTokenMissing, [tfNoNew]);
  tyTokenMissing := T;
  T.S[sRepr] := @TokenMissingRepr;
  VmCore.ReadyType(T);
  TokenMissingObj := TVmTokenMissing.Create(tyTokenMissing);
  tyToken.Dict.PutS('MISSING', Ob(TokenMissingObj));
end;

{ the module _contextvars }
function MakeContextVars: TRef;
var
  M: TRef;
  Mo: TVmObj;
begin
  M := VmTypes.NewModule('_contextvars');
  Mo := VmCore.Ob(M);
  VmCore.InstDict(Mo).PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    'Context Variables')));
  VmCore.InstDict(Mo).PutS('Context', tyContext);
  VmCore.InstDict(Mo).PutS('ContextVar', tyContextVar);
  VmCore.InstDict(Mo).PutS('Token', tyToken);
  AddModFunc(Mo, 'copy_context', @CopyContextM, mkNoArgs, 0, 0, '');
  Result := M;
end;

{ ==== _imp: the low-level import machinery, Python/import.c ==== }

var
  { the import lock of the interpreter, as a recursive counter: held
    when positive. CPython keeps it per interpreter and per thread;
    the machine runs one thread, so a counter is the same state }
  ImportLockLevel: Integer;

{ _PyArg_BadArgument: 'F() display must be expected, not T'. None is
  named 'None', every other type by its tp_name; expected and the type
  name are cut at 50 characters, as the C format does }
procedure ImpBadArg(const F, Display, Expected: string; O: TVmObj);
var
  T: string;
begin
  if O = VmCore.NoneO then
    T := 'None'
  else
    T := Copy(O.Typ.Name, 1, 50);
  raise VmCore.TypeErr(F + '() ' + Display + ' must be ' +
    Copy(Expected, 1, 50) + ', not ' + T);
end;

{ _imp.extension_suffixes: without dynamic loading the list is empty,
  as in a CPython built without HAVE_DYNAMIC_LOADING }
function ImpExtensionSuffixes(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewList;
end;

{ _imp.lock_held }
function ImpLockHeld(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(ImportLockLevel > 0);
end;

{ _imp.acquire_lock }
function ImpAcquireLock(S: TVmObj; const A: TArgs): TRef;
begin
  Inc(ImportLockLevel);
  Result := VmCore.NoneO;
end;

{ _imp.release_lock }
function ImpReleaseLock(S: TVmObj; const A: TArgs): TRef;
begin
  if ImportLockLevel <= 0 then
    raise VmCore.ErrOf(VmCore.exRuntimeError,
      'not holding the import lock');
  Dec(ImportLockLevel);
  Result := VmCore.NoneO;
end;

{ _imp.find_frozen: there are no frozen modules, so the answer is
  always None, as find_frozen returns for FROZEN_NOT_FOUND }
function ImpFindFrozen(S: TVmObj; const A: TArgs): TRef;
var
  R: TObjs;
begin
  R := UnpackKw('find_frozen', A, ['name', 'withdata'], 1, 1, 1);
  if not VmCore.IsStr(R[0]) then
    ImpBadArg('find_frozen', 'argument 1', 'str', R[0]);
  { withdata only selects the data of the frozen module, of which
    there is none; C still runs its bool converter, which here could
    only fail in a __bool__ that raises }
  Result := VmCore.NoneO;
end;

{ _imp.get_frozen_object }
function ImpGetFrozenObject(S: TVmObj; const A: TArgs): TRef;
var
  Name, Data: TVmObj;
  B: TBufInfo;
  Raw: RawByteString;
  C: TPyConst;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_imp.get_frozen_object() takes no keyword ' +
      'arguments');
  CheckPositional('get_frozen_object', A.N, 1, 2);
  Name := A.Arg(0);
  if not VmCore.IsStr(Name) then
    ImpBadArg('get_frozen_object', 'argument 1', 'str', Name);
  if A.N > 1 then
    Data := A.Arg(1)
  else
    Data := VmCore.NoneO;
  if not VmCore.GetBuffer(Data, B) then
  begin
    { no buffer: either not bytes at all, or None, which looks up the
      frozen module, of which there is none }
    if Data <> VmCore.NoneO then
      ImpBadArg('get_frozen_object', 'argument 2', 'bytes', Data);
    raise VmCore.ErrOf(VmCore.exImportError,
      'No such frozen object named ' + VmCore.ReprS(Name));
  end;
  if B.Len = 0 then
    raise VmCore.ErrOf(VmCore.exImportError, 'Frozen object named ' +
      VmCore.ReprS(Name) + ' is invalid');
  SetLength(Raw, B.Len);
  Move(B.P^, Raw[1], B.Len);
  { unmarshal_frozen_code: a failed read is FROZEN_INVALID, whatever
    the marshal error was }
  try
    C := Marshal.Loads(Raw);
  except
    on E: EPyError do
      raise VmCore.ErrOf(VmCore.exImportError, 'Frozen object named ' +
        VmCore.ReprS(Name) + ' is invalid');
    on E: Codecs.ECodecsUnicodeDecodeError do
      raise VmCore.ErrOf(VmCore.exImportError, 'Frozen object named ' +
        VmCore.ReprS(Name) + ' is invalid');
  end;
  if C.Kind <> pcCode then
    raise VmCore.TypeErr('frozen object ' + VmCore.ReprS(Name) +
      ' is not a code object');
  Result := ObjOfConst(C);
end;

{ _imp.is_frozen_package: no frozen modules, so always the error of
  FROZEN_NOT_FOUND }
function ImpIsFrozenPackage(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    ImpBadArg('is_frozen_package', 'argument', 'str', O);
  Result := VmCore.NoneO;
  raise VmCore.ErrOf(VmCore.exImportError,
    'No such frozen object named ' + VmCore.ReprS(O));
end;

{ the builtin table of the machine, as sys.builtin_module_names shows
  it: VmModSys keeps its list private, and this visible copy is what
  INITTAB is to is_builtin and create_builtin in C }
function ImpInBuiltinTable(const N: string): Boolean;
var
  SysMod, R: TRef;
  T: TVmTuple;
  O: TVmObj;
  I: Integer;
begin
  Result := False;
  SysMod := VmCore.DictOf(VmEval.Modules).GetS('sys');
  if SysMod = nil then
    Exit;
  R := VmCore.TryAttrS(VmCore.Ob(SysMod), 'builtin_module_names');
  if R = nil then
    Exit;
  if not (VmCore.Ob(R) is TVmTuple) then
    Exit;
  T := TVmTuple(VmCore.Ob(R));
  for I := 0 to T.Count - 1 do
  begin
    O := T.Item(I);
    if VmCore.IsStr(O) and (VmCore.SOf(O) = N) then
      Exit(True);
  end;
end;

{ is_builtin of import.c over the builtin table of the machine: -1
  for the internal modules, whose initfunc is NULL, 1 for a name in
  the table, 0 else }
function ImpIsBuiltin(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  Name: string;
begin
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    ImpBadArg('is_builtin', 'argument', 'str', O);
  Name := VmCore.SOf(O);
  if (Name = 'sys') or (Name = 'builtins') then
  begin
    Result := VmCore.NewInt(-1);
    Exit;
  end;
  if ImpInBuiltinTable(Name) then
    Result := VmCore.NewInt(1)
  else
    Result := VmCore.NewInt(0);
end;

{ _imp.is_frozen: no frozen modules, so always False }
function ImpIsFrozen(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    ImpBadArg('is_frozen', 'argument', 'str', O);
  Result := VmCore.FalseO;
end;

{ _imp.init_frozen: PyImport_ImportFrozenModuleObject returns 0 for a
  name that is not frozen, and the impl returns None for it }
function ImpInitFrozen(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if not VmCore.IsStr(O) then
    ImpBadArg('init_frozen', 'argument', 'str', O);
  Result := VmCore.NoneO;
end;

{ _imp._frozen_module_names: no frozen modules, so the list is empty }
function ImpFrozenModuleNames(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewList;
end;

{ _imp._override_frozen_modules_for_tests: the int converter of the
  clinic runs; without frozen modules the value would change
  nothing, so it is not stored }
function ImpOverrideFrozen(S: TVmObj; const A: TArgs): TRef;
begin
  AsCInt(A.Arg(0));
  Result := VmCore.NoneO;
end;

{ _imp._override_multi_interp_extensions_check: the machine has only
  the main interpreter, so the call always fails, after the int
  converter of the clinic has run; its value would be stored only in
  a sub-interpreter }
function ImpOverrideMie(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NoneO;
  AsCInt(A.Arg(0));
  raise VmCore.ErrOf(VmCore.exRuntimeError,
    '_imp._override_multi_interp_extensions_check() cannot be ' +
    'used in the main interpreter');
end;

{ create_builtin of import.c: an existing module of the name wins;
  the internal modules come from the module table; a name in the
  builtin table gives a fresh module, as PyModule_FromDefAndSpec
  makes one; else None }
function ImpCreateBuiltin(S: TVmObj; const A: TArgs): TRef;
var
  Spec, Name: TVmObj;
  R: TRef;
  N: string;
begin
  Spec := A.Arg(0);
  R := VmCore.GetAttrS(Spec, 'name');
  Name := VmCore.Ob(R);
  if not VmCore.IsStr(Name) then
    raise VmCore.TypeErr('name must be string, not ' +
      Copy(Name.Typ.Name, 1, 200));
  N := VmCore.SOf(Name);
  { import_find_extension: a module of that name already loaded }
  R := VmCore.DictOf(VmEval.Modules).GetS(N);
  if R <> nil then
    Exit(R);
  if (N = 'sys') or (N = 'builtins') then
  begin
    { cannot re-init an internal module: AddModuleObject, which
      creates it when it is absent }
    R := VmTypes.NewModule(N);
    VmCore.DictOf(VmEval.Modules).PutS(N, VmCore.Ob(R));
    Exit(R);
  end;
  if ImpInBuiltinTable(N) then
  begin
    { a name in the builtin table: the importer of the machine makes
      the module, because the list of makers of VmEval is private to
      it; it puts the module into sys.modules, which create_builtin
      must not do, so it takes it out again. A name that the machine
      cannot make raises ImportError, where CPython would run an init
      function that the machine does not have: None, an adaptation
      noted in the header }
    try
      R := VmEval.ImportName(N);
    except
      on E: EVmError do
      begin
        if not VmCore.ErrIs(E, VmCore.exImportError) then
          raise;
        Result := VmCore.NoneO;
        Exit;
      end;
    end;
    if VmCore.DictOf(VmEval.Modules).GetS(N) <> nil then
      VmCore.DictOf(VmEval.Modules).DelS(N);
    Exit(R);
  end;
  Result := VmCore.NoneO;
end;

{ _imp.exec_builtin: exec_builtin_or_dynamic returns 0 for a
  non-module, a module without a def and an already initialized
  module; the modules of the machine are initialized when made, so
  the answer is always 0 }
function ImpExecBuiltin(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(0);
end;

{ update_code_filenames: replace the file name in the code and in the
  nested codes of its constants, where it equals OldN }
procedure UpdateCodeFilenames(Co: TVmCode; const OldN: string;
  NewR: TRef);
var
  I: Integer;
  K: TVmObj;
begin
  if VmCore.SOf(VmCore.Ob(Co.FileName)) <> OldN then
    Exit;
  Co.FileName := NewR;
  for I := 0 to High(Co.Consts) do
  begin
    K := VmCore.Ob(Co.Consts[I]);
    if K.Typ.IsSub(VmFunc.tyCode) then
      UpdateCodeFilenames(TVmCode(K), OldN, NewR);
  end;
end;

{ update_compiled_module }
procedure UpdateCompiledModule(Co: TVmCode; const NewN: string);
var
  OldR, NewR: TRef;
begin
  if VmCore.SOf(VmCore.Ob(Co.FileName)) = NewN then
    Exit;
  OldR := Co.FileName;
  NewR := VmCore.NewStr(NewN);
  UpdateCodeFilenames(Co, VmCore.SOf(VmCore.Ob(OldR)), NewR);
end;

{ _imp._fix_co_filename }
function ImpFixCoFilename(S: TVmObj; const A: TArgs): TRef;
var
  Code, Path: TVmObj;
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr('_imp._fix_co_filename() takes no keyword ' +
      'arguments');
  CheckPositional('_fix_co_filename', A.N, 2, 2);
  Code := A.Arg(0);
  if not Code.Typ.IsSub(VmFunc.tyCode) then
    ImpBadArg('_fix_co_filename', 'argument 1', 'code', Code);
  Path := A.Arg(1);
  if not VmCore.IsStr(Path) then
    ImpBadArg('_fix_co_filename', 'argument 2', 'str', Path);
  UpdateCompiledModule(TVmCode(Code), VmCore.SOf(Path));
  Result := VmCore.NoneO;
end;

{ _imp.source_hash: _Py_KeyedHash of the source, which is siphash13
  with the key as k0 and 0 as k1, as 8 bytes little-endian }
function ImpSourceHash(S: TVmObj; const A: TArgs): TRef;
var
  R: TObjs;
  Key: Int64;
  B: TBufInfo;
  Arr: PyTypes.TByteArray;
  H: QWord;
  Raw: RawByteString;
begin
  R := UnpackKw('source_hash', A, ['key', 'source'], 0, 2, 2);
  Key := VmCore.IntVal(R[0]);
  {$IFDEF WINDOWS}
  { long has 32 bits on Windows, and PyLong_AsLong checks its range }
  if (Key > 2147483647) or (Key < -2147483647 - 1) then
    raise VmCore.OverflowErr('Python int too large to convert to ' +
      'C long');
  {$ENDIF}
  if not VmCore.GetBuffer(R[1], B) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      Copy(R[1].Typ.Name, 1, 200) + '''');
  { the buffers of the machine are always contiguous, so the
    contiguity check of the clinic cannot fire }
  SetLength(Arr, B.Len);
  if B.Len > 0 then
    Move(B.P^, Arr[0], B.Len);
  H := PyHash.SipHash13(QWord(Key), 0, Arr);
  { all the systems this compiles for are little-endian, as the C
    code forces its result to be }
  SetLength(Raw, 8);
  Move(H, Raw[1], 8);
  Result := VmCore.NewBytes(Raw);
end;

{ the module _imp }
function MakeImp: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_imp');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    '(Extremely) low-level import machinery bits as used by ' +
    'importlib.')));
  D.PutS('check_hash_based_pycs',
    VmCore.Ob(VmCore.NewStr('default')));
  AddModFunc(Mo, 'extension_suffixes', @ImpExtensionSuffixes,
    mkNoArgs, 0, 0,
    'extension_suffixes($module, /)'#10'--'#10#10 +
    'Returns the list of file suffixes used to identify extension ' +
    'modules.');
  AddModFunc(Mo, 'lock_held', @ImpLockHeld, mkNoArgs, 0, 0,
    'lock_held($module, /)'#10'--'#10#10 +
    'Return True if the import lock is currently held, else False.' +
    #10#10'On platforms without threads, return False.');
  AddModFunc(Mo, 'acquire_lock', @ImpAcquireLock, mkNoArgs, 0, 0,
    'acquire_lock($module, /)'#10'--'#10#10 +
    'Acquires the interpreter''s import lock for the current ' +
    'thread.'#10#10 +
    'This lock should be used by import hooks to ensure ' +
    'thread-safety when importing'#10 +
    'modules. On platforms without threads, this function does ' +
    'nothing.');
  AddModFunc(Mo, 'release_lock', @ImpReleaseLock, mkNoArgs, 0, 0,
    'release_lock($module, /)'#10'--'#10#10 +
    'Release the interpreter''s import lock.'#10#10 +
    'On platforms without threads, this function does nothing.');
  AddModFunc(Mo, 'find_frozen', @ImpFindFrozen, mkAny, 0, -1,
    'find_frozen($module, name, /, *, withdata=False)'#10'--'#10#10 +
    'Return info about the corresponding frozen module (if there is ' +
    'one) or None.'#10#10 +
    'The returned info (a 2-tuple):'#10#10 +
    ' * data         the raw marshalled bytes'#10 +
    ' * is_package   whether or not it is a package'#10 +
    ' * origname     the originally frozen module''s name, or None ' +
    'if not'#10 +
    '                a stdlib module (this will usually be the same ' +
    'as'#10 +
    '                the module''s current name)');
  AddModFunc(Mo, 'get_frozen_object', @ImpGetFrozenObject, mkAny,
    0, -1,
    'get_frozen_object($module, name, data=None, /)'#10'--'#10#10 +
    'Create a code object for a frozen module.');
  AddModFunc(Mo, 'is_frozen_package', @ImpIsFrozenPackage, mkOne,
    1, 1,
    'is_frozen_package($module, name, /)'#10'--'#10#10 +
    'Returns True if the module name is of a frozen package.');
  AddModFunc(Mo, 'create_builtin', @ImpCreateBuiltin, mkOne, 1, 1,
    'create_builtin($module, spec, /)'#10'--'#10#10 +
    'Create an extension module.');
  AddModFunc(Mo, 'init_frozen', @ImpInitFrozen, mkOne, 1, 1,
    'init_frozen($module, name, /)'#10'--'#10#10 +
    'Initializes a frozen module.');
  AddModFunc(Mo, 'is_builtin', @ImpIsBuiltin, mkOne, 1, 1,
    'is_builtin($module, name, /)'#10'--'#10#10 +
    'Returns True if the module name corresponds to a built-in ' +
    'module.');
  AddModFunc(Mo, 'is_frozen', @ImpIsFrozen, mkOne, 1, 1,
    'is_frozen($module, name, /)'#10'--'#10#10 +
    'Returns True if the module name corresponds to a frozen ' +
    'module.');
  AddModFunc(Mo, '_frozen_module_names', @ImpFrozenModuleNames,
    mkNoArgs, 0, 0,
    '_frozen_module_names($module, /)'#10'--'#10#10 +
    'Returns the list of available frozen modules.');
  AddModFunc(Mo, '_override_frozen_modules_for_tests',
    @ImpOverrideFrozen, mkOne, 1, 1,
    '_override_frozen_modules_for_tests($module, override, /)'#10 +
    '--'#10#10 +
    '(internal-only) Override PyConfig.use_frozen_modules.'#10#10 +
    '(-1: "off", 1: "on", 0: no override)'#10 +
    'See frozen_modules() in Lib/test/support/import_helper.py.');
  AddModFunc(Mo, '_override_multi_interp_extensions_check',
    @ImpOverrideMie, mkOne, 1, 1,
    '_override_multi_interp_extensions_check($module, override, /)' +
    #10'--'#10#10 +
    '(internal-only) Override ' +
    'PyInterpreterConfig.check_multi_interp_extensions.'#10#10 +
    '(-1: "never", 1: "always", 0: no override)');
  AddModFunc(Mo, 'exec_builtin', @ImpExecBuiltin, mkOne, 1, 1,
    'exec_builtin($module, mod, /)'#10'--'#10#10 +
    'Initialize a built-in module.');
  AddModFunc(Mo, '_fix_co_filename', @ImpFixCoFilename, mkAny, 0, -1,
    '_fix_co_filename($module, code, path, /)'#10'--'#10#10 +
    'Changes code.co_filename to specify the passed-in file path.' +
    #10#10 +
    '  code'#10'    Code object to change.'#10 +
    '  path'#10'    File path to use.');
  AddModFunc(Mo, 'source_hash', @ImpSourceHash, mkAny, 0, -1,
    'source_hash($module, /, key, source)'#10'--'#10#10);
  Result := M;
end;

{ ==== _warnings: Python/_warnings.c ==== }

var
  { the warnings state of the interpreter, which C keeps in
    interp->warnings: the filters, the once registry, the default
    action and the version that _filters_mutated counts up }
  WarnFilters: TRef;
  WarnOnceRegistry: TRef;
  WarnDefaultAction: TRef;
  WarnFiltersVersion: Int64;

{ get_warnings_attr: an attribute of the warnings module, imported
  when TryImport is set (an ImportError there is cleared, as in C),
  or taken from sys.modules without importing }
function WarnAttr(const Name: string; TryImport: Boolean): TRef;
var
  W: TRef;
begin
  Result := nil;
  if TryImport then
  begin
    try
      W := VmEval.ImportName('warnings');
    except
      on E: EVmError do
      begin
        if not VmCore.ErrIs(E, VmCore.exImportError) then
          raise;
        Exit;
      end;
    end;
  end
  else
  begin
    W := VmCore.DictOf(VmEval.Modules).GetS('warnings');
    if W = nil then
      Exit;
  end;
  Result := VmCore.TryAttrS(VmCore.Ob(W), Name);
end;

{ get_once_registry: the onceregistry of the warnings module when it
  has one, or the state of the interpreter }
function WarnOnceReg: TRef;
var
  R: TRef;
  O: TVmObj;
begin
  R := WarnAttr('onceregistry', False);
  if R = nil then
    Exit(WarnOnceRegistry);
  O := VmCore.Ob(R);
  if not (O is TVmDict) then
    raise VmCore.TypeErr('_warnings.onceregistry must be a dict, ' +
      'not ''' + Copy(O.Typ.Name, 1, 200) + '''');
  WarnOnceRegistry := R;
  Result := R;
end;

{ get_default_action }
function WarnDefaultAct: TRef;
var
  R: TRef;
  O: TVmObj;
begin
  R := WarnAttr('defaultaction', False);
  if R = nil then
    Exit(WarnDefaultAction);
  O := VmCore.Ob(R);
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('_warnings.defaultaction must be a string, ' +
      'not ''' + Copy(O.Typ.Name, 1, 200) + '''');
  WarnDefaultAction := R;
  Result := R;
end;

{ check_matched: None matches everything, an exact str compares
  equal, anything else is a regex whose match method is called }
function WarnMatched(Obj, Arg: TVmObj): Boolean;
var
  R: TRef;
begin
  if Obj = VmCore.NoneO then
    Exit(True);
  if Obj.Typ = VmCore.tyStr then
  begin
    if not VmCore.IsStr(Arg) then
      raise VmCore.TypeErr('Can''t compare str and ' +
        Copy(Arg.Typ.Name, 1, 100));
    Exit(VmCore.SOf(Obj) = VmCore.SOf(Arg));
  end;
  R := VmCore.CallMethod(Obj, 'match', [Arg]);
  Result := VmCore.Truth(VmCore.Ob(R));
end;

{ recursive_issubclass of abstract.c with its argument checks, which
  PyObject_IsSubclass reaches for a class and for a non-class }
function WarnIsSubclass(C, Cls: TVmObj): Boolean;
var
  I: Integer;
begin
  if not VmCore.IsType(C) then
    raise VmCore.TypeErr('issubclass() arg 1 must be a class');
  if VmCore.IsTuple(Cls) then
  begin
    for I := 0 to TVmTuple(Cls).Count - 1 do
      if not VmCore.IsType(TVmTuple(Cls).Item(I)) then
        raise VmCore.TypeErr('issubclass() arg 2 must be a class, ' +
          'a tuple of classes, or a union');
  end
  else if not VmCore.IsType(Cls) then
    raise VmCore.TypeErr('issubclass() arg 2 must be a class, ' +
      'a tuple of classes, or a union');
  Result := VmCore.IsSubclass(C, Cls);
end;

{ PyLong_AsSsize_t: an int, without the __index__ call }
function WarnAsSsize(O: TVmObj): Int64;
begin
  if not (O is TVmInt) then
    raise VmCore.TypeErr('an integer is required');
  if TVmInt(O).IsBig then
    raise VmCore.OverflowErr('Python int too large to convert to ' +
      'C ssize_t');
  Result := TVmInt(O).V;
end;

{ the stacklevel converter of the clinic: _PyNumber_Index and then
  PyLong_AsSsize_t }
function WarnStackLevel(O: TVmObj): Int64;
var
  R: TRef;
begin
  R := VmCore.Index(O);
  Result := WarnAsSsize(VmCore.Ob(R));
end;

{ already_warned: the version key of the registry, the lookup of the
  key and the setting of it; True when the warning was already
  issued }
function WarnAlreadyWarned(Registry: TVmDict; Key: TVmObj;
  ShouldSet: Boolean): Boolean;
var
  V: TVmObj;
  Ver: TRef;
begin
  V := Registry.GetS('version');
  if (V <> nil) and (V.Typ = VmCore.tyInt) then
  begin
    if TVmInt(V).IsBig then
      raise VmCore.OverflowErr('Python int too large to convert to ' +
        'C long');
    if TVmInt(V).V = WarnFiltersVersion then
    begin
      V := Registry.Get(Key);
      Result := (V <> nil) and VmCore.Truth(V);
      if not Result and ShouldSet then
        Registry.Put(Key, VmCore.TrueO);
      Exit;
    end;
  end;
  { no valid version: clear the registry and start it again }
  Registry.Clear;
  Ver := VmCore.NewInt(WarnFiltersVersion);
  Registry.PutS('version', VmCore.Ob(Ver));
  Result := False;
  if ShouldSet then
    Registry.Put(Key, VmCore.TrueO);
end;

{ update_registry: the alternate key (text, category) or (text,
  category, 0) }
function WarnUpdateRegistry(Registry: TVmDict; Text, Category: TVmObj;
  AddZero: Boolean): Boolean;
var
  A: TRefs;
  K: TRef;
begin
  if AddZero then
  begin
    SetLength(A, 3);
    A[2] := VmCore.NewInt(0);
  end
  else
    SetLength(A, 2);
  A[0] := Text;
  A[1] := Category;
  K := VmCore.NewTuple(A);
  Result := WarnAlreadyWarned(Registry, VmCore.Ob(K), True);
end;

{ get_filter: the action of the first matching filter and the filter
  tuple in Item, or the default action with Item None. All the
  checks of an item run, as in C, even when an earlier one failed }
function WarnGetFilter(Category, Text: TVmObj; Lineno: Int64;
  Module: TVmObj; out Item: TVmObj): TVmObj;
var
  F: TRef;
  Filters: TVmList;
  T: TVmTuple;
  It, Act, Msg, Cat, ModO, LnObj: TVmObj;
  Ln: Int64;
  GM, GD, GS: Boolean;
  I: Integer;
begin
  F := WarnAttr('filters', False);
  if F <> nil then
    WarnFilters := F;
  if (WarnFilters = nil) or
    not (VmCore.Ob(WarnFilters) is TVmList) then
    raise VmCore.ValueErr('_warnings.filters must be a list');
  Filters := TVmList(VmCore.Ob(WarnFilters));
  Item := VmCore.NoneO;
  for I := 0 to Filters.Count - 1 do
  begin
    It := VmCore.Ob(Filters.A[I]);
    if not (It is TVmTuple) or (TVmTuple(It).Count <> 5) then
      raise VmCore.ValueErr(Format('_warnings.filters item %d ' +
        'isn''t a 5-tuple', [I]));
    T := TVmTuple(It);
    Act := T.Item(0);
    Msg := T.Item(1);
    Cat := T.Item(2);
    ModO := T.Item(3);
    LnObj := T.Item(4);
    if not VmCore.IsStr(Act) then
      raise VmCore.TypeErr('action must be a string, not ''' +
        Copy(Act.Typ.Name, 1, 200) + '''');
    GM := WarnMatched(Msg, Text);
    GD := WarnMatched(ModO, Module);
    GS := WarnIsSubclass(Category, Cat);
    Ln := WarnAsSsize(LnObj);
    if GM and GS and GD and ((Ln = 0) or (Lineno = Ln)) then
    begin
      Item := It;
      Exit(Act);
    end;
  end;
  Item := VmCore.NoneO;
  Result := VmCore.Ob(WarnDefaultAct);
end;

{ normalize_module: the module name of a filename, without .py }
function WarnNormalizeModule(FileName: TVmObj): TRef;
var
  S: string;
  R: TRef;
begin
  S := VmCore.SOf(FileName);
  if Length(S) = 0 then
  begin
    R := VmCore.NewStr('<unknown>');
    Exit(R);
  end;
  if (Length(S) >= 3) and (Copy(S, Length(S) - 2, 3) = '.py') then
  begin
    R := VmCore.NewStr(Copy(S, 1, Length(S) - 3));
    Exit(R);
  end;
  Result := FileName;
end;

{ the filename of a frame }
function WarnFrameFile(F: TVmFrame): TVmObj;
begin
  Result := VmCore.Ob(TVmCode(VmCore.Ob(F.Code)).FileName);
end;

{ is_internal_filename: contains importlib and _bootstrap }
function WarnInternalFile(O: TVmObj): Boolean;
var
  S: string;
begin
  if not VmCore.IsStr(O) then
    Exit(False);
  S := VmCore.SOf(O);
  Result := (Pos('importlib', S) > 0) and (Pos('_bootstrap', S) > 0);
end;

{ is_filename_to_skip: PyUnicode_Tailmatch(filename, prefix, 0, -1,
  -1). The end -1 becomes len - 1, so a prefix as long as the whole
  filename does not match; an empty prefix matches every filename }
function WarnSkipFile(O: TVmObj; Skip: TVmTuple): Boolean;
var
  S, P: string;
  I: Integer;
begin
  Result := False;
  if (Skip = nil) or not VmCore.IsStr(O) then
    Exit;
  S := VmCore.SOf(O);
  for I := 0 to Skip.Count - 1 do
    if VmCore.IsStr(Skip.Item(I)) then
    begin
      P := VmCore.SOf(Skip.Item(I));
      if (Length(P) = 0) or
        ((Length(P) <= Length(S) - 1) and
        (Copy(S, 1, Length(P)) = P)) then
        Exit(True);
    end;
end;

{ next_external_frame: the next frame back that is not internal and
  not skipped }
function WarnNextExternal(F: TVmFrame; Skip: TVmTuple): TVmFrame;
begin
  while True do
  begin
    if F.Back = nil then
      Exit(nil);
    F := TVmFrame(VmCore.Ob(F.Back));
    if not WarnInternalFile(WarnFrameFile(F)) and
      not WarnSkipFile(WarnFrameFile(F), Skip) then
      Exit(F);
  end;
end;

{ setup_context: the filename, line, module and registry of the
  frame that stack_level counts to }
procedure WarnSetupContext(StackLevel: Int64; Skip: TVmTuple;
  out FileName: TRef; out Lineno: Int64; out Module: TRef;
  out Registry: TRef);
var
  F: TVmFrame;
  G: TVmDict;
  O: TVmObj;
  R, SysMod: TRef;
  I, K: Int64;
begin
  { the prefixes must be str, checked up front, as C does }
  if Skip <> nil then
    for K := 0 to Skip.Count - 1 do
      if not VmCore.IsStr(Skip.Item(K)) then
        raise VmCore.TypeErr('Found non-str ''' +
          Skip.Item(K).Typ.Name + ''' in skip_file_prefixes.');
  F := VmEval.CurFrame;
  I := StackLevel;
  if (StackLevel <= 0) or (F <> nil) and
    WarnInternalFile(WarnFrameFile(F)) then
  begin
    { plain back frames }
    while (I > 1) and (F <> nil) do
    begin
      Dec(I);
      if F.Back = nil then
        F := nil
      else
        F := TVmFrame(VmCore.Ob(F.Back));
    end;
  end
  else
    while (I > 1) and (F <> nil) do
    begin
      Dec(I);
      F := WarnNextExternal(F, Skip);
    end;
  if F = nil then
  begin
    { the sys dict of the interpreter }
    SysMod := VmCore.DictOf(VmEval.Modules).GetS('sys');
    G := VmCore.InstDict(VmCore.Ob(SysMod));
    FileName := VmCore.NewStr('sys');
    Lineno := 1;
  end
  else
  begin
    G := VmCore.DictOf(F.Globals);
    FileName := TVmCode(VmCore.Ob(F.Code)).FileName;
    Lineno := TVmCode(VmCore.Ob(F.Code)).LineAt(F.LastI);
  end;
  { the registry of the globals }
  O := G.GetS('__warningregistry__');
  if O = nil then
  begin
    R := VmCore.NewDict;
    G.PutS('__warningregistry__', VmCore.Ob(R));
    Registry := R;
  end
  else
    Registry := O;
  { the module of the globals }
  O := G.GetS('__name__');
  if (O <> nil) and ((O = VmCore.NoneO) or VmCore.IsStr(O)) then
    Module := O
  else
    Module := VmCore.NewStr('<string>');
end;

{ write an object to a file, as PyFile_WriteObject with Py_PRINT_RAW }
procedure WarnWriteObj(F: TRef; O: TVmObj);
var
  S: TRef;
begin
  S := VmCore.Str(O);
  VmCore.CallMethod(VmCore.Ob(F), 'write', [VmCore.Ob(S)]);
end;

{ write a string to a file, as PyFile_WriteString }
procedure WarnWriteStr(F: TRef; const S: string);
var
  R: TRef;
begin
  R := VmCore.NewStr(S);
  VmCore.CallMethod(VmCore.Ob(F), 'write', [VmCore.Ob(R)]);
end;

{ _Py_DisplaySourceLine: print the source line of the file,
  indented by 2. When the open fails C searches sys.path with
  _Py_FindSourceFile; this port does not, so no line is shown then }
procedure WarnDisplaySourceLine(F: TRef; FileName: TVmObj;
  Lineno: Int64);
var
  S: string;
  Io, Binary, Fob, Line, Enc: TRef;
  I: Int64;
begin
  if not VmCore.IsStr(FileName) then
    Exit;
  S := VmCore.SOf(FileName);
  { do not attempt to open things like <string> or <stdin> }
  if (Length(S) > 0) and (S[1] = '<') and (S[Length(S)] = '>') then
    Exit;
  Io := VmEval.ImportName('io');
  try
    Enc := VmCore.NewStr('rb');
    Binary := VmCore.CallMethod(VmCore.Ob(Io), 'open',
      [FileName, VmCore.Ob(Enc)]);
  except
    on E: EVmError do
      Exit;
  end;
  { C reads the file descriptor for the encoding and the seek; the
    machine decodes as utf-8, which is the default of C too }
  try
    Fob := VmCore.CallMethod(VmCore.Ob(Binary), 'fileno', []);
  except
    on E: EVmError do
      Exit;
  end;
  try
    Enc := VmCore.NewStr('utf-8');
    Fob := VmCore.CallMethod(VmCore.Ob(Io), 'TextIOWrapper',
      [VmCore.Ob(Binary), VmCore.Ob(Enc)]);
  except
    on E: EVmError do
      Exit;
  end;
  Line := nil;
  for I := 1 to Lineno do
  begin
    try
      Line := VmCore.CallMethod(VmCore.Ob(Fob), 'readline', []);
    except
      on E: EVmError do
        Line := nil;
    end;
    if Line = nil then
      Break;
  end;
  try
    VmCore.CallMethod(VmCore.Ob(Fob), 'close', []);
  except
    on E: EVmError do
      ;
  end;
  if (Line = nil) or not VmCore.IsStr(VmCore.Ob(Line)) then
    Exit;
  { remove the indentation of the line }
  S := VmCore.SOf(VmCore.Ob(Line));
  I := 1;
  while (I <= Length(S)) and (S[I] in [' ', #9, #12]) do
    Inc(I);
  if I > 1 then
    S := Copy(S, I, MaxInt);
  WarnWriteStr(F, '  ');
  WarnWriteStr(F, S);
  WarnWriteStr(F, #10);
end;

{ show_warning: print the warning to sys.stderr himself; C clears
  every error that happens here }
procedure WarnShowWarning(FileName: TVmObj; Lineno: Int64; Text,
  Category, SourceLine: TVmObj);
var
  Name, ErrFile, SysMod: TRef;
begin
  try
    Name := VmCore.GetAttrS(Category, '__name__');
    SysMod := VmCore.DictOf(VmEval.Modules).GetS('sys');
    if SysMod = nil then
      ErrFile := nil
    else
      ErrFile := VmCore.TryAttrS(VmCore.Ob(SysMod), 'stderr');
    if ErrFile = nil then
    begin
      Write(StdErr, 'lost sys.stderr', LineEnding);
      Exit;
    end;
    { print "filename:lineno: category: text" }
    WarnWriteObj(ErrFile, FileName);
    WarnWriteStr(ErrFile, ':' + IntToStr(Lineno) + ': ');
    WarnWriteObj(ErrFile, VmCore.Ob(Name));
    WarnWriteStr(ErrFile, ': ');
    WarnWriteObj(ErrFile, Text);
    WarnWriteStr(ErrFile, #10);
    if SourceLine <> nil then
    begin
      { C computes the stripped line and writes the original }
      WarnWriteObj(ErrFile, SourceLine);
      WarnWriteStr(ErrFile, #10);
    end
    else
      WarnDisplaySourceLine(ErrFile, FileName, Lineno);
  except
    on E: EVmError do
      { PyErr_Clear }
      ;
  end;
end;

{ call_show_warning: through warnings._showwarnmsg when the warnings
  module has it, or show_warning himself }
procedure WarnCallShow(Category, Text, Msg, FileName: TVmObj;
  Lineno: Int64; LinObj: TRef; SourceLine, Source: TVmObj);
var
  ShowFn, Cls, MsgObj: TRef;
  Args: TRefs;
begin
  ShowFn := WarnAttr('_showwarnmsg', Source <> nil);
  if ShowFn = nil then
  begin
    WarnShowWarning(FileName, Lineno, Text, Category, SourceLine);
    Exit;
  end;
  if not VmCore.Callable(VmCore.Ob(ShowFn)) then
    raise VmCore.TypeErr('warnings._showwarnmsg() must be set to a ' +
      'callable');
  Cls := WarnAttr('WarningMessage', False);
  if Cls = nil then
    raise VmCore.ErrOf(VmCore.exRuntimeError,
      'unable to get warnings.WarningMessage');
  { PyObject_CallFunctionObjArgs ends at a NULL source, so the call
    has 6 arguments without a source and 7 with one }
  if Source = nil then
    SetLength(Args, 6)
  else
  begin
    SetLength(Args, 7);
    Args[6] := Source;
  end;
  Args[0] := Msg;
  Args[1] := Category;
  Args[2] := FileName;
  Args[3] := LinObj;
  Args[4] := VmCore.NoneO;
  Args[5] := VmCore.NoneO;
  MsgObj := VmCore.CallRefs(VmCore.Ob(Cls), Args);
  VmCore.Call1(VmCore.Ob(ShowFn), VmCore.Ob(MsgObj));
end;

{ warn_explicit of _warnings.c; nil is the NULL of C }
function WarnExplicitCore(Category, Message, FileName: TVmObj;
  Lineno: Int64; Module, Registry, SourceLine, Source: TVmObj): TRef;
var
  Text, Msg, Key, Item, Action, ModO: TVmObj;
  LinObj, ModRef, MsgRef, KeyRef: TRef;
  A: TRefs;
  Reg: TVmDict;
  RC: Boolean;
begin
  { module None: late in shutdown, ignore the warning }
  if Module = VmCore.NoneO then
    Exit(VmCore.NoneO);
  if (Registry <> nil) and (Registry <> VmCore.NoneO) and
    not (Registry is TVmDict) then
    raise VmCore.TypeErr('''registry'' must be a dict or None');
  { ModRef holds the module name while ModO borrows it; R would be
    released by the message normalization below, which left ModO
    dangling }
  if Module = nil then
    ModRef := WarnNormalizeModule(FileName)
  else
    ModRef := Module;
  ModO := VmCore.Ob(ModRef);
  { normalize the message; MsgRef holds what Msg and Text borrow }
  Msg := Message;
  if VmCore.IsInstance(Message, VmCore.exWarning) then
  begin
    MsgRef := VmCore.Str(Message);
    Text := VmCore.Ob(MsgRef);
    Category := Message.Typ;
  end
  else
  begin
    Text := Message;
    MsgRef := VmCore.Call1(Category, Message);
    Msg := VmCore.Ob(MsgRef);
  end;
  LinObj := VmCore.NewInt(Lineno);
  if Source = VmCore.NoneO then
    Source := nil;
  { the key }
  SetLength(A, 3);
  A[0] := Text;
  A[1] := Category;
  A[2] := LinObj;
  KeyRef := VmCore.NewTuple(A);
  Key := VmCore.Ob(KeyRef);
  if (Registry <> nil) and (Registry <> VmCore.NoneO) then
    if WarnAlreadyWarned(TVmDict(Registry), Key, False) then
      Exit(VmCore.NoneO);
  Action := WarnGetFilter(Category, Text, Lineno, ModO, Item);
  if VmCore.SOf(Action) = 'error' then
  begin
    if not Msg.Typ.IsSub(VmCore.exBaseException) then
      raise VmCore.TypeErr('exceptions must derive from ' +
        'BaseException');
    raise VmCore.ErrExc(Msg);
  end;
  if VmCore.SOf(Action) = 'ignore' then
    Exit(VmCore.NoneO);
  { store in the registry, except when the action is always }
  RC := False;
  if VmCore.SOf(Action) <> 'always' then
  begin
    if (Registry <> nil) and (Registry <> VmCore.NoneO) then
      TVmDict(Registry).Put(Key, VmCore.TrueO);
    if VmCore.SOf(Action) = 'once' then
    begin
      if (Registry = nil) or (Registry = VmCore.NoneO) then
        Reg := TVmDict(VmCore.Ob(WarnOnceReg))
      else
        Reg := TVmDict(Registry);
      RC := WarnUpdateRegistry(Reg, Text, Category, False);
    end
    else if VmCore.SOf(Action) = 'module' then
    begin
      if (Registry <> nil) and (Registry <> VmCore.NoneO) then
        RC := WarnUpdateRegistry(TVmDict(Registry), Text, Category,
          False);
    end
    else if VmCore.SOf(Action) <> 'default' then
      raise VmCore.ErrOf(VmCore.exRuntimeError,
        'Unrecognized action (' + VmCore.ReprS(Action) +
        ') in warnings.filters:' + #10' ' + VmCore.ReprS(Item));
  end;
  if RC then
    Exit(VmCore.NoneO);
  WarnCallShow(Category, Text, Msg, FileName, Lineno, LinObj,
    SourceLine, Source);
  Result := VmCore.NoneO;
end;

{ get_category }
function WarnGetCategory(Message, Category: TVmObj): TVmObj;
var
  OK: Boolean;
begin
  if VmCore.IsInstance(Message, VmCore.exWarning) then
    Exit(Message.Typ);
  if (Category = nil) or (Category = VmCore.NoneO) then
    Category := VmCore.exUserWarning;
  OK := False;
  try
    OK := WarnIsSubclass(Category, VmCore.exWarning);
  except
    on E: EVmError do
      OK := False;
  end;
  if not OK then
    raise VmCore.TypeErr('category must be a Warning subclass, ' +
      'not ''' + Category.Typ.Name + '''');
  Result := Category;
end;

{ do_warn }
function WarnDoWarn(Message, Category: TVmObj; StackLevel: Int64;
  Source: TVmObj; Skip: TVmTuple): TRef;
var
  FileName, Module, Registry: TRef;
  Lineno: Int64;
begin
  WarnSetupContext(StackLevel, Skip, FileName, Lineno, Module,
    Registry);
  Result := WarnExplicitCore(Category, Message, VmCore.Ob(FileName),
    Lineno, VmCore.Ob(Module), VmCore.Ob(Registry), nil, Source);
end;

{ get_source_line: the source line through the loader of the module
  globals }
function WarnSourceLine(ModuleGlobals: TVmObj; Lineno: Int64): TRef;
var
  External, Sub, Loader, Name, GetSource, Source, Lines: TRef;
  O: TVmObj;
  L: TVmList;
begin
  Result := nil;
  { _PyImport_BlessMyLoader. C reads _bootstrap_external from the
    frozen importlib of the interpreter; this port imports the module
    from Lib, and ImportName of a dotted name returns the front
    module, so the attribute is taken from it, as C does }
  External := VmEval.ImportName('importlib._bootstrap_external');
  Sub := VmCore.GetAttrS(VmCore.Ob(External), '_bootstrap_external');
  Loader := VmCore.CallMethod(VmCore.Ob(Sub), '_bless_my_loader',
    [ModuleGlobals]);
  O := VmCore.DictOf(ModuleGlobals).GetS('__name__');
  if O = nil then
    Exit;
  Name := O;
  GetSource := VmCore.TryAttrS(VmCore.Ob(Loader), 'get_source');
  if GetSource = nil then
    Exit;
  Source := VmCore.Call1(VmCore.Ob(GetSource), VmCore.Ob(Name));
  if VmCore.Ob(Source) = VmCore.NoneO then
    Exit;
  { PyUnicode_Splitlines checks the type itself and raises
    "must be str, not x"; the method call below still honours an
    overridden splitlines of a str subclass, which C does not }
  if not VmCore.IsStr(VmCore.Ob(Source)) then
    raise VmCore.TypeErr('must be str, not ' +
      Copy(VmCore.Ob(Source).Typ.Name, 1, 100));
  Lines := VmCore.CallMethod(VmCore.Ob(Source), 'splitlines', []);
  { PyList_GetItem(source_list, lineno - 1), with its IndexError }
  if not (VmCore.Ob(Lines) is TVmList) then
    Exit;
  L := TVmList(VmCore.Ob(Lines));
  if (Lineno - 1 < 0) or (Lineno - 1 >= L.Count) then
    raise VmCore.ErrOf(VmCore.exIndexError, 'list index out of range');
  Result := L.A[Lineno - 1];
end;

{ _warnings.warn }
function WarnM(S: TVmObj; const A: TArgs): TRef;
var
  R: TObjs;
  Msg, Cat, Source, Skip: TVmObj;
  Level: Int64;
begin
  R := UnpackKw('warn', A, ['message', 'category', 'stacklevel',
    'source', 'skip_file_prefixes'], 0, 1, 4);
  Msg := R[0];
  if R[1] = nil then
    Cat := VmCore.NoneO
  else
    Cat := R[1];
  if R[2] = nil then
    Level := 1
  else
    Level := WarnStackLevel(R[2]);
  if R[3] = nil then
    Source := VmCore.NoneO
  else
    Source := R[3];
  Skip := nil;
  if R[4] <> nil then
  begin
    if not (R[4] is TVmTuple) then
      ImpBadArg('warn', 'argument ''skip_file_prefixes''', 'tuple',
        R[4]);
    Skip := R[4];
  end;
  Cat := WarnGetCategory(Msg, Cat);
  if Skip <> nil then
    if TVmTuple(Skip).Count > 0 then
    begin
      if Level < 2 then
        Level := 2;
    end
    else
      Skip := nil;
  Result := WarnDoWarn(Msg, Cat, Level, Source, TVmTuple(Skip));
end;

{ _warnings.warn_explicit }
function WarnExplicitM(S: TVmObj; const A: TArgs): TRef;
var
  R: TObjs;
  Msg, Cat, FileName, ModO, Reg, ModGlobals, Source, Line: TVmObj;
  Lineno: Int64;
  LineRef: TRef;
begin
  R := UnpackKw('warn_explicit', A, ['message', 'category',
    'filename', 'lineno', 'module', 'registry', 'module_globals',
    'source'], 0, 4, 8);
  Msg := R[0];
  Cat := R[1];
  FileName := R[2];
  if not VmCore.IsStr(FileName) then
    ImpBadArg('warn_explicit', 'argument ''filename''', 'str',
      FileName);
  Lineno := AsCInt(R[3]);
  ModO := R[4];
  if R[5] = nil then
    Reg := VmCore.NoneO
  else
    Reg := R[5];
  if R[6] = nil then
    ModGlobals := VmCore.NoneO
  else
    ModGlobals := R[6];
  if R[7] = nil then
    Source := VmCore.NoneO
  else
    Source := R[7];
  Line := nil;
  if ModGlobals <> VmCore.NoneO then
  begin
    if not (ModGlobals is TVmDict) then
      raise VmCore.TypeErr('module_globals must be a dict, not ''' +
        Copy(ModGlobals.Typ.Name, 1, 200) + '''');
    LineRef := WarnSourceLine(ModGlobals, Lineno);
    if LineRef <> nil then
      Line := VmCore.Ob(LineRef);
  end;
  Result := WarnExplicitCore(Cat, Msg, FileName, Lineno, ModO, Reg,
    Line, Source);
end;

{ _warnings._filters_mutated }
function WarnFiltersMutatedM(S: TVmObj; const A: TArgs): TRef;
begin
  Inc(WarnFiltersVersion);
  Result := VmCore.NoneO;
end;

{ create_filter of _warnings.c }
function WarnMakeFilter(const Action: string; Cat: TVmType;
  const ModName: string; HasMod: Boolean): TRef;
var
  A: TRefs;
begin
  SetLength(A, 5);
  A[0] := VmCore.Intern(Action);
  A[1] := VmCore.NoneO;
  A[2] := Cat;
  if HasMod then
    A[3] := VmCore.Intern(ModName)
  else
    A[3] := VmCore.NoneO;
  A[4] := VmCore.NewInt(0);
  Result := VmCore.NewTuple(A);
end;

{ _PyWarnings_InitState: the default filters of a non-debug build }
procedure InitModWarnings;
var
  A: TRefs;
begin
  WarnFiltersVersion := 0;
  WarnDefaultAction := VmCore.NewStr('default');
  WarnOnceRegistry := VmCore.NewDict;
  SetLength(A, 5);
  A[0] := WarnMakeFilter('default', VmCore.exDeprecationWarning,
    '__main__', True);
  A[1] := WarnMakeFilter('ignore', VmCore.exDeprecationWarning,
    '', False);
  A[2] := WarnMakeFilter('ignore',
    VmCore.exPendingDeprecationWarning, '', False);
  A[3] := WarnMakeFilter('ignore', VmCore.exImportWarning, '',
    False);
  A[4] := WarnMakeFilter('ignore', VmCore.exResourceWarning, '',
    False);
  WarnFilters := VmCore.ListOf(A);
end;

{ the module _warnings }
function MakeWarnings: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_warnings');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr(
    '_warnings provides basic warning filtering support.'#10 +
    'It is a helper module to speed up interpreter start-up.')));
  D.PutS('filters', VmCore.Ob(WarnFilters));
  D.PutS('_onceregistry', VmCore.Ob(WarnOnceRegistry));
  D.PutS('_defaultaction', VmCore.Ob(WarnDefaultAction));
  AddModFunc(Mo, 'warn', @WarnM, mkAny, 0, -1,
    'warn($module, /, message, category=None, stacklevel=1, ' +
    'source=None, *,'#10 +
    '     skip_file_prefixes=<unrepresentable>)'#10'--'#10#10 +
    'Issue a warning, or maybe ignore it or raise an exception.' +
    #10#10 +
    '  message'#10'    Text of the warning message.'#10 +
    '  category'#10'    The Warning category subclass. Defaults to ' +
    'UserWarning.'#10 +
    '  stacklevel'#10'    How far up the call stack to make this ' +
    'warning appear. A value of 2 for'#10 +
    '    example attributes the warning to the caller of the code ' +
    'calling warn().'#10 +
    '  source'#10'    If supplied, the destroyed object which ' +
    'emitted a ResourceWarning'#10 +
    '  skip_file_prefixes'#10'    An optional tuple of module ' +
    'filename prefixes indicating frames to skip'#10 +
    '    during stacklevel computations for stack frame ' +
    'attribution.');
  AddModFunc(Mo, 'warn_explicit', @WarnExplicitM, mkAny, 0, -1,
    'warn_explicit($module, /, message, category, filename, lineno,' +
    #10 +
    '              module=<unrepresentable>, registry=None,'#10 +
    '              module_globals=None, source=None)'#10'--'#10#10 +
    'Issue a warning, or maybe ignore it or raise an exception.');
  AddModFunc(Mo, '_filters_mutated', @WarnFiltersMutatedM,
    mkNoArgs, 0, 0,
    '_filters_mutated($module, /)'#10'--'#10#10);
  Result := M;
end;

{ ==== _json: Modules/_json.c ==== }

type
  { PyScannerObject: the context attributes and the memo of keys }
  TVmScanner = class(TVmObj)
  public
    StrictFlag: Boolean;
    ObjectHook, ObjectPairsHook, ParseFloat, ParseInt,
      ParseConstant: TRef;
    Memo: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { PyEncoderObject; FastEncode is 0, or 1 for encode_basestring_ascii
    and 2 for encode_basestring, which C keeps as a function pointer }
  TVmEncoder = class(TVmObj)
  public
    Markers, DefaultFn, Encoder, Indent, KeySeparator,
      ItemSeparator: TRef;
    SortKeys, SkipKeys, AllowNan: Boolean;
    FastEncode: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { the writer of _PyUnicodeWriter: code points, with a capacity }
  TCpWriter = record
    A: TIntArray;
    N, Cap: Integer;
  end;

var
  tyScanner, tyEncoder: TVmType;

procedure TVmScanner.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if ObjectHook <> nil then
    V(VmCore.Ob(ObjectHook));
  if ObjectPairsHook <> nil then
    V(VmCore.Ob(ObjectPairsHook));
  if ParseFloat <> nil then
    V(VmCore.Ob(ParseFloat));
  if ParseInt <> nil then
    V(VmCore.Ob(ParseInt));
  if ParseConstant <> nil then
    V(VmCore.Ob(ParseConstant));
  if Memo <> nil then
    V(VmCore.Ob(Memo));
end;

procedure TVmScanner.ClearRefs;
begin
  inherited ClearRefs;
  ObjectHook := nil;
  ObjectPairsHook := nil;
  ParseFloat := nil;
  ParseInt := nil;
  ParseConstant := nil;
  Memo := nil;
end;

procedure TVmEncoder.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if Markers <> nil then
    V(VmCore.Ob(Markers));
  if DefaultFn <> nil then
    V(VmCore.Ob(DefaultFn));
  if Encoder <> nil then
    V(VmCore.Ob(Encoder));
  if Indent <> nil then
    V(VmCore.Ob(Indent));
  if KeySeparator <> nil then
    V(VmCore.Ob(KeySeparator));
  if ItemSeparator <> nil then
    V(VmCore.Ob(ItemSeparator));
end;

procedure TVmEncoder.ClearRefs;
begin
  inherited ClearRefs;
  Markers := nil;
  DefaultFn := nil;
  Encoder := nil;
  Indent := nil;
  KeySeparator := nil;
  ItemSeparator := nil;
end;

{ ---- the writer ---- }

procedure WInit(var W: TCpWriter);
begin
  W.A := nil;
  W.N := 0;
  W.Cap := 0;
end;

{ makes room for one more code point }
procedure WGrow(var W: TCpWriter);
var
  NewCap: Integer;
begin
  if W.N < W.Cap then
    Exit;
  if W.Cap = 0 then
    NewCap := 64
  else
    NewCap := W.Cap * 2;
  SetLength(W.A, NewCap);
  W.Cap := NewCap;
end;

procedure WChar(var W: TCpWriter; Cp: Integer);
begin
  WGrow(W);
  W.A[W.N] := Cp;
  Inc(W.N);
end;

{ the code points First to Last - 1 of Src }
procedure WRange(var W: TCpWriter; const Src: TIntArray;
  First, Last: Int64);
var
  I: Int64;
begin
  for I := First to Last - 1 do
    WChar(W, Src[I]);
end;

{ the string of the writer; it is finished, as _PyUnicodeWriter_Finish }
function WFinish(var W: TCpWriter): TRef;
begin
  SetLength(W.A, W.N);
  Result := VmCore.NewStr(PyStr.FromCodePoints(W.A));
  W.A := nil;
  W.N := 0;
  W.Cap := 0;
end;

{ the text of the code points First to Last - 1; PyStr.TextOf is
  not exported, so the range is copied here }
function TextOfCps(const Cps: TIntArray; First, Last: Int64): string;
var
  Sub: TIntArray;
  I: Int64;
begin
  if Last <= First then
    Exit('');
  SetLength(Sub, Last - First);
  for I := First to Last - 1 do
    Sub[I - First] := Cps[I];
  Result := PyStr.FromCodePoints(Sub);
end;

{ ---- the escapes ---- }

{ S_CHAR(c) of _json.c }
function JsonSChar(Cp: Integer): Boolean;
begin
  Result := (Cp >= Ord(' ')) and (Cp <= Ord('~')) and
    (Cp <> Ord('\')) and (Cp <> Ord('"'));
end;

{ IS_WHITESPACE(c) of _json.c }
function JsonSpace(Cp: Integer): Boolean;
begin
  Result := (Cp = Ord(' ')) or (Cp = 9) or (Cp = 10) or (Cp = 13);
end;

const
  HexDigits = '0123456789abcdef';

{ ascii_escape_unichar: the escape of one code point, appended }
procedure EscapeUnichar(var W: TCpWriter; Cp: Integer);
var
  V: Integer;
begin
  WChar(W, Ord('\'));
  case Cp of
    Ord('\'), Ord('"'):
      WChar(W, Cp);
    8:
      WChar(W, Ord('b'));
    12:
      WChar(W, Ord('f'));
    10:
      WChar(W, Ord('n'));
    13:
      WChar(W, Ord('r'));
    9:
      WChar(W, Ord('t'));
    else
    begin
      if Cp >= $10000 then
      begin
        { UTF-16 surrogate pair }
        V := ((Cp - $10000) shr 10) + $D800;
        WChar(W, Ord('u'));
        WChar(W, Ord(HexDigits[((V shr 12) and $F) + 1]));
        WChar(W, Ord(HexDigits[((V shr 8) and $F) + 1]));
        WChar(W, Ord(HexDigits[((V shr 4) and $F) + 1]));
        WChar(W, Ord(HexDigits[(V and $F) + 1]));
        Cp := (Cp and $3FF) + $DC00;
        WChar(W, Ord('\'));
      end;
      WChar(W, Ord('u'));
      WChar(W, Ord(HexDigits[((Cp shr 12) and $F) + 1]));
      WChar(W, Ord(HexDigits[((Cp shr 8) and $F) + 1]));
      WChar(W, Ord(HexDigits[((Cp shr 4) and $F) + 1]));
      WChar(W, Ord(HexDigits[(Cp and $F) + 1]));
    end;
  end;
end;

{ ascii_escape_unicode: an ASCII-only escaped string, in quotes }
function AsciiEscapeUnicode(Str: TVmStr): TRef;
var
  Cps: TIntArray;
  W: TCpWriter;
  I, N: Integer;
  Cp: Integer;
begin
  Cps := Str.Cps;
  N := Length(Cps);
  WInit(W);
  WChar(W, Ord('"'));
  for I := 0 to N - 1 do
  begin
    Cp := Cps[I];
    if JsonSChar(Cp) then
      WChar(W, Cp)
    else
      EscapeUnichar(W, Cp);
  end;
  WChar(W, Ord('"'));
  Result := WFinish(W);
end;

{ escape_unicode: an escaped string, in quotes; only the control
  characters and the quotes and backslashes are escaped }
function EscapeUnicode(Str: TVmStr): TRef;
var
  Cps: TIntArray;
  W: TCpWriter;
  I, N: Integer;
  Cp: Integer;
begin
  Cps := Str.Cps;
  N := Length(Cps);
  WInit(W);
  WChar(W, Ord('"'));
  for I := 0 to N - 1 do
  begin
    Cp := Cps[I];
    case Cp of
      Ord('\'), Ord('"'):
      begin
        WChar(W, Ord('\'));
        WChar(W, Cp);
      end;
      8:
      begin
        WChar(W, Ord('\'));
        WChar(W, Ord('b'));
      end;
      12:
      begin
        WChar(W, Ord('\'));
        WChar(W, Ord('f'));
      end;
      10:
      begin
        WChar(W, Ord('\'));
        WChar(W, Ord('n'));
      end;
      13:
      begin
        WChar(W, Ord('\'));
        WChar(W, Ord('r'));
      end;
      9:
      begin
        WChar(W, Ord('\'));
        WChar(W, Ord('t'));
      end;
      else
      begin
        if Cp <= $1F then
        begin
          WChar(W, Ord('\'));
          WChar(W, Ord('u'));
          WChar(W, Ord('0'));
          WChar(W, Ord('0'));
          WChar(W, Ord(HexDigits[((Cp shr 4) and $F) + 1]));
          WChar(W, Ord(HexDigits[(Cp and $F) + 1]));
        end
        else
          WChar(W, Cp);
      end;
    end;
  end;
  WChar(W, Ord('"'));
  Result := WFinish(W);
end;

{ ---- the errors ---- }

{ raise_errmsg: JSONDecodeError(msg, doc, pos) of json.decoder, which
  the import of the dotted name puts in sys.modules; the front module
  that ImportName gives back carries the attribute, as json/__init__
  re-exports it, and C reads it from there all the same }
procedure JsonRaiseErr(const Msg: string; Doc: TVmObj; Pos: Int64);
var
  Md, Cls: TRef;
  Exc: TRef;
begin
  Md := VmEval.ImportName('json.decoder');
  Cls := VmCore.GetAttrS(VmCore.Ob(Md), 'JSONDecodeError');
  Exc := VmCore.Call3(VmCore.Ob(Cls), VmCore.Ob(VmCore.NewStr(Msg)),
    Doc, VmCore.Ob(VmCore.NewInt(Pos)));
  raise VmCore.ErrExc(VmCore.Ob(Exc));
end;

{ raise_stop_iteration: StopIteration with the index as its value }
procedure JsonStopIter(Idx: Int64);
begin
  raise VmCore.ErrVal(VmCore.exStopIteration,
    VmCore.Ob(VmCore.NewInt(Idx)));
end;

{ ---- scanstring_unicode ---- }

{ the hex value of a digit, or -1 }
function HexVal(Cp: Integer): Integer;
begin
  case Cp of
    Ord('0')..Ord('9'):
      Result := Cp - Ord('0');
    Ord('a')..Ord('f'):
      Result := Cp - Ord('a') + 10;
    Ord('A')..Ord('F'):
      Result := Cp - Ord('A') + 10;
    else
      Result := -1;
  end;
end;

{ scanstring_unicode: the JSON string that starts after the quote at
  End - 1; NextEnd becomes the index after the end quote. Raises the
  errors of C, so NextEnd is only good when it returns. }
function ScanStringUnicode(Str: TVmStr; End_: Int64; Strict: Boolean;
  out NextEnd: Int64): TRef;
var
  Cps: TIntArray;
  W: TCpWriter;
  Len, Begin_, Next: Int64;
  C, D, C2, H: Integer;
  Has: Boolean;
begin
  Cps := Str.Cps;
  Len := Length(Cps);
  Begin_ := End_ - 1;
  if (End_ < 0) or (Len < End_) then
    raise VmCore.ValueErr('end is out of bounds');
  WInit(W);
  Has := False;
  while True do
  begin
    { find the end of the string or the next escape }
    D := 0;
    Next := End_;
    while Next < Len do
    begin
      D := Cps[Next];
      if (D = Ord('"')) or (D = Ord('\')) then
        Break;
      if (D <= $1F) and Strict then
        JsonRaiseErr('Invalid control character at', Str, Next);
      Inc(Next);
    end;
    C := D;
    if C = Ord('"') then
    begin
      { fast path: no escape was seen }
      if not Has then
      begin
        NextEnd := Next + 1;
        Exit(VmCore.NewStr(TextOfCps(Cps, End_, Next)));
      end;
    end
    else if C <> Ord('\') then
      JsonRaiseErr('Unterminated string starting at', Str, Begin_);
    { pick up this chunk if it is not zero length }
    if Next <> End_ then
    begin
      WRange(W, Cps, End_, Next);
      Has := True;
    end;
    Inc(Next);
    if C = Ord('"') then
    begin
      End_ := Next;
      Break;
    end;
    if Next = Len then
      JsonRaiseErr('Unterminated string starting at', Str, Begin_);
    C := Cps[Next];
    if C <> Ord('u') then
    begin
      { non-unicode backslash escapes }
      End_ := Next + 1;
      case C of
        Ord('"'), Ord('\'), Ord('/'):
          ;
        Ord('b'):
          C := 8;
        Ord('f'):
          C := 12;
        Ord('n'):
          C := 10;
        Ord('r'):
          C := 13;
        Ord('t'):
          C := 9;
        else
          C := 0;
      end;
      if C = 0 then
        JsonRaiseErr('Invalid \escape', Str, End_ - 2);
    end
    else
    begin
      C := 0;
      Inc(Next);
      End_ := Next + 4;
      if End_ >= Len then
        JsonRaiseErr('Invalid \uXXXX escape', Str, Next - 1);
      { decode 4 hex digits }
      while Next < End_ do
      begin
        H := HexVal(Cps[Next]);
        if H < 0 then
          JsonRaiseErr('Invalid \uXXXX escape', Str, End_ - 5);
        C := (C shl 4) or H;
        Inc(Next);
      end;
      { surrogate pair }
      if (C >= $D800) and (C <= $DBFF) and (End_ + 6 < Len) then
      begin
        if Cps[Next] = Ord('\') then
        begin
          Inc(Next);
          if Cps[Next] = Ord('u') then
          begin
            Inc(Next);
            C2 := 0;
            End_ := End_ + 6;
            while Next < End_ do
            begin
              H := HexVal(Cps[Next]);
              if H < 0 then
                JsonRaiseErr('Invalid \uXXXX escape', Str, End_ - 5);
              C2 := (C2 shl 4) or H;
              Inc(Next);
            end;
            if (C2 >= $DC00) and (C2 <= $DFFF) then
              C := $10000 + ((C - $D800) shl 10) + (C2 - $DC00)
            else
              End_ := End_ - 6;
          end;
        end;
      end;
    end;
    WChar(W, C);
    Has := True;
  end;
  NextEnd := End_;
  Result := WFinish(W);
end;

{ ---- the scanner ---- }

{ PyDict_SetDefault(memo, key, key): the value that is there for an
  equal key, else the key itself, which is put in }
function MemoDefault(D: TVmDict; K: TVmObj): TVmObj;
var
  V: TVmObj;
begin
  V := D.Get(K);
  if V <> nil then
    Exit(V);
  D.Put(K, K);
  Result := K;
end;

{ scan_once_unicode, forward }
function ScanOnce(S: TVmScanner; Str: TVmStr; Idx: Int64;
  out NextIdx: Int64): TRef; forward;

{ _parse_object_unicode }
function ScanObject(S: TVmScanner; Str: TVmStr; Idx: Int64;
  out NextIdx: Int64): TRef;
var
  Cps: TIntArray;
  EndIdx: Int64;
  Rval, Key, Val, Item: TRef;
  HasPairs: Boolean;
  D: TVmDict;
  L: TVmList;
begin
  Cps := Str.Cps;
  EndIdx := Length(Cps) - 1;
  HasPairs := VmCore.Ob(S.ObjectPairsHook) <> VmCore.NoneO;
  if HasPairs then
    Rval := VmCore.NewList
  else
    Rval := VmCore.NewDict;
  D := nil;
  L := nil;
  if HasPairs then
    L := VmCore.ListOfRef(Rval)
  else
    D := VmCore.DictOf(Rval);
  { skip whitespace after the opening brace }
  while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
    Inc(Idx);
  { only loop if the object is non-empty }
  if (Idx > EndIdx) or (Cps[Idx] <> Ord('}')) then
  begin
    while True do
    begin
      { read key }
      if (Idx > EndIdx) or (Cps[Idx] <> Ord('"')) then
        JsonRaiseErr('Expecting property name enclosed in double ' +
          'quotes', Str, Idx);
      Key := ScanStringUnicode(Str, Idx + 1, S.StrictFlag, NextIdx);
      Key := MemoDefault(VmCore.DictOf(S.Memo), VmCore.Ob(Key));
      Idx := NextIdx;
      { skip whitespace between key and : delimiter, read :, skip
        whitespace }
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
      if (Idx > EndIdx) or (Cps[Idx] <> Ord(':')) then
        JsonRaiseErr('Expecting '':'' delimiter', Str, Idx);
      Inc(Idx);
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
      { read any JSON term }
      Val := ScanOnce(S, Str, Idx, NextIdx);
      if HasPairs then
      begin
        Item := VmCore.Tuple2(VmCore.Ob(Key), VmCore.Ob(Val));
        L.Append(VmCore.Ob(Item));
      end
      else
        D.Put(VmCore.Ob(Key), VmCore.Ob(Val));
      Idx := NextIdx;
      { skip whitespace before the closing brace or comma }
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
      { bail if the object is closed or we did not get the , delimiter }
      if (Idx <= EndIdx) and (Cps[Idx] = Ord('}')) then
        Break;
      if (Idx > EndIdx) or (Cps[Idx] <> Ord(',')) then
        JsonRaiseErr('Expecting '','' delimiter', Str, Idx);
      Inc(Idx);
      { skip whitespace after , delimiter }
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
    end;
  end;
  NextIdx := Idx + 1;
  if HasPairs then
    Exit(VmCore.Call1(VmCore.Ob(S.ObjectPairsHook), VmCore.Ob(Rval)));
  { if object_hook is not None: rval = object_hook(rval) }
  if VmCore.Ob(S.ObjectHook) <> VmCore.NoneO then
    Exit(VmCore.Call1(VmCore.Ob(S.ObjectHook), VmCore.Ob(Rval)));
  Result := Rval;
end;

{ _parse_array_unicode }
function ScanArray(S: TVmScanner; Str: TVmStr; Idx: Int64;
  out NextIdx: Int64): TRef;
var
  Cps: TIntArray;
  EndIdx: Int64;
  Rval, Val: TRef;
  L: TVmList;
begin
  Cps := Str.Cps;
  EndIdx := Length(Cps) - 1;
  Rval := VmCore.NewList;
  L := VmCore.ListOfRef(Rval);
  { skip whitespace after the opening bracket }
  while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
    Inc(Idx);
  { only loop if the array is non-empty }
  if (Idx > EndIdx) or (Cps[Idx] <> Ord(']')) then
  begin
    while True do
    begin
      { read any JSON term }
      Val := ScanOnce(S, Str, Idx, NextIdx);
      L.Append(VmCore.Ob(Val));
      Idx := NextIdx;
      { skip whitespace between term and , }
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
      { bail if the array is closed or we did not get the , delimiter }
      if (Idx <= EndIdx) and (Cps[Idx] = Ord(']')) then
        Break;
      if (Idx > EndIdx) or (Cps[Idx] <> Ord(',')) then
        JsonRaiseErr('Expecting '','' delimiter', Str, Idx);
      Inc(Idx);
      { skip whitespace after , }
      while (Idx <= EndIdx) and JsonSpace(Cps[Idx]) do
        Inc(Idx);
    end;
  end;
  { verify that idx < end_idx, READ(idx) should be ']' }
  if (Idx > EndIdx) or (Cps[Idx] <> Ord(']')) then
    JsonRaiseErr('Expecting value', Str, EndIdx);
  NextIdx := Idx + 1;
  Result := Rval;
end;

{ _parse_constant: parse_constant(constant), and the index moves by
  the length of the constant }
function ScanConstant(S: TVmScanner; const Constant: string; Idx: Int64;
  out NextIdx: Int64): TRef;
var
  CStr: TVmStr;
begin
  CStr := VmCore.Intern(Constant);
  Result := VmCore.Call1(VmCore.Ob(S.ParseConstant), CStr);
  NextIdx := Idx + Length(Constant);
end;

{ _match_number_unicode }
function ScanNumber(S: TVmScanner; Str: TVmStr; Start: Int64;
  out NextIdx: Int64): TRef;
var
  Cps: TIntArray;
  EndIdx, Idx, EStart: Int64;
  IsFloat: Boolean;
  Custom: TVmObj;
  NumStr: string;
begin
  Cps := Str.Cps;
  EndIdx := Length(Cps) - 1;
  Idx := Start;
  IsFloat := False;
  { read a sign if it is there, make sure it is not the end }
  if Cps[Idx] = Ord('-') then
  begin
    Inc(Idx);
    if Idx > EndIdx then
      JsonStopIter(Start);
  end;
  { read as many integer digits as there are, unless it starts with 0 }
  if (Cps[Idx] >= Ord('1')) and (Cps[Idx] <= Ord('9')) then
  begin
    Inc(Idx);
    while (Idx <= EndIdx) and (Cps[Idx] >= Ord('0')) and
      (Cps[Idx] <= Ord('9')) do
      Inc(Idx);
  end
  { if it starts with 0 we only expect one integer digit }
  else if Cps[Idx] = Ord('0') then
    Inc(Idx)
  { no integer digits, error }
  else
    JsonStopIter(Start);
  { if the next char is '.' followed by a digit then read all float
    digits }
  if (Idx < EndIdx) and (Cps[Idx] = Ord('.')) and
    (Cps[Idx + 1] >= Ord('0')) and (Cps[Idx + 1] <= Ord('9')) then
  begin
    IsFloat := True;
    Inc(Idx, 2);
    while (Idx <= EndIdx) and (Cps[Idx] >= Ord('0')) and
      (Cps[Idx] <= Ord('9')) do
      Inc(Idx);
  end;
  { if the next char is 'e' or 'E' then maybe read the exponent (or
    backtrack) }
  if (Idx < EndIdx) and ((Cps[Idx] = Ord('e')) or
    (Cps[Idx] = Ord('E'))) then
  begin
    EStart := Idx;
    Inc(Idx);
    { read an exponent sign if present }
    if (Idx < EndIdx) and ((Cps[Idx] = Ord('-')) or
      (Cps[Idx] = Ord('+'))) then
      Inc(Idx);
    { read all digits }
    while (Idx <= EndIdx) and (Cps[Idx] >= Ord('0')) and
      (Cps[Idx] <= Ord('9')) do
      Inc(Idx);
    { if we got a digit, then parse as float; if not, backtrack }
    if (Cps[Idx - 1] >= Ord('0')) and (Cps[Idx - 1] <= Ord('9')) then
      IsFloat := True
    else
      Idx := EStart;
  end;
  if IsFloat and (Pointer(VmCore.Ob(S.ParseFloat)) <>
    Pointer(VmCore.tyFloat)) then
    Custom := VmCore.Ob(S.ParseFloat)
  else if (not IsFloat) and (Pointer(VmCore.Ob(S.ParseInt)) <>
    Pointer(VmCore.tyInt)) then
    Custom := VmCore.Ob(S.ParseInt)
  else
    Custom := nil;
  { the section we determined to be a number; its characters are
    ASCII, so the text of the code points is the C string }
  NumStr := TextOfCps(Cps, Start, Idx);
  if Custom <> nil then
    Result := VmCore.Call1(Custom, VmCore.Ob(VmCore.NewStr(NumStr)))
  else if IsFloat then
    Result := VmNum.FloatFromText(NumStr)
  else
    Result := VmNum.IntFromText(NumStr, 10);
  NextIdx := Idx;
end;

{ scan_once_unicode }
function ScanOnce(S: TVmScanner; Str: TVmStr; Idx: Int64;
  out NextIdx: Int64): TRef;
var
  Cps: TIntArray;
  Len: Int64;
begin
  Cps := Str.Cps;
  Len := Length(Cps);
  if Idx < 0 then
    raise VmCore.ValueErr('idx cannot be negative');
  if Idx >= Len then
    JsonStopIter(Idx);
  case Cps[Idx] of
    Ord('"'):
      { string }
      Result := ScanStringUnicode(Str, Idx + 1, S.StrictFlag, NextIdx);
    Ord('{'):
      begin
        { object }
        VmCore.EnterCall(' while decoding a JSON object from a ' +
          'unicode string');
        try
          Result := ScanObject(S, Str, Idx + 1, NextIdx);
        finally
          VmCore.LeaveCall;
        end;
      end;
    Ord('['):
      begin
        { array }
        VmCore.EnterCall(' while decoding a JSON array from a ' +
          'unicode string');
        try
          Result := ScanArray(S, Str, Idx + 1, NextIdx);
        finally
          VmCore.LeaveCall;
        end;
      end;
    Ord('n'):
      begin
        { null }
        if (Idx + 3 < Len) and (Cps[Idx + 1] = Ord('u')) and
          (Cps[Idx + 2] = Ord('l')) and (Cps[Idx + 3] = Ord('l')) then
        begin
          NextIdx := Idx + 4;
          Exit(VmCore.None);
        end;
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    Ord('t'):
      begin
        { true }
        if (Idx + 3 < Len) and (Cps[Idx + 1] = Ord('r')) and
          (Cps[Idx + 2] = Ord('u')) and (Cps[Idx + 3] = Ord('e')) then
        begin
          NextIdx := Idx + 4;
          Exit(VmCore.NewBool(True));
        end;
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    Ord('f'):
      begin
        { false }
        if (Idx + 4 < Len) and (Cps[Idx + 1] = Ord('a')) and
          (Cps[Idx + 2] = Ord('l')) and (Cps[Idx + 3] = Ord('s')) and
          (Cps[Idx + 4] = Ord('e')) then
        begin
          NextIdx := Idx + 5;
          Exit(VmCore.NewBool(False));
        end;
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    Ord('N'):
      begin
        { NaN }
        if (Idx + 2 < Len) and (Cps[Idx + 1] = Ord('a')) and
          (Cps[Idx + 2] = Ord('N')) then
          Exit(ScanConstant(S, 'NaN', Idx, NextIdx));
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    Ord('I'):
      begin
        { Infinity }
        if (Idx + 7 < Len) and (Cps[Idx + 1] = Ord('n')) and
          (Cps[Idx + 2] = Ord('f')) and (Cps[Idx + 3] = Ord('i')) and
          (Cps[Idx + 4] = Ord('n')) and (Cps[Idx + 5] = Ord('i')) and
          (Cps[Idx + 6] = Ord('t')) and (Cps[Idx + 7] = Ord('y')) then
          Exit(ScanConstant(S, 'Infinity', Idx, NextIdx));
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    Ord('-'):
      begin
        { -Infinity }
        if (Idx + 8 < Len) and (Cps[Idx + 1] = Ord('I')) and
          (Cps[Idx + 2] = Ord('n')) and (Cps[Idx + 3] = Ord('f')) and
          (Cps[Idx + 4] = Ord('i')) and (Cps[Idx + 5] = Ord('n')) and
          (Cps[Idx + 6] = Ord('i')) and (Cps[Idx + 7] = Ord('t')) and
          (Cps[Idx + 8] = Ord('y')) then
          Exit(ScanConstant(S, '-Infinity', Idx, NextIdx));
        Result := ScanNumber(S, Str, Idx, NextIdx);
      end;
    else
      { didn't find a string, object, array, or named constant: look
        for a number }
      Result := ScanNumber(S, Str, Idx, NextIdx);
  end;
end;

{ ---- the arguments of the clinic-free wrappers ---- }

type
  TBoolArray = array of Boolean;

{ the type name of converterr: None for Py_None, else tp_name }
function ConvTypeName(O: TVmObj): string;
begin
  if O = VmCore.NoneO then
    Result := 'None'
  else
    Result := O.Typ.Name;
end;

{ vgetargskeywords for the formats of _json.c: one converter character
  per name, no '|' and no '$', so every argument is required and none
  is positional-only. O keeps the object, n converts it with
  _PyNumber_Index and PyLong_AsSsize_t, p with PyObject_IsTrue, and U
  must be a str. The errors are those of getargs.c, in its order. }
procedure ParseJsonArgs(const Fname, Fmt: string; const A: TArgs;
  const Names: array of string; out Objs: TObjs; out Ints: TInt64Array;
  out Bools: TBoolArray);
var
  I, J, NArgs, NKw, Consumed: Integer;
  O: TVmObj;
  K: string;
  Found: Boolean;
begin
  NArgs := A.N;
  NKw := A.NKw;
  SetLength(Objs, Length(Names));
  SetLength(Ints, Length(Names));
  SetLength(Bools, Length(Names));
  if NArgs + NKw > Length(Names) then
  begin
    K := '';
    if NArgs = 0 then
      K := 'keyword ';
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fname, Length(Names), K,
      VmCore.Plural(Length(Names)), NArgs + NKw]));
  end;
  Consumed := 0;
  for I := 0 to High(Names) do
  begin
    if I < NArgs then
      O := A.Arg(I)
    else
    begin
      O := A.KwArg(Names[I]);
      if O <> nil then
        Inc(Consumed);
    end;
    if O = nil then
      raise VmCore.TypeErr(Format('%s() missing required argument ' +
        '''%s'' (pos %d)', [Fname, Names[I], I + 1]));
    case Fmt[I + 1] of
      'O':
        Objs[I] := O;
      'n':
        Ints[I] := AsSsizeClinic(O);
      'p':
        Bools[I] := VmCore.Truth(O);
      'U':
        begin
          if not VmCore.IsStr(O) then
            raise VmCore.TypeErr(Format('%s() argument %d must be ' +
              'str, not %s', [Fname, I + 1, ConvTypeName(O)]));
          Objs[I] := O;
        end;
    end;
  end;
  if NKw - Consumed > 0 then
  begin
    { no argument given by name and position }
    for I := 0 to NArgs - 1 do
      if A.KwArg(Names[I]) <> nil then
        raise VmCore.TypeErr(Format('argument for %s() given by name ' +
          '(''%s'') and position (%d)', [Fname, Names[I], I + 1]));
    { no extraneous keyword arguments }
    for J := 0 to NKw - 1 do
    begin
      K := TVmStr(A.Kw.Item(J)).S;
      Found := False;
      for I := 0 to High(Names) do
        if Names[I] = K then
        begin
          Found := True;
          Break;
        end;
      if not Found then
        raise VmCore.TypeErr('''' + K + ''' is an invalid keyword ' +
          'argument for ' + Fname + '()');
    end;
  end;
end;

{ the count error of vgetargs1 for scanstring: "On|p" }
procedure ScanstringCountErr(NArgs: Integer);
var
  Which: string;
  N: Integer;
begin
  if NArgs < 2 then
  begin
    Which := 'at least';
    N := 2;
  end
  else
  begin
    Which := 'at most';
    N := 3;
  end;
  raise VmCore.TypeErr(Format('scanstring() takes %s %d argument%s ' +
    '(%d given)', [Which, N, VmCore.Plural(N), NArgs]));
end;

{ ---- the module functions ---- }

{ py_encode_basestring_ascii, METH_O }
function JsonEncodeBasestringAsciiM(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if VmCore.IsStr(O) then
    Exit(AsciiEscapeUnicode(TVmStr(O)));
  raise VmCore.TypeErr('first argument must be a string, not ' +
    O.Typ.Name);
end;

{ py_encode_basestring, METH_O }
function JsonEncodeBasestringM(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
begin
  O := A.Arg(0);
  if VmCore.IsStr(O) then
    Exit(EscapeUnicode(TVmStr(O)));
  raise VmCore.TypeErr('first argument must be a string, not ' +
    O.Typ.Name);
end;

{ py_scanstring, METH_VARARGS with "On|p:scanstring" }
function JsonScanstringM(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmObj;
  End_, NextEnd: Int64;
  Strict: Boolean;
  R: TRef;
begin
  { METH_VARARGS without METH_KEYWORDS }
  if A.NKw > 0 then
    raise VmCore.TypeErr('scanstring() takes no keyword arguments');
  if (A.N < 2) or (A.N > 3) then
    ScanstringCountErr(A.N);
  O := A.Arg(0);
  End_ := AsSsizeClinic(A.Arg(1));
  Strict := True;
  if A.N >= 3 then
    Strict := VmCore.Truth(A.Arg(2));
  if not VmCore.IsStr(O) then
    raise VmCore.TypeErr('first argument must be a string, not ' +
      O.Typ.Name);
  R := ScanStringUnicode(TVmStr(O), End_, Strict, NextEnd);
  Result := VmCore.Tuple2(VmCore.Ob(R),
    VmCore.Ob(VmCore.NewInt(NextEnd)));
end;

{ ---- the Scanner type ---- }

{ scanner_call, with "On:scan_once" and the kwlist string, idx }
function ScannerCallM(S: TVmObj; const A: TArgs): TRef;
var
  Sc: TVmScanner;
  Objs: TObjs;
  Ints: TInt64Array;
  Bools: TBoolArray;
  NextIdx: Int64;
  Rval: TRef;
begin
  Sc := TVmScanner(S);
  ParseJsonArgs('scan_once', 'On', A, ['string', 'idx'], Objs, Ints,
    Bools);
  if not VmCore.IsStr(Objs[0]) then
    raise VmCore.TypeErr('first argument must be a string, not ' +
      Objs[0].Typ.Name);
  { PyDict_Clear(self->memo) runs whether the scan fails or not, but
    not for the type error above }
  try
    Rval := ScanOnce(Sc, TVmStr(Objs[0]), Ints[1], NextIdx);
  finally
    VmCore.DictOf(Sc.Memo).Clear;
  end;
  Result := VmCore.Tuple2(VmCore.Ob(Rval),
    VmCore.Ob(VmCore.NewInt(NextIdx)));
end;

{ scanner_new, with "O:make_scanner" and the kwlist context }
function ScannerNew(T: TVmType; const A: TArgs): TRef;
var
  Sc: TVmScanner;
  Objs: TObjs;
  Ints: TInt64Array;
  Bools: TBoolArray;
  R: TRef;
begin
  ParseJsonArgs('make_scanner', 'O', A, ['context'], Objs, Ints,
    Bools);
  Sc := TVmScanner.Create(T);
  Result := Sc;
  Sc.Track;
  Sc.Memo := VmCore.NewDict;
  { all of these fail gracefully, as the C comment says }
  R := VmCore.GetAttrS(Objs[0], 'strict');
  Sc.StrictFlag := VmCore.Truth(VmCore.Ob(R));
  Sc.ObjectHook := VmCore.GetAttrS(Objs[0], 'object_hook');
  Sc.ObjectPairsHook := VmCore.GetAttrS(Objs[0], 'object_pairs_hook');
  Sc.ParseFloat := VmCore.GetAttrS(Objs[0], 'parse_float');
  Sc.ParseInt := VmCore.GetAttrS(Objs[0], 'parse_int');
  Sc.ParseConstant := VmCore.GetAttrS(Objs[0], 'parse_constant');
end;

{ the read-only members of the scanner }
function ScannerGetStrict(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmScanner(S).StrictFlag);
end;

function ScannerGetObjectHook(S: TVmObj): TRef;
begin
  Result := TVmScanner(S).ObjectHook;
end;

function ScannerGetObjectPairsHook(S: TVmObj): TRef;
begin
  Result := TVmScanner(S).ObjectPairsHook;
end;

function ScannerGetParseFloat(S: TVmObj): TRef;
begin
  Result := TVmScanner(S).ParseFloat;
end;

function ScannerGetParseInt(S: TVmObj): TRef;
begin
  Result := TVmScanner(S).ParseInt;
end;

function ScannerGetParseConstant(S: TVmObj): TRef;
begin
  Result := TVmScanner(S).ParseConstant;
end;

{ ---- the Encoder type ---- }

{ the writer of the encoder: the finished pieces, joined once at the
  end, which is what _PyUnicodeWriter does with its buffer }
type
  TPieceWriter = record
    Pieces: array of string;
    N, Cap: Integer;
    Total: Int64;
  end;

procedure PWInit(var W: TPieceWriter);
begin
  W.Pieces := nil;
  W.N := 0;
  W.Cap := 0;
  W.Total := 0;
end;

procedure PWAdd(var W: TPieceWriter; const S: string);
var
  NewCap: Integer;
begin
  if S = '' then
    Exit;
  if W.N >= W.Cap then
  begin
    if W.Cap = 0 then
      NewCap := 16
    else
      NewCap := W.Cap * 2;
    SetLength(W.Pieces, NewCap);
    W.Cap := NewCap;
  end;
  W.Pieces[W.N] := S;
  Inc(W.N);
  W.Total := W.Total + Length(S);
end;

{ _PyUnicodeWriter_Finish: the whole text as one string }
function PWFinish(var W: TPieceWriter): string;
var
  I, P: Integer;
begin
  SetLength(Result, W.Total);
  P := 1;
  for I := 0 to W.N - 1 do
  begin
    if Length(W.Pieces[I]) > 0 then
      Move(W.Pieces[I][1], Result[P], Length(W.Pieces[I]));
    P := P + Length(W.Pieces[I]);
  end;
  W.Pieces := nil;
  W.N := 0;
  W.Cap := 0;
  W.Total := 0;
end;

{ the markers dict of the encoder }
function MarkerHas(Markers: TVmObj; Ident: TVmObj): Boolean;
begin
  Result := TVmDict(Markers).Get(Ident) <> nil;
end;

procedure MarkerPut(Markers: TVmObj; Ident, Obj: TVmObj);
begin
  TVmDict(Markers).Put(Ident, Obj);
end;

procedure MarkerDel(Markers: TVmObj; Ident: TVmObj);
begin
  if not TVmDict(Markers).Del(Ident) then
    raise VmCore.KeyErr(Ident);
end;

{ encoder_encode_float }
function EncodeFloat(E: TVmEncoder; Obj: TVmObj): TRef;
var
  V: Double;
  Fn: CodePointer;
begin
  V := TVmFloat(Obj).V;
  if not MathX.IsFinite(V) then
  begin
    if not E.AllowNan then
      raise VmCore.ValueErr('Out of range float values are not JSON ' +
        'compliant: ' + VmCore.ReprS(Obj));
    if V > 0.0 then
      Exit(VmCore.NewStr('Infinity'))
    else if V < 0.0 then
      Exit(VmCore.NewStr('-Infinity'))
    else
      Exit(VmCore.NewStr('NaN'));
  end;
  { PyFloat_Type.tp_repr(obj), not the repr of the object }
  Fn := VmCore.tyFloat.S[sRepr];
  Result := TUnaryFn(Fn)(Obj);
end;

{ encoder_encode_string }
function EncodeString(E: TVmEncoder; Obj: TVmObj): TRef;
var
  Enc: TRef;
begin
  if E.FastEncode = 1 then
    Exit(AsciiEscapeUnicode(TVmStr(Obj)));
  if E.FastEncode = 2 then
    Exit(EscapeUnicode(TVmStr(Obj)));
  Enc := VmCore.Call1(VmCore.Ob(E.Encoder), Obj);
  if not VmCore.IsStr(VmCore.Ob(Enc)) then
    raise VmCore.TypeErr('encoder() must return a string, not ' +
      VmCore.Ob(Enc).Typ.Name);
  Result := Enc;
end;

{ _encoded_const }
function EncodedConst(Obj: TVmObj): TRef;
begin
  if Obj = VmCore.NoneO then
    Exit(VmCore.NewStr('null'))
  else if Obj = VmCore.TrueO then
    Exit(VmCore.NewStr('true'))
  else if Obj = VmCore.FalseO then
    Exit(VmCore.NewStr('false'))
  else
    raise VmCore.ValueErr('not a const');
end;

{ encoder_listencode_obj, forward }
procedure EncodeObj(E: TVmEncoder; var W: TPieceWriter; Obj: TVmObj;
  IndentLevel: Int64); forward;

{ encoder_encode_key_value }
procedure EncodeKeyValue(E: TVmEncoder; var W: TPieceWriter;
  var First: Boolean; Key, Value: TVmObj; IndentLevel: Int64);
var
  KeyStr, Enc: TRef;
  Fn: CodePointer;
begin
  if VmCore.IsStr(Key) then
    KeyStr := Key
  else if VmCore.IsFloat(Key) then
    KeyStr := EncodeFloat(E, Key)
  else if (Key = VmCore.TrueO) or (Key = VmCore.FalseO) or
    (Key = VmCore.NoneO) then
    { this must come before the int check, because True and False are
      also 1 and 0 }
    KeyStr := EncodedConst(Key)
  else if VmCore.IsInt(Key) then
  begin
    { PyLong_Type.tp_repr(key), not the repr of the object }
    Fn := VmCore.tyInt.S[sRepr];
    KeyStr := TUnaryFn(Fn)(Key);
  end
  else if E.SkipKeys then
    Exit
  else
    raise VmCore.TypeErr('keys must be str, int, float, bool or None, ' +
      'not ' + Key.Typ.Name);
  if First then
    First := False
  else
    PWAdd(W, TVmStr(VmCore.Ob(E.ItemSeparator)).S);
  Enc := EncodeString(E, VmCore.Ob(KeyStr));
  PWAdd(W, VmCore.SRef(Enc));
  PWAdd(W, TVmStr(VmCore.Ob(E.KeySeparator)).S);
  EncodeObj(E, W, Value, IndentLevel);
end;

{ PyMapping_Items: the items of an exact dict in table order, else
  method_output_as_list(o, items) }
function MappingItems(Dct: TVmObj): TRef;
var
  R, It, X: TRef;
  L: TVmList;
  Pos: Integer;
  K, V: TVmObj;
begin
  It := nil;
  if Dct.Typ = VmCore.tyDict then
  begin
    { PyDict_Items }
    R := VmCore.NewList;
    L := VmCore.ListOfRef(R);
    Pos := 0;
    while TVmDict(Dct).Next(Pos, K, V) do
      L.Append(VmCore.Ob(VmCore.Tuple2(K, V)));
    Exit(R);
  end;
  R := VmCore.CallMethod(Dct, 'items', []);
  if VmCore.Ob(R).Typ = VmCore.tyList then
    Exit(R);
  { materialize the result through its iterator }
  try
    It := VmCore.Iter(VmCore.Ob(R));
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exTypeError) then
        raise VmCore.TypeErr(Dct.Typ.Name +
          '.items() returned a non-iterable (type ' +
          VmCore.Ob(R).Typ.Name + ')')
      else
        raise;
  end;
  R := VmCore.NewList;
  L := VmCore.ListOfRef(R);
  while True do
  begin
    X := VmCore.IterNext(VmCore.Ob(It));
    if X = nil then
      Break;
    L.Append(VmCore.Ob(X));
  end;
  Result := R;
end;

{ encoder_listencode_dict }
procedure EncodeDict(E: TVmEncoder; var W: TPieceWriter; Dct: TVmObj;
  IndentLevel: Int64);
var
  D: TVmDict;
  Ident, Items, Item: TRef;
  First: Boolean;
  Pos: Integer;
  K, V: TVmObj;
  I: Integer;
  L: TVmList;
begin
  D := TVmDict(Dct);
  if D.Count = 0 then
  begin
    { fast path }
    PWAdd(W, '{}');
    Exit;
  end;
  Ident := nil;
  if VmCore.Ob(E.Markers) <> VmCore.NoneO then
  begin
    Ident := VmCore.NewInt(Int64(PtrUInt(Dct)));
    if MarkerHas(VmCore.Ob(E.Markers), VmCore.Ob(Ident)) then
      raise VmCore.ValueErr('Circular reference detected');
    MarkerPut(VmCore.Ob(E.Markers), VmCore.Ob(Ident), Dct);
  end;
  PWAdd(W, '{');
  if VmCore.Ob(E.Indent) <> VmCore.NoneO then
    { TODO: DOES NOT RUN, as in C }
    IndentLevel := IndentLevel + 1;
  First := True;
  if E.SortKeys or (Dct.Typ <> VmCore.tyDict) then
  begin
    Items := MappingItems(Dct);
    if E.SortKeys then
      VmSeq.SortListKey(TVmList(VmCore.Ob(Items)), nil, False);
    L := TVmList(VmCore.Ob(Items));
    for I := 0 to L.Count - 1 do
    begin
      Item := L.Item(I);
      if not VmCore.IsTuple(VmCore.Ob(Item)) or
        (TVmTuple(VmCore.Ob(Item)).Count <> 2) then
        raise VmCore.ValueErr('items must return 2-tuples');
      EncodeKeyValue(E, W, First,
        TVmTuple(VmCore.Ob(Item)).Item(0),
        TVmTuple(VmCore.Ob(Item)).Item(1), IndentLevel);
    end;
  end
  else
  begin
    Pos := 0;
    while D.Next(Pos, K, V) do
      EncodeKeyValue(E, W, First, K, V, IndentLevel);
  end;
  { on an error the marker stays in the dict, as in C }
  if Ident <> nil then
    MarkerDel(VmCore.Ob(E.Markers), VmCore.Ob(Ident));
  PWAdd(W, '}');
end;

{ PySequence_Fast: an exact list or tuple itself, else the materialized
  iteration, with the message of C on a TypeError }
function SequenceFast(Seq: TVmObj; const Msg: string): TRef;
var
  It, X, R: TRef;
  L: TVmList;
begin
  It := nil;
  if (Seq.Typ = VmCore.tyList) or (Seq.Typ = VmCore.tyTuple) then
  begin
    Result := Seq;
    Exit;
  end;
  try
    It := VmCore.Iter(Seq);
  except
    on E: EVmError do
      if VmCore.ErrIs(E, VmCore.exTypeError) then
        raise VmCore.TypeErr(Msg)
      else
        raise;
  end;
  R := VmCore.NewList;
  L := VmCore.ListOfRef(R);
  while True do
  begin
    X := VmCore.IterNext(VmCore.Ob(It));
    if X = nil then
      Break;
    L.Append(VmCore.Ob(X));
  end;
  Result := R;
end;

{ the size of a sequence fast object, re-read on every item, as
  PySequence_Fast_GET_SIZE is in the loop of C }
function FastCount(Fast: TVmObj): Int64;
begin
  if Fast.Typ = VmCore.tyTuple then
    Result := TVmTuple(Fast).Count
  else
    Result := TVmList(Fast).Count;
end;

function FastItem(Fast: TVmObj; I: Int64): TVmObj;
begin
  if Fast.Typ = VmCore.tyTuple then
    Result := TVmTuple(Fast).Item(Integer(I))
  else
    Result := TVmList(Fast).Item(Integer(I));
end;

{ encoder_listencode_list }
procedure EncodeList(E: TVmEncoder; var W: TPieceWriter; Seq: TVmObj;
  IndentLevel: Int64);
var
  Fast, Ident, X: TRef;
  I: Int64;
begin
  Fast := SequenceFast(Seq, '_iterencode_list needs a sequence');
  if FastCount(VmCore.Ob(Fast)) = 0 then
  begin
    PWAdd(W, '[]');
    Exit;
  end;
  Ident := nil;
  if VmCore.Ob(E.Markers) <> VmCore.NoneO then
  begin
    Ident := VmCore.NewInt(Int64(PtrUInt(Seq)));
    if MarkerHas(VmCore.Ob(E.Markers), VmCore.Ob(Ident)) then
      raise VmCore.ValueErr('Circular reference detected');
    MarkerPut(VmCore.Ob(E.Markers), VmCore.Ob(Ident), Seq);
  end;
  PWAdd(W, '[');
  if VmCore.Ob(E.Indent) <> VmCore.NoneO then
    { TODO: DOES NOT RUN, as in C }
    IndentLevel := IndentLevel + 1;
  I := 0;
  while I < FastCount(VmCore.Ob(Fast)) do
  begin
    if I > 0 then
      PWAdd(W, TVmStr(VmCore.Ob(E.ItemSeparator)).S);
    X := FastItem(VmCore.Ob(Fast), I);
    EncodeObj(E, W, VmCore.Ob(X), IndentLevel);
    Inc(I);
  end;
  { on an error the marker stays in the dict, as in C }
  if Ident <> nil then
    MarkerDel(VmCore.Ob(E.Markers), VmCore.Ob(Ident));
  PWAdd(W, ']');
end;

{ encoder_listencode_obj }
procedure EncodeObj(E: TVmEncoder; var W: TPieceWriter; Obj: TVmObj;
  IndentLevel: Int64);
var
  Enc, NewObj, Ident: TRef;
  Fn: CodePointer;
begin
  if Obj = VmCore.NoneO then
    PWAdd(W, 'null')
  else if Obj = VmCore.TrueO then
    PWAdd(W, 'true')
  else if Obj = VmCore.FalseO then
    PWAdd(W, 'false')
  else if VmCore.IsStr(Obj) then
  begin
    Enc := EncodeString(E, Obj);
    PWAdd(W, VmCore.SRef(Enc));
  end
  else if VmCore.IsInt(Obj) then
  begin
    { PyLong_Type.tp_repr(obj), not the repr of the object }
    Fn := VmCore.tyInt.S[sRepr];
    Enc := TUnaryFn(Fn)(Obj);
    PWAdd(W, VmCore.SRef(Enc));
  end
  else if VmCore.IsFloat(Obj) then
  begin
    Enc := EncodeFloat(E, Obj);
    PWAdd(W, VmCore.SRef(Enc));
  end
  else if VmCore.IsList(Obj) or VmCore.IsTuple(Obj) then
  begin
    VmCore.EnterCall(' while encoding a JSON object');
    try
      EncodeList(E, W, Obj, IndentLevel);
    finally
      VmCore.LeaveCall;
    end;
  end
  else if VmCore.IsDict(Obj) then
  begin
    VmCore.EnterCall(' while encoding a JSON object');
    try
      EncodeDict(E, W, Obj, IndentLevel);
    finally
      VmCore.LeaveCall;
    end;
  end
  else
  begin
    Ident := nil;
    if VmCore.Ob(E.Markers) <> VmCore.NoneO then
    begin
      Ident := VmCore.NewInt(Int64(PtrUInt(Obj)));
      if MarkerHas(VmCore.Ob(E.Markers), VmCore.Ob(Ident)) then
        raise VmCore.ValueErr('Circular reference detected');
      MarkerPut(VmCore.Ob(E.Markers), VmCore.Ob(Ident), Obj);
    end;
    NewObj := VmCore.Call1(VmCore.Ob(E.DefaultFn), Obj);
    VmCore.EnterCall(' while encoding a JSON object');
    try
      EncodeObj(E, W, VmCore.Ob(NewObj), IndentLevel);
    finally
      VmCore.LeaveCall;
    end;
    { on an error the marker stays in the dict, as in C }
    if Ident <> nil then
      MarkerDel(VmCore.Ob(E.Markers), VmCore.Ob(Ident));
  end;
end;

{ encoder_call, with "On:_iterencode" and the kwlist obj,
  _current_indent_level }
function EncoderCallM(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmEncoder;
  Objs: TObjs;
  Ints: TInt64Array;
  Bools: TBoolArray;
  W: TPieceWriter;
  R: TRef;
begin
  E := TVmEncoder(S);
  ParseJsonArgs('_iterencode', 'On', A, ['obj', '_current_indent_level'],
    Objs, Ints, Bools);
  PWInit(W);
  EncodeObj(E, W, Objs[0], Ints[1]);
  R := VmCore.NewStr(PWFinish(W));
  Result := VmCore.Tuple1(VmCore.Ob(R));
end;

{ encoder_new, with "OOOOUUppp:make_encoder" and its kwlist }
function EncoderNew(T: TVmType; const A: TArgs): TRef;
const
  Names: array[0..8] of string = ('markers', 'default', 'encoder',
    'indent', 'key_separator', 'item_separator', 'sort_keys',
    'skipkeys', 'allow_nan');
var
  E: TVmEncoder;
  Objs: TObjs;
  Ints: TInt64Array;
  Bools: TBoolArray;
  N: TVmNative;
begin
  ParseJsonArgs('make_encoder', 'OOOOUUppp', A, Names, Objs, Ints,
    Bools);
  if (Objs[0] <> VmCore.NoneO) and not VmCore.IsDict(Objs[0]) then
    raise VmCore.TypeErr('make_encoder() argument 1 must be dict or ' +
      'None, not ' + Objs[0].Typ.Name);
  E := TVmEncoder.Create(T);
  Result := E;
  E.Track;
  E.Markers := Objs[0];
  E.DefaultFn := Objs[1];
  E.Encoder := Objs[2];
  E.Indent := Objs[3];
  E.KeySeparator := Objs[4];
  E.ItemSeparator := Objs[5];
  E.SortKeys := Bools[6];
  E.SkipKeys := Bools[7];
  E.AllowNan := Bools[8];
  E.FastEncode := 0;
  { PyCFunction_Check and the function pointer of C }
  if VmCore.Ob(E.Encoder).Typ = VmCore.tyNative then
  begin
    N := TVmNative(VmCore.Ob(E.Encoder));
    if CodePointer(N.Fn) = CodePointer(@JsonEncodeBasestringAsciiM) then
      E.FastEncode := 1
    else if CodePointer(N.Fn) = CodePointer(@JsonEncodeBasestringM) then
      E.FastEncode := 2;
  end;
end;

{ the read-only members of the encoder }
function EncoderGetMarkers(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).Markers;
end;

function EncoderGetDefault(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).DefaultFn;
end;

function EncoderGetEncoder(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).Encoder;
end;

function EncoderGetIndent(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).Indent;
end;

function EncoderGetKeySeparator(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).KeySeparator;
end;

function EncoderGetItemSeparator(S: TVmObj): TRef;
begin
  Result := TVmEncoder(S).ItemSeparator;
end;

function EncoderGetSortKeys(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmEncoder(S).SortKeys);
end;

function EncoderGetSkipKeys(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmEncoder(S).SkipKeys);
end;

{ the types of the module, once }
procedure InitModJson;
var
  T: TVmType;
  G: TVmObj;

  { a read-only member with its doc, as scanner_members and
    encoder_members have them }
  procedure Member(const Name: string; Get: TGetterFn;
    const Doc: string);
  begin
    VmCore.AddGet(T, Name, Get, nil, True);
    G := T.Dict.GetS(Name);
    if G is TVmGetSet then
      TVmGetSet(G).Doc := Doc;
  end;

begin
  { _json.Scanner: Py_TPFLAGS_DEFAULT | Py_TPFLAGS_HAVE_GC, without
    Py_TPFLAGS_BASETYPE, so no subclass and no __dict__ }
  tyScanner := VmCore.NewStatic('_json.Scanner', nil, TVmScanner, []);
  T := tyScanner;
  T.S[sNew] := @ScannerNew;
  T.S[sCall] := @ScannerCallM;
  T.Doc := 'JSON scanner object';
  Member('strict', @ScannerGetStrict, 'strict');
  Member('object_hook', @ScannerGetObjectHook, 'object_hook');
  Member('object_pairs_hook', @ScannerGetObjectPairsHook, '');
  Member('parse_float', @ScannerGetParseFloat, 'parse_float');
  Member('parse_int', @ScannerGetParseInt, 'parse_int');
  Member('parse_constant', @ScannerGetParseConstant, 'parse_constant');
  VmCore.ReadyType(T);

  { _json.Encoder }
  tyEncoder := VmCore.NewStatic('_json.Encoder', nil, TVmEncoder, []);
  T := tyEncoder;
  T.S[sNew] := @EncoderNew;
  T.S[sCall] := @EncoderCallM;
  T.Doc := '_iterencode(obj, _current_indent_level) -> iterable';
  Member('markers', @EncoderGetMarkers, 'markers');
  Member('default', @EncoderGetDefault, 'default');
  Member('encoder', @EncoderGetEncoder, 'encoder');
  Member('indent', @EncoderGetIndent, 'indent');
  Member('key_separator', @EncoderGetKeySeparator, 'key_separator');
  Member('item_separator', @EncoderGetItemSeparator, 'item_separator');
  Member('sort_keys', @EncoderGetSortKeys, 'sort_keys');
  Member('skipkeys', @EncoderGetSkipKeys, 'skipkeys');
  VmCore.ReadyType(T);
end;

{ the module _json }
function MakeJson: TRef;
var
  M: TRef;
  Mo: TVmObj;
  D: TVmDict;
begin
  M := VmTypes.NewModule('_json');
  Mo := VmCore.Ob(M);
  D := VmCore.InstDict(Mo);
  D.PutS('__doc__', VmCore.Ob(VmCore.NewStr('json speedups'#10)));
  { the types go in under the names of the C module, which has no
    Scanner or Encoder attribute }
  D.PutS('make_scanner', VmCore.Ob(tyScanner));
  D.PutS('make_encoder', VmCore.Ob(tyEncoder));
  AddModFunc(Mo, 'encode_basestring_ascii',
    @JsonEncodeBasestringAsciiM, mkOne, 1, 1,
    'encode_basestring_ascii(string) -> string'#10#10 +
    'Return an ASCII-only JSON representation of a Python string');
  AddModFunc(Mo, 'encode_basestring', @JsonEncodeBasestringM,
    mkOne, 1, 1,
    'encode_basestring(string) -> string'#10#10 +
    'Return a JSON representation of a Python string');
  AddModFunc(Mo, 'scanstring', @JsonScanstringM, mkAny, 0, -1,
    Doc([
      'scanstring(string, end, strict=True) -> (string, end)',
      '',
      'Scan the string s for a JSON string. End is the index of the',
      'character in s after the quote that started the JSON string.',
      'Unescapes all valid JSON string escape sequences and raises ' +
      'ValueError',
      'on attempt to decode an invalid string. If strict is False ' +
      'then literal',
      'control characters are allowed in the string.',
      '',
      'Returns a tuple of the decoded string and the index of the ' +
      'character in s',
      'after the end quote.'
    ]));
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
  VmEval.RegisterModule('_bisect', @MakeBisect);
  VmEval.RegisterModule('_contextvars', @MakeContextVars);
  VmEval.RegisterModule('_imp', @MakeImp);
  VmEval.RegisterModule('_warnings', @MakeWarnings);
  VmEval.RegisterModule('_json', @MakeJson);
end;

procedure InitModMath;
begin
  InitModStruct;
  InitModRandom;
  InitModTyping;
  InitModContextVars;
  InitModWarnings;
  InitModJson;
end;

end.
