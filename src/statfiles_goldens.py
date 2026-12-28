"""Stata, SPSS and SAS files with what pyreadstat reads from them.

Writes units/fpc/StatFiles/statfiles_goldens.inc for test_StatFiles.pas:
each file packed with gzip in base64, and its table as text: the labels of
the file, a line for each column, a line for each set of value labels, and
the cells of each column. A long text is given by its MD5.

Usage: python3.12 src/statfiles_goldens.py [folder]
       (needs pandas, pyreadstat; keeps the files in the folder)
"""

import base64
import datetime as dt
import gzip
import hashlib
import math
import struct
import sys
import tempfile
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
import pyreadstat

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' /
       'StatFiles' / 'statfiles_goldens.inc')
SEP = '\x1f'
DAY = 86400 * 10**6
READERS = {'.dta': pyreadstat.read_dta, '.sav': pyreadstat.read_sav,
           '.zsav': pyreadstat.read_sav, '.sas7bdat': pyreadstat.read_sas7bdat}


def micros(value):
    if isinstance(value, dt.time):
        return ((value.hour * 60 + value.minute) * 60 + value.second) * \
            10**6 + value.microsecond
    if not isinstance(value, dt.datetime):
        value = dt.datetime(value.year, value.month, value.day)
    return (value - dt.datetime(1970, 1, 1)) // dt.timedelta(microseconds=1)


def cell(value, kind):
    if value is None or value is pd.NaT or (
            isinstance(value, float) and math.isnan(value)):
        return '~'
    if isinstance(value, (dt.date, dt.time)):
        return str(micros(value))
    if isinstance(value, str):
        return value
    if kind.startswith('int'):
        return str(int(value))
    return repr(float(value))


def dump(path, **options):
    """What test_StatFiles.pas makes of the same file."""
    frame, meta = READERS[path.suffix](str(path), **options)
    lines = [SEP.join(['file', meta.file_label or '', meta.table_name or '',
                       str(len(frame))])]
    for name in frame.columns:
        i = meta.column_names.index(name)
        measure = meta.variable_measure.get(name, 'unknown')
        lines.append(SEP.join([
            'column', name, meta.column_labels[i] or '',
            meta.original_variable_types[name] or '',
            '' if measure == 'unknown' else measure]))
        labels = meta.variable_value_labels.get(name, {})
        lines.append(SEP.join(['labels'] + [
            f'{k if isinstance(k, str) else repr(float(k))}={v}'
            for k, v in labels.items()]))
        kind = meta.readstat_variable_types[name]
        lines.append(SEP.join(['cells'] + [
            cell(v, kind) for v in frame[name].tolist()]))
    return '\n'.join(lines)


def labelled(path):
    """The columns that value labels turn into categories."""
    frame, meta = READERS[path.suffix](str(path))
    frame = pyreadstat.set_value_labels(frame, meta)
    lines = []
    for name in frame.columns:
        if isinstance(frame[name].dtype, pd.CategoricalDtype):
            kind = meta.readstat_variable_types[name]
            lines.append(SEP.join(
                [name, *(cell(v, kind) for v in frame[name].cat.categories),
                 'cells', *(cell(v, kind) for v in frame[name].tolist())]))
    return '\n'.join(lines)


def survey():
    frame = pd.DataFrame({
        'personid': [100061, 100139, 100284, 100292, 100583],
        'gender': [2.0, 1.0, 1.0, np.nan, 2.0],
        'weight': [165.0, 138.5, -4.0, 1e-3, 1.0 / 3.0],
        'state': ['Maine', 'Ångström', '', 'New York ', 'Ελλάδα'],
        'birth': [dt.date(1980, 5, 17), dt.date(1582, 10, 15),
                  dt.date(1959, 12, 31), dt.date(2024, 2, 29), None],
        'seen': [dt.datetime(2017, 9, 1, 13, 5, 59), None,
                 dt.datetime(1960, 1, 1), dt.datetime(1899, 12, 31, 23, 59),
                 dt.datetime(2038, 1, 19, 3, 14, 7)],
        'clock': [dt.time(0, 0), dt.time(23, 59, 59), dt.time(12, 30),
                  dt.time(6, 7, 8), None],
    })
    labels = ['', 'gender of respondent', 'weight (lb)', 'where', 'born',
              'last interview', 'at']
    return frame, labels


def many_rows():
    n = 700
    return pd.DataFrame({
        'n': np.arange(n, dtype=float),
        'code': [float(i % 260 - 105) for i in range(n)],
        'x': [math.sqrt(i) if i % 7 else np.nan for i in range(n)],
        'word': ['ab' * (i % 9) + str(i * i) for i in range(n)],
        'same': ['x' * 70] * n,
        'mix': [('-' * (i % 50) + '@' * 20 + ' ' * 30 + str(i))
                for i in range(n)],
    })


def swap_sav(data):
    """The same .sav file from a machine with the other byte order."""
    out = bytearray(data)

    def flip(pos, size):
        out[pos:pos + size] = data[pos:pos + size][::-1]
        return struct.unpack({4: '<i', 8: '<d'}[size], data[pos:pos + size])[0]

    for pos in (64, 68, 72, 76, 80):
        flip(pos, 4)
    flip(84, 8)
    pos, types = 176, []
    while True:
        kind = flip(pos, 4)
        pos += 4
        if kind == 2:
            width = flip(pos, 4)
            caption, missing = flip(pos + 4, 4), flip(pos + 8, 4)
            flip(pos + 12, 4), flip(pos + 16, 4)
            types.append(width)
            pos += 28
            if caption:
                pos += 4 + (flip(pos, 4) + 3) // 4 * 4
            for _ in range(abs(missing)):
                if width == 0:
                    flip(pos, 8)
                pos += 8
        elif kind == 3:
            count, starts = flip(pos, 4), []
            pos += 4
            for _ in range(count):
                starts.append(pos)
                pos += 8 + (data[pos + 8] + 8) // 8 * 8
            flip(pos, 4)
            columns = flip(pos + 4, 4)
            pos += 8
            for _ in range(columns):
                column = flip(pos, 4)
                pos += 4
            if types[column - 1] == 0:
                for start in starts:
                    flip(start, 8)
        elif kind == 7:
            sub, size, count = (flip(pos + 4 * i, 4) for i in range(3))
            pos += 12
            if size > 1:
                for i in range(count):
                    flip(pos + i * size, size)
            elif sub in (21, 22):
                raise ValueError('not here')
            pos += size * count
        elif kind == 999:
            pos += 4
            break
        else:
            raise ValueError(kind)
    while pos < len(data):
        for width in types:
            if width == 0:
                flip(pos, 8)
            pos += 8
    return bytes(out)


def write_all(folder):
    """(file, options) pairs, the first options always none."""
    frame, labels = survey()
    genders = {'gender': {1.0: 'Male', 2.0: 'Female', -5.0: 'Non-Interview'}}
    cases = []

    def case(name, *options):
        cases.append((folder / name, [{}, *options]))
        return str(folder / name)

    plain = dict(file_label='Größe of things', column_labels=labels,
                 variable_value_labels=genders)

    # SPSS
    pyreadstat.write_sav(frame, case('plain.sav', dict(
        row_offset=1, row_limit=3), dict(usecols=['weight', 'state']), dict(
        disable_datetime_conversion=True)), **plain)
    pyreadstat.write_sav(frame, case('packed.sav'), row_compress=True,
                         variable_measure={'gender': 'nominal',
                                           'weight': 'scale',
                                           'personid': 'ordinal'}, **plain)
    pyreadstat.write_sav(frame, case('zipped.zsav'), compress=True, **plain)
    words = pd.DataFrame({
        'averylongnameofavariable': [1.0, 2.0, 3.0, 99.0, 100.0],
        'long': ['a' * 300, 'é' * 400, '', 'short', 'z' * 1000],
        'middle': ['b' * 255, 'ü' * 100, 'q', 'none', 'none '],
        'narrow': ['yes', 'no', 'na', 'yes', 'n/a'],
        'range': [1.0, 50.5, 90.0, 95.0, -1.0]})
    pyreadstat.write_sav(
        words, case('words.sav', dict(user_missing=True)),
        variable_value_labels={
            'narrow': {'yes': 'Agrees', 'no': 'Does not'},
            'averylongnameofavariable': {99.0: 'Refused'}},
        missing_ranges={'averylongnameofavariable': [99, 100],
                        'narrow': ['na', 'n/a'],
                        'range': [{'lo': 90, 'hi': 99}, -1]})
    many = many_rows()
    pyreadstat.write_sav(many, case('many.sav'), row_compress=True)
    pyreadstat.write_sav(many, case('many.zsav', dict(
        row_offset=600, row_limit=50)), compress=True)
    big = case('bigendian.sav')
    Path(big).write_bytes(swap_sav((folder / 'plain.sav').read_bytes()))

    # Stata
    whole = frame.copy()
    whole['small'] = np.array([1, -5, 100, -127, 0], dtype='int8')
    whole['medium'] = np.array([1, -5, 32740, -32767, 0], dtype='int16')
    whole['large'] = np.array([1, -5, 2147483620, -2147483647, 0],
                              dtype='int32')
    whole['single'] = np.array([0.1, -5, 1e38, 1e-30, np.nan],
                               dtype='float32')
    sizes = {'medium': {1: 'one', -5: 'minus five', 7: 'ünused'}}
    for version in (8, 10, 12, 13, 15):
        text = whole.copy()
        if version < 14:
            text['state'] = ['Maine', 'Ångström', '', 'New York ', ' x']
        pyreadstat.write_dta(
            text, case(f'version{version}.dta',
                       *([dict(row_offset=2), dict(usecols=['small'])]
                         if version == 15 else [])),
            version=version, file_label='Größe of things',
            column_labels=labels + ['', 'middling', '', ''],
            variable_value_labels=sizes)
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        texts = whole.drop(columns=['clock', 'birth', 'seen'])
        texts['notes'] = ['n' * 3000, 'short', '', 'short', 'wörter' * 9]
        for version, order in ((117, '<'), (118, '<'), (119, '>'),
                               (114, '>')):
            # pandas cannot write long texts for the other byte order
            long = order == '<'
            frame2 = texts.drop(columns={
                '>': ['notes', 'state'], '<': ['state'] if version == 117
                else []}[order])
            frame2.to_stata(case(f'order{version}.dta'), version=version,
                            byteorder=order, write_index=False,
                            variable_labels={'weight': 'weight (lb)'},
                            **(dict(convert_strl=['notes'])
                               if long else {}))
        periods = pd.DataFrame({
            'c': pd.to_datetime(['2001-02-03 04:05:06.789', None]),
            'd': pd.to_datetime(['2001-02-03', '1950-12-31']),
            'n': [1.0, 2.0]})
        periods.to_stata(case('dates.dta'), write_index=False,
                         convert_dates={'c': 'tc', 'd': 'td'})

    # SAS
    plain.pop('variable_value_labels')
    for name, options in (
            ('plain64', {}), ('plain32', dict(is_64bit=False)),
            ('char64', dict(row_compress=True)),
            ('binary64', dict(compress=True)),
            ('char32', dict(row_compress=True, is_64bit=False)),
            ('binary32', dict(compress=True, is_64bit=False))):
        options = dict(options, table_name='survey')
        pyreadstat.write_sas7bdat(
            frame, case(f'{name}.sas7bdat',
                        *([dict(row_offset=1, row_limit=2)]
                          if name == 'char64' else [])),
            variable_format={'weight': 'COMMA9.2'}, **options, **plain)
        pyreadstat.write_sas7bdat(many, case(f'many_{name}.sas7bdat'),
                                  **options)
    return cases


def main():
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(sys.argv[1] if len(sys.argv) > 1 else temp)
        cases = write_all(folder)
        out = ['{ Generated by src/statfiles_goldens.py; do not edit. }', '',
               'procedure AllFiles;', 'begin']
        for path, variants in cases:
            packed = base64.b64encode(
                gzip.compress(path.read_bytes(), 9, mtime=0)).decode()
            out.append(f"  OpenFile('{path.name}',\n    {pas(packed)});")
            for options in variants:
                text = dump(path, **options)
                if len(text) > 20000:
                    text = 'md5 ' + hashlib.md5(text.encode()).hexdigest()
                name = ' '.join(f'{k}={v}' for k, v in options.items())
                name = name.replace("'", '')
                out.append(f"  CheckFile('{name}',\n    {pas(text)});")
            if path.name in ('plain.sav', 'words.sav', 'version15.dta',
                             'version8.dta'):
                out.append(f"  CheckLabels(\n    {pas(labelled(path))});")
            out.append('  CheckDamage;')
            if path.name == 'zipped.zsav':
                out.append('  CheckSum;')
        out += ['end;', '']
        OUT.write_text('\n'.join(out), encoding='utf-8')


if __name__ == '__main__':
    main()
