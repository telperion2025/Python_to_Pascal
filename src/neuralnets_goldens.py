"""Goldens for the NeuralNets units: outputs and gradients of PyTorch.

Run with PyTorch installed; prints units/fpc/NeuralNets/neuralnets_goldens.inc:

    python3 src/neuralnets_goldens.py > units/fpc/NeuralNets/neuralnets_goldens.inc

Weights and inputs come from a small generator that the Pascal test repeats
(series), so that they need no space here. A case holds the output, then the
gradient of sum(output * series) by each input in full, then for each
parameter one number, the sum of its gradient times another series.
"""
import math
import sys

import numpy as np
import torch
import torch.nn.functional as F
from torch import nn

torch.set_default_dtype(torch.float64)
torch.set_num_threads(1)

CASES = []
STATES = []


def series(count, seed):
    """Multiples of 1/1024 from -1 to below 1."""
    out = []
    state = seed
    for _ in range(count):
        state = (state * 1103515245 + 12345) % 2 ** 31
        out.append(((state >> 16) % 2048 - 1024) / 1024)
    return np.array(out)


def tensor(shape, seed, grad=True):
    t = torch.tensor(series(math.prod(shape), seed).reshape(shape))
    return t.requires_grad_(grad)


def case(name, *lists):
    CASES.append((name, np.concatenate(
        [np.ravel(np.asarray(v, dtype=float)) for v in lists])))


def fill(module, seed):
    """Weights halved; running variances are made positive."""
    lines = []
    for name, t in module.state_dict().items():
        if name.endswith('num_batches_tracked'):
            continue
        v = series(t.numel(), seed) / 2
        if name.endswith('running_var'):
            v = np.abs(v) + 0.5
        t.copy_(torch.tensor(v.reshape(t.shape)))
        lines.append('%s %s' % (name, list(t.shape)))
        seed += 1
    return lines


def judge(name, out, inputs=(), module=None):
    outs = out if isinstance(out, (list, tuple)) else [out]
    loss = sum((o * torch.tensor(series(o.numel(), 900 + i)
                                 .reshape(o.shape))).sum()
               for i, o in enumerate(outs))
    loss.backward()
    lists = [o.detach().numpy() for o in outs]
    lists += [x.grad.numpy() for x in inputs]
    if module is not None:
        lists.append([0.0 if p.grad is None else
                      float((p.grad.numpy().ravel()
                             * series(p.numel(), 700 + i)).sum())
                      for i, p in enumerate(module.parameters())])
    case(name, *lists)


def network(name, module, run, *inputs):
    """run gives the output of the filled module for the inputs."""
    with torch.no_grad():
        lines = fill(module, 100)
    STATES.append((name, ';'.join(lines)))
    judge(name, run(*inputs), inputs, module)


# ---- operations ------------------------------------------------------------
A, B = (3, 4), (4,)


def op(name, run, *shapes):
    inputs = [tensor(s, 11 + i) for i, s in enumerate(shapes)]
    judge('op ' + name, run(*inputs), inputs)


op('add', lambda a, b: a + b, A, B)
op('sub', lambda a, b: a - b, B, A)
op('mul', lambda a, b: a * b, (2, 3, 4), (3, 1))
op('div', lambda a, b: a / (b + 3), A, (3, 1))
op('max2', lambda a, b: torch.maximum(a, b), A, A)
op('min2', lambda a, b: torch.minimum(a, b), A, B)
for unary_name, unary in (
        ('relu', F.relu), ('leaky', lambda a: F.leaky_relu(a, 0.1)),
        ('elu', F.elu), ('gelu', F.gelu), ('sigmoid', torch.sigmoid),
        ('tanh', torch.tanh), ('softplus', F.softplus), ('exp', torch.exp),
        ('sin', torch.sin), ('cos', torch.cos), ('silu', F.silu),
        ('abs', torch.abs), ('square', torch.square)):
    op(unary_name, lambda a, f=unary: f(a * 3), A)
op('log', lambda a: torch.log(a + 2), A)
op('sqrt', lambda a: torch.sqrt(a + 2), A)
op('lgamma', lambda a: torch.lgamma(a * 3 + 3.5), A)
op('matmul', lambda a, b: a @ b, (2, 3, 4), (2, 4, 2))
op('matmul wide', lambda a, b: a @ b, (2, 1, 3, 4), (3, 4, 2))
op('sum', lambda a: a.sum(1), (2, 3, 4))
op('mean', lambda a: a.mean(-1, keepdim=True), (2, 3, 4))
op('var', lambda a: a.var(1), (2, 3, 4))
op('var all', lambda a: a.var(0, unbiased=False), A)
op('max', lambda a: a.max(2).values, (2, 3, 4))
op('min', lambda a: a.min(0, keepdim=True).values, A)
op('softmax', lambda a: torch.softmax(a, 1), (2, 3, 4))
op('logsoftmax', lambda a: torch.log_softmax(a, -1), A)
op('cumsum', lambda a: torch.cumsum(a, 1), (2, 3, 4))
op('permute', lambda a: a.permute(2, 0, 1), (2, 3, 4))
op('concat', lambda a, b: torch.cat([a, b], 1), (2, 3, 2), (2, 1, 2))
op('stack', lambda a, b: torch.stack([a, b], 1), A, A)
op('slice', lambda a: a[:, 1:3], (2, 4, 2))
op('select', lambda a: a[:, [2, 0, 2]], (2, 3, 2))
op('expand', lambda a: a.expand(2, 3, 4), (3, 1))
op('pad', lambda a: F.pad(a, (2, 1)), A)
op('masked', lambda a: a.masked_fill(
    torch.tensor(series(12, 5).reshape(3, 4)) > 0, -2.0), A)
op('conv', lambda x, w, b: F.conv1d(x, w, b, stride=2, padding=2,
                                    dilation=2), (2, 4, 9), (3, 4, 3), (3,))
op('conv groups', lambda x, w: F.conv1d(x, w, groups=2), (2, 4, 6),
   (4, 2, 3))
op('maxpool', lambda x: F.max_pool1d(x, 3, 2, 1), (2, 3, 8))
op('maxpool ceil', lambda x: F.max_pool1d(x, 3, 2, ceil_mode=True),
   (2, 2, 8))
op('avgpool', lambda x: F.avg_pool1d(x, 3, 2, 1), (2, 3, 8))
op('layernorm', lambda x: F.layer_norm(x, (3, 4)), (2, 3, 4))

# ---- layers ----------------------------------------------------------------
network('mlp', m := nn.Sequential(nn.Linear(5, 4), nn.ReLU(),
                                  nn.LayerNorm(4), nn.Linear(4, 2,
                                                             bias=False)),
        lambda x: m(x), tensor((3, 5), 1))
network('embedding', m := nn.Embedding(5, 3),
        lambda: m(torch.tensor([[1, 4], [1, 0]])))
network('batchnorm', m := nn.BatchNorm1d(3), lambda x: m(x),
        tensor((4, 3, 5), 1))
case('batchnorm running', m.running_mean, m.running_var)
m.eval()
m.zero_grad()
x = tensor((4, 3), 2)
judge('batchnorm eval', m(x), [x], m)
for mode in ('zeros', 'replicate', 'circular'):
    network('conv ' + mode, m := nn.Conv1d(3, 2, 3, padding=2,
                                           padding_mode=mode),
            lambda x: m(x), tensor((2, 3, 6), 1))
network('causal', m := nn.Conv1d(3, 2, 3, dilation=2),
        lambda x: m(F.pad(x, (4, 0))), tensor((2, 3, 6), 1))

# ---- recurrent networks ----------------------------------------------------
for name, kind, args in (
        ('rnn', nn.RNN, dict(num_layers=2)),
        ('rnn relu', nn.RNN, dict(nonlinearity='relu')),
        ('lstm', nn.LSTM, dict()),
        ('lstm deep', nn.LSTM, dict(num_layers=2, bidirectional=True)),
        ('gru', nn.GRU, dict(num_layers=2)),
        ('gru both', nn.GRU, dict(bidirectional=True))):
    m = kind(3, 4, batch_first=True, **args)

    def run(x):
        out, last = m(x)
        return [out] + (list(last) if isinstance(last, tuple) else [last])
    network(name, m, run, tensor((2, 5, 3), 1))


# ---- attention -------------------------------------------------------------
class Book(nn.Module):
    """The attention of chapter 14, with its scoring functions."""

    def __init__(self, how, enc, dec):
        super().__init__()
        self.how = how
        if how == 'general':
            self.W = nn.Parameter(torch.zeros(dec, enc))
        if how in ('additive', 'concat'):
            self.v = nn.Parameter(torch.zeros(dec))
        if how == 'additive':
            self.W_q = nn.Linear(dec, dec)
            self.W_v = nn.Linear(enc, dec)
        if how == 'concat':
            self.W = nn.Linear(dec + enc, dec)

    def forward(self, query, values):
        if self.how == 'dot':
            s = (values @ query.unsqueeze(2)).squeeze(2)
        elif self.how == 'scaled':
            s = (values @ query.unsqueeze(2)).squeeze(2) \
                / math.sqrt(query.shape[1])
        elif self.how == 'general':
            s = (values @ (query @ self.W).unsqueeze(2)).squeeze(2)
        elif self.how == 'additive':
            s = torch.tanh(self.W_q(query.unsqueeze(1))
                           + self.W_v(values)) @ self.v
        else:
            q = query.unsqueeze(1).expand(-1, values.shape[1], -1)
            s = torch.tanh(self.W(torch.cat([q, values], 2))) @ self.v
        w = torch.softmax(s, 1)
        return [(w.unsqueeze(1) @ values).squeeze(1), w]


for how in ('dot', 'scaled', 'general', 'additive', 'concat'):
    enc = 3 if how in ('dot', 'scaled') else 4
    network('attention ' + how, m := Book(how, enc, 3),
            lambda q, v: m(q, v), tensor((2, 3), 1), tensor((2, 5, enc), 2))

MASK = torch.triu(torch.ones(5, 5), 1).bool()
network('multihead', m := nn.MultiheadAttention(8, 2, batch_first=True),
        lambda q, k: list(m(q, k, k)), tensor((2, 3, 8), 1),
        tensor((2, 5, 8), 2))
network('multihead mask', m := nn.MultiheadAttention(6, 3, batch_first=True),
        lambda q: list(m(q, q, q, attn_mask=MASK)), tensor((2, 5, 6), 1))
for first in (False, True):
    network('encoder' + (' first' if first else ''),
            m := nn.TransformerEncoder(nn.TransformerEncoderLayer(
                8, 2, 12, 0.0, 'gelu', batch_first=True, norm_first=first),
                2, enable_nested_tensor=False),
            lambda x: m(x, mask=MASK), tensor((2, 5, 8), 1))
    network('decoder' + (' first' if first else ''),
            m := nn.TransformerDecoderLayer(8, 2, 12, 0.0, batch_first=True,
                                            norm_first=first),
            lambda x, e: m(x, e, tgt_mask=MASK), tensor((2, 5, 8), 1),
            tensor((2, 3, 8), 2))



def sparsemax(z):
    s = torch.sort(z, descending=True, dim=-1).values
    c = torch.cumsum(s, -1)
    k = torch.arange(1, z.shape[-1] + 1)
    n = ((1 + k * s) > c).sum(-1, keepdim=True)
    tau = (torch.gather(c, -1, n - 1) - 1) / n
    return torch.clamp(z - tau, min=0)


op('sparsemax', sparsemax, (2, 3, 5))


# ---- forecasters -----------------------------------------------------------
class Tables(nn.ModuleList):
    def __init__(self, cards):
        super().__init__(nn.Embedding(c, min(50, (c + 1) // 2))
                         for c in cards)


class Sequence(nn.Module):
    """The Seq2Seq models of chapters 13 to 15 for a window of 8 values and a
    horizon of 3: 1 past, 2 known, 1 static feature, 5 categories (3 wide).
    """

    def __init__(self, head, width=1, both=False, how=None):
        super().__init__()
        self.head, self.width = head, width
        self.embeddings = Tables([5])
        self.encoder = nn.LSTM(1 + 2 + 1 + 3 + 1, 4, 2, batch_first=True,
                               bidirectional=both)
        wide = 8 if both else 4
        self.attention = Book(how, wide, wide) if how else None
        if head == 'recurrent':
            self.decoder = nn.LSTM(1 + 2 + 1 + 3 + (wide if how else 0),
                                   wide, 2, batch_first=True)
            self.fc = nn.Linear(wide, width)
        else:
            self.fc = nn.Linear(wide * (8 if head == 'all' else 1),
                                3 * width)
        if how is None:
            del self.attention
        self.how = how

    def forward(self, y, past, known, static, codes):
        rows = y.shape[0]
        fixed = torch.cat([static, self.embeddings[0](codes)], 1)
        x = torch.cat([y.unsqueeze(2), known[:, 1:9],
                       fixed.unsqueeze(1).expand(-1, 8, -1), past], 2)
        o, (h, c) = self.encoder(x)
        if self.head != 'recurrent':
            o = o[:, -1] if self.head == 'last' else o.reshape(rows, -1)
            out = self.fc(o)
            return out if self.width == 1 else out.reshape(rows, 3, -1)
        if self.encoder.bidirectional:
            h = torch.cat([h[0::2], h[1::2]], 2)
            c = torch.cat([c[0::2], c[1::2]], 2)
        value = y[:, -1:]
        seen = []
        for i in range(3):
            parts = [value, known[:, 8 + i], fixed]
            if self.how:
                parts.append(self.attention(h[-1], o)[0])
            out, (h, c) = self.decoder(torch.cat(parts, 1).unsqueeze(1),
                                       (h, c))
            out = self.fc(out.squeeze(1))
            seen.append(out)
            value = out[:, self.width // 2:self.width // 2 + 1]
        return torch.cat(seen, 1) if self.width == 1 else torch.stack(seen, 1)


class Transformer(nn.Module):
    def __init__(self):
        super().__init__()
        self.embeddings = Tables([5])
        self.input_projection = nn.Linear(8, 6, bias=False)
        self.transformer_encoder = nn.TransformerEncoder(
            nn.TransformerEncoderLayer(6, 2, 12, 0.0, batch_first=True), 2,
            enable_nested_tensor=False)
        self.decoder = nn.Sequential(nn.Linear(6, 7), nn.ReLU(),
                                     nn.Linear(7, 3))
        at = torch.arange(8.)[:, None] * torch.exp(
            -math.log(10000.) * torch.arange(0, 6, 2) / 6)
        self.at = torch.stack([torch.sin(at), torch.cos(at)], 2).flatten(1)

    def forward(self, y, past, known, static, codes):
        fixed = torch.cat([static, self.embeddings[0](codes)], 1)
        x = torch.cat([y.unsqueeze(2), known[:, 1:9],
                       fixed.unsqueeze(1).expand(-1, 8, -1), past], 2)
        x = self.input_projection(x) + self.at
        x = self.transformer_encoder(
            x, mask=torch.triu(torch.ones(8, 8), 1).bool())
        return self.decoder(x[:, -1])


def panel():
    """Windows from 1 of series 0 and from 5 of series 1."""
    rows = []
    for s, start in ((0, 1), (1, 5)):
        y = series(20, 41 + s) * 10 + 30
        part = y[start:start + 8]
        known = np.stack([series(20, 61 + s), series(20, 71 + s)], 1)
        rows.append(((part - part.mean()) / part.std(),
                     series(20, 51 + s)[start:start + 8, None],
                     known[start:start + 11], [s + 0.5]))
    return [torch.tensor(np.array(v)) for v in zip(*rows)] + [
        torch.tensor([1, 4])]


def forecaster(name, m):
    with torch.no_grad():
        STATES.append((name, ';'.join(fill(m, 100))))
    judge(name, m(*panel()), (), m)


forecaster('sequence last', Sequence('last'))
forecaster('sequence all', Sequence('all', 3))
forecaster('sequence recurrent', Sequence('recurrent'))
forecaster('sequence attention', Sequence('recurrent', 3, True, 'additive'))
forecaster('sequence transformer', Transformer())

# ---- losses ----------------------------------------------------------------
Y = tensor((3, 4), 21, False)
COUNTS = torch.floor((Y + 1) * 6)


def loss(name, run, shape):
    out = tensor(shape, 22)
    v = run(out)
    v.backward()
    case('loss ' + name, [v.item()], out.grad)


def pinball(q, y, f):
    return torch.maximum(q * (y - f), (q - 1) * (y - f))


loss('mse', lambda o: F.mse_loss(o, Y), (3, 4))
loss('mae', lambda o: F.l1_loss(o, Y), (3, 4))
loss('huber', lambda o: F.huber_loss(o, Y, delta=0.4), (3, 4))
loss('mape', lambda o: ((o - Y).abs() / Y.abs()).mean(), (3, 4))
loss('smape', lambda o: (2 * (o - Y).abs() / (o.abs() + Y.abs())).mean(),
     (3, 4))
QS = [0.1, 0.5, 0.9]
loss('quantiles', lambda o: torch.stack(
    [pinball(q, Y, o[..., i]) for i, q in enumerate(QS)]).mean(), (3, 4, 3))
LEAST = 1e-6
plus = lambda v: F.softplus(v) + LEAST
D = torch.distributions
loss('normal', lambda o: -D.Normal(o[..., 0], plus(o[..., 1]))
     .log_prob(Y).mean(), (3, 4, 2))
loss('student', lambda o: -D.StudentT(2 + plus(o[..., 0]), o[..., 1],
                                      plus(o[..., 2]))
     .log_prob(Y).mean(), (3, 4, 3))
loss('poisson', lambda o: -D.Poisson(plus(o[..., 0])).log_prob(COUNTS)
     .mean(), (3, 4, 1))


def negbinomial(o):
    mu, alpha = plus(o[..., 0]), plus(o[..., 1])
    return -D.NegativeBinomial(1 / alpha, logits=torch.log(mu * alpha)) \
        .log_prob(COUNTS).mean()


loss('negbinomial', negbinomial, (3, 4, 2))

# ---- optimisers ------------------------------------------------------------
O = torch.optim
for name, make in (
        ('sgd', lambda p: O.SGD(p, 0.1)),
        ('momentum', lambda p: O.SGD(p, 0.1, 0.9, weight_decay=0.02)),
        ('nesterov', lambda p: O.SGD(p, 0.1, 0.9, nesterov=True)),
        ('adam', lambda p: O.Adam(p, 0.05, weight_decay=0.02)),
        ('adamw', lambda p: O.AdamW(p, 0.05)),
        ('rmsprop', lambda p: O.RMSprop(p, 0.01, momentum=0.5)),
        ('adagrad', lambda p: O.Adagrad(p, 0.1))):
    w = tensor((4, 2), 31)
    step = make([w])
    X = tensor((6, 4), 32, False)
    T = tensor((6, 2), 33, False)
    norms = []
    for _ in range(12):
        step.zero_grad()
        (F.mse_loss(torch.tanh(X @ w), T) * 5).backward()
        norms.append(float(nn.utils.clip_grad_norm_([w], 1.0)))
        step.step()
    case('optim ' + name, w.detach(), norms)


def rates(make, steps, base=0.1):
    p = nn.Parameter(torch.zeros(1))
    step = O.SGD([p], base)
    s = make(step)
    out = []
    for _ in range(steps):
        out.append(step.param_groups[0]['lr'])
        step.step()
        s.step()
    return out


S = O.lr_scheduler
case('rate step', rates(lambda o: S.StepLR(o, 3, 0.5), 10))
case('rate exponential', rates(lambda o: S.ExponentialLR(o, 0.9), 10))
case('rate cosine', rates(lambda o: S.CosineAnnealingLR(o, 9, 0.01), 10))
case('rate onecycle', rates(lambda o: S.OneCycleLR(o, 0.2, total_steps=20),
                            20))
p = nn.Parameter(torch.zeros(1))
step = O.SGD([p], 0.1)
s = S.ReduceLROnPlateau(step, factor=0.5, patience=2, min_lr=0.02)
seen = []
for v in (5, 4, 4.5, 4, 4.2, 4.1, 3.9, 3.8999, 3.95, 4, 4, 4, 4, 4, 4, 4, 4):
    s.step(v)
    seen.append(step.param_groups[0]['lr'])
case('rate plateau', seen)

# ---- output ----------------------------------------------------------------


def lit(s):
    return ' +\n    '.join("'%s'" % s[i:i + 200]
                           for i in range(0, len(s) or 1, 200))


def array(name, items):
    w('  %s: array[0..%d] of string = (\n' % (name, len(items) - 1))
    w(',\n'.join('    ' + lit(s) for s in items))
    w('\n  );\n')


def packed(values):
    return '[' + ','.join('%.12g' % v for v in values) + ']'


sys.stdout.reconfigure(encoding='ascii', newline='\n')
w = sys.stdout.write
w('{ neuralnets_goldens.inc - generated by src/neuralnets_goldens.py from\n'
  '  PyTorch %s on CPython %d.%d. Do not edit by hand. }\n\nconst\n'
  % ((torch.__version__.split('+')[0],) + sys.version_info[:2]))
array('NnNames', [n for n, _ in CASES])
array('NnExpected', [packed(v) for _, v in CASES])
array('NnNetworks', [n for n, _ in STATES])
array('NnStates', [s for _, s in STATES])
