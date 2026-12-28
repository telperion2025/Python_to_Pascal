"""Files that pyarrow and pandas wrote, with what is in them.

Writes units/fpc/Arrow/arrow_goldens.inc for test_Arrow.pas: each file in
base64, then its schema and its table as text (see `dump`).

Usage: python3.12 src/arrow_goldens.py   (needs pyarrow and pandas)
"""

import base64
import datetime as dt
import decimal
import io
from pathlib import Path

import numpy as np
import pandas as pd
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.feather as feather

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' / 'Arrow' /
       'arrow_goldens.inc')
SEP = '\x1f'
PER_SECOND = {'s': 1, 'ms': 10**3, 'us': 10**6, 'ns': 10**9}


def micros(number, unit):
    return number * 10**6 // PER_SECOND[unit]


def cells(column):
    """The kind of the column in the unit Tables, and its cells."""
    kind = column.type
    if pa.types.is_dictionary(kind):
        chunks = column.chunks
        names = []
        for chunk in chunks:
            for value in cells(pa.chunked_array([chunk.dictionary]))[1:]:
                if value not in names and value != '~':
                    names.append(value)
        texts = cells(column.cast(kind.value_type))[1:]
        return ['ordered' if kind.ordered else 'category',
                '|'.join(names), *texts]
    values = column.to_pylist() if not (
        pa.types.is_timestamp(kind) or pa.types.is_time(kind)
        or pa.types.is_duration(kind) or pa.types.is_date(kind)) else None
    if values is None:
        wide = pa.int32() if kind.bit_width == 32 else pa.int64()
        raw = column.cast(wide).to_pylist()
        if pa.types.is_date32(kind):
            numbers = [None if v is None else v * 86400 * 10**6 for v in raw]
        else:
            unit = 'ms' if pa.types.is_date64(kind) else kind.unit
            numbers = [None if v is None else micros(v, unit) for v in raw]
        name = 'duration' if (pa.types.is_time(kind) or
                              pa.types.is_duration(kind)) else 'date'
        return [name, *['~' if n is None else str(n) for n in numbers]]
    if pa.types.is_boolean(kind):
        return ['bool', *['~' if v is None else str(int(v)) for v in values]]
    if pa.types.is_integer(kind):
        return ['int', *['~' if v is None else str(v) for v in values]]
    if pa.types.is_floating(kind) or pa.types.is_decimal(kind):
        return ['float', *['~' if v is None or v != v else repr(float(v))
                           for v in values]]
    return ['text', *['~' if v is None else
                      v.decode('latin-1') if isinstance(v, bytes) else v
                      for v in values]]


def flat_columns(table):
    """The columns with those in structs, as outer.inner."""
    for name, column in zip(table.column_names, table.columns):
        if pa.types.is_struct(column.type):
            inner = pa.table(column.flatten(),
                             names=[f'{name}.{f.name}' for f in column.type])
            yield from flat_columns(inner)
        else:
            yield name, column


def dump(table):
    """One line for each column: name, kind, cells; before it the rows."""
    lines = [str(table.num_rows)]
    for name, column in flat_columns(table):
        lines.append(SEP.join(['column', name, *cells(column)]))
    return '\n'.join(lines)


def types_table():
    """Every type that a column of a table can hold."""
    when = [dt.datetime(2017, 9, 1, 13, 5, 59, 250000), None,
            dt.datetime(1960, 1, 1, 0, 0, 1), dt.datetime(2038, 1, 19)]
    days = [dt.date(1980, 5, 17), dt.date(1899, 12, 31), None,
            dt.date(2024, 2, 29)]
    clock = [dt.time(0, 0), dt.time(23, 59, 59), None, dt.time(7, 30)]
    spans = [dt.timedelta(hours=7.5), None, dt.timedelta(0),
             dt.timedelta(days=-3)]
    money = [decimal.Decimal('123.45'), None, decimal.Decimal('-0.01'),
             decimal.Decimal('99999.99')]
    texts = ['Maine', 'Ångström', None, '']
    columns = {}
    for bits in (8, 16, 32, 64):
        top = 2**(bits - 1)
        # the lowest of 64 bits is what the unit Tables has for "missing"
        columns[f'int{bits}'] = pa.array([1, -top + (bits == 64), None,
                                          top - 1], pa.type_for_alias(f'int{bits}'))
        columns[f'uint{bits}'] = pa.array([1, 0, None, min(2 * top - 1,
                                                           2**63 - 1)],
                                          pa.type_for_alias(f'uint{bits}'))
    columns['half'] = pa.array(np.array([1.5, -0.0, 6.1e-05, 65504.0],
                                        dtype=np.float16))
    columns['small'] = pa.array(np.array([6e-08, 1e-05, np.inf, np.nan],
                                         dtype=np.float16))
    columns['float'] = pa.array([0.1, None, -1e30, float('inf')],
                                pa.float32())
    columns['double'] = pa.array([0.1, None, float('nan'), -1e300])
    columns['full'] = pa.array([1.0, 2.0, 3.0, 4.5])
    columns['bool'] = pa.array([True, False, None, True])
    for name, kind in (('string', pa.string()), ('large', pa.large_string())):
        columns[name] = pa.array(texts, kind)
    columns['binary'] = pa.array([b'\x01ab', b'', None, b'z'], pa.binary())
    columns['fixed'] = pa.array([b'abc', b'def', None, b'ghi'], pa.binary(3))
    for size in (32, 64, 128, 256):
        kind = getattr(pa, f'decimal{size}')
        columns[f'money{size}'] = pa.array(money, kind(9, 2))
    columns['huge'] = pa.array([decimal.Decimal(2)**100, None,
                                -decimal.Decimal(2)**90, 0],
                               pa.decimal128(38, 0))
    columns['day'] = pa.array(days, pa.date32())
    columns['daymilli'] = pa.array(days, pa.date64())
    for unit in ('s', 'ms'):
        columns[f'clock_{unit}'] = pa.array(clock, pa.time32(unit))
    for unit in ('us', 'ns'):
        columns[f'clock_{unit}'] = pa.array(clock, pa.time64(unit))
    for unit in ('s', 'ms', 'us', 'ns'):
        cut = [w and w.replace(microsecond=0) for w in when]
        columns[f'when_{unit}'] = pa.array(cut if unit == 's' else when,
                                           pa.timestamp(unit))
        columns[f'span_{unit}'] = pa.array(spans, pa.duration(unit))
    columns['nano'] = pa.array([-1, 1999, None, -1000], pa.timestamp('ns'))
    columns['zone'] = pa.array(when, pa.timestamp('us', 'Europe/Oslo'))
    columns['nothing'] = pa.nulls(4)
    columns['gender'] = pa.array(['Male', None, 'Female', 'Male']
                                 ).dictionary_encode()
    columns['health'] = pa.DictionaryArray.from_arrays(
        pa.array([2, 0, None, 1], pa.int8()), ['Poor', 'Fair', 'Good'],
        ordered=True)
    columns['numbers'] = pa.DictionaryArray.from_arrays(
        pa.array([1, 0, 1, None], pa.uint16()), pa.array([10, 25]))
    columns['place'] = pa.array(
        [{'x': 1, 'y': {'z': 'a'}}, None, {'x': None, 'y': None},
         {'x': 4, 'y': {'z': None}}],
        pa.struct([('x', pa.int32()), ('y', pa.struct([('z', pa.string())]))]))
    return pa.table(columns)


def nested_table():
    """Columns that a table cannot hold, among some that it can."""
    lists = [[1, 2], None, [], [3]]
    return pa.table({
        'first': pa.array([1, 2, 3, 4]),
        'list': pa.array(lists),
        'view': pa.array(['short', 'a text of more than twelve bytes', None,
                          'and another one of that kind'], pa.string_view()),
        'large': pa.array(lists, pa.large_list(pa.int8())),
        'pairs': pa.array([[1, 2], None, [3, 4], [5, 6]],
                          pa.list_(pa.int64(), 2)),
        'map': pa.array([[('a', 1)], None, [], [('b', 2), ('c', 3)]],
                        pa.map_(pa.string(), pa.int64())),
        'union': pa.UnionArray.from_sparse(
            pa.array([0, 1, 0, 1], pa.int8()),
            [pa.array([1, 2, 3, 4]), pa.array(['a', 'b', 'c', 'd'])]),
        'dense': pa.UnionArray.from_dense(
            pa.array([0, 1, 0, 1], pa.int8()), pa.array([0, 0, 1, 1],
                                                        pa.int32()),
            [pa.array([1, 2]), pa.array(['a', 'b'])]),
        'runs': pc.run_end_encode(pa.array([1, 1, 2, 2])),
        'view2': pa.array([None, 'x' * 13, 'y', 'z' * 40], pa.string_view()),
        'last': pa.array(['a', 'b', None, 'd'])})


def feather_bytes(table, **options):
    out = io.BytesIO()
    feather.write_feather(table, out, **options)
    return out.getvalue()


def ipc_bytes(table, stream=False, **options):
    out = io.BytesIO()
    make = pa.ipc.new_stream if stream else pa.ipc.new_file
    with make(out, table.schema,
              options=pa.ipc.IpcWriteOptions(**options)) as writer:
        writer.write_table(table)
    return out.getvalue()


def emit(out, title, data, table, columns=None):
    start = pa.ipc.open_file if data[:6] == b'ARROW1' else pa.ipc.open_stream
    schema = '\n'.join(f'{f.name}: {f.type}' for f in start(data).schema)
    out.append(f"  OpenFile('{title}',\n    "
               f"{pas(base64.b64encode(data).decode())});")
    if table.num_columns and 'union' not in table.column_names:
        out.append(f'  CheckSchema(\n    {pas(schema)});')
    if columns:
        table = table.select(columns)
    out.append(f"  CheckFile({pas(','.join(columns or []))},\n"
               f'    {pas(dump(table))});')


def main():
    out = ['{ Generated by src/arrow_goldens.py; do not edit. }', '',
           'procedure AllFiles;', 'begin']
    types = types_table()
    emit(out, 'plain', feather_bytes(types, compression='uncompressed'),
         types)
    emit(out, 'packed', feather_bytes(types), types)
    emit(out, 'stream', ipc_bytes(types, True), types)
    emit(out, 'old', ipc_bytes(types, use_legacy_format=True), types)
    empty = types.slice(0, 0)
    data = feather_bytes(empty)
    emit(out, 'empty', data, feather.read_table(io.BytesIO(data)))
    nested = nested_table()
    emit(out, 'nested', ipc_bytes(nested), nested,
         ['last', 'view', 'first', 'view2'])
    # several batches, long enough to be compressed
    count = 3000
    long = pa.table({
        'n': pa.array(range(count)),
        'part': pa.array([None if i % 7 == 0 else i // 5
                          for i in range(count)]),
        'word': pa.array([None if i % 11 == 0 else 'word %d' % (i % 50)
                          for i in range(count)])})
    small = long.slice(0, 40)
    emit(out, 'batches', feather_bytes(small, chunksize=16), small)
    parts = [pa.array(texts).dictionary_encode() for texts in
             (['a', 'b', None], ['c', 'a', 'a'], ['b', 'd', 'c'])]
    changing = pa.table({'c': pa.chunked_array(parts)})
    emit(out, 'changing', ipc_bytes(changing, True), changing)
    parts = [pa.DictionaryArray.from_arrays(pa.array(codes), words) for
             codes, words in (([0, 1], ['a', 'b']), ([2, 1], ['a', 'b', 'c']),
                              ([3, None], ['a', 'b', 'c', 'd']))]
    growing = pa.table({'c': pa.chunked_array(parts)})
    emit(out, 'growing', ipc_bytes(growing, emit_dictionary_deltas=True),
         growing)
    frame = pd.DataFrame({
        'stationid': ['USS0010K01S', 'CI000085406', None],
        'avgtemp': [5.27, np.nan, 18.04],
        'month': pd.to_datetime(['2000-04-01', None, '1940-05-01']),
        'country': pd.Categorical(['United States', 'Chile', 'Chile'])})
    data = io.BytesIO()
    frame.to_feather(data)
    emit(out, 'pandas', data.getvalue(), feather.read_table(
        io.BytesIO(data.getvalue())))
    emit(out, 'zstd', feather_bytes(small, compression='zstd'), small)
    emit(out, 'zstd types', feather_bytes(types, compression='zstd'), types)
    out += ['end;', '']
    OUT.write_text('\n'.join(out), encoding='utf-8')


if __name__ == '__main__':
    main()
