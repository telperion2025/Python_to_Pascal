program test_DecimalX;

{ Test runner for DecimalX (translation of CPython 3.12 Lib/_pydecimal.py).

  The goldens in decimal_goldens.inc are 9000 operations recorded from
  real CPython 3.12.13 by src/decimal_goldens.py: each runs in its own
  context (random precision, rounding, limits, capitals, clamp, traps)
  and records the result and the flags the context collected, or the
  exception raised. The scenario checks below cover the API pieces the
  generator does not drive (thread contexts, localcontext, operator
  overloads with Int64, locale formatting, tuples, Fractions).

  DECCASE=<n> runs one golden case. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, BigNum, Fractions, Json, DecimalX;

{$I decimal_goldens.inc}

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

function Split(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

{ float() of the generator's float literals }
function PF(const S: string): Double;
begin
  if S = 'nan' then
    Result := NaN
  else if S = 'inf' then
    Result := Infinity
  else if S = '-inf' then
    Result := -Infinity
  else
    Result := PythonFloatParse(S);
end;

function BoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function FlagsStr(Ctx: TDecimalContext): string;
var
  S: TDecimalSignal;
begin
  Result := '';
  for S := Low(TDecimalSignal) to High(TDecimalSignal) do
    if S in Ctx.Flags then
    begin
      if Result <> '' then
        Result := Result + ',';
      Result := Result + SignalName(S);
    end;
end;

function ParseTraps(const S: string): TDecimalSignals;
var
  Parts: TStringArray;
  I: Integer;
  Sg: TDecimalSignal;
begin
  Result := [];
  if S = '' then
    Exit;
  Parts := Split(S, ',');
  for I := 0 to High(Parts) do
    for Sg := Low(TDecimalSignal) to High(TDecimalSignal) do
      if SignalName(Sg) = Parts[I] then
        Include(Result, Sg);
end;

function D(const S: string): TDecimal;
begin
  Result := Decimal(S);
end;

function TupleStr(const T: TDecimalTuple): string;
var
  I: Integer;
begin
  Result := IntToStr(T.Sign) + '|';
  for I := 0 to High(T.Digits) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + IntToStr(T.Digits[I]);
  end;
  Result := Result + '|';
  if T.ExpMarker <> #0 then
    Result := Result + T.ExpMarker
  else
    Result := Result + IntToStr(T.Exponent);
end;

function RunOp(const Op: string; const A: TStringArray;
  Ctx: TDecimalContext): string;
var
  X, Y, Q, R: TDecimal;
  N, Dn: TBigNum;
  Fr: TFraction;
  Parts: TStringArray;
  Digs: array of Integer;
  I: Integer;
  V: Int64;

  function S(const Z: TDecimal): string;
  begin
    Result := Ctx.ToSciString(Z);
  end;

begin
  { context methods }
  if Op = 'abs' then Exit(S(Ctx.Abs(D(A[0]))));
  if Op = 'copy_abs' then Exit(S(Ctx.CopyAbs(D(A[0]))));
  if Op = 'copy_negate' then Exit(S(Ctx.CopyNegate(D(A[0]))));
  if Op = 'exp' then Exit(S(Ctx.Exp(D(A[0]))));
  if Op = 'is_canonical' then Exit(BoolStr(Ctx.IsCanonical(D(A[0]))));
  if Op = 'is_finite' then Exit(BoolStr(Ctx.IsFinite(D(A[0]))));
  if Op = 'is_infinite' then Exit(BoolStr(Ctx.IsInfinite(D(A[0]))));
  if Op = 'is_nan' then Exit(BoolStr(Ctx.IsNaN(D(A[0]))));
  if Op = 'is_normal' then Exit(BoolStr(Ctx.IsNormal(D(A[0]))));
  if Op = 'is_qnan' then Exit(BoolStr(Ctx.IsQNaN(D(A[0]))));
  if Op = 'is_signed' then Exit(BoolStr(Ctx.IsSigned(D(A[0]))));
  if Op = 'is_snan' then Exit(BoolStr(Ctx.IsSNaN(D(A[0]))));
  if Op = 'is_subnormal' then Exit(BoolStr(Ctx.IsSubnormal(D(A[0]))));
  if Op = 'is_zero' then Exit(BoolStr(Ctx.IsZero(D(A[0]))));
  if Op = 'ln' then Exit(S(Ctx.Ln(D(A[0]))));
  if Op = 'log10' then Exit(S(Ctx.Log10(D(A[0]))));
  if Op = 'logb' then Exit(S(Ctx.Logb(D(A[0]))));
  if Op = 'logical_invert' then Exit(S(Ctx.LogicalInvert(D(A[0]))));
  if Op = 'minus' then Exit(S(Ctx.Minus(D(A[0]))));
  if Op = 'next_minus' then Exit(S(Ctx.NextMinus(D(A[0]))));
  if Op = 'next_plus' then Exit(S(Ctx.NextPlus(D(A[0]))));
  if Op = 'normalize' then Exit(S(Ctx.Normalize(D(A[0]))));
  if Op = 'number_class' then Exit(Ctx.NumberClass(D(A[0])));
  if Op = 'plus' then Exit(S(Ctx.Plus(D(A[0]))));
  if Op = 'sqrt' then Exit(S(Ctx.Sqrt(D(A[0]))));
  if Op = 'to_eng_string' then Exit(Ctx.ToEngString(D(A[0])));
  if Op = 'to_sci_string' then Exit(Ctx.ToSciString(D(A[0])));
  if Op = 'to_integral_exact' then Exit(S(Ctx.ToIntegralExact(D(A[0]))));
  if Op = 'to_integral_value' then Exit(S(Ctx.ToIntegralValue(D(A[0]))));
  if Op = 'add' then Exit(S(Ctx.Add(D(A[0]), D(A[1]))));
  if Op = 'compare' then Exit(S(Ctx.Compare(D(A[0]), D(A[1]))));
  if Op = 'compare_signal' then Exit(S(Ctx.CompareSignal(D(A[0]), D(A[1]))));
  if Op = 'compare_total' then Exit(S(Ctx.CompareTotal(D(A[0]), D(A[1]))));
  if Op = 'compare_total_mag' then
    Exit(S(Ctx.CompareTotalMag(D(A[0]), D(A[1]))));
  if Op = 'copy_sign' then Exit(S(Ctx.CopySign(D(A[0]), D(A[1]))));
  if Op = 'divide' then Exit(S(Ctx.Divide(D(A[0]), D(A[1]))));
  if Op = 'divide_int' then Exit(S(Ctx.DivideInt(D(A[0]), D(A[1]))));
  if Op = 'divmod' then
  begin
    Ctx.DivMod(D(A[0]), D(A[1]), Q, R);
    Exit(S(Q) + '|' + S(R));
  end;
  if Op = 'logical_and' then Exit(S(Ctx.LogicalAnd(D(A[0]), D(A[1]))));
  if Op = 'logical_or' then Exit(S(Ctx.LogicalOr(D(A[0]), D(A[1]))));
  if Op = 'logical_xor' then Exit(S(Ctx.LogicalXor(D(A[0]), D(A[1]))));
  if Op = 'max' then Exit(S(Ctx.Max(D(A[0]), D(A[1]))));
  if Op = 'max_mag' then Exit(S(Ctx.MaxMag(D(A[0]), D(A[1]))));
  if Op = 'min' then Exit(S(Ctx.Min(D(A[0]), D(A[1]))));
  if Op = 'min_mag' then Exit(S(Ctx.MinMag(D(A[0]), D(A[1]))));
  if Op = 'multiply' then Exit(S(Ctx.Multiply(D(A[0]), D(A[1]))));
  if Op = 'next_toward' then Exit(S(Ctx.NextToward(D(A[0]), D(A[1]))));
  if Op = 'power' then Exit(S(Ctx.Power(D(A[0]), D(A[1]))));
  if Op = 'quantize' then Exit(S(Ctx.Quantize(D(A[0]), D(A[1]))));
  if Op = 'remainder' then Exit(S(Ctx.Remainder(D(A[0]), D(A[1]))));
  if Op = 'remainder_near' then Exit(S(Ctx.RemainderNear(D(A[0]), D(A[1]))));
  if Op = 'rotate' then Exit(S(Ctx.Rotate(D(A[0]), D(A[1]))));
  if Op = 'same_quantum' then Exit(BoolStr(Ctx.SameQuantum(D(A[0]), D(A[1]))));
  if Op = 'scaleb' then Exit(S(Ctx.ScaleB(D(A[0]), D(A[1]))));
  if Op = 'shift' then Exit(S(Ctx.Shift(D(A[0]), D(A[1]))));
  if Op = 'subtract' then Exit(S(Ctx.Subtract(D(A[0]), D(A[1]))));
  if Op = 'fma' then Exit(S(Ctx.Fma(D(A[0]), D(A[1]), D(A[2]))));
  if Op = 'power3' then Exit(S(Ctx.Power(D(A[0]), D(A[1]), D(A[2]))));

  { operators and Decimal methods under the thread context }
  if Op = 'op+' then Exit(S(D(A[0]) + D(A[1])));
  if Op = 'op-' then Exit(S(D(A[0]) - D(A[1])));
  if Op = 'op*' then Exit(S(D(A[0]) * D(A[1])));
  if Op = 'op/' then Exit(S(D(A[0]) / D(A[1])));
  if Op = 'op//' then Exit(S(D(A[0]) div D(A[1])));
  if Op = 'op%' then Exit(S(D(A[0]) mod D(A[1])));
  if Op = 'neg' then Exit(S(-D(A[0])));
  if Op = 'pos' then Exit(S(D(A[0]).Pos));
  if Op = 'abs()' then Exit(S(D(A[0]).AbsValue));
  if Op = 'eq' then Exit(BoolStr(D(A[0]) = D(A[1])));
  if Op = 'ne' then Exit(BoolStr(D(A[0]) <> D(A[1])));
  if Op = 'lt' then Exit(BoolStr(D(A[0]) < D(A[1])));
  if Op = 'le' then Exit(BoolStr(D(A[0]) <= D(A[1])));
  if Op = 'gt' then Exit(BoolStr(D(A[0]) > D(A[1])));
  if Op = 'ge' then Exit(BoolStr(D(A[0]) >= D(A[1])));
  if Op = 'str' then Exit(D(A[0]).ToString);
  if Op = 'repr' then Exit(D(A[0]).Repr);
  if Op = 'eng' then Exit(D(A[0]).ToEngString);
  if Op = 'hash' then
  begin
    X := D(A[0]);
    if X.IsQNaN then
      Exit('qnan');
    Exit(IntToStr(X.Hash));
  end;
  if Op = 'as_tuple' then Exit(TupleStr(D(A[0]).AsTuple));
  if Op = 'as_integer_ratio' then
  begin
    D(A[0]).AsIntegerRatio(N, Dn);
    Exit(BigToString(N) + '/' + BigToString(Dn));
  end;
  if Op = 'int' then Exit(BigToString(D(A[0]).ToBigInt));
  if Op = 'float' then Exit(PythonFloatRepr(D(A[0]).ToFloat));
  if Op = 'round' then Exit(BigToString(D(A[0]).RoundInt));
  if Op = 'floor' then Exit(BigToString(D(A[0]).Floor));
  if Op = 'ceil' then Exit(BigToString(D(A[0]).Ceil));
  if Op = 'adjusted' then Exit(IntToStr(D(A[0]).Adjusted));
  if Op = 'bool' then Exit(BoolStr(D(A[0]).IsTrue));
  if Op = 'format' then Exit(D(A[0]).Format(A[1]));
  if Op = 'decimal' then Exit(S(Decimal(A[0])));
  if Op = 'create_decimal' then Exit(S(Ctx.CreateDecimal(A[0])));
  if Op = 'eqf' then Exit(BoolStr(D(A[0]).EqFloat(PF(A[1]))));
  if Op = 'ltf' then Exit(BoolStr(D(A[0]).LtFloat(PF(A[1]))));
  if Op = 'gef' then Exit(BoolStr(D(A[0]).GeFloat(PF(A[1]))));
  if Op = 'create_decimal_from_float' then
    Exit(S(Ctx.CreateDecimalFromFloat(PF(A[0]))));
  if Op = 'create_decimal_float' then
    Exit(S(Ctx.CreateDecimalFloat(PF(A[0]))));
  if Op = 'from_float' then
    Exit(S(DecimalFromFloat(PF(A[0]))));
  if (Op = 'eqfr') or (Op = 'ltfr') or (Op = 'gefr') then
  begin
    Parts := Split(A[1], '/');
    Fr := FractionBig(BigFromString(Parts[0]), BigFromString(Parts[1]));
    X := D(A[0]);
    if Op = 'eqfr' then Exit(BoolStr(X.EqFraction(Fr)));
    if Op = 'ltfr' then Exit(BoolStr(X.LtFraction(Fr)));
    Exit(BoolStr(X.GeFraction(Fr)));
  end;
  if Op = 'quantize_r' then
    Exit(S(D(A[0]).Quantize(D(A[1]), RoundingFromName(A[2]))));
  if Op = 'to_integral_value_r' then
    Exit(S(D(A[0]).ToIntegralValue(RoundingFromName(A[1]))));
  if Op = 'to_integral_exact_r' then
    Exit(S(D(A[0]).ToIntegralExact(RoundingFromName(A[1]))));
  if Op = 'roundn' then Exit(S(D(A[0]).RoundTo(StrToInt64(A[1]))));
  if Op = 'tuple' then
  begin
    Parts := Split(A[1], ',');
    Digs := nil;
    for I := 0 to High(Parts) do
      if Parts[I] <> '' then
      begin
        SetLength(Digs, Length(Digs) + 1);
        Digs[High(Digs)] := StrToInt(Parts[I]);
      end;
    if TryStrToInt64(A[2], V) then
      Exit(S(DecimalFromTuple(StrToInt(A[0]), Digs, V)));
    Exit(S(DecimalFromTuple(StrToInt(A[0]), Digs, A[2][1])));
  end;
  if Op = 'setattr' then
  begin
    if A[0] = 'rounding' then
      Ctx.RoundingName := A[1]
    else
    begin
      V := StrToInt64(A[1]);
      if A[0] = 'prec' then Ctx.Prec := V
      else if A[0] = 'Emin' then Ctx.Emin := V
      else if A[0] = 'Emax' then Ctx.Emax := V
      else if A[0] = 'capitals' then Ctx.Capitals := V
      else if A[0] = 'clamp' then Ctx.Clamp := V;
    end;
    Exit(Ctx.Repr);
  end;
  raise Exception.Create('unknown op ' + Op);
end;

procedure TestGoldens;
var
  C, Ran, NF: Integer;
  F, Args: TStringArray;
  Ctx, Saved: TDecimalContext;
  Got, Expected, What: string;
  I: Integer;
  T0: TDateTime;
begin
  Ran := 0;
  for C := 0 to DecGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('DECCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('DECCASE')) then
      Continue;
    Inc(Ran);
    F := Split(DecGoldens[C], #1);
    NF := Length(F);
    Args := Copy(F, 8, NF - 10);
    Expected := F[NF - 2] + ' ' + F[NF - 1];
    Ctx := TDecimalContext.CreateFull(StrToInt64(F[1]),
      RoundingFromName(F[2]), StrToInt64(F[3]), StrToInt64(F[4]),
      StrToInt64(F[5]), StrToInt64(F[6]), [], ParseTraps(F[7]));
    Saved := GetContext;
    SetContext(Ctx);
    T0 := Now;
    try
      try
        Got := 'R:' + RunOp(F[0], Args, Ctx);
      except
        on E: EDecimalSignal do
          Got := 'E:' + E.PyName + ':' + E.Message;
        on E: EDecimalPyError do
          Got := 'E:' + E.PyName + ':' + E.Message;
        on E: Exception do
          Got := 'E:Pascal ' + E.ClassName + ':' + E.Message;
      end;
      Got := Got + ' ' + FlagsStr(Ctx);
    finally
      SetContext(Saved);
      Ctx.Free;
    end;
    if (GetEnvironmentVariable('DECTIME') <> '') and
      ((Now - T0) * 86400000 > 20) then
      WriteLn(Format('slow %d %s %.0f ms %s', [C, F[0], (Now - T0) * 86400000,
        StringReplace(DecGoldens[C], #1, ' ', [rfReplaceAll])]));
    What := Format('golden %d %s', [C, F[0]]);
    for I := 0 to High(Args) do
      What := What + ' [' + Args[I] + ']';
    What := What + Format(' prec=%s %s E=%s..%s cap=%s clamp=%s traps=%s',
      [F[1], F[2], F[3], F[4], F[5], F[6], F[7]]);
    CheckStr(Expected, Got, What);
  end;
  WriteLn('golden cases run: ', Ran);
end;

procedure TestScenarios;
var
  C, L, Saved: TDecimalContext;
  X, Y: TDecimal;
  Conv: TDecimalLocaleConv;
  Caught: string;
begin
  { getcontext() is the same object until setcontext() }
  C := GetContext;
  Check(C = GetContext, 'getcontext stable');
  CheckStr('Context(prec=28, rounding=ROUND_HALF_EVEN, Emin=-999999, ' +
    'Emax=999999, capitals=1, clamp=0, flags=[], traps=[DivisionByZero, ' +
    'Overflow, InvalidOperation])', C.Repr, 'default context repr');
  CheckStr('Context(prec=9, rounding=ROUND_HALF_UP, Emin=-999999, ' +
    'Emax=999999, capitals=1, clamp=0, flags=[], traps=[Clamped, ' +
    'DivisionByZero, Overflow, Underflow, InvalidOperation])',
    BasicContext.Repr, 'BasicContext repr');
  CheckStr('Context(prec=9, rounding=ROUND_HALF_EVEN, Emin=-999999, ' +
    'Emax=999999, capitals=1, clamp=0, flags=[], traps=[])',
    ExtendedContext.Repr, 'ExtendedContext repr');

  { localcontext(): changes are undone on exit }
  L := LocalContext;
  try
    L.Prec := 5;
    CheckStr('0.33333', (Decimal(1) / Decimal(3)).ToString,
      'localcontext prec 5');
    Check(GetContext = L, 'localcontext is current');
  finally
    EndLocalContext;
  end;
  CheckStr('0.3333333333333333333333333333',
    (Decimal(1) / Decimal(3)).ToString, 'prec restored after localcontext');
  Check(sigInexact in GetContext.Flags,
    'localcontext flags stay in the copy; outer division flagged');
  GetContext.ClearFlags;

  { setcontext(ExtendedContext) installs a copy }
  Saved := GetContext;
  SetContext(ExtendedContext);
  Check(GetContext <> ExtendedContext, 'setcontext copies template');
  CheckStr('NaN', (Decimal(0) / Decimal(0)).ToString,
    'ExtendedContext 0/0 untrapped');
  CheckStr('Infinity', (Decimal(1) / Decimal(0)).ToString,
    'ExtendedContext 1/0 untrapped');
  Check([sigDivisionByZero, sigInvalidOperation] = GetContext.Flags,
    'ExtendedContext flags');
  Check(ExtendedContext.Flags = [], 'template flags untouched');
  SetContext(Saved);

  { trapped division by zero raises DivisionByZero (a ZeroDivisionError) }
  Caught := '';
  try
    X := Decimal(1) / Decimal(0);
  except
    on E: EDecimalSignal do
    begin
      Caught := E.PyName + ':' + E.Message;
      Check(E.IsZeroDivisionError, 'DivisionByZero is a ZeroDivisionError');
    end;
  end;
  CheckStr('DivisionByZero:x / 0', Caught, 'trapped 1/0');
  GetContext.ClearFlags;

  { Overflow is Inexact and Rounded }
  C := TDecimalContext.CreateFull(3, ROUND_HALF_EVEN, -9, 9, 1, 0, [],
    [sigInexact]);
  try
    Caught := '';
    try
      C.Multiply(Decimal('9E+9'), Decimal(10));
    except
      on E: EDecimalSignal do
      begin
        Caught := E.PyName;
        Check(not E.IsA(sigOverflow), 'Inexact is not Overflow');
        Check(E.IsA(sigInexact), 'Inexact IsA Inexact');
      end;
    end;
    CheckStr('Inexact', Caught, 'overflow traps Inexact first');
  finally
    C.Free;
  end;

  { int operands through the implicit conversion }
  X := 7;
  Y := X * 3 + 1;
  CheckStr('22', Y.ToString, 'implicit Int64 operands');
  CheckStr('Decimal(''-1.50'')', Decimal('-1.50').Repr, 'repr');

  { locale-aware 'n' formatting }
  Conv.DecimalPoint := ',';
  Conv.ThousandsSep := '.';
  SetLength(Conv.Grouping, 2);
  Conv.Grouping[0] := 3;
  Conv.Grouping[1] := 0;
  CheckStr('1.234.567,891', Decimal('1234567.891').Format('n', nil, Conv),
    'format n with de_DE-style localeconv');
  CheckStr('1234567.891', Decimal('1234567.891').Format('n'),
    'format n with the C locale');
  CheckStr('1,234,567.89', Decimal('1234567.891').Format(',.2f'),
    'format thousands');

  { exact conversions }
  CheckStr('0.1000000000000000055511151231257827021181583404541015625',
    DecimalFromFloat(0.1).ToString, 'from_float 0.1');
  Check(Decimal('0.5').EqFraction(FractionInt(1, 2)), 'Decimal == Fraction');
  Check(Decimal('0.1').LtFraction(FractionInt(1, 3)), 'Decimal < Fraction');
  Check(not Decimal('NaN').EqFraction(FractionInt(1, 2)),
    'NaN != Fraction');
end;

begin
  PassCount := 0;
  FailCount := 0;
  TestGoldens;
  TestScenarios;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
