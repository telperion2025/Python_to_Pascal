#!/usr/bin/env python3.12
"""Generate units/fpc/Portfolio/portfolio_goldens.inc.

    python3.12 -m venv venv
    venv/bin/pip install zipline-reloaded==3.2.1 alphalens-reloaded==0.5.1 \
        pyfolio-reloaded==0.10.3 empyrical-reloaded==0.7.3 \
        exchange_calendars==4.13.4 scikit-learn==1.10.0 \
        statsmodels==0.15.0 pandas-datareader==0.11.1 pandas==2.3.3 \
        numpy==2.5.5
    venv/bin/python src/portfolio_goldens.py \
        > units/fpc/Portfolio/portfolio_goldens.inc

Every expected value is what one of these packages returned for made-up
prices. Takes about a minute. Deterministic (fixed random seed).

PortfolioFixtures are JSON lists of series, [Asset][Bar], null for a
missing value. A case is a JSON list [operation, arguments ...], where a
fixture is given by its number, and the expected value a JSON list of lists
of numbers.
"""

import datetime
import json
import math
import os
import random
import sys
import tempfile
import warnings
from importlib.metadata import version

os.environ['ZIPLINE_ROOT'] = tempfile.mkdtemp()
warnings.simplefilter('ignore')

import alphalens as al
import empyrical as ep
import exchange_calendars as xc
import numpy as np
import pandas as pd
import pyfolio as pf
import statsmodels.api as sm
from pandas_datareader.famafrench import FamaFrenchReader
from pyfolio.round_trips import (add_closing_transactions,
                                 extract_round_trips, gen_round_trip_stats)
from sklearn.decomposition import PCA
from statsmodels.regression.rolling import RollingOLS
from zipline import api, run_algorithm
from zipline.data import bundles
from zipline.data.bundles.csvdir import csvdir_equities
from zipline.finance import commission, slippage
from zipline.pipeline import CustomFactor, Pipeline
from zipline.pipeline.data import USEquityPricing
from zipline.pipeline.factors import AverageDollarVolume, Returns

R = random.Random(20261225)
G = np.random.default_rng(20261225)
FIXTURES = []
CASES = []
OUTPUT, sys.stdout = sys.stdout, open(os.devnull, 'w')   # Alphalens prints


def number(v, form='%.14g'):
    v = float(v)
    if math.isnan(v):
        return None
    if math.isinf(v):
        return 'inf' if v > 0 else '-inf'
    v = float(form % v)
    return int(v) if v == int(v) and abs(v) < 1e15 else v


def fix(table, digits=6):
    """A panel from a table with a column for each asset."""
    FIXTURES.append([[None if math.isnan(v) else number(round(v, digits))
                      for v in map(float, column)]
                     for column in np.atleast_2d(np.asarray(table, float).T)])
    return len(FIXTURES) - 1


def get(i, index=None):
    a = np.array([[np.nan if v is None else v for v in s]
                  for s in FIXTURES[i]], float).T
    return pd.DataFrame(a, index)


def case(op, args, *lists, form='%.14g'):
    CASES.append(([op] + list(args),
                  [[number(v, form)
                    for v in np.atleast_1d(np.asarray(x, float)).ravel()]
                   for x in lists]))


def ymd(days):
    return [int(d.strftime('%Y%m%d')) for d in days]


# ---- calendar --------------------------------------------------------------

xnys = xc.get_calendar('XNYS', start='1971-01-01', end='2030-12-31')
S = xnys.sessions
workdays = pd.bdate_range('1971-01-01', '2030-12-31')
case('calendar', [19710101, 20301231, len(S)], ymd(workdays.difference(S)))
assert not len(S.difference(workdays))
local = xnys.closes.dt.tz_convert('America/New_York')
early = local[local.dt.hour != 16]
case('early', [19710101, 20301231], ymd(early.index), early.dt.hour)

# ---- Zipline ---------------------------------------------------------------

SYMBOLS = ['A%02d' % i for i in range(10)]
D = xnys.sessions_in_range('2017-01-03', '2018-12-31')[:460]
ENDED = 9                                # the asset that ends early
drift = G.normal(0, 0.001, 10)
close = np.round(np.exp(np.linspace(1.5, 6, 10)
                        + np.cumsum(G.normal(drift, 0.02, (460, 10)), 0)), 2)
volume = np.round(np.exp(G.normal(np.linspace(11, 6, 10), 0.5, (460, 10))))
volume[G.random((460, 10)) < 0.02] = 0
volume[430:, ENDED] = np.nan
close[430:, ENDED] = np.nan
CLOSE, VOLUME = fix(close), fix(volume)
folder = tempfile.mkdtemp()
os.mkdir(folder + '/daily')
for i, name in enumerate(SYMBOLS):
    c = close[:, i]
    pd.DataFrame(dict(open=c, high=c, low=c, close=c, volume=volume[:, i],
                      dividend=0.0, split=1.0),
                 pd.DatetimeIndex(D, name='date')).dropna().to_csv(
                     '%s/daily/%s.csv' % (folder, name))


def ingest(environ, asset_db_writer, *args):
    """The bundle of a folder, with the country that pipelines need."""
    class Writer:
        def write(self, equities):
            asset_db_writer.write(equities, exchanges=pd.DataFrame(
                [['CSVDIR', 'CSVDIR', 'US']],
                columns=['exchange', 'canonical_name', 'country_code']))
    csvdir_equities(['daily'], folder)(environ, Writer(), *args)


bundles.register('goldens', ingest, calendar_name='XNYS')
stderr, sys.stderr = sys.stderr, open(os.devnull, 'w')
bundles.ingest('goldens')
sys.stderr = stderr
BENCHMARK = pd.Series(0.0, D.tz_localize('UTC'))


def run(first, last, **kwargs):
    return run_algorithm(start=D[first], end=D[last], bundle='goldens',
                         benchmark_returns=BENCHMARK, **kwargs)


def results(op, args, perf):
    """The lists that every simulation compares."""
    sid = {s: i for i, s in enumerate(SYMBOLS)}
    fills = [(bar, sid[t['sid'].symbol], t['amount'], t['price'])
             for bar, day in enumerate(perf.transactions) for t in day]
    shares = np.zeros((len(perf), 10))
    for bar, day in enumerate(perf.positions):
        for p in day:
            shares[bar, sid[p['sid'].symbol]] = p['amount']
    # the fills of a bar in the order of the assets
    fills.sort(key=lambda f: f[:2])
    fills = np.array(fills, float).reshape(-1, 4).T
    case(op, args, perf.portfolio_value, perf.ending_cash, perf.returns,
         perf.gross_leverage, perf.net_leverage, *shares.T, *fills)


COMMISSIONS = {'none': lambda: commission.PerShare(0, 0),
               'share': lambda: commission.PerShare(0.01, 1.5),
               'trade': lambda: commission.PerTrade(2.5),
               'dollar': lambda: commission.PerDollar(0.002)}
SLIPPAGES = {'none': slippage.NoSlippage,
             'spread': lambda: slippage.FixedSlippage(0.04),
             'points': lambda: slippage.FixedBasisPointsSlippage(8, 0.05),
             'volume': lambda: slippage.VolumeShareSlippage(0.03, 0.2)}


def script(fee, slip, count, limits):
    """Random orders: [bar, kind, asset, amount, limit, stop]."""
    first, bars = 380, 78
    steps = []
    for bar in range(bars - 1):
        for _ in range(count):
            if R.random() < 0.55:
                continue
            asset = R.randrange(10)
            price = close[first + bar, asset]
            if math.isnan(price) or first + bar > 425 and asset == ENDED:
                continue
            kind = R.choice(['order', 'value', 'percent', 'target',
                             'target_value', 'target_percent', 'cancel'])
            amount = {'order': R.randint(-300, 300),
                      'value': round(R.gauss(0, 9000), 2),
                      'percent': round(R.gauss(0, 0.1), 3),
                      'target': R.randint(-200, 300),
                      'target_value': round(R.gauss(1000, 9000), 2),
                      'target_percent': round(R.gauss(0.02, 0.1), 3),
                      'cancel': 0}[kind]
            limit = stop = 0
            if limits and kind != 'cancel':
                if R.random() < 0.5:
                    limit = round(price * R.uniform(0.96, 1.04), 2)
                if R.random() < 0.4:
                    stop = round(price * R.uniform(0.96, 1.04), 2)
            steps.append([bar, kind, asset, amount, limit, stop])

    def initialize(context):
        context.bar = -1
        context.set_commission(us_equities=COMMISSIONS[fee]())
        context.set_slippage(us_equities=SLIPPAGES[slip]())
        context.assets = [api.symbol(s) for s in SYMBOLS]

    def handle(context, data):
        context.bar += 1
        for bar, kind, asset, amount, limit, stop in steps:
            if bar != context.bar:
                continue
            asset = context.assets[asset]
            if kind == 'cancel':
                for o in api.get_open_orders(asset):
                    api.cancel_order(o)
                continue
            call = getattr(api, 'order' if kind == 'order'
                           else 'order_' + kind)
            call(asset, amount, limit_price=limit or None,
                 stop_price=stop or None)

    perf = run(first, first + bars - 1, initialize=initialize,
               handle_data=handle, capital_base=1e5)
    results('orders', [CLOSE, VOLUME, first, bars, fee, slip, steps], perf)
    return perf


PERFS = [script(fee, slip, 3, limits) for fee, slip, limits in (
    ('none', 'none', False), ('share', 'volume', False),
    ('trade', 'points', False), ('dollar', 'spread', False),
    ('none', 'none', True), ('share', 'volume', True),
    ('trade', 'none', True), ('dollar', 'volume', True))]


class MomentumFactor(CustomFactor):
    inputs = [USEquityPricing.close, Returns(window_length=126)]
    window_length = 252

    def compute(self, today, assets, out, prices, returns):
        out[:] = ((prices[-21] - prices[-252]) / prices[-252]
                  - (prices[-1] - prices[-21]) / prices[-21]
                  ) / np.nanstd(returns, axis=0)


class MeanReversion(CustomFactor):
    inputs = [Returns(window_length=21)]
    window_length = 252

    def compute(self, today, assets, out, monthly_returns):
        df = pd.DataFrame(monthly_returns)
        out[:] = df.iloc[-1].sub(df.mean()).div(df.std())


def strategy(name, factor, longs, shorts, screen, fee, slip):
    """The two strategies of chapter 7 with fewer assets."""
    first, last = 385, 459
    dollars = AverageDollarVolume(window_length=30)
    seen = []

    def initialize(context):
        api.attach_pipeline(Pipeline(
            columns={'factor': factor, 'longs': longs, 'shorts': shorts,
                     'dollars': dollars, 'rank': factor.rank()},
            screen=None), 'all')
        api.attach_pipeline(Pipeline(
            columns={'longs': longs, 'shorts': shorts},
            screen=dollars.top(screen)), 'factors')
        api.schedule_function(rebalance, api.date_rules.week_start(),
                              api.time_rules.market_open())
        context.set_commission(us_equities=COMMISSIONS[fee]())
        context.set_slippage(us_equities=SLIPPAGES[slip]())

    def before(context, data):
        seen.append(api.pipeline_output('all'))
        context.data = api.pipeline_output('factors')

    def trade(data, assets, part):
        for asset in assets:
            if data.can_trade(asset) and not api.get_open_orders(asset):
                api.order_target_percent(asset, part)

    def rebalance(context, data):
        table = context.data
        buy, sell = table.index[table.longs], table.index[table.shorts]
        divest = set(context.portfolio.positions.keys()) - set(
            buy.union(sell))
        trade(data, sorted(divest), 0)
        trade(data, buy, 1 / 3)
        trade(data, sell, -1 / 3)

    perf = run(first, last, initialize=initialize, handle_data=None,
               before_trading_start=before, capital_base=1e5)
    results('strategy', [CLOSE, VOLUME, first, last - first + 1, name,
                         screen, fee, slip], perf)

    def panel(column):
        days = [{a.symbol: v for a, v in f[column].items()} for f in seen]
        return pd.DataFrame(days, columns=SYMBOLS).to_numpy(float).T

    case('factor', [CLOSE, VOLUME, first, last - first + 1, name],
         *panel('factor'), *panel('rank'), *panel('dollars'), form='%.11g')
    return perf


momentum, reversion = MomentumFactor(), MeanReversion()
PERFS.append(strategy('momentum', momentum, momentum.top(3),
                      momentum.bottom(3), 8, 'none', 'points'))
PERFS.append(strategy('reversion', reversion, reversion.bottom(3),
                      reversion.top(3), 7, 'share', 'volume'))

# ---- Alphalens -------------------------------------------------------------

DAYS, NAMES = 64, 16
B = pd.bdate_range('2021-01-04', periods=DAYS)
factor = G.normal(0, 1, (DAYS, NAMES)).cumsum(0) * 0.2 + G.normal(
    0, 0.5, (DAYS, NAMES))
steps = G.normal(0, 0.015, (DAYS, NAMES))
steps[1:] += 0.002 * factor[:-1]
prices = 40 * np.exp(steps.cumsum(0))
factor[G.random((DAYS, NAMES)) < 0.04] = np.nan
prices[45:, 5] = np.nan
FACTOR, PRICES = fix(factor, 4), fix(prices, 3)
GROUPS = [i % 3 for i in range(NAMES)]


def periods(frame):
    return [frame[c] for c in frame.columns]


def evaluate(times, **options):
    f = get(FACTOR, B).stack()
    f.index.names = ['date', 'asset']
    p = get(PRICES, B)
    grouped = options.pop('groupby', None)
    if grouped:
        grouped = dict(enumerate(GROUPS))
    data = al.utils.get_clean_factor_and_forward_returns(
        f, p, periods=times, groupby=grouped, **options)
    spec = dict(options, groups=GROUPS if grouped else None)
    args = [FACTOR, PRICES, list(times), spec]
    columns = al.utils.get_forward_returns_columns(data.columns)
    bars = B.get_indexer(data.index.get_level_values(0))
    case('clean', args, bars, data.index.get_level_values(1), data.factor,
         data.factor_quantile, *[data[c] for c in columns], form='%.11g')
    top = int(data.factor_quantile.max())
    days = data.index.unique(0)          # some have no such quantile
    perf = al.performance
    for adjust in (False, True) if grouped else (False,):
        ic = perf.factor_information_coefficient(data, group_adjust=adjust)
        table = al.plotting.plot_information_table(ic, return_df=True)
        case('ic', args + [adjust, -1], B.get_indexer(ic.index),
             *periods(ic), *table.to_numpy(), form='%.11g')
    if grouped:
        ic = perf.factor_information_coefficient(data, by_group=True)
        ic = ic.xs(1, level='group')
        case('ic1', args + [1], B.get_indexer(ic.index), *periods(ic),
             form='%.11g')
    for neutral, group, equal in ((True, False, False),
                                  (False, False, False),
                                  (True, False, True), (True, True, False),
                                  (True, True, True)):
        if group and not grouped:
            continue
        kwargs = dict(demeaned=neutral, group_adjust=group,
                      equal_weight=equal)
        returns = perf.factor_returns(data, **kwargs)
        line = perf.factor_alpha_beta(data, **kwargs)
        case('returns', args + [neutral, group, equal],
             perf.factor_weights(data, **kwargs),
             B.get_indexer(returns.index), *periods(returns),
             line.loc['Ann. alpha'], line.loc['beta'],
             perf.cumulative_returns(returns[columns[0]]), form='%.11g')
    for demeaned, adjust in ((True, False), (False, False), (True, True)):
        if adjust and not grouped:
            continue
        mean, error = perf.mean_return_by_quantile(
            data, demeaned=demeaned, group_adjust=adjust)
        by_day, day_error = perf.mean_return_by_quantile(
            data, by_date=True, demeaned=demeaned, group_adjust=adjust)
        spread, _ = perf.compute_mean_returns_spread(by_day, top, 1,
                                                     day_error)
        first = by_day.xs(1, level='factor_quantile').reindex(days)
        spread = spread.reindex(days)
        case('quantiles', args + [demeaned, adjust, top],
             *periods(mean), *periods(error), *periods(first),
             B.get_indexer(spread.index), *periods(spread), form='%.11g')
    if grouped:
        mean, error = perf.mean_return_by_quantile(data, by_group=True)
        case('quantile1', args + [2],
             *periods(mean.xs(2, level='group')),
             *periods(error.xs(2, level='group')), form='%.11g')
    for lag in (1, 5):
        turnover = perf.quantile_turnover(data.factor_quantile, top, lag)
        turnover = turnover.reindex(days)
        ranks = perf.factor_rank_autocorrelation(data, lag)
        case('turnover', args + [top, lag], turnover, ranks, form='%.11g')


evaluate((1, 5, 10))
evaluate((1, 21), quantiles=10)
evaluate((5,), quantiles=[0, 0.1, 0.5, 0.9, 1])
evaluate((1, 2), quantiles=None, bins=4)
evaluate((2,), quantiles=None, bins=[-9, -1, 0, 1, 9])
evaluate((1, 5), quantiles=4, zero_aware=True)
evaluate((1, 5), quantiles=3, groupby=True, binning_by_group=True)
evaluate((3,), quantiles=4, groupby=True, filter_zscore=2)

# ---- Pyfolio ---------------------------------------------------------------

SECTORS = [0, 1, 2, 0, 1, 2, 0, 1, 2, 0]
NAMES_OF_SECTORS = dict(zip(SYMBOLS, SECTORS))
PRICE_TABLE = get(CLOSE, D)
PRICE_TABLE.columns = SYMBOLS
VOLUME_TABLE = get(VOLUME, D)
VOLUME_TABLE.columns = SYMBOLS


def report(number_of_run):
    perf = PERFS[number_of_run]
    returns, positions, transactions = (
        pf.utils.extract_rets_pos_txn_from_zipline(perf))
    returns.index = returns.index.normalize().tz_localize(None)
    positions.index = positions.index.normalize().tz_localize(None)
    transactions.index = transactions.index.tz_localize(None)
    positions.columns = [getattr(c, 'symbol', c) for c in positions.columns]
    transactions['symbol'] = [getattr(s, 'symbol', s)
                              for s in transactions.symbol]
    full = positions.reindex(columns=SYMBOLS + ['cash'], fill_value=0.0)
    args = [number_of_run]
    longs, shorts, both = pf.pos.get_top_long_short_abs(full, 4)
    parts = pf.pos.get_percent_alloc(full)
    alone = parts.drop('cash', axis=1)
    where = SYMBOLS.index
    tops = []
    for column in (alone.max(), -alone.min(), alone.abs().max()):
        column = column[column > 0].nlargest(4)
        tops += [[where(s) for s in column.index], column]
    held = full.drop('cash', axis=1)
    sectors = pf.pos.get_sector_exposures(full, NAMES_OF_SECTORS)
    concentration = pf.pos.get_max_median_position_concentration(full)
    case('holdings', args, (held != 0).sum(axis=1), (held > 0).sum(axis=1),
         (held < 0).sum(axis=1), alone.clip(lower=0).sum(axis=1),
         alone.clip(upper=0).sum(axis=1), pf.timeseries.gross_lev(full),
         *alone.to_numpy().T, *[concentration[c] for c in concentration],
         *tops, *[sectors[k] for k in range(3)], form='%.12g')
    volumes = pf.txn.get_txn_vol(transactions).txn_volume
    # daily_txns_with_bar_data, which fails for two assets on one day
    days = transactions.index.normalize()
    daily = transactions.amount.abs().groupby(
        [days, transactions.symbol]).sum().reset_index()
    daily.columns = ['date', 'symbol', 'amount']
    for name, table in (('price', PRICE_TABLE), ('volume', VOLUME_TABLE)):
        daily[name] = [table.loc[d, s]
                       for d, s in zip(daily.date, daily.symbol)]
    daily = daily.set_index('date')
    case('costs', args,
         volumes.reindex(returns.index).fillna(0),
         pf.txn.get_turnover(full, transactions).reindex(
             returns.index).fillna(0),
         pf.txn.get_turnover(full, transactions,
                             'portfolio_value').reindex(
             returns.index).fillna(0),
         pf.txn.adjust_returns_for_slippage(returns, full, transactions, 7),
         pf.capacity.apply_slippage_penalty(returns, daily, 3e5, 1e5),
         form='%.11g')
    bench = G.normal(0.0003, 0.008, len(returns)) + 0.3 * returns
    b = fix(bench)
    bench = pd.Series(get(b)[0].to_numpy(), returns.index)
    pieces = []
    for part in (slice(None), slice(0, 40), slice(40, None)):
        rows = returns.iloc[part].index
        trades = transactions[transactions.index.normalize().isin(rows)]
        pieces.append(pf.timeseries.perf_stats(
            returns.iloc[part], bench.iloc[part], full.iloc[part], trades))
    case('performance', args + [b, 40], *pieces, form='%.12g')
    bars = {d: i for i, d in enumerate(returns.index)}
    value = full.sum(axis=1)
    for open_too in (False, True):
        trades = transactions
        if open_too:
            # after the trades of the last day
            trades = add_closing_transactions(
                full.set_index(full.index + pd.Timedelta('22h')),
                transactions)
        trips = extract_round_trips(trades[['amount', 'price', 'symbol']],
                                    portfolio_value=value)
        first = trips.open_dt.dt.normalize().map(bars)
        last = trips.close_dt.dt.normalize().map(bars)
        trips = trips.assign(first=first, last=last,
                             duration=(last - first).astype(float))
        table = gen_round_trip_stats(trips)
        rows = [trips.symbol.map(where), trips.long, first, last, trips.pnl,
                trips.rt_returns, trips.returns]
        for side in ('All trades', 'Long trades', 'Short trades'):
            rows.append(np.concatenate([
                np.asarray(table[t][side], float)
                for t in ('summary', 'pnl', 'returns', 'duration')]))
        case('trips', args + [open_too], *rows, form='%.12g')


for i in (0, 1, 2, 3, 5, 8, 9):
    report(i)

long_days = pd.bdate_range('2019-10-15', '2021-03-10')
YEARS = fix(G.normal(0.0004, 0.01, len(long_days)))
series = get(YEARS, long_days)[0]
for name in ('weekly', 'monthly', 'quarterly', 'yearly'):
    table = ep.aggregate_returns(series, name)
    index = table.index.to_frame()
    if name == 'yearly':
        index[1] = 0
    case('spans', [YEARS, 20191015, name], index.iloc[:, 0],
         index.iloc[:, 1], table, form='%.11g')

# ---- scikit-learn and statsmodels ------------------------------------------

common = G.normal(0.0005, 0.01, (140, 3))
loads = G.normal([1.0, 0.4, 0.2], 0.4, (9, 3))
R9 = fix(common @ loads.T + G.normal(0, 0.006, (140, 9)))
FEW = fix(G.normal(0, 0.01, (4, 6)))
for table, count in ((R9, 0), (R9, 3), (FEW, 3), (R9, 1)):
    x = get(table)
    pca = PCA(count or None).fit(x)
    book = x.dot(pd.DataFrame(pca.components_).T)
    case('pca', [table, count], pca.explained_variance_,
         pca.explained_variance_ratio_, pca.mean_, *pca.components_,
         *pca.transform(x).T, *book.to_numpy().T, form='%.12g')

X = fix(common, 6)
x = get(X)
for k in range(3):
    y = get(R9)[k]
    line = sm.OLS(y, sm.add_constant(x[0])).fit().params
    active = y - x[0]
    alone = sm.OLS(y, x).fit().params
    joined = sm.OLS(y, sm.add_constant(x)).fit().params
    risk = [alone[i] * sum(alone[j] * x[j].cov(x[i]) for j in x) / y.var()
            for i in x]
    rolling = RollingOLS(y, sm.add_constant(x), window=12).fit().params
    rolled = pd.DataFrame(
        {i: rolling[i] * sum(rolling[j] * x[j].rolling(12).cov(x[i])
                             for j in x) / y.rolling(12).var() for i in x})
    case('linear', [R9, k, X], line, y - line.iloc[1] * x[0],
         [active.mean() / active.std()], alone, joined.iloc[1:], risk,
         *[rolling[i] for i in x], *[rolled[i] for i in x], form='%.11g')
case('sums', [R9], get(R9).sum(axis=1), get(R9).mean(axis=1))

# ---- the files of the data library -----------------------------------------


def french(title, tables, tail):
    lines = title + ['']
    for heading, names, rows in tables:
        lines += heading + [',' + ','.join(names)]
        lines += ['%d  ,%s' % (d, ','.join('%8.2f' % v for v in r))
                  for d, r in rows]
        lines += ['']
    return '\r\n'.join(lines + tail) + '\r\n'


months = [y * 100 + m for y in (1963, 1964, 1965, 1966)
          for m in range(1, 13)]
three = ['Mkt-RF', 'SMB', 'HML', 'RF']


def rows(dates, count):
    return [(d, [round(R.gauss(0, 4), 2) for _ in range(count)])
            for d in dates]


missing = rows(months, 5)
missing[3] = (missing[3][0], [-99.99, 1.5, -999, 0, 2])
days = [int(d.strftime('%Y%m%d'))
        for d in pd.bdate_range('1963-07-01', periods=60)]
FILES = [
    french(['This file was made by a test.', 'It has 3 factors.'],
           [([], three, rows(months, 4)),
            ([' Annual Factors: January-December '], three,
             rows(range(1927, 1970), 4))], ['Copyright 2024 Nobody']),
    french(['Made by a test.'],
           [(['  Average Value Weighted Returns -- Monthly'],
             ['NoDur', 'Durbl', 'Manuf', 'Hi 30', 'Other'], missing),
            (['  Average Equal Weighted Returns -- Monthly'],
             ['NoDur', 'Durbl', 'Manuf', 'Hi 30', 'Other'],
             rows(months, 5))], []),
    french(['Daily.'], [([], three, rows(days, 4))], [])]


class Reader(FamaFrenchReader):
    """pandas_datareader with the text of a file instead of a download."""

    def __init__(self, text):
        super().__init__('test', start=datetime.datetime(1900, 1, 1),
                         end=datetime.datetime(2030, 1, 1))
        self.text = text

    def _read_zipfile(self, url):
        return self.text


for text in FILES:
    found = Reader(text).read()
    lists = []
    for key in range(len(found) - 1):
        t = found[key]
        form = {'Y': '%Y', 'A': '%Y', 'M': '%Y%m'}.get(
            t.index.freqstr[0] if isinstance(t.index, pd.PeriodIndex)
            else 'D', '%Y%m%d')
        dates = [int(d.strftime(form)) for d in t.index]
        lists += [dates] + [t[c] for c in t.columns]
    case('french', [text], *lists)


# ---- output ----------------------------------------------------------------

def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200].replace("'", "''")
                           for i in range(0, len(s), 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(json.dumps(s, separators=(',', ':'),
                                         allow_nan=False)) for s in items))
    w('\n  );\n')


OUTPUT.reconfigure(encoding='ascii', newline='\n')
w = OUTPUT.write
PACKAGES = ('zipline-reloaded', 'alphalens-reloaded', 'pyfolio-reloaded',
            'exchange_calendars', 'scikit-learn', 'statsmodels',
            'pandas-datareader')
w('{ portfolio_goldens.inc - generated by src/portfolio_goldens.py from\n'
  '  %s\n  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((',\n  '.join('%s %s' % (p, version(p)) for p in PACKAGES),)
     + sys.version_info[:2]))
array('PortfolioFixtures', FIXTURES)
array('PortfolioCases', [c for c, _ in CASES])
array('PortfolioExpected', [e for _, e in CASES])
