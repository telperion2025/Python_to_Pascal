#!/usr/bin/env python3.13
"""Generate units/fpc/Forecast/forecastmore_goldens.inc: Theta, TBATS,
intermittent demand, MSTL and waves.

    python3.13 -m venv venv
    venv/bin/pip install statsforecast==2.1.1
    venv/bin/python src/forecastmore_goldens.py \
        > units/fpc/Forecast/forecastmore_goldens.inc

Every expected value is what statsforecast or numpy returned, with one
exception: the standard errors of the Theta method. statsforecast draws them
from paths that do not follow the equations of the fitted model. Here they
are drawn from the state equations of the model itself, with many more
paths, so they carry a random error of about half a percent.

MoreSeries are the series as JSON lists. MoreExpected holds a JSON list of
numbers for each name in MoreNames.
"""

import json
import sys
import warnings

import numpy as np
import statsforecast
from statsforecast.models import (ADIDA, IMAPA, MSTL, TSB, AutoTBATS,
                                  CrostonClassic, CrostonOptimized,
                                  CrostonSBA)
from statsforecast.tbats import (_compute_sigmah, tbats_forecast,
                                 tbats_selection)
from statsforecast.theta import auto_theta, forecast_theta
from statsforecast.utils import AirPassengers
from statsmodels.tsa.seasonal import seasonal_decompose

warnings.simplefilter('ignore')
r = np.random.RandomState(1)
t = np.arange(240)
NOISE = r.normal(size=242)
SERIES = [
    AirPassengers.astype(float),
    np.cumsum(r.normal(size=80)) + 20,
    r.normal(size=60) + np.tile([1, -2, .5, 3.], 15),
    10 + 3 * np.sin(2 * np.pi * t / 7) + 4 * np.cos(2 * np.pi * t / 28)
    + r.normal(size=240) * .8,
    20 + .05 * t + 5 * np.sin(2 * np.pi * t / 12) + NOISE[2:]
    + .6 * NOISE[1:-1],
    np.where(r.random_sample(90) < .3, r.poisson(4, 90) + 1, 0),
    np.where(r.random_sample(50) < .6, np.round(r.exponential(9, 50)) + 1, 0),
]
SERIES = [np.round(s, 3).astype(float) for s in SERIES]
CASES = []


def case(name, *lists):
    CASES.append((name, [float(v) for part in lists for v in np.ravel(part)]))


# ---- Theta ------------------------------------------------------------------


def theta_paths(model, h, kind, count=100000):
    """Standard deviations of paths of the fitted model"""
    level, mean, a, b, _ = (np.full(count, v) for v in model['states'][-1])
    alpha, theta = model['par']['alpha'], model['par']['theta']
    errors = model['residuals'][3:]
    if model.get('decompose'):
        season = np.resize(model['season'], len(model['residuals']))[3:]
        errors = (errors / season if model['decomposition_type']
                  == 'multiplicative' else errors - season)
    sigma = np.std(errors, ddof=1)
    out = []
    for i in range(model['n'], model['n'] + h):
        y = level + (1 - 1 / theta) * (a * (1 - alpha) ** i + b * (
            1 - (1 - alpha) ** (i + 1)) / alpha)
        y = y + r.normal(size=count) * sigma
        out.append(np.std(y))
        before = mean
        level = alpha * y + (1 - alpha) * level
        mean = (i * mean + y) / (i + 1)
        if kind in ('DSTM', 'DOTM'):
            b = ((i - 1) * b + 6 * (y - before) / (i + 1)) / (i + 2)
            a = mean - b * (i + 2) / 2
    if model.get('decompose') and model['decomposition_type'] == \
            'multiplicative':
        out = out * np.resize(model['seas_forecast']['mean'], h)
    return out


for i, m in ((0, 12), (1, 1), (2, 4), (4, 12)):
    for kind in (None, 'STM', 'OTM', 'DSTM', 'DOTM'):
        f = auto_theta(SERIES[i], m, model=kind)
        if f.get('decompose'):
            # the season of each value
            kindof = f['decomposition_type']
            f['season'] = seasonal_decompose(SERIES[i], model=kindof,
                                             period=m).seasonal[:m]
        name = 'theta %d %s' % (i, kind or 'Auto')
        case(name, ['STM OTM DSTM DOTM'.split().index(f['modeltype'])],
             list(f['par'].values()), f['mse'], forecast_theta(f, 15)['mean'])
        if kind:
            case(name + ' sd', theta_paths(f, 15, kind))

# ---- TBATS ------------------------------------------------------------------

for i, periods in ((0, [12]), (3, [7, 28]), (4, [12]), (4, [4, 12])):
    for box_cox in (False, True):
        for trend, damped in ((False, False), (True, False), (True, True)):
            for arma in (False, True):
                f = tbats_selection(SERIES[i], np.array(periods), box_cox, 0,
                                    1, trend, damped, arma)
                name = 'tbats %d %s %d%d%d%d' % (
                    i, periods[0], box_cox, trend, damped, arma)
                case(name, f['aic'], [f['p'], f['q']], f['k_vector'])
                case(name + ' f', tbats_forecast(f, 8)['mean'],
                     _compute_sigmah(f, 8))
f = AutoTBATS(12).fit(SERIES[0]).predict(6, level=[80])
case('tbats auto', f['mean'], f['lo-80'], f['hi-80'])

# ---- demand that is often zero ----------------------------------------------

for i in (5, 6):
    for model in (CrostonClassic(), CrostonOptimized(), CrostonSBA(),
                  TSB(.2, .1), ADIDA(), IMAPA()):
        case('demand %d %s' % (i, model),
             model.forecast(SERIES[i], 1)['mean'])

# ---- seasons ----------------------------------------------------------------

for i, periods in ((0, [12]), (3, [7, 28]), (4, [12])):
    f = MSTL(periods).forecast(SERIES[i], 30, level=[95])
    case('mstl %d' % i, f['mean'], f['lo-95'], f['hi-95'])
for i, waves in ((0, 6), (1, 3), (3, 1)):
    y = SERIES[i]
    n = len(y)
    x = np.arange(n)
    line = np.polyfit(x, y, 1) if i != 3 else np.zeros(2)
    f = np.fft.rfft(y - np.polyval(line, x))
    keep = np.argsort(-abs(f), kind='stable')[:waves]
    g = np.zeros_like(f)
    g[keep] = f[keep]
    case('fft %d' % i, np.fft.irfft(g, n)[:20]
         + np.polyval(line, np.arange(n, n + 20)))

# ---- output -----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s), 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


def packed(values):
    return '[' + ','.join('%d' % v if v == int(v) and abs(v) < 1e15
                          else '%.12g' % v for v in values) + ']'


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ forecastmore_goldens.inc - generated by src/forecastmore_goldens.py\n'
  '  from statsforecast %s and numpy %s on CPython %d.%d.\n'
  '  Do not edit by hand. }\n\nconst\n'
  % ((statsforecast.__version__, np.__version__) + sys.version_info[:2]))
array('MoreSeries', [packed(s) for s in SERIES])
array('MoreNames', [n for n, _ in CASES])
array('MoreExpected', [packed(v) for _, v in CASES])
