import math


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


# constants
print('pi', repr(math.pi))
print('e', repr(math.e))
print('tau', repr(math.tau))
print('inf', repr(math.inf))
print('nan', repr(math.nan))

# one-argument functions over ordinary values
vals = [0.0, 1.0, -1.0, 0.5, -0.5, 2.0, -2.0, 10.0, 100.0, 0.1,
        3.141592653589793, 1e-300, 1e300]
one = ['acos', 'acosh', 'asin', 'asinh', 'atan', 'atanh', 'cbrt',
       'cos', 'cosh', 'erf', 'erfc', 'exp', 'exp2', 'expm1', 'fabs',
       'gamma', 'lgamma', 'log1p', 'sin', 'sinh', 'sqrt', 'tan',
       'tanh', 'degrees', 'radians', 'ulp', 'log2', 'log10']
for fn in one:
    f = getattr(math, fn)
    for i, v in enumerate(vals):
        t('%s_%d' % (fn, i), f, v)

# signed zero keeps its sign
for fn in ['sin', 'tan', 'asin', 'atan', 'sinh', 'tanh', 'atanh',
           'cbrt', 'exp', 'expm1', 'log1p']:
    f = getattr(math, fn)
    t(fn + '_neg0', f, -0.0)
    t(fn + '_pos0', f, 0.0)

# special values
for fn in ['sin', 'cos', 'tan', 'exp', 'log', 'sqrt', 'floor',
           'ceil', 'trunc', 'fabs', 'gamma', 'lgamma', 'erf']:
    f = getattr(math, fn)
    t(fn + '_inf', f, math.inf)
    t(fn + '_ninf', f, -math.inf)
    t(fn + '_nan', f, math.nan)

# two-argument functions
pairs = [(0.0, 1.0), (1.0, 2.0), (-1.0, 2.0), (2.0, -3.0),
         (7.0, 2.0), (-7.0, 2.0), (7.0, -2.0), (1.0, 0.0),
         (10.0, 1000.0), (2.0, 0.5), (1.5, -0.0), (0.0, 0.0),
         (1e300, 1e300), (math.inf, 1.0), (1.0, math.inf)]
for fn in ['atan2', 'copysign', 'remainder', 'fmod', 'pow',
           'hypot', 'nextafter']:
    f = getattr(math, fn)
    for i, (a, b) in enumerate(pairs):
        t('%s_%d' % (fn, i), f, a, b)

# ldexp takes an int exponent
for i, (a, e) in enumerate([(1.5, 3), (1.5, -3), (0.0, 5),
                            (1.0, 1024), (1.0, -1075), (2.0, 10 ** 10),
                            (1.0, -(10 ** 10)), (1e300, 100)]):
    t('ldexp_%d' % i, math.ldexp, a, e)

# log with base
t('log_10', math.log, 10.0)
t('log_10_2', math.log, 10.0, 2.0)
t('log_8_2', math.log, 8.0, 2.0)
t('log_big', math.log, 10 ** 400)
t('log_big2', math.log, 10 ** 400, 2.0)
t('log2_big', math.log2, 10 ** 400)
t('log10_big', math.log10, 10 ** 400)

# int arguments and big ints
t('sqrt_int', math.sqrt, 16)
t('sqrt_big', math.sqrt, 10 ** 40)
t('factorial_0', math.factorial, 0)
t('factorial_5', math.factorial, 5)
t('factorial_20', math.factorial, 20)
t('factorial_100', math.factorial, 100)
t('factorial_neg', math.factorial, -1)
t('factorial_float', math.factorial, 2.5)
t('factorial_str', math.factorial, 'a')
t('isqrt_0', math.isqrt, 0)
t('isqrt_17', math.isqrt, 17)
t('isqrt_big', math.isqrt, 10 ** 40)
t('isqrt_neg', math.isqrt, -1)
t('gcd_1', math.gcd, 12)
t('gcd_2', math.gcd, 12, 18)
t('gcd_3', math.gcd, 12, 18, 24)
t('gcd_0', math.gcd)
t('gcd_neg', math.gcd, -12, 18)
t('gcd_big', math.gcd, 10 ** 40, 10 ** 30)
t('lcm_2', math.lcm, 12, 18)
t('lcm_3', math.lcm, 12, 18, 24)
t('lcm_0', math.lcm)
t('comb_1', math.comb, 5, 2)
t('comb_2', math.comb, 100, 50)
t('comb_big', math.comb, 10 ** 30, 5)
t('comb_neg', math.comb, -1, 2)
t('comb_k', math.comb, 5, 7)
t('perm_1', math.perm, 5, 2)
t('perm_2', math.perm, 5)
t('perm_big', math.perm, 10 ** 30, 3)
t('perm_neg', math.perm, 5, -1)

# ceil, floor, trunc with ints and floats
for fn in ['ceil', 'floor', 'trunc']:
    f = getattr(math, fn)
    t(fn + '_25', f, 2.5)
    t(fn + '_n25', f, -2.5)
    t(fn + '_int', f, 5)
    t(fn + '_big', f, 10 ** 40)
    t(fn + '_inf', f, math.inf)
    t(fn + '_nan', f, math.nan)
    t(fn + '_str', f, 'a')

# frexp, modf
print('frexp_1', repr(math.frexp(1.5)))
print('frexp_0', repr(math.frexp(0.0)))
print('frexp_inf', repr(math.frexp(math.inf)))
print('modf_1', repr(math.modf(1.5)))
print('modf_n', repr(math.modf(-2.75)))
print('modf_inf', repr(math.modf(math.inf)))

# prod, sumprod, fsum, dist, hypot with many args
print('prod_1', repr(math.prod([1, 2, 3, 4])))
print('prod_empty', repr(math.prod([])))
print('prod_start', repr(math.prod([1, 2], start=10)))
print('prod_float', repr(math.prod([0.1, 0.2])))
print('prod_err', end=' ')
t('prod_err', math.prod, [1, 'a'])
print('fsum_1', repr(math.fsum([0.1] * 10)))
print('fsum_2', repr(math.fsum([1e100, 1.0, -1e100])))
print('fsum_3', repr(math.fsum([])))
t('fsum_err', math.fsum, [1, 'a'])
print('sumprod_1', repr(math.sumprod([1, 2], [3, 4])))
print('sumprod_2', repr(math.sumprod([0.1, 0.2], [0.3, 0.4])))
t('sumprod_err', math.sumprod, [1, 2], [3])
print('dist_1', repr(math.dist([0, 0], [3, 4])))
print('dist_2', repr(math.dist([1, 2, 3], [1, 2, 3])))
print('hypot_1', repr(math.hypot(3.0, 4.0)))
print('hypot_3', repr(math.hypot(1.0, 2.0, 2.0)))
print('hypot_many', repr(math.hypot(*[1.0] * 10)))

# isclose, isfinite, isnan, isinf, isqrt edge
print('isclose_1', repr(math.isclose(1.0, 1.0)))
print('isclose_2', repr(math.isclose(1.0, 1.1)))
print('isclose_3', repr(math.isclose(1.0, 1.1, rel_tol=0.2)))
print('isclose_4', repr(math.isclose(0.0, 0.0, abs_tol=0.0)))
print('isfinite_1', repr(math.isfinite(1.0)))
print('isfinite_2', repr(math.isfinite(math.inf)))
print('isnan_1', repr(math.isnan(math.nan)))
print('isnan_2', repr(math.isnan(1.0)))
print('isinf_1', repr(math.isinf(math.inf)))
print('isinf_2', repr(math.isinf(1.0)))

# errors with their exact messages
t('err_domain', math.sqrt, -1.0)
t('err_domain_log', math.log, -1.0)
t('err_domain_acos', math.acos, 2.0)
t('err_range_exp', math.exp, 1000.0)
t('err_range_ldexp', math.ldexp, 1.0, 10 ** 10)
t('err_type_sin', math.sin, 'a')
t('err_type_sin2', math.sin, None)
t('err_type_pow', math.pow, 'a', 2)
t('err_zerodiv', math.remainder, 1.0, 0.0)
t('err_zerodiv_fmod', math.fmod, 1.0, 0.0)
t('err_args_0', math.sin)
t('err_args_2', math.sin, 1.0, 2.0)
t('err_kw', math.sin, x=1.0)
t('err_gamma_neg', math.gamma, -1.0)
t('err_gamma_big', math.gamma, 200.0)
t('err_lgamma_neg', math.lgamma, -1.0)
t('err_atanh_1', math.atanh, 1.0)
t('err_log1p_neg', math.log1p, -2.0)
t('err_fact_bool', math.factorial, True)
t('err_isqrt_float', math.isqrt, 2.5)
t('err_comb_float', math.comb, 5.0, 2)
t('err_gcd_float', math.gcd, 2.5)
t('err_dist_len', math.dist, [1, 2], [1, 2, 3])
t('err_nextafter_steps', math.nextafter, 1.0, 2.0, -1)

# ulp and nextafter details
print('ulp_1', repr(math.ulp(1.0)))
print('ulp_0', repr(math.ulp(0.0)))
print('ulp_nan', repr(math.ulp(math.nan)))
print('ulp_inf', repr(math.ulp(math.inf)))
print('nextafter_1', repr(math.nextafter(1.0, 2.0)))
print('nextafter_2', repr(math.nextafter(1.0, 0.0)))
print('nextafter_steps', repr(math.nextafter(1.0, 2.0, steps=5)))
print('nextafter_inf', repr(math.nextafter(1.0, math.inf)))

# ldexp and frexp round trips
print('ldexp_1', repr(math.ldexp(1.5, 3)))
print('ldexp_2', repr(math.ldexp(1.5, -3)))
t('ldexp_err', math.ldexp, 1.0, 2.5)
t('frexp_big', math.frexp, 10 ** 400)

# pow edge cases
print('pow_1', repr(math.pow(2.0, 10.0)))
t('pow_2', math.pow, -2.0, 0.5)
t('pow_3', math.pow, 0.0, -1.0)
t('pow_4', math.pow, -0.0, -3.0)
print('pow_5', repr(math.pow(1.0, math.nan)))
print('pow_6', repr(math.pow(math.nan, 0.0)))
t('pow_err', math.pow, -1.0, 0.5)

# module attributes
print('name', repr(math.__name__))
print('doc0', repr(math.__doc__[:40]))
print('sin_doc0', repr(math.sin.__doc__[:30]))
