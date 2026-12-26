"""Generate CPython 3.12 json goldens for units/fpc/Json.

Each case is a kind, a text, options and the answer of real CPython: texts
that are read (json.loads, JSONDecoder with its hooks, raw_decode, bytes in
all encodings) and values that are written (JSONEncoder, iterencode). The
errors are given with message, position, line and column. Writes
units/fpc/Json/json_goldens.inc.

Run: python3.12 -I src/json_goldens.py
"""
import json
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Json', 'json_goldens.inc')

RNG = random.Random(312)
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


def answer(fn):
    try:
        return fn()
    except json.JSONDecodeError as e:
        return 'JSONDecodeError|%s|%d|%d|%d|%s' % (
            e, e.pos, e.lineno, e.colno, e.msg)
    except UnicodeDecodeError as e:
        return 'UnicodeDecodeError|%s' % e
    except (ValueError, TypeError) as e:
        return '%s|%s' % (type(e).__name__, e)


def add(kind, text, options, fn):
    CASES.append((kind, text, options, answer(fn)))


def constant(text):
    if text == 'NaN':
        raise ValueError('no ' + text)
    return 'c:' + text


HOOKS = {
    'o': ('object_hook', lambda d: {'n': len(d), 'was': d}),
    'p': ('object_pairs_hook', lambda p: [list(x) for x in p]),
    'f': ('parse_float', lambda t: 'f:' + t),
    'i': ('parse_int', lambda t: 'i:' + t),
    'c': ('parse_constant', constant),
}


def decoder(options):
    kw = {HOOKS[o][0]: HOOKS[o][1] for o in options if o in HOOKS}
    if 'l' in options:
        kw['strict'] = False
    return json.JSONDecoder(**kw)


def decode(text, options=''):
    if options:
        add('decode', text, options,
            lambda: json.dumps(decoder(options).decode(text)))
    else:
        add('loads', text, '', lambda: json.dumps(json.loads(text)))


def raw(text, idx):
    def run():
        # the place is counted in bytes in Pascal
        value, end = json.JSONDecoder().raw_decode(text, idx)
        return '%d %s' % (len(text[:end].encode()), json.dumps(value))
    at = len(text[:idx].encode()) + max(0, idx - len(text)) \
        if idx >= 0 else idx
    add('raw', text, str(at), run)


def load_bytes(data):
    add('bytes', data, '', lambda: json.dumps(json.loads(data)))


def encoder(options):
    """options: a ascii off, n nan off, s sort, then indent and separators
    after a |"""
    flags, indent, seps = options.split('|')
    kw = {}
    if 'a' in flags:
        kw['ensure_ascii'] = False
    if 'n' in flags:
        kw['allow_nan'] = False
    if 's' in flags:
        kw['sort_keys'] = True
    if indent:
        kw['indent'] = int(indent[1:]) if indent[0] == '#' else indent
        if indent == '""':
            kw['indent'] = ''
    if seps:
        kw['separators'] = tuple(seps.split('/'))
    return json.JSONEncoder(**kw)


def encode(text, options):
    add('encode', text, options,
        lambda: encoder(options).encode(json.loads(text)))
    add('chunks', text, options,
        lambda: '\1'.join(encoder(options).iterencode(json.loads(text))))


BAD = ['', ' ', '[', '{', '[1', '[1,', '[1,]', '[1 , ]', '[,1]', '{"a"',
       '{"a":', '{"a":1', '{"a":1,', '{"a":1,}', '{"a":1 , }', '{"a" 1}',
       '{a:1}', '{"a":1 "b":2}', "{'a':1}", '{1:2}', '[1 2]', '"', '"abc',
       '"a\tb"', '"\n"', '"\\', '"\\x"', '"\\u"', '"\\u12"', '"\\u12G4"',
       '"ab\\u00', '"\\ud800\\u"', '"\\ud800\\u12"', '"\\ud800\\uZZZZ"',
       '"\\ud800\\u0041"', '"\\ud800\\ud83d\\ude00"', '"\\ud83d\\ude00"',
       '"\\udc00"', '"\\ud800"', 'nul', 'tru', 'fals', 'nan', 'NaNN', 'Na',
       'Infinity', '-Infinity', '-Infinit', 'Infinit', 'NaN', '+1', '-', '--1',
       '01', '-01', '1.', '1.e5', '.5', '1e', '1e+', '1E5', '1e-5', '0', '-0',
       '-0.0', '0.0', '1 2', '1\n2', '[1]\n\n  x', '{"a":1}\r\n\t}',
       '"\u00e9" x', '["\u00e9\u20ac\U0001f600", x]',
       '{"\u00e9":1,\n "\u20ac" 2}', '\ufeff1', '\u00a01', 'null', 'true',
       'false', ' \t\r\n1\t', '[ ]', '{ }', '[[[]]]', '[{}, {}]',
       '{"a":1,"b":2,"a":3}', '{"a":1,"a":2,"a":3,"c":4,"b":5,"c":6}',
       '{"":0,"":1}', '9223372036854775807', '9223372036854775808',
       '-9223372036854775808', '-9223372036854775809', '1' + '0' * 40,
       '-1' + '0' * 40, '1' * 400, '1.5e400', '-1.5e400', '1e-400',
       '[18446744073709551616, 1.8446744073709552e19]', '[1.0, 1, 1e0]',
       '9' * 4300, '9' * 4301, '-' + '9' * 4300, '-' + '9' * 4301,
       '"\x7f"', '"\\/\\b\\f\\n\\r\\t\\"\\\\"']

GOOD = ['{"a": [1, 2.5, {"b": null}], "c": "x\\u00e9y", "d": {}, "e": []}',
        '[]', '{}', '[[], {}]', '[[1], [2, [3]]]', '"text"', '1', '1.0',
        'null', 'true', '[true, false, null]', '{"z": 1, "a": 2, "m": 3}',
        '{"b": {"d": 1, "c": 2}, "a": [{"y": 1, "x": 2}]}',
        '{"\u00e9": 1, "e": 2, "\u20ac": 3, "\U0001f600": 4, "Z": 5}',
        '[NaN]', '{"a": Infinity}', '-Infinity',
        '[123456789012345678901234567890, -1e300]',
        '["\\u0000\\u001f\\u007f\\u0080", "\\"\\\\/"]',
        '{"k": ["a", ["b"], "c"], "l": [{}, [], {"m": []}]}']


def fuzz_text():
    """a value that may be broken"""
    def value(depth):
        k = RNG.randrange(11 if depth else 7)
        ws = RNG.choice(['', '', '', ' ', '\n', '\t '])
        if k < 2:
            s = RNG.choice(['0', '12', '-3', '1.25', '1e3', '12E-2', '-0.0'])
        elif k == 2:
            s = RNG.choice(['null', 'true', 'false', 'NaN', '-Infinity'])
        elif k < 7:
            s = '"' + ''.join(RNG.choice(
                ['a', 'b', '\u00e9', '\u20ac', '\\n', '\\u00e9', '\\ud83d',
                 '\\ude00', '\U0001f600', '\\"', '/'])
                for _ in range(RNG.randrange(4))) + '"'
        elif k < 9:
            s = '[' + ','.join(value(depth - 1)
                               for _ in range(RNG.randrange(4))) + ']'
        else:
            s = '{' + ','.join('%s"%s":%s' % (
                RNG.choice(['', ' ']), RNG.choice('abcd'), value(depth - 1))
                for _ in range(RNG.randrange(5))) + '}'
        return ws + s + RNG.choice(['', '', ' '])
    s = value(3)
    if RNG.random() < 0.6 and s:
        i = RNG.randrange(len(s))
        s = s[:i] + RNG.choice(['', ',', ']', '}', '"', ':', '\\', '\n', 'x',
                                '\u00e9']) + s[i + RNG.randrange(2):]
    return s


def main():
    for t in BAD:
        decode(t)
        for o in ('o', 'p', 'fi', 'c', 'l', 'opfic'):
            if len(t) < 400:
                decode(t, o)
    for t in GOOD:
        for o in ('', 'o', 'p', 'fi', 'c', 'opfic'):
            decode(t, o)
    for _ in range(500):
        t = fuzz_text()
        decode(t, RNG.choice(['', '', 'o', 'p', 'l', 'fic', 'op']))
    for t in ['1 2', ' 1', '[1] tail', '\u00e9[2]\u20ac', '"\u00e9"x', '{}{}',
              '', 'nullnull', '12.5.6']:
        for i in range(-1, len(t) + 3):
            raw(t, i)
    texts = ['[1, "\u00e9\u20ac\U0001f600"]', '1', '12', '123', '1234', '"\u00e9"',
             '{"a": 1}', '', 'x', '\u20ac']
    encs = ['utf-8', 'utf-8-sig', 'utf-16', 'utf-16-le', 'utf-16-be', 'utf-32',
            'utf-32-le', 'utf-32-be']
    for t in texts:
        for e in encs:
            load_bytes(t.encode(e))
    load_bytes(b'\xfe\xff' + '[1, "\u00e9"]'.encode('utf-16-be'))
    load_bytes(b'\0\0\xfe\xff' + '[1, "\u00e9"]'.encode('utf-32-be'))
    for t in ['"\ud800"', '"\udc00a"', '"\udc00\ud800"', '"\ud800\ud83d\ude00"']:
        for e in encs:
            load_bytes(t.encode(e, 'surrogatepass'))
    for b in [b'\xff', b'"\x80"', b'"\xc3"', b'"\xc3', b'"\xe2\x82"',
              b'"\xe2\x82', b'"\xe2', b'"\xf0\x9f\x98"', b'"\xf0\x9f\x98',
              b'"\xf0\x9f', b'"\xf0', b'"\xe0\x80\x80"', b'"\xf0\x80\x80\x80"',
              b'"\xf4\x90\x80\x80"', b'"\xf5"', b'"\xc0\x80"', b'"\xed\xa0"',
              b'"\xed\xa0', b'"\xed\xa0\x80', b'"\xed', b'\xef\xbb\xbf',
              b'\xef\xbb\xbf"\xff"', b'\xef\xbb\xbf"\xe2\x82"', b'\xff\xfe',
              b'\xff\xfe\0\0', b'\0', b'\0\0', b'\0\0\0', b'\0\0\0\0']:
        load_bytes(b)
    for t in ['"\ud800"', '"ab"', '["\U0001f600"]']:
        for e in encs[2:]:
            b = t.encode(e, 'surrogatepass')
            for cut in range(1, 5):
                load_bytes(b[:-cut])
    load_bytes(b'"\0\0\0' + b'\0\0\x11\0' + b'"\0\0\0')
    load_bytes(b'\0\0\0"' + b'\x7f\xff\xff\xff' + b'\0\0\0"')
    for t in GOOD:
        for o in ['||', 'a||', 's||', 'n||', '|#2|', '|#0|', '|#-1|', '|\t|',
                  '|""|', '||,/:', '|#1| ; / = ', 's|#4|', 'as|--|/', '||/']:
            encode(t, o)

    with open(OUT, 'w', newline='\n') as f:
        f.write('{ json_goldens.inc - generated by src/json_goldens.py from '
                'CPython 3.12;\n  do not edit. A case is kind, text, options, '
                'answer. }\n')
        f.write('procedure RunJsonGoldens;\nbegin\n')
        n = 0
        for kind, text, options, ans in CASES:
            if n and n % 200 == 0:
                f.write('end;\n\nprocedure RunJsonGoldens%d;\nbegin\n'
                        % (n // 200))
            n += 1
            f.write('  Golden(%s,\n    %s,\n    %s,\n    %s);\n' % (
                lit(kind), lit(text), lit(options), lit(ans)))
        f.write('end;\n\nprocedure RunAllJsonGoldens;\nbegin\n'
                '  RunJsonGoldens;\n')
        for i in range(1, (n - 1) // 200 + 1):
            f.write('  RunJsonGoldens%d;\n' % i)
        f.write('end;\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
