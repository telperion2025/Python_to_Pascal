"""Generate CPython 3.12 re goldens for units/fpc/Re.

Bytes patterns, pattern.scanner, re.Scanner, a function as the replacement,
and findall and finditer with pos and endpos. Each case is a kind, a
pattern, a subject, options and the answer of real CPython. Writes
units/fpc/Re/re_goldens.inc.

Run: python3.12 -I src/re_goldens.py
"""
import os
import random
import re

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Re', 're_goldens.inc')
RNG = random.Random(173)
CASES = []


def lit(b):
    """a Pascal expression for the bytes b, in lines below 80 characters"""
    if isinstance(b, str):
        b = b.encode('utf-8', 'surrogatepass')
    if not b:
        return "''"
    parts, cur = [], ''
    for c in b:
        if 32 <= c < 127 and c != 39:
            cur += chr(c)
            if len(cur) >= 60:
                parts.append("'" + cur + "'")
                cur = ''
        else:
            if cur:
                parts.append("'" + cur + "'")
                cur = ''
            parts.append('#%d' % c)
    if cur:
        parts.append("'" + cur + "'")
    lines, line = [], ''
    for p in parts:
        # two texts side by side would make a quote between them
        if len(line) + len(p) > 66 or line[-1:] == p[0] == "'":
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return ' +\n    '.join(lines)


def raw(x):
    """the bytes of a str or of bytes"""
    return x.encode('utf-8', 'surrogatepass') if isinstance(x, str) else x


def show(m):
    """all there is to know about a match"""
    if m is None:
        return b'None'
    out = [b'%d,%d,%d,%d,%d,%s' % (m.start(), m.end(), m.pos, m.endpos,
                                   m.lastindex or 0,
                                   (m.lastgroup or '').encode())]
    for i in range(m.re.groups + 1):
        g = m.group(i)
        out.append(b'-' if g is None else b'=' + raw(g))
    return b'|'.join(out)


def error(e):
    if isinstance(e, re.error):
        return ('error|%s|%s' % (e, e.pos)).encode()
    return ('%s|%s' % (type(e).__name__, e)).encode()


def add(kind, pattern, subject, options, fn):
    try:
        ans = fn()
    except (re.error, ValueError, IndexError) as e:
        ans = error(e)
    except RuntimeError as e:
        ans = ('RuntimeError|%s' % e).encode()
    CASES.append((kind, raw(pattern), raw(subject), options, raw(ans)))


def bytes_case(pattern, subject, flags=0):
    o = '%d' % flags
    add('bfinditer', pattern, subject, o, lambda: b';'.join(
        show(m) for m in re.compile(pattern, flags).finditer(subject)))
    add('bmatch', pattern, subject, o,
        lambda: show(re.compile(pattern, flags).match(subject)))
    add('bfullmatch', pattern, subject, o,
        lambda: show(re.compile(pattern, flags).fullmatch(subject)))
    add('bsplit', pattern, subject, o, lambda: b';'.join(
        b'-' if p is None else p
        for p in re.compile(pattern, flags).split(subject)))


def sub_case(pattern, repl, subject, count=0):
    kind = 'bsub' if isinstance(pattern, bytes) else 'sub'
    add(kind, pattern + (b'\0' if kind == 'bsub' else '\0') + repl, subject,
        '%d' % count, lambda: b'%d ' % re.subn(
            pattern, repl, subject, count)[1]
        + raw(re.sub(pattern, repl, subject, count)))


def func_case(pattern, subject, count=0):
    def repl(m):
        # the pattern is used again while the substitution runs
        inner = re.compile(pattern).findall(m.group())
        return '<%d:%d:%s:%d>' % (m.start(), m.end(), m.group()[::-1],
                                  len(inner))
    add('func', pattern, subject, '%d' % count, lambda: '%d %s' % (
        re.subn(pattern, repl, subject, count)[1],
        re.sub(pattern, repl, subject, count)))


def range_case(pattern, subject, pos, endpos):
    o = '%d,%d' % (pos, endpos)
    # -1 is "to the end" in Pascal
    args = (pos,) if endpos == -1 else (pos, endpos)
    add('range', pattern, subject, o, lambda: b';'.join(
        show(m) for m in re.compile(pattern).finditer(subject, *args)))
    add('rangeall', pattern, subject, o, lambda: ';'.join(
        x if isinstance(x, str) else '\x1f'.join(x)
        for x in re.compile(pattern).findall(subject, *args)))


def walk_case(pattern, subject, steps, pos=0, endpos=-1):
    def run():
        args = (pos,) if endpos == -1 else (pos, endpos)
        s = re.compile(pattern).scanner(subject, *args)
        return b';'.join(show(s.match() if c == 'm' else s.search())
                         for c in steps)
    add('walk', pattern, subject, '%s,%d,%d' % (steps, pos, endpos), run)


def scan_case(phrases, subject, flags=0):
    """a phrase begins with a for an action, t for a token, s for None and
    n for an action that returns None"""
    def run():
        def action(scanner, text):
            m = scanner.match
            return '%d:%s:%d' % (m.start(), text, m.lastindex)
        lexicon = []
        for p in phrases:
            kind = {'a': action, 't': 'T' + p[1:2], 's': None,
                    'n': lambda scanner, text: None}[p[0]]
            lexicon.append((p[1:], kind))
        found, rest = re.Scanner(lexicon, flags).scan(subject)
        return ';'.join(found) + '|' + rest
    add('scan', '\0'.join(phrases), subject, '%d' % flags, run)


def main():
    A, I, L, M, S, U, X = (re.A, re.I, re.L, re.M, re.S, re.U, re.X)
    subjects = [b'', b'abc', b'Hello, World 42\n', b'\xe9t\xe9 \xff_1',
                b'\x00\x01\x80 aA\xc3\xa9', b'a\nb\r\nc', b'\x1c\x1d \t\v x']
    patterns = [rb'\w+', rb'\W+', rb'\d*', rb'\s', rb'\S+', rb'\b', rb'\B',
                rb'[^a-z]', b'\xe9', rb'\xe9', rb'[\x80-\xff]+', b'[\xe0-\xef]',
                b'(?P<n>.)(x)?', rb'(?i)[a-c]+', b'(?i)\xe9', b'(?i)\xc9', b'.',
                rb'(?s).$', rb'(a)|(?P<b>b)', rb'^.', rb'(?m)^.', rb'\Z',
                rb'\377', rb'(.)\1', rb'(?i)(.)\1', rb'(?L)\w', rb'(?L:\w)\w',
                rb'(?a:\w)', rb'l+?', rb'(?<=l)o', b'']
    for p in patterns:
        for s in subjects:
            bytes_case(p, s)
    for f in (A, I, L, M, S, X, I | L, I | A, U, A | L, U | A):
        bytes_case(rb'(\w)(.)?', b'aB\xe9\n_', f)
    for p in [rb'\u0041', rb'\U00000041', rb'\N{DASH}', rb'[\u0041]', rb'[\N]',
              rb'\y', b'\\\xe9', b'(?P<\xe9>a)', b'(?P<a\xe9>a)', b'(?P=\xe9)',
              b'(?P<a>)(?(\xe9)b)', b'(?P<1a>x)', b'(?P<a b>x)', b'(?u)a',
              b'(?u:a)', b'(?L)(?a)x', b'(?La:x)', b'(?L-i:x)', b'(', b')',
              b'\xe9\xe9(', b'[\xe9', b'*', b'a\n\xe9(', b'(?P<x>a)(?P<x>b)',
              rb'\400', rb'(a)\2', b'(?\xe9)', b'(?P\xe9)', b'(?i\xe9)',
              b'(?(9)a)', b'(?P>', rb'\x1', rb'\7', rb'[z-a]', b'x{3,2}']:
        bytes_case(p, b'aAu0041U\x07')
    sub_case(b'(b)', b'<\\1\xe9\\g<1>\\x>', b'abc')
    sub_case(b'(b)', b'<\\1\xe9\\g<1>\\0\\101\\n>', b'abcb\xff')
    sub_case(b'\\xe9', b'\xff\xe9', b'\xe9a\xe9', 1)
    sub_case(b'(?P<n>b)', b'\\g<n>\\g<n>', b'abc')
    sub_case(b'(?P<n>b)', b'\\g<\xe9>', b'abc')
    sub_case(b'(?P<n>b)', b'\\g<m>', b'abc')
    sub_case(b'(b)', b'\\2', b'abc')
    sub_case(b'(b)', b'\\\xe9', b'abc')
    sub_case(b'', b'-', b'a\xe9')
    sub_case('(b)|(\u00e9)', '[\\1\\2]', 'ab\u00e9c')
    for p in ['\\w+', '', 'a|\u00e9', '(b)(c)?', '\\b', 'x*', '^.', '.$', 'q']:
        for s in ['', 'ab c\u00e9 bc', 'xxaxx', '\U0001f600a\nbc']:
            for c in (0, 1, 2):
                func_case(p, s, c)
    for p in ['\\w', '^a', '(a)(b)?', 'b$', '\\b', '(?<=a)b', 'a*', '']:
        for pos, end in [(0, -1), (1, -1), (2, 4), (3, 2), (-5, 3), (9, 20),
                         (1, 0), (5, 5)]:
            range_case(p, 'ab\u00e9ab', pos, end)
            walk_case(p, 'ab\u00e9ab', 'mmmmm', pos, end)
            walk_case(p, 'ab\u00e9ab', 'ssssss', pos, end)
    for _ in range(60):
        p = RNG.choice(['a', 'a*', 'b?', '\\w', '(a)|b', '', 'a|', '\\b\\w*'])
        s = ''.join(RNG.choice('ab \u00e9') for _ in range(RNG.randrange(7)))
        walk_case(p, s, ''.join(RNG.choice('ms') for _ in range(8)))
    words = ['a[a-zA-Z_]\\w*', 'a\\d+\\.\\d*', 'a\\d+', 't=|\\+|-|\\*|/',
             's\\s+']
    for s in ['sum = 3*foo + 312.50+bar', '', 'x ? y', '  ', 'caf\u00e9 1',
              '\u00e9', 'a1b2 3.x']:
        scan_case(words, s)
        scan_case(words, s, U)
        scan_case(words, s, A)
        scan_case(words, s, I)
    scan_case(['a(a)(b)?', 'a(c)', 't.'], 'abcax')
    scan_case(['a(a)(b)', 'a(c)'], 'abcax')
    # more groups in a phrase than there are phrases are left out: CPython
    # writes beyond its table of marks then
    scan_case(['a(a)\\1', 'aa', 'n '], 'aa a b')
    scan_case(['a(?P<x>a)', 'a(?P<x>b)'], 'ab')
    scan_case(['a', 'ab'], 'ab')
    scan_case(['ab|', 'aa'], 'bba')
    scan_case(['a('], 'a')
    scan_case(['a^a', 'ab'], 'aab')
    scan_case(['a.'], 'a\nb', S)
    scan_case(['a\\bx', 'ax', 's '], 'xx x')
    scan_case(['aA', 'nb', 't(?i:C)'], 'aBcA', I)

    with open(OUT, 'w', newline='\n') as f:
        f.write('{ re_goldens.inc - generated by src/re_goldens.py from '
                'CPython 3.12; do not\n  edit. A case is kind, pattern, '
                'subject, options, answer. }\n')
        n = 0
        for kind, pattern, subject, options, ans in CASES:
            if n % 200 == 0:
                if n:
                    f.write('end;\n\n')
                f.write('procedure RunReGoldens%d;\nbegin\n' % (n // 200))
            n += 1
            f.write('  Golden(%s,\n    %s,\n    %s,\n    %s,\n    %s);\n' % (
                lit(kind), lit(pattern), lit(subject), lit(options), lit(ans)))
        f.write('end;\n\nprocedure RunAllReGoldens;\nbegin\n')
        for i in range((n - 1) // 200 + 1):
            f.write('  RunReGoldens%d;\n' % i)
        f.write('end;\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
