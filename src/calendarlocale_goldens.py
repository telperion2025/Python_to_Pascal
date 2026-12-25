"""Record CPython's calendars in other locales, and its command line.

    python3.12 src/calendarlocale_goldens.py

Writes units/fpc/CalendarLocale/calendarlocale_goldens.inc. The locales are
made with localedef in a new directory, as the test makes them. A case is

    locale | call | arguments...

where the call is weekday, monthname, month or year of LocaleTextCalendar,
hweekday, hmonthname, hmonth or hyear of LocaleHTMLCalendar (the first
argument is firstweekday), or main with its arguments. "-" is the default
locale, with LC_ALL set to fr_FR.UTF-8.
"""

import calendar
import contextlib
import io
import os
import random
import subprocess
import sys
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'units',
                   'fpc', 'CalendarLocale', 'calendarlocale_goldens.inc')
NAMES = ['fr_FR.UTF-8', 'de_DE.UTF-8', 'ru_RU.UTF-8', 'ja_JP.UTF-8']


def main_output(args):
    """what main() writes, or how it ends"""
    raw = io.BytesIO()
    out = io.TextIOWrapper(raw, 'utf-8', write_through=True)
    err = io.StringIO()
    try:
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            calendar.main(['calendar.py'] + args)
    except SystemExit as e:
        if e.code:
            return b'exit: ' + err.getvalue().encode()
    except Exception as e:
        return ('%s: %s' % (type(e).__name__, e)).encode()
    return raw.getvalue()


def run(case):
    loc, call, *args = case.split('|')
    if call == 'main':
        return main_output(args)
    n = list(map(int, args))
    if call.startswith('h'):
        cls = calendar.LocaleHTMLCalendar
    else:
        cls = calendar.LocaleTextCalendar
    c = cls(n[0]) if loc == '-' else cls(n[0], loc)
    method = {'weekday': 'formatweekday', 'monthname': 'formatmonthname',
              'month': 'formatmonth', 'year': 'formatyear'}
    try:
        return getattr(c, method[call.lstrip('h')])(*n[1:]).encode()
    except Exception as e:
        return ('%s: %s' % (type(e).__name__, e)).encode()


def cases():
    rng = random.Random(20261225)
    out = []
    for loc in ['C'] + NAMES + ['-', 'xx_YY.nope']:
        for _ in range(12 if loc[0] != 'x' else 2):
            out.append('%s|weekday|0|%d|%d' % (
                loc, rng.randrange(7), rng.choice([1, 2, 3, 6, 9, 10, 12])))
            out.append('%s|monthname|0|%d|%d|%d|%d' % (
                loc, rng.choice([2024, 1, 1999]), rng.randint(1, 12),
                rng.choice([5, 12, 20, 25]), rng.randint(0, 1)))
            out.append('%s|hweekday|0|%d' % (loc, rng.randrange(7)))
            out.append('%s|hmonthname|0|2024|%d|%d' % (
                loc, rng.randint(1, 12), rng.randint(0, 1)))
        for _ in range(3):
            out.append('%s|month|%d|%d|%d|%d|%d' % (
                loc, rng.randrange(7), rng.randint(1900, 2100),
                rng.randint(1, 12), rng.choice([0, 3, 9]),
                rng.randint(0, 2)))
        out.append('%s|hmonth|%d|2024|%d' % (loc, rng.randrange(7),
                                             rng.randint(1, 12)))
        out.append('%s|year|%d|2025|2|1|6|%d' % (loc, rng.randrange(7),
                                                 rng.randint(1, 4)))
    for loc in NAMES[:2]:
        out.append(loc + '|hyear|0|2025|3')
    for args in ('2024', '2024 2', '2024 13', '2024 0', '-w 3 -l 2 2024 5',
                 '-s 2 -m 4 2023', '-t html 2024', '-t html 2024 2',
                 '-t html -c a.css -e ascii 2024', '-t pdf', 'x', '-L fr_FR',
                 '-L fr_FR -e UTF-8 2024 8', '-L de_DE -e UTF-8 2024',
                 '-L fr_FR -e UTF-8 -t html 2024', '-e utf-16 2024 1',
                 '-e nope 2024 1', '-e nope -t html 2024', '1 2 3',
                 '--width=9 2024 3', '--mon 1 2024', '-L xx -e UTF-8 2024'):
        out.append('C|main|' + args.replace(' ', '|'))
    return out


def pascal(data):
    """a Pascal expression for the bytes"""
    parts, i = [], 0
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


def main():
    if len(sys.argv) == 1:
        # the C library reads LOCPATH when the program starts
        with tempfile.TemporaryDirectory() as d:
            for name in NAMES:
                source, charmap = name.split('.')
                subprocess.run(['localedef', '-i', source, '-f', charmap,
                                os.path.join(d, source + '.utf8')])
            env = {k: v for k, v in os.environ.items()
                   if not k.startswith(('LC_', 'LANG'))}
            env.update(LOCPATH=d, LC_ALL='fr_FR.UTF-8', COLUMNS='80')
            subprocess.run([sys.executable, '-I', __file__, 'record'],
                           env=env, check=True)
        return
    import locale
    sys.argv[0] = 'calendar.py'
    locale.setlocale(locale.LC_TIME, 'C')
    done = [(c, run(c)) for c in cases()]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/calendarlocale_goldens.py from CPython '
                '%s calendar.\n  Do not edit. }\n\n' % sys.version.split()[0])
        f.write('const\n  CALENDAR_GOLDENS: array[0..%d, 0..1] of string = '
                '(\n' % (len(done) - 1))
        f.write(',\n'.join('    (%s,\n     %s)' % (pascal(c.encode()),
                                                    pascal(r))
                           for c, r in done))
        f.write(');\n')
    print(len(done), 'cases')


if __name__ == '__main__':
    main()
