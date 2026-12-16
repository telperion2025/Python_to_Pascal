#!/usr/bin/env python3.12
"""Generate units/fpc/Shlex/shlex_goldens.inc from CPython 3.12.

    python3.12 -I src/shlex_goldens.py Lib/test/test_shlex.py \
        > units/fpc/Shlex/shlex_goldens.inc

The argument is CPython 3.12's Lib/test/test_shlex.py; its data and
posix_data tables become cases (their expected values are not used).

Every expected value is recorded from the shlex module of the
interpreter running this script (the committed file comes from
CPython 3.12.13, the 3.12 branch tip).

Each case is a small script run against shlex.shlex, and the
expected value is the transcript it produces: the recorded results
of the script's operations interleaved with everything the lexer
prints in debug mode. The Pascal test (units/fpc/Shlex/test_Shlex.pas)
runs the same script against TShlex and compares transcripts.

Script: operations separated by ';', fields by ' '. A string field
is written 'x' + the hex of its UTF-8 bytes; '-' stands for None.
    new P K T I     shlex(T, infile=I, posix=P, punctuation_chars=K)
                    K: '-' False, 'T' True, else a string field
    set NAME S      setattr(lex, NAME, S); S may be '-' (None)
    int NAME N      setattr(lex, NAME, N) for debug, lineno,
                    whitespace_split, posix
    addwc S         lex.wordchars += S
    file NAME S     a file the sourcehook may open (see below)
    pt S            lex.push_token(S)
    ps S I          lex.push_source(S, I)
    pop             lex.pop_source()
    get             record lex.get_token()
    read            record lex.read_token()
    list            record list(lex)
    el              record lex.error_leader()
    el2 F N         record lex.error_leader(F, N)
    info            record lineno, infile, state and token
    split C P S     record shlex.split(S, comments=C, posix=P)
    quote S         record shlex.quote(S)
    join S...       record shlex.join([S...])
The default sourcehook runs unchanged; only its open(newfile, "r")
is replaced (shlex.open) by a lookup of the script's 'file' entries,
returning an io.StringIO. The Pascal side overrides OpenSourceFile
the same way.

Transcript lines:
    T S | N         a token, or None
    L S S ...       a list of tokens
    S S             a string
    I N F S S       lineno, infile, state, token
    E Name S        an exception (the script stops there)
and the lexer's own debug lines, verbatim, with the repr of an
io.StringIO ('<_io.StringIO object at 0x...>') written as the
Pascal class name '<TShlexStringInput>'.
"""

import contextlib
import io
import random
import re
import shlex
import sys

assert sys.version_info[:2] == (3, 12), sys.version

FILES = {}


def fake_open(name, mode='r'):
    assert mode == 'r'
    return io.StringIO(FILES[name])


shlex.open = fake_open


def x(s):
    return '-' if s is None else 'x' + s.encode('utf-8').hex()


def unx(f):
    return None if f == '-' else bytes.fromhex(f[1:]).decode('utf-8')


class Out:
    def __init__(self):
        self.buf = []

    def write(self, s):
        self.buf.append(s)

    def flush(self):
        pass

    def text(self):
        t = ''.join(self.buf)
        return re.sub(r'<_io\.StringIO object at 0x[0-9a-f]+>',
                      '<TShlexStringInput>', t)


def tok(t):
    return 'N' if t is None else 'T ' + x(t)


def run(script):
    FILES.clear()
    out = Out()
    lex = None
    with contextlib.redirect_stdout(out):
        for op in script.split(';'):
            f = op.split(' ')
            try:
                c = f[0]
                if c == 'new':
                    k = f[2]
                    punct = False if k == '-' else True if k == 'T' else unx(k)
                    lex = shlex.shlex(unx(f[3]), infile=unx(f[4]),
                                      posix=bool(int(f[1])),
                                      punctuation_chars=punct)
                elif c == 'set':
                    setattr(lex, f[1], unx(f[2]))
                elif c == 'int':
                    setattr(lex, f[1], int(f[2]))
                elif c == 'addwc':
                    lex.wordchars += unx(f[1])
                elif c == 'file':
                    FILES[unx(f[1])] = unx(f[2])
                elif c == 'pt':
                    lex.push_token(unx(f[1]))
                elif c == 'ps':
                    lex.push_source(unx(f[1]), unx(f[2]))
                elif c == 'pop':
                    lex.pop_source()
                elif c == 'get':
                    r = lex.get_token()
                    print(tok(r))
                elif c == 'read':
                    r = lex.read_token()
                    print(tok(r))
                elif c == 'list':
                    r = list(lex)
                    print(' '.join(['L'] + [x(t) for t in r]))
                elif c == 'el':
                    print('S ' + x(lex.error_leader()))
                elif c == 'el2':
                    print('S ' + x(lex.error_leader(unx(f[1]), int(f[2]))))
                elif c == 'info':
                    print('I %d %s %s %s' % (lex.lineno, x(lex.infile),
                                             x(lex.state), x(lex.token)))
                elif c == 'split':
                    r = shlex.split(unx(f[3]), comments=bool(int(f[1])),
                                    posix=bool(int(f[2])))
                    print(' '.join(['L'] + [x(t) for t in r]))
                elif c == 'quote':
                    print('S ' + x(shlex.quote(unx(f[1]))))
                elif c == 'join':
                    print('S ' + x(shlex.join([unx(a) for a in f[1:]])))
                else:
                    raise AssertionError(c)
            except (ValueError, TypeError, IndexError) as e:
                print('E %s %s' % (type(e).__name__, x(str(e))))
                break
    return out.text()


CASES = []


def add(*ops):
    CASES.append(';'.join(ops))


def new(text, posix=False, punct=False, infile=None):
    k = '-' if punct is False else 'T' if punct is True else x(punct)
    return 'new %d %s %s %s' % (posix, k, x(text), x(infile))


# ---- CPython Lib/test/test_shlex.py data sets -------------------------

def load_testdata():
    src = open(sys.argv[1], encoding='utf-8').read() if len(sys.argv) > 1 \
        else None
    sets = []
    if src is None:
        return sets
    for name in ('data', 'posix_data'):
        m = re.search(r'^%s = r"""(.*?)"""' % name, src, re.S | re.M)
        rows = []
        for line in m.group(1).splitlines():
            parts = line.split('|')[:-1]
            rows.append(parts)
        sets.append(rows)
    return sets


DATA = load_testdata()
if DATA:
    data, posix_data = DATA
    for row in data:
        s = row[0].replace(r'\n', '\n')
        add(new(s), 'list')                       # testCompat
        add(new(s), 'int whitespace_split 1', 'list')
        add('split 0 0 ' + x(s))
        add('join ' + ' '.join(x(t) for t in row[1:]))
    for row in posix_data:
        s = row[0].replace(r'\n', '\n')
        add('split 1 1 ' + x(s))                  # testSplitPosix
        add('split 0 1 ' + x(s))
        add(new(s, posix=True), 'list')
        add('join ' + ' '.join(x(t) for t in row[1:]))

# testSyntaxSplit*
for d in ('&&', '&', '|&', ';&', ';;&', '||', '|', '&|', ';|', ';;|',
          ';', ';;', '<', '>'):
    for ss in ('echo hi %s echo bye' % d, 'echo hi%secho bye' % d,
               'echo hi%s echo bye' % d, 'echo hi%sout' % d):
        for ws in (0, 1):
            add(new(ss, punct=True), 'int whitespace_split %d' % ws, 'list')
for ss in ('( echo hi )', '(echo hi)'):
    for ws in (0, 1):
        add(new(ss, punct=True), 'int whitespace_split %d' % ws, 'list')
ss = "~/a&&b-c --color=auto||d *.py?"
for ws in (0, 1):
    add(new(ss, punct='|'), 'int whitespace_split %d' % ws, 'list')
    add(new(ss, punct='|', posix=True), 'int whitespace_split %d' % ws,
        'list')
add(new('a && b || c', punct=True), 'get', 'get', 'get', 'get', 'get', 'get',
    'get')
add(new('a_b__c', punct='_'), 'list')
for ws in (0, 1):
    add(new('a  && b  ||  c', punct='&'), 'int whitespace_split %d' % ws,
        'list')
add(new('f >"abc"', posix=True, punct=True), 'list')
add(new('f >\\"abc\\"', posix=True, punct=True), 'list')
for punct in (False, True):
    add(new("'')abc", posix=True, punct=punct), 'list')
add(new("'')abc", punct=True), 'list')
uni = "ℙƴ☂ℌøἤ"
for ws in (0, 1):
    add(new(uni, punct=True), 'int whitespace_split %d' % ws, 'list')
    add(new(uni, posix=True), 'int whitespace_split %d' % ws, 'list')
add(new('', punct='/|$%^'), 'list')

# testQuote / testJoin
safe = ('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
        '@%_-+=:,./')
add('quote ' + x(''))
add('quote ' + x(safe))
add('quote ' + x('test file name'))
for u in '"`$\\!\xe9\xe0\xdf':
    add('quote ' + x('test%sname' % u))
    add('quote ' + x("test%s'name'" % u))
for cmd in (['a ', 'b'], ['a', ' b'], ['a', ' ', 'b'], ['"a', 'b"'], [''],
            ["'"], ['a', '', 'b']):
    add('join ' + ' '.join(x(t) for t in cmd))
for c in ['été', '€', 'a\tb', '\n', '~', '#', '*', '?', '[',
          '-', 'a=b', 'a@b', ' ']:
    add('quote ' + x(c))

# ---- the class surface -----------------------------------------------

# pushback, error_leader, info, eof
add(new('a b'), 'pt x', 'pt y', 'get', 'get', 'get', 'get', 'get', 'get')
add(new('a b', posix=True), 'pt ' + x(''), 'get', 'get', 'get', 'get',
    'info')
add(new('one\ntwo\nthree', infile='f.sh'), 'el', 'get', 'el', 'get',
    'el', 'get', 'el', 'get', 'el', 'info')
add(new('one'), 'el', 'el2 %s 7' % x('g.sh'), 'set infile ' + x('h'),
    'el')
add(new('a b c', posix=True), 'set eof ' + x('b'), 'get', 'get', 'get',
    'get')
add(new('a b c'), 'set eof ' + x('b'), 'list')
add(new('a b c', posix=True), 'set eof -', 'list')
add(new('a b c'), 'get', 'info', 'get', 'info', 'get', 'info', 'get', 'info',
    'get', 'info')
add(new('ab "cd ef" gh', posix=True), 'read', 'info', 'read', 'info',
    'read', 'info', 'read', 'info', 'read', 'info')

# read_token pushback of a punctuation char (non-punctuation mode
# pushes it to the token pushback deque)
add(new('ab;cd'), 'read', 'read', 'get', 'get', 'get', 'get')
add(new('ab;cd', posix=True), 'read', 'read', 'get', 'get')

# sources (whitespace_split so that file names are one token)
WS = 'int whitespace_split 1'
add(new('a b c'), 'ps ' + x('x y') + ' -', 'get', 'info', 'get', 'get',
    'info', 'get', 'get', 'get', 'get')
add(new('a b c', posix=True), 'ps ' + x('x y') + ' ' + x('inc.sh'),
    'get', 'el', 'get', 'get', 'el', 'get', 'get', 'get')
add(new('a\nb'), 'get', 'ps ' + x('x\ny') + ' -', 'pop', 'info', 'get',
    'get')
add(new('a'), 'pop')
add(new('a', posix=True), 'get', 'get', 'pop')
add(new('a\nsource b.sh\nc', infile='dir/main.sh'), WS, 'set source ' +
    x('source'), 'file ' + x('dir/b.sh') + ' ' + x('b1 b2\nb3'), 'list')
add(new('a source "b.sh" c', infile='main.sh', posix=False), 'set source ' +
    x('source'), 'file ' + x('b.sh') + ' ' + x('b1\nb2'), 'get', 'get',
    'info', 'get', 'get', 'get', 'info', 'get')
add(new('a source /abs/b.sh c', infile='dir/main.sh'), WS, 'set source ' +
    x('source'), 'file ' + x('/abs/b.sh') + ' ' + x('inner'), 'list')
add(new('a source b.sh c'), WS, 'set source ' + x('source'),
    'file ' + x('b.sh') + ' ' + x('inner source c.sh deep'),
    'file ' + x('c.sh') + ' ' + x('d1 d2'), 'list')
add(new('a source b.sh c', infile='d/'), WS, 'set source ' + x('source'),
    'file ' + x('d/b.sh') + ' ' + x('inner'), 'list')
add(new('a source', posix=True), 'set source ' + x('source'), 'list')
add(new('a source ""', posix=True), 'set source ' + x('source'), 'list')
add(new('a source "" b', posix=False), 'set source ' + x('source'),
    'file ' + x('') + ' ' + x('empty'), 'list')
add(new('source source x', posix=True), 'set source ' + x('source'),
    'file ' + x('source') + ' ' + x('s1'), 'list')
add(new('source s.sh source s.sh', infile='a/b/c.sh'), WS, 'set source ' +
    x('source'), 'file ' + x('a/b/s.sh') + ' ' + x('one # comment\ntwo'),
    'int debug 1', 'list')

# debug output at each level
dbg_inputs = ['a b', 'a "b c" d\\ e', "x;y # c\nz", 'w(x)', "'q", 'e\\',
              'ab"cd"ef', 'é ­\x85\x7f\x01', "it's \"q\"",
              'a\tb\rc\nd']
for lvl in (1, 2, 3):
    for s in dbg_inputs:
        for posix in (False, True):
            add(new(s, posix=posix), 'int debug %d' % lvl, 'pt ' + x('p\'q'),
                'list')
        add(new(s, posix=True, punct=True), 'int debug %d' % lvl, 'list')
        add(new(s, posix=False), 'int debug %d' % lvl,
            'int whitespace_split 1', 'ps ' + x('in') + ' -', 'list')
        add(new(s, posix=True), 'int debug %d' % lvl,
            'ps ' + x('in') + ' ' + x('n.sh'), 'list')

# custom attributes
add(new('a:b:c'), 'set whitespace ' + x(':'), 'list')
add(new('a|b|c', posix=True), 'set quotes ' + x('|'), 'list')
add(new('a^ b ^"c d"', posix=True), 'set escape ' + x('^'), 'list')
add(new("'a\\'b' \"a\\\"b\"", posix=True), 'set escapedquotes ' +
    x('\'"'), 'list')
add(new("a ; b\nc", posix=True), 'set commenters ' + x(';'), 'list')
add(new("a-b.c"), 'addwc ' + x('-.'), 'list')
add(new("a b"), 'set wordchars ' + x(''), 'list')
add(new("a b", posix=True), 'set whitespace ' + x(''), 'list')
add(new("abc", posix=True), 'set state -', 'read', 'read')
add(new("abc", posix=True), 'set state ' + x('"'), 'read')
add(new("abc def", posix=True), 'set token ' + x('pre'), 'read', 'read')
# posix flipped after construction keeps the old eof, which
# read_token no longer returns, so list() would never stop: use get.
add(new("a\"b\" c", posix=False), 'int posix 1', 'get', 'get', 'get',
    'get', 'get')
add(new("a\"b\" c", posix=True), 'int posix 0', 'get', 'get', 'get',
    'get', 'get')
add(new("a b"), 'int lineno 41', 'el', 'list', 'el')
add(new("aa bb", punct='a'), 'list')
add(new("aéb €x", posix=True), 'list')
add(new("aéb €x", posix=False), 'list')
add(new("aéb €x", posix=False), 'addwc ' + x('€'), 'list')
add(new("a b", posix=True), 'set quotes ' + x('a'), 'list')
add(new("ab cd", posix=True), 'set escape ' + x('b'), 'list')

# ---- seeded random scenarios ------------------------------------------

rng = random.Random(20261216)
PIECES = ['a', 'b', 'xy', '1', '_', 'ab12', 'é', 'ß', '€',
          'λ', ' ', ' ', '  ', '\t', '\n', '\n', '\r', '"', '"', "'",
          "'", '\\', '\\', '#', ';', ';', '&', '&&', '|', '(', ')', '<', '>',
          '-', '.', '=', '~', '*', '?', '$', '`', '/', ',', '%', '@']
ATTR_CHARS = ['a', ':', ';', '"', "'", '\\', '^', '#', '|', '-', '.', ' ',
              '\n', 'é', '!', '(']


def rtext(n):
    return ''.join(rng.choice(PIECES) for _ in range(n))


def rattr():
    return ''.join(rng.choice(ATTR_CHARS) for _ in range(rng.randint(0, 3)))


for i in range(1600):
    posix = rng.random() < 0.5
    r = rng.random()
    punct = False if r < 0.5 else True if r < 0.75 else rattr()
    infile = rng.choice([None, None, 'f.sh', 'd/f.sh'])
    ops = [new(rtext(rng.randint(0, 14)), posix=posix, punct=punct,
               infile=infile)]
    if rng.random() < 0.4:
        ops.append('int whitespace_split 1')
    if rng.random() < 0.25:
        name = rng.choice(['whitespace', 'quotes', 'escape', 'escapedquotes',
                           'commenters'])
        ops.append('set %s %s' % (name, x(rattr())))
    if rng.random() < 0.15:
        ops.append('addwc ' + x(rattr()))
    if rng.random() < 0.1:
        ops.append('int debug %d' % rng.randint(1, 3))
    for _ in range(rng.randint(1, 6)):
        r = rng.random()
        if r < 0.55:
            ops.append('get')
        elif r < 0.65:
            ops.append('read')
        elif r < 0.73:
            ops.append('pt ' + x(rtext(rng.randint(0, 2))))
        elif r < 0.81:
            ops.append('ps %s %s' % (x(rtext(rng.randint(0, 6))),
                                     x(rng.choice([None, 'p.sh']))))
        elif r < 0.9:
            ops.append('info')
        else:
            ops.append('el')
    ops.append('list')
    add(*ops)

for i in range(1200):
    s = rtext(rng.randint(0, 16))
    add('split %d %d %s' % (rng.random() < 0.5, rng.random() < 0.8, x(s)))
for i in range(300):
    add('quote ' + x(rtext(rng.randint(0, 6))))
for i in range(200):
    add('join ' + ' '.join(x(rtext(rng.randint(0, 4)))
                           for _ in range(rng.randint(1, 4))))


# ---- emit -------------------------------------------------------------

def lit(s, indent='    '):
    """A Pascal string expression for s (ASCII only here)."""
    assert all(32 <= ord(c) < 127 for c in s), s
    s = s.replace("'", "''")
    if not s:
        return "''"
    chunks = [s[i:i + 200] for i in range(0, len(s), 200)]
    return (" +\n" + indent).join("'%s'" % c for c in chunks)


results = [(c, run(c).encode('utf-8').hex()) for c in CASES]
n = len(results)
w = sys.stdout.write
w('{ shlex_goldens.inc - generated by src/shlex_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  ShlexScripts[i] is a script of operations on shlex.shlex;\n'
  '  ShlexExpected[i] is the hex of the UTF-8 transcript CPython\n'
  '  produced for it. See the generator for the format. }\n\n'
  % sys.version_info[:3])
w('const\n  ShlexCaseCount = %d;\n' % n)
w('  ShlexScripts: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in results))
w('\n  );\n')
w('  ShlexExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in results))
w('\n  );\n')
