"""What pydantic 2.14 makes of a number of values, for test_DataModels.pas.

Writes units/extras/DataModels/datamodels_goldens.inc: for types with JSON
values repr() of the result or the text of the error, and for a model the
results, errors, JSON texts and JSON Schema.

Usage: python3.12 src/datamodels_goldens.py   (needs pydantic)
"""

import datetime
import json
from enum import StrEnum
from pathlib import Path
from typing import Annotated, Any, Dict, List, Literal, Optional

from pydantic import (AfterValidator, BaseModel, ConfigDict, Field,
                      TypeAdapter, ValidationError, model_validator)

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' /
       'DataModels' / 'datamodels_goldens.inc')


class Level(StrEnum):
    DEBUG = 'DEBUG'
    INFO = 'INFO'
    WARN = 'W'


class Point(BaseModel):
    x: float
    y: float = 0.0


class Entry(BaseModel):
    model_config = ConfigDict(extra='forbid')
    date: datetime.datetime
    day: datetime.date = Field(datetime.date(2024, 1, 2),
                               description='A day')
    t: Optional[datetime.time] = None
    level: Level
    lit: Literal['a', 'b'] = 'a'
    module: Annotated[str, Field(pattern=r'^\w+$', min_length=2,
                                 max_length=5)]
    n: Annotated[int, Field(ge=1, lt=10, multiple_of=2)] = 2
    f: Annotated[float, Field(gt=0, le=2.5)] = 1.0
    pts: List[Point] = []
    tags: Annotated[List[str], Field(min_length=1, max_length=2)] = ['q']
    m: Dict[str, int] = {}
    p: Optional[Point] = None
    b: bool = True
    x: Any = None
    high_low: Annotated[str, Field(validation_alias='High/Low')]
    some_text1_here: str = Field('é"\n', title='Text')


def in_daylight(value):
    assert datetime.time(10) <= value <= datetime.time(17), 'dark'
    return value


def not_negative(value):
    if value < 0:
        raise ValueError('negative')
    return value


class Tide(BaseModel):
    time: Annotated[datetime.time, AfterValidator(in_daylight)]
    height: Annotated[float, AfterValidator(not_negative)]

    @model_validator(mode='after')
    def together(self):
        if self.height > 5:
            raise ValueError('too high')
        return self


DATES = ['2024-01-05', '2024-1-5', '2024/01/05', '', '2024-13-01',
         '2024-02-30', '2024-01-05T00:00:00', '2024-01-05T01:00:00',
         '20240105', '1704067200', '1704067201', 1704067200, 1704067201, 1.5,
         True, None, 'x', '2024-01-05x', '2024-01-05T', '  2024-01-05 ',
         259200, -86400, '2024-01', '202a-01-01', '2024-a1-01', '2024-01-a1',
         [], {}, '2024-01-05T00:00:00Z', '2024-01x05', '2024-00-05',
         '2024-01-05T00:00+aa:00', '2024-01-05T00:00+01:60',
         '2024-01-05T00:00+24:00', '2024-01-05T00-00', '2024-01-05T00:00:00.',
         '2024-01-05T00:00:00x', '2024-01-05T00:0', '2024-01-05T00:61',
         '2024-01-05T00:00:61', '2024-01-05T00:00:1']

CASES = [
    ('StrType', str, ['a', 1, None, True, '', 'é\'', ["x"], 1.5]),
    ('IntType', int, [1, 1.0, 1.5, '1', ' 1 ', '1.0', '1.5', 'a', '', True,
                      None, '1_000', '+5', '-3', '1e3', [], '0005', '--1',
                      '1__0', '_1', '1_', '1.', '.0', '+', '1.0_0',
                      9223372036854775807, -5.0]),
    ('FloatType', float, [1, 1.5, '1.5', ' 2 ', 'x', '', True, None, 'nan',
                          'inf', '1_0.5', '1e3', '.5', '5.', [], '0x10',
                          'infinity', '-Inf', '1e', '1e+2', '.', '-', '1E5',
                          '1.5.2', '+nan']),
    ('BoolType', bool, [True, 1, 0, 2, 1.0, 0.5, 2.0, 'yes', 'No', 'TRUE',
                        'on', 'x', '', None, 't', 'F', [], ' yes', '1.0']),
    ('DateType', datetime.date, DATES),
    ('DateTimeType', datetime.datetime, DATES + [
        '2024-01-05T10:11:12', '2024-01-05 10:11',
        '2024-01-05T10:11:12.123456789Z', '2024-01-05T10:11:12+02:00',
        '2024-01-05t10:11:12-0130', '2024-01-05_10:11:12',
        '2024-01-05T25:00:00', '2016-06-15 17:57:54,715', 1704067200.5,
        1704067200123, '1704067200.25', '2024-01-05T10:11:12z',
        '2024-01-05X10:11', -0.5]),
    ('TimeType', datetime.time, [
        '04:30', '19:57:01', '10:11:12.5', '10:11Z', '10:11+01:00', '25:00',
        '', '1:30', 3600, 3600.5, -1, 86400, '3600', None, True, '10:60',
        '4:30pm', '10-30', '10:30x', '10:30:', '10:30:5', '10:30:61',
        '10:30:10.', '10:30+1', '10:30+25:00', '10:30+10:60', '1a:30',
        '10:3a', '10:30-05:00', '2024-01-05T10:30']),
    ('EnumOf(\'Level\', [\'DEBUG\', \'INFO\', \'W\'], [\'DEBUG\', '
     '\'INFO\', \'WARN\'])', Level, ['INFO', 'W', 'WARN', 'info', 1, None]),
    ('LiteralOf([\'x\'])', Literal['x'], ['x', 'y', None]),
    ('LiteralOf([\'x\', \'y\'\'\', \'z\'])', Literal['x', "y'", 'z'],
     ["y'", 'yy', 5]),
    ('ListOf(DataModels.IntType)', List[int],
     [[1, '2'], 'ab', {'a': 1}, [1, 'x', None], None, []]),
    ('DictOf(DataModels.IntType)', Dict[str, int],
     [{'a': '1'}, {'a': 'x', 'b': None}, [1], None, {}]),
    ('OptionalOf(DataModels.IntType)', Optional[int], [None, 'x', '5']),
    ('ListOf(DataModels.DictOf(DataModels.OptionalOf('
     'DataModels.FloatType)))', List[Dict[str, Optional[float]]],
     [[{'a': 1, 'b': None}], [{'a': 1}, {'c': 'q'}, 3]]),
    ('FloatType.MultipleOf(0.1)', Annotated[float, Field(multiple_of=0.1)],
     [0.3, 1.25, 7]),
    ('FloatType.Lt(2).Ge(1.5)', Annotated[float, Field(lt=2, ge=1.5)],
     [1.5, 2, 1.4, '3']),
    ('IntType.Gt(3).Le(7)', Annotated[int, Field(gt=3, le=7)],
     [3, 7, 8, '4']),
    ('StrType.MinLength(1).MaxLength(3)',
     Annotated[str, Field(min_length=1, max_length=3)],
     ['', 'éééé', 'abc']),
    ('StrType.MinLength(2)', Annotated[str, Field(min_length=2)], ['é']),
    ('DictOf(DataModels.IntType).MinLength(2)',
     Annotated[Dict[str, int], Field(min_length=2)], [{'a': 1}]),
    ('ListOf(DataModels.IntType).MaxLength(1)',
     Annotated[List[int], Field(max_length=1)], [[1, 2], [1]]),
]

GOOD = {'date': '2024-01-02T03:04:05.5Z', 'level': 'INFO', 'module': 'abc',
        'High/Low': 'H'}

ENTRIES = [
    GOOD,
    dict(GOOD, pts=[{'x': 1}, {'x': '1e300', 'y': 1e-5}],
         p={'x': 2, 'y': '3'}, m={'k': 1}, t='01:02:03.25+05:30', b='no',
         x=[1, None, {'q': 2.5}], n=8, f='1e-7', tags=[]),
    dict(GOOD, pts=[{'x': 1}, {'x': 1e15, 'y': 1.5e-4}],
         p={'x': 2, 'y': '3'}, m={'k': 1}, t='01:02:03.25+05:30', b='no',
         x=[1, None, {'q': 2.5}], n=8, f='1e-2', tags=['1', 'é'],
         date='2024-06-01 10:00-03:30', day='2020-02-29'),
    {},
    {'date': 'x', 'level': 'z', 'lit': 'c', 'module': 'a b c d e f', 'n': 0,
     'f': 0, 'pts': [{'y': 1}, 3], 'tags': [], 'm': {'a': 'b'}, 'p': 5,
     'bad': 1, 'high_low': 'x', 't': 'é' * 60},
    dict(GOOD, module='a!', n=11, f=3, tags=[1, '2', '3']),
    dict(GOOD, n=3, tags=['1', '2', '3'], **{'High/Low': None}),
    'x', None, [GOOD],
]

TIDES = [{'time': '11:00', 'height': 1.5}, {'time': '09:00', 'height': -1},
         {'time': '11:00', 'height': 9}, {'time': 'x', 'height': 9}]


def message(error):
    return '\n'.join(line for line in str(error).split('\n')
                     if 'errors.pydantic.dev' not in line)


def attempt(check, value):
    try:
        return repr(check(value))
    except ValidationError as error:
        return message(error)


def array(name, kind, values):
    return [f'  {name}: array[0..{len(values) - 1}] of {kind} = (',
            ',\n'.join('    ' + v for v in values) + ');', '']


def text(value):
    return pas(json.dumps(value, ensure_ascii=False))


def main():
    out = ['{ What pydantic 2.14.4 says. Written by '
           'src/datamodels_goldens.py. }', '', 'const']
    # names of the root of an error differ for each type: only the rest
    values, results, kinds, schemas = [], [], [], []
    for number, (name, kind, cases) in enumerate(CASES):
        adapter = TypeAdapter(kind)
        schemas.append(pas(json.dumps(adapter.json_schema())))
        for value in cases:
            result = attempt(adapter.validate_python, value)
            if 'validation error' in result.split('\n')[0]:
                head, _, rest = result.partition('\n')
                result = head.split(' for ')[0] + '\n' + rest
            kinds.append(str(number))
            values.append(text(value))
            results.append(pas(result))
    out += array('CASE_KINDS', 'Integer', kinds)
    out += array('CASE_VALUES', 'string', values)
    out += array('CASE_RESULTS', 'string', results)
    out += array('KIND_SCHEMAS', 'string', schemas)
    out += array('ENTRIES', 'string', [text(v) for v in ENTRIES])
    out += array('ENTRY_RESULTS', 'string',
                 [pas(attempt(Entry.model_validate, v)) for v in ENTRIES])
    dumps = []
    for value in ENTRIES:
        try:
            dumps.append(Entry.model_validate(value).model_dump_json())
        except ValidationError:
            dumps.append('')
    out += array('ENTRY_DUMPS', 'string', [pas(v) for v in dumps])
    out += array('TIDES', 'string', [text(v) for v in TIDES])
    out += array('TIDE_RESULTS', 'string',
                 [pas(attempt(Tide.model_validate, v)) for v in TIDES])
    pretty = Entry.model_validate(ENTRIES[2]).model_dump_json(indent=2)
    out += ['  ENTRY_PRETTY = ' + pas(pretty) + ';', '',
            '  ENTRY_SCHEMA = ' +
            pas(json.dumps(Entry.model_json_schema(), ensure_ascii=False)) +
            ';']
    OUT.write_text('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
