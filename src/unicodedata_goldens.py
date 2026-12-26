"""Goldens of unicodedata for units/fpc/UnicodeDataX, from CPython 3.12.13.

    python3.12 -I src/unicodedata_goldens.py

Writes units/fpc/UnicodeDataX/unicodedata_goldens.inc:
  UcdDigests   for each 4096 code points of the two databases, the MD5 of
               their lines: every property, the name and the normal forms
  UcdNames     the aliases and the named sequences, NAME=code points
  UcdCases     JSON [database, routine, arguments...] and the answer; an
               exception is "class: message"
  UcdEscapes   JSON [encoding, text, bytes as Latin-1] with "namereplace"
  UcdDecodes   JSON [an escape, what unicode_escape makes of it, and re of it
               as a pattern and in a set]"""
import hashlib
import json
import os
import random
import re
import sys
import unicodedata

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(
    __file__))), 'units', 'fpc', 'UnicodeDataX', 'unicodedata_goldens.inc')
FORMS = ('NFC', 'NFKC', 'NFD', 'NFKD')
DBS = (unicodedata, unicodedata.ucd_3_2_0)


def pascal(s):
    """A Pascal constant, in lines of at most 240 characters."""
    s = s.replace("'", "''")
    parts = [s[i:i + 230] for i in range(0, len(s), 230)] or ['']
    for i in range(len(parts) - 1):  # keep '' together
        while (len(parts[i]) - len(parts[i].rstrip("'"))) % 2:
            parts[i + 1] = parts[i][-1] + parts[i + 1]
            parts[i] = parts[i][:-1]
    return " +\n      ".join("'%s'" % p for p in parts)


def line(db, cp):
    c = chr(cp)
    num = db.numeric(c, None)
    forms = [db.normalize(f, c) for f in FORMS]
    return '|'.join([
        db.category(c), db.bidirectional(c), str(db.combining(c)),
        str(db.mirrored(c)), db.east_asian_width(c), db.decomposition(c),
        str(db.decimal(c, -1)), str(db.digit(c, -1)),
        '' if num is None else repr(num), db.name(c, '')] + forms +
        [str(int(db.is_normalized(f, c))) for f in FORMS]) + '\n'


def digest(db, first):
    text = ''.join(line(db, cp) for cp in range(first, first + 4096))
    return hashlib.md5(text.encode('utf-8', 'surrogatepass')).hexdigest()


def answer(case):
    db, routine, *args = case
    try:
        return getattr(DBS[db], routine)(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e.args[0])


def main():
    rng = random.Random(1226)
    digests = [digest(db, i) for db in DBS for i in range(0, 0x110000, 4096)]

    special = []
    for cp in list(range(0xf0000, 0xf01d9)) + list(range(0xf0200, 0xf03cd)):
        name = chr(cp).encode('ascii', 'namereplace').decode()[3:-1]
        special.append(name + '=' + ' '.join(
            '%X' % ord(c) for c in unicodedata.lookup(name)))

    marks = [chr(i) for i in range(0x110000) if unicodedata.combining(chr(i))]
    composed = [chr(i) for i in range(0x110000)
                if unicodedata.decomposition(chr(i))]
    bases = 'aAeEoOuUiIcCnNsSzZ\u03b1\u03c9\u0915\u1100\u1161\u11a8\uac00\u4e00 '
    cases = []

    def text():
        out = ''
        for _ in range(rng.randint(0, 8)):
            out += rng.choice([
                lambda: rng.choice(bases), lambda: rng.choice(marks[:120]),
                lambda: rng.choice(marks[:120]), lambda: rng.choice(marks),
                lambda: rng.choice(composed), lambda: rng.choice(composed),
                lambda: chr(rng.randrange(0xac00, 0xd7a4)),
                lambda: chr(rng.randrange(0x1100, 0x1200))])()
        return out

    for _ in range(2500):
        t = text()
        db = rng.choice([0, 0, 1])
        form = rng.choice(FORMS)
        if rng.random() < 0.3:
            t = unicodedata.normalize(rng.choice(FORMS), t)
        cases.append([db, rng.choice(['normalize', 'normalize',
                                      'is_normalized']), form, t])
    for form in ('nfc', '', 'NFX', 'NFCD'):
        for t in ('', 'a', '\u00e9'):
            for r in ('normalize', 'is_normalized'):
                cases.append([0, r, form, t])
    for r in ('category', 'bidirectional', 'combining', 'mirrored',
              'east_asian_width', 'decomposition', 'decimal', 'digit',
              'numeric', 'name'):
        for t in ('', 'ab', '\u00e9\u00e9', '\u00e9', '5', '\u00b2', '\u2155',
                  '\u0f33', '\u4e94', '\x00', '\U000e0fff', '\u0221'):
            for db in (0, 1):
                cases.append([db, r, t])
    names = ['', 'a', 'SPACE', 'space', 'Latin Small Letter E With Acute',
             'LATIN SMALL LETTER E WITH ACUTE ', ' SPACE', 'NULL', 'LF', 'nbsp',
             'HANGUL SYLLABLE GAG', 'HANGUL SYLLABLE A', 'HANGUL SYLLABLE ',
             'HANGUL SYLLABLE GAGX', 'hangul syllable gag', 'HANGUL SYLLABLE SSWAEBS',
             'CJK UNIFIED IDEOGRAPH-4E00', 'CJK UNIFIED IDEOGRAPH-4e00',
             'cjk unified ideograph-4E00', 'CJK UNIFIED IDEOGRAPH-20000',
             'CJK UNIFIED IDEOGRAPH-1F600', 'CJK UNIFIED IDEOGRAPH-020000',
             'CJK UNIFIED IDEOGRAPH-', 'CJK UNIFIED IDEOGRAPH-4E0',
             'CJK COMPATIBILITY IDEOGRAPH-F900', 'x' * 256, 'x' * 257,
             'keycap digit one', 'caf\u00e9', 'BELL', 'ALERT', 'GRINNING FACE',
             'LATIN SMALL LETTER GHA', 'LATIN SMALL LETTER OI', 'A B=C']
    for n in names:
        for db in (0, 1):
            cases.append([db, 'lookup', n])
    for _ in range(300):
        cp = rng.randrange(0x30000)
        n = unicodedata.name(chr(cp), 'NO NAME %X' % cp)
        if rng.random() < 0.3:
            n = n.lower()
        if rng.random() < 0.1:
            n = n[:-1]
        cases.append([rng.choice([0, 1]), 'lookup', n])

    escapes = []
    for _ in range(300):
        t = ''.join(rng.choice([
            lambda: rng.choice('ab \\{}'), lambda: chr(rng.randrange(0x80, 0x3000)),
            lambda: chr(rng.randrange(0x80, 0x100)),
            lambda: chr(rng.randrange(0xe000, 0x30000)),
            lambda: chr(rng.randrange(0xf0000, 0xf0400))])()
            for _ in range(rng.randint(1, 6)))
        enc = rng.choice(['ascii', 'latin-1', 'cp1252', 'cp437', 'shift_jis',
                          'gb2312', 'euc_kr', 'big5'])
        escapes.append(json.dumps(
            [enc, t, t.encode(enc, 'namereplace').decode('latin-1')]))
    named = [chr(i) for i in range(0x80, 0x30000) if unicodedata.name(chr(i), '')]
    named = [r'\N{%s}' % unicodedata.name(c) for c in rng.sample(named, 150)] + [
        r'\N{lf}', r'\N{Keycap Digit One}', r'\N{no such}', r'\N{}', r'\N{',
        r'\N', r'\N{hangul syllable gag}', r'\N{HANGUL SYLLABLE GAG}']
    decodes = []
    for t in named:
        row = [t]
        for f in (lambda: t.encode().decode('unicode_escape'),
                  lambda: re.search(t, 'xyz') or 'no match',
                  lambda: re.search('[%s]' % t, 'xyz') or 'no match'):
            try:
                row.append(f())
            except Exception as e:
                row.append('%s: %s' % (type(e).__name__, e))
        decodes.append(json.dumps(row))

    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/unicodedata_goldens.py from CPython %s. '
                'Do not edit. }\n\nconst\n' % sys.version.split()[0])
        for name, rows in (
                ('UcdDigests', digests), ('UcdNames', special),
                ('UcdCases', [json.dumps(c) for c in cases]),
                ('UcdExpected', [json.dumps(answer(c)) for c in cases]),
                ('UcdEscapes', escapes), ('UcdDecodes', decodes)):
            f.write('  %s: array[0..%d] of string = (\n%s);\n' % (
                name, len(rows) - 1,
                ',\n'.join('    ' + pascal(r) for r in rows)))


if __name__ == '__main__':
    main()
