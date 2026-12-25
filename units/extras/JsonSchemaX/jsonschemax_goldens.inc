{ What jsonschema 4.26.0 says. Written by src/jsonschemax_goldens.py. }

type
  TSchemaGolden = record
    Seven, Formats: Boolean;
    Schema, Instance, Errors, Best: string;
  end;

const
  SCHEMA_GOLDENS: array[0..339] of TSchemaGolden = (
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2, "species": "Iris-setosa"}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2, "species": "rose"}';
     Errors: '$.species | properties/species/enum | enum | ''rose'' is not one o' +
    'f [''Iris-setosa'', ''Iris-versicolor'', ''Iris-virginica'']';
     Best: '''rose'' is not one of [''Iris-setosa'', ''Iris-versicolor'', ''Ir' +
    'is-virginica'']'),
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": "0.2"}';
     Errors: '$.petal_width | properties/petal_width/type | type | ''0.2'' is no' +
    't of type ''number''';
     Best: '''0.2'' is not of type ''number'''),
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": null, "species": 3}';
     Errors: '$.sepal_length | properties/sepal_length/type | type | None is not' +
    ' of type ''number'''#10'$.species | properties/species/type | type' +
    ' | 3 is not of type ''string'''#10'$.species | properties/species/' +
    'enum | enum | 3 is not one of [''Iris-setosa'', ''Iris-versicolor''' +
    ', ''Iris-virginica'']'#10'$ | required | required | ''sepal_width''' +
    ' is a required property'#10'$ | required | required | ''petal_leng' +
    'th'' is a required property'#10'$ | required | required | ''petal_' +
    'width'' is a required property';
     Best: '''sepal_width'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '[]';
     Errors: '$ | type | type | [] is not of type ''object''';
     Best: '[] is not of type ''object'''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/node", "definitions": {"node": {"type": "o' +
    'bject", "required": ["name"], "properties": {"name": {"type": "str' +
    'ing", "minLength": 1}, "children": {"type": "array", "items": {"$r' +
    'ef": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '{"name": "a", "children": [{"name": "b", "children": []}, {"name":' +
    ' ""}, {"nme": 1}, 7]}';
     Errors: '$.children[1].name | properties/children/items/properties/name/min' +
    'Length | minLength | '''' should be non-empty'#10'$.children[2] | ' +
    'properties/children/items/required | required | ''name'' is a requ' +
    'ired property'#10'$.children[3] | properties/children/items/type |' +
    ' type | 7 is not of type ''object''';
     Best: '7 is not of type ''object'''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/node", "definitions": {"node": {"type": "o' +
    'bject", "required": ["name"], "properties": {"name": {"type": "str' +
    'ing", "minLength": 1}, "children": {"type": "array", "items": {"$r' +
    'ef": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '{"name": "x", "children": {}}';
     Errors: '$.children | properties/children/type | type | {} is not of type ''' +
    'array''';
     Best: '{} is not of type ''array'''),
    (Seven: True; Formats: False;
     Schema: 'true';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: 'false';
     Instance: '1';
     Errors: '$ |  |  | False schema does not allow 1';
     Best: 'False schema does not allow 1'),
    (Seven: True; Formats: False;
     Schema: 'false';
     Instance: '{"a": "x"}';
     Errors: '$ |  |  | False schema does not allow {''a'': ''x''}';
     Best: 'False schema does not allow {''a'': ''x''}'),
    (Seven: True; Formats: False;
     Schema: '{}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1.0';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1.5';
     Errors: '$ | type | type | 1.5 is not of type ''integer'', ''null''';
     Best: '1.5 is not of type ''integer'', ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: 'true';
     Errors: '$ | type | type | True is not of type ''integer'', ''null''';
     Best: 'True is not of type ''integer'', ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '"x"';
     Errors: '$ | type | type | ''x'' is not of type ''integer'', ''null''';
     Best: '''x'' is not of type ''integer'', ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '[]';
     Errors: '$ | type | type | [] is not of type ''integer'', ''null''';
     Best: '[] is not of type ''integer'', ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '{}';
     Errors: '$ | type | type | {} is not of type ''integer'', ''null''';
     Best: '{} is not of type ''integer'', ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"type": "boolean"}';
     Instance: '0';
     Errors: '$ | type | type | 0 is not of type ''boolean''';
     Best: '0 is not of type ''boolean'''),
    (Seven: True; Formats: False;
     Schema: '{"type": "boolean"}';
     Instance: 'false';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '1.0';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: 'true';
     Errors: '$ | enum | enum | True is not one of [1, ''a'', None, [1], {''b'':' +
    ' 2}]';
     Best: 'True is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '"a"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '[1.0]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '{"b": 2}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '{"b": 3}';
     Errors: '$ | enum | enum | {''b'': 3} is not one of [1, ''a'', None, [1], {' +
    '''b'': 2}]';
     Best: '{''b'': 3} is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: True; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '[]';
     Errors: '$ | enum | enum | [] is not one of [1, ''a'', None, [1], {''b'': 2' +
    '}]';
     Best: '[] is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: True; Formats: False;
     Schema: '{"const": {"a": [true]}}';
     Instance: '{"a": [true]}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"const": {"a": [true]}}';
     Instance: '{"a": [1]}';
     Errors: '$ | const | const | {''a'': [True]} was expected';
     Best: '{''a'': [True]} was expected'),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '0';
     Errors: '$ | minimum | minimum | 0 is less than the minimum of 1';
     Best: '0 is less than the minimum of 1'),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '2.5';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '3';
     Errors: '$ | maximum | maximum | 3 is greater than the maximum of 2.5';
     Best: '3 is greater than the maximum of 2.5'),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '"0"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '-1e+300';
     Errors: '$ | minimum | minimum | -1e+300 is less than the minimum of 1';
     Best: '-1e+300 is less than the minimum of 1'),
    (Seven: True; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '1';
     Errors: '$ | exclusiveMinimum | exclusiveMinimum | 1 is less than or equal ' +
    'to the minimum of 1';
     Best: '1 is less than or equal to the minimum of 1'),
    (Seven: True; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '1.5';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '2';
     Errors: '$ | exclusiveMaximum | exclusiveMaximum | 2 is greater than or equ' +
    'al to the maximum of 2';
     Best: '2 is greater than or equal to the maximum of 2'),
    (Seven: True; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '2.0';
     Errors: '$ | exclusiveMaximum | exclusiveMaximum | 2.0 is greater than or e' +
    'qual to the maximum of 2';
     Best: '2.0 is greater than or equal to the maximum of 2'),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '1.23';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '0.075';
     Errors: '$ | multipleOf | multipleOf | 0.075 is not a multiple of 0.01';
     Best: '0.075 is not a multiple of 0.01'),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '4.02';
     Errors: '$ | multipleOf | multipleOf | 4.02 is not a multiple of 0.01';
     Best: '4.02 is not a multiple of 0.01'),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '2';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '10';
     Errors: '$ | multipleOf | multipleOf | 10 is not a multiple of 3';
     Best: '10 is not a multiple of 3'),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9.0';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9.5';
     Errors: '$ | multipleOf | multipleOf | 9.5 is not a multiple of 3';
     Best: '9.5 is not a multiple of 3'),
    (Seven: True; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '-3';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169'"';
     Errors: '$ | minLength | minLength | '''#195#169''' is too short';
     Best: ''''#195#169''' is too short'),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169#195#169'"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169#195#169#195#169#195#169'"';
     Errors: '$ | maxLength | maxLength | '''#195#169#195#169#195#169#195#169'''' +
    ' is too long';
     Best: ''''#195#169#195#169#195#169#195#169''' is too long'),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '5';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '""';
     Errors: '$ | minLength | minLength | '''' is too short';
     Best: ''''' is too short'),
    (Seven: True; Formats: False;
     Schema: '{"minLength": 1}';
     Instance: '""';
     Errors: '$ | minLength | minLength | '''' should be non-empty';
     Best: ''''' should be non-empty'),
    (Seven: True; Formats: False;
     Schema: '{"maxLength": 0}';
     Instance: '"x"';
     Errors: '$ | maxLength | maxLength | ''x'' is expected to be empty';
     Best: '''x'' is expected to be empty'),
    (Seven: True; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '"aa"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '"ba"';
     Errors: '$ | pattern | pattern | ''ba'' does not match ''^a+$''';
     Best: '''ba'' does not match ''^a+$'''),
    (Seven: True; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"pattern": "\\d"}';
     Instance: '"it''s 5"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"pattern": "\\d"}';
     Instance: '"it''s"';
     Errors: '$ | pattern | pattern | "it''s" does not match ''\\d''';
     Best: '"it''s" does not match ''\\d'''),
    (Seven: True; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[]';
     Errors: '$ | minItems | minItems | [] should be non-empty';
     Best: '[] should be non-empty'),
    (Seven: True; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[1, 2, 3]';
     Errors: '$ | maxItems | maxItems | [1, 2, 3] is too long';
     Best: '[1, 2, 3] is too long'),
    (Seven: True; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[1]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minItems": 2}';
     Instance: '[1]';
     Errors: '$ | minItems | minItems | [1] is too short';
     Best: '[1] is too short'),
    (Seven: True; Formats: False;
     Schema: '{"maxItems": 0}';
     Instance: '[1]';
     Errors: '$ | maxItems | maxItems | [1] is expected to be empty';
     Best: '[1] is expected to be empty'),
    (Seven: True; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[1, 2, 1.0]';
     Errors: '$ | uniqueItems | uniqueItems | [1, 2, 1.0] has non-unique element' +
    's';
     Best: '[1, 2, 1.0] has non-unique elements'),
    (Seven: True; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[1, true]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[{"a": 1}, {"a": 1}]';
     Errors: '$ | uniqueItems | uniqueItems | [{''a'': 1}, {''a'': 1}] has non-u' +
    'nique elements';
     Best: '[{''a'': 1}, {''a'': 1}] has non-unique elements'),
    (Seven: True; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '["a", "b"]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"uniqueItems": false}';
     Instance: '[1, 1]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '["a", 1, null]';
     Errors: '$[1] | items/type | type | 1 is not of type ''string'''#10'$[2] | ' +
    'items/type | type | None is not of type ''string''';
     Best: 'None is not of type ''string'''),
    (Seven: True; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '[]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[1, 2]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[1]';
     Errors: '$ | contains | contains | None of [1] are valid under the given sc' +
    'hema';
     Best: 'None of [1] are valid under the given schema'),
    (Seven: True; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[]';
     Errors: '$ | contains | contains | None of [] are valid under the given sch' +
    'ema';
     Best: 'None of [] are valid under the given schema'),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '{"a": "x", "b c": 1}';
     Errors: '$.a | properties/a/type | type | ''x'' is not of type ''integer'''#10 +
    '$[''b c''] | properties/b c/type | type | 1 is not of type ''null''';
     Best: '1 is not of type ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '[1]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"x": "a", "xy": 3}';
     Errors: '$.x | patternProperties/^x/type | type | ''a'' is not of type ''in' +
    'teger'''#10'$.xy | patternProperties/y$/minimum | minimum | 3 is l' +
    'ess than the minimum of 5';
     Best: '3 is less than the minimum of 5'),
    (Seven: True; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"z": 1}';
     Errors: '$ | additionalProperties | additionalProperties | ''z'' does not m' +
    'atch any of the regexes: ''^x'', ''y$''';
     Best: '''z'' does not match any of the regexes: ''^x'', ''y$'''),
    (Seven: True; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"z": 1, "b": 2}';
     Errors: '$ | additionalProperties | additionalProperties | ''b'', ''z'' do ' +
    'not match any of the regexes: ''^x'', ''y$''';
     Best: '''b'', ''z'' do not match any of the regexes: ''^x'', ''y$'''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"a": 1}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"b": 1}';
     Errors: '$ | additionalProperties | additionalProperties | Additional prope' +
    'rties are not allowed (''b'' was unexpected)';
     Best: 'Additional properties are not allowed (''b'' was unexpected)'),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"c": 1, "b": 2}';
     Errors: '$ | additionalProperties | additionalProperties | Additional prope' +
    'rties are not allowed (''b'', ''c'' were unexpected)';
     Best: 'Additional properties are not allowed (''b'', ''c'' were unexpecte' +
    'd)'),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": {"type": "string' +
    '"}}';
     Instance: '{"a": 1, "b": "x"}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": {"type": "string' +
    '"}}';
     Instance: '{"b": 1}';
     Errors: '$.b | additionalProperties/type | type | 1 is not of type ''string' +
    '''';
     Best: '1 is not of type ''string'''),
    (Seven: True; Formats: False;
     Schema: '{"propertyNames": {"maxLength": 2}}';
     Instance: '{"ab": 1, "abc": 2}';
     Errors: '$ | propertyNames/maxLength | maxLength | ''abc'' is too long';
     Best: '''abc'' is too long'),
    (Seven: True; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '{"a": 1}';
     Errors: '$ | required | required | "b''c" is a required property';
     Best: '"b''c" is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '{}';
     Errors: '$ | required | required | ''a'' is a required property'#10'$ | req' +
    'uired | required | "b''c" is a required property';
     Best: '''a'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '3';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"minProperties": 1, "maxProperties": 2}';
     Instance: '{}';
     Errors: '$ | minProperties | minProperties | {} should be non-empty';
     Best: '{} should be non-empty'),
    (Seven: True; Formats: False;
     Schema: '{"minProperties": 1, "maxProperties": 2}';
     Instance: '{"a": 1, "b": 2, "c": 3}';
     Errors: '$ | maxProperties | maxProperties | {''a'': 1, ''b'': 2, ''c'': 3}' +
    ' has too many properties';
     Best: '{''a'': 1, ''b'': 2, ''c'': 3} has too many properties'),
    (Seven: True; Formats: False;
     Schema: '{"minProperties": 2}';
     Instance: '{"a": 1}';
     Errors: '$ | minProperties | minProperties | {''a'': 1} does not have enoug' +
    'h properties';
     Best: '{''a'': 1} does not have enough properties'),
    (Seven: True; Formats: False;
     Schema: '{"maxProperties": 0}';
     Instance: '{"a": 1}';
     Errors: '$ | maxProperties | maxProperties | {''a'': 1} is expected to be e' +
    'mpty';
     Best: '{''a'': 1} is expected to be empty'),
    (Seven: True; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '3';
     Errors: '$ | allOf/1/minimum | minimum | 3 is less than the minimum of 5';
     Best: '3 is less than the minimum of 5'),
    (Seven: True; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '"x"';
     Errors: '$ | allOf/0/type | type | ''x'' is not of type ''integer''';
     Best: '''x'' is not of type ''integer'''),
    (Seven: True; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '1.5';
     Errors: '$ | allOf/0/type | type | 1.5 is not of type ''integer'''#10'$ | a' +
    'llOf/1/minimum | minimum | 1.5 is less than the minimum of 5';
     Best: '1.5 is not of type ''integer'''),
    (Seven: True; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '6';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '3';
     Errors: '$ | anyOf | anyOf | 3 is not valid under any of the given schemas';
     Best: '3 is not valid under any of the given schemas'),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '6';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"type": "object", "required": ["k"' +
    ']}]}';
     Instance: '3';
     Errors: '$ | anyOf | anyOf | 3 is not valid under any of the given schemas';
     Best: '3 is not valid under any of the given schemas'),
    (Seven: True; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"type": "object", "required": ["k"' +
    ']}]}';
     Instance: '{}';
     Errors: '$ | anyOf | anyOf | {} is not valid under any of the given schemas';
     Best: '''k'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '3';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '5.5';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '6';
     Errors: '$ | oneOf | oneOf | 6 is valid under each of {''minimum'': 5}, {''' +
    'type'': ''integer''}';
     Best: '6 is valid under each of {''minimum'': 5}, {''type'': ''integer''}'),
    (Seven: True; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '7';
     Errors: '$ | oneOf | oneOf | 7 is valid under each of {''minimum'': 5}, {''' +
    'const'': 7}, {''type'': ''integer''}';
     Best: '7 is valid under each of {''minimum'': 5}, {''const'': 7}, {''type' +
    ''': ''integer''}'),
    (Seven: True; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '1.5';
     Errors: '$ | oneOf | oneOf | 1.5 is not valid under any of the given schema' +
    's';
     Best: '1.5 is not valid under any of the given schemas'),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": [1, "a"]}';
     Errors: '$.v | properties/v/anyOf | anyOf | [1, ''a''] is not valid under a' +
    'ny of the given schemas';
     Best: '''a'' is not of type ''integer'''),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": "abc"}';
     Errors: '$.v | properties/v/anyOf | anyOf | ''abc'' is not valid under any ' +
    'of the given schemas';
     Best: '''abc'' is too long'),
    (Seven: True; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": null}';
     Errors: '$.v | properties/v/anyOf | anyOf | None is not valid under any of ' +
    'the given schemas';
     Best: 'None is not valid under any of the given schemas'),
    (Seven: True; Formats: False;
     Schema: '{"not": {"type": "string"}}';
     Instance: '"x"';
     Errors: '$ | not | not | ''x'' should not be valid under {''type'': ''strin' +
    'g''}';
     Best: '''x'' should not be valid under {''type'': ''string''}'),
    (Seven: True; Formats: False;
     Schema: '{"not": {"type": "string"}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "us"}';
     Errors: '$ | then/required | required | ''zip'' is a required property';
     Best: '''zip'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "de"}';
     Errors: '$ | else/required | required | ''code'' is a required property';
     Best: '''code'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "de", "code": 1}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"if": {"type": "string"}}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"if": {"type": "string"}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/a~1b~0c%25", "definitions": {"node": {"typ' +
    'e": "object", "required": ["name"], "properties": {"name": {"type"' +
    ': "string", "minLength": 1}, "children": {"type": "array", "items"' +
    ': {"$ref": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/a~1b~0c%25", "definitions": {"node": {"typ' +
    'e": "object", "required": ["name"], "properties": {"name": {"type"' +
    ': "string", "minLength": 1}, "children": {"type": "array", "items"' +
    ': {"$ref": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '2';
     Errors: '$ | const | const | 1 was expected';
     Best: '1 was expected'),
    (Seven: True; Formats: False;
     Schema: '{"type": "object", "format": "nothing", "unknown": 5}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"2024-02-29"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"2023-02-29"';
     Errors: '$ | format | format | ''2023-02-29'' is not a ''date''';
     Best: '''2023-02-29'' is not a ''date'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"20240229"';
     Errors: '$ | format | format | ''20240229'' is not a ''date''';
     Best: '''20240229'' is not a ''date'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '5';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "email"}';
     Instance: '"a@b"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "email"}';
     Instance: '"ab"';
     Errors: '$ | format | format | ''ab'' is not a ''email''';
     Best: '''ab'' is not a ''email'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"127.0.0.1"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"127.0.0.300"';
     Errors: '$ | format | format | ''127.0.0.300'' is not a ''ipv4''';
     Best: '''127.0.0.300'' is not a ''ipv4'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"1.2.3"';
     Errors: '$ | format | format | ''1.2.3'' is not a ''ipv4''';
     Best: '''1.2.3'' is not a ''ipv4'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"::1"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"1::2::3"';
     Errors: '$ | format | format | ''1::2::3'' is not a ''ipv6''';
     Best: '''1::2::3'' is not a ''ipv6'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"fe80::1%eth0"';
     Errors: '$ | format | format | ''fe80::1%eth0'' is not a ''ipv6''';
     Best: '''fe80::1%eth0'' is not a ''ipv6'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"a+"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"("';
     Errors: '$ | format | format | ''('' is not a ''regex''';
     Best: '''('' is not a ''regex'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"["';
     Errors: '$ | format | format | ''['' is not a ''regex''';
     Best: '''['' is not a ''regex'''),
    (Seven: True; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"2eb8aa08-aa98-11ea-b4aa-73b441d16380"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"2eb8aa08aa9811eab4aa73b441d16380"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: True;
     Schema: '{"format": "weekday"}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2, "species": "Iris-setosa"}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": 0.2, "species": "rose"}';
     Errors: '$.species | properties/species/enum | enum | ''rose'' is not one o' +
    'f [''Iris-setosa'', ''Iris-versicolor'', ''Iris-virginica'']';
     Best: '''rose'' is not one of [''Iris-setosa'', ''Iris-versicolor'', ''Ir' +
    'is-virginica'']'),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": 5.1, "sepal_width": 3.5, "petal_length": 1.4, "pe' +
    'tal_width": "0.2"}';
     Errors: '$.petal_width | properties/petal_width/type | type | ''0.2'' is no' +
    't of type ''number''';
     Best: '''0.2'' is not of type ''number'''),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '{"sepal_length": null, "species": 3}';
     Errors: '$.sepal_length | properties/sepal_length/type | type | None is not' +
    ' of type ''number'''#10'$.species | properties/species/type | type' +
    ' | 3 is not of type ''string'''#10'$.species | properties/species/' +
    'enum | enum | 3 is not one of [''Iris-setosa'', ''Iris-versicolor''' +
    ', ''Iris-virginica'']'#10'$ | required | required | ''sepal_width''' +
    ' is a required property'#10'$ | required | required | ''petal_leng' +
    'th'' is a required property'#10'$ | required | required | ''petal_' +
    'width'' is a required property';
     Best: '''sepal_width'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"$schema": "https://json-schema.org/draft/2019-09/hyper-schema", ' +
    '"title": "Iris Data Schema", "description": "Schema of Bezdek Iris' +
    ' data", "type": "object", "properties": {"sepal_length": {"type": ' +
    '"number", "description": "Sepal Length in cm"}, "sepal_width": {"t' +
    'ype": "number", "description": "Sepal Width in cm"}, "petal_length' +
    '": {"type": "number", "description": "Petal Length in cm"}, "petal' +
    '_width": {"type": "number", "description": "Petal Width in cm"}, "' +
    'species": {"type": "string", "description": "class", "enum": ["Iri' +
    's-setosa", "Iris-versicolor", "Iris-virginica"]}}, "required": ["s' +
    'epal_length", "sepal_width", "petal_length", "petal_width"]}';
     Instance: '[]';
     Errors: '$ | type | type | [] is not of type ''object''';
     Best: '[] is not of type ''object'''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/definitions/node", "definitions": {"node": {"type": "o' +
    'bject", "required": ["name"], "properties": {"name": {"type": "str' +
    'ing", "minLength": 1}, "children": {"type": "array", "items": {"$r' +
    'ef": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '{"name": "a", "children": [{"name": "b", "children": []}, {"name":' +
    ' ""}, {"nme": 1}, 7]}';
     Errors: '$.children[1].name | properties/children/items/properties/name/min' +
    'Length | minLength | '''' should be non-empty'#10'$.children[2] | ' +
    'properties/children/items/required | required | ''name'' is a requ' +
    'ired property'#10'$.children[3] | properties/children/items/type |' +
    ' type | 7 is not of type ''object''';
     Best: '7 is not of type ''object'''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/definitions/node", "definitions": {"node": {"type": "o' +
    'bject", "required": ["name"], "properties": {"name": {"type": "str' +
    'ing", "minLength": 1}, "children": {"type": "array", "items": {"$r' +
    'ef": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '{"name": "x", "children": {}}';
     Errors: '$.children | properties/children/type | type | {} is not of type ''' +
    'array''';
     Best: '{} is not of type ''array'''),
    (Seven: False; Formats: False;
     Schema: 'true';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: 'false';
     Instance: '1';
     Errors: '$ |  |  | False schema does not allow 1';
     Best: 'False schema does not allow 1'),
    (Seven: False; Formats: False;
     Schema: 'false';
     Instance: '{"a": "x"}';
     Errors: '$ |  |  | False schema does not allow {''a'': ''x''}';
     Best: 'False schema does not allow {''a'': ''x''}'),
    (Seven: False; Formats: False;
     Schema: '{}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1.0';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '1.5';
     Errors: '$ | type | type | 1.5 is not of type ''integer'', ''null''';
     Best: '1.5 is not of type ''integer'', ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: 'true';
     Errors: '$ | type | type | True is not of type ''integer'', ''null''';
     Best: 'True is not of type ''integer'', ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '"x"';
     Errors: '$ | type | type | ''x'' is not of type ''integer'', ''null''';
     Best: '''x'' is not of type ''integer'', ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '[]';
     Errors: '$ | type | type | [] is not of type ''integer'', ''null''';
     Best: '[] is not of type ''integer'', ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"type": ["integer", "null"]}';
     Instance: '{}';
     Errors: '$ | type | type | {} is not of type ''integer'', ''null''';
     Best: '{} is not of type ''integer'', ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"type": "boolean"}';
     Instance: '0';
     Errors: '$ | type | type | 0 is not of type ''boolean''';
     Best: '0 is not of type ''boolean'''),
    (Seven: False; Formats: False;
     Schema: '{"type": "boolean"}';
     Instance: 'false';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '1.0';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: 'true';
     Errors: '$ | enum | enum | True is not one of [1, ''a'', None, [1], {''b'':' +
    ' 2}]';
     Best: 'True is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '"a"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '[1.0]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '{"b": 2}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '{"b": 3}';
     Errors: '$ | enum | enum | {''b'': 3} is not one of [1, ''a'', None, [1], {' +
    '''b'': 2}]';
     Best: '{''b'': 3} is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: False; Formats: False;
     Schema: '{"enum": [1, "a", null, [1], {"b": 2}]}';
     Instance: '[]';
     Errors: '$ | enum | enum | [] is not one of [1, ''a'', None, [1], {''b'': 2' +
    '}]';
     Best: '[] is not one of [1, ''a'', None, [1], {''b'': 2}]'),
    (Seven: False; Formats: False;
     Schema: '{"const": {"a": [true]}}';
     Instance: '{"a": [true]}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"const": {"a": [true]}}';
     Instance: '{"a": [1]}';
     Errors: '$ | const | const | {''a'': [True]} was expected';
     Best: '{''a'': [True]} was expected'),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '0';
     Errors: '$ | minimum | minimum | 0 is less than the minimum of 1';
     Best: '0 is less than the minimum of 1'),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '2.5';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '3';
     Errors: '$ | maximum | maximum | 3 is greater than the maximum of 2.5';
     Best: '3 is greater than the maximum of 2.5'),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '"0"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minimum": 1, "maximum": 2.5}';
     Instance: '-1e+300';
     Errors: '$ | minimum | minimum | -1e+300 is less than the minimum of 1';
     Best: '-1e+300 is less than the minimum of 1'),
    (Seven: False; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '1';
     Errors: '$ | exclusiveMinimum | exclusiveMinimum | 1 is less than or equal ' +
    'to the minimum of 1';
     Best: '1 is less than or equal to the minimum of 1'),
    (Seven: False; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '1.5';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '2';
     Errors: '$ | exclusiveMaximum | exclusiveMaximum | 2 is greater than or equ' +
    'al to the maximum of 2';
     Best: '2 is greater than or equal to the maximum of 2'),
    (Seven: False; Formats: False;
     Schema: '{"exclusiveMinimum": 1, "exclusiveMaximum": 2}';
     Instance: '2.0';
     Errors: '$ | exclusiveMaximum | exclusiveMaximum | 2.0 is greater than or e' +
    'qual to the maximum of 2';
     Best: '2.0 is greater than or equal to the maximum of 2'),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '1.23';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '0.075';
     Errors: '$ | multipleOf | multipleOf | 0.075 is not a multiple of 0.01';
     Best: '0.075 is not a multiple of 0.01'),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '4.02';
     Errors: '$ | multipleOf | multipleOf | 4.02 is not a multiple of 0.01';
     Best: '4.02 is not a multiple of 0.01'),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 0.01}';
     Instance: '2';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '10';
     Errors: '$ | multipleOf | multipleOf | 10 is not a multiple of 3';
     Best: '10 is not a multiple of 3'),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9.0';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '9.5';
     Errors: '$ | multipleOf | multipleOf | 9.5 is not a multiple of 3';
     Best: '9.5 is not a multiple of 3'),
    (Seven: False; Formats: False;
     Schema: '{"multipleOf": 3}';
     Instance: '-3';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169'"';
     Errors: '$ | minLength | minLength | '''#195#169''' is too short';
     Best: ''''#195#169''' is too short'),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169#195#169'"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '"'#195#169#195#169#195#169#195#169'"';
     Errors: '$ | maxLength | maxLength | '''#195#169#195#169#195#169#195#169'''' +
    ' is too long';
     Best: ''''#195#169#195#169#195#169#195#169''' is too long'),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '5';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 2, "maxLength": 3}';
     Instance: '""';
     Errors: '$ | minLength | minLength | '''' is too short';
     Best: ''''' is too short'),
    (Seven: False; Formats: False;
     Schema: '{"minLength": 1}';
     Instance: '""';
     Errors: '$ | minLength | minLength | '''' should be non-empty';
     Best: ''''' should be non-empty'),
    (Seven: False; Formats: False;
     Schema: '{"maxLength": 0}';
     Instance: '"x"';
     Errors: '$ | maxLength | maxLength | ''x'' is expected to be empty';
     Best: '''x'' is expected to be empty'),
    (Seven: False; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '"aa"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '"ba"';
     Errors: '$ | pattern | pattern | ''ba'' does not match ''^a+$''';
     Best: '''ba'' does not match ''^a+$'''),
    (Seven: False; Formats: False;
     Schema: '{"pattern": "^a+$"}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"pattern": "\\d"}';
     Instance: '"it''s 5"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"pattern": "\\d"}';
     Instance: '"it''s"';
     Errors: '$ | pattern | pattern | "it''s" does not match ''\\d''';
     Best: '"it''s" does not match ''\\d'''),
    (Seven: False; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[]';
     Errors: '$ | minItems | minItems | [] should be non-empty';
     Best: '[] should be non-empty'),
    (Seven: False; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[1, 2, 3]';
     Errors: '$ | maxItems | maxItems | [1, 2, 3] is too long';
     Best: '[1, 2, 3] is too long'),
    (Seven: False; Formats: False;
     Schema: '{"minItems": 1, "maxItems": 2}';
     Instance: '[1]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minItems": 2}';
     Instance: '[1]';
     Errors: '$ | minItems | minItems | [1] is too short';
     Best: '[1] is too short'),
    (Seven: False; Formats: False;
     Schema: '{"maxItems": 0}';
     Instance: '[1]';
     Errors: '$ | maxItems | maxItems | [1] is expected to be empty';
     Best: '[1] is expected to be empty'),
    (Seven: False; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[1, 2, 1.0]';
     Errors: '$ | uniqueItems | uniqueItems | [1, 2, 1.0] has non-unique element' +
    's';
     Best: '[1, 2, 1.0] has non-unique elements'),
    (Seven: False; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[1, true]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '[{"a": 1}, {"a": 1}]';
     Errors: '$ | uniqueItems | uniqueItems | [{''a'': 1}, {''a'': 1}] has non-u' +
    'nique elements';
     Best: '[{''a'': 1}, {''a'': 1}] has non-unique elements'),
    (Seven: False; Formats: False;
     Schema: '{"uniqueItems": true}';
     Instance: '["a", "b"]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"uniqueItems": false}';
     Instance: '[1, 1]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '["a", 1, null]';
     Errors: '$[1] | items/type | type | 1 is not of type ''string'''#10'$[2] | ' +
    'items/type | type | None is not of type ''string''';
     Best: 'None is not of type ''string'''),
    (Seven: False; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"items": {"type": "string"}}';
     Instance: '[]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[1, 2]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[1]';
     Errors: '$ | contains | contains | [1] does not contain items matching the ' +
    'given schema';
     Best: '[1] does not contain items matching the given schema'),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"const": 2}}';
     Instance: '[]';
     Errors: '$ | contains | contains | [] does not contain items matching the g' +
    'iven schema';
     Best: '[] does not contain items matching the given schema'),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '{"a": "x", "b c": 1}';
     Errors: '$.a | properties/a/type | type | ''x'' is not of type ''integer'''#10 +
    '$[''b c''] | properties/b c/type | type | 1 is not of type ''null''';
     Best: '1 is not of type ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {"type": "integer"}, "b c": {"type": "null"}}' +
    '}';
     Instance: '[1]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"x": "a", "xy": 3}';
     Errors: '$.x | patternProperties/^x/type | type | ''a'' is not of type ''in' +
    'teger'''#10'$.xy | patternProperties/y$/minimum | minimum | 3 is l' +
    'ess than the minimum of 5';
     Best: '3 is less than the minimum of 5'),
    (Seven: False; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"z": 1}';
     Errors: '$ | additionalProperties | additionalProperties | ''z'' does not m' +
    'atch any of the regexes: ''^x'', ''y$''';
     Best: '''z'' does not match any of the regexes: ''^x'', ''y$'''),
    (Seven: False; Formats: False;
     Schema: '{"patternProperties": {"^x": {"type": "integer"}, "y$": {"minimum"' +
    ': 5}}, "additionalProperties": false}';
     Instance: '{"z": 1, "b": 2}';
     Errors: '$ | additionalProperties | additionalProperties | ''b'', ''z'' do ' +
    'not match any of the regexes: ''^x'', ''y$''';
     Best: '''b'', ''z'' do not match any of the regexes: ''^x'', ''y$'''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"a": 1}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"b": 1}';
     Errors: '$ | additionalProperties | additionalProperties | Additional prope' +
    'rties are not allowed (''b'' was unexpected)';
     Best: 'Additional properties are not allowed (''b'' was unexpected)'),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": false}';
     Instance: '{"c": 1, "b": 2}';
     Errors: '$ | additionalProperties | additionalProperties | Additional prope' +
    'rties are not allowed (''b'', ''c'' were unexpected)';
     Best: 'Additional properties are not allowed (''b'', ''c'' were unexpecte' +
    'd)'),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": {"type": "string' +
    '"}}';
     Instance: '{"a": 1, "b": "x"}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"a": {}}, "additionalProperties": {"type": "string' +
    '"}}';
     Instance: '{"b": 1}';
     Errors: '$.b | additionalProperties/type | type | 1 is not of type ''string' +
    '''';
     Best: '1 is not of type ''string'''),
    (Seven: False; Formats: False;
     Schema: '{"propertyNames": {"maxLength": 2}}';
     Instance: '{"ab": 1, "abc": 2}';
     Errors: '$ | propertyNames/maxLength | maxLength | ''abc'' is too long';
     Best: '''abc'' is too long'),
    (Seven: False; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '{"a": 1}';
     Errors: '$ | required | required | "b''c" is a required property';
     Best: '"b''c" is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '{}';
     Errors: '$ | required | required | ''a'' is a required property'#10'$ | req' +
    'uired | required | "b''c" is a required property';
     Best: '''a'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"required": ["a", "b''c"]}';
     Instance: '3';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"minProperties": 1, "maxProperties": 2}';
     Instance: '{}';
     Errors: '$ | minProperties | minProperties | {} should be non-empty';
     Best: '{} should be non-empty'),
    (Seven: False; Formats: False;
     Schema: '{"minProperties": 1, "maxProperties": 2}';
     Instance: '{"a": 1, "b": 2, "c": 3}';
     Errors: '$ | maxProperties | maxProperties | {''a'': 1, ''b'': 2, ''c'': 3}' +
    ' has too many properties';
     Best: '{''a'': 1, ''b'': 2, ''c'': 3} has too many properties'),
    (Seven: False; Formats: False;
     Schema: '{"minProperties": 2}';
     Instance: '{"a": 1}';
     Errors: '$ | minProperties | minProperties | {''a'': 1} does not have enoug' +
    'h properties';
     Best: '{''a'': 1} does not have enough properties'),
    (Seven: False; Formats: False;
     Schema: '{"maxProperties": 0}';
     Instance: '{"a": 1}';
     Errors: '$ | maxProperties | maxProperties | {''a'': 1} is expected to be e' +
    'mpty';
     Best: '{''a'': 1} is expected to be empty'),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '3';
     Errors: '$ | allOf/1/minimum | minimum | 3 is less than the minimum of 5';
     Best: '3 is less than the minimum of 5'),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '"x"';
     Errors: '$ | allOf/0/type | type | ''x'' is not of type ''integer''';
     Best: '''x'' is not of type ''integer'''),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '1.5';
     Errors: '$ | allOf/0/type | type | 1.5 is not of type ''integer'''#10'$ | a' +
    'llOf/1/minimum | minimum | 1.5 is less than the minimum of 5';
     Best: '1.5 is not of type ''integer'''),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"type": "integer"}, {"minimum": 5}]}';
     Instance: '6';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '3';
     Errors: '$ | anyOf | anyOf | 3 is not valid under any of the given schemas';
     Best: '3 is not valid under any of the given schemas'),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: 'null';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"minimum": 5}]}';
     Instance: '6';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"type": "object", "required": ["k"' +
    ']}]}';
     Instance: '3';
     Errors: '$ | anyOf | anyOf | 3 is not valid under any of the given schemas';
     Best: '3 is not valid under any of the given schemas'),
    (Seven: False; Formats: False;
     Schema: '{"anyOf": [{"type": "string"}, {"type": "object", "required": ["k"' +
    ']}]}';
     Instance: '{}';
     Errors: '$ | anyOf | anyOf | {} is not valid under any of the given schemas';
     Best: '''k'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '3';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '5.5';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '6';
     Errors: '$ | oneOf | oneOf | 6 is valid under each of {''minimum'': 5}, {''' +
    'type'': ''integer''}';
     Best: '6 is valid under each of {''minimum'': 5}, {''type'': ''integer''}'),
    (Seven: False; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '7';
     Errors: '$ | oneOf | oneOf | 7 is valid under each of {''minimum'': 5}, {''' +
    'const'': 7}, {''type'': ''integer''}';
     Best: '7 is valid under each of {''minimum'': 5}, {''const'': 7}, {''type' +
    ''': ''integer''}'),
    (Seven: False; Formats: False;
     Schema: '{"oneOf": [{"type": "integer"}, {"minimum": 5}, {"const": 7}]}';
     Instance: '1.5';
     Errors: '$ | oneOf | oneOf | 1.5 is not valid under any of the given schema' +
    's';
     Best: '1.5 is not valid under any of the given schemas'),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": [1, "a"]}';
     Errors: '$.v | properties/v/anyOf | anyOf | [1, ''a''] is not valid under a' +
    'ny of the given schemas';
     Best: '''a'' is not of type ''integer'''),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": "abc"}';
     Errors: '$.v | properties/v/anyOf | anyOf | ''abc'' is not valid under any ' +
    'of the given schemas';
     Best: '''abc'' is too long'),
    (Seven: False; Formats: False;
     Schema: '{"properties": {"v": {"anyOf": [{"type": "array", "items": {"type"' +
    ': "integer"}}, {"type": "string", "maxLength": 2}]}}}';
     Instance: '{"v": null}';
     Errors: '$.v | properties/v/anyOf | anyOf | None is not valid under any of ' +
    'the given schemas';
     Best: 'None is not valid under any of the given schemas'),
    (Seven: False; Formats: False;
     Schema: '{"not": {"type": "string"}}';
     Instance: '"x"';
     Errors: '$ | not | not | ''x'' should not be valid under {''type'': ''strin' +
    'g''}';
     Best: '''x'' should not be valid under {''type'': ''string''}'),
    (Seven: False; Formats: False;
     Schema: '{"not": {"type": "string"}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "us"}';
     Errors: '$ | then/required | required | ''zip'' is a required property';
     Best: '''zip'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "de"}';
     Errors: '$ | else/required | required | ''code'' is a required property';
     Best: '''code'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"if": {"properties": {"c": {"const": "us"}}}, "then": {"required"' +
    ': ["zip"]}, "else": {"required": ["code"]}}';
     Instance: '{"c": "de", "code": 1}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"if": {"type": "string"}}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"if": {"type": "string"}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/definitions/a~1b~0c%25", "definitions": {"node": {"typ' +
    'e": "object", "required": ["name"], "properties": {"name": {"type"' +
    ': "string", "minLength": 1}, "children": {"type": "array", "items"' +
    ': {"$ref": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/definitions/a~1b~0c%25", "definitions": {"node": {"typ' +
    'e": "object", "required": ["name"], "properties": {"name": {"type"' +
    ': "string", "minLength": 1}, "children": {"type": "array", "items"' +
    ': {"$ref": "#/definitions/node"}}}}, "a/b~c%": {"const": 1}}}';
     Instance: '2';
     Errors: '$ | const | const | 1 was expected';
     Best: '1 was expected'),
    (Seven: False; Formats: False;
     Schema: '{"type": "object", "format": "nothing", "unknown": 5}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"2024-02-29"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"2023-02-29"';
     Errors: '$ | format | format | ''2023-02-29'' is not a ''date''';
     Best: '''2023-02-29'' is not a ''date'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '"20240229"';
     Errors: '$ | format | format | ''20240229'' is not a ''date''';
     Best: '''20240229'' is not a ''date'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "date"}';
     Instance: '5';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "email"}';
     Instance: '"a@b"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "email"}';
     Instance: '"ab"';
     Errors: '$ | format | format | ''ab'' is not a ''email''';
     Best: '''ab'' is not a ''email'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"127.0.0.1"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"127.0.0.300"';
     Errors: '$ | format | format | ''127.0.0.300'' is not a ''ipv4''';
     Best: '''127.0.0.300'' is not a ''ipv4'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv4"}';
     Instance: '"1.2.3"';
     Errors: '$ | format | format | ''1.2.3'' is not a ''ipv4''';
     Best: '''1.2.3'' is not a ''ipv4'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"::1"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"1::2::3"';
     Errors: '$ | format | format | ''1::2::3'' is not a ''ipv6''';
     Best: '''1::2::3'' is not a ''ipv6'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "ipv6"}';
     Instance: '"fe80::1%eth0"';
     Errors: '$ | format | format | ''fe80::1%eth0'' is not a ''ipv6''';
     Best: '''fe80::1%eth0'' is not a ''ipv6'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"a+"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"("';
     Errors: '$ | format | format | ''('' is not a ''regex''';
     Best: '''('' is not a ''regex'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "regex"}';
     Instance: '"["';
     Errors: '$ | format | format | ''['' is not a ''regex''';
     Best: '''['' is not a ''regex'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"2eb8aa08-aa98-11ea-b4aa-73b441d16380"';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"2eb8aa08aa9811eab4aa73b441d16380"';
     Errors: '$ | format | format | ''2eb8aa08aa9811eab4aa73b441d16380'' is not ' +
    'a ''uuid''';
     Best: '''2eb8aa08aa9811eab4aa73b441d16380'' is not a ''uuid'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "uuid"}';
     Instance: '"x"';
     Errors: '$ | format | format | ''x'' is not a ''uuid''';
     Best: '''x'' is not a ''uuid'''),
    (Seven: False; Formats: True;
     Schema: '{"format": "weekday"}';
     Instance: '"x"';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": [{"type": "integer"}, {"type": "string"}], "additionalIt' +
    'ems": false}';
     Instance: '[1, "a"]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": [{"type": "integer"}, {"type": "string"}], "additionalIt' +
    'ems": false}';
     Instance: '["a", 1]';
     Errors: '$[0] | items/0/type | type | ''a'' is not of type ''integer'''#10'$' +
    '[1] | items/1/type | type | 1 is not of type ''string''';
     Best: '1 is not of type ''string'''),
    (Seven: True; Formats: False;
     Schema: '{"items": [{"type": "integer"}, {"type": "string"}], "additionalIt' +
    'ems": false}';
     Instance: '[1, "a", 2, 3]';
     Errors: '$ | additionalItems | additionalItems | Additional items are not a' +
    'llowed (2, 3 were unexpected)';
     Best: 'Additional items are not allowed (2, 3 were unexpected)'),
    (Seven: True; Formats: False;
     Schema: '{"items": [{"type": "integer"}, {"type": "string"}], "additionalIt' +
    'ems": false}';
     Instance: '[1]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": [{}], "additionalItems": {"type": "null"}}';
     Instance: '[1, null]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"items": [{}], "additionalItems": {"type": "null"}}';
     Instance: '[1, 2]';
     Errors: '$[1] | additionalItems/type | type | 2 is not of type ''null''';
     Best: '2 is not of type ''null'''),
    (Seven: True; Formats: False;
     Schema: '{"items": {}, "additionalItems": false}';
     Instance: '[1, 2]';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"dependencies": {"a": ["b", "c"], "d": {"required": ["e"]}}}';
     Instance: '{"a": 1}';
     Errors: '$ | dependencies | dependencies | ''b'' is a dependency of ''a'''#10 +
    '$ | dependencies | dependencies | ''c'' is a dependency of ''a''';
     Best: '''b'' is a dependency of ''a'''),
    (Seven: True; Formats: False;
     Schema: '{"dependencies": {"a": ["b", "c"], "d": {"required": ["e"]}}}';
     Instance: '{"a": 1, "b": 1, "c": 1}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"dependencies": {"a": ["b", "c"], "d": {"required": ["e"]}}}';
     Instance: '{"d": 1}';
     Errors: '$ | dependencies/d/required | required | ''e'' is a required prope' +
    'rty';
     Best: '''e'' is a required property'),
    (Seven: True; Formats: False;
     Schema: '{"dependencies": {"a": ["b", "c"], "d": {"required": ["e"]}}}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/x", "type": "string", "definitions": {"x":' +
    ' {"type": "integer"}}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: True; Formats: False;
     Schema: '{"$ref": "#/definitions/x", "type": "string", "definitions": {"x":' +
    ' {"type": "integer"}}}';
     Instance: '"a"';
     Errors: '$ | type | type | ''a'' is not of type ''integer''';
     Best: '''a'' is not of type ''integer'''),
    (Seven: True; Formats: False;
     Schema: '{"items": {"$ref": "#foo"}, "definitions": {"x": {"$id": "#foo", "' +
    'type": "integer"}}}';
     Instance: '[1, "a"]';
     Errors: '$[1] | items/type | type | ''a'' is not of type ''integer''';
     Best: '''a'' is not of type ''integer'''),
    (Seven: False; Formats: False;
     Schema: '{"$id": "http://example.com/root.json", "properties": {"a": {"$ref' +
    '": "item.json"}, "b": {"$ref": "#/$defs/x"}, "c": {"$ref": "item.j' +
    'son#/$defs/y"}, "d": {"$ref": "#here"}}, "$defs": {"x": {"$id": "i' +
    'tem.json", "type": "integer", "$defs": {"y": {"maxLength": 2}}, "m' +
    'inimum": 3}, "z": {"$anchor": "here", "type": "null"}}}';
     Instance: '{"a": 5, "b": 4, "c": "xy", "d": null}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$id": "http://example.com/root.json", "properties": {"a": {"$ref' +
    '": "item.json"}, "b": {"$ref": "#/$defs/x"}, "c": {"$ref": "item.j' +
    'son#/$defs/y"}, "d": {"$ref": "#here"}}, "$defs": {"x": {"$id": "i' +
    'tem.json", "type": "integer", "$defs": {"y": {"maxLength": 2}}, "m' +
    'inimum": 3}, "z": {"$anchor": "here", "type": "null"}}}';
     Instance: '{"a": 1, "b": "x", "c": "xyz", "d": 0}';
     Errors: '$.a | properties/a/minimum | minimum | 1 is less than the minimum ' +
    'of 3'#10'$.b | properties/b/type | type | ''x'' is not of type ''i' +
    'nteger'''#10'$.c | properties/c/maxLength | maxLength | ''xyz'' is' +
    ' too long'#10'$.d | properties/d/type | type | 0 is not of type ''' +
    'null''';
     Best: '0 is not of type ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{"type": "integer"}, {"type": "string"}], "items"' +
    ': false}';
     Instance: '[1, "a"]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{"type": "integer"}, {"type": "string"}], "items"' +
    ': false}';
     Instance: '["a", 1]';
     Errors: '$[0] | prefixItems/0/type | type | ''a'' is not of type ''integer''' +
    #10'$[1] | prefixItems/1/type | type | 1 is not of type ''string''';
     Best: '1 is not of type ''string'''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{"type": "integer"}, {"type": "string"}], "items"' +
    ': false}';
     Instance: '[1, "a", 2]';
     Errors: '$ | items | items | Expected at most 2 items but found 1 extra: 2';
     Best: 'Expected at most 2 items but found 1 extra: 2'),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{"type": "integer"}, {"type": "string"}], "items"' +
    ': false}';
     Instance: '[1, "a", 2, 3]';
     Errors: '$ | items | items | Expected at most 2 items but found 2 extra: [2' +
    ', 3]';
     Best: 'Expected at most 2 items but found 2 extra: [2, 3]'),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "items": false}';
     Instance: '[1, 2]';
     Errors: '$ | items | items | Expected at most 1 item but found 1 extra: 2';
     Best: 'Expected at most 1 item but found 1 extra: 2'),
    (Seven: False; Formats: False;
     Schema: '{"items": false}';
     Instance: '[1]';
     Errors: '$ | items | items | Expected at most 0 items but found 1 extra: 1';
     Best: 'Expected at most 0 items but found 1 extra: 1'),
    (Seven: False; Formats: False;
     Schema: '{"items": false}';
     Instance: '[1, 2]';
     Errors: '$ | items | items | Expected at most 0 items but found 2 extra: [1' +
    ', 2]';
     Best: 'Expected at most 0 items but found 2 extra: [1, 2]'),
    (Seven: False; Formats: False;
     Schema: '{"items": false}';
     Instance: '[]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "items": {"type": "null"}}';
     Instance: '[1, null]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "items": {"type": "null"}}';
     Instance: '[1, 2]';
     Errors: '$[1] | items/type | type | 2 is not of type ''null''';
     Best: '2 is not of type ''null'''),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 2, "maxContains":' +
    ' 3}';
     Instance: '[1]';
     Errors: '$ | contains | minContains | Too few items match the given schema ' +
    '(expected at least 2 but only 1 matched)';
     Best: 'Too few items match the given schema (expected at least 2 but only' +
    ' 1 matched)'),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 2, "maxContains":' +
    ' 3}';
     Instance: '[1, 2]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 2, "maxContains":' +
    ' 3}';
     Instance: '[1, 2, 3, 4]';
     Errors: '$ | contains | maxContains | Too many items match the given schema' +
    ' (expected at most 3)';
     Best: 'Too many items match the given schema (expected at most 3)'),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 2, "maxContains":' +
    ' 3}';
     Instance: '["a"]';
     Errors: '$ | contains | contains | [''a''] does not contain items matching ' +
    'the given schema';
     Best: '[''a''] does not contain items matching the given schema'),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 0}';
     Instance: '[]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"contains": {"type": "integer"}, "minContains": 0}';
     Instance: '["a"]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"dependentRequired": {"a": ["b", "c"]}, "dependentSchemas": {"d":' +
    ' {"required": ["e"]}}}';
     Instance: '{"a": 1}';
     Errors: '$ | dependentRequired | dependentRequired | ''b'' is a dependency ' +
    'of ''a'''#10'$ | dependentRequired | dependentRequired | ''c'' is ' +
    'a dependency of ''a''';
     Best: '''b'' is a dependency of ''a'''),
    (Seven: False; Formats: False;
     Schema: '{"dependentRequired": {"a": ["b", "c"]}, "dependentSchemas": {"d":' +
    ' {"required": ["e"]}}}';
     Instance: '{"d": 1}';
     Errors: '$ | dependentSchemas/d/required | required | ''e'' is a required p' +
    'roperty';
     Best: '''e'' is a required property'),
    (Seven: False; Formats: False;
     Schema: '{"dependentRequired": {"a": ["b", "c"]}, "dependentSchemas": {"d":' +
    ' {"required": ["e"]}}}';
     Instance: '{}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/$defs/x", "maximum": 5, "$defs": {"x": {"type": "integ' +
    'er"}}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/$defs/x", "maximum": 5, "$defs": {"x": {"type": "integ' +
    'er"}}}';
     Instance: '"a"';
     Errors: '$ | type | type | ''a'' is not of type ''integer''';
     Best: '''a'' is not of type ''integer'''),
    (Seven: False; Formats: False;
     Schema: '{"$ref": "#/$defs/x", "maximum": 5, "$defs": {"x": {"type": "integ' +
    'er"}}}';
     Instance: '7';
     Errors: '$ | maximum | maximum | 7 is greater than the maximum of 5';
     Best: '7 is greater than the maximum of 5'),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"properties": {"a": {}}}], "properties": {"b": {}}, "p' +
    'atternProperties": {"^p": {}}, "unevaluatedProperties": false}';
     Instance: '{"a": 1, "b": 1, "p1": 1}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"properties": {"a": {}}}], "properties": {"b": {}}, "p' +
    'atternProperties": {"^p": {}}, "unevaluatedProperties": false}';
     Instance: '{"z": 1, "a": 1}';
     Errors: '$ | unevaluatedProperties | unevaluatedProperties | Unevaluated pr' +
    'operties are not allowed (''z'' was unexpected)';
     Best: 'Unevaluated properties are not allowed (''z'' was unexpected)'),
    (Seven: False; Formats: False;
     Schema: '{"allOf": [{"properties": {"a": {}}}], "properties": {"b": {}}, "p' +
    'atternProperties": {"^p": {}}, "unevaluatedProperties": false}';
     Instance: '{"z": 1, "c": 1}';
     Errors: '$ | unevaluatedProperties | unevaluatedProperties | Unevaluated pr' +
    'operties are not allowed (''c'', ''z'' were unexpected)';
     Best: 'Unevaluated properties are not allowed (''c'', ''z'' were unexpect' +
    'ed)'),
    (Seven: False; Formats: False;
     Schema: '{"if": {"required": ["a"]}, "then": {"properties": {"a": {}, "b": ' +
    '{}}}, "else": {"properties": {"c": {}}}, "unevaluatedProperties": ' +
    '{"type": "string"}}';
     Instance: '{"a": 1, "b": 2}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"if": {"required": ["a"]}, "then": {"properties": {"a": {}, "b": ' +
    '{}}}, "else": {"properties": {"c": {}}}, "unevaluatedProperties": ' +
    '{"type": "string"}}';
     Instance: '{"b": 2}';
     Errors: '$ | unevaluatedProperties | unevaluatedProperties | Unevaluated pr' +
    'operties are not valid under the given schema (''b'' was unevaluat' +
    'ed and invalid)';
     Best: 'Unevaluated properties are not valid under the given schema (''b''' +
    ' was unevaluated and invalid)'),
    (Seven: False; Formats: False;
     Schema: '{"if": {"required": ["a"]}, "then": {"properties": {"a": {}, "b": ' +
    '{}}}, "else": {"properties": {"c": {}}}, "unevaluatedProperties": ' +
    '{"type": "string"}}';
     Instance: '{"c": 3}';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"if": {"required": ["a"]}, "then": {"properties": {"a": {}, "b": ' +
    '{}}}, "else": {"properties": {"c": {}}}, "unevaluatedProperties": ' +
    '{"type": "string"}}';
     Instance: '{"c": 3, "d": "x", "e": 0}';
     Errors: '$ | unevaluatedProperties | unevaluatedProperties | Unevaluated pr' +
    'operties are not valid under the given schema (''e'' was unevaluat' +
    'ed and invalid)';
     Best: 'Unevaluated properties are not valid under the given schema (''e''' +
    ' was unevaluated and invalid)'),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "anyOf": [{"prefixItems": [{}, {"const": 2}]' +
    '}, {}], "contains": {"const": 9}, "unevaluatedItems": false}';
     Instance: '[1, 2, 9]';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "anyOf": [{"prefixItems": [{}, {"const": 2}]' +
    '}, {}], "contains": {"const": 9}, "unevaluatedItems": false}';
     Instance: '[1, 3, 9]';
     Errors: '$ | unevaluatedItems | unevaluatedItems | Unevaluated items are no' +
    't allowed (3 was unexpected)';
     Best: 'Unevaluated items are not allowed (3 was unexpected)'),
    (Seven: False; Formats: False;
     Schema: '{"prefixItems": [{}], "anyOf": [{"prefixItems": [{}, {"const": 2}]' +
    '}, {}], "contains": {"const": 9}, "unevaluatedItems": false}';
     Instance: '[1, 2, 3, 9, 4]';
     Errors: '$ | unevaluatedItems | unevaluatedItems | Unevaluated items are no' +
    't allowed (3, 4 were unexpected)';
     Best: 'Unevaluated items are not allowed (3, 4 were unexpected)'),
    (Seven: False; Formats: False;
     Schema: '{"$dynamicRef": "#n", "$defs": {"x": {"$dynamicAnchor": "n", "type' +
    '": "integer"}}}';
     Instance: '1';
     Errors: '';
     Best: ''),
    (Seven: False; Formats: False;
     Schema: '{"$dynamicRef": "#n", "$defs": {"x": {"$dynamicAnchor": "n", "type' +
    '": "integer"}}}';
     Instance: '"a"';
     Errors: '$ | $dynamicRef/type | type | ''a'' is not of type ''integer''';
     Best: '''a'' is not of type ''integer'''));
