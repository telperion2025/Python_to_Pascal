#!/usr/bin/env python3.12
"""Generate units/fpc/Indicators/indicators_goldens.inc.

    python3.12 -m venv venv
    venv/bin/pip install TA-Lib==0.8.4 vectorbt==1.2.3 pandas==3.1.2 numpy==2.5.5
    venv/bin/python src/indicators_goldens.py \
        > units/fpc/Indicators/indicators_goldens.inc

Every expected value is what TA-Lib, VectorBT or pandas returned. The
SuperTrend and Parkinson's estimate, which the book writes out itself, are
computed here from its definitions over the ATR of TA-Lib and the windows
of pandas. Deterministic (fixed random seed).

IndicatorFixtures are JSON lists of numbers, null for a missing value; the
prices come in fives (open, high, low, close, volume). A case is a JSON
list [operation, number of the first fixture, arguments ...] and the
expected value a JSON list of lists of numbers.
"""

import json
import math
import random
import sys
from fractions import Fraction

import numpy as np
import pandas as pd
import talib
import vectorbt as vbt

R = random.Random(20261224)
FIXTURES = []
CASES = []


def fix(values, digits=4):
    FIXTURES.append([None if math.isnan(v) else round(float(v), digits)
                     for v in values])
    return len(FIXTURES) - 1


def get(i):
    return np.array([np.nan if v is None else v for v in FIXTURES[i]], float)


def number(v):
    v = float(v)
    if math.isnan(v):
        return None
    assert not math.isinf(v)
    return float('%.14g' % v)


def case(op, args, *lists):
    CASES.append(([op] + list(args),
                  [[number(v) for v in np.asarray(x, float)] for x in lists]))


def bars(n, start=100.0, sd=0.02, digits=4, flat=(), missing=0):
    """A random walk; no change at all on the bars in flat."""
    last = start
    rows = []
    for i in range(n):
        if i in flat:
            rows.append([last] * 4 + [0])
            continue
        o = last * math.exp(R.gauss(0, sd / 3))
        c = o * math.exp(R.gauss(0, sd))
        h = max(o, c) * math.exp(abs(R.gauss(0, sd / 2)))
        low = min(o, c) * math.exp(-abs(R.gauss(0, sd / 2)))
        rows.append([round(v, digits) for v in (o, h, low, c)]
                    + [R.randint(1000, 90000)])
        last = rows[-1][3]
    for i in range(missing):
        rows[i] = [math.nan] * 5
    first = len(FIXTURES)
    for column in zip(*rows):
        fix(column, digits)
    return first


def exact_mean(i, n):
    x = [None if v is None else Fraction(str(v)) for v in FIXTURES[i]]
    return pd.Series([
        math.nan if k < n - 1 or None in x[k - n + 1:k + 1]
        else float(sum(x[k - n + 1:k + 1]) / n) for k in range(len(x))])


PRICES = [
    bars(160),
    bars(90, 20.0, 0.05, 1),                    # equal prices happen often
    bars(120, 50.0, 0.03, 2, range(40, 75)),    # does not move for a while
    bars(70, 3000.0, 0.01, 2, range(0, 20)),    # nor at the start
    bars(100, 80.0, 0.02, 3, (), 9),            # starts later
    bars(12), bars(3), bars(1),                 # too short
]

for first in PRICES:
    o, h, l, c, v = (get(first + i) for i in range(5))
    s, sh, sl, sv = (pd.Series(x) for x in (c, h, l, v))
    typical = (h + l + c) / 3

    def one(op, f, *periods):
        for p in periods:
            case(op, [first, p], f(p))

    one('sma', lambda p: talib.SMA(c, p), 2, 5, 30)
    one('vbt.ma', lambda p: vbt.MA.run(s, p).ma, 1, 10)
    one('ema', lambda p: talib.EMA(c, p), 2, 5, 30)
    one('wma', lambda p: talib.WMA(c, p), 2, 9, 30)
    one('vwap', lambda p: (s * sv).rolling(p).sum().div(
        sv.rolling(p).sum().replace(0, np.nan)), 1, 14)
    one('mom', lambda p: talib.MOM(c, p), 1, 10)
    one('roc', lambda p: talib.ROC(c, p), 1, 10)
    one('rsi', lambda p: talib.RSI(c, p), 2, 7, 14)
    one('willr', lambda p: talib.WILLR(h, l, c, p), 2, 14)
    one('cci', lambda p: talib.CCI(h, l, c, p), 2, 14, 20)
    one('plus_di', lambda p: talib.PLUS_DI(h, l, c, p), 2, 14)
    one('minus_di', lambda p: talib.MINUS_DI(h, l, c, p), 2, 14)
    one('adx', lambda p: talib.ADX(h, l, c, p), 2, 5, 14)
    one('mfi', lambda p: talib.MFI(h, l, c, v, p), 2, 14)
    one('atr', lambda p: talib.ATR(h, l, c, p), 1, 7, 14)
    # not over one bar, for which TA-Lib gives the TRANGE
    one('natr', lambda p: talib.NATR(h, l, c, p), 2, 14)
    one('max', lambda p: s.rolling(p).max(), 1, 4, 20)
    one('min', lambda p: s.rolling(p).min(), 1, 4, 20)

    # over the exact windows, because the moving sums of pandas leave a
    # little where the price is flat
    one('std', lambda p: s.rolling(p).apply(
        lambda w: np.std(w - w[0], ddof=1), raw=True), 2, 20)
    one('zscore', lambda p: s.rolling(p).apply(
        lambda w: np.nan if w.min() == w.max()
        else (w[-1] - w.mean()) / w.std(ddof=1), raw=True), 5, 21)
    one('volatility', lambda p: s.pct_change(fill_method=None).rolling(p)
        .apply(lambda w: np.std(w, ddof=1), raw=True) * 252 ** 0.5, 5, 22)
    one('parkinson', lambda p: (np.log(sh / sl) ** 2 / (4 * np.log(2)))
        .rolling(p).apply(lambda w: (252 * w.mean()) ** 0.5, raw=True),
        5, 14)
    one('pct_change', lambda p: s.pct_change(p, fill_method=None), 1, 5)
    one('log_return', lambda p: np.log(s / s.shift(p)), 1, 3)
    one('forward', lambda p: s.pct_change(p, fill_method=None).shift(-p),
        1, 5)
    if len(c) > 1 and s.nunique() > 1:
        case('standardize', [first], (s - s.mean()) / s.std())

    case('obv', [first], talib.OBV(c, v))
    case('trange', [first], talib.TRANGE(h, l, c))
    case('medprice', [first], talib.MEDPRICE(h, l))
    case('typprice', [first], talib.TYPPRICE(h, l, c))
    for a in ((12, 26, 9), (3, 10, 4), (5, 6, 1)):
        case('macd', [first, *a], *talib.MACD(c, *a))
    for p, w in ((20, 2.0), (5, 1.5)):
        case('bbands', [first, p, w], *talib.BBANDS(c, p, w, w))
    for a in ((14, 3, 3), (5, 1, 3), (5, 3, 1)):
        case('stoch', [first, *a], *talib.STOCH(
            h, l, c, fastk_period=a[0], slowk_period=a[1],
            slowk_matype=0, slowd_period=a[2], slowd_matype=0))

    # ---- SuperTrend: chapter 6 of the book ----
    for p, m in ((7, 3.0), (4, 1.0), (10, 2.5)):
        middle = talib.MEDPRICE(h, l)
        width = m * talib.ATR(h, l, c, p)
        upper, lower = middle + width, middle - width
        way = [1]
        for i in range(1, len(c)):
            if c[i] > upper[i - 1]:
                way.append(1)
            elif c[i] < lower[i - 1]:
                way.append(-1)
            else:
                way.append(way[-1])
                if way[-1] > 0 and lower[i] < lower[i - 1]:
                    lower[i] = lower[i - 1]
                if way[-1] < 0 and upper[i] > upper[i - 1]:
                    upper[i] = upper[i - 1]
        up = np.array(way) > 0
        case('supertrend', [first, p, m], np.where(up, lower, upper), way,
             np.where(up, lower, np.nan), np.where(up, np.nan, upper))

    # ---- crossings ----
    # over exact means: the moving sums of VectorBT can cross a bar early
    # or late where the averages are equal
    for a, b in ((2, 5), (10, 30)):
        fast, slow = exact_mean(first + 3, a), exact_mean(first + 3, b)
        case('cross', [first, a, b], fast.vbt.crossed_above(slow),
             fast.vbt.crossed_below(slow))
    level = float(np.nanmedian(c))
    case('cross.level', [first, level], s.vbt.crossed_above(level),
         s.vbt.crossed_below(level))

# whole numbers: equal ones, and missing ones in between
for n in (30, 60, 120):
    a, b = (fix([math.nan if R.random() < 0.05 else R.randint(0, 3)
                 for _ in range(n)]) for _ in range(2))
    sa, sb = pd.Series(get(a)), pd.Series(get(b))
    case('cross.raw', [a, b], sa.vbt.crossed_above(sb),
         sa.vbt.crossed_below(sb))
    signals = sa.vbt.crossed_above(sb)
    for k in (1, 3):
        case('fshift', [a, b, k], signals.vbt.signals.fshift(k))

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
w('{ indicators_goldens.inc - generated by src/indicators_goldens.py\n'
  '  from TA-Lib %s, VectorBT %s and pandas %s\n'
  '  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((talib.__version__, vbt.__version__, pd.__version__)
     + sys.version_info[:2]))
array('IndicatorFixtures', FIXTURES)
array('IndicatorCases', [c for c, _ in CASES])
array('IndicatorExpected', [e for _, e in CASES])
