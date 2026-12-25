"""Writes units/fpc/ForecastTools/forecasttools_goldens.inc.

    python3 src/forecasttools_goldens.py \
        > units/fpc/ForecastTools/forecasttools_goldens.inc

Needs numpy, scipy, pandas, statsmodels, scikit-learn, tsfel and
hierarchicalforecast (the versions are written into the file). The formulas
that no package has are written out here after "Modern Time Series
Forecasting with Python" (2nd edition).
"""
import sys
import warnings

import hierarchicalforecast
import numpy as np
import pandas as pd
import scipy
import sklearn
import statsmodels
import tsfel
from hierarchicalforecast.methods import BottomUp, MinTrace, TopDown
from scipy import optimize, stats
from scipy.interpolate import CubicSpline
from scipy.special import boxcox
from sklearn.linear_model import LinearRegression
from sklearn.model_selection import KFold
from statsmodels.stats.diagnostic import het_white
from statsmodels.tsa.seasonal import STL
from statsmodels.tsa.stattools import adfuller

warnings.filterwarnings('ignore')
r = np.random.RandomState(9)
t = np.arange(140)
NOISE = r.normal(size=(6, 140))
SERIES = [
    # 0: trend and season
    30 + .2 * t + 5 * np.sin(2 * np.pi * t / 7) + NOISE[0],
    # 1: a random walk
    50 + np.cumsum(NOISE[1]),
    # 2: a spread that grows
    40 + .3 * t + (1 + .15 * t) * NOISE[2],
    # 3: a season with outliers
    20 + 4 * np.cos(2 * np.pi * t / 7) + .5 * NOISE[3],
    # 4, 5: forecasts for 0
    30.5 + .2 * t + 4 * np.sin(2 * np.pi * t / 7) + .8 * NOISE[4],
    29 + .21 * t + 5 * np.sin(2 * np.pi * t / 7 + .2) + 1.5 * NOISE[5],
]
for place, off in ((20, 9), (61, -7), (62, -7.5), (110, 6), (121, 2.4)):
    SERIES[3][place] += off
SERIES = [np.round(s, 3) for s in SERIES]
CASES = []


def case(name, *lists):
    CASES.append((name, [float(v) for part in lists for v in np.ravel(part)]))


# ---- errors -----------------------------------------------------------------

y, f, g = SERIES[0], SERIES[4], SERIES[5]


def errors(y, f):
    e = y - f
    a = abs(e)
    ape = 100 * a / abs(y)
    smape = 200 * a / (abs(y) + abs(f))
    return [a.mean(), np.median(a), stats.gmean(a), (e**2).mean(),
            np.sqrt((e**2).mean()), np.sqrt(np.median(e**2)),
            np.sqrt(stats.gmean(e**2)),
            np.sqrt((e**2).mean()) / abs(y).mean(), ape.mean(),
            np.median(ape), 100 * a.sum() / abs(y).sum(), smape.mean(),
            np.median(smape), e.sum(), 100 * e.sum() / y.sum(),
            e.sum() / a.mean()]


case('errors', errors(y, f))
e, o = abs(y - f), abs(y - g)
case('relative', (e / o).mean(), np.median(e / o), stats.gmean(e / o),
     e.mean() / o.mean(), np.sqrt((e**2).mean() / (o**2).mean()),
     (e / y).mean() / (o / y).mean(), 100 * (e < o).mean())
scale = SERIES[1][7:] - SERIES[1][:-7]
case('scaled', e.mean() / abs(scale).mean(),
     np.sqrt((e**2).mean() / (scale**2).mean()))
d = pd.Series(y - f)
case('tracking', d.rolling(12).sum() / d.abs().rolling(12).mean())
lo, hi = f - 1.5, f + 1.5
case('limits', ((y >= lo) & (y <= hi)).mean(), 3.0,
     (3.0 + 2 / .1 * (np.maximum(0, lo - y) + np.maximum(0, y - hi))).mean())

# ---- validation -------------------------------------------------------------


def seasonal_naive(y, h):
    return np.resize(y[-7:], h)


R = np.random.RandomState(5)
part = np.split(y[:140], 28)
mixed = np.concatenate([part[i] for i in R.permutation(28)])
sse = [((s[70:] - seasonal_naive(s[:70], 70))**2).sum() for s in (y, mixed)]
case('kaboudan', 1 - sse[0] / sse[1], max(0, 1 - np.sqrt(sse[0] / sse[1])))
folds = []
for a in range(100, 140 - 10 + 1, 10):
    folds.append(abs(y[a:a + 10] - seasonal_naive(y[:a], 10)))
case('backtest', np.mean(folds))
case('blocked', [n for train, test in KFold(4).split(np.arange(30))
                 for n in [test[0], test[-1]]])
case('variation', y.std() / y.mean())

# ---- transformations --------------------------------------------------------

for i in range(3):
    y = SERIES[i]
    x = np.arange(len(y))
    tau = stats.kendalltau(y, x)
    X = np.column_stack([np.ones(len(y)), x])
    res = y - X @ np.linalg.lstsq(X, y, rcond=None)[0]
    white = het_white(res, X)
    case('checks %d' % i, adfuller(y)[1] > .05, tau.statistic, tau.pvalue,
         tau.pvalue < .05 and adfuller(y, regression='ct')[1] < .05,
         white[1] < .05 and white[3] < .05)
y = SERIES[0]
x = np.arange(150)
for degree in (1, 3):
    p = np.polyfit(np.arange(140), y, degree)
    case('detrend %d' % degree, y - np.polyval(p, x[:140]),
         np.polyval(p, x[140:]))
flat = y - np.polyval(np.polyfit(x[:140], y, 1), x[:140])
profile = pd.Series(flat).groupby(x[:140] % 7).mean().values
case('deseason', profile - profile.mean())
F = np.column_stack([np.ones(140)] + [
    w(2 * np.pi * k * x[:140] / 7) for k in (1, 2) for w in (np.sin, np.cos)])
b = np.linalg.lstsq(F, flat, rcond=None)[0]
b[0] = 0
case('deseason waves', (F @ b)[:7])
case('likelihood', stats.boxcox(1 + y)[1])

# ---- outliers and gaps ------------------------------------------------------

y = SERIES[3]
case('deviation', np.flatnonzero(abs(y - y.mean()) > 2 * y.std(ddof=1)))
q = np.percentile(y, [25, 75])
w = .5 * (q[1] - q[0])
case('quartile', np.flatnonzero((y < q[0] - w) | (y > q[1] + w)))


def esd(y, most, alpha, robust):
    rows = list(range(len(y)))
    n = len(y)
    found = 0
    out = []
    for k in range(1, most + 1):
        v = y[rows]
        if robust:
            m = np.median(v)
            s = np.median(abs(v - m)) / stats.norm.ppf(.75)
        else:
            m, s = v.mean(), v.std(ddof=1)
        far = abs(v - m) / s
        j = int(np.argmax(far))
        out.append(rows.pop(j))
        p = 1 - alpha / (2 * (n - k + 1))
        T = stats.t.ppf(p, n - k - 1)
        if far[j] > (n - k) * T / np.sqrt((n - k - 1 + T**2) * (n - k + 1)):
            found = k
    return sorted(out[:found])


rest = y - STL(y, period=7, seasonal=7, robust=True).fit().seasonal
case('esd', esd(y, 10, .05, False))
case('esd robust', esd(rest, 10, .05, True))
case('seasonal esd', esd(rest - np.median(y), 10, .05, True))
gap = y.copy()
gap[40:52] = np.nan
gap[3] = gap[90] = np.nan
s = pd.Series(gap)
case('fill before', s.fillna(s.shift(7)).fillna(s.shift(14)).fillna(
    s.shift(-7)))
profile = s.groupby(np.arange(140) % 7).transform('mean')
case('fill profile', s.fillna(profile))
rest = s - profile
case('fill linear', s.fillna(rest.interpolate() + profile))
there = np.flatnonzero(rest.notna())
case('fill spline', s.fillna(pd.Series(CubicSpline(there, rest[there])(
    np.arange(140))) + profile))

# ---- features ---------------------------------------------------------------

frame = pd.DataFrame({'id': ['a'] * 70 + ['b'] * 70, 'y': SERIES[0]})
groups = frame.groupby('id')['y']
case('lags', groups.shift(1), groups.shift(7))
moved = groups.shift(1)
by = moved.groupby(frame['id'])
case('rolling', by.transform(lambda s: s.rolling(5).mean()),
     by.transform(lambda s: s.rolling(5).std()))
moved = groups.shift(7)
case('seasonal', *[pd.concat([moved.shift(7 * k).where(
    frame.groupby('id').cumcount() >= 7 * k) for k in range(3)], axis=1).agg(
        how, axis=1, skipna=False) for how in ('mean', 'std')])
moved = groups.shift(1)
by = moved.groupby(frame['id'])
case('ewma', by.transform(lambda s: s.ewm(span=10).mean()),
     by.transform(lambda s: s.ewm(alpha=.2).mean()))
dates = pd.Series(pd.date_range('2023-12-30 22:15', periods=30, freq='11h'))
case('calendar', dates.dt.month, dates.dt.isocalendar().week, dates.dt.day,
     dates.dt.dayofweek, dates.dt.dayofyear, dates.dt.dayofweek >= 5,
     dates.dt.hour, dates.astype('int64') / 1e9,
     np.sin(2 * np.pi * 2 * dates.dt.hour / 24),
     np.cos(2 * np.pi * 2 * dates.dt.hour / 24))

# ---- combinations -----------------------------------------------------------

y = SERIES[0]
POOL = [SERIES[4], SERIES[5], y + 2.5 + NOISE[1], y - 1.2 - .5 * NOISE[1],
        np.full(140, y.mean())]
POOL = [np.round(p, 3) for p in POOL]


def mae(members):
    return abs(y - np.mean([POOL[i] for i in members], axis=0)).mean()


chosen = [int(np.argmin([mae([i]) for i in range(5)]))]
while len(chosen) < 5:
    score, i = min((mae(chosen + [i]), i) for i in range(5)
                   if i not in chosen)
    if score >= mae(chosen):
        break
    chosen.append(i)
case('greedy', chosen, mae(chosen))
case('median', np.median(POOL, axis=0))
D = np.array(POOL).T
found = optimize.minimize(
    lambda w: ((y - D @ w)**2).mean(), np.full(5, .2), bounds=[(0, 1)] * 5,
    constraints={'type': 'eq', 'fun': lambda w: w.sum() - 1},
    options={'ftol': 1e-14, 'maxiter': 1000})
case('weights', found.x, found.fun)
# the mean absolute error is a linear program
n = 140
lp = optimize.linprog(
    np.r_[np.zeros(5), np.full(n, 1 / n)],
    A_ub=np.block([[D, -np.eye(n)], [-D, -np.eye(n)]]), b_ub=np.r_[y, -y],
    A_eq=[np.r_[np.ones(5), np.zeros(n)]], b_eq=[1])
case('weights mae', lp.fun)

# ---- several steps ----------------------------------------------------------

W, H, L = 9, 6, 3
y = SERIES[0]
V = np.lib.stride_tricks.sliding_window_view(y, W)[:, ::-1]   # last first


def learn(X, step):
    rows = len(y) - W - step + 1
    return LinearRegression().fit(X[:rows], y[W + step - 1:])


def recursion(model, X, steps):
    out = []
    for _ in range(steps):
        out.append(model.predict(X))
        X = np.column_stack([out[-1], X[:, :-1]])
    return out


one = learn(V, 1)
last = V[-1:]
case('recursive', recursion(one, last, H))
case('direct', [learn(V, k).predict(last) for k in range(1, H + 1)])
X, A, out = V, last, []
for k in range(1, H + 1):
    model = learn(X, k)
    out.append(model.predict(A))
    X = np.column_stack([X, model.predict(X)])
    A = np.column_stack([A, out[-1]])
case('dirrec', out)
models = [learn(V, k) for k in range(1, L + 1)]
seen = list(y)
for _ in range(H // L):
    A = np.array([seen[-1:-W - 1:-1]])
    seen += [float(m.predict(A)[0]) for m in models]
case('blocks', seen[-H:])
path, ahead = recursion(one, V, H), recursion(one, last, H)
case('rectify', [learn(np.column_stack([V, path[k]]), k + 1).predict(
    np.column_stack([last, ahead[k]])) for k in range(H)])

# ---- conformal prediction ---------------------------------------------------

actual, middle = SERIES[0], SERIES[4]
low, high = middle - 1 - .01 * t, middle + .5 + .01 * t
spread = 1 + .01 * t
KINDS = {
    'residual': (lambda y, a, b: abs(y - a), middle, spread),
    'quantile': (lambda y, a, b: np.maximum(a - y, y - b), low, high),
    'uncertainty': (lambda y, a, b: abs(y - a) / b, middle, spread),
}
for name, (score, a, b) in KINDS.items():
    s = score(actual[:90], a[:90], b[:90])
    case('scores ' + name, s)
    case('width ' + name, *[
        np.quantile(s, np.ceil(91 * (1 - alpha)) / 90, method='higher')
        for alpha in (.05, .1, .2)])


def weighted(s, w, alpha):
    i = np.argsort(s, kind='stable')
    c = np.cumsum(w[i] / w.sum())
    return s[i][np.searchsorted(c, 1 - alpha - 1e-12)]


s = abs(actual - middle)
w = .8 ** np.arange(39, -1, -1.)
case('weighted', weighted(s[50:90], w, .1), weighted(s[50:90], w, .3))
for name, gamma, momentum in (('aci', .05, 0), ('aci momentum', .05, .95)):
    alpha, errs, out = .1, [], []
    for i in range(90, 140):
        q = np.quantile(s[:i], np.clip(1 - alpha, 0, 1), method='higher')
        errs.append(float(s[i] > q))
        out += [q, alpha]
        k = np.arange(len(errs))[::-1]
        w = momentum ** k if momentum else (k == 0) * 1.
        alpha += gamma * (.1 - (w * errs).sum() / w.sum())
    case(name, out)

# ---- hierarchies ------------------------------------------------------------

# total, two regions, five shops
S = np.array([[1, 1, 1, 1, 1], [1, 1, 0, 0, 0], [0, 0, 1, 1, 1]]
             + np.eye(5).tolist())
bottom = np.array([SERIES[0], SERIES[1] * .5, SERIES[3], SERIES[4] * .3,
                   SERIES[5] * .7])
past = S @ bottom
n = past.shape[1]
fitted = past + r.normal(size=past.shape) * past.std(axis=1)[:, None] * .3
fitted = np.round(fitted, 3)
fitted[4] -= .5 * (fitted[0] - past[0])
base = np.round(past[:, -6:] * np.array(
    [1.02, .97, 1.01, 1.03, .95, 1.04, .9, 1.1])[:, None], 3)
TAGS = {'total': np.arange(1), 'region': np.arange(1, 3),
        'shop': np.arange(3, 8)}
case('hier past', past[3:])
case('hier fitted', fitted)
case('hier base', base)
case('hier bottom_up', BottomUp().fit_predict(
    S=S, y_hat=base)['mean'])
for how in ('average_proportions', 'proportion_averages',
            'forecast_proportions'):
    case('hier ' + how, TopDown(how).fit_predict(
        S=S, y_hat=base, y_insample=past, tags=TAGS)['mean'])
for how in ('ols', 'wls_struct', 'wls_var', 'mint_shrink'):
    case('hier ' + how, MinTrace(how).fit_predict(
        S=S, y_hat=base, y_insample=past, y_hat_insample=fitted)['mean'])

# ---- output -----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s), 200))


# ---- features of whole series -----------------------------------------------

domains = [tsfel.get_features_by_domain(d) for d in ('statistical', 'temporal')]
FEATURES = []
for place, s in enumerate(SERIES + [np.round(SERIES[0][:25] / 8) - 4,
                                    np.array([1., 2., -3., .5, 9.])]):
    row = {}
    for domain in domains:
        for group in domain.values():
            for name, spec in group.items():
                f = eval(spec['function'], {'tsfel': tsfel})
                v = f(s, **(spec['parameters'] or {}))
                if name == 'ECDF':
                    continue
                if isinstance(v, tuple):
                    row.update(('%s_%d' % (name, i), x)
                               for i, x in enumerate(v))
                else:
                    row[name] = np.nan if v is None else v
    FEATURES = list(row)
    case('traits %d' % place, list(row.values()))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


def number(v):
    if np.isnan(v):
        return 'null'
    return '%d' % v if v == int(v) and abs(v) < 1e15 else '%.12g' % v


def packed(values):
    return '[' + ','.join(number(v) for v in values) + ']'


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ forecasttools_goldens.inc - generated by\n'
  '  src/forecasttools_goldens.py from numpy %s, scipy %s, pandas %s,\n'
  '  statsmodels %s, scikit-learn %s, tsfel %s and\n'
  '  hierarchicalforecast %s on\n'
  '  CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((np.__version__, scipy.__version__, pd.__version__,
      statsmodels.__version__, sklearn.__version__, tsfel.__version__,
      hierarchicalforecast.__version__) + sys.version_info[:2]))
array('FtSeries', [packed(s) for s in SERIES])
array('FtPool', [packed(s) for s in POOL])
array('FtFeatures', FEATURES)
array('FtNames', [n for n, _ in CASES])
array('FtExpected', [packed(v) for _, v in CASES])
