program test_DecimalX;

{ Console test runner for the DecimalX unit.
  Golden values were generated from real CPython 3.12 (decimal) on
  2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, DecimalX;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function D(const S: string): TDecimal;
begin
  Result := DecimalFromString(S);
end;

var
  Ctx10: TDecimalContext;

begin
  PassCount := 0;
  FailCount := 0;

  // === Construction / formatting goldens ===

  CheckStr('1.20', DecimalToString(D('1.20')), 'str 1.20 golden');
  CheckStr('0.00', DecimalToString(D('0.00')), 'str 0.00 golden');
  CheckStr('100', DecimalToString(D('100')), 'str 100 golden');
  CheckStr('1E+2', DecimalToString(D('1E+2')), 'str 1E+2 golden');
  CheckStr('1E+16', DecimalToString(D('1E+16')), 'str 1E+16 golden');
  CheckStr('0.001', DecimalToString(D('0.001')), 'str 0.001 golden');
  CheckStr('1E-7', DecimalToString(D('1E-7')), 'str 1E-7 golden');
  CheckStr('0.12300', DecimalToString(D('12300e-5')), 'str exp form golden');
  CheckStr('-42', DecimalToString(DecimalFromInt64(-42)), 'from int64 golden');
  CheckStr('0.1000000000000000055511151231257827021181583404541015625',
    DecimalToString(DecimalFromDoubleExact(0.1)), 'from double 0.1 golden');
  CheckStr('0.5', DecimalToString(DecimalFromDoubleExact(0.5)),
    'from double 0.5 golden');

  // === Arithmetic goldens ===

  CheckStr('2.50', DecimalToString(DecimalAdd(D('1.20'), D('1.30'))),
    'add keeps exponent golden');
  CheckStr('1.234567890123456789012345679E+29',
    DecimalToString(DecimalAdd(D('123456789012345678901234567890'),
      D('1'))), 'add prec28 rounding golden');
  CheckStr('0.99', DecimalToString(DecimalSub(D('1.00'), D('0.01'))),
    'sub golden');
  CheckStr('3.600', DecimalToString(DecimalMul(D('1.20'), D('3.0'))),
    'mul golden');
  CheckStr('121932631112635269',
    DecimalToString(DecimalMul(D('123456789'), D('987654321'))),
    'mul big golden');
  CheckStr('0.3333333333333333333333333333',
    DecimalToString(DecimalDiv(D('1'), D('3'))), 'div 1/3 golden');
  CheckStr('3.141592920353982300884955752',
    DecimalToString(DecimalDiv(D('355'), D('113'))), 'div 355/113 golden');
  CheckStr('0.25', DecimalToString(DecimalDiv(D('1.00'), D('4'))),
    'div exact golden');
  Ctx10 := DefaultDecimalContext;
  Ctx10.Prec := 10;
  CheckStr('0.1428571429',
    DecimalToString(DecimalDivCtx(D('1'), D('7'), Ctx10)),
    'div prec=10 golden');

  // === Sqrt goldens ===

  CheckStr('1.414213562373095048801688724',
    DecimalToString(DecimalSqrt(D('2'))), 'sqrt(2) golden');
  CheckStr('2', DecimalToString(DecimalSqrt(D('4'))), 'sqrt(4) golden');
  CheckStr('0.1', DecimalToString(DecimalSqrt(D('0.01'))),
    'sqrt(0.01) golden');
  CheckStr('1.414213562373095048801688724E+50',
    DecimalToString(DecimalSqrt(D('2e100'))), 'sqrt(2e100) golden');

  // === Normalize / quantize / integral goldens ===

  CheckStr('1.23', DecimalToString(DecimalNormalize(D('1.2300'))),
    'normalize golden');
  CheckStr('1E+2', DecimalToString(DecimalNormalize(D('100'))),
    'normalize 100 golden');
  CheckStr('1.23',
    DecimalToString(DecimalQuantize(D('1.2345'), D('0.01'),
      DefaultDecimalContext)), 'quantize golden');
  CheckStr('2',
    DecimalToString(DecimalQuantize(D('2.5'), D('1'),
      DefaultDecimalContext)), 'quantize half-even down golden');
  CheckStr('4',
    DecimalToString(DecimalQuantize(D('3.5'), D('1'),
      DefaultDecimalContext)), 'quantize half-even up golden');
  CheckStr('2',
    DecimalToString(DecimalToIntegral(D('2.5'), drHalfEven)),
    'to_integral half-even golden');
  CheckStr('-2',
    DecimalToString(DecimalToIntegral(D('-2.9'), drDown)),
    'to_integral down golden');
  CheckStr('-2', DecimalToString(DecimalTrunc(D('-2.9'))),
    'trunc golden');

  // === Compare goldens ===

  Check(DecimalEqual(D('1.0'), D('1.00')), 'equal across exponents golden');
  Check(DecimalCompare(D('-1'), D('0')) = -1, 'compare sign golden');
  Check(DecimalCompare(D('1.20'), D('1.19')) = 1, 'compare magnitude golden');

  // === Rounding-mode goldens (CPython 3.12 decimal, 2026-12-10) ===

  Ctx10 := DefaultDecimalContext;
  Ctx10.Rounding := drHalfUp;
  CheckStr('3', DecimalToString(DecimalQuantize(D('2.5'), D('1'), Ctx10)),
    'quantize half-up golden');
  CheckStr('-3', DecimalToString(DecimalQuantize(D('-2.5'), D('1'), Ctx10)),
    'quantize half-up negative golden');
  Ctx10.Rounding := drHalfDown;
  CheckStr('2', DecimalToString(DecimalQuantize(D('2.5'), D('1'), Ctx10)),
    'quantize half-down golden');
  Ctx10.Rounding := drFloor;
  CheckStr('2', DecimalToString(DecimalQuantize(D('2.9'), D('1'), Ctx10)),
    'quantize floor golden');
  CheckStr('-3', DecimalToString(DecimalQuantize(D('-2.1'), D('1'), Ctx10)),
    'quantize floor negative golden');
  Ctx10.Rounding := drCeiling;
  CheckStr('-2', DecimalToString(DecimalQuantize(D('-2.9'), D('1'), Ctx10)),
    'quantize ceiling negative golden');
  Ctx10.Rounding := drDown;
  CheckStr('2', DecimalToString(DecimalQuantize(D('2.1'), D('1'), Ctx10)),
    'quantize down golden');
  Ctx10.Rounding := drUp;
  CheckStr('3', DecimalToString(DecimalQuantize(D('2.1'), D('1'), Ctx10)),
    'quantize up golden');
  Ctx10 := DefaultDecimalContext;
  CheckStr('1.234', DecimalToString(DecimalQuantize(D('1.2345'), D('0.001'), Ctx10)),
    'quantize 1.2345 golden');
  CheckStr('1.236', DecimalToString(DecimalQuantize(D('1.2355'), D('0.001'), Ctx10)),
    'quantize 1.2355 golden');

  Ctx10.Prec := 10;
  Ctx10.Rounding := drDown;
  CheckStr('0.1428571428',
    DecimalToString(DecimalDivCtx(D('1'), D('7'), Ctx10)),
    'div prec=10 down golden');

  CheckStr('-3', DecimalToString(DecimalToIntegral(D('-2.5'), drHalfUp)),
    'to_integral half-up golden');
  CheckStr('2', DecimalToString(DecimalToIntegral(D('2.9'), drDown)),
    'to_integral down golden 2');
  CheckStr('-2', DecimalToString(DecimalToIntegral(D('-2.1'), drCeiling)),
    'to_integral ceiling golden');
  CheckStr('2', DecimalToString(DecimalToIntegral(D('2.9'), drFloor)),
    'to_integral floor golden');
  CheckStr('-2', DecimalToString(DecimalToIntegral(D('-2.9'), drCeiling)),
    'to_integral ceiling negative golden');

  CheckStr('0', DecimalToString(DecimalNormalize(D('0.00'))),
    'normalize zero golden');
  Ctx10 := DefaultDecimalContext;
  Ctx10.Prec := 10;
  CheckStr('1.414213562', DecimalToString(DecimalSqrtCtx(D('2'), Ctx10)),
    'sqrt prec=10 golden');
  CheckStr('0.0000123', DecimalToString(D('0.0000123')), 'str small golden');
  CheckStr('0.00012300', DecimalToString(D('1.2300E-4')), 'str small exp golden');
  CheckStr('-1.5', DecimalToString(DecimalNeg(D('1.5'))), 'neg golden');
  CheckStr('1.5', DecimalToString(DecimalAbs(D('-1.5'))), 'abs golden');
  Check(DecimalSign(D('-1')) = -1, 'sign negative golden');
  Check(DecimalSign(D('0.00')) = 0, 'sign zero golden');
  Check(Abs(DecimalToDouble(D('1.5')) - 1.5) < 1e-15, 'to_double golden');

  // === Errors ===

  try
    DecimalFromString('abc');
    Check(False, 'bad literal raises (no exception)');
  except
    on E: EDecimalError do
      Check(True, 'bad literal raises');
  end;
  try
    DecimalDiv(D('1'), D('0'));
    Check(False, 'div by zero raises (no exception)');
  except
    on E: EDecimalError do
      Check(E.Message = 'division by zero', 'div by zero raises');
  end;
  try
    DecimalSqrt(D('-1'));
    Check(False, 'sqrt negative raises (no exception)');
  except
    on E: EDecimalError do
      Check(True, 'sqrt negative raises');
  end;
  try
    DecimalQuantize(D('123456789012345678901234567890'), D('1'),
      DefaultDecimalContext);
    Check(False, 'quantize too many digits raises (no exception)');
  except
    on E: EDecimalError do
      Check(True, 'quantize too many digits raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
