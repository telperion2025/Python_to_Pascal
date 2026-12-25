"""Workbooks and what pandas reads from them, for test_ExcelX.pas.

Writes units/fpc/ExcelX/excelx_goldens.inc: two workbooks made with
openpyxl, and the tables that pandas.read_excel gives for them with
several options. A table is written as lines: name, kind, cells.

Usage: python3.12 src/excelx_goldens.py   (needs pandas, openpyxl)
"""

import datetime as dt
import io
import warnings
from pathlib import Path

import pandas as pd
from openpyxl import Workbook
from openpyxl.cell.rich_text import CellRichText, TextBlock
from openpyxl.cell.text import InlineFont
from openpyxl.styles import Font
from openpyxl.styles.numbers import is_date_format
from openpyxl.utils.datetime import CALENDAR_MAC_1904, from_excel

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' / 'ExcelX' /
       'excelx_goldens.inc')
SEP = '\x1f'


def first_book():
    book = Workbook()
    sheet = book.active
    sheet.title = 'OECD.Stat export'
    sheet.append(['Dataset: Metropolitan areas'])
    sheet.append([])
    sheet.append([None, None, 'Year', 2000, 2000, None, 'Größe <&>', 'ok',
                  'when', 'how long', 'at', 'mixed', 'Year', 'digits',
                  'flags', 'none', 'big'])
    sheet.append(['Metropolitan areas'])
    sheet.append(['AUS: Australia', None, '  x ', 1, 1.5, '..', 1e-7, True,
                  dt.datetime(2024, 2, 29, 13, 45, 1), dt.timedelta(hours=30),
                  dt.time(6, 30), 1, 'a', '007', 'True', None, 2 ** 40])
    sheet.append(['AUS01', None, 'NA', 2, None, 3, 2.5, False,
                  dt.datetime(1900, 1, 15), dt.timedelta(minutes=1),
                  dt.time(0, 0, 1), 'x', None, '8', 'false', None, 12.0])
    sheet.append([None, None, None])
    sheet.append(['AUT: "Österreich"', None, 'line\nbreak', 3, 1e20, 4,
                  -0.5, True, dt.date(2024, 1, 1), dt.timedelta(days=2),
                  dt.time(23, 59, 59), 2.5, 'n/a', '1.5', 'TRUE', None, -1])
    sheet.append(['Data extracted on 1 Jan'])
    sheet['B5'] = CellRichText('plain ', TextBlock(InlineFont(b=True),
                                                   'and bold'))
    sheet['A1'].font = Font(bold=True)
    sheet['D5'].number_format = '0.00'
    sheet.merge_cells('A1:C1')
    sheet.column_dimensions['A'].width = 30.5
    sheet.freeze_panes = 'B4'

    names = book.create_sheet('names')
    names.append(['a', 'a', 'b', 'a.1', 'a', None, True, 1.5,
                  dt.datetime(2020, 1, 1)])
    names.append([1, 2, 3, 4, 5, 6, 7, 8, 9])
    names.append([1, None, 'x', 4.5, True, False, None, dt.date(2020, 1, 2),
                  '5'])

    single = book.create_sheet('single')
    for value in ('one', 5, None, 6, None, 7):
        single.append([value])

    book.create_sheet('nothing')
    head = book.create_sheet('head only')
    head.append(['x', 'y'])
    head.sheet_state = 'hidden'

    formulas = book.create_sheet('formulas')
    formulas.append(['n', 'twice'])
    formulas.append([4, '=A2*2'])
    formulas['B3'] = '=SUM(A2:A3)&"<"'
    formulas['C2'] = '#N/A'
    formulas['C1'] = 'error'
    return book


def second_book():
    book = Workbook()
    book.epoch = CALENDAR_MAC_1904
    sheet = book.active
    sheet.append(['d', 'n'])
    sheet.append([dt.datetime(2024, 3, 1, 12), 5])
    sheet.append([dt.datetime(1904, 1, 2), 6])
    return book


def cell(value):
    if value is None or value is pd.NaT or value != value:
        return ''
    if isinstance(value, dt.time):
        return str(pd.Timedelta(hours=value.hour, minutes=value.minute,
                                seconds=value.second))
    if isinstance(value, dt.timedelta):
        return str(pd.Timedelta(value))
    if isinstance(value, dt.datetime):
        return str(value).removesuffix(' 00:00:00')
    return str(value)


def dump(frame):
    kinds = {'int64': 'int', 'float64': 'float', 'bool': 'bool',
             'datetime64[ns]': 'date', 'timedelta64[ns]': 'duration'}
    lines = []
    for i, name in enumerate(frame.columns):
        column = frame.iloc[:, i]
        kind = kinds.get(str(column.dtype), 'text')
        if name == 'ok' and kind == 'float':
            # truth values with missing ones stay what they are in Pascal
            column = column.map({1.0: True, 0.0: False}).astype(object)
            kind = 'bool'
        present = [v for v in column if cell(v) != '']
        if kind == 'text' and present:
            if all(isinstance(v, bool) for v in present):
                kind = 'bool'
            elif all(isinstance(v, (dt.time, dt.timedelta))
                     for v in present):
                kind = 'duration'
        lines.append(SEP.join([cell(name), kind] + [cell(v) for v in column]))
    return '\n'.join(lines)


# in Pascal: sheet, header, skip rows, footer, columns, rows
READS = [
    (0, 'OECD.Stat export', 0, 2, 0, None, None),
    (0, 'OECD.Stat export', 0, 2, 1, 'A,C:Q', None),
    (0, 'OECD.Stat export', 0, 2, 0, 'D:E, A ,D', 1),
    (0, 'OECD.Stat export', 0, 0, 0, None, None),
    (0, 'OECD.Stat export', None, 3, 0, 'A:F', None),
    (0, 'names', 0, 0, 0, None, None),
    (0, 'names', None, 1, 0, None, None),
    (0, 'names', 0, 0, 0, 'B,F:G', None),
    (0, 'single', 0, 0, 0, None, None),
    (0, 'single', None, 0, 0, None, None),
    (0, 'nothing', 0, 0, 0, None, None),
    (0, 'head only', 0, 0, 0, None, None),
    (0, 'formulas', 0, 0, 0, None, None),
    (1, 'Sheet', 0, 0, 0, None, None),
]

FORMATS = ['General', '0.00', 'yyyy-mm-dd', 'h:mm', '[h]:mm:ss', '"day"0',
           '[Red]0', '[$-409]d-mmm', '\\d0', '_d0', '0;d', 'mm:ss.0', '@',
           '#,##0_);(#,##0)', '[s]', '0.0E+0', 'D', '[Blue]#,##0;[Red]d']

SERIALS = [0, 0.25, 0.999999999, 1, 1.5, 58.75, 59, 59.5, 60, 60.25, 61,
           366, 25569, 45351.5729282407, 2958465.999, 12345.678901234]


def main():
    files = []
    for book in (first_book(), second_book()):
        stream = io.BytesIO()
        book.save(stream)
        files.append(stream.getvalue())
    rows = []
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        for which, sheet, header, skip, foot, cols, count in READS:
            frame = pd.read_excel(
                io.BytesIO(files[which]), sheet_name=sheet, header=header,
                skiprows=skip, skipfooter=foot, usecols=cols, nrows=count)
            rows.append((str(which), sheet, str(int(header is not None)),
                         str(skip), str(foot), cols or '',
                         str(-1 if count is None else count), dump(frame)))
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write('{ made by src/excelx_goldens.py from pandas and openpyxl }'
                '\n\nconst\n')
        for i, data in enumerate(files):
            f.write(f'  BOOK_{i} =\n    {pas(data)};\n\n')
        f.write(f'  READS: array[0..{len(rows) - 1}, 0..7] of string = (\n')
        f.write(',\n'.join('    (' + ', '.join(pas(c) for c in row) + ')'
                           for row in rows))
        f.write(');\n\n')
        f.write(f'  FORMATS: array[0..{len(FORMATS) - 1}] of string = (\n')
        f.write(',\n'.join('    ' + pas(c) for c in FORMATS) + ');\n')
        f.write(f'  ARE_DATES: array[0..{len(FORMATS) - 1}] of Boolean = (\n'
                '    ')
        f.write(',\n    '.join(str(is_date_format(c)) for c in FORMATS)
                + ');\n\n')
        f.write(f'  SERIALS: array[0..{len(SERIALS) - 1}] of Double = (\n'
                '    ')
        f.write(',\n    '.join(repr(c) for c in SERIALS) + ');\n')
        f.write(f'  MOMENTS: array[0..{len(SERIALS) - 1}] of string = (\n'
                '    ')
        texts = []
        for c in SERIALS:
            value = from_excel(c)
            if isinstance(value, dt.time):
                value = dt.datetime.combine(dt.date(1899, 12, 30), value)
            texts.append(cell(value))
        f.write(',\n    '.join(pas(c) for c in texts) + ');\n')


if __name__ == '__main__':
    main()
