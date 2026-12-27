"""Generate CPython 3.12 getpass goldens for units/fpc/Getpass.

Replays getpass.fallback_getpass(prompt, stream) against a text-mode
input built like sys.stdin (io.TextIOWrapper, utf-8, universal
newlines), calling it until EOFError, and records each returned line,
the text written to the output stream, and the EOF. Inputs mix '\\n',
'\\r', '\\r\\n', empty lines, a missing final newline and non-ASCII
text. Writes units/fpc/Getpass/getpass_goldens.inc.

Also runs this file as a program in a terminal of its own, once for each
of TTY_CASES, and records all that the terminal shows; the Pascal test
does the same with itself.

Run: python3.12 -I -W ignore src/getpass_goldens.py
"""
import getpass
import io
import os
import pty
import random
import signal
import sys
import warnings

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Getpass', 'getpass_goldens.inc')

PIECES = ['a', 'pw', 'secret', ' ', '\t', 'é', '€', '中', '\U0001F600',
          '\n', '\n', '\r', '\r\n', '\r\r', '\n\r', '\x00', 'x' * 40]
PROMPTS = ['Password: ', '', 'pw> ', 'Passwört: ', '\n']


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


# what the program does, and what is typed once it asks
TTY_CASES = [
    ('tty', 'secret\n'), ('tty', '\n'), ('tty', 'g\u00e9n\u00e9ral\n'),
    ('tty', 'ab\x7fc\n'), ('tty', '\x04'), ('stderr', 'secret\n'),
    ('ascii', 'secret\n'),
    ('noctty', 'secret\n'), ('noctty', '\x04'),
    ('noctty-stream', 'secret\n'), ('noctty-ascii', 'secret\n'),
    ('noctty-text', ''), ('noctty-empty', ''), ('noctty-null', ''),
    ('noctty-closed', ''), ('noctty-none', ''), ('fallback', 'shown\n'),
    ('error', ''),
]


def child(mode):
    """One way to call getpass(), told on standard output."""
    TIOCNOTTY = 0x5422
    if mode.startswith('noctty'):
        import fcntl
        signal.signal(signal.SIGHUP, signal.SIG_IGN)
        with open('/dev/tty') as f:
            fcntl.ioctl(f.fileno(), TIOCNOTTY)
    stream = None
    prompt = 'Pw\u00e9: '
    if mode in ('stderr', 'noctty-stream'):
        stream = sys.stderr
    elif mode in ('ascii', 'noctty-ascii'):
        stream = io.TextIOWrapper(io.FileIO(2, 'w', closefd=False), 'ascii')
    elif mode == 'noctty-text':
        sys.stdin = io.StringIO('one\ntwo\n')
    elif mode == 'noctty-empty':
        sys.stdin = io.StringIO('')
    elif mode == 'noctty-null':
        sys.stdin = open('/dev/null')
    elif mode == 'noctty-closed':
        sys.stdin = open('/dev/null')
        sys.stdin.close()
    elif mode == 'noctty-none':
        sys.stdin = None
    with warnings.catch_warnings(record=True) as log:
        warnings.simplefilter('error' if mode == 'error' else 'always')
        try:
            if mode in ('fallback', 'error'):
                res = getpass.fallback_getpass(prompt)
            else:
                res = getpass.getpass(prompt, stream)
            res = '<' + res + '>'
        except Exception as e:
            res = '!' + type(e).__name__ + ' ' + str(e)
    if stream is not None:
        stream.flush()
    print(res)
    for w in log:
        print(w.category.__name__, w.message)


def in_terminal(mode, typed):
    pid, fd = pty.fork()
    if pid == 0:
        os.environ['LC_ALL'] = 'C.UTF-8'
        os.execv(sys.executable, [sys.executable, '-I', __file__, mode])
    shown = b''
    while True:
        try:
            data = os.read(fd, 1000)
        except OSError:
            break
        if not data:
            break
        shown += data
        if typed and shown.endswith(b': '):
            os.write(fd, typed.encode())
            typed = ''
    os.close(fd)
    os.waitpid(pid, 0)
    return shown.decode()


def main():
    if len(sys.argv) > 1:
        child(sys.argv[1])
        return
    warnings.simplefilter('ignore')
    rng = random.Random(20261219)
    cases = []
    for _ in range(1500):
        data = ''.join(rng.choice(PIECES) for _ in range(rng.randint(0, 8)))
        prompt = rng.choice(PROMPTS)
        inp = io.TextIOWrapper(io.BytesIO(data.encode('utf-8')),
                               encoding='utf-8')
        out = io.StringIO()
        results = []
        while True:
            start = out.tell()
            saved, sys.stdin = sys.stdin, inp   # fallback reads sys.stdin
            try:
                line = getpass.fallback_getpass(prompt, out)
            except EOFError:
                results.append('EOF ' + out.getvalue()[start:])
                break
            finally:
                sys.stdin = saved
            results.append('OK ' + line + '\x01' + out.getvalue()[start:])
        cases.append((prompt, data, '\x02'.join(results)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/getpass_goldens.py from CPython %s '
                'getpass. Do not edit.\n  Expected: one entry per call '
                'until EOF, joined by #2: "OK " + line + #1 +\n'
                '  output, or "EOF " + output. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  GpGoldenCount = %d;\n' % n)
        for name, idx in (('GpGoldenPrompts', 0), ('GpGoldenInputs', 1),
                          ('GpGoldenExpected', 2)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
        f.write('\n  { TTY_CASES: what the program does, what is typed, and '
                'what the\n    terminal shows }\n')
        f.write('  GP_TTY: array[0..%d, 0..2] of string = (\n'
                % (len(TTY_CASES) - 1))
        f.write(',\n'.join(
            '    (' + ',\n     '.join(lit(x) for x in
                                      (m, t, in_terminal(m, t))) + ')'
            for m, t in TTY_CASES) + ');\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
