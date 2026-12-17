#!/usr/bin/env python3.12
"""Generate units/fpc/Csv/csv_goldens.inc from CPython 3.12.

    python3.12 -I src/csv_goldens.py > units/fpc/Csv/csv_goldens.inc

Every expected value is recorded from the csv module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

A case is fields joined with '`' (no field contains a backtick).
DIALECT is a JSON object of csv format parameters (delimiter,
quotechar, escapechar, doublequote, skipinitialspace, strict,
quoting, lineterminator; missing ones take the excel defaults).
    r`DIALECT`TEXT       list(csv.reader(io.StringIO(TEXT, newline=''),
                         **DIALECT)); rows as JSON lists
    l`DIALECT`LINES      list(csv.reader(LINES, **DIALECT)), LINES a JSON
                         list of str (str fields only)
    w`DIALECT`ROWS       csv.writer(out, **DIALECT).writerows(ROWS); ROWS
                         a JSON list of lists of None/bool/int/float/str
    d`DIALECT`NAMES`RESTKEY`RESTVAL`TEXT
                         list(csv.DictReader(io.StringIO(TEXT,
                         newline=''), NAMES, RESTKEY, RESTVAL,
                         **DIALECT)); NAMES null to read the header
    D`DIALECT`NAMES`RESTVAL`ACTION`HEADER`ROWS
                         csv.DictWriter(out, NAMES, RESTVAL, ACTION,
                         **DIALECT); writeheader() when HEADER is
                         true; writerows(ROWS)
    s`SAMPLE`DELIMS      csv.Sniffer().sniff(SAMPLE, DELIMS or None):
                         [delimiter, quotechar, doublequote,
                         skipinitialspace]
    h`SAMPLE             csv.Sniffer().has_header(SAMPLE)
TEXT, SAMPLE, LINES and ROWS are JSON-encoded. The expected value is
JSON, or 'E:<Exception>:<str(exc)>' when the call raised.
"""

import csv
import io
import json
import random
import sys

random.seed(20261217)
CASES = []


def dump(v):
    return json.dumps(v, separators=(',', ':'))


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


def add(fields, fn):
    try:
        exp = dump(fn())
    except (csv.Error, ValueError, TypeError) as e:
        exp = err(e)
    CASES.append(('`'.join(fields), exp))


CHARS = [',', ';', '\t', '|', ' ', ':', '#']
QUOTES = ['"', "'", '|', None]
ESCAPES = [None, None, '\\', '/', '#']


def rdialect():
    d = {}
    r = random.random()
    if r < 0.25:
        return d
    if random.random() < 0.6:
        d['delimiter'] = random.choice(CHARS)
    if random.random() < 0.4:
        d['quotechar'] = random.choice(QUOTES)
    if random.random() < 0.35:
        d['escapechar'] = random.choice(ESCAPES)
    if random.random() < 0.3:
        d['doublequote'] = random.random() < 0.5
    if random.random() < 0.3:
        d['skipinitialspace'] = random.random() < 0.5
    if random.random() < 0.2:
        d['strict'] = random.random() < 0.6
    if random.random() < 0.5:
        d['quoting'] = random.choice([0, 1, 2, 3, 4, 5])
    if random.random() < 0.25:
        d['lineterminator'] = random.choice(['\n', '\r\n', '\r', '!', ';\n'])
    return d


TOKENS = ['a', 'b', 'cd', ' ', ',', ';', '"', "'", '\\', '/', '\n', '\r',
          '\r\n', '\t', '1', '2.5', '-3', '1e3', 'é', 'x y', '|', '#', '""',
          'nan', ' 7 ', '1_0', '.5', '', ':']


def rtext():
    n = random.choice([0, 1, 3, 6, 10, 20, 40])
    return ''.join(random.choice(TOKENS) for _ in range(n))


for _ in range(1500):
    d = rdialect()
    t = rtext()
    add(['r', dump(d), dump(t)],
        lambda: list(csv.reader(io.StringIO(t, newline=''), **d)))

for _ in range(300):
    d = rdialect()
    if d.get('quoting') in (2, 4):
        d['quoting'] = 0
    lines = [rtext() for _ in range(random.randint(0, 4))]
    add(['l', dump(d), dump(lines)], lambda: list(csv.reader(lines, **d)))

WVALS = [None, True, False, 0, 1, -5, 2 ** 40, 1.5, -0.0, 1e20, 0.1, '',
         'a', 'b c', ',', ';', '"', "'", 'x"y', '\\', '/', '\n', '\r', 'é',
         '#', '|', ' ', ' lead', 'tab\t', ':', '!']


def rrow():
    return [random.choice(WVALS) for _ in range(random.choice([0, 1, 1, 2, 3, 5]))]


def write_rows(d, rows):
    out = io.StringIO()
    csv.writer(out, **d).writerows(rows)
    return out.getvalue()


for _ in range(1200):
    d = rdialect()
    rows = [rrow() for _ in range(random.randint(1, 4))]
    add(['w', dump(d), dump(rows)], lambda: write_rows(d, rows))

NAMES = [['a', 'b'], ['x'], ['a', 'b', 'c', 'd'], [], ['k', 'k']]
for _ in range(300):
    d = rdialect()
    if d.get('quoting') in (2, 4):
        d['quoting'] = 0
    names = random.choice(NAMES + [None, None])
    restkey = random.choice(['rest', '_extra'])
    restval = random.choice([None, '', 'MISSING', 0])
    t = rtext() + random.choice(['', '\n', '\n\n', '\r\n'])
    add(['d', dump(d), dump(names), restkey, dump(restval), dump(t)],
        lambda: list(csv.DictReader(io.StringIO(t, newline=''), names,
                                    restkey, restval, **d)))


def dict_write(d, names, restval, action, header, rows):
    out = io.StringIO()
    w = csv.DictWriter(out, names, restval, action, **d)
    if header:
        w.writeheader()
    w.writerows(rows)
    return out.getvalue()


for _ in range(300):
    d = rdialect()
    names = random.choice(NAMES[:4])
    restval = random.choice(['', None, 'NA', 0])
    action = random.choice(['raise', 'ignore', 'RAISE', 'Ignore', 'bad'])
    header = random.random() < 0.5
    rows = []
    for _ in range(random.randint(0, 3)):
        keys = list(names)
        random.shuffle(keys)
        keys = keys[:random.randint(0, len(keys))]
        if random.random() < 0.25:
            keys.append(random.choice(['zz', 'extra']))
        rows.append({k: random.choice(WVALS) for k in keys})
    add(['D', dump(d), dump(names), dump(restval), action, dump(header),
         dump(rows)],
        lambda: dict_write(d, names, restval, action, header, rows))


def sniff_tuple(sample, delims):
    dl = csv.Sniffer().sniff(sample, delims)
    return [dl.delimiter, dl.quotechar, dl.doublequote, dl.skipinitialspace]


SNIFF_ROWS = [
    ['name', 'age', 'city'], ['Ann', '31', 'Oslo'], ['Bob', '4', 'New York'],
    ['"q, r"', '2.5', 'x'], ['', '7', 'y'], ['C', '-1', '"z"'],
]


def rsample():
    delim = random.choice([',', ';', '\t', '|', ':', ' '])
    quote = random.choice(['"', "'", ''])
    sp = random.choice(['', ' '])
    lines = []
    for row in random.sample(SNIFF_ROWS, random.randint(1, len(SNIFF_ROWS))):
        cells = []
        for c in row:
            if quote and (delim in c or ' ' in c or random.random() < 0.2):
                c = quote + c.replace('"', '') + quote
            cells.append(c)
        lines.append((delim + sp).join(cells))
    return '\n'.join(lines) + random.choice(['', '\n'])


for _ in range(300):
    smp = rsample()
    delims = random.choice([None, None, ',;', '\t|', ';'])
    add(['s', dump(smp), delims or ''], lambda: sniff_tuple(smp, delims))
    add(['h', dump(smp)], lambda: csv.Sniffer().has_header(smp))


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8')))
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    lines, line = [], ''
    for p in pieces:
        if len(line) + len(p) > 200 and line:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return (" +\n" + indent).join(lines)


n = len(CASES)
w = sys.stdout.write
w('{ csv_goldens.inc - generated by src/csv_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  CsvCases[i] is an operation (see the generator) and\n'
  '  CsvExpected[i] its CPython result. }\n\n' % sys.version_info[:3])
w('const\n  CsvCaseCount = %d;\n' % n)
w('  CsvCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  CsvExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
