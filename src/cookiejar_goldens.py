"""Record what CPython's http.cookiejar does, for the CookieJar unit.

    python3.12 src/cookiejar_goldens.py

Writes units/fpc/CookieJar/cookiejar_goldens.inc. Each case is a script of
lines, whose first letter says what to do, and the text that it gives. The
Pascal test runs the same scripts (see RunScript there). In the lines, \\n,
\\t, \\r and \\\\ are escapes. The time is held at 1700000000.5.
"""

import email.message
import os
import random
import sys
import tempfile
import time
import urllib.request
import warnings
import zlib
from http import cookiejar

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'CookieJar', 'cookiejar_goldens.inc')
NOW = 1700000000.5
FUNCS = {'d': cookiejar.is_HDN, 'e': cookiejar.escape_path,
         'r': cookiejar.reach, 'o': cookiejar.offset_from_tz_string,
         'h': cookiejar.http2time, 'i': cookiejar.iso2time}
FLAGS = ['netscape', 'rfc2965', 'hide_cookie2', 'strict_domain',
         'strict_rfc2965_unverifiable', 'strict_ns_unverifiable',
         'strict_ns_set_initial_dollar', 'strict_ns_set_path']


def esc(s):
    return (s.replace('\\', '\\\\').replace('\n', '\\n').replace('\t', '\\t')
            .replace('\r', '\\r'))


def unesc(s):
    out, i = '', 0
    while i < len(s):
        if s[i] == '\\':
            i += 1
            out += {'n': '\n', 't': '\t', 'r': '\r'}.get(s[i], s[i])
        else:
            out += s[i]
        i += 1
    return out


def whole(v):
    """http2time gives a float for a date in the strict form"""
    return int(v) if isinstance(v, float) else v


def lists(value):
    return ' / '.join('; '.join('%s=%r' % (k, whole(v)) for k, v in pairs)
                      for pairs in value)


def load(jar, path, how, text, flags):
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)
    try:
        getattr(jar, how)(path, *flags)
        return 'ok'
    except Exception as e:
        return '%s: %s' % (type(e).__name__,
                           str(e).replace(repr(path), 'FILE'))


def run(script, folder):
    policy = cookiejar.DefaultCookiePolicy()
    jar = cookiejar.CookieJar(policy)
    path = os.path.join(folder, 'jar.txt')
    out = []
    for line in script.split('\n'):
        op, args = line[0], [unesc(a) for a in line[1:].split('|')]
        try:
            if op in FUNCS:
                res = str(whole(FUNCS[op](args[0])))
            elif op == 'z':
                res = cookiejar.time2isoz(float(args[0]))
            elif op == 'n':
                res = cookiejar.time2netscape(float(args[0]))
            elif op == 'm':
                res = str(cookiejar.domain_match(*args))
            elif op == 'u':
                res = str(cookiejar.user_domain_match(*args))
            elif op == 's':
                res = lists(cookiejar.split_header_words(args))
            elif op == 'j':
                res = cookiejar.join_header_words(
                    cookiejar.split_header_words(args))
            elif op == 'p':
                res = lists(cookiejar.parse_ns_headers(args))
            elif op == 'J':
                jar = getattr(cookiejar, args[0])(policy=policy)
                continue
            elif op == 'P':
                setattr(policy, args[0], bool(int(args[1])))
                continue
            elif op == 'D':
                policy.strict_ns_domain = int(args[0])
                continue
            elif op == 'N':
                policy.rfc2109_as_netscape = [None, False, True][
                    int(args[0])]
                continue
            elif op == 'B':
                policy.set_blocked_domains(args)
                continue
            elif op == 'A':
                policy.set_allowed_domains(args)
                continue
            elif op in 'SG':
                # url | origin host | unverifiable [| header name | value ...]
                req = urllib.request.Request(
                    args[0], origin_req_host=args[1] or None,
                    unverifiable=args[2] == '1')
                if op == 'S':
                    msg = email.message.Message()
                    for k, v in zip(args[3::2], args[4::2]):
                        msg[k] = v

                    class Response:
                        def info(self):
                            return msg
                    jar.extract_cookies(Response(), req)
                    res = str(jar)
                else:
                    jar.add_cookie_header(req)
                    res = ' # '.join(
                        '%s: %s' % kv
                        for kv in req.unredirected_hdrs.items())
            elif op == 'R':
                for c in jar:
                    # the unit has Booleans here, and no None for a path
                    c.secure, c.discard = bool(c.secure), bool(c.discard)
                res = repr(jar)
            elif op == 'C':
                jar.clear(*[a for a in args if a != '-'])
                res = str(len(jar))
            elif op == 'X':
                jar.clear_session_cookies()
                res = str(len(jar))
            elif op == 'L':
                res = load(jar, path, 'revert' if args[0] == '1' else 'load',
                           args[3], [a == '1' for a in args[1:3]])
            elif op == 'W':
                jar.save(path, *[a == '1' for a in args])
                with open(path, encoding='utf-8') as f:
                    res = f.read()
            else:
                raise SystemExit('bad op ' + line)
        except (ValueError, KeyError, OverflowError) as e:
            res = '%s: %s' % (type(e).__name__, e)
        out.append(esc(res))
    return '\n'.join(out)


HOSTS = ['www.acme.com', 'acme.com', 'a.b.acme.com', 'www.example.co.uk',
         'localhost', 'intranet', '127.0.0.1', '10.0.0.11', 'www.acme.com:80',
         'www.acme.com:8080', 'WWW.Acme.Com', 'acme.com:bad', 'acme.com:',
         'm\u00fcnchen.de', 'user@www.acme.com']
DOMAINS = ['acme.com', '.acme.com', 'www.acme.com', '.www.acme.com', '.com',
           'com', '.co.uk', '.example.co.uk', 'local', '.local',
           'intranet.local', '127.0.0.1', '.0.0.1', '.ACME.com', 'other.com',
           '', '.', '10.0.0.11', '.10.0.0.11']
PATHS = ['/', '/a', '/a/', '/a/b', '/a/b/c.html', '/ab', '', 'x', '/a%2fb',
         '/caf\u00e9/x', '/a b;p', '/?q=/x/y', '/a?x', '/%zz/%c3%a9']
NAMES = ['a', 'b', 'sid', '$Path', 'foo bar', 'x-y', 'N\u00e4me', 'version']
VALUES = ['1', 'x y', '"quoted"', '', 'a=b', 'b\\c', '"a\\"b"', 'z,z', '\u20ac',
          '{"k":1}', "it's", '\ttab']
DATES = ['Wed, 09 Feb 2094 22:23:32 GMT', 'Tuesday, 08-Feb-94 14:15:29 GMT',
         'Tue, 14 Nov 2023 22:13:20 GMT', 'Tue, 14 Nov 2023 22:13:21 GMT',
         'Thu, 01-Jan-1970 00:00:00 GMT', 'Fri, 31-Dec-9999 23:59:59 GMT',
         'x', '', '09 Feb 2030', '2030-01-01', '"01 Mar 2040 10:00:00 GMT"',
         '01 Jan 2050 10:11 -0800', '1 1 30 1:02:03 PST']


def ns_header(rng):
    parts = [rng.choice(NAMES + ['']) + rng.choice(['=', '=', '=', ' = ', ''])
             + rng.choice(VALUES)]
    for _ in range(rng.choice([0, 1, 1, 2, 3, 4])):
        k = rng.choice(['expires', 'domain', 'path', 'secure', 'version',
                        'port', 'max-age', 'HttpOnly', 'SameSite', 'discard',
                        'comment', 'commenturl', 'domain', 'path', 'Expires',
                        'MAX-AGE', 'Domain', ''])
        v = {'expires': DATES, 'domain': DOMAINS, 'path': PATHS,
             'version': ['0', '1', '"1"', 'x', '', '2', '-1', '1_0',
                         '9223372036854775807'],
             'port': ['80', '"80,8080"', '80, 8080', 'x', '', '8080'],
             'max-age': ['0', '1', '3600', '-5', 'x', '"60"', ' 7 ', '+1_0'],
             }.get(k.lower(), ['Lax', '', 'x', 'http://x/y;z', '\u00fc'])
        parts.append(rng.choice(['', ' ']) + k +
                     ('=' + rng.choice(v) if rng.random() < 0.85 else ''))
    return ';'.join(parts)


def rfc_header(rng):
    cookies = []
    for _ in range(rng.choice([1, 1, 2])):
        parts = [rng.choice(['a', 'b', 'sid', '$Path']) + '=' +
                 rng.choice(['1', '"x y"', '"a\\"b\\\\"', '""', 'z'])]
        if rng.random() < 0.9:
            parts.append('Version=' + rng.choice(['1', '"1"', '1', '0', 'x']))
        for _ in range(rng.choice([0, 1, 2, 3])):
            parts.append(rng.choice([
                'Path="%s"' % rng.choice(PATHS[:6]),
                'Domain="%s"' % rng.choice(DOMAINS[:14]),
                'Port="%s"' % rng.choice(['80', '80,8080', '8080', '7 , 80',
                                          'x']),
                'Port', 'Discard', 'Secure', 'Max-Age=%s' % rng.choice(
                    ['0', '60', 'x', '"9"']), 'Comment="why, not"',
                'CommentURL="http://x/"', 'Expires', 'Extra=1', 'Flag',
                'Domain']))
        cookies.append('; '.join(parts))
    return ', '.join(cookies)


def url(rng):
    return (rng.choice(['http://', 'http://', 'https://', 'ws://']) +
            rng.choice(HOSTS[:6] * 3 + HOSTS) + rng.choice(PATHS[:7] * 2 +
                                                           PATHS))


def request(rng):
    return [url(rng), rng.choice(['', '', 'acme.com', 'www.acme.com',
                                  'other.org', 'localhost']),
            rng.choice('0001')]


def line(op, *args):
    for a in args:
        assert '|' not in a, a
    return op + '|'.join(esc(a) for a in args)


def session(rng):
    out = []
    for flag in FLAGS:
        if rng.random() < 0.25:
            out.append(line('P', flag, rng.choice('0111')
                            if flag != 'netscape' else rng.choice('0011')))
    if rng.random() < 0.35:
        out.append(line('P', 'rfc2965', '1'))
    if rng.random() < 0.2:
        out.append(line('D', str(rng.randrange(8))))
    if rng.random() < 0.2:
        out.append(line('N', str(rng.randrange(3))))
    if rng.random() < 0.1:
        out.append(line('B', *rng.sample(DOMAINS[:14], 2)))
    if rng.random() < 0.1:
        out.append(line('A', *rng.sample(DOMAINS[:14], 4)))
    kind = rng.choice(['CookieJar', 'LWPCookieJar', 'MozillaCookieJar'])
    if kind != 'CookieJar':
        out.append(line('J', kind))
    host = request(rng)
    for _ in range(rng.randint(2, 6)):
        req = host if rng.random() < 0.6 else request(rng)
        headers = []
        for _ in range(rng.choice([1, 1, 2, 3])):
            if rng.random() < 0.3:
                headers += ['Set-Cookie2', rfc_header(rng)]
            else:
                headers += ['Set-Cookie', ns_header(rng)]
        if any('|' in h for h in headers):
            continue
        out.append(line('S', *req, *headers))
        out.append(line('G', *(host if rng.random() < 0.6 else request(rng))))
    out.append('R')
    if kind != 'CookieJar':
        out.append(line('W', rng.choice('01'), rng.choice('01')))
        out.append(line('W', '1', '1'))
    if rng.random() < 0.3:
        out.append('X')
        out.append('R')
    return '\n'.join(out)


LWP_LINES = [
    'Set-Cookie3: a=1; path="/"; domain="www.acme.com"; path_spec; '
    'expires="2094-02-09 22:23:32Z"; version=0',
    'Set-Cookie3: b="x y"; path="/a"; domain=".acme.com"; domain_dot; '
    'port="80,81"; port_spec; secure; discard; HttpOnly=None; version=1',
    'Set-Cookie3: old=1; path=/; domain=x.org; '
    'expires="1994-02-09 22:23:32Z"; version=0',
    'Set-Cookie3: noversion; path=/; domain=x.org; Rest="q\\"q"',
    'Set-Cookie3: c=2; domain=x.org; path=/; port_spec; version=0',
    'Set-Cookie3: c=2; path=/; version=0',
    'Set-Cookie3: c=2; path=/; domain=x.org; version=abc',
    'Set-Cookie3: c=2; path=/; domain=x.org; comment="hi there"; '
    'commenturl="http://c/"; expires; version=1; secure=no',
    'Set-Cookie3: d=1; path=/; domain=x.org; expires=junk; version=0, '
    'e=2; path=/; domain=y.org; version=0; discard=""',
    '# comment', '', 'Set-Cookie: a=1']
MOZ_LINES = [
    'www.acme.com\tFALSE\t/\tFALSE\t3916923812\ta\t1',
    '.acme.com\tTRUE\t/x\tTRUE\t\tsession\t"v"',
    '#HttpOnly_.acme.com\tTRUE\t/\tTRUE\t3916923812.9\thidden\tz',
    'x.org\tFALSE\t/\tFALSE\t100\told\t1',
    'x.org\tFALSE\t/\tFALSE\t1e10\t\tvalueonly',
    'x.org\tFALSE\t/\tFALSE\t9999999999\tempty\t',
    'x.org\tTRUE\t/\tFALSE\t9999999999\tbaddot\t1',
    'x.org\tFALSE\t/\tFALSE\t99999',
    'x.org\tFALSE\t/\tFALSE\tnan\ta\tb',
    'x.org\tFALSE\t/\tFALSE\tsoon\ta\tb',
    'x.org\tFALSE\t/\tFALSE\t1\ta\tb\tc',
    '# comment', '$ comment', '   ', '']


def loading(rng):
    out = []
    kind = rng.choice(['LWPCookieJar', 'MozillaCookieJar'])
    lwp = kind == 'LWPCookieJar'
    out.append(line('J', kind))
    good, bad = (LWP_LINES, []) if lwp else (MOZ_LINES, [])
    for _ in range(rng.randint(1, 3)):
        magic = rng.choice(['#LWP-Cookies-2.0', '#LWP-Cookies-1.0 x'] * 3 +
                           ['#LWP-Cookies-x', ''] if lwp else
                           ['# Netscape HTTP Cookie File',
                            '# HTTP Cookie File'] * 2 +
                           ['# Netscape', '# Netscape HTTP Cookie File x'])
        n = rng.randint(1, 4)
        if rng.random() < 0.6:
            pool = good[:4] + good[7:12] if lwp else good[:6] + good[11:]
        else:
            pool = good
        text = rng.choice(['\n', '\n', '\n', '\r\n']).join(
            [magic] + [rng.choice(pool) for _ in range(n)] +
            ([''] if rng.random() < 0.7 else []))
        out.append(line('L', rng.choice('001'), rng.choice('011'),
                        rng.choice('011'), text))
        out.append('R')
    out.append(line('W', '1', '1'))
    out.append(line('G', 'http://www.acme.com/x', '', '0'))
    return '\n'.join(out)


def scripts():
    rng = random.Random(20261225)
    yield '\n'.join(
        line(op, str(t)) for op in 'zn' for t in
        [0, -1, 785666977, NOW, 1e9 + 0.9999999, 951782400, 253402300799,
         253402300800, -62135596800, -62135596801, 4102444800.5, -0.25])
    yield '\n'.join(line('o', t) for t in [
        'GMT', 'UTC', 'UT', 'Z', 'z', '-0800', '+01:30', '1', '0530', 'EST',
        '', '+1:2', '12345'])
    yield '\n'.join(line('d', h) for h in HOSTS + DOMAINS)
    yield '\n'.join(line('r', h) for h in HOSTS + DOMAINS + ['acme.local'])
    yield '\n'.join(line('e', p) for p in PATHS + ['a~b"c|'.replace('|', ''),
                                                   '%aF%', "'()*!"])
    for op in 'mu':
        yield '\n'.join(line(op, a, b) for a in HOSTS[:9] + DOMAINS[:4]
                        for b in DOMAINS)
    days = ['1', '09', '31', '32', '0', '00']
    texts = list(DATES) + [
        'Wed, 09 Feb 1994 22:23:32 GMT', '09 Feb 1994 22:23:32 GMT',
        'Wed, 09 Xxx 1994 22:23:32 GMT', 'Mon, 09 Feb 1994 25:23:32 GMT',
        '08-Feb-94 14:15:29 GMT', 'Sunday 3-mar-73 1:2', '03/Feb/1994',
        '3-3-3000 24:00:00', '1 Jan 1969', '1 Jan 10000', '1 Jan 999',
        '1 Jan 1000', '1 Jan 73', '1 Jan 74', '1 Jan 23', '1 Jan 0',
        '1 Feb 2020 10:20:61', '1 Feb 2020 10:20:62', '1 Feb 2020 10:20 PM',
        '1 Feb 2020 10:20 UTC (EST)', '1 Feb 2020 10:20:30 utc',
        '1 Feb 2020:10:20:30 +0100', '1 Feb 2020 (GMT)', ' 1 Feb 2020 ',
        '\u00a01 Feb 2020', '1 F\u00e9b 2020', '1 13 2020', '1 00012 2020',
        '1 Feb 2020 Z extra', '31 Feb 2023']
    for _ in range(150):
        texts.append(
            rng.choice(['', 'Mon, ', 'Tuesday ', 'wed']) + rng.choice(days) +
            rng.choice(['-', ' ', '/', '  ']) +
            rng.choice(['Jan', 'feb', 'MAR', '4', '12', '13', 'Foo']) +
            rng.choice(['-', ' ', '/']) +
            rng.choice(['1994', '94', '30', '2030', '199', '1969']) +
            rng.choice(['', ' 1:02', ':01:02:03', ' 23:59:60', ' 24:00']) +
            rng.choice(['', ' GMT', ' -0800', ' +1', ' EST', ' (X)', ' 0100',
                        ' am']))
    yield '\n'.join(line('h', t) for t in texts)
    texts = ['1994-02-03 14:15:29 -0100', '1994-02-03 14:15:29',
             '1994-02-03', '1994-02-03T14:15:29', '19940203T141529Z',
             '19940203', '1994-02-03 14:15:29.5', '1994/2/3', '1994-13-01',
             '1994-02-03 14:15:29.', '1994-02-03 14:15 Z', ' 1994-02-03z',
             '94-02-03', '1994-02-03 14', '1994-02-03 14:15:29 +01:30',
             '1994-02-03t14:15:29 +0130', '0999-01-01', '0094-01-01']
    for _ in range(80):
        texts.append(
            rng.choice(['1994', '2030', '1969', '0050']) +
            rng.choice(['-', '', '/']) + rng.choice(['01', '2', '12', '13']) +
            rng.choice(['-', '', '/']) + rng.choice(['01', '3', '31', '32']) +
            rng.choice(['', ' 14:15', 'T1415', '-01:02:03', ' 24:00:00',
                        ' 1:2']) +
            rng.choice(['', 'Z', ' z', ' -08:00', '+1', ' EST']))
    yield '\n'.join(line('i', t) for t in texts)
    texts = [['foo="bar"; port="80,81"; discard, bar=baz'],
             ['text/html; charset="iso-8859-1"'],
             ['Basic realm="\\"foo\\\\bar\\""'], ['foo'], ['foo=bar'],
             ['   foo   '], ['   foo=   '], ['   foo='], ['   foo=   ; '],
             ['   foo=   ; bar= baz '], ['foo=bar bar=baz'],
             ['foo= bar=baz'], ['foo=bar;bar=baz'], ['foo bar baz'],
             ['a, b, c'], ['foo; bar=baz, spam=, foo="\\,\\;\\"", bar= '],
             ['foo="bar', '"', ';;,,==', ''], ['\u00fc=\u00e4; x="\u20ac"'],
             ['a="b" c'], [',a'], ['a\u00a0b=c']]
    for _ in range(80):
        texts.append([''.join(rng.choice(
            ['a', 'b1', '=', '=', ';', ',', ' ', '"', '\\', '"q r"', '\u00e9',
             '\t']) for _ in range(rng.randint(1, 12)))
            for _ in range(rng.choice([1, 1, 2]))])
    for op in 'sj':
        yield '\n'.join(line(op, *t) for t in texts)
    yield '\n'.join(line('p', ns_header(rng)) for _ in range(150))
    yield '\n'.join([
        line('S', 'http://www.acme.com/', '', '0', 'Set-Cookie', 'a=1',
             'Set-Cookie', 'b=2; domain=.acme.com', 'Set-Cookie',
             'c=3; path=/x', 'Set-Cookie', 'd=4'),
        line('C', '.acme.com', '/', 'z'), line('C', '.acme.com', '/q'),
        line('C', 'none'), line('C', 'www.acme.com', '/', 'a'),
        line('S', 'http://www.acme.com/', '', '0', 'Set-Cookie', 'a=5'),
        line('C', 'www.acme.com', '/x'), line('C', '.acme.com'), 'R',
        line('C', '-'), 'R'])
    for _ in range(500):
        yield session(rng)
    for _ in range(160):
        yield loading(rng)


def pascal(s):
    """a Pascal expression for the UTF-8 bytes of s"""
    data, parts, i = s.encode('utf-8'), [], 0
    while i < len(data):
        text = ''
        while i < len(data) and len(text) < 60:
            c = data[i]
            if 32 <= c < 127:
                j = i
                while (j < len(data) and 32 <= data[j] < 127 and
                       j - i < 60 - len(text)):
                    j += 1
                text += "'%s'" % data[i:j].decode().replace("'", "''")
                i = j
            else:
                text += '#%d' % c
                i += 1
        parts.append(text)
    return ' +\n      '.join(parts) or "''"


def note(fmt, args):
    """a line of the debug output, without headers that str() encodes"""
    if fmt.startswith('extract_cookies') and not all(
            v.isascii() for v in args[0].values()):
        return 'extract_cookies'
    return fmt % args if args else fmt


def main():
    time.time = lambda: NOW
    warnings.simplefilter('ignore')
    os.environ['TZ'] = 'UTC'
    cases, debug = [], []
    with tempfile.TemporaryDirectory() as folder:
        for script in scripts():
            lines = []
            cookiejar._debug = lambda fmt, *a: lines.append(note(fmt, a))
            res = run(script, folder)
            text = '\n'.join(lines).encode('utf-8', 'surrogateescape')
            debug.append(zlib.crc32(text))
            if '-v' in sys.argv:
                print(len(debug) - 1, text.decode())
            cases.append((script, res))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/cookiejar_goldens.py from CPython %s '
                'http.cookiejar.\n  Do not edit. }\n\n' %
                sys.version.split()[0])
        f.write('const\n  JAR_GOLDENS: array[0..%d, 0..1] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    (%s,\n     %s)' % (pascal(a), pascal(b))
                           for a, b in cases))
        f.write(');\n')
        f.write('  { CRC-32 of the lines of http.cookiejar.debug of each case; '
                '-v shows them }\n'
                '  JAR_DEBUG: array[0..%d] of LongWord = (\n' %
                (len(debug) - 1))
        f.write(',\n'.join('    ' + ', '.join('$%08X' % c
                                             for c in debug[i:i + 6])
                           for i in range(0, len(debug), 6)))
        f.write(');\n')
    print(len(cases), 'cases', sum(a.count('\n') + 1 for a, _ in cases),
          'lines')


if __name__ == '__main__':
    main()
