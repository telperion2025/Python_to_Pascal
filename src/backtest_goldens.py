#!/usr/bin/env python3.12
"""Generate units/fpc/Backtest/backtest_goldens.inc.

    python3.12 -m venv venv
    venv/bin/pip install vectorbt==1.2.3 empyrical-reloaded==0.7.3 \
        pyfolio-reloaded==0.10.3 pandas==3.1.2 numpy==2.5.5
    venv/bin/python src/backtest_goldens.py \
        > units/fpc/Backtest/backtest_goldens.inc

Every expected value is what VectorBT, Empyrical, Pyfolio or SciPy
returned; VectorBT counts 252 days a year here. The walk-forward test
follows the code of the book. Deterministic (fixed random seed).

BacktestFixtures are JSON lists of numbers, null for a missing value. A
case is a JSON list [operation, arguments ...], where a fixture is given
by its number, and the expected value a JSON list of lists of numbers.
"""

import json
import math
import random
import sys
import warnings
from importlib.metadata import version

import empyrical as ep
import numpy as np
import pandas as pd
import pyfolio.timeseries as pt
import scipy.stats as st
import vectorbt as vbt

warnings.simplefilter('ignore')
vbt.settings.returns['year_freq'] = '252 days'
R = random.Random(20261224)
FIXTURES = []
CASES = []


def fix(values, digits=6):
    FIXTURES.append([None if math.isnan(v) else round(float(v), digits)
                     for v in values])
    return len(FIXTURES) - 1


def get(i):
    return pd.Series([np.nan if v is None else v for v in FIXTURES[i]],
                     pd.date_range('2020-01-01', periods=len(FIXTURES[i])),
                     float)


def number(v):
    v = float(v)
    if math.isnan(v):
        return None
    return 'inf' if math.isinf(v) else float('%.14g' % v)


def case(op, args, *lists):
    CASES.append(([op] + list(args),
                  [[number(v) for v in np.atleast_1d(np.asarray(x, float))]
                   for x in lists]))


def walk(n, start=100.0, sd=0.02, drift=0.0):
    return fix(start * np.exp(np.cumsum(
        [R.gauss(drift, sd) for _ in range(n)])), 4)


def signals(n, chance):
    return fix([R.random() < chance for _ in range(n)])


# ---- simulation ------------------------------------------------------------

PRICES = [walk(80), walk(120, 20, 0.03, 0.002), walk(60, 900, 0.01, -0.003),
          walk(1), walk(2)]
COSTS = [(0, 0, 0), (0.001, 0, 0), (0, 0.25, 0), (0.002, 0.1, 0.003),
         (0, 0, 0.01)]
for p in PRICES:
    price = get(p)
    n = len(price)
    fill = fix([v * math.exp(R.gauss(0, 0.01)) for v in price], 4)
    for direction in ('longonly', 'shortonly', 'both'):
        for fees, fixed, slippage in COSTS if n > 2 else COSTS[3:4]:
            for size, chance, at in ((0, 0.1, -1), (0, 0.4, fill),
                                     (0.05, 0.2, -1)):
                a, b = signals(n, chance), signals(n, chance)
                pf = vbt.Portfolio.from_signals(
                    price, get(a) > 0, get(b) > 0,
                    price=price if at < 0 else get(at),
                    size=size or np.inf, fees=fees, fixed_fees=fixed,
                    slippage=slippage, direction=direction, freq='1D')
                assert pf.value().min() > 0
                o, t = pf.orders.records, pf.trades.records
                closed = pf.trades.closed
                case('signals', [p, a, b, at, direction, fees, fixed,
                                 slippage, size],
                     pf.value(), pf.cash(), pf.assets(), pf.returns(),
                     o['idx'], o['size'] * np.where(o['side'] == 0, 1, -1),
                     o['price'], o['fees'],
                     t['direction'], t['status'] == 0, t['size'],
                     t['entry_idx'], t['exit_idx'], t['entry_price'],
                     t['exit_price'], t['entry_fees'], t['exit_fees'],
                     t['pnl'], t['return'],
                     [pf.total_return()],
                     [closed.win_rate()], [closed.profit_factor()],
                     [closed.expectancy()], [pf.position_coverage()])
    pf = vbt.Portfolio.from_holding(price, fees=0.001, freq='1D')
    case('hold', [p, 0.001], pf.value(), [pf.total_return()])

# ---- walk-forward: chapter 6 of the book -----------------------------------

for p, n, window, test, low, high, direction in (
        (walk(400), 5, 200, 60, 5, 14, 'both'),
        (walk(300, 50, 0.03), 4, 150, 50, 3, 12, 'longonly'),
        (walk(260), 1, 200, 50, 8, 12, 'both')):
    price = get(p).reset_index(drop=True)
    (inside, i_index), (outside, o_index) = price.vbt.rolling_split(
        n=n, window_len=window, set_lens=(test,), left_to_right=False)
    inside, outside = (pd.DataFrame(np.asarray(x).reshape(len(x), n))
                       for x in (inside, outside))
    kwargs = dict(direction=direction, freq='1D')
    windows = np.arange(low, high + 1)
    fast, slow = vbt.MA.run_combs(inside, windows, r=2,
                                  short_names=['fast', 'slow'])
    scores = vbt.Portfolio.from_signals(
        inside, fast.ma_crossed_above(slow), fast.ma_crossed_below(slow),
        **kwargs).sharpe_ratio().to_numpy().reshape(-1, n)
    pairs = [(a, b) for a in windows for b in windows if a < b]
    best = [pairs[k] for k in np.nanargmax(scores, axis=0)]
    fast = vbt.MA.run(outside, [a for a, _ in best], per_column=True)
    slow = vbt.MA.run(outside, [b for _, b in best], per_column=True)
    found = vbt.Portfolio.from_signals(
        outside, fast.ma_crossed_above(slow), fast.ma_crossed_below(slow),
        **kwargs).sharpe_ratio()
    case('walk', [p, n, window, test, low, high, direction],
         [x[0] for x in i_index], [x[-1] for x in i_index],
         [x[0] for x in o_index], [x[-1] for x in o_index],
         [a for a, _ in best], [b for _, b in best],
         np.nanmax(scores, axis=0), found, scores[:, 0])

# ---- returns ---------------------------------------------------------------


def returns(n, sd=0.02, drift=0.0005, gaps=0.0):
    return fix([math.nan if R.random() < gaps else R.gauss(drift, sd)
                for _ in range(n)])


SERIES = [returns(250), returns(60, 0.05), returns(400, 0.01, 0.002),
          returns(40, 0.02, -0.01), returns(21), returns(5), returns(2),
          fix([0.01] * 6), fix([0.01, 0.02, 0.0, 0.03]),
          fix([-0.01, -0.02, -0.03]), fix([0.0] * 5),
          fix([-0.1, 0.05, 0.02, 0.1, -0.2, 0.3, -0.05])]
BENCHMARK = {len(FIXTURES[i]): i for i in
             (returns(250), returns(60), returns(400), returns(40))}


def none_if(bad, value):
    return math.nan if bad else value


for i in SERIES:
    r = get(i)
    steady = r.nunique() < 2
    case('cum', [i, 0], ep.cum_returns(r))
    case('cum', [i, 50], ep.cum_returns(r, 50))
    case('drawdown', [i], ep.stats.drawdown_series(r))
    for years in (252, 12):
        k = dict(annualization=years)
        case('ratios', [i, years], *[[x] for x in (
            ep.cum_returns_final(r), ep.annual_return(r, **k),
            ep.annual_volatility(r, **k),
            ep.downside_risk(r, 0.0001, **k),
            none_if(steady, ep.sharpe_ratio(r, 0.0001, **k)),
            none_if(r.min() >= 0.0001, ep.sortino_ratio(r, 0.0001, **k)),
            ep.calmar_ratio(r, **k), ep.omega_ratio(r, 0.0001, 0.02, years),
            ep.omega_ratio(r, annualization=1), ep.max_drawdown(r))])
    case('tails', [i], *[[x] for x in (
        ep.value_at_risk(r), ep.value_at_risk(r, 0.2),
        ep.conditional_value_at_risk(r),
        ep.conditional_value_at_risk(r, 0.2),
        none_if(r.quantile(0.05) == 0, ep.tail_ratio(r)),
        none_if(steady, st.skew(r)), none_if(steady, st.kurtosis(r)),
        none_if((r == 0).all(), ep.stability_of_timeseries(r)))])
    for w in (2, 20):
        x = pt.rolling_sharpe(r, w)
        case('rolling', [i, w], pt.rolling_volatility(r, w),
             x.where(~r.rolling(w).apply(lambda v: v.min() == v.max())
                     .eq(1)))
    where = {d: k for k, d in enumerate(r.index)}
    top = pt.get_top_drawdowns(r, 5)
    case('top', [i, 5], *zip(*[
        (where[a], where[b], -1 if pd.isnull(c) else where[c])
        for a, b, c in top])) if top else case('top', [i, 5], [], [], [])
    if len(r) in BENCHMARK and len(r) > 30:
        b = get(BENCHMARK[len(r)])
        case('benchmark', [i, BENCHMARK[len(r)]], [ep.beta(r, b)],
             [ep.alpha(r, b, 0.0001)], [ep.excess_sharpe(r, b)])

# missing values
i = returns(120, gaps=0.1)
r = get(i)
case('cum', [i, 0], ep.cum_returns(r))
case('drawdown', [i], ep.stats.drawdown_series(r))
case('missing', [i], *[[x] for x in (
    ep.sharpe_ratio(r), ep.sortino_ratio(r), ep.annual_volatility(r),
    ep.max_drawdown(r), ep.value_at_risk(r),
    ep.conditional_value_at_risk(r), ep.annual_return(r.dropna()))])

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
w('{ backtest_goldens.inc - generated by src/backtest_goldens.py\n'
  '  from VectorBT %s, empyrical-reloaded %s and pyfolio-reloaded %s\n'
  '  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % (tuple(version(name) for name in ('vectorbt', 'empyrical-reloaded',
                                      'pyfolio-reloaded'))
     + sys.version_info[:2]))
array('BacktestFixtures', FIXTURES)
array('BacktestCases', [c for c, _ in CASES])
array('BacktestExpected', [e for _, e in CASES])
