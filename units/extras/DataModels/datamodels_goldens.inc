{ What pydantic 2.14.4 says. Written by src/datamodels_goldens.py. }

const
  CASE_KINDS: array[0..250] of Integer = (
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    3,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    4,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    6,
    7,
    7,
    7,
    7,
    7,
    7,
    8,
    8,
    8,
    9,
    9,
    9,
    10,
    10,
    10,
    10,
    10,
    10,
    11,
    11,
    11,
    11,
    11,
    12,
    12,
    12,
    13,
    13,
    14,
    14,
    14,
    15,
    15,
    15,
    15,
    16,
    16,
    16,
    16,
    17,
    17,
    17,
    18,
    19,
    20,
    20);

  CASE_VALUES: array[0..250] of string = (
    '"a"',
    '1',
    'null',
    'true',
    '""',
    '"'#195#169'''"',
    '["x"]',
    '1.5',
    '1',
    '1.0',
    '1.5',
    '"1"',
    '" 1 "',
    '"1.0"',
    '"1.5"',
    '"a"',
    '""',
    'true',
    'null',
    '"1_000"',
    '"+5"',
    '"-3"',
    '"1e3"',
    '[]',
    '"0005"',
    '"--1"',
    '"1__0"',
    '"_1"',
    '"1_"',
    '"1."',
    '".0"',
    '"+"',
    '"1.0_0"',
    '9223372036854775807',
    '-5.0',
    '1',
    '1.5',
    '"1.5"',
    '" 2 "',
    '"x"',
    '""',
    'true',
    'null',
    '"nan"',
    '"inf"',
    '"1_0.5"',
    '"1e3"',
    '".5"',
    '"5."',
    '[]',
    '"0x10"',
    '"infinity"',
    '"-Inf"',
    '"1e"',
    '"1e+2"',
    '"."',
    '"-"',
    '"1E5"',
    '"1.5.2"',
    '"+nan"',
    'true',
    '1',
    '0',
    '2',
    '1.0',
    '0.5',
    '2.0',
    '"yes"',
    '"No"',
    '"TRUE"',
    '"on"',
    '"x"',
    '""',
    'null',
    '"t"',
    '"F"',
    '[]',
    '" yes"',
    '"1.0"',
    '"2024-01-05"',
    '"2024-1-5"',
    '"2024/01/05"',
    '""',
    '"2024-13-01"',
    '"2024-02-30"',
    '"2024-01-05T00:00:00"',
    '"2024-01-05T01:00:00"',
    '"20240105"',
    '"1704067200"',
    '"1704067201"',
    '1704067200',
    '1704067201',
    '1.5',
    'true',
    'null',
    '"x"',
    '"2024-01-05x"',
    '"2024-01-05T"',
    '"  2024-01-05 "',
    '259200',
    '-86400',
    '"2024-01"',
    '"202a-01-01"',
    '"2024-a1-01"',
    '"2024-01-a1"',
    '[]',
    '{}',
    '"2024-01-05T00:00:00Z"',
    '"2024-01x05"',
    '"2024-00-05"',
    '"2024-01-05T00:00+aa:00"',
    '"2024-01-05T00:00+01:60"',
    '"2024-01-05T00:00+24:00"',
    '"2024-01-05T00-00"',
    '"2024-01-05T00:00:00."',
    '"2024-01-05T00:00:00x"',
    '"2024-01-05T00:0"',
    '"2024-01-05T00:61"',
    '"2024-01-05T00:00:61"',
    '"2024-01-05T00:00:1"',
    '"2024-01-05"',
    '"2024-1-5"',
    '"2024/01/05"',
    '""',
    '"2024-13-01"',
    '"2024-02-30"',
    '"2024-01-05T00:00:00"',
    '"2024-01-05T01:00:00"',
    '"20240105"',
    '"1704067200"',
    '"1704067201"',
    '1704067200',
    '1704067201',
    '1.5',
    'true',
    'null',
    '"x"',
    '"2024-01-05x"',
    '"2024-01-05T"',
    '"  2024-01-05 "',
    '259200',
    '-86400',
    '"2024-01"',
    '"202a-01-01"',
    '"2024-a1-01"',
    '"2024-01-a1"',
    '[]',
    '{}',
    '"2024-01-05T00:00:00Z"',
    '"2024-01x05"',
    '"2024-00-05"',
    '"2024-01-05T00:00+aa:00"',
    '"2024-01-05T00:00+01:60"',
    '"2024-01-05T00:00+24:00"',
    '"2024-01-05T00-00"',
    '"2024-01-05T00:00:00."',
    '"2024-01-05T00:00:00x"',
    '"2024-01-05T00:0"',
    '"2024-01-05T00:61"',
    '"2024-01-05T00:00:61"',
    '"2024-01-05T00:00:1"',
    '"2024-01-05T10:11:12"',
    '"2024-01-05 10:11"',
    '"2024-01-05T10:11:12.123456789Z"',
    '"2024-01-05T10:11:12+02:00"',
    '"2024-01-05t10:11:12-0130"',
    '"2024-01-05_10:11:12"',
    '"2024-01-05T25:00:00"',
    '"2016-06-15 17:57:54,715"',
    '1704067200.5',
    '1704067200123',
    '"1704067200.25"',
    '"2024-01-05T10:11:12z"',
    '"2024-01-05X10:11"',
    '-0.5',
    '"04:30"',
    '"19:57:01"',
    '"10:11:12.5"',
    '"10:11Z"',
    '"10:11+01:00"',
    '"25:00"',
    '""',
    '"1:30"',
    '3600',
    '3600.5',
    '-1',
    '86400',
    '"3600"',
    'null',
    'true',
    '"10:60"',
    '"4:30pm"',
    '"10-30"',
    '"10:30x"',
    '"10:30:"',
    '"10:30:5"',
    '"10:30:61"',
    '"10:30:10."',
    '"10:30+1"',
    '"10:30+25:00"',
    '"10:30+10:60"',
    '"1a:30"',
    '"10:3a"',
    '"10:30-05:00"',
    '"2024-01-05T10:30"',
    '"INFO"',
    '"W"',
    '"WARN"',
    '"info"',
    '1',
    'null',
    '"x"',
    '"y"',
    'null',
    '"y''"',
    '"yy"',
    '5',
    '[1, "2"]',
    '"ab"',
    '{"a": 1}',
    '[1, "x", null]',
    'null',
    '[]',
    '{"a": "1"}',
    '{"a": "x", "b": null}',
    '[1]',
    'null',
    '{}',
    'null',
    '"x"',
    '"5"',
    '[{"a": 1, "b": null}]',
    '[{"a": 1}, {"c": "q"}, 3]',
    '0.3',
    '1.25',
    '7',
    '1.5',
    '2',
    '1.4',
    '"3"',
    '3',
    '7',
    '8',
    '"4"',
    '""',
    '"'#195#169#195#169#195#169#195#169'"',
    '"abc"',
    '"'#195#169'"',
    '{"a": 1}',
    '[1, 2]',
    '[1]');

  CASE_RESULTS: array[0..250] of string = (
    '''a''',
    '1 validation error'#10'  Input should be a valid string [type=stri' +
    'ng_type, input_value=1, input_type=int]',
    '1 validation error'#10'  Input should be a valid string [type=stri' +
    'ng_type, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid string [type=stri' +
    'ng_type, input_value=True, input_type=bool]',
    '''''',
    '"'#195#169'''"',
    '1 validation error'#10'  Input should be a valid string [type=stri' +
    'ng_type, input_value=[''x''], input_type=list]',
    '1 validation error'#10'  Input should be a valid string [type=stri' +
    'ng_type, input_value=1.5, input_type=float]',
    '1',
    '1',
    '1 validation error'#10'  Input should be a valid integer, got a nu' +
    'mber with a fractional part [type=int_from_float, input_value=1.5,' +
    ' input_type=float]',
    '1',
    '1',
    '1',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1.5''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''a'',' +
    ' input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value='''', ' +
    'input_type=str]',
    '1',
    '1 validation error'#10'  Input should be a valid integer [type=int' +
    '_type, input_value=None, input_type=NoneType]',
    '1000',
    '5',
    '-3',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1e3''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer [type=int' +
    '_type, input_value=[], input_type=list]',
    '5',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''--1''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1__0' +
    ''', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''_1''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1_''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1.''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''.0''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''+'',' +
    ' input_type=str]',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''1.0_' +
    '0'', input_type=str]',
    '9223372036854775807',
    '-5',
    '1.0',
    '1.5',
    '1.5',
    '2.0',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''x'', ' +
    'input_type=str]',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value='''', i' +
    'nput_type=str]',
    '1.0',
    '1 validation error'#10'  Input should be a valid number [type=floa' +
    't_type, input_value=None, input_type=NoneType]',
    'nan',
    'inf',
    '10.5',
    '1000.0',
    '0.5',
    '5.0',
    '1 validation error'#10'  Input should be a valid number [type=floa' +
    't_type, input_value=[], input_type=list]',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''0x10''' +
    ', input_type=str]',
    'inf',
    '-inf',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''1e'',' +
    ' input_type=str]',
    '100.0',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''.'', ' +
    'input_type=str]',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''-'', ' +
    'input_type=str]',
    '100000.0',
    '1 validation error'#10'  Input should be a valid number, unable to' +
    ' parse string as a number [type=float_parsing, input_value=''1.5.2' +
    ''', input_type=str]',
    'nan',
    'True',
    'True',
    'False',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value=2, input_type=in' +
    't]',
    'True',
    '1 validation error'#10'  Input should be a valid boolean [type=boo' +
    'l_type, input_value=0.5, input_type=float]',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value=2.0, input_type=' +
    'float]',
    'True',
    'False',
    'True',
    'True',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value=''x'', input_typ' +
    'e=str]',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value='''', input_type' +
    '=str]',
    '1 validation error'#10'  Input should be a valid boolean [type=boo' +
    'l_type, input_value=None, input_type=NoneType]',
    'True',
    'False',
    '1 validation error'#10'  Input should be a valid boolean [type=boo' +
    'l_type, input_value=[], input_type=list]',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value='' yes'', input_' +
    'type=str]',
    '1 validation error'#10'  Input should be a valid boolean, unable t' +
    'o interpret input [type=bool_parsing, input_value=''1.0'', input_t' +
    'ype=str]',
    'datetime.date(2024, 1, 5)',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    '''2024-1-5'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid date separator, expected `-` [type=date_from_datetime_par' +
    'sing, input_value=''2024/01/05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    ''''', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' month value is outside expected range of 1-12 [type=date_from_dat' +
    'etime_parsing, input_value=''2024-13-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' day value is outside expected range [type=date_from_datetime_pars' +
    'ing, input_value=''2024-02-30'', input_type=str]',
    'datetime.date(2024, 1, 5)',
    '1 validation error'#10'  Datetimes provided to dates should have z' +
    'ero time - e.g. be exact dates [type=date_from_datetime_inexact, i' +
    'nput_value=''2024-01-05T01:00:00'', input_type=str]',
    '1 validation error'#10'  Datetimes provided to dates should have z' +
    'ero time - e.g. be exact dates [type=date_from_datetime_inexact, i' +
    'nput_value=''20240105'', input_type=str]',
    'datetime.date(2024, 1, 1)',
    '1 validation error'#10'  Datetimes provided to dates should have z' +
    'ero time - e.g. be exact dates [type=date_from_datetime_inexact, i' +
    'nput_value=''1704067201'', input_type=str]',
    'datetime.date(2024, 1, 1)',
    '1 validation error'#10'  Datetimes provided to dates should have z' +
    'ero time - e.g. be exact dates [type=date_from_datetime_inexact, i' +
    'nput_value=1704067201, input_type=int]',
    '1 validation error'#10'  Datetimes provided to dates should have z' +
    'ero time - e.g. be exact dates [type=date_from_datetime_inexact, i' +
    'nput_value=1.5, input_type=float]',
    '1 validation error'#10'  Input should be a valid date [type=date_t' +
    'ype, input_value=True, input_type=bool]',
    '1 validation error'#10'  Input should be a valid date [type=date_t' +
    'ype, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    '''x'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid datetime separator, expected `T`, `t`, `_` or space [type' +
    '=date_from_datetime_parsing, input_value=''2024-01-05x'', input_ty' +
    'pe=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    '''2024-01-05T'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid character in year [type=date_from_datetime_parsing, input' +
    '_value=''  2024-01-05 '', input_type=str]',
    'datetime.date(1970, 1, 4)',
    'datetime.date(1969, 12, 31)',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    '''2024-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid character in year [type=date_from_datetime_parsing, input' +
    '_value=''202a-01-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid character in month [type=date_from_datetime_parsing, inpu' +
    't_value=''2024-a1-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid character in day [type=date_from_datetime_parsing, input_' +
    'value=''2024-01-a1'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date [type=date_t' +
    'ype, input_value=[], input_type=list]',
    '1 validation error'#10'  Input should be a valid date [type=date_t' +
    'ype, input_value={}, input_type=dict]',
    'datetime.date(2024, 1, 5)',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid date separator, expected `-` [type=date_from_datetime_par' +
    'sing, input_value=''2024-01x05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' month value is outside expected range of 1-12 [type=date_from_dat' +
    'etime_parsing, input_value=''2024-00-05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid timezone hour [type=date_from_datetime_parsing, input_val' +
    'ue=''2024-01-05T00:00+aa:00'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' timezone minute value is outside expected range of 0-59 [type=dat' +
    'e_from_datetime_parsing, input_value=''2024-01-05T00:00+01:60'', i' +
    'nput_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' timezone offset must be less than 24 hours [type=date_from_dateti' +
    'me_parsing, input_value=''2024-01-05T00:00+24:00'', input_type=str' +
    ']',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid time separator, expected `:` [type=date_from_datetime_par' +
    'sing, input_value=''2024-01-05T00-00'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' second fraction digits missing after `.` [type=date_from_datetime' +
    '_parsing, input_value=''2024-01-05T00:00:00.'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid timezone sign [type=date_from_datetime_parsing, input_val' +
    'ue=''2024-01-05T00:00:00x'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' input is too short [type=date_from_datetime_parsing, input_value=' +
    '''2024-01-05T00:0'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' minute value is outside expected range of 0-59 [type=date_from_da' +
    'tetime_parsing, input_value=''2024-01-05T00:61'', input_type=str]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' second value is outside expected range of 0-59 [type=date_from_da' +
    'tetime_parsing, input_value=''2024-01-05T00:00:61'', input_type=st' +
    'r]',
    '1 validation error'#10'  Input should be a valid date or datetime,' +
    ' invalid character in second [type=date_from_datetime_parsing, inp' +
    'ut_value=''2024-01-05T00:00:1'', input_type=str]',
    'datetime.datetime(2024, 1, 5, 0, 0)',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' input is too short [type=datetime_from_date_parsing, input_value=' +
    '''2024-1-5'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid date separator, expected `-` [type=datetime_from_date_par' +
    'sing, input_value=''2024/01/05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' input is too short [type=datetime_from_date_parsing, input_value=' +
    ''''', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' month value is outside expected range of 1-12 [type=datetime_from' +
    '_date_parsing, input_value=''2024-13-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' day value is outside expected range [type=datetime_from_date_pars' +
    'ing, input_value=''2024-02-30'', input_type=str]',
    'datetime.datetime(2024, 1, 5, 0, 0)',
    'datetime.datetime(2024, 1, 5, 1, 0)',
    'datetime.datetime(1970, 8, 23, 6, 15, 5, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, 1, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, 1, tzinfo=TzInfo(0))',
    'datetime.datetime(1970, 1, 1, 0, 0, 1, 500000, tzinfo=TzInfo(0))',
    '1 validation error'#10'  Input should be a valid datetime [type=da' +
    'tetime_type, input_value=True, input_type=bool]',
    '1 validation error'#10'  Input should be a valid datetime [type=da' +
    'tetime_type, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' input is too short [type=datetime_from_date_parsing, input_value=' +
    '''x'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05x'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid character in year [type=datetime_from_date_parsing, input' +
    '_value=''  2024-01-05 '', input_type=str]',
    'datetime.datetime(1970, 1, 4, 0, 0, tzinfo=TzInfo(0))',
    'datetime.datetime(1969, 12, 31, 0, 0, tzinfo=TzInfo(0))',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' input is too short [type=datetime_from_date_parsing, input_value=' +
    '''2024-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid character in year [type=datetime_from_date_parsing, input' +
    '_value=''202a-01-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid character in month [type=datetime_from_date_parsing, inpu' +
    't_value=''2024-a1-01'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid character in day [type=datetime_from_date_parsing, input_' +
    'value=''2024-01-a1'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime [type=da' +
    'tetime_type, input_value=[], input_type=list]',
    '1 validation error'#10'  Input should be a valid datetime [type=da' +
    'tetime_type, input_value={}, input_type=dict]',
    'datetime.datetime(2024, 1, 5, 0, 0, tzinfo=TzInfo(0))',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' invalid date separator, expected `-` [type=datetime_from_date_par' +
    'sing, input_value=''2024-01x05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' month value is outside expected range of 1-12 [type=datetime_from' +
    '_date_parsing, input_value=''2024-00-05'', input_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00+aa:00'', input' +
    '_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00+01:60'', input' +
    '_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00+24:00'', input' +
    '_type=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00-00'', input_type=' +
    'str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00:00.'', input_t' +
    'ype=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00:00x'', input_t' +
    'ype=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:0'', input_type=s' +
    'tr]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:61'', input_type=' +
    'str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00:61'', input_ty' +
    'pe=str]',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T00:00:1'', input_typ' +
    'e=str]',
    'datetime.datetime(2024, 1, 5, 10, 11, 12)',
    'datetime.datetime(2024, 1, 5, 10, 11)',
    'datetime.datetime(2024, 1, 5, 10, 11, 12, 123456, tzinfo=TzInfo(0)' +
    ')',
    'datetime.datetime(2024, 1, 5, 10, 11, 12, tzinfo=TzInfo(7200))',
    'datetime.datetime(2024, 1, 5, 10, 11, 12, tzinfo=TzInfo(-5400))',
    'datetime.datetime(2024, 1, 5, 10, 11, 12)',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05T25:00:00'', input_ty' +
    'pe=str]',
    'datetime.datetime(2016, 6, 15, 17, 57, 54, 715000)',
    'datetime.datetime(2024, 1, 1, 0, 0, 0, 500000, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, 0, 123000, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 1, 0, 0, 0, 250000, tzinfo=TzInfo(0))',
    'datetime.datetime(2024, 1, 5, 10, 11, 12, tzinfo=TzInfo(0))',
    '1 validation error'#10'  Input should be a valid datetime or date,' +
    ' unexpected extra characters at the end of the input [type=datetim' +
    'e_from_date_parsing, input_value=''2024-01-05X10:11'', input_type=' +
    'str]',
    'datetime.datetime(1969, 12, 31, 23, 59, 59, 500000, tzinfo=TzInfo(' +
    '0))',
    'datetime.time(4, 30)',
    'datetime.time(19, 57, 1)',
    'datetime.time(10, 11, 12, 500000)',
    'datetime.time(10, 11, tzinfo=TzInfo(0))',
    'datetime.time(10, 11, tzinfo=TzInfo(3600))',
    '1 validation error'#10'  Input should be in a valid time format, h' +
    'our value is outside expected range of 0-23 [type=time_parsing, in' +
    'put_value=''25:00'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nput is too short [type=time_parsing, input_value='''', input_type' +
    '=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nput is too short [type=time_parsing, input_value=''1:30'', input_' +
    'type=str]',
    'datetime.time(1, 0, tzinfo=TzInfo(0))',
    'datetime.time(1, 0, 0, 500000, tzinfo=TzInfo(0))',
    '1 validation error'#10'  Input should be in a valid time format, t' +
    'ime in seconds should be positive [type=time_parsing, input_value=' +
    '-1, input_type=int]',
    '1 validation error'#10'  Input should be in a valid time format, n' +
    'umeric times may not exceed 86,399 seconds [type=time_parsing, inp' +
    'ut_value=86400, input_type=int]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nput is too short [type=time_parsing, input_value=''3600'', input_' +
    'type=str]',
    '1 validation error'#10'  Input should be a valid time [type=time_t' +
    'ype, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid time [type=time_t' +
    'ype, input_value=True, input_type=bool]',
    '1 validation error'#10'  Input should be in a valid time format, m' +
    'inute value is outside expected range of 0-59 [type=time_parsing, ' +
    'input_value=''10:60'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid character in hour [type=time_parsing, input_value=''4:30pm''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid time separator, expected `:` [type=time_parsing, input_valu' +
    'e=''10-30'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid timezone sign [type=time_parsing, input_value=''10:30x'', i' +
    'nput_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid character in second [type=time_parsing, input_value=''10:30' +
    ':'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid character in second [type=time_parsing, input_value=''10:30' +
    ':5'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, s' +
    'econd value is outside expected range of 0-59 [type=time_parsing, ' +
    'input_value=''10:30:61'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, s' +
    'econd fraction digits missing after `.` [type=time_parsing, input_' +
    'value=''10:30:10.'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid timezone hour [type=time_parsing, input_value=''10:30+1'', ' +
    'input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, t' +
    'imezone offset must be less than 24 hours [type=time_parsing, inpu' +
    't_value=''10:30+25:00'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, t' +
    'imezone minute value is outside expected range of 0-59 [type=time_' +
    'parsing, input_value=''10:30+10:60'', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid character in hour [type=time_parsing, input_value=''1a:30''' +
    ', input_type=str]',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid character in minute [type=time_parsing, input_value=''10:3a' +
    ''', input_type=str]',
    'datetime.time(10, 30, tzinfo=TzInfo(-18000))',
    '1 validation error'#10'  Input should be in a valid time format, i' +
    'nvalid time separator, expected `:` [type=time_parsing, input_valu' +
    'e=''2024-01-05T10:30'', input_type=str]',
    '<Level.INFO: ''INFO''>',
    '<Level.WARN: ''W''>',
    '1 validation error'#10'  Input should be ''DEBUG'', ''INFO'' or ''' +
    'W'' [type=enum, input_value=''WARN'', input_type=str]',
    '1 validation error'#10'  Input should be ''DEBUG'', ''INFO'' or ''' +
    'W'' [type=enum, input_value=''info'', input_type=str]',
    '1 validation error'#10'  Input should be ''DEBUG'', ''INFO'' or ''' +
    'W'' [type=enum, input_value=1, input_type=int]',
    '1 validation error'#10'  Input should be ''DEBUG'', ''INFO'' or ''' +
    'W'' [type=enum, input_value=None, input_type=NoneType]',
    '''x''',
    '1 validation error'#10'  Input should be ''x'' [type=literal_error' +
    ', input_value=''y'', input_type=str]',
    '1 validation error'#10'  Input should be ''x'' [type=literal_error' +
    ', input_value=None, input_type=NoneType]',
    '"y''"',
    '1 validation error'#10'  Input should be ''x'', "y''" or ''z'' [ty' +
    'pe=literal_error, input_value=''yy'', input_type=str]',
    '1 validation error'#10'  Input should be ''x'', "y''" or ''z'' [ty' +
    'pe=literal_error, input_value=5, input_type=int]',
    '[1, 2]',
    '1 validation error'#10'  Input should be a valid list [type=list_t' +
    'ype, input_value=''ab'', input_type=str]',
    '1 validation error'#10'  Input should be a valid list [type=list_t' +
    'ype, input_value={''a'': 1}, input_type=dict]',
    '2 validation errors'#10'1'#10'  Input should be a valid integer, u' +
    'nable to parse string as an integer [type=int_parsing, input_value' +
    '=''x'', input_type=str]'#10'2'#10'  Input should be a valid intege' +
    'r [type=int_type, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid list [type=list_t' +
    'ype, input_value=None, input_type=NoneType]',
    '[]',
    '{''a'': 1}',
    '2 validation errors'#10'a'#10'  Input should be a valid integer, u' +
    'nable to parse string as an integer [type=int_parsing, input_value' +
    '=''x'', input_type=str]'#10'b'#10'  Input should be a valid intege' +
    'r [type=int_type, input_value=None, input_type=NoneType]',
    '1 validation error'#10'  Input should be a valid dictionary [type=' +
    'dict_type, input_value=[1], input_type=list]',
    '1 validation error'#10'  Input should be a valid dictionary [type=' +
    'dict_type, input_value=None, input_type=NoneType]',
    '{}',
    'None',
    '1 validation error'#10'  Input should be a valid integer, unable t' +
    'o parse string as an integer [type=int_parsing, input_value=''x'',' +
    ' input_type=str]',
    '5',
    '[{''a'': 1.0, ''b'': None}]',
    '2 validation errors'#10'1.c'#10'  Input should be a valid number, ' +
    'unable to parse string as a number [type=float_parsing, input_valu' +
    'e=''q'', input_type=str]'#10'2'#10'  Input should be a valid dicti' +
    'onary [type=dict_type, input_value=3, input_type=int]',
    '0.3',
    '1 validation error'#10'  Input should be a multiple of 0.1 [type=m' +
    'ultiple_of, input_value=1.25, input_type=float]',
    '7.0',
    '1.5',
    '1 validation error'#10'  Input should be less than 2 [type=less_th' +
    'an, input_value=2, input_type=int]',
    '1 validation error'#10'  Input should be greater than or equal to ' +
    '1.5 [type=greater_than_equal, input_value=1.4, input_type=float]',
    '1 validation error'#10'  Input should be less than 2 [type=less_th' +
    'an, input_value=''3'', input_type=str]',
    '1 validation error'#10'  Input should be greater than 3 [type=grea' +
    'ter_than, input_value=3, input_type=int]',
    '7',
    '1 validation error'#10'  Input should be less than or equal to 7 [' +
    'type=less_than_equal, input_value=8, input_type=int]',
    '4',
    '1 validation error'#10'  String should have at least 1 character [' +
    'type=string_too_short, input_value='''', input_type=str]',
    '1 validation error'#10'  String should have at most 3 characters [' +
    'type=string_too_long, input_value='''#195#169#195#169#195#169#195#169 +
    ''', input_type=str]',
    '''abc''',
    '1 validation error'#10'  String should have at least 2 characters ' +
    '[type=string_too_short, input_value='''#195#169''', input_type=str' +
    ']',
    '1 validation error'#10'  Dictionary should have at least 2 items a' +
    'fter validation, not 1 [type=too_short, input_value={''a'': 1}, in' +
    'put_type=dict]',
    '1 validation error'#10'  List should have at most 1 item after val' +
    'idation, not 2 [type=too_long, input_value=[1, 2], input_type=list' +
    ']',
    '[1]');

  KIND_SCHEMAS: array[0..20] of string = (
    '{"type": "string"}',
    '{"type": "integer"}',
    '{"type": "number"}',
    '{"type": "boolean"}',
    '{"format": "date", "type": "string"}',
    '{"format": "date-time", "type": "string"}',
    '{"format": "time", "type": "string"}',
    '{"enum": ["DEBUG", "INFO", "W"], "title": "Level", "type": "string' +
    '"}',
    '{"const": "x", "type": "string"}',
    '{"enum": ["x", "y''", "z"], "type": "string"}',
    '{"items": {"type": "integer"}, "type": "array"}',
    '{"additionalProperties": {"type": "integer"}, "type": "object"}',
    '{"anyOf": [{"type": "integer"}, {"type": "null"}]}',
    '{"items": {"additionalProperties": {"anyOf": [{"type": "number"}, ' +
    '{"type": "null"}]}, "type": "object"}, "type": "array"}',
    '{"multipleOf": 0.1, "type": "number"}',
    '{"exclusiveMaximum": 2, "minimum": 1.5, "type": "number"}',
    '{"exclusiveMinimum": 3, "maximum": 7, "type": "integer"}',
    '{"maxLength": 3, "minLength": 1, "type": "string"}',
    '{"minLength": 2, "type": "string"}',
    '{"additionalProperties": {"type": "integer"}, "minProperties": 2, ' +
    '"type": "object"}',
    '{"items": {"type": "integer"}, "maxItems": 1, "type": "array"}');

  ENTRIES: array[0..9] of string = (
    '{"date": "2024-01-02T03:04:05.5Z", "level": "INFO", "module": "abc' +
    '", "High/Low": "H"}',
    '{"date": "2024-01-02T03:04:05.5Z", "level": "INFO", "module": "abc' +
    '", "High/Low": "H", "pts": [{"x": 1}, {"x": "1e300", "y": 1e-05}],' +
    ' "p": {"x": 2, "y": "3"}, "m": {"k": 1}, "t": "01:02:03.25+05:30",' +
    ' "b": "no", "x": [1, null, {"q": 2.5}], "n": 8, "f": "1e-7", "tags' +
    '": []}',
    '{"date": "2024-06-01 10:00-03:30", "level": "INFO", "module": "abc' +
    '", "High/Low": "H", "pts": [{"x": 1}, {"x": 1000000000000000.0, "y' +
    '": 0.00015}], "p": {"x": 2, "y": "3"}, "m": {"k": 1}, "t": "01:02:' +
    '03.25+05:30", "b": "no", "x": [1, null, {"q": 2.5}], "n": 8, "f": ' +
    '"1e-2", "tags": ["1", "'#195#169'"], "day": "2020-02-29"}',
    '{}',
    '{"date": "x", "level": "z", "lit": "c", "module": "a b c d e f", "' +
    'n": 0, "f": 0, "pts": [{"y": 1}, 3], "tags": [], "m": {"a": "b"}, ' +
    '"p": 5, "bad": 1, "high_low": "x", "t": "'#195#169#195#169#195#169 +
    #195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169 +
    #195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169 +
    #195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169 +
    #195#169#195#169#195#169#195#169#195#169#195#169'"}',
    '{"date": "2024-01-02T03:04:05.5Z", "level": "INFO", "module": "a!"' +
    ', "High/Low": "H", "n": 11, "f": 3, "tags": [1, "2", "3"]}',
    '{"date": "2024-01-02T03:04:05.5Z", "level": "INFO", "module": "abc' +
    '", "High/Low": null, "n": 3, "tags": ["1", "2", "3"]}',
    '"x"',
    'null',
    '[{"date": "2024-01-02T03:04:05.5Z", "level": "INFO", "module": "ab' +
    'c", "High/Low": "H"}]');

  ENTRY_RESULTS: array[0..9] of string = (
    'Entry(date=datetime.datetime(2024, 1, 2, 3, 4, 5, 500000, tzinfo=T' +
    'zInfo(0)), day=datetime.date(2024, 1, 2), t=None, level=<Level.INF' +
    'O: ''INFO''>, lit=''a'', module=''abc'', n=2, f=1.0, pts=[], tags=' +
    '[''q''], m={}, p=None, b=True, x=None, high_low=''H'', some_text1_' +
    'here='''#195#169'"\n'')',
    '1 validation error for Entry'#10'tags'#10'  List should have at le' +
    'ast 1 item after validation, not 0 [type=too_short, input_value=[]' +
    ', input_type=list]',
    'Entry(date=datetime.datetime(2024, 6, 1, 10, 0, tzinfo=TzInfo(-126' +
    '00)), day=datetime.date(2020, 2, 29), t=datetime.time(1, 2, 3, 250' +
    '000, tzinfo=TzInfo(19800)), level=<Level.INFO: ''INFO''>, lit=''a''' +
    ', module=''abc'', n=8, f=0.01, pts=[Point(x=1.0, y=0.0), Point(x=1' +
    '000000000000000.0, y=0.00015)], tags=[''1'', '''#195#169'''], m={''' +
    'k'': 1}, p=Point(x=2.0, y=3.0), b=False, x=[1, None, {''q'': 2.5}]' +
    ', high_low=''H'', some_text1_here='''#195#169'"\n'')',
    '4 validation errors for Entry'#10'date'#10'  Field required [type=' +
    'missing, input_value={}, input_type=dict]'#10'level'#10'  Field re' +
    'quired [type=missing, input_value={}, input_type=dict]'#10'module'#10 +
    '  Field required [type=missing, input_value={}, input_type=dict]'#10 +
    'High/Low'#10'  Field required [type=missing, input_value={}, input' +
    '_type=dict]',
    '15 validation errors for Entry'#10'date'#10'  Input should be a va' +
    'lid datetime or date, input is too short [type=datetime_from_date_' +
    'parsing, input_value=''x'', input_type=str]'#10't'#10'  Input shou' +
    'ld be in a valid time format, invalid character in hour [type=time' +
    '_parsing, input_value='''#195#169#195#169#195#169#195#169#195#169#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169'...'#195#169#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169 +
    #195#169''', input_type=str]'#10'level'#10'  Input should be ''DEBU' +
    'G'', ''INFO'' or ''W'' [type=enum, input_value=''z'', input_type=s' +
    'tr]'#10'lit'#10'  Input should be ''a'' or ''b'' [type=literal_err' +
    'or, input_value=''c'', input_type=str]'#10'module'#10'  String sho' +
    'uld have at most 5 characters [type=string_too_long, input_value=''' +
    'a b c d e f'', input_type=str]'#10'n'#10'  Input should be greater' +
    ' than or equal to 1 [type=greater_than_equal, input_value=0, input' +
    '_type=int]'#10'f'#10'  Input should be greater than 0 [type=greate' +
    'r_than, input_value=0, input_type=int]'#10'pts.0.x'#10'  Field req' +
    'uired [type=missing, input_value={''y'': 1}, input_type=dict]'#10'p' +
    'ts.1'#10'  Input should be a valid dictionary or instance of Point' +
    ' [type=model_type, input_value=3, input_type=int]'#10'tags'#10'  L' +
    'ist should have at least 1 item after validation, not 0 [type=too_' +
    'short, input_value=[], input_type=list]'#10'm.a'#10'  Input should' +
    ' be a valid integer, unable to parse string as an integer [type=in' +
    't_parsing, input_value=''b'', input_type=str]'#10'p'#10'  Input sh' +
    'ould be a valid dictionary or instance of Point [type=model_type, ' +
    'input_value=5, input_type=int]'#10'High/Low'#10'  Field required [' +
    'type=missing, input_value={''date'': ''x'', ''level'': ''z...'#195 +
    #169#195#169#195#169#195#169#195#169#195#169#195#169#195#169#195#169 +
    #195#169#195#169'''}, input_type=dict]'#10'bad'#10'  Extra inputs a' +
    're not permitted [type=extra_forbidden, input_value=1, input_type=' +
    'int]'#10'high_low'#10'  Extra inputs are not permitted [type=extra' +
    '_forbidden, input_value=''x'', input_type=str]',
    '4 validation errors for Entry'#10'module'#10'  String should match' +
    ' pattern ''^\w+$'' [type=string_pattern_mismatch, input_value=''a!' +
    ''', input_type=str]'#10'n'#10'  Input should be a multiple of 2 [t' +
    'ype=multiple_of, input_value=11, input_type=int]'#10'f'#10'  Input' +
    ' should be less than or equal to 2.5 [type=less_than_equal, input_' +
    'value=3, input_type=int]'#10'tags'#10'  List should have at most 2' +
    ' items after validation, not 3 [type=too_long, input_value=[1, ''2' +
    ''', ''3''], input_type=list]',
    '3 validation errors for Entry'#10'n'#10'  Input should be a multip' +
    'le of 2 [type=multiple_of, input_value=3, input_type=int]'#10'tags' +
    #10'  List should have at most 2 items after validation, not 3 [typ' +
    'e=too_long, input_value=[''1'', ''2'', ''3''], input_type=list]'#10 +
    'High/Low'#10'  Input should be a valid string [type=string_type, i' +
    'nput_value=None, input_type=NoneType]',
    '1 validation error for Entry'#10'  Input should be a valid diction' +
    'ary or instance of Entry [type=model_type, input_value=''x'', inpu' +
    't_type=str]',
    '1 validation error for Entry'#10'  Input should be a valid diction' +
    'ary or instance of Entry [type=model_type, input_value=None, input' +
    '_type=NoneType]',
    '1 validation error for Entry'#10'  Input should be a valid diction' +
    'ary or instance of Entry [type=model_type, input_value=[{''date'':' +
    ' ''2024-01-02T03:...''abc'', ''High/Low'': ''H''}], input_type=lis' +
    't]');

  ENTRY_DUMPS: array[0..9] of string = (
    '{"date":"2024-01-02T03:04:05.500000Z","day":"2024-01-02","t":null,' +
    '"level":"INFO","lit":"a","module":"abc","n":2,"f":1.0,"pts":[],"ta' +
    'gs":["q"],"m":{},"p":null,"b":true,"x":null,"high_low":"H","some_t' +
    'ext1_here":"'#195#169'\"\n"}',
    '',
    '{"date":"2024-06-01T10:00:00-03:30","day":"2020-02-29","t":"01:02:' +
    '03.250000+05:30","level":"INFO","lit":"a","module":"abc","n":8,"f"' +
    ':0.01,"pts":[{"x":1.0,"y":0.0},{"x":1000000000000000.0,"y":0.00015' +
    '}],"tags":["1","'#195#169'"],"m":{"k":1},"p":{"x":2.0,"y":3.0},"b"' +
    ':false,"x":[1,null,{"q":2.5}],"high_low":"H","some_text1_here":"'#195 +
    #169'\"\n"}',
    '',
    '',
    '',
    '',
    '',
    '',
    '');

  TIDES: array[0..3] of string = (
    '{"time": "11:00", "height": 1.5}',
    '{"time": "09:00", "height": -1}',
    '{"time": "11:00", "height": 9}',
    '{"time": "x", "height": 9}');

  TIDE_RESULTS: array[0..3] of string = (
    'Tide(time=datetime.time(11, 0), height=1.5)',
    '2 validation errors for Tide'#10'time'#10'  Assertion failed, dark' +
    ' [type=assertion_error, input_value=''09:00'', input_type=str]'#10 +
    'height'#10'  Value error, negative [type=value_error, input_value=' +
    '-1, input_type=int]',
    '1 validation error for Tide'#10'  Value error, too high [type=valu' +
    'e_error, input_value={''time'': ''11:00'', ''height'': 9}, input_t' +
    'ype=dict]',
    '1 validation error for Tide'#10'time'#10'  Input should be in a va' +
    'lid time format, input is too short [type=time_parsing, input_valu' +
    'e=''x'', input_type=str]');

  ENTRY_PRETTY = '{'#10'  "date": "2024-06-01T10:00:00-03:30",'#10'  "day": "2020-02' +
    '-29",'#10'  "t": "01:02:03.250000+05:30",'#10'  "level": "INFO",'#10 +
    '  "lit": "a",'#10'  "module": "abc",'#10'  "n": 8,'#10'  "f": 0.01' +
    ','#10'  "pts": ['#10'    {'#10'      "x": 1.0,'#10'      "y": 0.0'#10 +
    '    },'#10'    {'#10'      "x": 1000000000000000.0,'#10'      "y":' +
    ' 0.00015'#10'    }'#10'  ],'#10'  "tags": ['#10'    "1",'#10'    "' +
    #195#169'"'#10'  ],'#10'  "m": {'#10'    "k": 1'#10'  },'#10'  "p":' +
    ' {'#10'    "x": 2.0,'#10'    "y": 3.0'#10'  },'#10'  "b": false,'#10 +
    '  "x": ['#10'    1,'#10'    null,'#10'    {'#10'      "q": 2.5'#10 +
    '    }'#10'  ],'#10'  "high_low": "H",'#10'  "some_text1_here": "'#195 +
    #169'\"\n"'#10'}';

  ENTRY_SCHEMA = '{"$defs": {"Level": {"enum": ["DEBUG", "INFO", "W"], "title": "Lev' +
    'el", "type": "string"}, "Point": {"properties": {"x": {"title": "X' +
    '", "type": "number"}, "y": {"default": 0.0, "title": "Y", "type": ' +
    '"number"}}, "required": ["x"], "title": "Point", "type": "object"}' +
    '}, "additionalProperties": false, "properties": {"date": {"format"' +
    ': "date-time", "title": "Date", "type": "string"}, "day": {"defaul' +
    't": "2024-01-02", "description": "A day", "format": "date", "title' +
    '": "Day", "type": "string"}, "t": {"anyOf": [{"format": "time", "t' +
    'ype": "string"}, {"type": "null"}], "default": null, "title": "T"}' +
    ', "level": {"$ref": "#/$defs/Level"}, "lit": {"default": "a", "enu' +
    'm": ["a", "b"], "title": "Lit", "type": "string"}, "module": {"max' +
    'Length": 5, "minLength": 2, "pattern": "^\\w+$", "title": "Module"' +
    ', "type": "string"}, "n": {"default": 2, "exclusiveMaximum": 10, "' +
    'minimum": 1, "multipleOf": 2, "title": "N", "type": "integer"}, "f' +
    '": {"default": 1.0, "exclusiveMinimum": 0, "maximum": 2.5, "title"' +
    ': "F", "type": "number"}, "pts": {"default": [], "items": {"$ref":' +
    ' "#/$defs/Point"}, "title": "Pts", "type": "array"}, "tags": {"def' +
    'ault": ["q"], "items": {"type": "string"}, "maxItems": 2, "minItem' +
    's": 1, "title": "Tags", "type": "array"}, "m": {"additionalPropert' +
    'ies": {"type": "integer"}, "default": {}, "title": "M", "type": "o' +
    'bject"}, "p": {"anyOf": [{"$ref": "#/$defs/Point"}, {"type": "null' +
    '"}], "default": null}, "b": {"default": true, "title": "B", "type"' +
    ': "boolean"}, "x": {"default": null, "title": "X"}, "High/Low": {"' +
    'title": "High/Low", "type": "string"}, "some_text1_here": {"defaul' +
    't": "'#195#169'\"\n", "title": "Text", "type": "string"}}, "requir' +
    'ed": ["date", "level", "module", "High/Low"], "title": "Entry", "t' +
    'ype": "object"}';
