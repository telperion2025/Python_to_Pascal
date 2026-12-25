#!/usr/bin/env python3.13
"""Generate units/fpc/MachineLearning/machinelearning_goldens.inc.

    python3.13 -m venv venv
    venv/bin/pip install numpy==2.5.5 scipy==1.18.1 scikit-learn==1.10.0 \
        lightgbm==4.7.0 ngboost==0.7.1 optuna==5.1.0 shap==0.54.1 \
        category_encoders==2.13.0 lime==0.2.0.1 tslearn
    venv/bin/python src/machinelearning_goldens.py \
        > units/fpc/MachineLearning/machinelearning_goldens.inc

Every expected value is what the Python package returned, with one change to
Optuna: its search sorts equal values in an order that depends on the
processor (numpy.argsort without kind='stable'). Here the sort is stable,
as it is in the Pascal unit.

MlData are the columns of the tables that the models are fitted to, as JSON
lists with null for a missing value. MlExpected holds a JSON list of numbers
for each name in MlNames.
"""

import json
import math
import sys
import warnings

import category_encoders
import lightgbm
import lime
import lime.lime_tabular
import ngboost
import numpy as np
import optuna
import optuna.samplers._tpe.parzen_estimator as parzen
import pandas as pd
import shap
import sklearn
import tslearn
import tslearn.metrics
from lightgbm import LGBMRegressor, early_stopping
from ngboost import NGBRegressor
from scipy import stats
from scipy.spatial.distance import squareform
from sklearn import metrics
from sklearn.cluster import KMeans
from sklearn.ensemble import IsolationForest, RandomForestRegressor
from sklearn.inspection import partial_dependence, permutation_importance
from sklearn.linear_model import (ElasticNet, LassoCV, LinearRegression,
                                  RidgeCV, Ridge)
from sklearn.manifold import TSNE, _t_sne
from sklearn.model_selection import (KFold, ParameterGrid, ParameterSampler,
                                     TimeSeriesSplit, cross_val_predict)
from sklearn.preprocessing import MinMaxScaler, RobustScaler, StandardScaler
from sklearn.tree import DecisionTreeRegressor, ExtraTreeRegressor

warnings.simplefilter('ignore')
optuna.logging.set_verbosity(optuna.logging.ERROR)


class StableNumpy:
    def __getattr__(self, name):
        return getattr(np, name)

    @staticmethod
    def argsort(a):
        return np.argsort(a, kind='stable')


parzen.np = StableNumpy()
DATA = []
CASES = []


def case(name, *lists):
    values = []
    for part in lists:
        values += [None if v is None or math.isnan(v) else float(v)
                   for v in np.ravel(part)]
    CASES.append((name, values))


def data(columns):
    for c in columns:
        DATA.append([None if math.isnan(v) else float(v) for v in c])


# ---- tables -----------------------------------------------------------------

r = np.random.RandomState(3)
N = 160
X = np.round(r.normal(size=(N, 4)), 3)
X[:, 3] = np.round(X[:, 3])
Y = np.round(X[:, 0] * 2 + np.sin(3 * X[:, 1]) + X[:, 3] * X[:, 0]
             + .1 * r.normal(size=N), 4)
W = np.round(r.random_sample(N) * 3, 3)
GAPS = X.copy()
GAPS[r.random_sample((N, 4)) < .1] = np.nan
data(X.T)
data(GAPS.T)
data([Y, W])

M = 900
B = np.round(r.normal(size=(M, 6)), 3)
B[:, 3] = np.round(B[:, 3] * 2)
B[:, 4] = np.maximum(0, B[:, 4])
B[:, 5] = np.minimum(20, np.floor(r.exponential(4, size=M)))
effect = r.normal(size=21)
C = (B[:, 0] * 2 + np.sin(3 * B[:, 1]) + B[:, 3] * B[:, 0]
     + effect[B[:, 5].astype(int)] + .1 * r.normal(size=M))
B[r.random_sample((M, 6)) < .05] = np.nan
B[:, 2] = np.floor(r.random_sample(M) * 3)
C = np.round(C + B[:, 2], 4)
V = np.round(r.random_sample(M) * 3, 3)
data(B.T)
data([C, V])

# ---- random numbers ---------------------------------------------------------

r = np.random.RandomState(42)
case('random', r.random_sample(3), r.uniform(-2, 5, 3),
     [r.randint(0, 10) for _ in range(5)], r.randint(3, 2000000000, 3),
     r.standard_normal(5), r.normal(3, 2, 2), r.permutation(12),
     r.choice(20, 6, replace=False), r.choice(4, 6, p=[.1, .2, .3, .4]),
     [r.randint(np.iinfo(np.int32).max) for _ in range(2)])

# ---- preparation and validation ---------------------------------------------

for name, scaler in (('standard', StandardScaler()),
                     ('minmax', MinMaxScaler()), ('robust', RobustScaler())):
    case(name, scaler.fit_transform(GAPS).T)

CITIES = ['York', 'Bath', 'York', 'Ely', 'Bath', 'York', 'York', 'Ely', 'Hull',
          'York']
TARGET = [3, 5, 4, 9, 6, 2, 5, 8, 7, 4]
SEEN = CITIES[:4] + ['Rye']
frame = pd.DataFrame({'city': CITIES})
seen = pd.DataFrame({'city': SEEN})
for name, encoder in (
        ('ordinal', category_encoders.OrdinalEncoder()),
        ('onehot', category_encoders.OneHotEncoder()),
        ('count', category_encoders.CountEncoder(handle_unknown=0)),
        ('frequency', category_encoders.CountEncoder(handle_unknown=0,
                                                     normalize=True)),
        ('target', category_encoders.TargetEncoder(min_samples_leaf=2,
                                                   smoothing=1.5))):
    encoder.fit(frame, pd.Series(TARGET))
    case(name, encoder.transform(seen).to_numpy(dtype=float).T)

F = LinearRegression().fit(X, Y).predict(X)
case('errors', metrics.mean_absolute_error(Y, F),
     metrics.mean_squared_error(Y, F),
     metrics.root_mean_squared_error(Y, F),
     metrics.mean_absolute_percentage_error(Y, F),
     metrics.median_absolute_error(Y, F), metrics.r2_score(Y, F),
     metrics.mean_pinball_loss(Y, F, alpha=.3), np.percentile(Y, 37))
for name, splitter, n in (
        ('kfold', KFold(4), 14),
        ('kfold shuffled', KFold(4, shuffle=True, random_state=9), 14),
        ('time split', TimeSeriesSplit(4), 23),
        ('time split limits', TimeSeriesSplit(
            3, max_train_size=6, test_size=4, gap=2), 25)):
    case(name, *[part for fold in splitter.split(np.zeros(n))
                 for part in fold])
case('cross predict', cross_val_predict(Ridge(), X, Y, cv=KFold(5)))

# ---- linear models ----------------------------------------------------------

m = LinearRegression().fit(X, Y)
case('linear', m.intercept_, m.coef_)
m = LinearRegression(fit_intercept=False).fit(X, Y, W)
case('linear weights', m.coef_)
m = Ridge(3).fit(X, Y, W)
case('ridge', m.intercept_, m.coef_)
m = RidgeCV([.1, 1, 10, 100]).fit(X, Y)
case('ridge cv', m.alpha_, m.intercept_, m.coef_, -m.best_score_)
m = ElasticNet(.1, l1_ratio=.3, tol=1e-14, max_iter=100000).fit(X, Y)
case('elastic', m.intercept_, m.coef_)
m = LassoCV(tol=1e-13, max_iter=100000).fit(X, Y)
case('lasso cv', m.alpha_, m.intercept_, m.coef_)

# ---- trees ------------------------------------------------------------------

for name, D in (('', X), (' gaps', GAPS)):
    m = DecisionTreeRegressor(max_depth=4, random_state=0).fit(D, Y, W)
    case('tree' + name, m.predict(D), m.feature_importances_)
    m = ExtraTreeRegressor(max_depth=5, max_features=.5,
                           random_state=7).fit(D, Y)
    case('extra tree' + name, m.predict(D))
    m = RandomForestRegressor(12, max_features=.6, min_samples_leaf=3,
                              random_state=42).fit(D, Y)
    case('forest' + name, m.predict(D), m.feature_importances_)
    m = IsolationForest(random_state=5, n_estimators=20,
                        contamination=.05).fit(D)
    case('isolation' + name, m.score_samples(D), m.offset_)


def boosted(name, cat='auto', stop=0, weights=None, **settings):
    settings = {'n_estimators': 20, 'verbose': -1, 'n_jobs': 1, **settings}
    model = LGBMRegressor(**settings)
    first = 700 if stop else M
    more = {}
    if stop:
        more = {'eval_set': [(B[first:], C[first:])],
                'callbacks': [early_stopping(stop, verbose=False)]}
    model.fit(B[:first], C[:first], categorical_feature=cat,
              sample_weight=None if weights is None else weights[:first],
              **more)
    p = model.predict(B)
    case(name, p[:40], p.sum(), model.booster_.feature_importance('split'))
    case(name + ' gain', model.booster_.feature_importance('gain'))
    return model


BOOSTED = boosted('boost')
boosted('boost drawn', random_state=42, colsample_bytree=.6, subsample=.7,
        subsample_freq=2)
boosted('boost half', random_state=1, colsample_bytree=.3, subsample=.4,
        subsample_freq=1, num_leaves=63)
boosted('boost absolute', objective='regression_l1')
boosted('boost huber', objective='huber', reg_alpha=1.5, reg_lambda=2.5,
        min_split_gain=.1)
boosted('boost quantile', objective='quantile', alpha=.2, max_depth=3)
boosted('boost weights', weights=V)
boosted('boost absolute weights', weights=V, objective='regression_l1')
CATEGORIES = boosted('boost categories', cat=[2, 5])
boosted('boost many categories', cat=[2, 3, 5], min_child_samples=5,
        num_leaves=80, max_bin=60)
boosted('boost early', stop=5, n_estimators=300, learning_rate=.4)

# with a fixed seed: it decides between splits that are equally good
base = DecisionTreeRegressor(max_depth=3, random_state=0)
m = NGBRegressor(Base=base, n_estimators=40, learning_rate=.05,
                 verbose=False).fit(X, Y)
d = m.pred_dist(X)
case('ngboost', d.params['loc'], d.params['scale'], d.ppf(.05), d.ppf(.95))
case('ngboost importance', m.feature_importances_[0])
m = NGBRegressor(Base=base, n_estimators=10, learning_rate=.05,
                 verbose=False).fit(X, Y, sample_weight=W)
d = m.pred_dist(X)
case('ngboost weights', d.params['loc'], d.params['scale'])

# ---- groups -----------------------------------------------------------------

for name, k, seed, tries in (('kmeans', 3, 0, 1), ('kmeans tries', 5, 7, 3),
                             ('kmeans many', 40, 1, 1)):
    m = KMeans(k, random_state=seed, n_init=tries).fit(X)
    case(name, m.labels_, m.cluster_centers_.T, m.inertia_, m.n_iter_)
case('cosine', metrics.pairwise.cosine_distances(X[:20]))
squares = metrics.pairwise.euclidean_distances(X, squared=True)
case('neighbours', squareform(_t_sne._joint_probabilities(
    squares, 15, 0))[:10])
case('tsne', TSNE(perplexity=15, init='pca', method='exact',
                  random_state=0).fit(X).kl_divergence_)
a, b = X[:25, 0], X[30:55, 1]
case('dtw', tslearn.metrics.dtw(a, b), tslearn.metrics.dtw(
    a, b, global_constraint='sakoe_chiba', sakoe_chiba_radius=6),
    tslearn.metrics.cdist_dtw([X[i * 10:i * 10 + 10, 0] for i in range(5)]))

# ---- search -----------------------------------------------------------------

LISTS = {'b': [1, 2, 3], 'a': [0, 1, 2]}


def rows(settings):
    return [[d[k] for k in sorted(d)] for d in settings]


case('grid', rows(ParameterGrid(LISTS)))
case('drawn lists', rows(ParameterSampler(LISTS, 5, random_state=42)))
case('drawn', rows(ParameterSampler(
    {'num': stats.randint(10, 100), 'obj': [0, 1, 2],
     'col': stats.uniform(.5, .5), 'z': list(range(7))}, 12,
    random_state=42)))


def objective(trial):
    leaves = trial.suggest_int('leaves', 10, 100)
    rate = trial.suggest_float('rate', 1e-3, .5, log=True)
    kind = trial.suggest_categorical('kind', [0, 1, 2])
    share = trial.suggest_float('share', .5, 1)
    size = trial.suggest_int('size', 1, 400, log=True)
    step = trial.suggest_float('step', 0, 1, step=.125)
    return ((leaves - 40) ** 2 / 900 + (math.log(rate) + 3) ** 2
            + [.5, 0, 1][kind] + share * step + math.log(size) * .1)


study = optuna.create_study(sampler=optuna.samplers.TPESampler(seed=7))
study.optimize(objective, n_trials=70)
case('parzen', [[t.params[k] for k in ('leaves', 'rate', 'kind', 'share',
                                       'size', 'step')]
                for t in study.trials])

# ---- inspection -------------------------------------------------------------

forest = RandomForestRegressor(8, min_samples_leaf=5, max_features=.6,
                               random_state=1).fit(X, Y)
p = permutation_importance(forest, X, Y, n_repeats=4, random_state=3,
                           scoring='neg_mean_absolute_error')
case('permutation', p.importances_mean, p.importances_std)
p = partial_dependence(forest, X, [0], grid_resolution=15, kind='both',
                       method='brute')
case('dependence', p['grid_values'][0], p['average'][0],
     p['individual'][0][:3])
case('dependence all', partial_dependence(
    forest, X, [3], grid_resolution=15, method='brute')['average'][0])


def shares(name, model, D):
    e = shap.TreeExplainer(model, feature_perturbation='tree_path_dependent')
    case(name, np.ravel(e.expected_value)[0], e.shap_values(D).T)


shares('shap', forest, X[:25])
contributions = BOOSTED.predict(B[:25], pred_contrib=True)
case('shap boost', contributions[0, -1], contributions[:, :-1].T)
contributions = CATEGORIES.predict(B[:25], pred_contrib=True)
case('shap categories', contributions[0, -1], contributions[:, :-1].T)
e = lime.lime_tabular.LimeTabularExplainer(
    X, mode='regression', discretize_continuous=False, feature_selection='none',
    random_state=np.random.RandomState(4)).explain_instance(
    X[0], forest.predict, num_samples=300, num_features=4)
case('lime', [v for _, v in sorted(e.local_exp[1])], e.intercept[1],
     e.local_pred, e.score)

# ---- output -----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s), 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


def number(v):
    if v is None:
        return 'null'
    if v == int(v) and abs(v) < 1e15:
        return '%d' % v
    return '%.13g' % v


def packed(values):
    return '[' + ','.join(number(v) for v in values) + ']'


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ machinelearning_goldens.inc - generated by\n'
  '  src/machinelearning_goldens.py from scikit-learn %s, lightgbm %s,\n'
  '  ngboost %s, optuna %s, shap %s, category_encoders %s,\n'
  '  tslearn %s and numpy %s on CPython %d.%d. Do not edit by hand. }\n\n'
  'const\n' % ((sklearn.__version__, lightgbm.__version__,
                ngboost.__version__, optuna.__version__, shap.__version__,
                category_encoders.__version__, tslearn.__version__,
                np.__version__) + sys.version_info[:2]))
array('MlData', [packed(d) for d in DATA])
array('MlNames', [n for n, _ in CASES])
array('MlExpected', [packed(v) for _, v in CASES])
