program test_CMath;

{ Console test runner for CMath. Expected values are recorded from
  real CPython 3.12 (cmath module) by src/cmath_goldens.py into
  cmath_goldens.inc: every argument in CPython's
  Lib/test/cmath_testcases.txt, a special/boundary value grid for
  each function, random arguments, and phase/polar/rect/abs/
  isclose/log-with-base/division cases.

  Comparison follows CPython's test_cmath.rAssertAlmostEqual: NaN
  matches NaN, infinities must be equal, zeros must have the same
  sign, other values must agree within max(5e-323, 2e-15*|expected|)
  (2e-15 absolute for the real part of log and log10, as test_cmath
  does). Results of a complex quotient (log with a base, division)
  and a power (there times the size of the exponent)
  use 2e-15*|expected| as the absolute bound for both parts: the
  quotient's error is bounded relative to its modulus, not
  per component, and the libm here is fdlibm rather than glibc. Errors must match class and message exactly. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, CMath;

{$I cmath_goldens.inc}

var
  PassCount, FailCount: Integer;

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

function FromHex(const H: string): Double;
var
  B: QWord;
begin
  B := StrToQWord('$' + H);
  Move(B, Result, SizeOf(Result));
end;

function ToHex(X: Double): string;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := LowerCase(IntToHex(B, 16));
end;

function IsNanBits(X: Double): Boolean;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := (B and $7FFFFFFFFFFFFFFF) > $7FF0000000000000;
end;

function IsInfBits(X: Double): Boolean;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := (B and $7FFFFFFFFFFFFFFF) = $7FF0000000000000;
end;

function SignOf(X: Double): Boolean;
var
  B: QWord;
begin
  Move(X, B, SizeOf(B));
  Result := (B shr 63) = 1;
end;

{ test_cmath.rAssertAlmostEqual(expected, got) }
function AlmostEqual(A, B: Double; AbsErr: Double): Boolean;
begin
  if IsNanBits(A) then
    Exit(IsNanBits(B));
  if IsNanBits(B) then
    Exit(False);
  if IsInfBits(A) or IsInfBits(B) then
    Exit(ToHex(A) = ToHex(B));
  if (A = 0.0) and (B = 0.0) then
    Exit(SignOf(A) = SignOf(B));
  Result := Abs(B - A) <= Max(AbsErr, 2e-15 * Abs(A));
end;

function ErrName(E: Exception): string;
begin
  if E is ECMathValueError then
    Result := 'ValueError'
  else if E is ECMathOverflowError then
    Result := 'OverflowError'
  else if E is ECMathZeroDivisionError then
    Result := 'ZeroDivisionError'
  else
    Result := E.ClassName;
end;

function BoolOut(B: Boolean): string;
begin
  if B then
    Result := 'B:1'
  else
    Result := 'B:0';
end;

{ Runs one case; Kind is 'R' with Re/Im set, or the full outcome
  string otherwise. }
procedure RunCase(const Func: string; const A: array of Double;
  out Kind: string; out Re, Im: Double; out HasIm: Boolean);
var
  Z, R: TComplex;
  P: TPolar;
begin
  Re := 0;
  Im := 0;
  HasIm := True;
  Kind := 'R';
  Z := ComplexFrom(A[0], A[1]);
  try
    if Func = 'acos' then R := CAcos(Z)
    else if Func = 'acosh' then R := CAcosh(Z)
    else if Func = 'asin' then R := CAsin(Z)
    else if Func = 'asinh' then R := CAsinh(Z)
    else if Func = 'atan' then R := CAtan(Z)
    else if Func = 'atanh' then R := CAtanh(Z)
    else if Func = 'cos' then R := CCos(Z)
    else if Func = 'cosh' then R := CCosh(Z)
    else if Func = 'exp' then R := CExp(Z)
    else if Func = 'log' then R := CLog(Z)
    else if Func = 'log10' then R := CLog10(Z)
    else if Func = 'sin' then R := CSin(Z)
    else if Func = 'sinh' then R := CSinh(Z)
    else if Func = 'sqrt' then R := CSqrt(Z)
    else if Func = 'tan' then R := CTan(Z)
    else if Func = 'tanh' then R := CTanh(Z)
    else if Func = 'rect' then R := CRect(A[0], A[1])
    else if Func = 'logbase' then
      R := CLog(Z, ComplexFrom(A[2], A[3]))
    else if Func = 'div' then
      R := CDiv(Z, ComplexFrom(A[2], A[3]))
    else if Func = 'pow' then
      R := CMath.CPow(Z, CMath.ComplexFrom(A[2], A[3]))
    else if Func = 'polar' then
    begin
      P := CPolar(Z);
      R := ComplexFrom(P.R, P.Theta);
    end
    else if Func = 'phase' then
    begin
      R := ComplexFrom(CPhase(Z), 0);
      HasIm := False;
    end
    else if Func = 'abs' then
    begin
      R := ComplexFrom(CAbs(Z), 0);
      HasIm := False;
    end
    else if Func = 'isnan' then
      Kind := BoolOut(CIsNan(Z))
    else if Func = 'isinf' then
      Kind := BoolOut(CIsInf(Z))
    else if Func = 'isfinite' then
      Kind := BoolOut(CIsFinite(Z))
    else if Func = 'isclose' then
      Kind := BoolOut(CIsClose(Z, ComplexFrom(A[2], A[3]), A[4], A[5]))
    else
      Kind := 'unknown function';
    Re := R.Re;
    Im := R.Im;
  except
    on E: Exception do
      Kind := 'E:' + ErrName(E) + ':' + StringReplace(E.Message, ' ', '_',
        [rfReplaceAll]);
  end;
end;

procedure CheckGoldens;
var
  I, J: Integer;
  Parts: TStringArray;
  Args: array[0..5] of Double;
  Kind, Expect, ERe, EIm: string;
  Re, Im, AbsRe, AbsIm: Double;
  HasIm, Ok: Boolean;
  P: Integer;
  Mask: TFPUExceptionMask;
begin
  for I := 0 to CMathCaseCount - 1 do
  begin
    Parts := CMathCases[I].Split([' ']);
    for J := 0 to 5 do
      Args[J] := 0.0;
    for J := 1 to High(Parts) - 1 do
      Args[J - 1] := FromHex(Parts[J]);
    Expect := Parts[High(Parts)];
    RunCase(Parts[0], Args, Kind, Re, Im, HasIm);
    if Copy(Expect, 1, 2) <> 'R:' then
    begin
      Check(Kind = Expect, Format('case %d %s: expected %s, got %s',
        [I, CMathCases[I], Expect, Kind]));
      Continue;
    end;
    if Kind <> 'R' then
    begin
      Check(False, Format('case %d %s: expected %s, got %s',
        [I, CMathCases[I], Expect, Kind]));
      Continue;
    end;
    P := Pos(',', Expect);
    ERe := Copy(Expect, 3, P - 3);
    EIm := Copy(Expect, P + 1, MaxInt);
    if (Parts[0] = 'log') or (Parts[0] = 'log10') or (Parts[0] = 'logbase') then
      AbsRe := 2e-15
    else
      AbsRe := 5e-323;
    AbsIm := 5e-323;
    if ((Parts[0] = 'logbase') or (Parts[0] = 'div') or
      (Parts[0] = 'pow')) and
      not (IsNanBits(FromHex(ERe)) or IsInfBits(FromHex(ERe)) or
      IsNanBits(FromHex(EIm)) or IsInfBits(FromHex(EIm))) then
    begin
      { the bounds can be too small or too large for a number }
      Mask := GetExceptionMask;
      SetExceptionMask([Low(TFPUException)..High(TFPUException)]);
      AbsRe := Max(5e-323, 2e-15 * Hypot(FromHex(ERe), FromHex(EIm)));
      { an error of the angle grows with the exponent }
      if Parts[0] = 'pow' then
        AbsRe := AbsRe * Max(1.0, 4.0 * (Abs(Args[2]) + Abs(Args[3])));
      AbsIm := AbsRe;
      ClearExceptions(False);
      SetExceptionMask(Mask);
    end;
    Ok := AlmostEqual(FromHex(ERe), Re, AbsRe);
    if HasIm and (EIm <> '') then
      Ok := Ok and AlmostEqual(FromHex(EIm), Im, AbsIm);
    Check(Ok, Format('case %d %s: got %s,%s (%g, %g)',
      [I, CMathCases[I], ToHex(Re), ToHex(Im), Re, Im]));
  end;
end;

procedure CheckConstants;
var
  Mask: TFPUExceptionMask;
begin
  Check(ToHex(CMathPi) = '400921fb54442d18', 'cmath.pi');
  Check(ToHex(CMathE) = '4005bf0a8b145769', 'cmath.e');
  Check(ToHex(CMathTau) = '401921fb54442d18', 'cmath.tau');
  Check(ToHex(CMathInf) = '7ff0000000000000', 'cmath.inf');
  Check(IsNanBits(CMathNan) and not SignOf(CMathNan), 'cmath.nan');
  Check((ToHex(CMathInfJ.Re) = '0000000000000000') and
    (ToHex(CMathInfJ.Im) = '7ff0000000000000'), 'cmath.infj');
  Check((ToHex(CMathNanJ.Re) = '0000000000000000') and
    IsNanBits(CMathNanJ.Im), 'cmath.nanj');
  { The caller's FPU exception mask is restored after a call. }
  Mask := GetExceptionMask;
  CSqrt(ComplexFrom(CMathNan, 1.0));
  Check(GetExceptionMask = Mask, 'FPU exception mask restored');
  Check(ToHex(CNeg(ComplexFrom(0.0, 0.0)).Re) = '8000000000000000',
    'negation flips the zero sign');
  Check(ToHex(CConj(ComplexFrom(1.0, 0.0)).Im) = '8000000000000000',
    'conjugate of +0j is -0j');
end;

begin
  PassCount := 0;
  FailCount := 0;
  CheckGoldens;
  CheckConstants;
  WriteLn(Format('%d passed, %d failed.', [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
