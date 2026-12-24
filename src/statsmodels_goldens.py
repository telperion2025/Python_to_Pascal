#!/usr/bin/env python3.12
"""Generate units/fpc/StatsModels/statsmodels_goldens.inc.

    python3.12 -m venv venv
    venv/bin/pip install statsmodels==0.14.6 pandas==2.2.3 pymannkendall==1.4.3
    venv/bin/python src/statsmodels_goldens.py \
        > units/fpc/StatsModels/statsmodels_goldens.inc

Every expected value is what statsmodels, SciPy, NumPy or pymannkendall
returned, with these exceptions: check_seasonality is written out here over
the acf of statsmodels; the standard errors of RollingOLS come from OLS on
each window, and the p-values of pymannkendall from its z, because the
originals lose digits (both are asserted to agree roughly). Deterministic
(fixed random seed).

StatsFixtures are JSON lists of numbers, null for a missing value. A case
is a JSON list [operation, arguments ...], where a fixture is given by its
number, and the expected value a JSON list of lists of numbers. Each inner
list is compared on its own scale, so p-values have lists of their own.
"""

import json
import math
import random
import sys
import warnings

import numpy as np
import pymannkendall as mk
import scipy
import scipy.signal
import scipy.special
import scipy.stats as st
import statsmodels
import statsmodels.api as sm
from statsmodels.base.transform import BoxCox
from statsmodels.nonparametric.smoothers_lowess import lowess
from statsmodels.regression.rolling import RollingOLS
from statsmodels.stats.diagnostic import het_white
from statsmodels.tsa.deterministic import Fourier
from statsmodels.tsa.seasonal import MSTL, STL, seasonal_decompose
from statsmodels.tsa.stattools import acf, adfuller, kpss, pacf

warnings.simplefilter('ignore')
R = random.Random(20261224)
FIXTURES = []
CASES = []


def fix(values):
    FIXTURES.append([None if v is None else round(float(v), 6)
                     for v in values])
    return len(FIXTURES) - 1


def get(i):
    return np.array([np.nan if v is None else v for v in FIXTURES[i]])


def number(v):
    v = float(v)
    if math.isnan(v):
        return None
    assert not math.isinf(v)
    return float('%.14g' % v)


def case(op, args, *lists):
    CASES.append(([op] + list(args),
                  [[number(v) for v in np.atleast_1d(np.asarray(x, float))]
                   for x in lists]))


def noise(n, sd=1.0):
    return np.array([R.gauss(0, sd) for _ in range(n)])


def season(n, period, size):
    shape = noise(period, size)
    return np.resize(shape, n)


# ---- series ----------------------------------------------------------------

def monthly(n, period=12, sd=0.5):
    t = np.arange(n)
    return fix(50 + 0.3 * t + season(n, period, 4) + noise(n, sd))


def walk(n, drift=0.0):
    return fix(20 + np.cumsum(noise(n) + drift))


def ar(n, phi):
    out = [0.0]
    for e in noise(n - 1):
        out.append(phi * out[-1] + e)
    return fix(out)


SEASONAL = [(monthly(48), 12), (monthly(61, 7), 7), (monthly(40, 4, 2.0), 4),
            (monthly(33, 5), 5)]
x = get(monthly(72))
for k in (5, 30, 31, 66):
    x[k] += R.choice([-1, 1]) * 40
OUTLIERS = (fix(x), 12)
t = np.arange(150)
MULTI = fix(100 + 0.05 * t + season(150, 6, 3) + season(150, 24, 5)
            + noise(150, 0.7))
WALKS = [walk(12), walk(40), walk(90, 0.4), walk(200)]
STEADY = [ar(30, 0.2), ar(80, 0.6), ar(150, -0.5)]
TREND = [fix(3 + 0.2 * np.arange(60) + noise(60)),
         fix(-0.05 * np.arange(45) + noise(45, 0.3))]
WHOLE = [fix([R.randint(0, 6) for _ in range(n)]) for n in (6, 25, 50)]
SKEWED = [fix(np.exp(noise(n, s)) + 0.01)
          for n, s in ((20, 0.3), (60, 1.0), (45, 2.0))]
GROWING = fix((10 + 0.5 * np.arange(72)) * (1 + 0.2 * np.sin(np.arange(72)
              * 2 * np.pi / 12)) + noise(72, 0.3))
ALL = [i for i, _ in SEASONAL] + WALKS + STEADY + TREND + SKEWED + [GROWING]

# ---- distributions ---------------------------------------------------------

DFS = [0.5, 1, 2, 3.5, 7, 30, 200, 5000]
for df in DFS:
    for x in (-3.0, -0.2, 0.0, 1e-4, 0.7, 2.1, 6.0, 25.0):
        case('t.sf', [x, df], st.t.sf(x, df))
    for p in (1e-6, 0.025, 0.4, 0.5, 0.8, 0.975, 0.9995):
        case('t.ppf', [p, df], st.t.ppf(p, df))
    for f in (0.01, 0.6, 1.0, 1.4, 3.0, 12.0):
        case('chi2.sf', [f * df, df], st.chi2.sf(f * df, df))
        for d2 in (1, 4.5, 40, 3000):
            case('f.sf', [f, df, d2], st.f.sf(f, df, d2))
for x in (-9.0, -2.0, -0.1, 0.0, 0.5, 1.96, 6.0, 20.0):
    case('norm.sf', [x], st.norm.sf(x))
for p in (1e-10, 0.01, 0.3, 0.5, 0.9, 0.975):
    case('norm.ppf', [p], st.norm.ppf(p))

# ---- regression ------------------------------------------------------------


def ols(y, xs, const):
    m = np.column_stack([get(i) for i in xs])
    if const:
        m = sm.add_constant(m)
    r = sm.OLS(get(y), m).fit()
    ci = r.conf_int(0.1)
    case('ols', [y, xs, const], r.params, r.bse, r.tvalues, r.pvalues,
         ci[:, 0], ci[:, 1], r.cov_params().ravel(), r.fittedvalues, r.resid,
         [r.nobs, r.df_model, r.df_resid, r.k_constant], [r.ssr], [r.ess],
         [r.rsquared], [r.rsquared_adj], [r.fvalue], [r.f_pvalue],
         [r.llf, r.aic, r.bic], [r.condition_number], [r.scale],
         [r.centered_tss, r.uncentered_tss])


for n, k in ((8, 1), (20, 1), (20, 3), (60, 2), (60, 5), (7, 5)):
    for const in (True, False):
        xs = [noise(n, R.choice([0.01, 1, 300])) + R.choice([0, 5])
              for _ in range(k)]
        y = sum(R.uniform(-2, 2) * x for x in xs) + noise(n) + 3
        y, xs = fix(y), [fix(x) for x in xs]
        ols(y, xs, const)
        m = np.column_stack([get(i) for i in xs])
        m = sm.add_constant(m) if const else m
        for window, least, expanding in ((k + 3, 0, False), (n, 0, True),
                                         (k + 4, k + 2, True)):
            if window > n or (least or k + const) > window:
                continue
            least = max(least, k + const) if least else least
            r = RollingOLS(get(y), m, window=window, min_nobs=least or None,
                           expanding=expanding).fit('pinv', reset=1)
            use = r.nobs > m.shape[1]
            hide = lambda v: np.where(use, v, np.nan)
            # RollingOLS inverts X'X, which costs half of the digits in a
            # short window; OLS on the same window does not
            bse = np.full(r.bse.shape, np.nan)
            for i in np.flatnonzero(use):
                first = max(i + 1 - window, 0)
                bse[i] = sm.OLS(get(y)[first:i + 1], m[first:i + 1]).fit().bse
            assert np.allclose(bse[use], r.bse[use], rtol=1e-6, atol=0)
            low = r.params - st.norm.ppf(0.975) * bse
            assert np.allclose(low[use], r.conf_int(0.05)[use, 0], rtol=1e-6)
            case('rolling', [y, xs, const, window, least, expanding],
                 *[r.params[:, j] for j in range(m.shape[1])],
                 *[hide(bse[:, j]) for j in range(m.shape[1])],
                 *[hide(low[:, j]) for j in range(m.shape[1])],
                 r.nobs)
# dummies that add up to a constant, and the same column twice
a = [R.randint(0, 1) for _ in range(18)]
one, two = fix(a), fix([1 - v for v in a])
y, x = fix(noise(18)), fix(noise(18))
ols(y, [one, two, x], False)
ols(y, [x, x], True)
ols(y, [one, two, x], True)
# missing values in a window
v = list(noise(25))
v[7] = v[8] = None
y, x = fix(v), fix(noise(25))
r = RollingOLS(get(y), sm.add_constant(get(x)), window=6).fit()
case('rolling', [y, [x], True, 6, 0, False], r.params[:, 0], r.params[:, 1],
     r.bse[:, 0], r.bse[:, 1], r.conf_int()[:, 0, 0], r.conf_int()[:, 0, 1],
     r.nobs)
for i in TREND + WALKS:
    v = get(i)
    for degree in (0, 1, 2, 3):
        case('polyfit', [i, degree], np.polyfit(np.arange(len(v)), v, degree))
for i in TREND + WALKS[1:] + [GROWING]:
    v = get(i)
    m = sm.add_constant(np.arange(len(v)))
    r = het_white(sm.OLS(v, m).fit().resid, m)
    case('het_white', [i], [r[0]], [r[1]], [r[2]], [r[3]])

# ---- tests -----------------------------------------------------------------

for n1, n2 in ((2, 3), (12, 12), (30, 9)):
    a, b = fix(noise(n1) + 0.5), fix(noise(n2, 2))
    for equal in (True, False):
        for alt in ('two-sided', 'less', 'greater'):
            r = st.ttest_ind(get(a), get(b), equal_var=equal, alternative=alt)
            case('ttest', [a, b, equal, alt], [r.statistic], [r.pvalue],
                 [r.df])
PAIRS = []
for n in (4, 10, 33, 34, 80):
    x = noise(n)
    PAIRS += [(fix(x), fix(x * 0.5 + noise(n))), (fix(x), fix(noise(n)))]
    PAIRS.append((fix([R.randint(0, 5) for _ in x]),
                  fix([R.randint(0, 3) for _ in x])))
x = np.arange(60.0)
PAIRS += [(fix(x), fix(x ** 2)), (fix(x), fix(-x))]
x[[10, 11]] = x[[11, 10]]
PAIRS.append((fix(np.arange(60.0)), fix(x)))
for a, b in PAIRS:
    r = st.spearmanr(get(a), get(b))
    case('spearman', [a, b], [r[0]], [r[1]])
    r = st.kendalltau(get(a), get(b))
    case('kendall', [a, b], [r[0]], [r[1]])


def trend(op, args, r):
    # its p, 2 * (1 - cdf), has lost the digits of small values
    assert abs(r.p - 2 * st.norm.sf(abs(r.z))) < 1e-14
    case(op, args, [{'increasing': 1, 'decreasing': -1, 'no trend': 0}
                    [r.trend]], [2 * st.norm.sf(abs(r.z))], [r.z], [r.Tau],
         [r.s], [r.var_s], [r.slope], [r.intercept])


gaps = get(TREND[0]).tolist()
gaps[3] = gaps[40] = None
GAPS = fix(gaps)
for i in ALL + WHOLE + [GAPS]:
    trend('mk', [i], mk.original_test(get(i)))
    trend('mk.prewhiten', [i], mk.pre_whitening_modification_test(get(i)))
for i, p in SEASONAL + [OUTLIERS, (GAPS, 6), (WHOLE[1], 7)]:
    trend('mk.seasonal', [i, p], mk.seasonal_test(get(i), p))

# ---- decomposition ---------------------------------------------------------

for i, p in SEASONAL + [OUTLIERS, (GROWING, 12)]:
    for model in ('additive', 'multiplicative'):
        for extra, two, filt in ((0, True, 0), ('freq', True, 0), (3, False, 0),
                                 (2, True, 9)):
            if (model == 'multiplicative' and two and extra == 2):
                continue
            r = seasonal_decompose(
                get(i), model, period=p, extrapolate_trend=extra,
                two_sided=two,
                filt=[w / 45 for w in range(1, 10)] if filt else None)
            case('decompose', [i, p, model, -1 if extra == 'freq' else extra,
                               two, filt], r.trend, r.seasonal, r.resid)


def stl(i, period, inner=None, outer=None, **kw):
    r = STL(get(i), period, **kw).fit(inner_iter=inner, outer_iter=outer)
    if inner is not None:
        kw['inner_iter'] = inner
    if outer is not None:
        kw['outer_iter'] = outer
    case('stl', [i, period, kw], r.trend, r.seasonal, r.resid, r.weights)


for i, p in SEASONAL + [OUTLIERS]:
    stl(i, p)
    stl(i, p, robust=True)
stl(SEASONAL[0][0], 12, seasonal=13, trend=25, low_pass=15)
stl(SEASONAL[0][0], 12, seasonal_deg=0, trend_deg=0, low_pass_deg=0)
stl(SEASONAL[1][0], 7, seasonal_jump=2, trend_jump=3, low_pass_jump=4)
stl(SEASONAL[3][0], 5, seasonal=9, trend_jump=5, seasonal_jump=10)
stl(OUTLIERS[0], 12, robust=True, inner=1, outer=3)
stl(OUTLIERS[0], 12, trend_jump=7, robust=True, outer=2)
stl(WHOLE[2], 2)
for periods, windows, iterate in (((24, 6), None, 2), ((6,), None, 2),
                                  ((6, 24), (9, 7), 1), ((6, 24, 90), None, 2),
                                  ((24, 6), (21, 7), 3)):
    r = MSTL(get(MULTI), periods=periods, windows=windows,
             iterate=iterate).fit()
    s = r.seasonal if r.seasonal.ndim == 2 else r.seasonal[:, None]
    case('mstl', [MULTI, list(periods), list(windows or []), iterate],
         r.trend, *[s[:, j] for j in range(s.shape[1])], r.resid)
for n, period, order in ((10, 4, 2), (15, 7, 3), (9, 365.25, 2)):
    case('fourier', [n, period, order],
         *np.asarray(Fourier(period, order).in_sample(range(n))).T)

SHUFFLED = fix(R.sample(range(50), 50))
TIED = fix([R.randint(0, 12) for _ in range(50)])
NARROW = fix([1.0] * 20 + [R.randint(2, 30) for _ in range(30)])
for y in (WHOLE[2], fix(noise(50))):
    for x in (SHUFFLED, TIED, NARROW):
        for frac, it, delta in ((2 / 3, 3, 0.0), (0.2, 0, 0.0), (0.3, 2, 2.5),
                                (1.0, 1, 0.0)):
            # equal x in a fixed order, as the unit keeps them
            order = np.argsort(get(x), kind='stable')
            fit = lowess(get(y)[order], get(x)[order], frac, it, delta,
                         is_sorted=True, return_sorted=False)
            back = np.empty(50)
            back[order] = fit
            case('lowess', [y, x, frac, it, delta], back)
v = get(TREND[0]).tolist()
v[10] = None
i, j = fix(v), fix(range(60))
case('lowess', [i, j, 0.4, 3, 0.0],
     lowess(get(i), get(j), 0.4, return_sorted=False))

# ---- autocorrelation and stationarity --------------------------------------


def check_seasonality(x, max_lag, period):
    r, ci = acf(x, nlags=max_lag, alpha=0.05)
    top = scipy.signal.argrelmax(r)[0]
    good = [k for k in top if k > 1 and r[k] > (ci[k, 1] - r[k])
            and period in (0, k)]
    return [bool(good), good[0] if good else 0]


for i in ALL:
    v = get(i)
    for lags in (-1, 5):
        r, ci = acf(v, nlags=None if lags < 0 else lags, alpha=0.05)
        case('acf', [i, lags], r, ci[:, 0], ci[:, 1])
        for method in ('ywadjusted', 'ywmle', 'ols'):
            r, ci = pacf(v, nlags=None if lags < 0 else lags, method=method,
                         alpha=0.1)
            case('pacf', [i, lags, method], r, ci[:, 0], ci[:, 1])
    for lag, period in ((20, 0), (15, 12), (15, 7)):
        if lag < len(v):
            case('seasonality', [i, lag, period],
                 check_seasonality(v, lag, period))
    for regression in ('n', 'c', 'ct', 'ctt'):
        for auto in ('AIC', 'BIC', 't-stat', None):
            for lags in (-1, 3):
                if len(v) < 20 and lags == 3:
                    continue
                # a model without degrees of freedom: noise in Python
                most = math.ceil(12 * (len(v) / 100) ** 0.25)
                if (regression == 'n' and lags < 0 and len(v) % 2 == 0
                        and most >= len(v) // 2 - 1):
                    continue
                r = adfuller(v, None if lags < 0 else lags, regression, auto)
                case('adfuller', [i, regression, auto or 'none', lags],
                     [r[0]], [r[1]], r[2:4], list(r[4].values()),
                     [r[5] if auto else float('nan')])
    for regression in ('c', 'ct'):
        for lags in ('auto', 0, 5):
            r = kpss(v, regression, lags)
            case('kpss', [i, regression, -1 if lags == 'auto' else lags],
                 r[:3])

# ---- transforms and spectrum -----------------------------------------------

for i in SKEWED + [GROWING, SEASONAL[0][0]]:
    v = get(i)
    for lam in (0, 0.5, -1, 2, 1e-7):
        y = scipy.special.boxcox(v, lam)
        case('boxcox', [i, lam], y, scipy.special.inv_boxcox(y, lam))
    # the exact optimum, from the derivative of the likelihood
    lam = st.boxcox_normmax(v, method='mle')
    f = lambda q: (st.boxcox_llf(q + 1e-4, v) - st.boxcox_llf(q - 1e-4, v))
    lam = scipy.optimize.brentq(f, lam - 0.05, lam + 0.05, xtol=1e-12)
    case('boxcox.mle', [i], [lam])
    for p in (4, 12) if len(v) > 24 else (4,):
        lam = BoxCox()._guerrero_cv(v, (-1, 2), window_length=p,
                                    options={'maxiter': 500, 'xatol': 1e-11})
        case('boxcox.guerrero', [i, p], [lam])
for i in ALL + [fix([1, 2]), fix(noise(64)), fix(noise(97))]:
    v = get(i)
    f, p = scipy.signal.periodogram(v, 2.0)
    e = st.entropy(p / p.sum())
    case('periodogram', [i], f, p, [e], [e / math.log(len(p))])

# ---- output ----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s), 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(json.dumps(s, separators=(',', ':'),
                                         allow_nan=False)) for s in items))
    w('\n  );\n')


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ statsmodels_goldens.inc - generated by src/statsmodels_goldens.py\n'
  '  from statsmodels %s, SciPy %s and pymannkendall %s\n'
  '  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((statsmodels.__version__, scipy.__version__, mk.__version__)
     + sys.version_info[:2]))
array('StatsFixtures', FIXTURES)
array('StatsCases', [c for c, _ in CASES])
array('StatsExpected', [e for _, e in CASES])
