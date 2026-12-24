#!/usr/bin/env python3.12
"""Generate units/fpc/Forecast/forecast_goldens.inc.

    python3.12 -m venv venv
    venv/bin/pip install statsforecast==2.1.1 statsmodels==0.14.6
    venv/bin/python src/forecast_goldens.py \
        > units/fpc/Forecast/forecast_goldens.inc

Every expected value is what statsforecast returned, with two exceptions
where statsforecast 2.1.1 is wrong:

- The likelihood of ARIMA models. A run of the Kalman filter overwrites its
  own start covariance, so with differences the diffuse start is lost for
  the next run. Here each run gets a copy. The likelihoods are then checked
  against SARIMAX of statsmodels, and for the airline passengers against
  the values that R prints.
- The forecasts of ETS models with a damped trend, and the standard errors
  of those with a season. Here they follow from the fitted parameters by
  the equations of the model in state-space form (Hyndman and others,
  "Forecasting with Exponential Smoothing", 2008). They are checked against
  statsforecast where that is right, against ETSModel of statsmodels for
  additive errors, and against a simulation.

ForecastFixtures are JSON lists of numbers. A case is a JSON list
[operation, arguments ...], where a series is given by its number, and the
expected value a JSON list of lists of numbers and strings.
ForecastTolerances has a number for each of these lists: the difference that
a tiny change of the series makes in Python, times ten, or null where the
optimizer then stops somewhere else altogether.
"""

import json
import math
import random
import sys
import warnings

import numpy as np
import pandas as pd
import scipy
import statsforecast
import statsforecast.arima as sa
import statsforecast.ets as se
import statsmodels.api as sm
from statsforecast.models import (Holt, HoltWinters, Naive, SeasonalNaive,
                                  SimpleExponentialSmoothing,
                                  SimpleExponentialSmoothingOptimized,
                                  WindowAverage)
from statsforecast.utils import AirPassengers
from statsmodels.tsa.exponential_smoothing.ets import ETSModel

warnings.simplefilter('ignore')
R = random.Random(20261225)
Z95 = 1.959963984540054
FIXTURES = []
CASES = []

arima_like = sa.arima_like


make_arima = sa.make_arima


def repaired_like(y, phi, theta, delta, a, P, Pn, up, use_resid):
    return arima_like(y, phi, theta, delta, a, P, Pn.copy(), up, use_resid)


sa.arima_like = repaired_like
KAPPA = 1e6
sa.make_arima = lambda phi, theta, delta, kappa=0, *rest: make_arima(
    phi, theta, delta, KAPPA, *rest)


def both_starts(fit, y):
    """The results for y and tiny changes of it, and those with twice the
    start variance, which stands for infinity in statsforecast and is
    infinite in Pascal"""
    global KAPPA
    found = [fit(v) for v in shaken(y)]
    KAPPA = 2e6
    found.append(fit(y.copy()))
    KAPPA = 1e6
    return found


def fix(values, digits=4):
    FIXTURES.append([round(float(v), digits) for v in values])
    return len(FIXTURES) - 1


def get(i):
    return np.array(FIXTURES[i], dtype=np.float64)


def item(v):
    if isinstance(v, str):
        return v
    v = float(v)
    assert math.isfinite(v), v
    return float('%.12g' % v)


def flat(x):
    return list(x) if isinstance(x, (list, tuple)) else list(np.atleast_1d(x))


def distance(expected, other):
    """As Distance in test_Forecast.pas"""
    if any(isinstance(v, str) for v in expected):
        return 0.0 if expected == other else math.inf
    if len(expected) != len(other):
        return math.inf
    a, b = np.array(expected, float), np.array(other, float)
    if len(a) == 0:
        return 0.0
    size = np.maximum(abs(a), 0.01 * abs(a).max())
    size[size == 0] = 1
    return float((abs(a - b) / size).max())


def case(op, args, *lists, others=()):
    """others has the same lists for a series with tiny changes. Where
    an optimizer stops then changes more, no other program can agree more
    closely, so the case allows ten times as much."""
    lists = [flat(x) for x in lists]
    away = [max([distance(x, flat(o[k])) for o in others], default=0.0)
            for k, x in enumerate(lists)]
    if any(v > 0.02 for v in away):
        print('unstable', op, args, ['%.2g' % v for v in away],
              file=sys.stderr)
    CASES.append(([op] + list(args), [[item(v) for v in x] for x in lists],
                  [float('%.2g' % (10 * v)) if v <= 0.02 else None
                   for v in away]))


def shaken(y):
    """The series, and three times the series with tiny changes"""
    rng = np.random.default_rng(3)
    return [y] + [y * (1 + size * rng.standard_normal(len(y)))
                  for size in (1e-10, 1e-9, 1e-8)]


# ---- series -----------------------------------------------------------------

def noise(n, sd=1.0):
    return np.array([R.gauss(0, sd) for _ in range(n)])


def season(n, period, size):
    return np.resize(noise(period, size), n)


def arma(n, phi, theta, mean=0.0):
    e = noise(n + 50)
    x = np.zeros(n + 50)
    for t in range(n + 50):
        x[t] = (e[t] + sum(p * x[t - 1 - i] for i, p in enumerate(phi)
                           if t > i)
                + sum(q * e[t - 1 - i] for i, q in enumerate(theta)
                      if t > i))
    return x[50:] + mean


T = np.arange
AIR = fix(AirPassengers)
LOG_AIR = fix(np.log(AirPassengers), 10)
AR = fix(arma(120, [0.7], [], 10))
ARMA = fix(arma(200, [0.5, 0.3], [0.4], -5))
MA = fix(arma(90, [], [0.8], 3))
NOISE = fix(noise(60) + 20)
WALK = fix(50 + np.cumsum(noise(100)))
DRIFT = fix(100 + np.cumsum(noise(80, 1.5) + 0.8))
TWICE = fix(10 + np.cumsum(np.cumsum(noise(70, 0.3) + 0.02)))
QUARTER = fix(200 + 1.5 * T(48) + season(48, 4, 12) + noise(48, 3))
WEEK = fix(80 + season(119, 7, 9) + arma(119, [0.6], []))
MONTH = fix((60 + 0.5 * T(96)) * np.exp(season(96, 12, 0.2) + noise(96, 0.05)))
HOUR = fix(30 + season(192, 24, 6) + arma(192, [0.8], []))
SHORT = fix(5 + 0.4 * T(9) + noise(9, 0.5))
TINY = fix(5 + noise(6))
SMALL = fix(1e-3 * (2 + arma(60, [0.5], [])), 8)
LARGE = fix(1e6 * (2 + 0.1 * arma(60, [0.5], [])))
ALL = [AIR, LOG_AIR, AR, ARMA, MA, NOISE, WALK, DRIFT, TWICE, QUARTER, WEEK,
       MONTH, HOUR, SHORT, TINY, SMALL, LARGE]
PERIOD = {AIR: 12, LOG_AIR: 12, QUARTER: 4, WEEK: 7, MONTH: 12, HOUR: 24}
FIRST = fix(noise(112) + 0.05 * T(112))
SECOND = fix(np.cos(T(112) / 5))
WITH_X = fix(4 + 2.5 * get(FIRST)[:100] - 3 * get(SECOND)[:100]
             + arma(100, [0.6], []))
WALK_X = fix(4 + 2.5 * get(FIRST)[:100] - 3 * get(SECOND)[:100]
             + np.cumsum(noise(100)))

# ---- simple methods ---------------------------------------------------------

for i in ALL:
    y, m = get(i), PERIOD.get(i, 3)
    for op, model in (('naive', Naive()), ('snaive', SeasonalNaive(m))):
        f = model.fit(y).predict(h=2 * m + 1, level=[80])
        if op == 'snaive' and len(y) < 2 * m + 1:
            continue
        case(op, [i, m, 2 * m + 1], f['mean'], f['lo-80'], f['hi-80'])
    # the book's NaiveMovingAverage appends each forecast to the window
    window = list(y[-m:])
    for _ in range(5):
        window.append(np.mean(window[-m:]))
    case('average', [i, m, 5], window[-5:])
    first = WindowAverage(m).fit(y).predict(1)['mean'][0]
    assert math.isclose(window[m], first, rel_tol=1e-6)
    for alpha in (0.1, 0.55):
        model = SimpleExponentialSmoothing(alpha).fit(y)
        case('ses', [i, alpha], model.predict(1)['mean'],
             model.model_['fitted'][1:])
    model = SimpleExponentialSmoothingOptimized().fit(y)
    case('ses.best', [i], model.predict(1)['mean'],
         model.model_['fitted'][1:])

# ---- exponential smoothing --------------------------------------------------


def trend_matrices(trend, phi):
    if not trend:
        return np.array([1.0]), np.array([[1.0]])
    return np.array([1.0, phi]), np.array([[1.0, phi], [0.0, phi]])


def ets_moments(fit, h):
    """Point forecasts and exact variances of an ETS model from its last
    state, by the recursion for the first two moments of the state."""
    error, trend, seasonal = fit['components'][:3]
    damped = fit['components'][3] == 'D'
    m = fit['m'] if seasonal != 'N' else 1
    alpha, beta, gamma, phi = (0.0 if math.isnan(v) else v
                               for v in fit['par'][:4])
    if not damped:
        phi = 1.0
    x = fit['states'][-1]
    k = 1 + (trend != 'N')
    s2 = fit['sigma2']
    w, F = trend_matrices(trend != 'N', phi)
    g = np.array([alpha, beta][:k])
    turn = np.roll(np.eye(m), 1, axis=0)       # the season of m steps ago
    newest = np.zeros((m, m))
    newest[0, 0] = 1
    if seasonal == 'M':
        # the products of the trend's state with each seasonal value
        z = np.kron(x[k:k + m], x[:k])
        G = np.outer(g, w)
        old = np.zeros(m)
        old[-1] = 1
        A = np.kron(turn, F)
        only = newest @ turn
        B = np.kron(turn, G) + gamma * np.kron(only, F)
        C = gamma * np.kron(only, G)
        W = np.kron(old, w)
        assert error == 'M'
    else:
        z = x[:k + (m if seasonal == 'A' else 0)].copy()
        W, A = w, F
        if seasonal == 'A':
            old = np.zeros(m)
            old[-1] = 1
            W = np.concatenate([w, old])
            A = np.block([[F, np.zeros((k, m))], [np.zeros((m, k)), turn]])
            g = np.concatenate([g, [gamma], np.zeros(m - 1)])
        B, C = np.outer(g, W), np.zeros_like(A)
    point, var = [], []
    state, mean, second = z.copy(), z.copy(), np.outer(z, z)
    spread = np.zeros_like(A)
    for _ in range(h):
        point.append(W @ state)
        state = A @ state
        if error == 'A':
            var.append(W @ spread @ W + s2)
            spread = A @ spread @ A.T + s2 * np.outer(g, g)
        else:
            var.append((1 + s2) * (W @ second @ W) - (W @ mean) ** 2)
            second = (A @ second @ A.T + s2 * (B @ second @ B.T
                      + A @ second @ C.T + C @ second @ A.T)
                      + 3 * s2 * s2 * (C @ second @ C.T))
            mean = A @ mean + s2 * (C @ mean)
    return np.array(point), np.sqrt(var)


def simulate(fit, h, runs, rng):
    error, trend, seasonal = fit['components'][:3]
    alpha, beta, gamma, phi = (0.0 if math.isnan(v) else v
                               for v in fit['par'][:4])
    if fit['components'][3] != 'D':
        phi = 1.0
    x = fit['states'][-1]
    k = 1 + (trend != 'N')
    level = np.full(runs, x[0])
    slope = np.full(runs, x[1] if k == 2 else 0.0)
    s = [np.full(runs, v) for v in x[k:]] if seasonal != 'N' else None
    out = []
    for _ in range(h):
        e = rng.normal(0, math.sqrt(fit['sigma2']), runs)
        q = level + phi * slope
        old = s.pop() if s is not None else None
        mu = q if s is None else q + old if seasonal == 'A' else q * old
        y = mu + e if error == 'A' else mu * (1 + e)
        d = y - mu
        if seasonal == 'M':
            level, slope, new = (q + alpha * d / old, phi * slope
                                 + beta * d / old, old + gamma * d / q)
        else:
            level, slope = q + alpha * d, phi * slope + beta * d
            new = old + gamma * d if s is not None else None
        if s is not None:
            s.insert(0, new)
        out.append(y)
    return np.array(out)


RNG = np.random.default_rng(1)
SIMULATED = set()


def ets_case(op, args, y, fitter):
    fit, *others = [fitter(v.copy()) for v in shaken(y)]
    m = max(fit['m'], 1)
    h = min(2 * m + 2, 28)
    mean, sd = ets_moments(fit, h)
    kind = ''.join(fit['components'][:3])
    damped = fit['components'][3] == 'D'
    f = se.forecast_ets(fit, h, level=[95])
    its_sd = (f['hi-95'] - f['mean']) / Z95
    if not damped:
        assert np.allclose(mean, f['mean'], rtol=1e-9), kind
    if kind[2] == 'N' and not damped:
        assert np.allclose(sd, its_sd, rtol=1e-6), (kind, sd, its_sd)
    if (kind, damped) not in SIMULATED:
        SIMULATED.add((kind, damped))
        runs = simulate(fit, h, 400000, RNG)
        spread = runs.std(axis=1)
        assert np.allclose(spread, sd, rtol=0.012), (kind, spread / sd)
        assert (abs(runs.mean(axis=1) - mean) < 0.01 * abs(mean)
                + 5 * sd / 600).all(), kind
    if kind[0] == 'A':
        alpha, beta, gamma, phi = fit['par'][:4]
        model = ETSModel(pd.Series(y), error='add',
                         trend='add' if kind[1] == 'A' else None,
                         damped_trend=damped,
                         seasonal='add' if kind[2] == 'A' else None,
                         seasonal_periods=m if kind[2] == 'A' else None)
        first = fit['states'][0]
        k = 1 + (kind[1] == 'A')
        par = [alpha] + ([beta] if k == 2 else [])
        par += [gamma] if kind[2] == 'A' else []
        par += [phi] if damped else []
        par += list(first[:k]) + list(first[k:k + m] if kind[2] == 'A'
                                      else [])
        smooth = model.smooth(par)
        frame = smooth.get_prediction(len(y), len(y) + h - 1)
        assert np.allclose(np.asarray(smooth.forecast(h)), mean, rtol=1e-7)
        assert np.allclose(np.asarray(frame.forecast_variance)
                           / smooth.scale, sd ** 2 / fit['sigma2'],
                           rtol=1e-7), kind


    def lists(fit):
        return ([fit['method'].replace(' ', '')],
                [v for v in fit['par'][:4] if not math.isnan(v)],
                [fit['loglik'], fit['aic'], fit['aicc'], fit['bic']],
                [fit['sigma2']], *ets_moments(fit, h), fit['fitted'][:15])
    case(op, args + [h], *lists(fit), others=[lists(f) for f in others])


def ets(i, m, model, damped):
    try:
        ets_case('ets', [i, m, model, {None: 0, True: 1, False: 2}[damped]],
                 get(i), lambda y: se.ets_f(y, m, model=model, damped=damped))
    except Exception as e:
        if isinstance(e, AssertionError):
            raise
        REFUSED[str(e)] = REFUSED.get(str(e), 0) + 1


REFUSED = {}
for i in ALL:
    ets(i, PERIOD.get(i, 1), 'ZZZ', None)
    ets(i, 1, 'ZZN', None)
    for model in ('ANN', 'MNN', 'AAN', 'MAN'):
        for damped in (False, True):
            if damped and model[1] == 'N':
                continue
            ets(i, 1, model, damped)
for i in (AIR, LOG_AIR, QUARTER, WEEK, MONTH):
    for model in ('ANA', 'MNA', 'MNM', 'AAA', 'MAA', 'MAM'):
        for damped in (False, True):
            if damped and model[1] == 'N':
                continue
            ets(i, PERIOD[i], model, damped)
for i in (AIR, DRIFT, QUARTER):
    for error in 'AM':
        ets_case('holt', [i, error], get(i),
                 lambda y: Holt(error_type=error).fit(y).model_)
        if i in PERIOD:
            ets_case('hw', [i, PERIOD[i], error], get(i),
                     lambda y: HoltWinters(PERIOD[i], error).fit(y).model_)

# ---- ARIMA ------------------------------------------------------------------


def sarimax(y, order, seasonal, trend, xreg):
    d = order[1] + seasonal[1]
    exog = [] if xreg is None else [xreg]
    if trend:
        t = np.arange(1, len(y) + 1.0)
        exog.insert(0, (np.ones_like(t) if d == 0 else t)[:, None])
    exog = np.hstack(exog) if exog else None
    return sm.tsa.SARIMAX(y, exog, order=order, seasonal_order=seasonal,
                          simple_differencing=True, concentrate_scale=True)


def arima_lists(y, fit, h, xreg=None):
    f = sa.forecast_arima(fit, h, level=[95], xreg=xreg)
    f = {k: np.asarray(v) for k, v in f.items() if k in ('mean', 'upper')}
    sd = (np.asarray(f['upper']).reshape(-1) - f['mean']) / Z95
    p, q, P, Q, m, d, D = fit['arma']
    return ([p, d, q, P, D, Q],
            list(fit['coef'].values()),
            [fit['loglik'], fit['aic'], fit['aicc'], fit['bic']],
            [fit['sigma2']], f['mean'], sd,
            np.asarray(fit['residuals'])[-5:])


def big_start(ar, ma):
    """Near a unit root the first values do not count in R, statsforecast and
    Pascal, but do in statsmodels, so the likelihoods cannot be compared."""
    return len(ar) > 1 and sm.tsa.ArmaProcess(ar, ma).acovf(2)[0] >= 1e4


def at_edge(phi, order, seasonal):
    """Whether a seasonal model of a series with a plain difference only has a
    root within 0.0001 of the unit circle: the season never changes. The drift
    and the moving average are then hardly determined."""
    return (order[1] > 0 and seasonal[0] > 0
            and max(abs(np.roots([1, *-np.asarray(phi)]))) > 0.9999)


def likelihood_case(i, order, constant, xreg, value, edge):
    """The last number is how much lower the likelihood may be"""
    case('arima.likelihood', [i, order, int(constant), xreg or [],
                              2.0 if edge else 0.2], [value])


def arima(i, order, seasonal=(0, 0, 0), m=1, constant=True, xreg=None):
    y = get(i)
    d = order[1] + seasonal[1]
    h = min(2 * m + 3, 30)
    x = future = None
    if xreg:
        x = np.column_stack([get(k) for k in xreg])
        x, future = x[:len(y)], x[len(y):len(y) + h]
    model = sarimax(y, order, tuple(seasonal) + (m if m > 1 else 0,),
                    constant and d < 2, x)
    whole = [order[0], order[1], order[2], *seasonal, m]
    try:
        fit, *others = both_starts(lambda v: sa.Arima(
            v, order=order, seasonal={'order': seasonal, 'period': m},
            xreg=x, include_mean=constant,
            include_drift=constant and d == 1, method='CSS-ML'), y)
        k = order[0] + order[2] + seasonal[0] + seasonal[2]
        coefs = list(fit['coef'].values())
        llf = model.loglike(np.array(coefs[k:] + coefs[:k]))
        agrees = abs(llf - fit['loglik']) < 0.01
        assert agrees or k > 0
    except ValueError:
        agrees = False
    if agrees and at_edge(fit['model']['phi'], order, seasonal):
        # Where an optimizer stops here depends on the last digit of the
        # logarithm, so only the likelihood is compared.
        likelihood_case(i, whole, constant, xreg, fit['loglik'], True)
        return
    if agrees:
        case('arima', [i, whole, int(constant), xreg or [], h],
             *arima_lists(y, fit, h, future),
             others=[arima_lists(y, f, h, future) for f in others])
        return
    # The start values are not stationary, and all is NaN in Python; or the
    # model is near a unit root, where the start covariance of statsforecast
    # is not exact.
    try:
        best = model.fit(disp=0, maxiter=2000)
    except np.linalg.LinAlgError:
        return
    if big_start(best.polynomial_reduced_ar, best.polynomial_reduced_ma):
        return
    likelihood_case(i, whole, constant, xreg, best.llf,
                    at_edge(-best.polynomial_reduced_ar[1:], order, seasonal))


arima(AIR, (2, 1, 1), (0, 1, 0), 12, False)
assert abs(CASES[-1][1][2][1] - 1017.848) < 1e-3          # as R prints it
arima(LOG_AIR, (0, 1, 1), (0, 1, 1), 12, False)
assert abs(CASES[-1][1][2][0] - 244.70) < 5e-3            # as R prints it
for i in ALL:
    for order in ((0, 0, 0), (1, 0, 0), (0, 0, 1), (2, 0, 1), (0, 1, 0),
                  (1, 1, 0), (0, 1, 1), (2, 1, 2), (0, 2, 1), (1, 2, 0)):
        for constant in (True, False):
            if constant and order[1] == 2:
                continue
            if len(FIXTURES[i]) < 20 and sum(order) > 2:
                continue
            if i == LARGE and order == (0, 1, 1) and constant:
                # the optimizer stops early, where depends on rounding
                continue
            arima(i, order, constant=constant)
for i in (AIR, LOG_AIR, QUARTER, WEEK, MONTH):
    for order, seasonal in (((1, 0, 0), (1, 0, 0)), ((0, 1, 1), (0, 1, 1)),
                            ((1, 0, 1), (0, 1, 1)), ((0, 0, 0), (2, 1, 0)),
                            ((2, 1, 0), (1, 0, 1)), ((1, 0, 0), (0, 1, 0))):
        arima(i, order, seasonal, PERIOD[i])
arima(HOUR, (1, 0, 0), (0, 1, 1), 24)
for i in (WITH_X, WALK_X):
    for order in ((1, 0, 0), (0, 1, 1), (1, 1, 1), (0, 0, 0)):
        for constant in (True, False):
            arima(i, order, constant=constant, xreg=[FIRST, SECOND])
    arima(i, (1, 0, 0), (0, 1, 1), 4, xreg=[FIRST])

# ---- AutoARIMA --------------------------------------------------------------


def auto(i, m, h, xreg=None, **options):
    y = get(i)
    x = future = None
    if xreg:
        x = np.column_stack([get(k) for k in xreg])
        x, future = x[:len(y)], x[len(y):len(y) + h]
    options.setdefault('approximation', False)
    fit, *others = both_starts(lambda v: sa.auto_arima_f(
        v, period=m, xreg=x, **options), y)
    case('auto', [i, m, h, xreg or [], options],
         *arima_lists(y, fit, h, future),
         others=[arima_lists(y, f, h, future) for f in others])


for i in ALL:
    if i == HOUR:
        auto(i, 24, 26, approximation=True)
        continue
    m = PERIOD.get(i, 1)
    auto(i, m, 2 * m + 1)
    if m > 1:
        auto(i, 1, 4)
        auto(i, m, 3, approximation=True)
    else:
        auto(i, 1, 3, approximation=True)
        auto(i, 1, 3, stepwise=False, max_p=2, max_q=2)
auto(ARMA, 1, 3, ic='bic')
auto(ARMA, 1, 3, ic='aic')
auto(AR, 1, 3, d=1)
auto(AR, 1, 3, allowmean=False)
auto(DRIFT, 1, 3, allowdrift=False)
auto(DRIFT, 1, 3, max_d=0)
auto(QUARTER, 4, 5, D=0)
auto(QUARTER, 4, 5, D=1, d=0, start_p=0, start_q=0, start_P=0, start_Q=0)
auto(QUARTER, 4, 5, stepwise=False, max_p=1, max_q=1, max_P=1, max_Q=1,
     max_order=3)
auto(WITH_X, 1, 5, xreg=[FIRST, SECOND])
auto(WALK_X, 1, 5, xreg=[FIRST, SECOND])
auto(WITH_X, 4, 5, xreg=[FIRST])

for i in ALL + [FIRST, SECOND, WITH_X, WALK_X]:
    case('ndiffs', [i], [float(sa.ndiffs(get(i)))])
    for m in (4, 7, 12, 24):
        if len(FIXTURES[i]) >= 2 * m:
            case('nsdiffs', [i, m], [float(sa.nsdiffs(get(i), period=m))])

print('refused:', REFUSED, file=sys.stderr)

# ---- output -----------------------------------------------------------------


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
w('{ forecast_goldens.inc - generated by src/forecast_goldens.py\n'
  '  from statsforecast %s, statsmodels %s and SciPy %s\n'
  '  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((statsforecast.__version__, sm.__version__, scipy.__version__)
     + sys.version_info[:2]))
array('ForecastFixtures', FIXTURES)
array('ForecastCases', [c[0] for c in CASES])
array('ForecastExpected', [c[1] for c in CASES])
array('ForecastTolerances', [c[2] for c in CASES])
