# Cases for test_PyLibDecimal.pas; see src/pylib_goldens.py.
from decimal import *
import decimal
def e(f):
    try: return f()
    except Exception as x: return type(x).__name__ + ': ' + str(x)
def t(f):
    # the texts of these are not the same in every Python
    try: return f()
    except Exception as x: return type(x).__name__
D = Decimal
a, b = D("1.10"), D(3)
print(a + b, a - b, a * b, a / b, D(7) // b, D(-7) % b, a ** 2, divmod(D(17), 5), 1 + a, 2 - a, 2 * a, 1 / b, 2 ** b, -a, +a, abs(-a))
print(repr(a), str(D("1E+5")), D("0.1") + D("0.2") == D("0.3"), D(), D("-0"), D(True), D((1, (1, 2, 3), -2)), D([0, [], "F"]), D(0.1), D(2**70))
print(a == 1.1, D("0.5") == 0.5, 1 < a, a < 2, 1.5 > a, a >= D("1.1"), a != 1, D(3) == 3, 3 == D(3), a in [D("1.1")], t(lambda: a < "x"), a == "x", t(lambda: a + 1.5), t(lambda: a + "x"))
print(int(D("3.99")), float(a), bool(D(0)), bool(a), hash(D(5)) == hash(5), {D(1): "one"}[1], int(D(10) ** 25), round(D("2.5")), round(D("2.675"), 2), round(2.5), round(1234, -2))
print(D(2).sqrt(), D(1).exp(), D(10).ln(), D(1000).log10(), D("1.20").normalize(), D("3.14159").quantize(D("0.01")), D("2.5").quantize(D(1), rounding=ROUND_HALF_UP), D("2.5").to_integral_value(), D("2.5").to_integral_value(ROUND_UP))
print(D("1.5").as_tuple(), D("NaN").as_tuple(), D("0.75").as_integer_ratio(), D("123.45").adjusted(), D("-Infinity").is_infinite(), D("sNaN").is_snan(), D(2).fma(3, 4), D(3).compare(4), D(1).max(2), D("1.2").same_quantum(D("3.4")), D(5).number_class())
print(f"{D('1234.567'):.2f} {D('1234.567'):,.1f} {D('5'):>6} {D('0.25'):.0%} {a}", "{:.3e}".format(D(12345)), "%s %r" % (a, a))
print(e(lambda: D("abc")), '|', e(lambda: a / 0), '|', e(lambda: D(0) / 0), '|', e(lambda: D(-1).sqrt()), '|', t(lambda: D(object)), '|', e(lambda: D((1, 2))), '|', e(lambda: D("1e999999") * 10))
try: a / 0
except ZeroDivisionError as x: print(type(x) is DivisionByZero, isinstance(x, DecimalException), isinstance(x, ArithmeticError))
print(issubclass(Overflow, Inexact), issubclass(Overflow, Rounded), issubclass(FloatOperation, TypeError))
c = getcontext(); c.clear_flags(); print(c, c is getcontext())
c.prec = 5; print(D(1) / 3, bool(c.flags[Inexact]), bool(c.traps[Inexact]), c.create_decimal("3.1415926"), D("3.1415926"))
c.clear_flags(); print(bool(c.flags[Inexact]), len(c.flags), [k.__name__ for k in c.flags][:3])
with localcontext() as l:
    l.prec = 3; l.rounding = ROUND_DOWN; print(D(2) / 3, getcontext() is l)
    l.traps[DivisionByZero] = False; print(D(1) / 0, D(-1) / 0, bool(l.flags[DivisionByZero]))
print(D(2) / 3, getcontext() is c)
with localcontext(prec=2) as l: print(D(2) / 3)
k = Context(prec=4, rounding=ROUND_CEILING, traps=[Inexact]); print(k, e(lambda: k.divide(1, 3)), k.add(1, 2), k.copy().prec)
setcontext(ExtendedContext); print(getcontext().prec, ExtendedContext.power(2, 10), D(1) / 0, bool(getcontext().flags[DivisionByZero]), bool(ExtendedContext.flags[DivisionByZero]))
setcontext(Context(prec=30)); print(D(2).sqrt(), getcontext().Etiny(), getcontext().power(3, 4, 5), getcontext().divmod(7, 2))
print(e(lambda: Context(prec=0)), e(lambda: Context(rounding="x")), t(lambda: getcontext().add("1", 2)))
print(D.from_float(0.5), e(lambda: D.from_float("x")), sum([D("0.1")] * 10), max(D(1), D(3), D(2)), sorted([D(3), 1, D("2.5")]), D("NaN") == D("NaN"), D("NaN") != 1)
print(MAX_PREC, ROUND_HALF_EVEN, D("1.5").real, D("1.5").imag, D("1101").logical_and(D("1011")), D(1).next_plus(), isinstance(a, Decimal), type(a).__name__)
class Money(Decimal):
    def twice(self): return self * 2
m = Money("2.50"); print(m, m.twice(), m + 1, isinstance(m, Decimal), m == D("2.5"))
print(D(" 1_000.5 "), D("١٢"), str(D("1E-10")), D("1E-10").to_eng_string(), getcontext().to_sci_string(D("1E-7")), D("12").scaleb(3), D("12345").rotate(2) if 0 else D(123).shift(2))
print(D(D("-1.5").as_tuple()), D(1.5).as_tuple().digits, repr(D(2).as_tuple()))
