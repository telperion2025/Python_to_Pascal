"""Record what CPython's configparser does with scripts of calls.

    python3.12 src/configparser_goldens.py

Writes units/fpc/ConfigParserX/configparser_goldens.inc. A case is a script,
a JSON list of calls whose first one is the constructor's, and the text of
the answers, one a line.
"""

import configparser
import json
import os
import random
import sys
import warnings

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'ConfigParserX', 'configparser_goldens.inc')
KINDS = [None, configparser.BasicInterpolation(),
         configparser.ExtendedInterpolation(), 'legacy']
SECTIONS = ['s', 't', 'S', 'a b', 'x]y', '\u00e9t\u00e9', 'DEFAULT',
            'common']
OPTIONS = ['a', 'b', 'B', 'path', 'key with spaces', '\u00c9', 'none', 'n']
VALUES = ['1', 'yes', 'Off', '-7', '1_000', '\u0661\u0662', '12345678901234567890123', '-5\u2003', '0x10', '1.5', '1e400', 'nan',
          '', 'x y', '100%', '100%%', '%(a)s', '%(b)s/%(PATH)s', '%(none)s',
          '%(a)', '%()s', '%x', '${a}', '${s:a}/${t:B}', '${s:a:b}', '$$5',
          '$', '$x', '${', '${}', '${nope:a}', 'a # b', 'a ; b', 'a;b',
          'caf\u00e9', '\u00b2', 'x=y', 'x:y', ' lead', 'tab\tbed',
          '1st\n2nd', '%(a)d', '%(nope)s and %(a)s', '\u00a0nbsp\u00a0']
CONVERTERS = {'list': str.split, 'len': len}


def text(rng):
    out = []
    if rng.random() < 0.9:
        out.append('[%s]' % rng.choice(SECTIONS))
    for _ in range(rng.randint(1, 14)):
        r = rng.random()
        if r < 0.16:
            out.append(rng.choice(['', '', ' ', '    ']) +
                       '[%s]' % rng.choice(SECTIONS + ['', ']', ' s ']) +
                       rng.choice(['', '', ' ', 'x', ' # c', ' ; c']))
        elif r < 0.62:
            out.append(rng.choice(['', '', '', ' ', '  ']) +
                       rng.choice(OPTIONS) +
                       rng.choice(['=', ' = ', ':', ' : ', ': ', '\t=\t',
                                   ' := ', ' ', '->', ' -> ', '\u00a0=']) +
                       rng.choice(VALUES))
        elif r < 0.74:
            out.append(rng.choice([' ', '  ', '\t', '     ', '\u2003']) +
                       rng.choice(VALUES + ['more', '[t]', 'c = d']))
        elif r < 0.84:
            out.append(rng.choice(['', '', '  ', '\t']))
        elif r < 0.93:
            out.append(rng.choice(['# note', '; note', '  # note', '// note',
                                   'REM note', ' ;x=1']))
        else:
            out.append(rng.choice(['bare', '= nokey', ':', '[', '[]', '=',
                                   '\u00e9', 'n', '[open', 'a b c']))
    return rng.choice(['\n', '\n', '\n', '\r\n']).join(out) + rng.choice(
        ['\n', ''])


def options(rng):
    return {rng.choice(OPTIONS): rng.choice(VALUES + [None])
            for _ in range(rng.randint(0, 4))}


def script(rng):
    calls = [['new', rng.choice([0, 1, 1, 1, 2, 2, 3]), {
        'allow_no_value': rng.random() < 0.4,
        'delimiters': rng.choice([['=', ':']] * 4 +
                                 [[':'], ['->', '='], [' '], ['=', '==']]),
        'comment_prefixes': rng.choice([['#', ';']] * 4 +
                                       [['//'], [], ['REM', '#']]),
        'inline_comment_prefixes': rng.choice([[]] * 3 +
                                              [[';'], ['#', ';'], ['//'],
                                               ['e', '# ']]),
        'raw': rng.random() < 0.2,
        'strict': rng.random() < 0.35,
        'empty_lines_in_values': rng.random() < 0.7,
        'default_section': rng.choice(['DEFAULT'] * 4 + ['common', 't'])}]]
    if rng.random() < 0.2:
        calls.append(['defaults', options(rng)])
    calls.append(['read', text(rng)])
    calls.append(['dump'])
    for _ in range(rng.randint(5, 14)):
        s, o = rng.choice(SECTIONS + ['s', 't', 's', '']), rng.choice(OPTIONS)
        name = rng.choice([
            'read', 'dict', 'get', 'get', 'raw', 'vars', 'fallback', 'int', 'intvars',
            'float', 'boolean', 'list', 'len', 'items', 'items', 'itemsvars',
            'options', 'sections', 'has', 'set', 'set', 'none', 'delopt',
            'delsect', 'add', 'write', 'tight', 'proxy', 'proxyget',
            'proxyset', 'proxydel', 'pop', 'del', 'replace', 'dump'])
        if name == 'read':
            call = [name, text(rng)]
        elif name == 'dict':
            call = [name, [[rng.choice(SECTIONS), options(rng)]
                           for _ in range(rng.randint(1, 3))]]
        elif name in ('vars', 'intvars', 'itemsvars'):
            call = [name, s, o, options(rng)]
        elif name in ('fallback', 'set', 'proxyset', 'proxyget'):
            call = [name, s, o, rng.choice(VALUES)]
        elif name == 'replace':
            call = [name, s, options(rng)]
        elif name in ('sections', 'write', 'tight', 'pop', 'dump'):
            call = [name]
        elif name in ('items', 'options', 'delsect', 'add', 'proxy', 'del'):
            call = [name, s]
        else:
            call = [name, s, o]
        calls.append(call)
    return calls


def write(parser, spaces=True):
    import io
    f = io.StringIO()
    parser.write(f, spaces)
    return f.getvalue()


def dump(parser):
    return repr([(name, list(parser._defaults.items()
                             if name == parser.default_section else
                             parser._sections[name].items()))
                 for name in parser])


def run_call(p, call):
    name, args = call[0], call[1:]
    if name == 'defaults':
        p._read_defaults(args[0])
    elif name == 'read':
        p.read_string(args[0], 'f\u00efle')
    elif name == 'dict':
        # a mapping may give a name twice
        class Pairs:
            def items(self):
                return args[0]
        p.read_dict(Pairs())
    elif name == 'get':
        return repr(p.get(*args))
    elif name == 'raw':
        return repr(p.get(*args, raw=True))
    elif name == 'vars':
        return repr(p.get(args[0], args[1], vars=args[2]))
    elif name == 'fallback':
        return repr(p.get(args[0], args[1], fallback=args[2]))
    elif name == 'intvars':
        return repr(p.getint(args[0], args[1], vars=args[2]))
    elif name in ('int', 'float', 'boolean', 'list', 'len'):
        return repr(getattr(p, 'get' + name)(*args))
    elif name == 'items':
        return repr(p.items(args[0]))
    elif name == 'itemsvars':
        return repr(p.items(args[0], vars=args[2]))
    elif name == 'options':
        return repr(p.options(args[0]))
    elif name == 'sections':
        return repr((p.sections(), list(p), len(p)))
    elif name == 'has':
        return repr((args[0] in p, p.has_section(args[0]),
                     p.has_option(*args)))
    elif name == 'set':
        p.set(*args)
    elif name == 'none':
        p.set(*args, None)
    elif name == 'delopt':
        return repr(p.remove_option(*args))
    elif name == 'delsect':
        return repr(p.remove_section(*args))
    elif name == 'add':
        p.add_section(*args)
    elif name == 'write':
        return repr(write(p))
    elif name == 'tight':
        return repr(write(p, False))
    elif name == 'proxy':
        s = p[args[0]]
        return repr((repr(s), s.name, list(s), len(s)))
    elif name == 'proxyget':
        s = p[args[0]]
        return repr((args[1] in s, s.get(args[1], args[2]), s[args[1]]))
    elif name == 'proxyset':
        p[args[0]][args[1]] = args[2]
    elif name == 'proxydel':
        del p[args[0]][args[1]]
    elif name == 'pop':
        return repr(p.popitem()[0])
    elif name == 'del':
        del p[args[0]]
    elif name == 'replace':
        p[args[0]] = args[1]
    elif name == 'dump':
        return dump(p)
    return 'ok'


def run(calls):
    kind, settings = calls[0][1], dict(calls[0][2])
    settings['delimiters'] = tuple(settings['delimiters'])
    raw = settings.pop('raw')
    cls = configparser.RawConfigParser if raw else configparser.ConfigParser
    p = cls(
        converters=CONVERTERS, **settings,
        interpolation=(configparser.LegacyInterpolation() if kind == 3
                       else KINDS[kind]))
    out = []
    for call in calls[1:]:
        try:
            out.append(run_call(p, call))
        except Exception as e:
            kind = type(e).__name__
            if (kind in ('TypeError', 'AttributeError') and
                    call[0] in ('list', 'len')):
                return None    # str.split(None) says how Python is made
            out.append('%s: %s' % (kind, e))
    return '\n'.join(out)


def pascal(s):
    """a Pascal expression for the UTF-8 bytes of s"""
    data, parts, i = s.encode('utf-8'), [], 0
    while i < len(data):
        part = ''
        while i < len(data) and len(part) < 60:
            c = data[i]
            if 32 <= c < 127:
                j = i
                while (j < len(data) and 32 <= data[j] < 127 and
                       j - i < 60 - len(part)):
                    j += 1
                part += "'%s'" % data[i:j].decode().replace("'", "''")
                i = j
            else:
                part += '#%d' % c
                i += 1
        parts.append(part)
    return ' +\n      '.join(parts) or "''"


def main():
    warnings.simplefilter('ignore')
    rng = random.Random(20261225)
    cases = []
    while len(cases) < 450:
        calls = script(rng)
        answers = run(calls)
        if answers is not None:
            cases.append((json.dumps(calls, ensure_ascii=False), answers))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/configparser_goldens.py from CPython %s '
                'configparser.\n  Do not edit. }\n\n' %
                sys.version.split()[0])
        f.write('const\n  CONFIG_GOLDENS: array[0..%d, 0..1] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    (%s)' % ',\n     '.join(map(pascal, case))
                           for case in cases))
        f.write(');\n')
    print(len(cases), 'cases')


if __name__ == '__main__':
    main()
