unit VmNum;

{ VmNum - int, bool, float and complex of the virtual machine.

  A translation of Objects/longobject.c, boolobject.c, floatobject.c and
  complexobject.c of CPython v3.12.13, over the units BigNum and CMath.

  Adaptations:
  - An int is a TVmInt of VmCore: the value in V when it fits in an
    Int64, else in Big of BigNum (32-bit limbs instead of the 30-bit
    digits of CPython). The algorithms that depend on the digit size
    (true division, int to float, _PyLong_Frexp) are translated at the
    bit level, so the results are the same bits.
  - int.__format__, float.__format__ and complex.__format__ call through
    FormatIntHook, FormatFloatHook and FormatComplexHook, which VmText
    sets. While the hook of a type is nil a non-empty spec raises
    SystemError('not written'), as an unwritten unit does; an empty spec
    gives str(x), as in CPython: for int only when x is exactly int
    (_PyLong_FormatWriter, base 10), otherwise str(x) of the object, so
    format(True, '') is 'True' and a subclass with __str__ is asked,
    as _PyLong_FormatAdvancedWriter, _PyFloat_FormatAdvancedWriter and
    _PyComplex_FormatAdvancedWriter do.
  - The hash of a NaN is the hash of the object pointer, as _Py_HashDouble
    does with its inst argument. HashDouble(V) has no object and gives 0
    for a NaN; the hash slots use HashDoubleOf, which has the object.
  - float ** calls MathX.Pow and complex ** calls CMath.CPow. CPython
    calls the platform libm; MathX and CMath (Fdlibm) can differ by one
    ulp in rare cases (measured on macOS: one imaginary part of one
    complex power in 3120 randomized differential cases against
    python3.12). All the special cases of float_pow and complex_pow
    follow the C.
    CMath also reports EDOM when the phase of a complex power is
    infinite, following the C library on glibc, where cos and sin set
    errno; on macOS they return NaN and CPython gives (nan+nanj), so
    ComplexPow returns that NaN pair there instead of the error. The
    sign of the NaN is the one the macOS libm gave in the measured
    cases; CPython does not guarantee it.
  - PyErr_SetFromErrno uses the platform strerror; this unit uses the
    macOS texts, ERANGE (34) 'Result too large' and EDOM (33)
    'Numerical argument out of domain', as on the reference machine.
  - The DeprecationWarnings of boolobject.c and of __int__, __index__
    and __trunc__ returning a subclass go through VmTypes.WarnHook when
    it is set; without VmEval there is no warning.
  - bytes and bytearray are read through the TVmBytes.S field and the
    buffer protocol of VmCore; their own slots belong to VmText. A
    TVmBytes whose type is not tyBytes and not named 'bytearray' (a
    memoryview) is not accepted where CPython asks for bytes.
  - A shift or a power that would need more than 2**32 bits raises
    MemoryError without attempting the allocation, where CPython
    attempts it and fails it on the reference machine; on a machine
    with much more memory CPython can succeed. A left shift whose
    count is so large that divmod_shift of longobject.c clips it
    raises OverflowError('too many digits in integer'), as _PyLong_New
    does there.
  - FPC 3.2.2 on x86_64-Darwin starts with the processor exceptions
    unmasked, so a comparison with a NaN raises EInvalidOp instead of
    giving false. InitNum masks them, as CPython needs the IEEE
    comparisons and results. MathX.Fmod raises a domain error for an
    infinite first argument, where C fmod gives a NaN; CFmod has the
    C behaviour. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}
{$goto on}

interface

uses
  SysUtils, PyTypes, BigNum, VmCore;

type
  TVmComplex = class(TVmObj)
  public
    Re, Im: Double;
  end;

  { the format of a number; VmText sets these hooks }
  TFormatHook = function(O: TVmObj; const Spec: string): string;

var
  tyComplex: TVmType;
  FormatIntHook: TFormatHook = nil;
  FormatFloatHook: TFormatHook = nil;
  FormatComplexHook: TFormatHook = nil;
  { sys.set_int_max_str_digits; 0 disables the limit }
  IntMaxStrDigits: Integer = 4300;

const
  { _PY_LONG_MAX_STR_DIGITS_THRESHOLD of pycore_long.h }
  MaxStrDigitsThreshold = 640;

function NewComplex(Re, Im: Double): TRef;
{ int(S, Base), with its ValueError }
function IntFromText(const S: string; Base: Integer): TRef;
{ float(S), with its ValueError }
function FloatFromText(const S: string): TRef;
{ repr() of a float and of a complex }
function FloatText(V: Double): string;
function ComplexText(Re, Im: Double): string;
{ _Py_HashDouble }
function HashDouble(V: Double): Int64;
{ PyLong_FromDouble: OverflowError and ValueError for inf and nan }
function IntFromDouble(V: Double): TRef;
{ divmod(A, B) of two ints, with ZeroDivisionError }
procedure IntDivMod(A, B: TVmObj; out Q, R: TRef);
procedure InitNum;

implementation

uses
  Math, CMath, MathX, Json, PyHash, StringX, VmTypes;

const
  { _PyHASH_BITS, _PyHASH_MODULUS, _PyHASH_INF, _PyHASH_IMAG of pyhash.c }
  HashBits = 61;
  HashModulus: Int64 = (Int64(1) shl 61) - 1;
  HashInf = 314159;
  HashImag = 1000003;
  { DBL_MAX_EXP, DBL_MIN_EXP, DBL_MANT_DIG of float.h }
  DblMaxExp = 1024;
  DblMinExp = -1021;
  DblMantDig = 53;
  { floor(sqrt(High(Int64))): two factors within this cannot overflow }
  SqrtHigh = 3037000499;

  { the first code point of each block of ten decimal digits, from the
    Unicode database of Python 3.12 (category Nd) }
  DigitZeros: array[0..67] of Integer = (
    $30, $660, $6F0, $7C0, $966, $9E6, $A66, $AE6,
    $B66, $BE6, $C66, $CE6, $D66, $DE6, $E50, $ED0,
    $F20, $1040, $1090, $17E0, $1810, $1946, $19D0, $1A80,
    $1A90, $1B50, $1BB0, $1C40, $1C50, $A620, $A8D0, $A900,
    $A9D0, $A9F0, $AA50, $ABF0, $FF10, $104A0, $10D30, $11066,
    $110F0, $11136, $111D0, $112F0, $11450, $114D0, $11650, $116C0,
    $11730, $118E0, $11950, $11C50, $11D50, $11DA0, $11F50, $16A60,
    $16AC0, $16B50, $1D7CE, $1D7D8, $1D7E2, $1D7EC, $1D7F6, $1E140,
    $1E2F0, $1E4F0, $1E950, $1FBF0
  );

  { the code points at or above 128 that Py_UNICODE_ISSPACE holds,
    from the same database }
  SpaceCps: array[0..18] of Integer = (
    $85, $A0, $1680, $2000, $2001, $2002, $2003, $2004, $2005, $2006,
    $2007, $2008, $2009, $200A, $2028, $2029, $202F, $205F, $3000
  );

{ ---- small helpers ---- }

function IntObj(O: TVmObj): TVmInt; inline;
begin
  Result := TVmInt(O);
end;

function FloatObj(O: TVmObj): TVmFloat; inline;
begin
  Result := TVmFloat(O);
end;

function ComplexObj(O: TVmObj): TVmComplex; inline;
begin
  Result := TVmComplex(O);
end;

{ the value of an int as a BigNum }
function BigVal(O: TVmObj): TBigNum;
begin
  Result := VmCore.BigOf(O);
end;

{ CHECK_BINOP of longobject.c }
function BothInts(A, B: TVmObj): Boolean; inline;
begin
  Result := (A is TVmInt) and (B is TVmInt);
end;

{ a C-locale space (Py_ISSPACE) }
function IsCSpace(C: Char): Boolean; inline;
begin
  Result := (C = ' ') or ((C >= #9) and (C <= #13));
end;

{ _PyLong_DigitValue: 37 for a character that is no digit }
function DigitVal(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'z': Result := Ord(C) - Ord('a') + 10;
    'A'..'Z': Result := Ord(C) - Ord('A') + 10;
  else
    Result := 37;
  end;
end;

{ the decimal value of a code point, or -1 }
function DecimalDigit(Cp: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := High(DigitZeros);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if DigitZeros[Mid] <= Cp then
      Lo := Mid
    else
      Hi := Mid - 1;
  end;
  Result := Cp - DigitZeros[Lo];
  if (Result < 0) or (Result > 9) then
    Result := -1;
end;

function IsSpaceCp(Cp: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(SpaceCps) do
    if SpaceCps[I] = Cp then
      Exit(True);
  Result := False;
end;

{ the sign bit of a double, which = does not see }
function SignBit(V: Double): Boolean;
var
  B: UInt64;
begin
  Move(V, B, 8);
  Result := (B shr 63) <> 0;
end;

function NegZero: Double;
begin
  Result := MathX.Copysign(0.0, -1.0);
end;

{ _PyUnicode_TransformDecimalAndSpaceToASCII: ASCII digits for the
  decimal digits of every script and a space for white space; the
  string ends at the first character that is neither (a '?') }
function TransformToAscii(const S: string): string;
var
  I, Cp, L, D: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if Byte(S[I]) < 127 then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    if not StringX.FmtUtf8Decode(S, I, Cp, L) then
    begin
      Result := Result + '?';
      Exit;
    end;
    if IsSpaceCp(Cp) then
      Result := Result + ' '
    else
    begin
      D := DecimalDigit(Cp);
      if D < 0 then
      begin
        Result := Result + '?';
        Exit;
      end;
      Result := Result + Chr(Ord('0') + D);
    end;
    Inc(I, L);
  end;
end;

{ the first N code points of S }
function CutCps(const S: string; N: Integer): string;
var
  I, Cp, L, Count: Integer;
begin
  I := 1;
  Count := 0;
  while (I <= Length(S)) and (Count < N) do
  begin
    if not StringX.FmtUtf8Decode(S, I, Cp, L) then
      L := 1;
    Inc(I, L);
    Inc(Count);
  end;
  Result := Copy(S, 1, I - 1);
end;

{ %.200R of a str: the repr, cut to 200 characters }
function Repr200OfStr(const S: string): string;
begin
  Result := CutCps(StringX.PythonReprStr(S), 200);
end;

{ %.200R of bytes: the first 200 bytes, repr'd, cut to 200 characters }
function Repr200OfBytes(const B: RawByteString): string;
var
  T: RawByteString;
begin
  T := B;
  if Length(T) > 200 then
    SetLength(T, 200);
  Result := StringX.PythonReprBytes(T);
  if Length(Result) > 200 then
    SetLength(Result, 200);
end;

{ a bytes or bytearray object, but not a memoryview }
function IsBytesLike(O: TVmObj): Boolean;
begin
  Result := (O is TVmBytes) and
    ((O.Typ = tyBytes) or (O.Typ.Name = 'bytearray'));
end;

function MemoryErr: EVmError;
begin
  Result := ErrOf(exMemoryError, '');
end;

{ a DeprecationWarning through the hook of VmTypes, when it is set }
procedure WarnDeprecation(const Msg: string);
begin
  if VmTypes.WarnHook <> nil then
    VmTypes.WarnHook(exDeprecationWarning, Msg);
end;

{ _Py_HashPointer }
function PointerHash(O: TVmObj): Int64;
var
  V: QWord;
begin
  {$PUSH}{$Q-}{$R-}
  { the shift wraps around, as size_t does in C }
  V := QWord(PtrUInt(O));
  Result := Int64((V shr 4) or (V shl (64 - 4)));
  {$POP}
  if Result = -1 then
    Result := -2;
end;

{ ---- the text of an int ---- }

{ long_to_decimal_string, with the limit on the digits }
function IntText(O: TVmObj): string;
var
  B: TBigNum;
  Nd: Integer;
begin
  B := BigVal(O);
  Result := BigNum.BigToString(B);
  Nd := Length(Result);
  if (Nd > 0) and (Result[1] = '-') then
    Dec(Nd);
  if (Nd > MaxStrDigitsThreshold) and (IntMaxStrDigits > 0) and
    (Nd > IntMaxStrDigits) then
    raise ValueErr(Format('Exceeds the limit (%d digits) for integer ' +
      'string conversion; use sys.set_int_max_str_digits() to increase ' +
      'the limit', [IntMaxStrDigits]));
end;

function IntRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr(IntText(S));
end;

{ ---- the hash of an int ---- }

function IntHash(S: TVmObj): Int64;
begin
  if IntObj(S).IsBig then
    Result := PyHash.HashBigInt(IntObj(S).Big)
  else
    Result := PyHash.HashInt(IntObj(S).V);
end;

{ ---- comparison of ints ---- }

function IntRich(A, B: TVmObj; Op: Integer): TRef;
var
  C: Integer;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if A = B then
    C := 0
  else if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    if IntObj(A).V < IntObj(B).V then
      C := -1
    else if IntObj(A).V > IntObj(B).V then
      C := 1
    else
      C := 0;
  end
  else
    C := BigNum.BigCompare(BigVal(A), BigVal(B));
  case Op of
    opLt: Result := VmCore.NewBool(C < 0);
    opLe: Result := VmCore.NewBool(C <= 0);
    opEq: Result := VmCore.NewBool(C = 0);
    opNe: Result := VmCore.NewBool(C <> 0);
    opGt: Result := VmCore.NewBool(C > 0);
  else
    Result := VmCore.NewBool(C >= 0);
  end;
end;

function IntBool(A: TVmObj): Boolean;
begin
  if IntObj(A).IsBig then
    Result := not BigNum.BigIsZero(IntObj(A).Big)
  else
    Result := IntObj(A).V <> 0;
end;

{ ---- the arithmetic of ints ---- }

function IntAdd(A, B: TVmObj): TRef;
var
  X, Y: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    X := IntObj(A).V;
    Y := IntObj(B).V;
    if ((Y > 0) and (X <= High(Int64) - Y)) or
      ((Y < 0) and (X >= Low(Int64) - Y)) or (Y = 0) then
      Exit(VmCore.NewInt(X + Y));
  end;
  Result := VmCore.NewBig(BigNum.BigAdd(BigVal(A), BigVal(B)));
end;

function IntSub(A, B: TVmObj): TRef;
var
  X, Y: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    X := IntObj(A).V;
    Y := IntObj(B).V;
    if ((Y < 0) and (X <= High(Int64) + Y)) or
      ((Y > 0) and (X >= Y - High(Int64) - 1)) or (Y = 0) then
      Exit(VmCore.NewInt(X - Y));
  end;
  Result := VmCore.NewBig(BigNum.BigSub(BigVal(A), BigVal(B)));
end;

function IntMul(A, B: TVmObj): TRef;
var
  X, Y: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    X := IntObj(A).V;
    Y := IntObj(B).V;
    if (X >= -SqrtHigh) and (X <= SqrtHigh) and
      (Y >= -SqrtHigh) and (Y <= SqrtHigh) then
      Exit(VmCore.NewInt(X * Y));
  end;
  Result := VmCore.NewBig(BigNum.BigMul(BigVal(A), BigVal(B)));
end;

{ long_long: an exact int is returned as it is, a subclass is copied }
function IntLong(A: TVmObj): TRef;
begin
  if A.Typ = tyInt then
    Exit(A);
  if IntObj(A).IsBig then
    Exit(VmCore.NewBig(IntObj(A).Big))
  else
    Exit(VmCore.NewInt(IntObj(A).V));
end;

function IntNeg(A: TVmObj): TRef;
begin
  if not IntObj(A).IsBig then
  begin
    if IntObj(A).V = Low(Int64) then
      Exit(VmCore.NewBig(BigNum.BigNeg(BigVal(A))));
    Exit(VmCore.NewInt(-IntObj(A).V));
  end;
  Result := VmCore.NewBig(BigNum.BigNeg(IntObj(A).Big));
end;

function IntAbs(A: TVmObj): TRef;
begin
  if IntObj(A).IsBig then
  begin
    if IntObj(A).Big.Negative then
      Exit(VmCore.NewBig(BigNum.BigNeg(IntObj(A).Big)));
    Exit(IntLong(A));
  end;
  if IntObj(A).V < 0 then
    Exit(IntNeg(A));
  Result := IntLong(A);
end;

{ ~x is -(x+1) }
function IntInvert(A: TVmObj): TRef;
var
  V: Int64;
begin
  if not IntObj(A).IsBig then
  begin
    V := IntObj(A).V;
    if V = Low(Int64) then
      Exit(VmCore.NewInt(High(Int64)));
    Exit(VmCore.NewInt(-V - 1));
  end;
  Result := VmCore.NewBig(BigNum.BigNot(IntObj(A).Big));
end;

function IntAnd(A, B: TVmObj): TRef;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
    Exit(VmCore.NewInt(IntObj(A).V and IntObj(B).V));
  Result := VmCore.NewBig(BigNum.BigAnd(BigVal(A), BigVal(B)));
end;

function IntOr(A, B: TVmObj): TRef;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
    Exit(VmCore.NewInt(IntObj(A).V or IntObj(B).V));
  Result := VmCore.NewBig(BigNum.BigOr(BigVal(A), BigVal(B)));
end;

function IntXor(A, B: TVmObj): TRef;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
    Exit(VmCore.NewInt(IntObj(A).V xor IntObj(B).V));
  Result := VmCore.NewBig(BigNum.BigXor(BigVal(A), BigVal(B)));
end;

{ the shift count of long_lshift and long_rshift; a count that does
  not fit raises MemoryError for << and gives 0 or -1 for >> }
function ShiftCount(B: TVmObj; out Count: Int64): Boolean;
begin
  if IntObj(B).IsBig then
  begin
    if IntObj(B).Big.Negative then
      raise ValueErr('negative shift count');
    Count := High(Int64);
    Exit(False);
  end;
  Count := IntObj(B).V;
  if Count < 0 then
    raise ValueErr('negative shift count');
  Result := True;
end;

{ the errors of long_lshift for a count that does not fit an Int64.
  divmod_shift clips a word shift that does not fit a Py_ssize_t or
  that reaches PY_SSIZE_T_MAX / sizeof(digit); _PyLong_New then raises
  OverflowError above MAX_LONG_DIGITS, and below it the allocation of
  the result fails with MemoryError. The allocation is never attempted
  here. MAX_LONG_DIGITS is (PY_SSIZE_T_MAX - 24) / 4, with the 24 bytes
  before the digits of a PyLongObject }
procedure RaiseHugeLshift(A, B: TBigNum);
var
  Q, R: TBigNum;
  WS, NewSize, OldSize: Int64;
begin
  OldSize := (BigNum.BigBitLength(A) + 29) div 30;
  BigNum.BigFloorDivMod(B, BigNum.BigFromInt64(30), Q, R);
  if not BigNum.BigTryToInt64(Q, WS) then
    WS := -1;
  if (WS < 0) or (WS >= High(Int64) div 4) then
    { divmod_shift clips the word shift and clears the remainder }
    NewSize := OldSize + High(Int64) div 4
  else if BigNum.BigIsZero(R) then
    NewSize := OldSize + WS
  else
    NewSize := OldSize + WS + 1;
  if NewSize > (High(Int64) - 24) div 4 then
    raise OverflowErr('too many digits in integer')
  else
    raise MemoryErr;
end;

function IntLsh(A, B: TVmObj): TRef;
var
  Count: Int64;
  VA: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not ShiftCount(B, Count) then
  begin
    { the count does not fit an Int64. long_lshift gives 0 for a zero
      base before divmod_shift; for the rest _PyLong_New raises }
    if BigNum.BigIsZero(BigVal(A)) then
      Exit(VmCore.NewInt(0));
    RaiseHugeLshift(BigVal(A), BigVal(B));
  end;
  if BigNum.BigIsZero(BigVal(A)) then
    Exit(VmCore.NewInt(0));
  if Count > Int64(High(UInt32)) then
    raise MemoryErr;
  if not IntObj(A).IsBig then
  begin
    VA := IntObj(A).V;
    if (Count = 0) then
      Exit(IntLong(A));
    if (Count <= 31) and (VA >= -2147483648) and (VA <= 2147483647) then
      Exit(VmCore.NewInt(VA * (Int64(1) shl Count)));
  end;
  try
    Result := VmCore.NewBig(BigNum.BigShl(BigVal(A), UInt32(Count)));
  except
    on EOutOfMemory do
      raise MemoryErr;
  end;
end;

{ the arithmetic right shift of an Int64, as >> of Python }
function AShr(V: Int64; Count: Integer): Int64;
var
  U: QWord;
begin
  if V >= 0 then
    Result := V div (Int64(1) shl Count)
  else
  begin
    U := QWord(-(V + 1)) + 1;
    Result := -Int64((U + (QWord(1) shl Count) - 1) div
      (QWord(1) shl Count));
  end;
end;

function IntRsh(A, B: TVmObj): TRef;
var
  Count: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not ShiftCount(B, Count) then
  begin
    { a count too large for an Int64: all the bits are shifted out.
      long_rshift checks a zero base before divmod_shift, which gives
      the same 0 here }
    if BigNum.BigSign(BigVal(A)) < 0 then
      Exit(VmCore.NewInt(-1))
    else
      Exit(VmCore.NewInt(0));
  end;
  if BigNum.BigIsZero(BigVal(A)) then
    Exit(VmCore.NewInt(0));
  if Count > Int64(High(UInt32)) then
  begin
    if BigNum.BigSign(BigVal(A)) < 0 then
      Exit(VmCore.NewInt(-1))
    else
      Exit(VmCore.NewInt(0));
  end;
  if not IntObj(A).IsBig then
  begin
    if Count = 0 then
      Exit(IntLong(A));
    if Count < 63 then
      Exit(VmCore.NewInt(AShr(IntObj(A).V, Integer(Count))));
  end;
  Result := VmCore.NewBig(BigNum.BigShr(BigVal(A), UInt32(Count)));
end;

{ ---- int from a string ---- }

{ long_from_binary_base: the digits of a power-of-two base straight
  into the limbs, linear in the number of digits }
procedure AccumulateBinary(const S: string; From, Till, Base,
  Digits: Integer; out V: TBigNum);
var
  BitsPerChar, AccumBits, NLimbs, ILimb, P, K: Integer;
  Accum: QWord;
  Limbs: array of UInt32;
begin
  BitsPerChar := 0;
  K := Base;
  while K > 1 do
  begin
    K := K shr 1;
    Inc(BitsPerChar);
  end;
  NLimbs := (Digits * BitsPerChar + 31) div 32;
  SetLength(Limbs, NLimbs);
  Accum := 0;
  AccumBits := 0;
  ILimb := 0;
  P := Till - 1;
  while P >= From do
  begin
    if S[P] <> '_' then
    begin
      Accum := Accum or (QWord(DigitVal(S[P])) shl AccumBits);
      Inc(AccumBits, BitsPerChar);
      if AccumBits >= 32 then
      begin
        Limbs[ILimb] := UInt32(Accum and $FFFFFFFF);
        Inc(ILimb);
        Accum := Accum shr 32;
        Dec(AccumBits, 32);
      end;
    end;
    Dec(P);
  end;
  if AccumBits > 0 then
  begin
    Limbs[ILimb] := UInt32(Accum);
    Inc(ILimb);
  end;
  while (ILimb > 0) and (Limbs[ILimb - 1] = 0) do
    Dec(ILimb);
  SetLength(Limbs, ILimb);
  V.Limbs := Limbs;
  V.Negative := False;
end;

{ PyLong_FromString on an ASCII string. Base is the working base,
  OrigBase the one of the error message, ReprTxt the repr in it.
  Raises ValueError. }
function LongFromAscii(const S: string; Base, OrigBase: Integer;
  const ReprTxt: string): TRef;
var
  I, J, K, N, Digits, D, BitsPerChar: Integer;
  Neg, ErrorIfNonzero, IsBinary: Boolean;
  Prev: Char;
  V: TBigNum;

  procedure SyntaxError;
  begin
    raise ValueErr('invalid literal for int() with base ' +
      IntToStr(OrigBase) + ': ' + ReprTxt);
  end;

begin
  if ((Base <> 0) and (Base < 2)) or (Base > 36) then
    raise ValueErr('int() arg 2 must be >= 2 and <= 36');
  N := Length(S);
  I := 1;
  while (I <= N) and IsCSpace(S[I]) do
    Inc(I);
  Neg := False;
  if I <= N then
  begin
    if S[I] = '+' then
      Inc(I)
    else if S[I] = '-' then
    begin
      Neg := True;
      Inc(I);
    end;
  end;
  ErrorIfNonzero := False;
  if Base = 0 then
  begin
    if (I > N) or (S[I] <> '0') then
      Base := 10
    else if (I < N) and (S[I + 1] in ['x', 'X']) then
      Base := 16
    else if (I < N) and (S[I + 1] in ['o', 'O']) then
      Base := 8
    else if (I < N) and (S[I + 1] in ['b', 'B']) then
      Base := 2
    else
    begin
      { "old" (C-style) octal literal, now invalid }
      ErrorIfNonzero := True;
      Base := 10;
    end;
  end;
  if (I <= N) and (S[I] = '0') and (I < N) and
    (((Base = 16) and (S[I + 1] in ['x', 'X'])) or
     ((Base = 8) and (S[I + 1] in ['o', 'O'])) or
     ((Base = 2) and (S[I + 1] in ['b', 'B']))) then
  begin
    Inc(I, 2);
    { one underscore is allowed here }
    if (I <= N) and (S[I] = '_') then
      Inc(I);
  end;
  { long_from_string_base: validate and count the digits }
  if (I <= N) and (S[I] = '_') then
    SyntaxError;
  Digits := 0;
  Prev := #0;
  J := I;
  while (J <= N) and ((DigitVal(S[J]) < Base) or (S[J] = '_')) do
  begin
    if S[J] = '_' then
    begin
      if Prev = '_' then
        SyntaxError;
    end
    else
      Inc(Digits);
    Prev := S[J];
    Inc(J);
  end;
  if Prev = '_' then
    SyntaxError;
  if J = I then
    SyntaxError;
  K := J;
  while (K <= N) and IsCSpace(S[K]) do
    Inc(K);
  if K <= N then
    SyntaxError;
  IsBinary := (Base and (Base - 1)) = 0;
  if not IsBinary then
  begin
    { the limit on the digits, for bases that are not a power of two }
    if (Digits > MaxStrDigitsThreshold) and (IntMaxStrDigits > 0) and
      (Digits > IntMaxStrDigits) then
      raise ValueErr(Format('Exceeds the limit (%d digits) for integer' +
        ' string conversion: value has %d digits; use ' +
        'sys.set_int_max_str_digits() to increase the limit',
        [IntMaxStrDigits, Digits]));
    { the quadratic algorithm of long_from_non_binary_base }
    V := BigNum.BigFromInt64(0);
    while I < J do
    begin
      if S[I] <> '_' then
      begin
        D := DigitVal(S[I]);
        V := BigNum.BigAdd(BigNum.BigMul(V,
          BigNum.BigFromInt64(Base)), BigNum.BigFromInt64(D));
      end;
      Inc(I);
    end;
  end
  else
  begin
    BitsPerChar := 0;
    D := Base;
    while D > 1 do
    begin
      D := D shr 1;
      Inc(BitsPerChar);
    end;
    if Digits > (High(Int64) - 29) div BitsPerChar then
      raise ValueErr('int string too large to convert');
    AccumulateBinary(S, I, J, Base, Digits, V);
  end;
  if ErrorIfNonzero and not BigNum.BigIsZero(V) then
    SyntaxError;
  if Neg then
    V := BigNum.BigNeg(V);
  Result := VmCore.NewBig(V);
end;

function IntFromText(const S: string; Base: Integer): TRef;
begin
  Result := LongFromAscii(TransformToAscii(S), Base, Base,
    Repr200OfStr(S));
end;

{ _PyLong_FromBytes: no transformation of the bytes }
function LongFromBytes(const B: RawByteString; Base: Integer): TRef;
begin
  Result := LongFromAscii(string(B), Base, Base, Repr200OfBytes(B));
end;

{ ---- PyNumber_Long ---- }

function NumberLong(O: TVmObj): TRef; forward;

{ the __trunc__ path of PyNumber_Long }
function NumberLongTrunc(O: TVmObj; F: TRef): TRef;
var
  R: TRef;
begin
  WarnDeprecation('The delegation of int() to __trunc__ is deprecated.');
  R := VmCore.Call0(Ob(F));
  if Ob(R).Typ = tyInt then
    Exit(R);
  if Ob(R) is TVmInt then
  begin
    if IntObj(Ob(R)).IsBig then
      Exit(VmCore.NewBig(IntObj(Ob(R)).Big))
    else
      Exit(VmCore.NewInt(IntObj(Ob(R)).V));
  end;
  if not VmCore.HasIndex(Ob(R)) then
    raise TypeErr('__trunc__ returned non-Integral (type ' +
      Ob(R).Typ.Name + ')');
  Result := NumberLong(Ob(R));
end;

function NumberLong(O: TVmObj): TRef;
var
  R, F: TRef;
  Fn: CodePointer;
  Buf: VmCore.TBufInfo;
  Raw: RawByteString;
begin
  if O is TVmInt then
  begin
    if O.Typ = tyInt then
      Exit(O);
    Exit(IntLong(O));
  end;
  Fn := O.Typ.S[nbInt];
  if Fn <> nil then
  begin
    R := TUnaryFn(Fn)(O);
    if Ob(R).Typ = tyInt then
      Exit(R);
    if not (Ob(R) is TVmInt) then
      raise TypeErr('__int__ returned non-int (type ' +
        Ob(R).Typ.Name + ')');
    WarnDeprecation('__int__ returned non-int (type ' +
      Ob(R).Typ.Name + ').  The ability to return an instance of a ' +
      'strict subclass of int is deprecated, and may be removed in a ' +
      'future version of Python.');
    Exit(IntLong(Ob(R)));
  end;
  if VmCore.HasIndex(O) then
  begin
    R := VmCore.Index(O);
    if Ob(R).Typ = tyInt then
      Exit(R);
    Exit(IntLong(Ob(R)));
  end;
  F := VmCore.LookupSpecial(O, '__trunc__');
  if F <> nil then
    Exit(NumberLongTrunc(O, F));
  if O is TVmStr then
    Exit(LongFromAscii(TransformToAscii(TVmStr(O).S), 10, 10,
      Repr200OfStr(TVmStr(O).S)));
  if IsBytesLike(O) then
    Exit(LongFromBytes(TVmBytes(O).S, 10));
  { PyObject_GetBuffer(o, PyBUF_SIMPLE): a memoryview and any other
    exporter of a simple buffer goes through its bytes; an error of
    GetBuffer is cleared and the TypeError below is raised, as
    PyNumber_Long does }
  try
    if VmCore.GetBuffer(O, Buf) then
    begin
      SetLength(Raw, Buf.Len);
      if Buf.Len > 0 then
        Move(Buf.P^, Raw[1], Buf.Len);
      Exit(LongFromBytes(Raw, 10));
    end;
  except
    { the buffer error is cleared, as in C }
  end;
  raise TypeErr('int() argument must be a string, a bytes-like object ' +
    'or a real number, not ''' + O.Typ.Name + '''');
end;

{ ---- int.__new__ ---- }

{ long_new_impl for tyInt itself }
function IntNewMain(X, BaseO: TVmObj): TRef;
var
  Base: Int64;
begin
  if X = nil then
  begin
    if BaseO <> nil then
      raise TypeErr('int() missing string argument');
    Exit(VmCore.NewInt(0));
  end;
  if BaseO = nil then
    Exit(NumberLong(X));
  Base := VmCore.IndexInt(BaseO, True);
  if ((Base <> 0) and (Base < 2)) or (Base > 36) then
    raise ValueErr('int() base must be >= 2 and <= 36, or 0');
  if X is TVmStr then
    Exit(IntFromText(TVmStr(X).S, Integer(Base)));
  if IsBytesLike(X) then
    Exit(LongFromBytes(TVmBytes(X).S, Integer(Base)));
  raise TypeErr('int() can''t convert non-string with explicit base');
end;

{ long_subtype_new: a plain int, copied into an instance of T }
function IntSubtypeNew(T: TVmType; X, BaseO: TVmObj): TRef;
var
  R: TRef;
  O: TVmInt;
begin
  R := IntNewMain(X, BaseO);
  O := TVmInt.Create(T);
  Result := O;
  if IntObj(Ob(R)).IsBig then
  begin
    O.IsBig := True;
    O.Big := IntObj(Ob(R)).Big;
  end
  else
    O.V := IntObj(Ob(R)).V;
end;

function IntNew(T: TVmType; const A: TArgs): TRef;
var
  Args: TObjs;
begin
  Args := VmCore.ParseKw('int', A, ['x', 'base'], 0, 1, 2);
  if T <> tyInt then
    Exit(IntSubtypeNew(T, Args[0], Args[1]));
  Result := IntNewMain(Args[0], Args[1]);
end;

{ ---- the methods of int ---- }

function IntConjugate(S: TVmObj; const A: TArgs): TRef;
begin
  Result := IntLong(S);
end;

function IntGetReal(S: TVmObj): TRef;
begin
  Result := IntLong(S);
end;

function IntGetImag(S: TVmObj): TRef;
begin
  Result := VmCore.NewInt(0);
end;

function IntGetNumerator(S: TVmObj): TRef;
begin
  Result := IntLong(S);
end;

function IntGetDenominator(S: TVmObj): TRef;
begin
  Result := VmCore.NewInt(1);
end;

function IntIsInteger(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TrueO;
end;

function IntFormat(S: TVmObj; const A: TArgs): TRef;
var
  Spec: string;
begin
  if not IsStr(A.Arg(0)) then
    raise TypeErr('__format__() argument must be str, not ' +
      A.Arg(0).Typ.Name);
  Spec := SOf(A.Arg(0));
  if Spec = '' then
  begin
    { _PyLong_FormatAdvancedWriter: an exact int goes to the decimal
      writer; any other object, bool or a subclass, to str(obj), so a
      subclass with __str__ is asked }
    if S.Typ = tyInt then
      Exit(VmCore.NewStr(IntText(S)));
    Exit(VmCore.Str(S));
  end;
  if FormatIntHook = nil then
    raise SystemErr('not written');
  Result := VmCore.NewStr(FormatIntHook(S, Spec));
end;

{ ---- InitNum ---- }

{ ---- division of ints ---- }

{ long_divrem: truncating division, the remainder has the sign of A }
procedure BigTruncDivMod(const A, B: TBigNum; out Q, R: TBigNum);
var
  FQ, FR: TBigNum;
begin
  BigNum.BigFloorDivMod(A, B, FQ, FR);
  if (not BigNum.BigIsZero(FR)) and
    ((BigNum.BigSign(FR) < 0) <> (BigNum.BigSign(A) < 0)) then
  begin
    Q := BigNum.BigAdd(FQ, BigNum.BigFromInt64(1));
    R := BigNum.BigSub(FR, B);
  end
  else
  begin
    Q := FQ;
    R := FR;
  end;
end;

{ l_divmod: floor division and modulo }
procedure DivModBig(const A, B: TBigNum; out Q, R: TBigNum);
begin
  if BigNum.BigIsZero(B) then
    raise ErrOf(exZeroDivisionError,
      'integer division or modulo by zero');
  BigNum.BigFloorDivMod(A, B, Q, R);
end;

{ l_mod }
function ModBig(const A, B: TBigNum): TBigNum;
var
  Q: TBigNum;
begin
  if BigNum.BigIsZero(B) then
    raise ErrOf(exZeroDivisionError, 'integer modulo by zero');
  BigNum.BigFloorDivMod(A, B, Q, Result);
end;

{ the fast path of l_divmod for two Int64 }
function SmallDivMod(A, B: Int64; out Q, R: Int64): Boolean;
begin
  Result := False;
  if B = 0 then
    Exit;
  if (A = Low(Int64)) and (B = -1) then
    Exit;
  Q := A div B;
  R := A mod B;
  if (R <> 0) and ((R < 0) <> (B < 0)) then
  begin
    Dec(Q);
    Inc(R, B);
  end;
  Result := True;
end;

function IntMod(A, B: TVmObj): TRef;
var
  Q, R: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    if SmallDivMod(IntObj(A).V, IntObj(B).V, Q, R) then
      Exit(VmCore.NewInt(R));
    if IntObj(B).V = 0 then
      raise ErrOf(exZeroDivisionError, 'integer modulo by zero');
  end;
  Result := VmCore.NewBig(ModBig(BigVal(A), BigVal(B)));
end;

{ the quotient of DivModBig }
function DivModBigQ(const A, B: TBigNum): TBigNum;
var
  R: TBigNum;
begin
  DivModBig(A, B, Result, R);
end;

function IntFloorDiv(A, B: TVmObj): TRef;
var
  Q, R: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    if SmallDivMod(IntObj(A).V, IntObj(B).V, Q, R) then
      Exit(VmCore.NewInt(Q));
    if IntObj(B).V = 0 then
      raise ErrOf(exZeroDivisionError,
        'integer division or modulo by zero');
  end;
  Result := VmCore.NewBig(DivModBigQ(BigVal(A), BigVal(B)));
end;

{ divmod of two int objects, with the ZeroDivisionError of long_divrem }
procedure DivModObjs(A, B: TVmObj; out Q, R: TRef);
var
  BQ, BR: TBigNum;
begin
  DivModBig(BigVal(A), BigVal(B), BQ, BR);
  Q := VmCore.NewBig(BQ);
  R := VmCore.NewBig(BR);
end;

function IntDivModSlot(A, B: TVmObj): TRef;
var
  Q, R: TRef;
  QI, RI: Int64;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  if not IntObj(A).IsBig and not IntObj(B).IsBig then
  begin
    if SmallDivMod(IntObj(A).V, IntObj(B).V, QI, RI) then
    begin
      Q := VmCore.NewInt(QI);
      R := VmCore.NewInt(RI);
      Exit(VmCore.Tuple2(Ob(Q), Ob(R)));
    end;
    if IntObj(B).V = 0 then
      raise ErrOf(exZeroDivisionError,
        'integer division or modulo by zero');
  end;
  DivModObjs(A, B, Q, R);
  Result := VmCore.Tuple2(Ob(Q), Ob(R));
end;

procedure IntDivMod(A, B: TVmObj; out Q, R: TRef);
begin
  DivModObjs(A, B, Q, R);
end;

{ ---- PyLong_AsDouble ---- }

{ _PyLong_Frexp: |A| as DX * 2**E with DX in [0.5, 1), rounded half
  to even; A may have either sign }
procedure BigFrexp(const A: TBigNum; out DX: Double; out E: Integer);
var
  Mag, X, R: TBigNum;
  ABits, Shift, Corr, Low3: Integer;
  Sticky: Boolean;
begin
  Mag := BigNum.BigAbs(A);
  ABits := BigNum.BigBitLength(Mag);
  if ABits = 0 then
  begin
    DX := 0.0;
    E := 0;
    Exit;
  end;
  { the top DBL_MANT_DIG + 2 bits of |A|, with a sticky bit }
  Shift := ABits - (DblMantDig + 2);
  if Shift <= 0 then
  begin
    X := BigNum.BigShl(Mag, UInt32(-Shift));
    Sticky := False;
  end
  else
  begin
    X := BigNum.BigShr(Mag, UInt32(Shift));
    R := BigNum.BigSub(Mag, BigNum.BigShl(X, UInt32(Shift)));
    Sticky := not BigNum.BigIsZero(R);
  end;
  if Sticky then
    X := BigNum.BigOr(X, BigNum.BigFromInt64(1));
  { round to a multiple of 4, ties to a multiple of 8:
    half_even_correction of _PyLong_Frexp }
  Low3 := BigNum.BigToInt64(BigNum.BigAnd(X, BigNum.BigFromInt64(7)));
  case Low3 of
    0, 4: Corr := 0;
    1, 5: Corr := -1;
    2: Corr := -2;
    3, 7: Corr := 1;
  else
    Corr := 2;
  end;
  X := BigNum.BigAdd(X, BigNum.BigFromInt64(Corr));
  DX := BigNum.BigToDouble(BigNum.BigShr(X, 2));
  DX := MathX.Ldexp(DX, -DblMantDig);
  if DX = 1.0 then
  begin
    DX := 0.5;
    Inc(ABits);
  end;
  E := ABits;
  if A.Negative then
    DX := -DX;
end;

{ PyLong_AsDouble: rounds half to even, OverflowError when too large }
function LongAsDouble(O: TVmObj): Double;
var
  DX: Double;
  E: Integer;
begin
  if not IntObj(O).IsBig then
    Exit(IntObj(O).V);
  BigFrexp(IntObj(O).Big, DX, E);
  if E > DblMaxExp then
    raise OverflowErr('int too large to convert to float');
  Result := MathX.Ldexp(DX, E);
end;

{ ---- long_true_divide ---- }

function IntTrueDivide(A, B: TVmObj): TRef;
var
  BA, BB, X, Q, R, RR, MaskE: TBigNum;
  Negate, Inexact, RoundUp: Boolean;
  ABits, BBits, Diff, Shift, XBits, Extra: Integer;
  Low, LowEff, HalfI, Kept: Int64;
  DX, Res: Double;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  BA := BigVal(A);
  BB := BigVal(B);
  Negate := (BigNum.BigSign(BA) < 0) <> (BigNum.BigSign(BB) < 0);
  if BigNum.BigIsZero(BB) then
    raise ErrOf(exZeroDivisionError, 'division by zero');
  if BigNum.BigIsZero(BA) then
  begin
    if Negate then
      Exit(VmCore.NewFloat(NegZero))
    else
      Exit(VmCore.NewFloat(0.0));
  end;
  BA := BigNum.BigAbs(BA);
  BB := BigNum.BigAbs(BB);
  ABits := BigNum.BigBitLength(BA);
  BBits := BigNum.BigBitLength(BB);
  { the fast path: both exactly representable in a double }
  if (ABits <= DblMantDig) and (BBits <= DblMantDig) then
  begin
    Res := BigNum.BigToDouble(BA) / BigNum.BigToDouble(BB);
    if Negate then
      Res := -Res;
    Exit(VmCore.NewFloat(Res));
  end;
  Diff := ABits - BBits;
  if Diff > DblMaxExp then
    raise OverflowErr('integer division result too large for a float');
  if Diff < DblMinExp - DblMantDig - 1 then
  begin
    if Negate then
      Exit(VmCore.NewFloat(NegZero))
    else
      Exit(VmCore.NewFloat(0.0));
  end;
  Shift := Diff;
  if Shift < DblMinExp then
    Shift := DblMinExp;
  Dec(Shift, DblMantDig + 2);
  Inexact := False;
  if Shift <= 0 then
    X := BigNum.BigShl(BA, UInt32(-Shift))
  else
  begin
    X := BigNum.BigShr(BA, UInt32(Shift));
    RR := BigNum.BigSub(BA, BigNum.BigShl(X, UInt32(Shift)));
    if not BigNum.BigIsZero(RR) then
      Inexact := True;
  end;
  { X //= BB; a nonzero remainder makes the result inexact }
  BigNum.BigFloorDivMod(X, BB, Q, R);
  X := Q;
  if not BigNum.BigIsZero(R) then
    Inexact := True;
  XBits := BigNum.BigBitLength(X);
  Extra := XBits;
  if DblMinExp - Shift > Extra then
    Extra := DblMinExp - Shift;
  Dec(Extra, DblMantDig);
  { round half to even at 2**Extra; Extra is 2 or 3 here }
  MaskE := BigNum.BigSub(BigNum.BigShl(BigNum.BigFromInt64(1),
    UInt32(Extra)), BigNum.BigFromInt64(1));
  Low := BigNum.BigToInt64(BigNum.BigAnd(X, MaskE));
  Kept := BigNum.BigToInt64(BigNum.BigAnd(
    BigNum.BigShr(X, UInt32(Extra)), BigNum.BigFromInt64(1)));
  LowEff := Low or Ord(Inexact);
  HalfI := Int64(1) shl (Extra - 1);
  RoundUp := ((LowEff and HalfI) <> 0) and
    (((LowEff and (HalfI - 1)) <> 0) or (Kept = 1));
  if RoundUp then
    X := BigNum.BigAdd(X, BigNum.BigFromInt64(HalfI));
  X := BigNum.BigSub(X, BigNum.BigAnd(X, MaskE));
  { the conversion to a double is exact }
  DX := BigNum.BigToDouble(BigNum.BigShr(X, UInt32(Extra)));
  DX := MathX.Ldexp(DX, Extra);
  if (Shift + XBits >= DblMaxExp) and
    ((Shift + XBits > DblMaxExp) or
    (DX = MathX.Ldexp(1.0, XBits))) then
    raise OverflowErr('integer division result too large for a float');
  Res := MathX.Ldexp(DX, Shift);
  if Negate then
    Res := -Res;
  Result := VmCore.NewFloat(Res);
end;

{ ---- long_pow ---- }

{ long_invmod: the inverse of A modulo N, N positive }
function InvMod(A, N: TBigNum): TBigNum;
var
  B, C, Q, R, T, S: TBigNum;
begin
  B := BigNum.BigFromInt64(1);
  C := BigNum.BigFromInt64(0);
  while not BigNum.BigIsZero(N) do
  begin
    { l_divmod of the C original is floor division, so the remainder
      keeps the sign of the positive N }
    BigNum.BigFloorDivMod(A, N, Q, R);
    A := N;
    N := R;
    T := BigNum.BigMul(Q, C);
    S := BigNum.BigSub(B, T);
    B := C;
    C := S;
  end;
  if not BigNum.BigEqual(A, BigNum.BigFromInt64(1)) then
    raise ValueErr('base is not invertible for the given modulus');
  Result := B;
end;

function FloatPow(A, B, M: TVmObj): TRef; forward;
function ComplexPow(A, B, M: TVmObj): TRef; forward;

function IntPow(A, B, M: TVmObj): TRef;
var
  BA, BB, BC, BZ: TBigNum;
  HasMod, NegOut, Bit, Started: Boolean;
  I, J: Integer;
  Limb: UInt32;
begin
  if not BothInts(A, B) then
    Exit(NotImplO);
  HasMod := False;
  if M <> NoneO then
  begin
    if not (M is TVmInt) then
      Exit(NotImplO);
    HasMod := True;
  end;
  BA := BigVal(A);
  BB := BigVal(B);
  BC := BigNum.BigFromInt64(0);
  if HasMod then
    BC := BigVal(M);
  NegOut := False;
  if (BigNum.BigSign(BB) < 0) and not HasMod then
  begin
    { a negative exponent without a modulus gives a float }
    Exit(FloatPow(A, B, M));
  end;
  if HasMod then
  begin
    if BigNum.BigIsZero(BC) then
      raise ValueErr('pow() 3rd argument cannot be 0');
    if BigNum.BigSign(BC) < 0 then
    begin
      NegOut := True;
      BC := BigNum.BigNeg(BC);
    end;
    if BigNum.BigEqual(BC, BigNum.BigFromInt64(1)) then
      Exit(VmCore.NewInt(0));
    if BigNum.BigSign(BB) < 0 then
    begin
      BB := BigNum.BigNeg(BB);
      BA := InvMod(BA, BC);
    end;
    { reduce the base when it is negative or obviously larger }
    if (BigNum.BigSign(BA) < 0) or
      (BigNum.BigBitLength(BA) > BigNum.BigBitLength(BC)) then
      BA := ModBig(BA, BC);
  end;
  { left to right binary exponentiation over the bits of BB }
  BZ := BigNum.BigFromInt64(1);
  Started := False;
  I := High(BB.Limbs);
  while I >= 0 do
  begin
    Limb := BB.Limbs[I];
    J := 31;
    while J >= 0 do
    begin
      Bit := ((Limb shr J) and 1) <> 0;
      if Started then
      begin
        BZ := BigNum.BigMul(BZ, BZ);
        if HasMod then
          BZ := ModBig(BZ, BC);
      end;
      if Bit then
      begin
        if not Started then
        begin
          BZ := BA;
          Started := True;
          if HasMod then
            BZ := ModBig(BZ, BC);
        end
        else
        begin
          BZ := BigNum.BigMul(BZ, BA);
          if HasMod then
            BZ := ModBig(BZ, BC);
        end;
      end;
      Dec(J);
    end;
    Dec(I);
  end;
  if NegOut and not BigNum.BigIsZero(BZ) then
    BZ := BigNum.BigSub(BZ, BC);
  Result := VmCore.NewBig(BZ);
end;

{ ---- PyLong_FromDouble ---- }

function IntFromDouble(V: Double): TRef;
var
  M: Double;
  E: LongInt;
  Neg: Boolean;
  Mant: QWord;
  Big: TBigNum;
begin
  if MathX.IsNan(V) then
    raise ValueErr('cannot convert float NaN to integer');
  if MathX.IsInf(V) then
    raise OverflowErr('cannot convert float infinity to integer');
  { the fast path: truncation towards zero into an Int64 }
  if (V > -9223372036854775808.0) and (V < 9223372036854775808.0) then
    Exit(VmCore.NewInt(Trunc(V)));
  Neg := V < 0.0;
  if Neg then
    V := -V;
  MathX.Frexp(V, M, E);
  { V = M * 2**E with M in [0.5, 1); M * 2**53 is an exact integer }
  { Trunc, not a typecast: the Double to Int64 casts of this FPC build
  return the bits of the double }
  Mant := QWord(Trunc(M * 9007199254740992.0));
  if E >= DblMantDig then
    Big := BigNum.BigShl(BigNum.BigFromUInt64(Mant),
      UInt32(E - DblMantDig))
  else
    Big := BigNum.BigShr(BigNum.BigFromUInt64(Mant),
      UInt32(DblMantDig - E));
  if Neg then
    Big := BigNum.BigNeg(Big);
  Result := VmCore.NewBig(Big);
end;

{ ---- the methods of int, continued ---- }

function IntBitLength(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(BigNum.BigBitLength(BigVal(S)));
end;

function PopCount32(V: UInt32): Integer;
begin
  Result := 0;
  while V <> 0 do
  begin
    V := V and (V - 1);
    Inc(Result);
  end;
end;

function IntBitCount(S: TVmObj; const A: TArgs): TRef;
var
  B: TBigNum;
  I, N: Integer;
begin
  B := BigNum.BigAbs(BigVal(S));
  N := 0;
  for I := 0 to High(B.Limbs) do
    Inc(N, PopCount32(B.Limbs[I]));
  Result := VmCore.NewInt(N);
end;

function IntAsIntegerRatio(S: TVmObj; const A: TArgs): TRef;
var
  N: TRef;
begin
  N := IntLong(S);
  Result := VmCore.Tuple2(Ob(N), Ob(VmCore.NewInt(1)));
end;

{ _PyLong_DivmodNear: q, r with a = b*q + r, |r| <= |b|/2, ties to
even q; the division of long_divrem is truncating }
procedure DivmodNear(const A, B: TBigNum; out Q, R: TBigNum);
var
  TwiceR: TBigNum;
  Cmp: Integer;
  QuoNeg, QuoOdd: Boolean;
begin
  QuoNeg := (BigNum.BigSign(A) < 0) <> (BigNum.BigSign(B) < 0);
  BigTruncDivMod(A, B, Q, R);
  TwiceR := BigNum.BigShl(R, 1);
  if QuoNeg then
    TwiceR := BigNum.BigNeg(TwiceR);
  Cmp := BigNum.BigCompare(TwiceR, B);
  QuoOdd := BigNum.BigToInt64(BigNum.BigAnd(Q,
    BigNum.BigFromInt64(1))) <> 0;
  if ((BigNum.BigSign(B) < 0) and (Cmp < 0)) or
    ((BigNum.BigSign(B) >= 0) and (Cmp > 0)) or
    ((Cmp = 0) and QuoOdd) then
  begin
    if QuoNeg then
    begin
      Q := BigNum.BigSub(Q, BigNum.BigFromInt64(1));
      R := BigNum.BigAdd(R, B);
    end
    else
    begin
      Q := BigNum.BigAdd(Q, BigNum.BigFromInt64(1));
      R := BigNum.BigSub(R, B);
    end;
  end;
end;

function IntRound(S: TVmObj; const A: TArgs): TRef;
var
  Nd: TRef;
  N, P, Q, R: TBigNum;
  E64: Int64;
begin
  VmCore.CheckPos('__round__', A, 0, 1);
  if A.N = 0 then
    Exit(IntLong(S));
  Nd := VmCore.Index(A.Arg(0));
  if BigNum.BigSign(BigVal(Ob(Nd))) >= 0 then
    Exit(IntLong(S));
  N := BigNum.BigNeg(BigVal(Ob(Nd)));
  if not BigNum.BigTryToInt64(N, E64) then
    raise MemoryErr;
  try
    P := BigNum.BigPow(BigNum.BigFromInt64(10), UInt64(E64));
  except
    on EOutOfMemory do
      raise MemoryErr;
  end;
  DivmodNear(BigVal(S), P, Q, R);
  Result := VmCore.NewBig(BigNum.BigSub(BigVal(S), R));
end;

function IntSizeof(S: TVmObj; const A: TArgs): TRef;
var
  Bits, Nd: Int64;
begin
  Bits := BigNum.BigBitLength(BigVal(S));
  Nd := (Bits + 29) div 30;
  if Nd < 1 then
    Nd := 1;
  Result := VmCore.NewInt(24 + 4 * Nd);
end;

function IntGetnewargs(S: TVmObj; const A: TArgs): TRef;
var
  C: TRef;
begin
  C := IntLong(S);
  Result := VmCore.Tuple1(Ob(C));
end;

{ ---- int.to_bytes and int.from_bytes ---- }

{ the byteorder argument of to_bytes and from_bytes }
function ByteOrderOf(const Fn: string; O: TVmObj): Boolean;
begin
  if O = nil then
    Exit(False);
  if not IsStr(O) then
    raise TypeErr(Fn + '() argument ''byteorder'' must be str, not ' +
      O.Typ.Name);
  if SOf(O) = 'little' then
    Exit(True);
  if SOf(O) = 'big' then
    Exit(False);
  raise ValueErr('byteorder must be either ''little'' or ''big''');
end;

function IntToBytes(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  L: Int64;
  Little, Signed: Boolean;
  V, M, Lim: TBigNum;
  Bytes: RawByteString;
  I, BL: Integer;
  SignByte: Byte;

  { byte I of the magnitude, 0 is the least significant }
  function MagByte(M: TBigNum; I: Integer): Byte;
  begin
    if I div 4 > High(M.Limbs) then
      Exit(0);
    Result := Byte((M.Limbs[I div 4] shr (8 * (I mod 4))) and $FF);
  end;

begin
  Args := VmCore.ParseKw('to_bytes', A,
    ['length', 'byteorder', 'signed'], 0, 0, 2);
  if Args[0] = nil then
    L := 1
  else
    L := VmCore.IndexInt(Args[0]);
  Little := ByteOrderOf('to_bytes', Args[1]);
  Signed := False;
  if Args[2] <> nil then
    Signed := VmCore.Truth(Args[2]);
  if L < 0 then
    raise ValueErr('length argument must be non-negative');
  if L > Int64(MaxInt) then
    raise MemoryErr;
  { 8 * L must fit in UInt32 for the shifts below }
  if L > 536870911 then
    raise MemoryErr;
  V := BigVal(S);
  if BigNum.BigSign(V) < 0 then
  begin
    if not Signed then
      raise OverflowErr('can''t convert negative int to unsigned');
    if L = 0 then
      raise OverflowErr('int too big to convert');
    { two's complement in 8*L bits }
    M := BigNum.BigAdd(V, BigNum.BigShl(BigNum.BigFromInt64(1),
      UInt32(8 * L)));
    SignByte := $FF;
  end
  else
  begin
    M := V;
    SignByte := 0;
    if L = 0 then
    begin
      if not BigNum.BigIsZero(V) then
        raise OverflowErr('int too big to convert');
    end
    else if BigNum.BigBitLength(V) > 8 * L then
      raise OverflowErr('int too big to convert');
  end;
  if Signed and (BigNum.BigSign(V) >= 0) and (L > 0) then
  begin
    { a positive signed value needs a free sign bit }
    Lim := BigNum.BigShl(BigNum.BigFromInt64(1), UInt32(8 * L - 1));
    if BigNum.BigCompare(V, Lim) >= 0 then
      raise OverflowErr('int too big to convert');
  end;
  if Signed and (BigNum.BigSign(V) < 0) and (L > 0) then
  begin
    Lim := BigNum.BigNeg(BigNum.BigShl(BigNum.BigFromInt64(1),
      UInt32(8 * L - 1)));
    if BigNum.BigCompare(V, Lim) < 0 then
      raise OverflowErr('int too big to convert');
  end;
  try
    SetLength(Bytes, L);
  except
    on EOutOfMemory do
      raise MemoryErr;
  end;
  for I := 1 to L do
    Bytes[I] := Chr(SignByte);
  BL := (BigNum.BigBitLength(M) + 7) div 8;
  if BL > L then
    BL := L;
  for I := 0 to BL - 1 do
    if Little then
      Bytes[I + 1] := Chr(MagByte(M, I))
    else
      Bytes[L - I] := Chr(MagByte(M, I));
  Result := VmCore.NewBytes(Bytes);
end;

{ PyObject_Bytes of an object }
function ObjectBytes(O: TVmObj): RawByteString;
var
  F, R: TRef;
  It: TRef;
  Item: TVmObj;
  V: Int64;
  Buf: TBufInfo;
begin
  if IsBytesLike(O) then
    Exit(TVmBytes(O).S);
  F := VmCore.LookupSpecial(O, '__bytes__');
  if F <> nil then
  begin
    R := VmCore.Call0(Ob(F));
    if not (Ob(R) is TVmBytes) then
      raise TypeErr('__bytes__ returned non-bytes (type ' +
        Ob(R).Typ.Name + ')');
    Exit(TVmBytes(Ob(R)).S);
  end;
  { a non-contiguous memoryview raises BufferError in GetBuffer; CPython
    copies it to a contiguous buffer, as tobytes does }
  try
    if VmCore.GetBuffer(O, Buf) then
    begin
      SetLength(Result, Buf.Len);
      if Buf.Len > 0 then
        Move(Buf.P^, Result[1], Buf.Len);
      Exit;
    end;
  except
    on E: EVmError do
      if not VmCore.ErrIs(E, VmCore.exBufferError) then
        raise
      else
      begin
        F := VmCore.LookupSpecial(O, 'tobytes');
        if F = nil then
          raise;
        R := VmCore.Call0(Ob(F));
        if not (Ob(R) is TVmBytes) then
          raise;
        Exit(TVmBytes(Ob(R)).S);
      end;
  end;
  if not (O is TVmStr) then
  begin
    It := VmCore.Iter(O);
    if It <> nil then
    begin
      Result := '';
      while True do
      begin
        R := VmCore.IterNext(Ob(It));
        if R = nil then
          Break;
        Item := Ob(R);
        V := VmCore.IndexInt(Item);
        if (V < 0) or (V > 255) then
          raise ValueErr('bytes must be in range(0, 256)');
        Result := Result + Chr(V);
      end;
      Exit;
    end;
  end;
  raise TypeErr('cannot convert ''' + O.Typ.Name + ''' object to bytes');
end;

{ _PyLong_FromByteArray }
function LongFromByteArray(const B: RawByteString; Little,
  Signed: Boolean): TBigNum;
var
  N, I, NLimbs: Integer;
  Limbs: array of UInt32;
  V: TBigNum;
  Top: Byte;
begin
  N := Length(B);
  if N = 0 then
    Exit(BigNum.BigFromInt64(0));
  if Signed then
    if Little then
      Top := Byte(B[N])
    else
      Top := Byte(B[1])
  else
    Top := 0;
  NLimbs := (N + 3) div 4;
  SetLength(Limbs, NLimbs);
  for I := 0 to NLimbs - 1 do
    Limbs[I] := 0;
  for I := 0 to N - 1 do
    if Little then
      Limbs[I div 4] := Limbs[I div 4] or
        (UInt32(Byte(B[I + 1])) shl (8 * (I mod 4)))
    else
      Limbs[I div 4] := Limbs[I div 4] or
        (UInt32(Byte(B[N - I])) shl (8 * (I mod 4)));
  V.Limbs := Limbs;
  V.Negative := False;
  { normalize }
  while (Length(V.Limbs) > 0) and
    (V.Limbs[High(V.Limbs)] = 0) do
    SetLength(V.Limbs, Length(V.Limbs) - 1);
  if Signed and (Top >= $80) then
    V := BigNum.BigSub(V, BigNum.BigShl(BigNum.BigFromInt64(1),
      UInt32(8 * N)));
  Result := V;
end;

function IntFromBytes(S: TVmObj; const A: TArgs): TRef;
var
  Args: TObjs;
  Little, Signed: Boolean;
  B: RawByteString;
  V: TBigNum;
  R: TRef;
  T: TVmType;
begin
  T := TVmType(S);
  Args := VmCore.ParseKw('from_bytes', A,
    ['bytes', 'byteorder', 'signed'], 1, 0, 2);
  Little := ByteOrderOf('from_bytes', Args[1]);
  Signed := False;
  if Args[2] <> nil then
    Signed := VmCore.Truth(Args[2]);
  B := ObjectBytes(Args[0]);
  V := LongFromByteArray(B, Little, Signed);
  R := VmCore.NewBig(V);
  if T <> tyInt then
    R := VmCore.Call1(T, Ob(R));
  Result := R;
end;

{ ---- float ---- }

{ _Py_SwappedOp of floatobject.c }
const
  SwappedOp: array[0..5] of Integer = (opGt, opGe, opEq, opNe, opLt, opLe);

{ floor and ceil as doubles, exact for every finite x; an infinity or
  a NaN passes through }
function FloorDouble(X: Double): Double;
var
  F, I: Double;
begin
  if not MathX.IsFinite(X) then
    Exit(X);
  MathX.Modf(X, F, I);
  if F < 0.0 then
    Result := I - 1.0
  else
    Result := I;
end;

function CeilDouble(X: Double): Double;
var
  F, I: Double;
begin
  if not MathX.IsFinite(X) then
    Exit(X);
  MathX.Modf(X, F, I);
  if F > 0.0 then
    Result := I + 1.0
  else
    Result := I;
end;

{ C round(): the nearest integer, halves away from zero }
function CRound(X: Double): Double;
var
  F, I: Double;
begin
  if not MathX.IsFinite(X) then
    Exit(X);
  MathX.Modf(X, F, I);
  if F >= 0.5 then
    Result := I + 1.0
  else if F <= -0.5 then
    Result := I - 1.0
  else
    Result := I;
end;

{ CONVERT_TO_DOUBLE of floatobject.c: the double of a float or an int;
  False when the object is neither, and the caller returns
  NotImplemented. LongAsDouble keeps its OverflowError. }
function ToDouble(O: TVmObj; out V: Double): Boolean;
begin
  if O is TVmFloat then
  begin
    V := TVmFloat(O).V;
    Exit(True);
  end;
  if O is TVmInt then
  begin
    V := LongAsDouble(O);
    Exit(True);
  end;
  Result := False;
end;

{ PyOS_double_to_string with 'r' and Py_DTSF_ADD_DOT_0 }
function FloatText(V: Double): string;
begin
  Result := Json.PythonFloatRepr(V);
end;

function FloatRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr(FloatText(TVmFloat(S).V));
end;

{ _Py_HashDouble of pyhash.c; the object is for the hash of a NaN,
  which is the hash of its pointer }
function HashDoubleOf(O: TVmObj; V: Double): Int64;
var
  M: Double;
  E, Sign: Integer;
  X, Y: QWord;
begin
  {$PUSH}{$Q-}{$R-}
  { the hash arithmetic wraps around, as Py_uhash_t does in C }
  if not MathX.IsFinite(V) then
  begin
    if MathX.IsInf(V) then
    begin
      if V > 0.0 then
        Exit(HashInf);
      Exit(-HashInf);
    end;
    if O = nil then
      Exit(0);
    Exit(PointerHash(O));
  end;
  MathX.Frexp(V, M, E);
  Sign := 1;
  if M < 0.0 then
  begin
    Sign := -1;
    M := -M;
  end;
  X := 0;
  while M <> 0.0 do
  begin
    { rotate left by 28 within the 61 bits; the mask before the
      shift keeps the QWord from overflowing, which cannot change
      the low 61 bits the C code keeps }
    X := ((X and (QWord(HashModulus) shr 28)) shl 28) or
      (X shr (HashBits - 28));
    M := M * 268435456.0;
    Dec(E, 28);
    { Trunc, not a typecast: the Double to Int64 casts of this FPC
      build return the bits of the double }
    Y := QWord(Trunc(M));
    M := M - Y;
    X := X + Y;
    if X >= QWord(HashModulus) then
      X := X - QWord(HashModulus);
  end;
  { adjust for the exponent, first reduced modulo 61 }
  if E >= 0 then
    E := E mod HashBits
  else
    E := HashBits - 1 - ((-1 - E) mod HashBits);
  X := ((X and (QWord(HashModulus) shr E)) shl E) or
    (X shr (HashBits - E));
  if Sign < 0 then
    X := (not X) + 1;
  if X = High(QWord) then
    X := High(QWord) - 1;
  Result := Int64(X);
  {$POP}
end;

{ the interface function: without an object a NaN hashes to 0, as
  documented in the header }
function HashDouble(V: Double): Int64;
begin
  Result := HashDoubleOf(nil, V);
end;

function FloatHash(S: TVmObj): Int64;
begin
  Result := HashDoubleOf(S, TVmFloat(S).V);
end;

{ float_richcompare, with v the float and w the other operand }
function FloatRich(A, B: TVmObj; Op: Integer): TRef;
label
  Compare;
var
  I, J, F, IP: Double;
  VSign, WSign, NB, Exp: Integer;
  VV, WW: TRef;
begin
  I := TVmFloat(A).V;
  if B is TVmFloat then
    J := TVmFloat(B).V
  else if not MathX.IsFinite(I) then
  begin
    { an infinity or a NaN against an int: against 0.0 }
    if B is TVmInt then
      J := 0.0
    else
      Exit(NotImplO);
  end
  else if B is TVmInt then
  begin
    if I = 0.0 then
      VSign := 0
    else if I < 0.0 then
      VSign := -1
    else
      VSign := 1;
    WSign := BigNum.BigSign(BigVal(B));
    if VSign <> WSign then
    begin
      { the signs alone decide }
      I := VSign;
      J := WSign;
      goto Compare;
    end;
    NB := BigNum.BigBitLength(BigVal(B));
    if NB <= 48 then
    begin
      { it fits in a double exactly }
      J := LongAsDouble(B);
      goto Compare;
    end;
    { the same sign, and w has more than 48 bits }
    if VSign < 0 then
    begin
      { multiply both sides by -1, which swaps the comparator }
      I := -I;
      Op := SwappedOp[Op];
    end;
    MathX.Frexp(I, F, Exp);
    if (Exp < 0) or (Exp < NB) then
    begin
      I := 1.0;
      J := 2.0;
      goto Compare;
    end;
    if Exp > NB then
    begin
      I := 2.0;
      J := 1.0;
      goto Compare;
    end;
    { the same number of bits before the radix point: compare two
      ints with the same outcome }
    if WSign < 0 then
      WW := VmCore.NewBig(BigNum.BigNeg(BigVal(B)))
    else
      WW := B;
    MathX.Modf(I, F, IP);
    VV := IntFromDouble(IP);
    if F <> 0.0 then
    begin
      { shift left and or a 1 bit into vv for the lost fraction }
      WW := VmCore.NewBig(BigNum.BigShl(BigVal(Ob(WW)), 1));
      VV := VmCore.NewBig(BigNum.BigOr(
        BigNum.BigShl(BigVal(Ob(VV)), 1), BigNum.BigFromInt64(1)));
    end;
    Exit(VmCore.RichCompare(Ob(VV), Ob(WW), Op));
  end
  else
    Exit(NotImplO);
  Compare:
  case Op of
    opEq: Result := VmCore.NewBool(I = J);
    opNe: Result := VmCore.NewBool(I <> J);
    opLe: Result := VmCore.NewBool(I <= J);
    opGe: Result := VmCore.NewBool(I >= J);
    opLt: Result := VmCore.NewBool(I < J);
  else
    Result := VmCore.NewBool(I > J);
  end;
end;

function FloatBool(A: TVmObj): Boolean;
begin
  Result := TVmFloat(A).V <> 0.0;
end;

function FloatAdd(A, B: TVmObj): TRef;
var
  X, Y: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  Result := VmCore.NewFloat(X + Y);
end;

function FloatSub(A, B: TVmObj): TRef;
var
  X, Y: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  Result := VmCore.NewFloat(X - Y);
end;

function FloatMul(A, B: TVmObj): TRef;
var
  X, Y: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  Result := VmCore.NewFloat(X * Y);
end;

function FloatDiv(A, B: TVmObj): TRef;
var
  X, Y: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  if Y = 0.0 then
    raise ErrOf(exZeroDivisionError, 'float division by zero');
  Result := VmCore.NewFloat(X / Y);
end;

{ C fmod: NaN when X is infinite or a NaN, X when Y is infinite.
  MathX.Fmod raises a domain error for an infinite X, which the C
  library does not; float_rem and _float_div_mod do not look at
  errno, so the NaN must come back as the value. Y = 0 is excluded
  by the callers. }
function CFmod(X, Y: Double): Double;
begin
  if MathX.IsNaN(X) or MathX.IsNaN(Y) then
    Exit(MathX.NaN);
  if MathX.IsInf(X) then
    Exit(MathX.NaN);
  if MathX.IsInf(Y) then
    Exit(X);
  Result := MathX.Fmod(X, Y);
end;

function FloatRem(A, B: TVmObj): TRef;
var
  X, Y, M: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  if Y = 0.0 then
    raise ErrOf(exZeroDivisionError, 'float modulo');
  M := CFmod(X, Y);
  if M <> 0.0 then
  begin
    { the remainder has the sign of the denominator }
    if (Y < 0.0) <> (M < 0.0) then
      M := M + Y;
  end
  else
    M := MathX.Copysign(0.0, Y);
  Result := VmCore.NewFloat(M);
end;

{ _float_div_mod of floatobject.c }
procedure FloatDivMod(VX, WX: Double; out Q, M: Double);
var
  D: Double;
begin
  M := CFmod(VX, WX);
  D := (VX - M) / WX;
  if M <> 0.0 then
  begin
    if (WX < 0.0) <> (M < 0.0) then
    begin
      M := M + WX;
      D := D - 1.0;
    end;
  end
  else
    M := MathX.Copysign(0.0, WX);
  { snap the quotient to the nearest integral value }
  if D <> 0.0 then
  begin
    Q := FloorDouble(D);
    if D - Q > 0.5 then
      Q := Q + 1.0;
  end
  else
    Q := MathX.Copysign(0.0, VX / WX);
end;

function FloatDivModSlot(A, B: TVmObj): TRef;
var
  X, Y, Q, M: Double;
  RQ, RM: TRef;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  if Y = 0.0 then
    raise ErrOf(exZeroDivisionError, 'float divmod()');
  FloatDivMod(X, Y, Q, M);
  RQ := VmCore.NewFloat(Q);
  RM := VmCore.NewFloat(M);
  Result := VmCore.Tuple2(Ob(RQ), Ob(RM));
end;

function FloatFloorDiv(A, B: TVmObj): TRef;
var
  X, Y, Q, M: Double;
begin
  if not ToDouble(A, X) then
    Exit(NotImplO);
  if not ToDouble(B, Y) then
    Exit(NotImplO);
  if Y = 0.0 then
    raise ErrOf(exZeroDivisionError, 'float floor division by zero');
  FloatDivMod(X, Y, Q, M);
  Result := VmCore.NewFloat(Q);
end;

{ PyErr_SetFromErrno(ERANGE) on the reference machine: macOS gives
  errno 34 with the text 'Result too large' }
function ErrnoOverflow: EVmError;
var
  R: TRef;
begin
  R := VmCore.Call2(exOverflowError, Ob(VmCore.NewInt(34)),
    Ob(VmCore.NewStr('Result too large')));
  Result := VmCore.ErrExc(Ob(R));
end;

{ DOUBLE_IS_ODD_INTEGER: x is not an infinity or a NaN here }
function IsOddInteger(X: Double): Boolean;
begin
  Result := MathX.Fmod(MathX.Fabs(X), 2.0) = 1.0;
end;

{ float_pow; v and w may each be a float or an int }
function FloatPow(A, B, M: TVmObj): TRef;
var
  IV, IW, IX: Double;
  Negate: Boolean;
begin
  if M <> NoneO then
    raise TypeErr('pow() 3rd argument not allowed unless all ' +
      'arguments are integers');
  if not ToDouble(A, IV) then
    Exit(NotImplO);
  if not ToDouble(B, IW) then
    Exit(NotImplO);
  { the special cases, instead of relying on pow() }
  if IW = 0.0 then
    Exit(VmCore.NewFloat(1.0));
  if MathX.IsNaN(IV) then
    Exit(VmCore.NewFloat(IV));
  if MathX.IsNaN(IW) then
  begin
    if IV = 1.0 then
      Exit(VmCore.NewFloat(1.0));
    Exit(VmCore.NewFloat(IW));
  end;
  if MathX.IsInf(IW) then
  begin
    IV := MathX.Fabs(IV);
    if IV = 1.0 then
      Exit(VmCore.NewFloat(1.0))
    else if (IW > 0.0) = (IV > 1.0) then
      Exit(VmCore.NewFloat(MathX.Fabs(IW)))
    else
      Exit(VmCore.NewFloat(0.0));
  end;
  if MathX.IsInf(IV) then
  begin
    if IW > 0.0 then
    begin
      if IsOddInteger(IW) then
        Exit(VmCore.NewFloat(IV));
      Exit(VmCore.NewFloat(MathX.Fabs(IV)));
    end;
    if IsOddInteger(IW) then
      Exit(VmCore.NewFloat(MathX.Copysign(0.0, IV)));
    Exit(VmCore.NewFloat(0.0));
  end;
  if IV = 0.0 then
  begin
    if IW < 0.0 then
      raise ErrOf(exZeroDivisionError,
        '0.0 cannot be raised to a negative power');
    if IsOddInteger(IW) then
      Exit(VmCore.NewFloat(IV));
    Exit(VmCore.NewFloat(0.0));
  end;
  Negate := False;
  if IV < 0.0 then
  begin
    if IW <> FloorDouble(IW) then
    begin
      { a negative number to a fractional power becomes complex }
      Exit(ComplexPow(A, B, M));
    end;
    IV := -IV;
    Negate := IsOddInteger(IW);
  end;
  if IV = 1.0 then
  begin
    if Negate then
      Exit(VmCore.NewFloat(-1.0));
    Exit(VmCore.NewFloat(1.0));
  end;
  { iv and iw are finite, iw nonzero, iv positive and not 1 }
  try
    IX := MathX.Pow(IV, IW);
  except
    on EMathOverflowError do
      raise ErrnoOverflow;
  end;
  if MathX.IsInf(IX) then
    raise ErrnoOverflow;
  if Negate then
    IX := -IX;
  Result := VmCore.NewFloat(IX);
end;

function FloatNeg(A: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(-TVmFloat(A).V);
end;

function FloatAbs(A: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(MathX.Fabs(TVmFloat(A).V));
end;

{ float_float: nb_positive and nb_float }
function FloatFloat(A: TVmObj): TRef;
begin
  if A.Typ = tyFloat then
    Result := A
  else
    Result := VmCore.NewFloat(TVmFloat(A).V);
end;

{ nb_int: float___trunc___impl, PyLong_FromDouble }
function FloatTrunc(A: TVmObj): TRef;
begin
  Result := IntFromDouble(TVmFloat(A).V);
end;

{ ---- the text of a float ---- }

{ the decimal syntax that _Py_dg_strtod accepts: an optional sign,
  digits with an optional point, or a point with digits, and an
  optional exponent with at least one digit; the whole string }
function ValidFloatSyntax(const S: string): Boolean;
var
  I, N, Digits: Integer;
begin
  N := Length(S);
  I := 1;
  if (I <= N) and (S[I] in ['+', '-']) then
    Inc(I);
  Digits := 0;
  while (I <= N) and (S[I] in ['0'..'9']) do
  begin
    Inc(Digits);
    Inc(I);
  end;
  if (I <= N) and (S[I] = '.') then
  begin
    Inc(I);
    while (I <= N) and (S[I] in ['0'..'9']) do
    begin
      Inc(Digits);
      Inc(I);
    end;
  end;
  if Digits = 0 then
    Exit(False);
  if (I <= N) and (S[I] in ['e', 'E']) then
  begin
    Inc(I);
    if (I <= N) and (S[I] in ['+', '-']) then
      Inc(I);
    Digits := 0;
    while (I <= N) and (S[I] in ['0'..'9']) do
    begin
      Inc(Digits);
      Inc(I);
    end;
    if Digits = 0 then
      Exit(False);
  end;
  Result := I > N;
end;

{ _Py_parse_inf_or_nan: 'inf', 'infinity' or 'nan' with an optional
  sign, case insensitive; Consumed is 0 when it does not match }
function ParseInfOrNan(const S: string; out Consumed: Integer): Double;
var
  I, N: Integer;
  Neg: Boolean;
begin
  I := 1;
  Neg := False;
  if (I <= Length(S)) and (S[I] = '-') then
  begin
    Neg := True;
    Inc(I);
  end
  else if (I <= Length(S)) and (S[I] = '+') then
    Inc(I);
  N := Length(S) - I + 1;
  Consumed := 0;
  Result := -1.0;
  if N < 3 then
    Exit;
  if LowerCase(Copy(S, I, 3)) = 'inf' then
  begin
    Consumed := I - 1 + 3;
    if (N >= 8) and (LowerCase(Copy(S, I + 3, 5)) = 'inity') then
      Inc(Consumed, 5);
    if Neg then
      Result := -MathX.Inf
    else
      Result := MathX.Inf;
    Exit;
  end;
  if LowerCase(Copy(S, I, 3)) = 'nan' then
  begin
    Consumed := I - 1 + 3;
    if Neg then
      Result := -MathX.NaN
    else
      Result := MathX.NaN;
  end;
end;

{ _Py_string_to_number_with_underscores: an underscore only between
  two ASCII digits, none at the end, no embedded NUL; returns the
  string without the underscores. OrigRepr is the %R of the original
  object, for the ValueError. }
function CutUnderscores(const S: string; const What: string;
  const OrigRepr: string): string;
var
  I: Integer;
  Prev: Char;
begin
  if (Pos('_', S) = 0) and (Pos(#0, S) = 0) then
    Exit(S);
  if Pos(#0, S) > 0 then
    raise ValueErr('could not convert string to ' + What + ': ' +
      OrigRepr);
  Result := '';
  Prev := #0;
  for I := 1 to Length(S) do
  begin
    if S[I] = '_' then
    begin
      { an underscore only after a digit }
      if not (Prev in ['0'..'9']) then
        raise ValueErr('could not convert string to ' + What + ': ' +
          OrigRepr);
    end
    else
    begin
      Result := Result + S[I];
      { and only before a digit }
      if (Prev = '_') and not (S[I] in ['0'..'9']) then
        raise ValueErr('could not convert string to ' + What + ': ' +
          OrigRepr);
    end;
    Prev := S[I];
  end;
  if Prev = '_' then
    raise ValueErr('could not convert string to ' + What + ': ' +
      OrigRepr);
end;

{ float_from_string_inner: strip the C whitespace and parse the whole
  rest; OrigRepr is the %R of the original object }
function FloatFromInner(const S: string; const OrigRepr: string): TRef;
var
  B, E, Consumed: Integer;
  T: string;
  X: Double;
begin
  B := 1;
  while (B <= Length(S)) and IsCSpace(S[B]) do
    Inc(B);
  if B > Length(S) then
    raise ValueErr('could not convert string to float: ' + OrigRepr);
  { the trailing whitespace, keeping at least one character }
  E := Length(S);
  while (E > B) and IsCSpace(S[E]) do
    Dec(E);
  T := Copy(S, B, E - B + 1);
  if ValidFloatSyntax(T) then
  begin
    { Json.PythonFloatParse takes no '+' }
    if T[1] = '+' then
      T := Copy(T, 2, Length(T));
    Exit(VmCore.NewFloat(Json.PythonFloatParse(T)));
  end;
  X := ParseInfOrNan(T, Consumed);
  if (Consumed > 0) and (Consumed = Length(T)) then
    Exit(VmCore.NewFloat(X));
  raise ValueErr('could not convert string to float: ' + OrigRepr);
end;

{ PyFloat_FromString of a str }
function FloatFromText(const S: string): TRef;
var
  Repr: string;
begin
  Repr := StringX.PythonReprStr(S);
  Result := FloatFromInner(
    CutUnderscores(TransformToAscii(S), 'float', Repr), Repr);
end;

{ PyFloat_FromString of any object: a str, bytes, bytearray or a
  buffer, else its TypeError }
function FloatFromStrObj(O: TVmObj): TRef;
var
  Repr: string;
  B: RawByteString;
  Buf: VmCore.TBufInfo;
begin
  if O is TVmStr then
  begin
    Repr := StringX.PythonReprStr(TVmStr(O).S);
    Exit(FloatFromInner(
      CutUnderscores(TransformToAscii(TVmStr(O).S), 'float', Repr),
      Repr));
  end;
  if IsBytesLike(O) then
  begin
    B := TVmBytes(O).S;
    Repr := StringX.PythonReprBytes(B);
    Exit(FloatFromInner(CutUnderscores(string(B), 'float', Repr),
      Repr));
  end;
  { PyObject_GetBuffer(o, PyBUF_SIMPLE): a memoryview and any other
    exporter of a simple buffer goes through its bytes; an error of
    GetBuffer is cleared and the TypeError below is raised, as
    PyFloat_FromString does }
  try
    if VmCore.GetBuffer(O, Buf) then
    begin
      SetLength(B, Buf.Len);
      if Buf.Len > 0 then
        Move(Buf.P^, B[1], Buf.Len);
      Repr := StringX.PythonReprBytes(B);
      Exit(FloatFromInner(CutUnderscores(string(B), 'float', Repr),
        Repr));
    end;
  except
    { the buffer error is cleared, as in C }
  end;
  raise TypeErr('float() argument must be a string or a real number, ' +
    'not ''' + O.Typ.Name + '''');
end;

{ PyNumber_Float }
function NumberFloat(O: TVmObj): TRef;
var
  F: CodePointer;
  R: TRef;
begin
  if O.Typ = tyFloat then
  begin
    Result := O;
    Exit;
  end;
  F := O.Typ.S[nbFloat];
  if F <> nil then
  begin
    R := TUnaryFn(F)(O);
    if not (Ob(R) is TVmFloat) then
      raise TypeErr(O.Typ.Name + '.__float__ returned non-float (type ' +
        Ob(R).Typ.Name + ')');
    if Ob(R).Typ = tyFloat then
    begin
      Result := R;
      Exit;
    end;
    { a strict subclass of float: deprecated }
    WarnDeprecation(O.Typ.Name + '.__float__ returned non-float (type ' +
      Ob(R).Typ.Name + ').  The ability to return an instance of a ' +
      'strict subclass of float is deprecated, and may be removed in a ' +
      'future version of Python.');
    Exit(VmCore.NewFloat(TVmFloat(Ob(R)).V));
  end;
  if O.Typ.S[nbIndex] <> nil then
  begin
    R := VmCore.Index(O);
    Exit(VmCore.NewFloat(LongAsDouble(Ob(R))));
  end;
  if O is TVmFloat then
    Exit(VmCore.NewFloat(TVmFloat(O).V));
  Result := FloatFromStrObj(O);
end;

{ float_new_impl for an exact float }
function FloatNewMain(X: TVmObj): TRef;
begin
  if X = nil then
    Exit(VmCore.NewFloat(0.0));
  { an exact str, but not a str subclass, goes to PyFloat_FromString }
  if X.Typ = tyStr then
    Exit(FloatFromStrObj(X));
  Result := NumberFloat(X);
end;

function FloatNew(T: TVmType; const A: TArgs): TRef;
var
  R: TRef;
  O: TVmFloat;
begin
  VmCore.CheckPos('float', A, 0, 1);
  if A.N = 0 then
    R := FloatNewMain(nil)
  else
    R := FloatNewMain(A.Arg(0));
  if T = tyFloat then
  begin
    Result := R;
    Exit;
  end;
  { float_subtype_new: the value of a regular float in a new object }
  O := TVmFloat.Create(T);
  O.V := TVmFloat(Ob(R)).V;
  Result := O;
end;

{ ---- the methods of float ---- }

function FloatConjugateM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := FloatFloat(S);
end;

function FloatTruncM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := IntFromDouble(TVmFloat(S).V);
end;

function FloatFloorM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := IntFromDouble(FloorDouble(TVmFloat(S).V));
end;

function FloatCeilM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := IntFromDouble(CeilDouble(TVmFloat(S).V));
end;

function FloatIsInteger(S: TVmObj; const A: TArgs): TRef;
var
  X, F, I: Double;
begin
  X := TVmFloat(S).V;
  if not MathX.IsFinite(X) then
    Exit(FalseO);
  MathX.Modf(X, F, I);
  if F = 0.0 then
    Exit(TrueO);
  Result := FalseO;
end;

{ the exact decimal digits of |X|: X = D * 10**Exp10 with D the
  integer of Digits, without leading zeros }
procedure ExactDecimal(X: Double; out Digits: string; out Exp10: Integer);
var
  M: Double;
  E, K: Integer;
  Mant: QWord;
  B: TBigNum;
begin
  MathX.Frexp(X, M, E);
  { M * 2**53 is an exact integer; Trunc, not a typecast (see above) }
  Mant := QWord(Trunc(M * 9007199254740992.0));
  if E >= DblMantDig then
  begin
    B := BigNum.BigShl(BigNum.BigFromUInt64(Mant),
      UInt32(E - DblMantDig));
    Exp10 := 0;
  end
  else
  begin
    K := DblMantDig - E;
    B := BigNum.BigMul(BigNum.BigFromUInt64(Mant),
      BigNum.BigPow(BigNum.BigFromInt64(5), UInt64(K)));
    Exp10 := -K;
  end;
  Digits := BigNum.BigToString(B);
end;

{ double_round of floatobject.c (the _PY_SHORT_FLOAT_REPR = 1
  version): X rounded to a multiple of 10**-NDigits, half to even on
  the exact value, then the nearest double to that. NDigits is within
  [-308, 323] here. The exact decimal arithmetic replaces dtoa and
  strtod, which round the same way. }
function DoubleRound(X: Double; NDigits: Integer): TRef;
var
  Neg: Boolean;
  Digits, Kept, Dropped, Half, S2: string;
  Exp10, Drop, Keep, I: Integer;
  Up: Boolean;
  V: Double;
begin
  Neg := SignBit(X);
  if X = 0.0 then
    Exit(VmCore.NewFloat(X));
  ExactDecimal(MathX.Fabs(X), Digits, Exp10);
  { round D to a multiple of 10**Drop }
  Drop := -Exp10 - NDigits;
  if Drop <= 0 then
  begin
    { already a multiple of 10**-NDigits }
    Exit(VmCore.NewFloat(X));
  end;
  Keep := Length(Digits) - Drop;
  if Keep < 0 then
  begin
    { below half of the quantum }
    if Neg then
      Exit(VmCore.NewFloat(-0.0));
    Exit(VmCore.NewFloat(0.0));
  end;
  if Keep = 0 then
  begin
    { nothing kept: compare with half of the quantum }
    Half := '5' + StringOfChar('0', Drop - 1);
    if Digits > Half then
    begin
      Kept := '1';
      Exp10 := Exp10 + Drop;
    end
    else
    begin
      { below half, or a tie, which rounds to the even zero }
      if Neg then
        Exit(VmCore.NewFloat(-0.0));
      Exit(VmCore.NewFloat(0.0));
    end;
  end
  else
  begin
    Kept := Copy(Digits, 1, Keep);
    Dropped := Copy(Digits, Keep + 1, Drop);
    Up := False;
    if Dropped[1] > '5' then
      Up := True
    else if Dropped[1] = '5' then
    begin
      for I := 2 to Length(Dropped) do
        if Dropped[I] <> '0' then
        begin
          Up := True;
          Break;
        end;
      if not Up then
        { a tie: round to even }
        Up := Kept[Keep] in ['1', '3', '5', '7', '9'];
    end;
    if Up then
    begin
      I := Keep;
      while (I > 0) and (Kept[I] = '9') do
      begin
        Kept[I] := '0';
        Dec(I);
      end;
      if I = 0 then
        Kept := '1' + Kept
      else
        Kept[I] := Chr(Ord(Kept[I]) + 1);
    end;
    Exp10 := Exp10 + Drop;
  end;
  { the rounded value as a decimal string, and back to a double }
  if Exp10 >= 0 then
    S2 := Kept + StringOfChar('0', Exp10)
  else if Length(Kept) + Exp10 > 0 then
    S2 := Copy(Kept, 1, Length(Kept) + Exp10) + '.' +
      Copy(Kept, Length(Kept) + Exp10 + 1, Length(Kept))
  else
    S2 := '0.' + StringOfChar('0', -(Length(Kept) + Exp10)) + Kept;
  if Neg then
    S2 := '-' + S2;
  V := Json.PythonFloatParse(S2);
  if MathX.IsInf(V) then
    raise OverflowErr('rounded value too large to represent');
  Result := VmCore.NewFloat(V);
end;

{ float___round___impl }
function FloatRoundM(S: TVmObj; const A: TArgs): TRef;
var
  X, Rounded: Double;
  ND: Int64;
begin
  VmCore.CheckPos('__round__', A, 0, 1);
  X := TVmFloat(S).V;
  if (A.N = 0) or (A.Arg(0) = NoneO) then
  begin
    { round to the nearest integer, halves to even }
    Rounded := CRound(X);
    if MathX.Fabs(X - Rounded) = 0.5 then
      Rounded := 2.0 * CRound(X / 2.0);
    Exit(IntFromDouble(Rounded));
  end;
  { the second argument as a Py_ssize_t, clipped on overflow }
  ND := VmCore.IndexInt(A.Arg(0), True);
  { nans and infinities round to themselves }
  if not MathX.IsFinite(X) then
    Exit(VmCore.NewFloat(X));
  { NDIGITS_MAX = 323, NDIGITS_MIN = -308 }
  if ND > 323 then
    Exit(VmCore.NewFloat(X));
  if ND < -308 then
    Exit(VmCore.NewFloat(0.0 * X));
  Result := DoubleRound(X, Integer(ND));
end;

{ float_as_integer_ratio_impl }
function FloatAsIntegerRatio(S: TVmObj; const A: TArgs): TRef;
var
  X, FP: Double;
  E, I: Integer;
  Num, Den: TRef;
begin
  X := TVmFloat(S).V;
  if MathX.IsInf(X) then
    raise OverflowErr('cannot convert Infinity to integer ratio');
  if MathX.IsNaN(X) then
    raise ValueErr('cannot convert NaN to integer ratio');
  MathX.Frexp(X, FP, E);
  I := 0;
  while (I < 300) and (FP <> FloorDouble(FP)) do
  begin
    FP := FP * 2.0;
    Dec(E);
    Inc(I);
  end;
  Num := IntFromDouble(FP);
  Den := VmCore.NewInt(1);
  if E > 0 then
    Num := VmCore.NewBig(BigNum.BigShl(BigVal(Ob(Num)), UInt32(E)))
  else if E < 0 then
    Den := VmCore.NewBig(BigNum.BigShl(BigNum.BigFromInt64(1),
      UInt32(-E)));
  Result := VmCore.Tuple2(Ob(Num), Ob(Den));
end;

{ the hex digits of float_hex_impl }
const
  HexDigits: string = '0123456789abcdef';

{ float_hex_impl; TOHEX_NBITS is 53, so 13 digits after the point }
function FloatHexM(S: TVmObj; const A: TArgs): TRef;
var
  X, M: Double;
  E, Shift, I: Integer;
  Buf: string;
  ESign: Char;
  D: Int64;
begin
  X := TVmFloat(S).V;
  if MathX.IsNaN(X) or MathX.IsInf(X) then
    Exit(FloatRepr(S));
  if X = 0.0 then
  begin
    if SignBit(X) then
      Exit(VmCore.NewStr('-0x0.0p+0'));
    Exit(VmCore.NewStr('0x0.0p+0'));
  end;
  MathX.Frexp(MathX.Fabs(X), M, E);
  Shift := 1 - Max(DblMinExp - E, 0);
  M := MathX.Ldexp(M, Shift);
  E := E - Shift;
  D := Trunc(M);
  Buf := HexDigits[D + 1];
  M := M - D;
  Buf := Buf + '.';
  for I := 1 to 13 do
  begin
    M := M * 16.0;
    D := Trunc(M);
    Buf := Buf + HexDigits[D + 1];
    M := M - D;
  end;
  if E < 0 then
  begin
    ESign := '-';
    E := -E;
  end
  else
    ESign := '+';
  if X < 0.0 then
    Result := VmCore.NewStr('-0x' + Buf + 'p' + ESign + IntToStr(E))
  else
    Result := VmCore.NewStr('0x' + Buf + 'p' + ESign + IntToStr(E));
end;

{ hex_from_char }
function HexVal(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

{ strtol of the exponent, with the clamping of strtol }
function HexExponent(const S: string; I: Integer; out Last: Integer):
  Int64;
var
  Neg: Boolean;
  D: Integer;
begin
  Neg := False;
  if (I <= Length(S)) and (S[I] = '-') then
  begin
    Neg := True;
    Inc(I);
  end
  else if (I <= Length(S)) and (S[I] = '+') then
    Inc(I);
  Result := 0;
  while (I <= Length(S)) and (S[I] in ['0'..'9']) do
  begin
    D := Ord(S[I]) - Ord('0');
    if Neg then
    begin
      if Result < (D - High(Int64) - 1) div 10 then
        Result := Low(Int64)
      else
        Result := Result * 10 - D;
    end
    else
    begin
      if Result > (High(Int64) - D) div 10 then
        Result := High(Int64)
      else
        Result := Result * 10 + D;
    end;
    Inc(I);
  end;
  Last := I;
end;

{ float_fromhex: the parsing and the rounding of the C original.
  S is the type (a classmethod). }
function FloatFromHex(S: TVmObj; const A: TArgs): TRef;
const
  { LONG_MIN/2 and LONG_MAX/2 of a 64-bit long }
  LongMinHalf = Low(Int64) div 2;
  LongMaxHalf = High(Int64) div 2;
  { the limit on ndigits, min of the two inequalities of the C
    comment, divided by 4 }
  MaxHexDigits = (Int64(1) shl 62 - 1074) div 4;
var
  T: TVmType;
  Str: string;
  N, I, J, FDigits, NDigits, KeyDigit, HalfEps, Digit: Integer;
  CoeffStart, CoeffEnd, SStore, ExpStart: Integer;
  Negate: Boolean;
  Exp, TopExp, Lsb: Int64;
  X: Double;
  Dig: array of Integer;
  RoundUp: Boolean;
  R: TRef;

  { the j-th least significant digit of the coefficient }
  function HexDigitAt(J: Integer): Integer;
  begin
    Result := Dig[J];
  end;

label
  Finished, ParseError, OverflowError, InsaneLength;
begin
  T := TVmType(S);
  if not IsStr(A.Arg(0)) then
    raise TypeErr('bad argument type for built-in operation');
  Str := SOf(A.Arg(0));
  N := Length(Str);
  I := 1;
  Negate := False;
  { leading whitespace }
  while (I <= N) and IsCSpace(Str[I]) do
    Inc(I);
  { infinities and nans }
  X := ParseInfOrNan(Copy(Str, I, N), J);
  if J > 0 then
  begin
    Inc(I, J);
    goto Finished;
  end;
  { the optional sign }
  if (I <= N) and (Str[I] = '-') then
  begin
    Negate := True;
    Inc(I);
  end
  else if (I <= N) and (Str[I] = '+') then
    Inc(I);
  { [0x] }
  SStore := I;
  if (I <= N) and (Str[I] = '0') then
  begin
    Inc(I);
    if (I <= N) and (Str[I] in ['x', 'X']) then
      Inc(I)
    else
      I := SStore;
  end;
  { the coefficient: <integer> [. <fraction>] }
  CoeffStart := I;
  while (I <= N) and (HexVal(Str[I]) >= 0) do
    Inc(I);
  SStore := I;
  if (I <= N) and (Str[I] = '.') then
  begin
    Inc(I);
    while (I <= N) and (HexVal(Str[I]) >= 0) do
      Inc(I);
    CoeffEnd := I - 1;
  end
  else
    CoeffEnd := I;
  NDigits := CoeffEnd - CoeffStart;
  FDigits := CoeffEnd - SStore;
  if NDigits = 0 then
    goto ParseError;
  { the limit cannot be reached by a string in memory, but the C
    code checks it }
  if Int64(NDigits) > MaxHexDigits then
    goto InsaneLength;
  { [p <exponent>] }
  Exp := 0;
  if (I <= N) and (Str[I] in ['p', 'P']) then
  begin
    Inc(I);
    ExpStart := I;
    if (I <= N) and (Str[I] in ['-', '+']) then
      Inc(I);
    if (I > N) or not (Str[I] in ['0'..'9']) then
      goto ParseError;
    Exp := HexExponent(Str, ExpStart, I);
  end;
  { the digits, the least significant first }
  SetLength(Dig, NDigits);
  for J := 0 to NDigits - 1 do
    if J < FDigits then
      Dig[J] := HexVal(Str[CoeffEnd - J])
    else
      Dig[J] := HexVal(Str[CoeffEnd - 1 - J]);
  { discard leading zeros, and catch extreme under- and overflow }
  while (NDigits > 0) and (Dig[NDigits - 1] = 0) do
    Dec(NDigits);
  if (NDigits = 0) or (Exp < LongMinHalf) then
  begin
    X := 0.0;
    goto Finished;
  end;
  if Exp > LongMaxHalf then
    goto OverflowError;
  { adjust the exponent for the fractional part }
  Exp := Exp - 4 * Int64(FDigits);
  { top_exp: 1 more than the exponent of the most significant bit }
  TopExp := Exp + 4 * Int64(NDigits - 1);
  Digit := Dig[NDigits - 1];
  while Digit <> 0 do
  begin
    Inc(TopExp);
    Digit := Digit div 2;
  end;
  if TopExp < DblMinExp - DblMantDig then
  begin
    X := 0.0;
    goto Finished;
  end;
  if TopExp > DblMaxExp then
    goto OverflowError;
  { lsb: the exponent of the least significant bit of the result }
  if TopExp > DblMinExp then
    Lsb := TopExp - DblMantDig
  else
    Lsb := DblMinExp - DblMantDig;
  X := 0.0;
  if Exp >= Lsb then
  begin
    { no rounding required }
    for J := NDigits - 1 downto 0 do
      X := 16.0 * X + Dig[J];
    try
      X := MathX.Ldexp(X, Exp);
    except
      on EMathOverflowError do
        X := MathX.Inf;
    end;
    goto Finished;
  end;
  { rounding required; key_digit is the digit with the first bit
    to be rounded away }
  HalfEps := 1 shl ((Lsb - Exp - 1) mod 4);
  KeyDigit := (Lsb - Exp - 1) div 4;
  for J := NDigits - 1 downto KeyDigit + 1 do
    X := 16.0 * X + Dig[J];
  Digit := Dig[KeyDigit];
  X := 16.0 * X + (Digit and (16 - 2 * HalfEps));
  { round half to even }
  if (Digit and HalfEps) <> 0 then
  begin
    RoundUp := False;
    if (Digit and (3 * HalfEps - 1)) <> 0 then
      RoundUp := True
    else if (HalfEps = 8) and (KeyDigit + 1 < NDigits) and
      ((Dig[KeyDigit + 1] and 1) <> 0) then
      RoundUp := True
    else
      for J := KeyDigit - 1 downto 0 do
        if Dig[J] <> 0 then
        begin
          RoundUp := True;
          Break;
        end;
    if RoundUp then
    begin
      X := X + 2 * HalfEps;
      if (TopExp = DblMaxExp) and
        (X = MathX.Ldexp(2.0 * HalfEps, DblMantDig)) then
        goto OverflowError;
    end;
  end;
  try
    X := MathX.Ldexp(X, Exp + 4 * Int64(KeyDigit));
  except
    on EMathOverflowError do
      X := MathX.Inf;
  end;
  Finished:
  { the trailing whitespace, to the end of the string }
  while (I <= N) and IsCSpace(Str[I]) do
    Inc(I);
  if I <= N then
    goto ParseError;
  if Negate then
    X := -X;
  R := VmCore.NewFloat(X);
  if T <> tyFloat then
    R := VmCore.Call1(T, Ob(R));
  Result := R;
  Exit;
  OverflowError:
  raise OverflowErr('hexadecimal value too large to represent as a ' +
    'float');
  ParseError:
  raise ValueErr('invalid hexadecimal floating-point string');
  InsaneLength:
  raise ValueErr('hexadecimal string too long to convert');
end;

function FloatGetnewargs(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  R := VmCore.NewFloat(TVmFloat(S).V);
  Result := VmCore.Tuple1(Ob(R));
end;

{ float___getformat___impl: both C types are IEEE little-endian on
  the reference machine }
function FloatGetFormat(S: TVmObj; const A: TArgs): TRef;
var
  T: string;
begin
  if not IsStr(A.Arg(0)) then
  begin
    if A.Arg(0) = NoneO then
      raise TypeErr('__getformat__() argument must be str, not None');
    raise TypeErr('__getformat__() argument must be str, not ' +
      A.Arg(0).Typ.Name);
  end;
  T := SOf(A.Arg(0));
  if Pos(#0, T) > 0 then
    raise ValueErr('embedded null character');
  if (T = 'double') or (T = 'float') then
    Exit(VmCore.NewStr('IEEE, little-endian'));
  raise ValueErr('__getformat__() argument 1 must be ''double'' or ' +
    '''float''');
end;

function FloatFormatM(S: TVmObj; const A: TArgs): TRef;
var
  Spec: string;
begin
  if not IsStr(A.Arg(0)) then
    raise TypeErr('__format__() argument must be str, not ' +
      A.Arg(0).Typ.Name);
  Spec := SOf(A.Arg(0));
  if Spec = '' then
    { _PyFloat_FormatAdvancedWriter: always str(obj), so a subclass
      with __str__ is asked }
    Exit(VmCore.Str(S));
  if FormatFloatHook = nil then
    raise SystemErr('not written');
  Result := VmCore.NewStr(FormatFloatHook(S, Spec));
end;

function FloatGetReal(S: TVmObj): TRef;
begin
  Result := FloatFloat(S);
end;

function FloatGetImag(S: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(0.0);
end;

procedure InitFloat;
var
  T: TVmType;
begin
  T := tyFloat;
  T.S[sRepr] := @FloatRepr;
  T.S[sStr] := @FloatRepr;
  T.S[sHash] := @FloatHash;
  T.S[sRich] := @FloatRich;
  T.S[nbBool] := @FloatBool;
  T.S[nbAdd] := @FloatAdd;
  T.S[nbSub] := @FloatSub;
  T.S[nbMul] := @FloatMul;
  T.S[nbMod] := @FloatRem;
  T.S[nbDivmod] := @FloatDivModSlot;
  T.S[nbPow] := @FloatPow;
  T.S[nbNeg] := @FloatNeg;
  T.S[nbPos] := @FloatFloat;
  T.S[nbAbs] := @FloatAbs;
  T.S[nbInt] := @FloatTrunc;
  T.S[nbFloat] := @FloatFloat;
  T.S[nbFloorDiv] := @FloatFloorDiv;
  T.S[nbTrueDiv] := @FloatDiv;
  T.S[sNew] := @FloatNew;
  VmCore.AddMethod(T, 'conjugate', @FloatConjugateM, mkNoArgs);
  VmCore.AddMethod(T, '__trunc__', @FloatTruncM, mkNoArgs);
  VmCore.AddMethod(T, '__floor__', @FloatFloorM, mkNoArgs);
  VmCore.AddMethod(T, '__ceil__', @FloatCeilM, mkNoArgs);
  VmCore.AddMethod(T, '__round__', @FloatRoundM, mkAny);
  VmCore.AddMethod(T, 'as_integer_ratio', @FloatAsIntegerRatio, mkNoArgs);
  VmCore.AddClassMethod(T, 'fromhex', @FloatFromHex, mkOne);
  VmCore.AddMethod(T, 'hex', @FloatHexM, mkNoArgs);
  VmCore.AddMethod(T, 'is_integer', @FloatIsInteger, mkNoArgs);
  VmCore.AddMethod(T, '__getnewargs__', @FloatGetnewargs, mkNoArgs);
  VmCore.AddClassMethod(T, '__getformat__', @FloatGetFormat, mkOne);
  VmCore.AddMethod(T, '__format__', @FloatFormatM, mkOne);
  VmCore.AddGet(T, 'real', @FloatGetReal);
  VmCore.AddGet(T, 'imag', @FloatGetImag);
  T.Doc := 'float(x=0, /)'#10'--'#10#10 +
    'Convert a string or number to a floating-point number, if possible.';
  VmCore.ReadyType(T);
end;

{ ---- complex ---- }

{ complex_subtype_from_doubles: a new complex of the type T }
function NewComplexOf(T: TVmType; Re, Im: Double): TRef;
var
  O: TVmComplex;
begin
  O := TVmComplex.Create(T);
  O.Re := Re;
  O.Im := Im;
  Result := O;
end;

function NewComplex(Re, Im: Double): TRef;
begin
  Result := NewComplexOf(tyComplex, Re, Im);
end;

{ the float text of complex_repr: the repr style, but without the
  '.0' that float_repr adds to a whole number (PyOS_double_to_string
  with 'r' and no Py_DTSF_ADD_DOT_0) }
function ComplexFloatText(V: Double): string;
begin
  Result := FloatText(V);
  if (Length(Result) > 2) and
    (Copy(Result, Length(Result) - 1, 2) = '.0') then
    SetLength(Result, Length(Result) - 2);
end;

{ the same with Py_DTSF_SIGN: always a sign, also for nan and inf }
function SignedComplexFloatText(V: Double): string;
begin
  Result := ComplexFloatText(V);
  if Result[1] <> '-' then
    Result := '+' + Result;
end;

{ complex_repr }
function ComplexText(Re, Im: Double): string;
begin
  if (Re = 0.0) and not SignBit(Re) then
    { the real part is +0: only the imaginary part, without parens }
    Result := ComplexFloatText(Im) + 'j'
  else
    Result := '(' + ComplexFloatText(Re) + SignedComplexFloatText(Im) +
      'j)';
end;

function ComplexRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr(ComplexText(TVmComplex(S).Re, TVmComplex(S).Im));
end;

{ add mod 2**64, without tripping the overflow check of -Co }
function AddWrap(A, B: QWord): QWord;
begin
  if A > High(QWord) - B then
    Result := A - (High(QWord) - B) - 1
  else
    Result := A + B;
end;

{ complex_hash }
function ComplexHash(S: TVmObj): Int64;
var
  HR, HI, LoPart, HiPart, Combined: QWord;
begin
  HR := QWord(HashDoubleOf(S, TVmComplex(S).Re));
  HI := QWord(HashDoubleOf(S, TVmComplex(S).Im));
  { hashreal + _PyHASH_IMAG * hashimag mod 2**64; the product is
    split into 32-bit halves so that no intermediate overflows }
  LoPart := QWord(HashImag) * (HI and QWord($FFFFFFFF));
  HiPart := (QWord(HashImag) * (HI shr 32)) and QWord($FFFFFFFF);
  Combined := AddWrap(AddWrap(HR, LoPart), HiPart shl 32);
  if Combined = High(QWord) then
    Combined := High(QWord) - 1;
  Result := Int64(Combined);
end;

{ TO_COMPLEX of complexobject.c: the value of a complex, an int or a
  float; False when it is none of them, and the caller returns
  NotImplemented. LongAsDouble keeps its OverflowError. }
function ToComplex(O: TVmObj; out Re, Im: Double): Boolean;
begin
  if O is TVmComplex then
  begin
    Re := TVmComplex(O).Re;
    Im := TVmComplex(O).Im;
    Exit(True);
  end;
  Im := 0.0;
  if O is TVmInt then
  begin
    Re := LongAsDouble(O);
    Exit(True);
  end;
  if O is TVmFloat then
  begin
    Re := TVmFloat(O).V;
    Exit(True);
  end;
  Result := False;
end;

function ComplexAdd(A, B: TVmObj): TRef;
var
  AR, AI, BR, BI: Double;
  R: CMath.TComplex;
begin
  if not ToComplex(A, AR, AI) then
    Exit(NotImplO);
  if not ToComplex(B, BR, BI) then
    Exit(NotImplO);
  R := CMath.CAdd(CMath.ComplexFrom(AR, AI), CMath.ComplexFrom(BR, BI));
  Result := NewComplex(R.Re, R.Im);
end;

function ComplexSub(A, B: TVmObj): TRef;
var
  AR, AI, BR, BI: Double;
  R: CMath.TComplex;
begin
  if not ToComplex(A, AR, AI) then
    Exit(NotImplO);
  if not ToComplex(B, BR, BI) then
    Exit(NotImplO);
  R := CMath.CSub(CMath.ComplexFrom(AR, AI), CMath.ComplexFrom(BR, BI));
  Result := NewComplex(R.Re, R.Im);
end;

function ComplexMul(A, B: TVmObj): TRef;
var
  AR, AI, BR, BI: Double;
  R: CMath.TComplex;
begin
  if not ToComplex(A, AR, AI) then
    Exit(NotImplO);
  if not ToComplex(B, BR, BI) then
    Exit(NotImplO);
  R := CMath.CMul(CMath.ComplexFrom(AR, AI), CMath.ComplexFrom(BR, BI));
  Result := NewComplex(R.Re, R.Im);
end;

function ComplexDiv(A, B: TVmObj): TRef;
var
  AR, AI, BR, BI: Double;
  R: CMath.TComplex;
begin
  if not ToComplex(A, AR, AI) then
    Exit(NotImplO);
  if not ToComplex(B, BR, BI) then
    Exit(NotImplO);
  try
    R := CMath.CDiv(CMath.ComplexFrom(AR, AI), CMath.ComplexFrom(BR, BI));
  except
    on E: ECMathZeroDivisionError do
      raise ErrOf(exZeroDivisionError, E.Message);
  end;
  Result := NewComplex(R.Re, R.Im);
end;

{ the exponent takes the small integer path of complex_pow and of
  CMath.CPow }
function SmallIntExp(BR, BI: Double): Boolean;
begin
  Result := False;
  if BI <> 0.0 then
    Exit;
  if not (Abs(BR) <= 100.0) then
    Exit;
  Result := BR = Trunc(BR);
end;

{ the NaN that the macOS libm gives for cos and sin of an infinite
  phase, which CPython returns as (nan+nanj) there; CPython does not
  guarantee the sign of a NaN }
function CpowNan: Double;
var
  U: QWord;
begin
  U := QWord($FFF80000) shl 32;
  Move(U, Result, 8);
end;

{ complex_pow; CMath.CPow has the small integer exponent path and the
  errors of the C original }
function ComplexPow(A, B, M: TVmObj): TRef;
var
  AR, AI, BR, BI: Double;
  R: CMath.TComplex;
begin
  if not ToComplex(A, AR, AI) then
    Exit(NotImplO);
  if not ToComplex(B, BR, BI) then
    Exit(NotImplO);
  if M <> NoneO then
    raise ValueErr('complex modulo');
  try
    R := CMath.CPow(CMath.ComplexFrom(AR, AI), CMath.ComplexFrom(BR, BI));
  except
    on E: ECMathZeroDivisionError do
    begin
      { CMath follows the C library on glibc and reports EDOM also when
        the phase is infinite, where cos and sin set errno; on macOS
        they return NaN and CPython gives (nan+nanj). CPython raises
        only for a zero base with a negative or complex exponent and
        for a zero divisor in the small integer exponent path }
      if ((AR = 0.0) and (AI = 0.0)) or SmallIntExp(BR, BI) then
        raise ErrOf(exZeroDivisionError, E.Message);
      R := CMath.ComplexFrom(CpowNan, CpowNan);
    end;
    on E: ECMathOverflowError do
      raise ErrOf(exOverflowError, E.Message);
  end;
  Result := NewComplex(R.Re, R.Im);
end;

function ComplexNeg(A: TVmObj): TRef;
begin
  Result := NewComplex(-TVmComplex(A).Re, -TVmComplex(A).Im);
end;

function ComplexPos(A: TVmObj): TRef;
begin
  if A.Typ = tyComplex then
    Result := A
  else
    Result := NewComplex(TVmComplex(A).Re, TVmComplex(A).Im);
end;

function ComplexAbs(A: TVmObj): TRef;
var
  V: Double;
begin
  try
    V := CMath.CAbs(CMath.ComplexFrom(TVmComplex(A).Re, TVmComplex(A).Im));
  except
    on E: ECMathOverflowError do
      raise ErrOf(exOverflowError, E.Message);
  end;
  Result := VmCore.NewFloat(V);
end;

function ComplexBool(A: TVmObj): Boolean;
begin
  Result := (TVmComplex(A).Re <> 0.0) or (TVmComplex(A).Im <> 0.0);
end;

{ complex_richcompare: only == and != }
function ComplexRich(A, B: TVmObj; Op: Integer): TRef;
var
  AR, AI, BR, BI: Double;
  Equal: Boolean;
  R: TRef;
begin
  if (Op <> opEq) and (Op <> opNe) then
    Exit(NotImplO);
  AR := TVmComplex(A).Re;
  AI := TVmComplex(A).Im;
  if B is TVmInt then
  begin
    if AI = 0.0 then
    begin
      { compare the real part as a float with the int }
      R := VmCore.NewFloat(AR);
      Exit(VmCore.RichCompare(Ob(R), B, Op));
    end;
    Equal := False;
  end
  else if B is TVmFloat then
    Equal := (AR = TVmFloat(B).V) and (AI = 0.0)
  else if B is TVmComplex then
  begin
    BR := TVmComplex(B).Re;
    BI := TVmComplex(B).Im;
    Equal := (AR = BR) and (AI = BI);
  end
  else
    Exit(NotImplO);
  if Equal = (Op = opEq) then
    Result := TrueO
  else
    Result := FalseO;
end;

{ ---- the text of a complex ---- }

{ PyOS_string_to_double with an end pointer: the longest prefix of S
  from position I that is a float, without skipping whitespace.
  Last is the position of its last character; False when nothing is
  consumed. }
function ParseDoublePrefix(const S: string; I: Integer; out Val: Double;
  out Last: Integer): Boolean;
var
  J, N, Digits, K, KDigits, Consumed: Integer;
  T: string;
begin
  N := Length(S);
  J := I;
  if (J <= N) and (S[J] in ['+', '-']) then
    Inc(J);
  Digits := 0;
  while (J <= N) and (S[J] in ['0'..'9']) do
  begin
    Inc(Digits);
    Inc(J);
  end;
  if (J <= N) and (S[J] = '.') then
  begin
    Inc(J);
    while (J <= N) and (S[J] in ['0'..'9']) do
    begin
      Inc(Digits);
      Inc(J);
    end;
  end;
  if Digits = 0 then
  begin
    { no decimal number here: inf or nan }
    Val := ParseInfOrNan(Copy(S, I, N - I + 1), Consumed);
    if Consumed = 0 then
    begin
      Last := I - 1;
      Exit(False);
    end;
    Last := I + Consumed - 1;
    Exit(True);
  end;
  { an exponent only when it has at least one digit }
  if (J <= N) and (S[J] in ['e', 'E']) then
  begin
    K := J + 1;
    if (K <= N) and (S[K] in ['+', '-']) then
      Inc(K);
    KDigits := 0;
    while (K <= N) and (S[K] in ['0'..'9']) do
    begin
      Inc(KDigits);
      Inc(K);
    end;
    if KDigits > 0 then
      J := K;
  end;
  Last := J - 1;
  T := Copy(S, I, Last - I + 1);
  if T[1] = '+' then
    T := Copy(T, 2, Length(T) - 1);
  Val := Json.PythonFloatParse(T);
  Result := True;
end;

{ complex_from_string_inner, on the transformed string without
  underscores }
function ComplexFromInner(const S: string): TRef;
var
  I, N, Last: Integer;
  X, Y, Z: Double;
  GotBracket, Ok: Boolean;
label
  ParseError;
begin
  N := Length(S);
  I := 1;
  X := 0.0;
  Y := 0.0;
  GotBracket := False;
  { position on the first nonblank }
  while (I <= N) and IsCSpace(S[I]) do
    Inc(I);
  if (I <= N) and (S[I] = '(') then
  begin
    { skip over a possible bracket from repr() }
    GotBracket := True;
    Inc(I);
    while (I <= N) and IsCSpace(S[I]) do
      Inc(I);
  end;
  { first look for forms starting with <float> }
  Ok := ParseDoublePrefix(S, I, Z, Last);
  if Ok then
  begin
    I := Last + 1;
    if (I <= N) and (S[I] in ['+', '-']) then
    begin
      { <float><signed-float>j | <float><sign>j }
      X := Z;
      Ok := ParseDoublePrefix(S, I, Y, Last);
      if Ok then
        I := Last + 1
      else
      begin
        if S[I] = '+' then
          Y := 1.0
        else
          Y := -1.0;
        Inc(I);
      end;
      if (I > N) or not (S[I] in ['j', 'J']) then
        goto ParseError;
      Inc(I);
    end
    else if (I <= N) and (S[I] in ['j', 'J']) then
    begin
      { <float>j }
      Inc(I);
      Y := Z;
    end
    else
      { <float> }
      X := Z;
  end
  else
  begin
    { not starting with <float>; must be <sign>j or j }
    if (I <= N) and (S[I] in ['+', '-']) then
    begin
      if S[I] = '+' then
        Y := 1.0
      else
        Y := -1.0;
      Inc(I);
    end
    else
      Y := 1.0;
    if (I > N) or not (S[I] in ['j', 'J']) then
      goto ParseError;
    Inc(I);
  end;
  { trailing whitespace and the closing bracket }
  while (I <= N) and IsCSpace(S[I]) do
    Inc(I);
  if GotBracket then
  begin
    if (I > N) or (S[I] <> ')') then
      goto ParseError;
    Inc(I);
    while (I <= N) and IsCSpace(S[I]) do
      Inc(I);
  end;
  { we should now be at the end of the string }
  if I <= N then
    goto ParseError;
  Result := NewComplex(X, Y);
  Exit;
  ParseError:
  raise ValueErr('complex() arg is a malformed string');
end;

{ complex_subtype_from_string }
function ComplexFromString(T: TVmType; O: TVmObj): TRef;
var
  Repr: string;
  R: TRef;
begin
  if not (O is TVmStr) then
    raise TypeErr('complex() argument must be a string or a number, ' +
      'not ''' + O.Typ.Name + '''');
  Repr := StringX.PythonReprStr(TVmStr(O).S);
  R := ComplexFromInner(CutUnderscores(TransformToAscii(TVmStr(O).S),
    'complex', Repr));
  if T <> tyComplex then
    R := NewComplexOf(T, TVmComplex(Ob(R)).Re, TVmComplex(Ob(R)).Im);
  Result := R;
end;

{ try_complex_special_method: the __complex__ method of O, called;
  nil when there is none }
function TryComplexMethod(O: TVmObj): TRef;
var
  F, R: TRef;
begin
  F := VmCore.LookupSpecial(O, '__complex__');
  if F = nil then
    Exit(nil);
  R := VmCore.Call0(Ob(F));
  if not (Ob(R) is TVmComplex) then
    raise TypeErr('__complex__ returned non-complex (type ' +
      Ob(R).Typ.Name + ')');
  if Ob(R).Typ <> tyComplex then
    WarnDeprecation('__complex__ returned non-complex (type ' +
      Ob(R).Typ.Name + ').  The ability to return an instance of a ' +
      'strict subclass of complex is deprecated, and may be removed ' +
      'in a future version of Python.');
  Result := R;
end;

{ complex_new_impl }
function ComplexNew(T: TVmType; const A: TArgs): TRef;
var
  Args: TObjs;
  R, I: TVmObj;
  CR, CI, CrImag, CiImag: Double;
  CrIsComplex, CiIsComplex: Boolean;
  RR: TRef;
begin
  Args := VmCore.ParseKw('complex', A, ['real', 'imag'], 0, 0, 2);
  R := Args[0];
  I := Args[1];
  if R = nil then
    R := Ob(VmCore.NewInt(0));
  { a single exact complex argument is returned as it is }
  if (R.Typ = tyComplex) and (I = nil) and (T = tyComplex) then
  begin
    Result := R;
    Exit;
  end;
  if IsStr(R) then
  begin
    if I <> nil then
      raise TypeErr('complex() can''t take second arg if first is a ' +
        'string');
    Exit(ComplexFromString(T, R));
  end;
  if (I <> nil) and IsStr(I) then
    raise TypeErr('complex() second arg can''t be a string');
  RR := TryComplexMethod(R);
  if RR <> nil then
    R := Ob(RR);
  { the first argument must be a number }
  if (R.Typ.S[nbFloat] = nil) and (R.Typ.S[nbIndex] = nil) and
    not (R is TVmComplex) then
    raise TypeErr('complex() first argument must be a string or a ' +
      'number, not ''' + R.Typ.Name + '''');
  if I <> nil then
    if (I.Typ.S[nbFloat] = nil) and (I.Typ.S[nbIndex] = nil) and
      not (I is TVmComplex) then
      raise TypeErr('complex() second argument must be a number, not ' +
        '''' + I.Typ.Name + '''');
  { the real part }
  CrIsComplex := R is TVmComplex;
  if CrIsComplex then
  begin
    CR := TVmComplex(R).Re;
    CrImag := TVmComplex(R).Im;
  end
  else
  begin
    RR := NumberFloat(R);
    CR := TVmFloat(Ob(RR)).V;
    CrImag := 0.0;
  end;
  { the imaginary part }
  CiIsComplex := False;
  CiImag := 0.0;
  if I = nil then
    CI := CrImag
  else if I is TVmComplex then
  begin
    CI := TVmComplex(I).Re;
    CiImag := TVmComplex(I).Im;
    CiIsComplex := True;
  end
  else
  begin
    RR := NumberFloat(I);
    CI := TVmFloat(Ob(RR)).V;
  end;
  { the correction when the parts were not real numbers }
  if CiIsComplex then
    CR := CR - CiImag;
  if CrIsComplex and (I <> nil) then
    CI := CI + CrImag;
  Result := NewComplexOf(T, CR, CI);
end;

{ ---- the methods of complex ---- }

function ComplexConjugateM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewComplex(TVmComplex(S).Re, -TVmComplex(S).Im);
end;

function ComplexComplexM(S: TVmObj; const A: TArgs): TRef;
begin
  if S.Typ = tyComplex then
    Result := S
  else
    Result := NewComplex(TVmComplex(S).Re, TVmComplex(S).Im);
end;

function ComplexGetnewargsM(S: TVmObj; const A: TArgs): TRef;
var
  R1, R2: TRef;
begin
  R1 := VmCore.NewFloat(TVmComplex(S).Re);
  R2 := VmCore.NewFloat(TVmComplex(S).Im);
  Result := VmCore.Tuple2(Ob(R1), Ob(R2));
end;

function ComplexFormatM(S: TVmObj; const A: TArgs): TRef;
var
  Spec: string;
begin
  if not IsStr(A.Arg(0)) then
    raise TypeErr('__format__() argument must be str, not ' +
      A.Arg(0).Typ.Name);
  Spec := SOf(A.Arg(0));
  if Spec = '' then
    { _PyComplex_FormatAdvancedWriter: always str(obj), so a subclass
      with __str__ is asked }
    Exit(VmCore.Str(S));
  if FormatComplexHook = nil then
    raise SystemErr('not written');
  Result := VmCore.NewStr(FormatComplexHook(S, Spec));
end;

function ComplexGetReal(S: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(TVmComplex(S).Re);
end;

function ComplexGetImag(S: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(TVmComplex(S).Im);
end;

procedure InitComplex;
var
  T: TVmType;
begin
  T := VmCore.NewStatic('complex', nil, TVmComplex, [tfBase]);
  tyComplex := T;
  T.BasicSize := 32;
  T.Flags := T.Flags - [tfGC];
  T.S[sRepr] := @ComplexRepr;
  T.S[sStr] := @ComplexRepr;
  T.S[sHash] := @ComplexHash;
  T.S[sRich] := @ComplexRich;
  T.S[nbBool] := @ComplexBool;
  T.S[nbAdd] := @ComplexAdd;
  T.S[nbSub] := @ComplexSub;
  T.S[nbMul] := @ComplexMul;
  T.S[nbTrueDiv] := @ComplexDiv;
  T.S[nbPow] := @ComplexPow;
  T.S[nbNeg] := @ComplexNeg;
  T.S[nbPos] := @ComplexPos;
  T.S[nbAbs] := @ComplexAbs;
  T.S[sNew] := @ComplexNew;
  VmCore.AddMethod(T, 'conjugate', @ComplexConjugateM, mkNoArgs);
  VmCore.AddMethod(T, '__complex__', @ComplexComplexM, mkNoArgs);
  VmCore.AddMethod(T, '__getnewargs__', @ComplexGetnewargsM, mkNoArgs);
  VmCore.AddMethod(T, '__format__', @ComplexFormatM, mkOne);
  VmCore.AddGet(T, 'real', @ComplexGetReal, nil, True);
  VmCore.AddGet(T, 'imag', @ComplexGetImag, nil, True);
  T.Doc := 'complex(real=0, imag=0)'#10'--'#10#10 +
    'Create a complex number from a string or numbers.'#10#10 +
    'If a string is given, parse it as a complex number.'#10 +
    'If a single number is given, convert it to a complex number.'#10 +
    'If the ''real'' or ''imag'' arguments are given, create a complex ' +
    'number'#10'with the specified real and imaginary components.';
  VmCore.ReadyType(T);
end;

{ nb_float of int: PyLong_AsDouble, with its OverflowError }
function IntFloat(A: TVmObj): TRef;
begin
  Result := VmCore.NewFloat(LongAsDouble(A));
end;

{ ---- bool, a subtype of int ---- }

function BoolRepr(S: TVmObj): TRef;
begin
  if S = TrueO then
    Result := VmCore.Intern('True')
  else
    Result := VmCore.Intern('False');
end;

function BoolNew(T: TVmType; const A: TArgs): TRef;
begin
  VmCore.CheckPos('bool', A, 0, 1);
  if A.N = 0 then
    Exit(FalseO);
  if VmCore.Truth(A.Arg(0)) then
    Result := TrueO
  else
    Result := FalseO;
end;

{ bool_and/or/xor: bool only when both operands are exactly bool }
function BoolAnd(A, B: TVmObj): TRef;
begin
  if (A.Typ <> tyBool) or (B.Typ <> tyBool) then
    Exit(IntAnd(A, B));
  Result := VmCore.NewBool((A = TrueO) and (B = TrueO));
end;

function BoolOr(A, B: TVmObj): TRef;
begin
  if (A.Typ <> tyBool) or (B.Typ <> tyBool) then
    Exit(IntOr(A, B));
  Result := VmCore.NewBool((A = TrueO) or (B = TrueO));
end;

function BoolXor(A, B: TVmObj): TRef;
begin
  if (A.Typ <> tyBool) or (B.Typ <> tyBool) then
    Exit(IntXor(A, B));
  Result := VmCore.NewBool((A = TrueO) <> (B = TrueO));
end;

function BoolInvert(A: TVmObj): TRef;
begin
  WarnDeprecation('Bitwise inversion ''~'' on bool is deprecated and will ' +
    'be removed in Python 3.16. This returns the bitwise inversion of ' +
    'the underlying int object and is usually not what you expect from ' +
    'negating a bool. Use the ''not'' operator for boolean negation or ' +
    '~int(x) if you really want the bitwise inversion of the underlying ' +
    'int.');
  Result := IntInvert(A);
end;

procedure InitBool;
var
  T: TVmType;
begin
  T := tyBool;
  T.S[sRepr] := @BoolRepr;
  T.S[sNew] := @BoolNew;
  T.S[nbAnd] := @BoolAnd;
  T.S[nbOr] := @BoolOr;
  T.S[nbXor] := @BoolXor;
  T.S[nbInvert] := @BoolInvert;
  T.Doc := 'bool(x) -> bool'#10#10 +
    'Returns True when the argument x is true, False otherwise.'#10 +
    'The builtins True and False are the only two instances of the class ' +
    'bool.'#10 +
    'The class bool is a subclass of the class int, and cannot be ' +
    'subclassed.';
  VmCore.ReadyType(T);
end;

procedure InitInt;
var
  T: TVmType;
begin
  T := tyInt;
  T.S[sRepr] := @IntRepr;
  T.S[sHash] := @IntHash;
  T.S[sRich] := @IntRich;
  T.S[nbBool] := @IntBool;
  T.S[nbAdd] := @IntAdd;
  T.S[nbSub] := @IntSub;
  T.S[nbMul] := @IntMul;
  T.S[nbNeg] := @IntNeg;
  T.S[nbPos] := @IntLong;
  T.S[nbAbs] := @IntAbs;
  T.S[nbInvert] := @IntInvert;
  T.S[nbAnd] := @IntAnd;
  T.S[nbOr] := @IntOr;
  T.S[nbXor] := @IntXor;
  T.S[nbLsh] := @IntLsh;
  T.S[nbRsh] := @IntRsh;
  T.S[nbMod] := @IntMod;
  T.S[nbFloorDiv] := @IntFloorDiv;
  T.S[nbTrueDiv] := @IntTrueDivide;
  T.S[nbDivmod] := @IntDivModSlot;
  T.S[nbPow] := @IntPow;
  T.S[nbFloat] := @IntFloat;
  T.S[nbInt] := @IntLong;
  T.S[nbIndex] := @IntLong;
  T.S[sNew] := @IntNew;
  VmCore.AddMethod(T, 'conjugate', @IntConjugate, mkNoArgs);
  VmCore.AddMethod(T, '__trunc__', @IntConjugate, mkNoArgs);
  VmCore.AddMethod(T, '__floor__', @IntConjugate, mkNoArgs);
  VmCore.AddMethod(T, '__ceil__', @IntConjugate, mkNoArgs);
  VmCore.AddMethod(T, 'is_integer', @IntIsInteger, mkNoArgs);
  VmCore.AddMethod(T, '__format__', @IntFormat, mkOne);
  VmCore.AddGet(T, 'real', @IntGetReal);
  VmCore.AddGet(T, 'imag', @IntGetImag);
  VmCore.AddGet(T, 'numerator', @IntGetNumerator);
  VmCore.AddGet(T, 'denominator', @IntGetDenominator);
  VmCore.AddMethod(T, 'bit_length', @IntBitLength, mkNoArgs);
  VmCore.AddMethod(T, 'bit_count', @IntBitCount, mkNoArgs);
  VmCore.AddMethod(T, 'as_integer_ratio', @IntAsIntegerRatio, mkNoArgs);
  VmCore.AddMethod(T, 'to_bytes', @IntToBytes, mkAny);
  VmCore.AddClassMethod(T, 'from_bytes', @IntFromBytes, mkAny);
  VmCore.AddMethod(T, '__round__', @IntRound, mkAny);
  VmCore.AddMethod(T, '__sizeof__', @IntSizeof, mkNoArgs);
  VmCore.AddMethod(T, '__getnewargs__', @IntGetnewargs, mkNoArgs);
  T.Doc := 'int([x]) -> integer'#10 +
    'int(x, base=10) -> integer'#10#10 +
    'Convert a number or string to an integer, or return 0 if no arguments'#10 +
    'are given.  If x is a number, return x.__int__().  For floating-' +
    'point'#10 +
    'numbers, this truncates towards zero.'#10#10 +
    'If x is not a number or if base is given, then x must be a string,'#10 +
    'bytes, or bytearray instance representing an integer literal in the'#10 +
    'given base.  The literal can be preceded by ''+'' or ''-'' and be ' +
    'surrounded'#10 +
    'by whitespace.  The base defaults to 10.  Valid bases are 0 and 2-' +
    '36.'#10 +
    'Base 0 means to interpret the base from the string as an integer ' +
    'literal.'#10 +
    '>>> int(''0b100'', base=0)'#10 +
    '4';
  VmCore.ReadyType(T);
end;

procedure InitNum;
begin
  { FPC 3.2.2 on x86_64-Darwin starts with the processor exceptions
    unmasked, so a comparison with a NaN raises EInvalidOp and an
    overflowing operation can raise EOverflow, where CPython needs
    the IEEE results (a NaN compares false, an overflow gives inf).
    Mask them here; the explicit errors of MathX are Pascal
    exceptions and are not affected. }
  SetExceptionMask(GetExceptionMask + [exInvalidOp, exDenormalized,
    exZeroDivide, exOverflow, exUnderflow, exPrecision]);
  InitInt;
  InitBool;
  InitFloat;
  InitComplex;
end;

end.
