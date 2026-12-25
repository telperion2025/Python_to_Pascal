"""What jsonschema 4.26.0 finds wrong with a number of documents.

Writes units/extras/JsonSchemaX/jsonschemax_goldens.inc: for each schema
and document the errors as "path | schema path | keyword | message", and
the message of the best match.

Usage: python3.12 src/jsonschemax_goldens.py   (needs jsonschema)
"""

import json
from pathlib import Path

from jsonschema import Draft7Validator, Draft202012Validator, exceptions

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' /
       'JsonSchemaX' / 'jsonschemax_goldens.inc')

IRIS = {
    '$schema': 'https://json-schema.org/draft/2019-09/hyper-schema',
    'title': 'Iris Data Schema',
    'description': 'Schema of Bezdek Iris data',
    'type': 'object',
    'properties': {
        'sepal_length': {'type': 'number',
                         'description': 'Sepal Length in cm'},
        'sepal_width': {'type': 'number', 'description': 'Sepal Width in cm'},
        'petal_length': {'type': 'number',
                         'description': 'Petal Length in cm'},
        'petal_width': {'type': 'number', 'description': 'Petal Width in cm'},
        'species': {'type': 'string', 'description': 'class',
                    'enum': ['Iris-setosa', 'Iris-versicolor',
                             'Iris-virginica']}},
    'required': ['sepal_length', 'sepal_width', 'petal_length',
                 'petal_width']}

FLOWER = {'sepal_length': 5.1, 'sepal_width': 3.5, 'petal_length': 1.4,
          'petal_width': 0.2}

TREE = {'$ref': '#/definitions/node', 'definitions': {
    'node': {'type': 'object', 'required': ['name'], 'properties': {
        'name': {'type': 'string', 'minLength': 1},
        'children': {'type': 'array',
                     'items': {'$ref': '#/definitions/node'}}}},
    'a/b~c%': {'const': 1}}}

IDS = {'$id': 'http://example.com/root.json', 'properties': {
    'a': {'$ref': 'item.json'}, 'b': {'$ref': '#/$defs/x'},
    'c': {'$ref': 'item.json#/$defs/y'}, 'd': {'$ref': '#here'}},
    '$defs': {'x': {'$id': 'item.json', 'type': 'integer', '$defs': {
        'y': {'maxLength': 2}}, 'minimum': 3},
        'z': {'$anchor': 'here', 'type': 'null'}}}

# schema, documents; for both drafts
BOTH = [
    (IRIS, [dict(FLOWER, species='Iris-setosa'), FLOWER,
            dict(FLOWER, species='rose'), dict(FLOWER, petal_width='0.2'),
            {'sepal_length': None, 'species': 3}, []]),
    (TREE, [{'name': 'a', 'children': [{'name': 'b', 'children': []},
                                       {'name': ''}, {'nme': 1}, 7]},
            {'name': 'x', 'children': {}}]),
    (True, [1]), (False, [1, {'a': 'x'}]), ({}, [None]),
    ({'type': ['integer', 'null']}, [1, 1.0, 1.5, None, True, 'x', [], {}]),
    ({'type': 'boolean'}, [0, False]),
    ({'enum': [1, 'a', None, [1], {'b': 2}]},
     [1.0, True, 'a', None, [1.0], {'b': 2}, {'b': 3}, []]),
    ({'const': {'a': [True]}}, [{'a': [True]}, {'a': [1]}]),
    ({'minimum': 1, 'maximum': 2.5}, [0, 1, 2.5, 3, '0', -1e300]),
    ({'exclusiveMinimum': 1, 'exclusiveMaximum': 2}, [1, 1.5, 2, 2.0]),
    ({'multipleOf': 0.01}, [1.23, 0.075, 4.02, 2]),
    ({'multipleOf': 3}, [9, 10, 9.0, 9.5, -3]),
    ({'minLength': 2, 'maxLength': 3}, ['é', 'éé', 'éééé', 5, '']),
    ({'minLength': 1}, ['']), ({'maxLength': 0}, ['x']),
    ({'pattern': '^a+$'}, ['aa', 'ba', 1]),
    ({'pattern': r'\d'}, ["it's 5", "it's"]),
    ({'minItems': 1, 'maxItems': 2}, [[], [1, 2, 3], [1]]),
    ({'minItems': 2}, [[1]]), ({'maxItems': 0}, [[1]]),
    ({'uniqueItems': True}, [[1, 2, 1.0], [1, True], [{'a': 1}, {'a': 1}],
                             ['a', 'b']]),
    ({'uniqueItems': False}, [[1, 1]]),
    ({'items': {'type': 'string'}}, [['a', 1, None], 'x', []]),
    ({'contains': {'const': 2}}, [[1, 2], [1], []]),
    ({'properties': {'a': {'type': 'integer'},
                     'b c': {'type': 'null'}}},
     [{'a': 'x', 'b c': 1}, {}, [1]]),
    ({'patternProperties': {'^x': {'type': 'integer'}, 'y$': {'minimum': 5}},
      'additionalProperties': False},
     [{'x': 'a', 'xy': 3}, {'z': 1}, {'z': 1, 'b': 2}]),
    ({'properties': {'a': {}}, 'additionalProperties': False},
     [{'a': 1}, {'b': 1}, {'c': 1, 'b': 2}]),
    ({'properties': {'a': {}}, 'additionalProperties': {'type': 'string'}},
     [{'a': 1, 'b': 'x'}, {'b': 1}]),
    ({'propertyNames': {'maxLength': 2}}, [{'ab': 1, 'abc': 2}]),
    ({'required': ['a', "b'c"]}, [{'a': 1}, {}, 3]),
    ({'minProperties': 1, 'maxProperties': 2}, [{}, {'a': 1, 'b': 2, 'c': 3}]),
    ({'minProperties': 2}, [{'a': 1}]), ({'maxProperties': 0}, [{'a': 1}]),
    ({'allOf': [{'type': 'integer'}, {'minimum': 5}]}, [3, 'x', 1.5, 6]),
    ({'anyOf': [{'type': 'string'}, {'minimum': 5}]}, [3, 'x', None, 6]),
    ({'anyOf': [{'type': 'string'}, {'type': 'object', 'required': ['k']}]},
     [3, {}]),
    ({'oneOf': [{'type': 'integer'}, {'minimum': 5}, {'const': 7}]},
     [3, 5.5, 6, 7, 1.5]),
    ({'properties': {'v': {'anyOf': [
        {'type': 'array', 'items': {'type': 'integer'}},
        {'type': 'string', 'maxLength': 2}]}}},
     [{'v': [1, 'a']}, {'v': 'abc'}, {'v': None}]),
    ({'not': {'type': 'string'}}, ['x', 1]),
    ({'if': {'properties': {'c': {'const': 'us'}}},
      'then': {'required': ['zip']}, 'else': {'required': ['code']}},
     [{'c': 'us'}, {'c': 'de'}, {'c': 'de', 'code': 1}]),
    ({'if': {'type': 'string'}}, ['x', 1]),
    ({'$ref': '#/definitions/a~1b~0c%25', **{'definitions': TREE[
        'definitions']}}, [1, 2]),
    ({'type': 'object', 'format': 'nothing', 'unknown': 5}, [{}]),
]

FORMATS = [
    ({'format': 'date'}, ['2024-02-29', '2023-02-29', '20240229', 5]),
    ({'format': 'email'}, ['a@b', 'ab']),
    ({'format': 'ipv4'}, ['127.0.0.1', '127.0.0.300', '1.2.3']),
    ({'format': 'ipv6'}, ['::1', '1::2::3', 'fe80::1%eth0']),
    ({'format': 'regex'}, ['a+', '(', '[']),
    ({'format': 'uuid'}, ['2eb8aa08-aa98-11ea-b4aa-73b441d16380',
                          '2eb8aa08aa9811eab4aa73b441d16380', 'x']),
    ({'format': 'weekday'}, ['x']),
]

SEVEN = [
    ({'items': [{'type': 'integer'}, {'type': 'string'}],
      'additionalItems': False}, [[1, 'a'], ['a', 1], [1, 'a', 2, 3], [1]]),
    ({'items': [{}], 'additionalItems': {'type': 'null'}},
     [[1, None], [1, 2]]),
    ({'items': {}, 'additionalItems': False}, [[1, 2]]),
    ({'dependencies': {'a': ['b', 'c'], 'd': {'required': ['e']}}},
     [{'a': 1}, {'a': 1, 'b': 1, 'c': 1}, {'d': 1}, {}]),
    ({'$ref': '#/definitions/x', 'type': 'string',
      'definitions': {'x': {'type': 'integer'}}}, [1, 'a']),
    ({'items': {'$ref': '#foo'}, 'definitions': {
        'x': {'$id': '#foo', 'type': 'integer'}}}, [[1, 'a']]),
]

TWENTY = [
    (IDS, [{'a': 5, 'b': 4, 'c': 'xy', 'd': None},
           {'a': 1, 'b': 'x', 'c': 'xyz', 'd': 0}]),
    ({'prefixItems': [{'type': 'integer'}, {'type': 'string'}],
      'items': False}, [[1, 'a'], ['a', 1], [1, 'a', 2], [1, 'a', 2, 3]]),
    ({'prefixItems': [{}], 'items': False}, [[1, 2]]),
    ({'items': False}, [[1], [1, 2], []]),
    ({'prefixItems': [{}], 'items': {'type': 'null'}}, [[1, None], [1, 2]]),
    ({'contains': {'type': 'integer'}, 'minContains': 2, 'maxContains': 3},
     [[1], [1, 2], [1, 2, 3, 4], ['a']]),
    ({'contains': {'type': 'integer'}, 'minContains': 0}, [[], ['a']]),
    ({'dependentRequired': {'a': ['b', 'c']},
      'dependentSchemas': {'d': {'required': ['e']}}},
     [{'a': 1}, {'d': 1}, {}]),
    ({'$ref': '#/$defs/x', 'maximum': 5, '$defs': {'x': {
        'type': 'integer'}}}, [1, 'a', 7]),
    ({'allOf': [{'properties': {'a': {}}}], 'properties': {'b': {}},
      'patternProperties': {'^p': {}}, 'unevaluatedProperties': False},
     [{'a': 1, 'b': 1, 'p1': 1}, {'z': 1, 'a': 1}, {'z': 1, 'c': 1}]),
    ({'if': {'required': ['a']}, 'then': {'properties': {'a': {}, 'b': {}}},
      'else': {'properties': {'c': {}}},
      'unevaluatedProperties': {'type': 'string'}},
     [{'a': 1, 'b': 2}, {'b': 2}, {'c': 3}, {'c': 3, 'd': 'x', 'e': 0}]),
    ({'prefixItems': [{}], 'anyOf': [{'prefixItems': [{}, {'const': 2}]}, {}],
      'contains': {'const': 9}, 'unevaluatedItems': False},
     [[1, 2, 9], [1, 3, 9], [1, 2, 3, 9, 4]]),
    ({'$dynamicRef': '#n', '$defs': {'x': {
        '$dynamicAnchor': 'n', 'type': 'integer'}}}, [1, 'a']),
]


def path(steps):
    return '/'.join(str(step) for step in steps)


def record(rows, validator, formats, cases):
    for schema, instances in cases:
        kwargs = {'format_checker': validator.FORMAT_CHECKER} if formats \
            else {}
        check = validator(schema, **kwargs)
        for instance in instances:
            errors = list(check.iter_errors(instance))
            best = exceptions.best_match(errors)
            text = '\n'.join(
                f'{e.json_path} | {path(e.schema_path)} | '
                f'{e.validator or ""} | {e.message}' for e in errors)
            rows.append((
                str(validator is Draft7Validator), str(formats),
                json.dumps(schema, ensure_ascii=False),
                json.dumps(instance, ensure_ascii=False), text,
                best.message if best else ''))


def main():
    rows = []
    for validator in (Draft7Validator, Draft202012Validator):
        record(rows, validator, False, BOTH)
        record(rows, validator, True, FORMATS)
    record(rows, Draft7Validator, False, SEVEN)
    record(rows, Draft202012Validator, False, TWENTY)
    out = ['{ What jsonschema 4.26.0 says. Written by '
           'src/jsonschemax_goldens.py. }', '', 'type',
           '  TSchemaGolden = record', '    Seven, Formats: Boolean;',
           '    Schema, Instance, Errors, Best: string;', '  end;', '',
           'const',
           f'  SCHEMA_GOLDENS: array[0..{len(rows) - 1}] of TSchemaGolden = (']
    out.append(',\n'.join(
        f'    (Seven: {s}; Formats: {f};\n     Schema: {pas(a)};\n'
        f'     Instance: {pas(b)};\n     Errors: {pas(c)};\n'
        f'     Best: {pas(d)})' for s, f, a, b, c, d in rows) + ');')
    OUT.write_text('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
