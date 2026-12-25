"""Goldens for the NeuralForecast units: outputs and gradients of the models
of Nixtla's neuralforecast.

Run with neuralforecast installed; prints
units/fpc/NeuralForecast/neuralforecast_goldens.inc:

    python3 src/neuralforecast_goldens.py \
        > units/fpc/NeuralForecast/neuralforecast_goldens.inc

Weights and inputs come from the generator of neuralnets_goldens.py. A case
holds the forecast, then for each parameter one number, the sum of its
gradient times another series. Dropout is 0 everywhere.
"""
import logging
import math
import sys
import warnings

import numpy as np
import torch

warnings.filterwarnings('ignore')
logging.disable(logging.CRITICAL)
import neuralforecast  # noqa: E402
import neuralforecast.models as models  # noqa: E402
from neuralforecast.losses.pytorch import MAE, MQLoss  # noqa: E402

torch.set_default_dtype(torch.float64)
torch.set_num_threads(1)

CASES = []
W, H = 8, 3


def series(count, seed):
    """Multiples of 1/1024 from -1 to below 1."""
    out = []
    state = seed
    for _ in range(count):
        state = (state * 1103515245 + 12345) % 2 ** 31
        out.append(((state >> 16) % 2048 - 1024) / 1024)
    return np.array(out)


def like(t, seed):
    return torch.tensor(series(t.numel(), seed).reshape(t.shape))


def batch(channels, past, known, static):
    """Windows from 1 and 5: of series 0 and 1, or both of all channels."""
    y, p, k = [], [], []
    for row, start in ((0, 1), (1, 5)):
        for s in range(channels) if channels > 1 else (row,):
            v = (series(20, 41 + s) * 10 + 30)[start:start + W]
            y.append((v - v.mean()) / v.std())
            p.append(series(20, 51 + s)[start:start + W, None])
            k.append(np.stack([series(20, 61 + s), series(20, 71 + s)],
                              1)[start:start + W + H])
    if channels == 1:
        out = dict(insample_y=np.array(y)[:, :, None],
                   hist_exog=np.array(p), futr_exog=np.array(k),
                   stat_exog=np.array([[0.5, -0.25], [1.5, 0.75]]))
    else:
        def wide(v):
            v = np.array(v)
            return v.reshape((2, channels) + v.shape[1:])
        # batch, feature, step, series
        out = dict(insample_y=wide(y).transpose(0, 2, 1),
                   hist_exog=wide(p).transpose(0, 3, 2, 1),
                   futr_exog=wide(k).transpose(0, 3, 2, 1),
                   stat_exog=np.array([[s + 0.5, s / 2 - 0.25]
                                       for s in range(channels)]))
    out = {n: torch.tensor(v) for n, v in out.items()}
    out['insample_mask'] = torch.ones_like(out['insample_y'])
    if not past:
        out['hist_exog'] = None
    if not known:
        out['futr_exog'] = None
    if not static:
        out['stat_exog'] = None
    return out


def case(name, kind, quantiles=False, channels=1, past=False, known=False,
         static=False, evaluate=False, **settings):
    loss = MQLoss(quantiles=[0.1, 0.5, 0.9]) if quantiles else MAE()
    if channels > 1:
        settings['n_series'] = channels
    if past:
        settings['hist_exog_list'] = ['p']
    if known:
        settings['futr_exog_list'] = ['k1', 'k2']
    if static:
        settings['stat_exog_list'] = ['s1', 's2']
    m = getattr(models, kind)(h=H, input_size=W, loss=loss, **settings)
    m = m.double().train(not evaluate)
    weights = [(n, p) for n, p in m.named_parameters() if p.requires_grad]
    with torch.no_grad():
        for i, (_, p) in enumerate(weights):
            p.copy_(like(p, 100 + i) / 2)
    out = m(batch(channels, past, known, static))
    rows = 3 if quantiles else 1
    out = out.reshape(2, H, channels, rows)
    (out * like(out, 900)).sum().backward()
    digest = [0.0 if p.grad is None else
              float((p.grad * like(p, 700 + i)).sum())
              for i, (_, p) in enumerate(weights)]
    CASES.append((name, ';'.join('%s %s' % (n, list(p.shape))
                                 for n, p in weights),
                  np.concatenate([out.detach().numpy().ravel(), digest])))


STACKS = dict(stack_types=['identity', 'trend', 'seasonality'],
              mlp_units=2 * [[5, 5]])
case('nbeats', 'NBEATS', n_blocks=[2, 2, 2], **STACKS)
case('nbeats legendre', 'NBEATS', True, n_blocks=[1, 1, 1], n_basis=3,
     basis='legendre', activation='Tanh', **STACKS)
case('nbeatsx', 'NBEATSx', past=True, known=True, static=True,
     stack_types=['identity', 'exogenous', 'trend'], n_blocks=[1, 1, 1],
     mlp_units=2 * [[5, 5]], dropout_prob_theta=0.0)
SMALL = dict(mlp_units=2 * [[5, 5]], n_blocks=[1, 2],
             stack_types=['identity'] * 2, n_pool_kernel_size=[3, 1],
             n_freq_downsample=[2, 1])
case('nhits', 'NHITS', **SMALL)
case('nhits features', 'NHITS', True, past=True, known=True, static=True,
     pooling_mode='AvgPool1d', interpolation_mode='nearest', **SMALL)
case('nhits cubic', 'NHITS', mlp_units=[[5, 5]], n_blocks=[1],
     stack_types=['identity'], n_pool_kernel_size=[2],
     n_freq_downsample=[1], interpolation_mode='cubic')
case('dlinear', 'DLinear', moving_avg_window=5)
case('dlinear quantiles', 'DLinear', True, moving_avg_window=3)
case('nlinear', 'NLinear')
TIDE = dict(hidden_size=5, decoder_output_dim=4, temporal_decoder_dim=3,
            dropout=0.0, temporal_width=2)
case('tide', 'TiDE', layernorm=False, **TIDE)
case('tide features', 'TiDE', True, past=True, known=True, static=True,
     num_encoder_layers=2, num_decoder_layers=2, **TIDE)
MIX = dict(channels=3, n_block=2, ff_dim=4, dropout=0.0)
case('tsmixer', 'TSMixer', **MIX)
case('tsmixer eval', 'TSMixer', True, evaluate=True, revin=False, **MIX)
case('tsmixerx', 'TSMixerx', past=True, known=True, static=True, **MIX)
case('tsmixerx bare', 'TSMixerx', True, revin=False, **MIX)
# The decoder has an even number of steps here, because irfft drops one of an
# odd number.
AUTO = dict(hidden_size=6, n_head=2, conv_hidden_size=5, dropout=0.0,
            MovingAvg_window=3)
case('autoformer', 'Autoformer', factor=1, decoder_input_size_multiplier=0.6,
     **AUTO)
case('autoformer eval', 'Autoformer', True, known=True, evaluate=True,
     factor=2, decoder_input_size_multiplier=0.3, decoder_layers=2,
     activation='relu', **AUTO)
PATCH = dict(encoder_layers=2, n_heads=2, hidden_size=6,
             linear_hidden_size=5, dropout=0.0, fc_dropout=0.0,
             head_dropout=0.0, attn_dropout=0.0, learn_pos_embed=True)
case('patchtst', 'PatchTST', patch_len=4, stride=2, **PATCH)
case('patchtst affine', 'PatchTST', True, evaluate=True, patch_len=3,
     stride=3, revin_affine=True, revin_subtract_last=False,
     res_attention=False, **PATCH)
INVERTED = dict(channels=3, hidden_size=6, n_heads=2, e_layers=2, d_ff=5,
                dropout=0.0)
case('itransformer', 'iTransformer', **INVERTED)
case('itransformer known', 'iTransformer', True, known=True, use_norm=False,
     **INVERTED)
FUSION = dict(hidden_size=4, n_head=2, dropout=0.0, attn_dropout=0.0)
case('tft', 'TFT', **FUSION)
case('tft features', 'TFT', True, past=True, known=True, static=True,
     n_rnn_layers=2, **FUSION)
case('tft gru', 'TFT', static=True, rnn_type='gru', **FUSION)

# ---- output ----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s), 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ neuralforecast_goldens.inc - generated by\n'
  '  src/neuralforecast_goldens.py from neuralforecast %s and PyTorch %s\n'
  '  on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((neuralforecast.__version__, torch.__version__.split('+')[0])
     + sys.version_info[:2]))
array('NfNames', [n for n, _, _ in CASES])
array('NfWeights', [s for _, s, _ in CASES])
array('NfExpected', ['[' + ','.join('%.12g' % v for v in e) + ']'
                     for _, _, e in CASES])
