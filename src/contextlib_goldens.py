"""Generate CPython 3.12 contextlib goldens for units/fpc/ContextLib.

Each case is a random ExitStack script run as

    with ExitStack() as stack:
        <setup ops>
        <body: pass or raise>

Setup ops push exit functions (return False, return True, or raise),
callbacks (return or raise), enter suppress(...) / nullcontext() /
an inner ExitStack with its own exit functions and callbacks, or
pop_all() the entries so far into a stack that is closed after the
with statement. Every exit function logs the exception it saw. The
log, the outcome of the with statement and the outcome of each
popped stack's close() are recorded. Writes
units/fpc/ContextLib/contextlib_goldens.inc.

Run: python3.12 -I src/contextlib_goldens.py
"""
import os
import random
import sys
from contextlib import ExitStack, nullcontext, suppress

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'ContextLib', 'contextlib_goldens.inc')

CLASSES = {'ValueError': ValueError, 'LookupError': LookupError,
           'KeyError': KeyError, 'IndexError': IndexError,
           'TypeError': TypeError, 'Exception': Exception}
RAISABLE = ['ValueError', 'KeyError', 'IndexError', 'TypeError',
            'LookupError']


def exc_text(e):
    if e is None:
        return 'None'
    return '%s(%s)' % (type(e).__name__, e.args[0])


def make_exit(log, ident, beh):
    def f(et, ev, tb):
        log.append('f%d:%s' % (ident, exc_text(ev)))
        if beh == 's':
            return True
        if beh.startswith('x'):
            raise CLASSES[beh[1:]]('f%d' % ident)
        return False
    return f


def make_cb(log, ident, beh):
    def c():
        log.append('c%d' % ident)
        if beh.startswith('x'):
            raise CLASSES[beh[1:]]('c%d' % ident)
    return c


def rand_beh(rng, exit_func):
    r = rng.random()
    if exit_func and r < 0.3:
        return 's'
    if r < 0.55:
        return 'x' + rng.choice(RAISABLE)
    return 'r' if exit_func else 'n'


def gen_ops(rng, counter, depth):
    ops = []
    for _ in range(rng.randint(0, 7 if depth == 0 else 3)):
        r = rng.random()
        counter[0] += 1
        n = counter[0]
        if r < 0.35:
            ops.append(['F', str(n), rand_beh(rng, True)])
        elif r < 0.6:
            ops.append(['C', str(n), rand_beh(rng, False)])
        elif r < 0.75:
            ops.append(['S'] + rng.sample(list(CLASSES), rng.randint(0, 2)))
        elif r < 0.8:
            ops.append(['N'])
        elif r < 0.9 and depth == 0:
            ops.append(['I', gen_ops(rng, counter, 1)])
        elif depth == 0:
            ops.append(['P'])
    return ops


def apply_ops(stack, ops, log, popped):
    for op in ops:
        if op[0] == 'F':
            stack.push(make_exit(log, int(op[1]), op[2]))
        elif op[0] == 'C':
            stack.callback(make_cb(log, int(op[1]), op[2]))
        elif op[0] == 'S':
            stack.enter_context(suppress(*[CLASSES[c] for c in op[1:]]))
        elif op[0] == 'N':
            stack.enter_context(nullcontext())
        elif op[0] == 'I':
            inner = ExitStack()
            apply_ops(inner, op[1], log, popped)
            stack.enter_context(inner)
        elif op[0] == 'P':
            popped.append(stack.pop_all())


def run_case(ops, body):
    log, popped = [], []
    try:
        with ExitStack() as stack:
            apply_ops(stack, ops, log, popped)
            if body != 'ok':
                raise CLASSES[body]('body')
        log.append('OK')
    except Exception as e:
        log.append('RAISE ' + exc_text(e))
    for p in popped:
        try:
            p.close()
            log.append('CLOSE OK')
        except Exception as e:
            log.append('CLOSE RAISE ' + exc_text(e))
    return log


def enc_ops(ops):
    """Flatten: op fields joined by #1, ops by #2; an inner stack's ops
    are written as 'I' then its ops, then ']' """
    out = []
    for op in ops:
        if op[0] == 'I':
            out.append('I')
            out.extend(enc_ops(op[1]))
            out.append(']')
        else:
            out.append('\x01'.join(op))
    return out


def lit(s):
    b = s.encode('utf-8')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


def main():
    rng = random.Random(20261220)
    cases = []
    for _ in range(1500):
        ops = gen_ops(rng, [0], 0)
        body = 'ok' if rng.random() < 0.4 else rng.choice(RAISABLE)
        cases.append((body, '\x02'.join(enc_ops(ops)),
                      '\x02'.join(run_case(ops, body))))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/contextlib_goldens.py from CPython %s '
                'contextlib. Do not edit.\n  Ops: fields joined by #1, ops '
                'by #2 (I ... ] is an inner ExitStack).\n  Expected: log '
                'lines and outcomes joined by #2. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  ClGoldenCount = %d;\n' % n)
        for name, idx in (('ClGoldenBody', 0), ('ClGoldenOps', 1),
                          ('ClGoldenExpected', 2)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
