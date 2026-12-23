#!/usr/bin/env python3.12
"""Generate units/fpc/Tables/tables_goldens.inc from pandas.

    python3.12 -m venv venv && venv/bin/pip install pandas==2.2.3
    venv/bin/python src/tables_goldens.py > units/fpc/Tables/tables_goldens.inc

Every expected value is what pandas returned; the committed file comes
from pandas 2.2.3 on CPython 3.12. Deterministic (fixed random seed).

TablesFixtures are CSV texts, read by pd.read_csv here and TableFromCsv
in the test, with the columns d and e (where there) as dates. A case is
a JSON list [operation, fixture, arguments ...], and the expected value
the resulting table as JSON: a list of [name, kind, values], a category
column with its categories as a fourth item; or "E" when pandas raised.
Dates and durations are written as Tables writes them, infinities as
"inf" and "-inf". Row labels are columns (reset_index).

Settings that Tables documents as its own rule are passed explicitly,
such as kind='stable', sorted pivots and float_precision='round_trip'.
"""

import json
import math
import random
import sys
import warnings

import io
import numpy as np
import pandas as pd

warnings.simplefilter('ignore')
random.seed(20261223)
R = random

FIXTURES = []
CASES = []

WORDS = ['ab', 'Abc', 'bq', 'caf\u00e9', '\u00c9t\u00e9', 'a b', 'x,y', '10 hours',
         '3 to 5', 'say "hi"', ' lead', 'trail ', 'a.b', '2. No']


def add_fixture(df):
    FIXTURES.append(df.to_csv(index=False))
    return len(FIXTURES) - 1


def frame(i):
    head = FIXTURES[i].split('\n', 1)[0].split(',')
    return pd.read_csv(io.StringIO(FIXTURES[i]), float_precision='round_trip',
                       parse_dates=[c for c in 'de' if c in head])


def day(clock=False):
    s = '%04d-%02d-%02d' % (R.choice([1969, 1999, 2000, 2023, 2024]),
                            R.randint(1, 12), R.randint(1, 28))
    if clock:
        s += ' %02d:%02d:%02d' % (R.randint(0, 23), R.randint(0, 59),
                                  R.randint(0, 59))
    return s


def maybe(v, p=0.2):
    return None if R.random() < p else v


def random_frame(n):
    """i int id, g and h text, k int, x float with gaps, y float, b bool,
    d date, e date with a time of day"""
    df = pd.DataFrame({
        'i': range(1, n + 1),
        'g': [maybe(R.choice(['u', 'v', 'w', 'Zed'])) for _ in range(n)],
        'h': [maybe(R.choice(WORDS)) for _ in range(n)],
        'k': [R.randint(-3, 5) for _ in range(n)],
        'x': [maybe(R.choice([0.5, -1.25, 3.0, 7.75, 1e6, 0.1])
                    * R.choice([1, 1, 3])) for _ in range(n)],
        'y': [round(R.uniform(-50, 50), R.randint(1, 9)) + 0.0001
              for _ in range(n)],
        'b': [R.random() < 0.5 for _ in range(n)],
        'd': [maybe(day()) for _ in range(n)],
        'e': [day(True) for _ in range(n)],
    })
    # one value at least, so that the kinds do not depend on chance
    df.loc[0, ['g', 'h', 'x', 'd']] = ['u', 'ab', 0.5, '2024-02-29']
    return df


MAIN = [add_fixture(random_frame(n)) for n in [1, 2, 3] + [5, 7, 9, 12, 16] * 2]
BIG = [add_fixture(random_frame(n)) for n in (40, 60)]


def right_frame(n):
    return pd.DataFrame({
        'g': [maybe(R.choice(['u', 'v', 'w', 'q']), 0.15) for _ in range(n)],
        'k': [R.randint(-3, 5) for _ in range(n)],
        'x': [maybe(R.choice([1.5, 0.5, 3.0]), 0.3) for _ in range(n)],
        'z': ['z%d' % j for j in range(n)],
    })


def fixed(df, **values):
    for c, v in values.items():
        df.loc[0, c] = v
    return df


RIGHT = [add_fixture(fixed(right_frame(n), g='u', x=1.5)) for n in (1, 4, 6, 9)]

WIDE = []
for n in (1, 3, 5):
    df = pd.DataFrame({'id': range(10, 10 + n),
                       'who': [R.choice('abc') for _ in range(n)]})
    for c in ('ww17', 'ww18', 'ww20', 'col17', 'col18', 'col19'):
        df[c] = [float(R.randint(0, 52)) if c[:2] == 'ww' else R.choice('xyz')
                 for _ in range(n)]
    WIDE.append(add_fixture(df))


# ---- results ---------------------------------------------------------------

def date_text(v):
    s = v.strftime('%Y-%m-%d')
    if v != v.normalize():
        s += v.strftime(' %H:%M:%S')
        if v.microsecond:
            s += '.%06d' % v.microsecond
    return s


def cell(v):
    if v is None or v is pd.NaT or (isinstance(v, float) and math.isnan(v)):
        return None
    if isinstance(v, (bool, np.bool_)):
        return bool(v)
    if isinstance(v, (int, np.integer)):
        return int(v)
    if isinstance(v, (float, np.floating)):
        return float(v) if math.isfinite(v) else ('inf' if v > 0 else '-inf')
    if isinstance(v, pd.Timestamp):
        return date_text(v)
    if isinstance(v, pd.Timedelta):
        return str(v)
    return str(v)


def column(name, s):
    values = [cell(v) for v in s.tolist()]
    t = s.dtype
    if isinstance(t, pd.CategoricalDtype):
        return [name, 'category', values, [str(c) for c in t.categories]]
    if t == object:
        present = [v for v in values if v is not None]
        kind = 'text'
        if present and all(isinstance(v, bool) for v in present):
            kind = 'bool'
    elif t == bool:
        kind = 'bool'
    elif t.kind in 'iu':
        kind = 'int'
    elif t.kind == 'f':
        kind = 'float'
    elif t.kind == 'M':
        kind = 'date'
    elif t.kind == 'm':
        kind = 'duration'
    else:
        raise TypeError(t)
    return [name, kind, values]


def table(df):
    return [column(str(c), df.iloc[:, j]) for j, c in enumerate(df.columns)]


def one(v):
    return pd.DataFrame({'r': [float(v)]})


def flag(mask):
    return pd.DataFrame({'r': np.asarray(mask, dtype=bool)})


def flat(df):
    """agg result: column labels (x, mean) become x_mean"""
    if isinstance(df.columns, pd.MultiIndex):
        df.columns = ['_'.join(c) for c in df.columns]
    return df.reset_index()


OPS = {}


def op(f):
    OPS[f.__name__.rstrip('_')] = f
    return f


def case(name, *args):
    try:
        res = table(OPS[name](*args))
    except (ValueError, KeyError, TypeError) as e:
        res = 'E'
        if '-v' in sys.argv:
            print(name, args, type(e).__name__, e, file=sys.stderr)
    CASES.append((dump([name, *args]), dump(res)))


def dump(v):
    return json.dumps(v, separators=(',', ':'), ensure_ascii=False)


CMP = {'eq': '__eq__', 'ne': '__ne__', 'lt': '__lt__', 'le': '__le__',
       'gt': '__gt__', 'ge': '__ge__'}
KEEP = {'first': 'first', 'last': 'last', 'none': False}

# ---- rows ------------------------------------------------------------------


@op
def load(i):
    return frame(i)


@op
def where(i, c, how, v):
    df = frame(i)
    return df[getattr(df[c], CMP[how])(v)][['i', c]]


@op
def wherecols(i, a, how, b):
    df = frame(i)
    return flag(getattr(df[a], CMP[how])(df[b]))


@op
def between(i, c, lo, hi):
    df = frame(i)
    return flag(df[c].between(lo, hi))


@op
def isin(i, c, values):
    return flag(frame(i)[c].isin(values))


@op
def sort(i, names, asc):
    df = frame(i)
    return df.sort_values(names, ascending=asc, kind='stable')[['i'] + names]


def extreme(i, n, c, name):
    df = frame(i)[['i', c]]
    if n >= len(df):    # pandas sorts here, without a promise about ties
        return df.sort_values(c, ascending=name == 'nsmallest',
                              kind='stable')
    return getattr(df, name)(n, c)


@op
def nlargest(i, n, c):
    return extreme(i, n, c, 'nlargest')


@op
def nsmallest(i, n, c):
    return extreme(i, n, c, 'nsmallest')


@op
def slice_(i, a, b):
    return frame(i)[['i', 'g']].iloc[a:b]


@op
def head(i, n):
    return frame(i)[['i', 'x']].head(n)


@op
def tail(i, n):
    return frame(i)[['i', 'd']].tail(n)


@op
def duplicated(i, names, keep):
    return flag(frame(i).duplicated(names, keep=KEEP[keep]))


@op
def dropdup(i, names, keep):
    return frame(i).drop_duplicates(names, keep=KEEP[keep])[['i'] + names]


# ---- missing values --------------------------------------------------------

@op
def missing(i):
    s = frame(i).isnull().sum()
    return pd.DataFrame({'column': s.index, 'missing': s.values})


@op
def rowmissing(i, names):
    return pd.DataFrame({'r': frame(i)[names].isnull().sum(axis=1)})


@op
def dropna(i, names, how):
    return frame(i).dropna(subset=names, how=how)[['i'] + names]


@op
def dropthresh(i, names, n):
    return frame(i)[names].dropna(thresh=n)


@op
def fill(i, c, v):
    df = frame(i)[['i', c]]
    df[c] = df[c].fillna(v)
    return df


@op
def ffill(i, c):
    df = frame(i)[['i', c]]
    df[c] = df[c].ffill()
    return df


@op
def bfill(i, c):
    df = frame(i)[['i', c]]
    df[c] = df[c].bfill()
    return df


@op
def fillgroupmean(i, key, c):
    df = frame(i)[['i', key, c]]
    df = df[df[key].notnull()]
    df[c] = df.groupby([key])[c].transform(lambda v: v.fillna(v.mean()))
    return df


@op
def setwhere(i, c, how, limit, target, v):
    df = frame(i)[['i', c, target]] if c != target else frame(i)[['i', c]]
    df.loc[getattr(df[c], CMP[how])(limit), target] = v
    return df


@op
def replace(i, c, old, new):
    df = frame(i)[[c]]
    df[c] = df[c].replace(old, new)
    return df


@op
def select(i, limits, labels, other):
    df = frame(i)
    return pd.DataFrame({'r': np.select([df.y > v for v in limits], labels,
                                        other)})


# ---- numbers, dates, kinds -------------------------------------------------

@op
def compute(i, a, how, b):
    df = frame(i)
    f = {'add': '__add__', 'sub': '__sub__', 'mul': '__mul__',
         'div': '__truediv__'}[how]
    rhs = df[b] if isinstance(b, str) else b
    return pd.DataFrame({'r': getattr(df[a], f)(rhs)})


@op
def datepart(i, c):
    s = frame(i)[c].dt
    return pd.DataFrame({
        'year': s.year, 'month': s.month, 'day': s.day, 'hour': s.hour,
        'minute': s.minute, 'second': s.second, 'quarter': s.quarter,
        'dow': s.dayofweek, 'doy': s.dayofyear}).apply(
            lambda v: v.astype('int64') if v.notnull().all() else v)


@op
def days(i, a, b):
    df = frame(i)
    return pd.DataFrame({'r': (df[a] - df[b]) / pd.Timedelta(days=1)})


@op
def fromparts(i, dy):
    df = frame(i)
    p = pd.DataFrame({'year': df.d.dt.year, 'month': df.d.dt.month,
                      'day': dy})
    return pd.DataFrame({'r': pd.to_datetime(p)})


@op
def strftime(i, c, fmt):
    return pd.DataFrame({'r': frame(i)[c].dt.strftime(fmt)})


@op
def todates(values, fmt, coerce):
    return pd.DataFrame({'r': pd.to_datetime(
        pd.Series(values, dtype=object), format=fmt or 'ISO8601',
        errors='coerce' if coerce else 'raise')})


@op
def tonumeric(values, coerce):
    return pd.DataFrame({'r': pd.to_numeric(
        pd.Series(values, dtype=object),
        errors='coerce' if coerce else 'raise')})


@op
def astype(i, c, kind):
    s = frame(i)[c]
    t = {'float': 'float64', 'int': 'int64', 'bool': bool, 'text': str,
         'category': 'category'}[kind]
    if kind in ('text', 'category'):
        # Tables keeps missing values missing, and categories are text
        s = s.astype(str).where(s.notnull(), None) if kind == 'text' else s
        if kind == 'category':
            order = [str(v) for v in s.astype('category').cat.categories]
            s = s.astype(str).where(s.notnull(), None)
            s = s.astype(pd.CategoricalDtype(order))
        return pd.DataFrame({'r': s})
    return pd.DataFrame({'r': s.astype(t)})


# ---- statistics ------------------------------------------------------------

@op
def reduce(i, c, how):
    return one(getattr(frame(i)[c], how)())


@op
def quantile(i, c, q):
    return one(frame(i)[c].quantile(q))


@op
def quantiles(i, names, qs):
    df = frame(i)[names].quantile(qs)
    df.index.name = 'quantile'
    return df.reset_index()


@op
def nunique(i, c):
    return one(frame(i)[c].nunique())


@op
def unique(i, c):
    return frame(i)[[c]].drop_duplicates()


@op
def describe(i):
    df = frame(i)[['k', 'x', 'y']].describe()
    df.index.name = 'statistic'
    return df.reset_index()


@op
def describetext(i):
    df = frame(i)[['g', 'h']]
    out = {'statistic': ['count', 'unique', 'top', 'freq']}
    for c in df:
        n = df[c].value_counts(sort=False).sort_values(ascending=False,
                                                       kind='stable')
        d = df[c].describe()
        out[c] = [str(d['count']), str(d['unique']), n.index[0],
                  str(d['freq'])]
    return pd.DataFrame(out)


@op
def corr(i):
    df = frame(i)[['k', 'x', 'y']].corr()
    df.index.name = 'column'
    return df.reset_index()


@op
def valuecounts(i, c, normalize, dropna):
    s = frame(i)[c].value_counts(normalize=normalize, dropna=dropna,
                                 sort=False)
    # order of appearance, then stable by count
    first = frame(i)[c].drop_duplicates()
    s = s.reindex(first[first.notnull()] if dropna else first)
    return s.sort_values(ascending=False, kind='stable').reset_index()


# ---- groups ----------------------------------------------------------------

@op
def groupagg(i, keys, names, hows):
    fs = [pd.Series.kurt if h == 'kurtosis' else h for h in hows]
    return flat(frame(i).groupby(keys)[names].agg(fs)).rename(
        columns=lambda c: c.replace('_kurt', '_kurtosis'))


@op
def grouplist(i, keys, specs, dropna):
    g = frame(i).groupby(keys, dropna=dropna)
    out = {}
    for c, how, new in specs:
        s = g[c]
        if how == 'iqr':
            s = s.apply(lambda v: v.quantile(0.75) - v.quantile(0.25))
        elif how.startswith('q'):
            s = s.quantile(float(how[1:]))
        else:
            s = getattr(s, how)()
        out[new] = s
    return pd.DataFrame(out).reset_index()


@op
def groupsize(i, keys, dropna):
    return frame(i).groupby(keys, dropna=dropna).size().reset_index(
        name='size')


@op
def transform(i, keys, c, how):
    df = frame(i)
    return pd.DataFrame({'r': df.groupby(keys)[c].transform(how)})


# ---- several tables --------------------------------------------------------

@op
def merge(i, j, keys, how, indicator):
    a = frame(i)[['i', 'g', 'k', 'x']]
    m = pd.merge(a, frame(j), on=keys, how=how, indicator=indicator)
    # pandas 2.2 mixes the rows of an inner merge up when there happen to
    # be as many as in the left table; i and z give the documented order
    return m.sort_values(['i', 'z']) if how == 'inner' else m


@op
def mergeon(i, j, lkeys, rkeys, how):
    a = frame(i)[['i', 'g', 'k', 'x']]
    m = pd.merge(a, frame(j), left_on=lkeys, right_on=rkeys, how=how,
                 suffixes=('_l', '_r'))
    return m.sort_values(['i', 'z']) if how == 'inner' else m


@op
def concat(i, j, names):
    return pd.concat([frame(i)[names], frame(j)])


# ---- reshape ---------------------------------------------------------------

@op
def melt(i, ids, values):
    return frame(i).melt(id_vars=ids, value_vars=values or None)


@op
def pivot(i, index, col, value):
    df = frame(i).dropna(subset=index + [col])
    r = df.pivot(index=index, columns=col, values=value)
    r.columns = [str(c) for c in r.columns]
    return r.reset_index()


@op
def pivottable(i, index, col, value, how):
    r = pd.pivot_table(frame(i), index=index, columns=col, values=value,
                       aggfunc=how)
    # pandas 2.2 can leave the labels unsorted when a group key has values
    # that the result does not hold
    r = r.sort_index().sort_index(axis=1)
    r.columns = [str(c) for c in r.columns]
    return r.reset_index()


@op
def crosstab(i, a, b):
    df = frame(i)
    r = pd.crosstab(df[a], df[b])
    r.columns = [str(c) for c in r.columns]
    return r.reset_index()


@op
def widetolong(i, stubs, ids):
    r = pd.wide_to_long(frame(i), stubs, ids, 'year').reset_index()
    first = ids + ['year']
    r = r[first + [c for c in r if c not in first + stubs] + stubs]
    return r.sort_values(first)


@op
def dummies(i, c, drop):
    return pd.get_dummies(frame(i)[['i', c]], columns=[c], drop_first=drop)


@op
def qcut(i, c, labels):
    return pd.DataFrame({'r': pd.qcut(frame(i)[c], len(labels),
                                      labels=labels)})


@op
def cut(i, c, edges, labels, lowest):
    return pd.DataFrame({'r': pd.cut(frame(i)[c], edges, labels=labels,
                                     include_lowest=lowest)})


# ---- text ------------------------------------------------------------------

@op
def text(i, how, *args):
    s = frame(i).h.str
    if how == 'match':
        # text also when nothing matches, where pandas makes a float column
        r = s.findall(args[0]).str[args[1]].astype(object)
    elif how == 'slice':
        r = s[args[0]:args[1]]
    elif how == 'replace':
        r = s.replace(args[0], args[1], regex=args[2])
    else:
        r = getattr(s, how)(*args)
    return pd.DataFrame({'r': r})


@op
def textmask(i, how, part, *regex):
    s = frame(i).h.str
    if how == 'contains':
        return flag(s.contains(part, regex=regex[0], na=False))
    return flag(getattr(s, how)(part, na=False))


# ---- CSV -------------------------------------------------------------------

@op
def readcsv(text, options):
    o = dict(options)
    kw = {'float_precision': 'round_trip'}
    if 'sep' in o:
        kw['sep'] = o['sep']
    if not o.get('header', True):
        kw['header'] = None
    if 'names' in o:
        kw['names'] = o['names']
        if o.get('header', True):
            kw['header'] = 0
    if 'skiprows' in o:
        kw['skiprows'] = o['skiprows']
    if 'usecols' in o:
        kw['usecols'] = o['usecols']
    if 'na' in o:
        kw['na_values'] = o['na']
    if 'text' in o:
        kw['dtype'] = {c: str for c in o['text']}
    if 'dates' in o:
        kw['parse_dates'] = o['dates']
    if 'footer' in o:
        kw['skipfooter'] = o['footer']
        kw['engine'] = 'python'
        del kw['float_precision']
    # an extra column would become the index
    return pd.read_csv(io.StringIO(text), index_col=False, **kw) \
        if not o.get('ragged') else pd.read_csv(io.StringIO(text), **kw)


@op
def tocsv(i, names):
    return pd.DataFrame({'r': [frame(i)[names].to_csv(index=False)]})


# ---- the cases -------------------------------------------------------------

def every(fixtures, *names_args):
    for i in fixtures:
        for name, *args in names_args:
            case(name, i, *args)


some = lambda n=4: R.sample(MAIN, n)

every(MAIN + RIGHT + WIDE, ('load',))
for how in CMP:
    every(some(3), ('where', 'x', how, 0.5), ('where', 'k', how, 1),
          ('where', 'd', how, '2000-06-01'), ('where', 'e', how,
                                              '1999-01-01 12:30:00'),
          ('wherecols', 'x', how, 'y'), ('wherecols', 'k', how, 'i'),
          ('wherecols', 'd', how, 'e'))
for how in ('eq', 'ne'):
    every(some(), ('where', 'g', how, 'u'), ('where', 'h', how, 'caf\u00e9'))
every(some(), ('between', 'x', 0.1, 3), ('between', 'k', -1, 2),
      ('between', 'd', '1999-01-01', '2023-06-30'),
      ('isin', 'x', [0.5, 3.0]), ('isin', 'k', [1, 2, 9]),
      ('isin', 'g', ['u', 'Zed', 'none']))
for names, asc in ((['g'], [True]), (['h'], [False]), (['x'], [True]),
                   (['x'], [False]), (['k'], [False]), (['d'], [True]),
                   (['e'], [False]), (['g', 'x'], [True, False]),
                   (['k', 'g'], [False, True]), (['g', 'd', 'k'], [True] * 3),
                   (['x', 'y'], [False, False])):
    every(some(5), ('sort', names, asc))
for n in (0, 1, 3, 20):
    every(some(3), ('nlargest', n, 'y'), ('nsmallest', n, 'x'),
          ('nlargest', n, 'k'), ('head', n), ('tail', n))
for a, b in ((0, 3), (2, 5), (-3, 100), (1, -1), (-5, -2), (4, 2), (99, 100)):
    every(some(3), ('slice', a, b))
for keep in KEEP:
    every(some(5), ('duplicated', ['g'], keep), ('dropdup', ['g', 'k'], keep),
          ('dropdup', ['x'], keep), ('duplicated', ['d'], keep),
          ('duplicated', ['b', 'k'], keep))

every(MAIN, ('missing',), ('rowmissing', ['g', 'h', 'x', 'd']))
for how in ('any', 'all'):
    every(some(), ('dropna', ['g', 'x'], how), ('dropna', ['h', 'd'], how))
for n in (0, 2, 3):
    every(some(), ('dropthresh', ['g', 'x', 'd'], n))
every(some(5), ('fill', 'x', 0), ('fill', 'x', 2.5), ('fill', 'g', 'none'),
      ('ffill', 'x'), ('ffill', 'g'), ('ffill', 'd'), ('bfill', 'x'),
      ('bfill', 'h'), ('bfill', 'd'), ('fillgroupmean', 'g', 'x'),
      ('fillgroupmean', 'h', 'x'))
every(some(), ('setwhere', 'x', 'gt', 1, 'x', 1), ('setwhere', 'y', 'lt', 0,
                                                   'g', 'neg'),
      ('setwhere', 'k', 'le', 0, 'k', 0), ('setwhere', 'k', 'ge', 2, 'k', 7),
      ('replace', 'k', [1, 2], [2, 1]), ('replace', 'x', [0.5, 3.0], [9.0,
                                                                      10.0]),
      ('replace', 'g', ['u', 'v'], ['v', 'U']),
      ('select', [20, 0, -20], ['high', 'mid', 'low'], 'floor'))

for how in ('add', 'sub', 'mul', 'div'):
    every(some(3), ('compute', 'x', how, 'k'), ('compute', 'k', how, 'i'),
          ('compute', 'y', how, 'y'), ('compute', 'i', how, 'k'),
          ('compute', 'k', how, 3), ('compute', 'x', how, 0.25),
          ('compute', 'k', how, 0.5), ('compute', 'y', how, 0))
every(some(6), ('compute', 'd', 'sub', 'e'), ('compute', 'e', 'sub', 'd'),
      ('days', 'e', 'd'), ('datepart', 'd'), ('datepart', 'e'),
      ('fromparts', 15), ('strftime', 'd', '%d/%m/%Y'),
      ('strftime', 'e', '%b %Y %H:%M %j %a'))
for values, fmt in ((['2024-01-05', None, '1969-12-31'], ''),
                    (['2024-01-05 10:20', '2024-01-06T23:59:59.25'], ''),
                    (['2024-02-30'], ''), (['nonsense', '2024-01-01'], ''),
                    (['31/12/2023', None, '01/02/2024'], '%d/%m/%Y'),
                    (['Mar 2024', 'March 2024'], '%b %Y'),
                    (['20240301', '20241301'], '%Y%m%d'),
                    (['5 Jan 99 07:08', '5 Jan 01 17:08'], '%d %b %y %H:%M')):
    for coerce in (False, True):
        case('todates', values, fmt, coerce)
for values in (['1', '2', '-3'], ['1', '2.5', None], ['1', 'x', '3'],
               [' 7 ', '+8'], ['1e3', '.5', '5.', '-1.5E-2'], ['', '4'],
               ['1,000'], ['inf', '-inf', 'nan'], ['1_000'], ['0x10'],
               ['--1'], ['1e'], ['.'],
               ['0.1', '123456789.123456789', '1e-320', '1.7976931348623157e308'
                ]):
    for coerce in (False, True):
        case('tonumeric', values, coerce)
every(some(), ('astype', 'k', 'float'), ('astype', 'y', 'int'),
      ('astype', 'x', 'int'), ('astype', 'b', 'int'), ('astype', 'b', 'float'),
      ('astype', 'k', 'bool'), ('astype', 'x', 'text'),
      ('astype', 'k', 'text'), ('astype', 'b', 'text'),
      ('astype', 'g', 'category'), ('astype', 'k', 'category'),
      ('astype', 'x', 'category'))

for how in ('sum', 'median', 'std', 'var', 'skew', 'kurt', 'mean', 'min',
            'max', 'count'):
    every(some() + BIG, ('reduce', 'x', how), ('reduce', 'k', how),
          ('reduce', 'y', how))
for q in (0, 0.05, 0.25, 0.5, 0.9, 1):
    every(some(3), ('quantile', 'x', q), ('quantile', 'k', q))
every(some() + BIG, ('quantiles', ['k', 'x', 'y'], [0, 0.1, 0.33, 0.75, 1]),
      ('nunique', 'x'), ('nunique', 'h'), ('nunique', 'd'), ('unique', 'g'),
      ('unique', 'x'), ('unique', 'd'), ('describe',), ('describetext',),
      ('corr',))
for c in ('g', 'h', 'x', 'k', 'd', 'b'):
    for normalize in (False, True):
        for dropna in (True, False):
            every(some(2), ('valuecounts', c, normalize, dropna))

for keys in (['g'], ['k'], ['g', 'b'], ['h', 'g'], ['d'], ['x']):
    every(some(3) + BIG[:1],
          ('groupagg', keys, ['y'], ['count', 'mean', 'max', 'std']),
          ('groupagg', keys, ['i', 'y'], ['sum', 'min', 'median']),
          ('groupsize', keys, True), ('groupsize', keys, False),
          ('transform', keys, 'y', 'mean'), ('transform', keys, 'i', 'sum'))
every(some(5) + BIG, ('groupagg', ['g'], ['x'], ['sum', 'mean', 'var', 'skew',
                                                 'kurtosis', 'nunique']),
      ('groupagg', ['b'], ['d', 'e'], ['min', 'max', 'first', 'last',
                                       'count', 'nunique']),
      ('groupagg', ['k'], ['g', 'b'], ['first', 'last', 'count', 'nunique']),
      ('grouplist', ['g'], [['x', 'iqr', 'spread'], ['x', 'q0.9', 'q90'],
                            ['i', 'last', 'i'], ['y', 'mean', 'avg']], True),
      ('grouplist', ['g', 'b'], [['x', 'sum', 'total'],
                                 ['i', 'count', 'n']], False),
      ('transform', ['g'], 'x', 'max'), ('transform', ['g', 'b'], 'x', 'sum'),
      ('transform', ['g'], 'd', 'first'), ('transform', ['h'], 'g', 'count'))

for how in ('inner', 'left', 'right', 'outer'):
    for keys in (['g'], ['k'], ['g', 'k'], ['x']):
        for i in some(4):
            case('merge', i, R.choice(RIGHT), keys, how, R.random() < 0.5)
    for lk, rk in ((['i'], ['k']), (['k'], ['x']), (['i', 'g'], ['k', 'g'])):
        for i in some(3):
            case('mergeon', i, R.choice(RIGHT), lk, rk, how)
for names in (['i', 'g'], ['k', 'x', 'g'], ['i', 'd', 'b'], ['x']):
    for i in some(3):
        case('concat', i, R.choice(RIGHT), names)

every(some(), ('melt', ['i'], ['x', 'y']), ('melt', ['g', 'i'], ['k', 'i']),
      ('melt', ['i', 'b'], ['g', 'h']), ('melt', [], ['x', 'k']))
every(WIDE, ('melt', ['id', 'who'], ['ww17', 'ww18']),
      ('melt', ['id'], ['col17', 'who']),
      ('widetolong', ['ww', 'col'], ['id']), ('widetolong', ['col'], ['id']))
every(some(5), ('pivot', ['i'], 'g', 'x'), ('pivot', ['i'], 'k', 'h'),
      ('pivot', ['i'], 'b', 'k'), ('pivot', ['g'], 'b', 'y'))
for how in ('mean', 'sum', 'count', 'min', 'max'):
    every(some(3) + BIG[:1], ('pivottable', ['g'], 'b', 'x', how),
          ('pivottable', ['g'], 'k', 'i', how),
          ('pivottable', ['b', 'g'], 'h', 'y', how))
every(some(6) + BIG[:1], ('crosstab', 'g', 'b'), ('crosstab', 'h', 'g'),
      ('crosstab', 'k', 'g'))
every(some(), ('dummies', 'g', False), ('dummies', 'k', False),
      ('dummies', 'h', True))
every(some(6) + BIG[:1], ('qcut', 'y', ['low', 'mid', 'high']),
      ('qcut', 'y', ['1', '2', '3', '4', '5']), ('qcut', 'x', ['lo', 'hi']),
      ('cut', 'k', [-3, 0, 2, 5], ['a', 'b', 'c'], False),
      ('cut', 'k', [-3, 0, 2, 5], ['a', 'b', 'c'], True),
      ('cut', 'y', [-10, 0, 10.5], ['neg', 'pos'], False))

every(MAIN[-6:], ('text', 'lower'), ('text', 'upper'), ('text', 'strip'),
      ('text', 'len'), ('text', 'slice', 0, 2), ('text', 'slice', -3, None),
      ('text', 'slice', 1, -1), ('text', 'slice', 3, None),
      ('text', 'match', r'\d+', 0), ('text', 'match', r'\d+', -1),
      ('text', 'match', r'\d+', 1), ('text', 'match', r'(\w)\s', 0),
      ('text', 'count', 'a'), ('text', 'count', r'\w+'),
      ('text', 'replace', 'a', '', False), ('text', 'replace', '.', '_',
                                            False),
      ('text', 'replace', '[^a-z0-9_]', '', True),
      ('text', 'replace', r'(\w+) (\w+)', r'\2-\1', True),
      ('textmask', 'startswith', 'a'), ('textmask', 'startswith', ' '),
      ('textmask', 'endswith', ' '), ('textmask', 'endswith', '\u00e9'),
      ('textmask', 'contains', '.', False), ('textmask', 'contains',
                                             r'^\w\w$', True))

CSV = [
    ('a,b,c\n1,2.5,x\n3,,y\n', {}),
    ('a,b\n1,True\n2,False\n', {}), ('a,b\n1,true\n2,\n', {}),
    ('a,b\n1,True\n2,maybe\n', {}), ('a\n1\n\n2\n\n', {}),
    ('a,b\r\n1,2\r\n3,4\r\n', {}), ('a,b\n1,"x, y"\n2,"say ""hi"""\n', {}),
    ('a,b\n1,"two\nlines"\n2,z', {}), ('a,b\n"1","2"\n"3","4"\n', {}),
    ('a,a,a\n1,2,3\n', {}), (',b\n1,2\n', {}), ('a,b,c\n1,2\n3\n', {}),
    ('a,b\n1,2\n1,2,3\n', {'ragged': True}), ('a,b\n', {}), ('', {}),
    ('a;b\n1,5;2\n', {'sep': ';'}), ('a\tb\n1\t\n', {'sep': '\t'}),
    ('1,2\n3,4\n', {'header': False}),
    ('1,2\n3,4\n', {'header': False, 'names': ['p', 'q']}),
    ('a,b\n3,4\n', {'names': ['p', 'q']}),
    ('note\nmore, notes\na,b\n1,2\n', {'skiprows': 2}),
    ('a,b\n1,2\n3,4\ntotal,9\n', {'footer': 1}),
    ('a,b,c\n1,2,3\n', {'usecols': ['c', 'a']}),
    ('a,b\n1,-\n2,5\n', {'na': ['-']}),
    ('a,b\n007,1\n010,2\n', {'text': ['a']}),
    ('a,b\n2024-01-02,1\n,2\n', {'dates': ['a']}),
    ('a\nNA\nN/A\nnull\nNone\nnan\n-nan\n<NA>\n', {}),
    ('a\nna\nNa\nnone\n', {}), ('a\ninf\n-inf\n1\n', {}),
    ('a,b\n1e5,0.1\n2,1E-7\n', {}), ('a\n 1\n2 \n', {}),
    ('a,b\n ,x\n1,y\n', {}), ('a\n12345678.90123456789\n1\n', {}),
    ('\ufeffa,b\n1,2\n', {}), ('a,b\n,\n,\n', {}),
    ('a\n9223372036854775807\n-9223372036854775807\n', {}),
]
for t, o in CSV:
    case('readcsv', t, o)
every(some(6), ('tocsv', ['i', 'g', 'h', 'x']), ('tocsv', ['y', 'b', 'd']),
      ('tocsv', ['e', 'k']), ('tocsv', ['h']))


# ---- output ----------------------------------------------------------------

def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8')))
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    lines, line = [], ''
    for p in pieces:
        if len(line) + len(p) > 200 and line:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return (" +\n" + indent).join(lines)


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ tables_goldens.inc - generated by src/tables_goldens.py\n'
  '  from pandas %s on CPython %d.%d. Do not edit by hand.\n'
  '  TablesCases[i] is an operation (see the generator) and\n'
  '  TablesExpected[i] its pandas result. }\n\nconst\n'
  % ((pd.__version__,) + sys.version_info[:2]))
array('TablesFixtures', FIXTURES)
array('TablesCases', [c for c, _ in CASES])
array('TablesExpected', [e for _, e in CASES])
