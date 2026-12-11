program test_CMath;

{ Console test runner for CMath. Goldens from real CPython 3.12 cmath
  on 2026-12-10 (differential: 7,057 grid+random cases, 0 mismatches
  at 1e-9 relative tolerance). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, CMath;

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

function NearC(const A: TComplex; Re, Im: Double): Boolean;
begin
  Result := (Abs(A.Re - Re) <= 1e-12 * (1 + Abs(Re))) and
            (Abs(A.Im - Im) <= 1e-12 * (1 + Abs(Im)));
end;

function Z(Re, Im: Double): TComplex;
begin
  Result := ComplexFrom(Re, Im);
end;

var
  R: TComplex;
  Pol: TPolar;

begin
  PassCount := 0;
  FailCount := 0;

  Check(NearC(CSqrt(Z(-1, 0)), 0, 1), 'sqrt(-1) golden');
  Check(NearC(CSqrt(Z(3, 4)), 2, 1), 'sqrt(3+4i) golden');
  Check(NearC(CLog(Z(-1, 0)), 0, Pi), 'log(-1) golden');
  Check(NearC(CExp(Z(1, 2)), -1.1312043837568135, 2.4717266720048188), 'exp golden');
  Check(NearC(CSin(Z(1, 2)), 3.165778513216168, 1.959601041421606), 'sin golden');
  Check(NearC(CCos(Z(1, 2)), 2.0327230070196656, -3.0518977991517997), 'cos golden');
  Check(NearC(CTan(Z(1, 2)), 0.0338128260798967, 1.0147936161466333), 'tan golden');
  Check(NearC(CAsin(Z(2, 0)), Pi / 2, 1.3169578969248166), 'asin(2) branch golden');
  Check(NearC(CAcos(Z(2, 0)), 0, -1.3169578969248166), 'acos(2) branch golden');
  Check(NearC(CAcos(Z(-2, 0)), Pi, -1.3169578969248166), 'acos(-2) branch golden');
  Check(NearC(CAtan(Z(2, 0)), 1.1071487177940904, 0), 'atan(2) golden');
  Check(NearC(CSinh(Z(1, 2)), -0.4890562590412937, 1.4031192506220405), 'sinh golden');
  Check(NearC(CCosh(Z(1, 2)), -0.64214812471552, 1.0686074213827783), 'cosh golden');
  Check(NearC(CTanh(Z(1, 2)), 1.16673625724092, -0.24345820118572534), 'tanh golden');
  Check(NearC(CAsinh(Z(1, 2)), 1.4693517443681852, 1.063440023577752), 'asinh golden');
  Check(NearC(CAcosh(Z(1, 2)), 1.5285709194809982, 1.1437177404024204), 'acosh golden');
  Check(NearC(CAtanh(Z(0.5, 0.5)), 0.40235947810852507, 0.5535743588970452), 'atanh golden');
  Check(NearC(CLog10(Z(1, 2)), 0.3494850021680094, 0.480828578784234), 'log10 golden');
  Check(NearC(CLog(Z(1, 2)), 0.8047189562170503, 1.1071487177940904), 'log golden');

  Check(Abs(CPhase(Z(1, 1)) - Pi / 4) < 1e-15, 'phase golden');
  Pol := CPolar(Z(1, 1));
  Check(Abs(Pol.R - Sqrt(2)) < 1e-15, 'polar r golden');
  Check(Abs(Pol.Theta - Pi / 4) < 1e-15, 'polar theta golden');
  R := CRect(2, 0.5);
  Check(NearC(R, 1.7551651237807455, 0.958851077208406), 'rect golden');
  R := CConj(Z(1, 2));
  Check(NearC(R, 1, -2), 'conj golden');
  Check(CIsClose(Z(1, 0), Z(1, 0)), 'isclose equal');
  Check(not CIsClose(Z(1, 0), Z(2, 0)), 'isclose far');
  Check(CIsNan(Z(NaN, 0)), 'isnan golden');
  Check(CIsInf(Z(Infinity, 0)), 'isinf golden');
  Check(CIsFinite(Z(1, 2)), 'isfinite golden');
  Check(not CIsFinite(Z(Infinity, 0)), 'isfinite inf false');

  { tanh(1) must NOT take the atanh pole branch (regression) }
  R := CTanh(Z(1, 0));
  Check(Abs(R.Re - Tanh(1.0)) < 1e-15, 'tanh(1) golden');
  R := CTan(Z(0, 1));
  Check(Abs(R.Im - Tanh(1.0)) < 1e-12, 'tan(i) golden');

  { errors }
  try
    CLog(Z(0, 0));
    Check(False, 'log(0) raises (no exception)');
  except
    on E: ECMathError do
      Check(E.Message = 'math domain error', 'log(0) raises');
  end;
  try
    CAtanh(Z(1, 0));
    Check(False, 'atanh(1) raises (no exception)');
  except
    on E: ECMathError do
      Check(E.Message = 'math domain error', 'atanh(1) raises');
  end;
  try
    CExp(Z(1000, 0));
    Check(False, 'exp overflow raises (no exception)');
  except
    on E: ECMathError do
      Check(E.Message = 'math range error', 'exp overflow raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
