{ Made by src/pylib_goldens.py from src/pylib_cases/decimal.py: do not
  edit. }

const
  cCases: array[0..31] of record
    Code, Prints: string;
  end = (
    (Code: 'from decimal import *';
    Prints: ''),
    (Code: 'import decimal';
    Prints: ''),
    (Code: 'def e(f):'#10'    try: return f()'#10 +
      '    except Exception as x: return type(x).__name__ + '': ''' +
      ' + str(x)';
    Prints: ''),
    (Code: 'def t(f):'#10 +
      '    # the texts of these are not the same in every Python' +
      #10'    try: return f()'#10 +
      '    except Exception as x: return type(x).__name__';
    Prints: ''),
    (Code: 'D = Decimal';
    Prints: ''),
    (Code: 'a, b = D("1.10"), D(3)';
    Prints: ''),
    (Code: 'print(a + b, a - b, a * b, a / b, D(7) // b, D(-7) % b, a ' +
      '** 2, divmod(D(17), 5), 1 + a, 2 - a, 2 * a, 1 / b, 2 ** b' +
      ', -a, +a, abs(-a))';
    Prints: '4.10 -1.90 3.30 0.3666666666666666666666666667 2 -1 1.2100' +
      ' (Decimal(''3''), Decimal(''2'')) 2.10 0.90 2.20 0.3333333' +
      '333333333333333333333 8 -1.10 1.10 1.10'#10),
    (Code: 'print(repr(a), str(D("1E+5")), D("0.1") + D("0.2") == D("0' +
      '.3"), D(), D("-0"), D(True), D((1, (1, 2, 3), -2)), D([0, ' +
      '[], "F"]), D(0.1), D(2**70))';
    Prints: 'Decimal(''1.10'') 1E+5 True 0 -0 1 -1.23 Infinity 0.100000' +
      '0000000000055511151231257827021181583404541015625 11805916' +
      '20717411303424'#10),
    (Code: 'print(a == 1.1, D("0.5") == 0.5, 1 < a, a < 2, 1.5 > a, a ' +
      '>= D("1.1"), a != 1, D(3) == 3, 3 == D(3), a in [D("1.1")]' +
      ', t(lambda: a < "x"), a == "x", t(lambda: a + 1.5), t(lamb' +
      'da: a + "x"))';
    Prints: 'False True True True True True True True True True TypeErr' +
      'or False TypeError TypeError'#10),
    (Code: 'print(int(D("3.99")), float(a), bool(D(0)), bool(a), hash(' +
      'D(5)) == hash(5), {D(1): "one"}[1], int(D(10) ** 25), roun' +
      'd(D("2.5")), round(D("2.675"), 2), round(2.5), round(1234,' +
      ' -2))';
    Prints: '3 1.1 False True True one 10000000000000000000000000 2 2.6' +
      '8 2 1200'#10),
    (Code: 'print(D(2).sqrt(), D(1).exp(), D(10).ln(), D(1000).log10()' +
      ', D("1.20").normalize(), D("3.14159").quantize(D("0.01")),' +
      ' D("2.5").quantize(D(1), rounding=ROUND_HALF_UP), D("2.5")' +
      '.to_integral_value(), D("2.5").to_integral_value(ROUND_UP)' +
      ')';
    Prints: '1.414213562373095048801688724 2.71828182845904523536028747' +
      '1 2.302585092994045684017991455 3 1.2 3.14 3 2 3'#10),
    (Code: 'print(D("1.5").as_tuple(), D("NaN").as_tuple(), D("0.75").' +
      'as_integer_ratio(), D("123.45").adjusted(), D("-Infinity")' +
      '.is_infinite(), D("sNaN").is_snan(), D(2).fma(3, 4), D(3).' +
      'compare(4), D(1).max(2), D("1.2").same_quantum(D("3.4")), ' +
      'D(5).number_class())';
    Prints: 'DecimalTuple(sign=0, digits=(1, 5), exponent=-1) DecimalTu' +
      'ple(sign=0, digits=(), exponent=''n'') (3, 4) 2 True True ' +
      '10 -1 2 True +Normal'#10),
    (Code: 'print(f"{D(''1234.567''):.2f} {D(''1234.567''):,.1f} {D(''' +
      '5''):>6} {D(''0.25''):.0%} {a}", "{:.3e}".format(D(12345))' +
      ', "%s %r" % (a, a))';
    Prints: '1234.57 1,234.6      5 25% 1.10 1.234e+4 1.10 Decimal(''1.' +
      '10'')'#10),
    (Code: 'print(e(lambda: D("abc")), ''|'', e(lambda: a / 0), ''|'',' +
      ' e(lambda: D(0) / 0), ''|'', e(lambda: D(-1).sqrt()), ''|''' +
      ', t(lambda: D(object)), ''|'', e(lambda: D((1, 2))), ''|''' +
      ', e(lambda: D("1e999999") * 10))';
    Prints: 'InvalidOperation: Invalid literal for Decimal: ''abc'' | D' +
      'ivisionByZero: x / 0 | InvalidOperation: 0 / 0 | InvalidOp' +
      'eration: sqrt(-x), x > 0 | TypeError | ValueError: Invalid' +
      ' tuple size in creation of Decimal from list or tuple.  Th' +
      'e list or tuple should have exactly three elements. | Over' +
      'flow: above Emax'#10),
    (Code: 'try: a / 0'#10 +
      'except ZeroDivisionError as x: print(type(x) is DivisionBy' +
      'Zero, isinstance(x, DecimalException), isinstance(x, Arith' +
      'meticError))';
    Prints: 'True True True'#10),
    (Code: 'print(issubclass(Overflow, Inexact), issubclass(Overflow, ' +
      'Rounded), issubclass(FloatOperation, TypeError))';
    Prints: 'True True True'#10),
    (Code: 'c = getcontext(); c.clear_flags(); print(c, c is getcontex' +
      't())';
    Prints: 'Context(prec=28, rounding=ROUND_HALF_EVEN, Emin=-999999, E' +
      'max=999999, capitals=1, clamp=0, flags=[], traps=[Division' +
      'ByZero, Overflow, InvalidOperation]) True'#10),
    (Code: 'c.prec = 5; print(D(1) / 3, bool(c.flags[Inexact]), bool(c' +
      '.traps[Inexact]), c.create_decimal("3.1415926"), D("3.1415' +
      '926"))';
    Prints: '0.33333 True False 3.1416 3.1415926'#10),
    (Code: 'c.clear_flags(); print(bool(c.flags[Inexact]), len(c.flags' +
      '), [k.__name__ for k in c.flags][:3])';
    Prints: 'False 9 [''Clamped'', ''DivisionByZero'', ''Inexact'']'#10),
    (Code: 'with localcontext() as l:'#10 +
      '    l.prec = 3; l.rounding = ROUND_DOWN; print(D(2) / 3, g' +
      'etcontext() is l)'#10 +
      '    l.traps[DivisionByZero] = False; print(D(1) / 0, D(-1)' +
      ' / 0, bool(l.flags[DivisionByZero]))';
    Prints: '0.666 True'#10'Infinity -Infinity True'#10),
    (Code: 'print(D(2) / 3, getcontext() is c)';
    Prints: '0.66667 True'#10),
    (Code: 'with localcontext(prec=2) as l: print(D(2) / 3)';
    Prints: '0.67'#10),
    (Code: 'k = Context(prec=4, rounding=ROUND_CEILING, traps=[Inexact' +
      ']); print(k, e(lambda: k.divide(1, 3)), k.add(1, 2), k.cop' +
      'y().prec)';
    Prints: 'Context(prec=4, rounding=ROUND_CEILING, Emin=-999999, Emax' +
      '=999999, capitals=1, clamp=0, flags=[Inexact], traps=[Inex' +
      'act]) Inexact: None 3 4'#10),
    (Code: 'setcontext(ExtendedContext); print(getcontext().prec, Exte' +
      'ndedContext.power(2, 10), D(1) / 0, bool(getcontext().flag' +
      's[DivisionByZero]), bool(ExtendedContext.flags[DivisionByZ' +
      'ero]))';
    Prints: '9 1024 Infinity True False'#10),
    (Code: 'setcontext(Context(prec=30)); print(D(2).sqrt(), getcontex' +
      't().Etiny(), getcontext().power(3, 4, 5), getcontext().div' +
      'mod(7, 2))';
    Prints: '1.41421356237309504880168872421 -1000028 1 (Decimal(''3'')' +
      ', Decimal(''1''))'#10),
    (Code: 'print(e(lambda: Context(prec=0)), e(lambda: Context(roundi' +
      'ng="x")), t(lambda: getcontext().add("1", 2)))';
    Prints: 'ValueError: prec must be in [1, inf]. got: 0 TypeError: x:' +
      ' invalid rounding mode TypeError'#10),
    (Code: 'print(D.from_float(0.5), e(lambda: D.from_float("x")), sum' +
      '([D("0.1")] * 10), max(D(1), D(3), D(2)), sorted([D(3), 1,' +
      ' D("2.5")]), D("NaN") == D("NaN"), D("NaN") != 1)';
    Prints: '0.5 TypeError: argument must be int or float. 1.0 3 [1, De' +
      'cimal(''2.5''), Decimal(''3'')] False True'#10),
    (Code: 'print(MAX_PREC, ROUND_HALF_EVEN, D("1.5").real, D("1.5").i' +
      'mag, D("1101").logical_and(D("1011")), D(1).next_plus(), i' +
      'sinstance(a, Decimal), type(a).__name__)';
    Prints: '999999999999999999 ROUND_HALF_EVEN 1.5 0 1001 1.0000000000' +
      '0000000000000000001 True Decimal'#10),
    (Code: 'class Money(Decimal):'#10 +
      '    def twice(self): return self * 2';
    Prints: ''),
    (Code: 'm = Money("2.50"); print(m, m.twice(), m + 1, isinstance(m' +
      ', Decimal), m == D("2.5"))';
    Prints: '2.50 5.00 3.50 True True'#10),
    (Code: 'print(D(" 1_000.5 "), D("'#217#161#217#162 +
      '"), str(D("1E-10")), D("1E-10").to_eng_string(), getcontex' +
      't().to_sci_string(D("1E-7")), D("12").scaleb(3), D("12345"' +
      ').rotate(2) if 0 else D(123).shift(2))';
    Prints: '1000.5 12 1E-10 100E-12 1E-7 1.2E+4 12300'#10),
    (Code: 'print(D(D("-1.5").as_tuple()), D(1.5).as_tuple().digits, r' +
      'epr(D(2).as_tuple()))';
    Prints: '-1.5 (1, 5) DecimalTuple(sign=0, digits=(2,), exponent=0)' +
      #10));
