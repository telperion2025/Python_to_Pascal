#!/usr/bin/env python3.12
"""Record what CPython 3.12's urllib.parse answers.

Writes units/fpc/UrlParser/urlparse_goldens.inc: lines of JSON, each a list
of a function, its arguments and the result, where {"error": text} stands
for an exception. test_UrlParser.pas calls the same functions.

Run: python3.12 src/urlparse_goldens.py
"""

import json
import os
import random
import sys
import unicodedata
import urllib.parse as up
import warnings

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'UrlParser', 'urlparse_goldens.inc')
CODECS = ['utf-8', 'latin-1', 'ascii', 'cp1252', 'utf-16-le', 'koi8-r',
          'shift_jis', 'UTF8']
ERRORS = ['strict', 'replace', 'ignore', 'backslashreplace']


def netloc(r):
    """the attributes of a result, each with its error"""
    out = []
    for name in ('username', 'password', 'hostname', 'port'):
        try:
            out.append(getattr(r, name))
        except ValueError as e:
            out.append({'error': str(e)})
    return out


def split(url, scheme, fragments):
    r = up.urlsplit(url, scheme, fragments)
    return [list(r), r.geturl(), netloc(r)]


def parse(url, scheme, fragments):
    r = up.urlparse(url, scheme, fragments)
    return [list(r), r.geturl()]


VIAS = {'quote': up.quote, 'quote_plus': up.quote_plus}


def urlencode(query, doseq, safe, encoding, errors, via):
    if isinstance(query, list):
        query = [tuple(x) if isinstance(x, list) else x for x in query]
    return up.urlencode(query, doseq, safe, encoding, errors, VIAS[via])


def parse_bytes(qs, keep, strict, limit, sep):
    """parse_qsl of bytes, which are written here as Latin-1"""
    pairs = up.parse_qsl(qs.encode('latin-1'), keep, strict,
                         max_num_fields=limit, separator=sep)
    return [[k.decode('latin-1'), v.decode('latin-1')] for k, v in pairs]


FUNCTIONS = {
    'split': split,
    'parse': parse,
    'join': up.urljoin,
    'defrag': lambda url: list(up.urldefrag(url)),
    'unsplit': lambda *a: up.urlunsplit(a),
    'unparse': lambda *a: up.urlunparse(a),
    'quote': up.quote,
    'quote_plus': up.quote_plus,
    'unquote': up.unquote,
    'unquote_plus': up.unquote_plus,
    'qsl': up.parse_qsl,
    'qs': lambda *a: list(up.parse_qs(*a).items()),
    'qsl_bytes': parse_bytes,
    'urlencode': urlencode,
    'to_bytes': up.to_bytes,
    'unwrap': up.unwrap,
    'splittype': up.splittype,
    'splithost': up.splithost,
    'splituser': up.splituser,
    'splitpasswd': up.splitpasswd,
    'splitport': up.splitport,
    'splitnport': up.splitnport,
    'splitquery': up.splitquery,
    'splittag': up.splittag,
    'splitattr': up.splitattr,
    'splitvalue': up.splitvalue,
}

SCHEMES = ['http', 'https', 'ftp', 'file', 'mailto', 'svn+ssh', 'sip', 'x',
           'HTTP', 'tel', 'itms-services', 'a.b-c+d', '1a', 'h_t', '']
HOSTS = ['', 'example.com', 'User:pa:ss@Host.org:80', 'u@h', '@h:', ':p@h',
         '[::1]:8080', '[::1]', '[fe80::1%Eth0]:1', '[1.2.3.4]', 'a[::1]',
         '[::1]x', '[v1.Fe]', '[v.a]', '[vz.a]', '[::1', '::1]', '[]',
         'h:65535', 'h:65536', 'h:-1', 'h:99999999999999999999', 'h:0x1',
         "h:'", 'h:\u0661', 'h: 80', 'a@b@c:1', 'b\xfccher.de', '\u2100x',
         '\uff0f.com', 'h\uff20i', '\u2048', '\u2a74', 'a\u0301.b', 'h\\x',
         '[::ffff:1.2.3.4]', '[::1%]', '[g::]', '%41.com', 'EXAMPLE.\xc4']
PATHS = ['', '/', '/a/b', 'a/b', '//x', '/a;p', '/a;p/b', '/a;p;q', ';x',
         '/a/../b', '/a/./b/', '..', '.', '../..', './g', 'g:h', '/a//b',
         '/a b', '/\xe9', '/%7Ea', '...', '/..', 'g;x=1/../y', '///', ':']
QUERIES = ['', '?', '?a=1', '?a=1&b=2;c', '??', '?a#', '?x=\xe9', '?/../']
FRAGMENTS = ['', '#', '#f', '#f#g', '#a?b', '#;']
WRAPS = ['', '', '', '', ' ', '\t', '\n', '\x00', '\x1f', '\xa0']


def urls(rng, n):
    out = []
    for _ in range(n):
        s = rng.choice(SCHEMES)
        url = (s + ':' if s else '') + rng.choice(
            ['//' + rng.choice(HOSTS), '']) + rng.choice(PATHS)
        url += rng.choice(QUERIES) + rng.choice(FRAGMENTS)
        if rng.random() < 0.15:
            i = rng.randrange(len(url) + 1)
            url = url[:i] + rng.choice('\t\r\n \x00#?/:;@[]%') + url[i:]
        out.append(rng.choice(WRAPS) + url + rng.choice(WRAPS))
    return out


def texts(rng, n):
    pieces = ['a', 'Z', '0', ' ', '+', '%', '%4', '%41', '%zz', '%C3%A9',
              '%c3', '%E2%82', '%FF', '%00', '\xe9', '\u20ac', '\U0001f600',
              '&', '=', ';', '/', '~', "'", '"', '\\', '\n', '%2B', '%26',
              '\u0436', '%F0%9F%98%80', '%80%81', '.', '-', '_', '\x7f']
    return [''.join(rng.choice(pieces) for _ in range(rng.randrange(9)))
            for _ in range(n)]


def cases():
    rng = random.Random(161)
    for u in urls(rng, 420):
        yield 'split', u, rng.choice(['', '', 'http', ' Ftp\n', 'x']), \
            rng.random() < 0.8
    for u in urls(rng, 180):
        yield 'parse', u, rng.choice(['', '', 'http', 'mailto']), \
            rng.random() < 0.8
    for a, b in zip(urls(rng, 420), urls(rng, 420)):
        if rng.random() < 0.6:
            b = rng.choice(PATHS) + rng.choice(QUERIES) + \
                rng.choice(FRAGMENTS)
        yield 'join', a, b, rng.random() < 0.8
    for u in urls(rng, 60):
        yield 'defrag', u
    for _ in range(120):
        parts = [rng.choice(SCHEMES), rng.choice(HOSTS), rng.choice(PATHS),
                 rng.choice(['', 'p', 'a;b']), rng.choice(['', 'q=1']),
                 rng.choice(['', 'f'])]
        yield ('unparse', *parts)
        yield ('unsplit', *parts[:3], *parts[4:])
    for t in texts(rng, 160):
        safe = rng.choice(['/', '', '~/+ ', '\xe9%', '&='])
        yield rng.choice(['quote', 'quote_plus']), t, safe
        yield (rng.choice(['quote', 'quote_plus']), t, safe,
               rng.choice(CODECS), rng.choice(ERRORS))
    for t in texts(rng, 200):
        yield rng.choice(['unquote', 'unquote_plus']), t
        yield (rng.choice(['unquote', 'unquote_plus']), t,
               rng.choice(CODECS), rng.choice(ERRORS))
    yield 'unquote', '%41', 'no-such-codec'
    yield 'unquote', 'abc', 'no-such-codec'
    yield 'unquote', '%FF', 'utf-8', 'no-such-handler'
    yield 'quote', 'a', '', 'no-such-codec'
    for t in texts(rng, 200) + ['a=1&a=2&b=3', 'a=1;b=2', '&&', '=', 'a==b']:
        limit = rng.choice([None, None, None, 0, 1, 2])
        sep = rng.choice(['&', '&', '&', ';', '&&', ''])
        flags = rng.random() < 0.5, rng.random() < 0.3
        yield (rng.choice(['qsl', 'qs']), t, *flags, rng.choice(CODECS),
               rng.choice(ERRORS), limit, sep)
        yield 'qsl_bytes', t.encode().decode('latin-1'), *flags, limit, sep
    values = ['a b', 'x&y', '\xe9\u20ac', '', 0, -12, 1.5, 1e100, True, None,
              [], [1, 'a b', None], ['\xe9'], {'k': 1, 'l': 2}, 10 ** 30,
              [[1, 2]], "it's"]
    for _ in range(160):
        pairs = [[rng.choice(values), rng.choice(values)]
                 for _ in range(rng.randrange(4))]
        query = pairs
        if rng.random() < 0.4:
            query = {str(k): v for k, v in pairs}
        yield ('urlencode', query, rng.random() < 0.6,
               rng.choice(['', '/', ' &']), rng.choice(CODECS),
               rng.choice(ERRORS), rng.choice(['quote', 'quote_plus']))
    for query in ('', 'ab', 5, None, ['ab'], [1]):
        yield 'urlencode', query, False, '', 'utf-8', 'strict', 'quote'
    for t in ['', '<URL:http://x/>', ' <http://x> ', '<URL: a >', 'URL:x',
              '\u2003x\xa0', '\x1cx\x85', '<x', '<', '<>', 'url:x']:
        yield 'unwrap', t
    for t in ['', 'http://x', '\xe9', "it's \u20ac", 'a\nb']:
        yield 'to_bytes', t
    legacy = urls(rng, 60) + ['h:80', 'h:', ':', 'h:a', 'h:8 0', 'h:-3',
                              'h: 7 ', 'h:1_0', 'h:+5', 'h:\u0663', 'a\n:5',
                              'h:' + '9' * 25, 'a;b=1;c', '=', 'a=b=c',
                              'A:b', '\xc4:x', 'u:p\nq@h']
    for t in legacy:
        for name in ('splittype', 'splithost', 'splituser', 'splitpasswd',
                     'splitport', 'splitquery', 'splittag', 'splitattr',
                     'splitvalue'):
            yield name, t
        default = rng.choice([-1, 80])
        # the unit cannot give such a large number
        if '9' * 25 not in t:
            yield 'splitnport', t, default


def forbidden():
    """the characters whose normal form holds one of / ? # @ :"""
    return [c for c in map(chr, range(128, 0x110000))
            if not 0xD800 <= ord(c) < 0xE000 and
            set('/?#@:') & set(unicodedata.normalize('NFKC', c))]


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    warnings.simplefilter('ignore')
    lines = []
    for name, *args in cases():
        try:
            result = FUNCTIONS[name](*args)
        except Exception as e:
            result = {'error': str(e)}
        lines.append(json.dumps([name, args, result], ensure_ascii=False))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/urlparse_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        chars = forbidden()
        f.write('  { the characters that a host may not hold }\n'
                '  cForbidden: array[0..%d] of Integer = (\n    %s);\n'
                % (len(chars) - 1, ',\n    '.join(
                    ', '.join('$%X' % ord(c) for c in chars[i:i + 8])
                    for i in range(0, len(chars), 8))))
        f.write('  cUrlCases: array[0..%d] of string = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases,', len(chars), 'forbidden characters')


if __name__ == '__main__':
    main()
