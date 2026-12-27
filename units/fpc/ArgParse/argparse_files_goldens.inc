{ Written by src/argparse_files_goldens.py with CPython 3.12.13; do not edit. }

const
  cFileTypeCases: array[0..239] of string = (
    '[{}, {}, ["-f", "in.txt"], ["ok", ["<_io.TextIOWrapper name=''in.t' +
    'xt'' mode=''r'' encoding=''utf-8''>"], ["one\ntwo\n"]]]',
    '[{}, {}, ["-f", "it''s"], ["ok", ["<_io.TextIOWrapper name=\"it''s' +
    '\" mode=''r'' encoding=''utf-8''>"], ["caf\u00e9\n"]]]',
    '[{}, {}, ["-f", "bad"], ["ok", ["<_io.TextIOWrapper name=''bad'' m' +
    'ode=''r'' encoding=''utf-8''>"], ["UnicodeDecodeError"]]]',
    '[{}, {}, ["-f", "nope"], ["error", "ArgumentError", "argument -f: ' +
    'can''t open ''nope'': [Errno 2] No such file or directory: ''nope''' +
    '"]]',
    '[{}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper name=''<stdin>''' +
    ' mode=''r'' encoding=''utf-8''>"], []]]',
    '[{}, {}, ["-f", "d/none"], ["error", "ArgumentError", "argument -f' +
    ': can''t open ''d/none'': [Errno 2] No such file or directory: ''d' +
    '/none''"]]',
    '[{}, {}, [], ["ok", [null], []]]',
    '[{}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"], ["ok", [' +
    '"<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''utf-8''>' +
    '", "<_io.TextIOWrapper name=\"it''s\" mode=''r'' encoding=''utf-8''' +
    '>", "<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''utf-' +
    '8''>"], ["one\ntwo\n", "caf\u00e9\n", "one\ntwo\n"]]]',
    '[{}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error", "Argument' +
    'Error", "argument -f: can''t open ''nope'': [Errno 2] No such file' +
    ' or directory: ''nope''"]]',
    '[{}, {"default": "in.txt"}, [], ["ok", ["<_io.TextIOWrapper name=''' +
    'in.txt'' mode=''r'' encoding=''utf-8''>"], ["one\ntwo\n"]]]',
    '[{}, {"default": "nope"}, [], ["error", "ArgumentError", "argument' +
    ' -f: can''t open ''nope'': [Errno 2] No such file or directory: ''' +
    'nope''"]]',
    '[{}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<_io.TextIOWr' +
    'apper name=''in.txt'' mode=''r'' encoding=''utf-8''>"], ["one\ntwo' +
    '\n"]]]',
    '[{}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "ArgumentErro' +
    'r", "argument -f: invalid choice: \"<_io.TextIOWrapper name=''in.t' +
    'xt'' mode=''r'' encoding=''utf-8''>\" (choose from a)"]]',
    '[{}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"], ["ok", [' +
    '"<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''utf-8''>' +
    '", "<_io.TextIOWrapper name=''bad'' mode=''r'' encoding=''utf-8''>' +
    '"], ["one\ntwo\n", "UnicodeDecodeError"]]]',
    '[{"mode": "rb"}, {}, ["-f", "in.txt"], ["ok", ["<_io.BufferedReade' +
    'r name=''in.txt''>"], ["one\ntwo\n"]]]',
    '[{"mode": "rb"}, {}, ["-f", "it''s"], ["ok", ["<_io.BufferedReader' +
    ' name=\"it''s\">"], ["caf\u00c3\u00a9\n"]]]',
    '[{"mode": "rb"}, {}, ["-f", "bad"], ["ok", ["<_io.BufferedReader n' +
    'ame=''bad''>"], ["\u00ff\n"]]]',
    '[{"mode": "rb"}, {}, ["-f", "nope"], ["error", "ArgumentError", "a' +
    'rgument -f: can''t open ''nope'': [Errno 2] No such file or direct' +
    'ory: ''nope''"]]',
    '[{"mode": "rb"}, {}, ["-f", "-"], ["ok", ["<_io.BufferedReader nam' +
    'e=''<stdin>''>"], []]]',
    '[{"mode": "rb"}, {}, ["-f", "d/none"], ["error", "ArgumentError", ' +
    '"argument -f: can''t open ''d/none'': [Errno 2] No such file or di' +
    'rectory: ''d/none''"]]',
    '[{"mode": "rb"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "rb"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt' +
    '"], ["ok", ["<_io.BufferedReader name=''in.txt''>", "<_io.Buffered' +
    'Reader name=\"it''s\">", "<_io.BufferedReader name=''in.txt''>"], ' +
    '["one\ntwo\n", "caf\u00c3\u00a9\n", "one\ntwo\n"]]]',
    '[{"mode": "rb"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "rb"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error' +
    '", "ArgumentError", "argument -f: can''t open ''nope'': [Errno 2] ' +
    'No such file or directory: ''nope''"]]',
    '[{"mode": "rb"}, {"default": "in.txt"}, [], ["ok", ["<_io.Buffered' +
    'Reader name=''in.txt''>"], ["one\ntwo\n"]]]',
    '[{"mode": "rb"}, {"default": "nope"}, [], ["error", "ArgumentError' +
    '", "argument -f: can''t open ''nope'': [Errno 2] No such file or d' +
    'irectory: ''nope''"]]',
    '[{"mode": "rb"}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<' +
    '_io.BufferedReader name=''in.txt''>"], ["one\ntwo\n"]]]',
    '[{"mode": "rb"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "' +
    'ArgumentError", "argument -f: invalid choice: \"<_io.BufferedReade' +
    'r name=''in.txt''>\" (choose from a)"]]',
    '[{"mode": "rb"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad' +
    '"], ["ok", ["<_io.BufferedReader name=''in.txt''>", "<_io.Buffered' +
    'Reader name=''bad''>"], ["one\ntwo\n", "\u00ff\n"]]]',
    '[{"mode": "w"}, {}, ["-f", "in.txt"], ["ok", ["<_io.TextIOWrapper ' +
    'name=''in.txt'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {}, ["-f", "it''s"], ["ok", ["<_io.TextIOWrapper n' +
    'ame=\"it''s\" mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {}, ["-f", "bad"], ["ok", ["<_io.TextIOWrapper nam' +
    'e=''bad'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {}, ["-f", "nope"], ["ok", ["<_io.TextIOWrapper na' +
    'me=''nope'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper name=' +
    '''<stdout>'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {}, ["-f", "d/none"], ["error", "ArgumentError", "' +
    'argument -f: can''t open ''d/none'': [Errno 2] No such file or dir' +
    'ectory: ''d/none''"]]',
    '[{"mode": "w"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "w"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"' +
    '], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''w'' encoding' +
    '=''utf-8''>", "<_io.TextIOWrapper name=\"it''s\" mode=''w'' encodi' +
    'ng=''utf-8''>", "<_io.TextIOWrapper name=''in.txt'' mode=''w'' enc' +
    'oding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "w"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["ok", [' +
    '"<_io.TextIOWrapper name=''in.txt'' mode=''w'' encoding=''utf-8''>' +
    '", "<_io.TextIOWrapper name=''nope'' mode=''w'' encoding=''utf-8''' +
    '>"], []]]',
    '[{"mode": "w"}, {"default": "in.txt"}, [], ["ok", ["<_io.TextIOWra' +
    'pper name=''in.txt'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {"default": "nope"}, [], ["ok", ["<_io.TextIOWrapp' +
    'er name=''nope'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "w"}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<_' +
    'io.TextIOWrapper name=''in.txt'' mode=''w'' encoding=''utf-8''>"],' +
    ' []]]',
    '[{"mode": "w"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "A' +
    'rgumentError", "argument -f: invalid choice: \"<_io.TextIOWrapper ' +
    'name=''in.txt'' mode=''w'' encoding=''utf-8''>\" (choose from a)"]' +
    ']',
    '[{"mode": "w"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"' +
    '], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''w'' encoding' +
    '=''utf-8''>", "<_io.TextIOWrapper name=''bad'' mode=''w'' encoding' +
    '=''utf-8''>"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "in.txt"], ["ok", ["<_io.BufferedWrite' +
    'r name=''in.txt''>"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "it''s"], ["ok", ["<_io.BufferedWriter' +
    ' name=\"it''s\">"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "bad"], ["ok", ["<_io.BufferedWriter n' +
    'ame=''bad''>"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "nope"], ["ok", ["<_io.BufferedWriter ' +
    'name=''nope''>"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "-"], ["ok", ["<_io.BufferedWriter nam' +
    'e=''<stdout>''>"], []]]',
    '[{"mode": "wb"}, {}, ["-f", "d/none"], ["error", "ArgumentError", ' +
    '"argument -f: can''t open ''d/none'': [Errno 2] No such file or di' +
    'rectory: ''d/none''"]]',
    '[{"mode": "wb"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "wb"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt' +
    '"], ["ok", ["<_io.BufferedWriter name=''in.txt''>", "<_io.Buffered' +
    'Writer name=\"it''s\">", "<_io.BufferedWriter name=''in.txt''>"], ' +
    '[]]]',
    '[{"mode": "wb"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "wb"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["ok", ' +
    '["<_io.BufferedWriter name=''in.txt''>", "<_io.BufferedWriter name' +
    '=''nope''>"], []]]',
    '[{"mode": "wb"}, {"default": "in.txt"}, [], ["ok", ["<_io.Buffered' +
    'Writer name=''in.txt''>"], []]]',
    '[{"mode": "wb"}, {"default": "nope"}, [], ["ok", ["<_io.BufferedWr' +
    'iter name=''nope''>"], []]]',
    '[{"mode": "wb"}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<' +
    '_io.BufferedWriter name=''in.txt''>"], []]]',
    '[{"mode": "wb"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "' +
    'ArgumentError", "argument -f: invalid choice: \"<_io.BufferedWrite' +
    'r name=''in.txt''>\" (choose from a)"]]',
    '[{"mode": "wb"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad' +
    '"], ["ok", ["<_io.BufferedWriter name=''in.txt''>", "<_io.Buffered' +
    'Writer name=''bad''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "in.txt"], ["ok", ["<_io.TextIOWrapper ' +
    'name=''in.txt'' mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "it''s"], ["ok", ["<_io.TextIOWrapper n' +
    'ame=\"it''s\" mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "bad"], ["ok", ["<_io.TextIOWrapper nam' +
    'e=''bad'' mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "nope"], ["ok", ["<_io.TextIOWrapper na' +
    'me=''nope'' mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper name=' +
    '''<stdout>'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {}, ["-f", "d/none"], ["error", "ArgumentError", "' +
    'argument -f: can''t open ''d/none'': [Errno 2] No such file or dir' +
    'ectory: ''d/none''"]]',
    '[{"mode": "a"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "a"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"' +
    '], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''a'' encoding' +
    '=''utf-8''>", "<_io.TextIOWrapper name=\"it''s\" mode=''a'' encodi' +
    'ng=''utf-8''>", "<_io.TextIOWrapper name=''in.txt'' mode=''a'' enc' +
    'oding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "a"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["ok", [' +
    '"<_io.TextIOWrapper name=''in.txt'' mode=''a'' encoding=''utf-8''>' +
    '", "<_io.TextIOWrapper name=''nope'' mode=''a'' encoding=''utf-8''' +
    '>"], []]]',
    '[{"mode": "a"}, {"default": "in.txt"}, [], ["ok", ["<_io.TextIOWra' +
    'pper name=''in.txt'' mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {"default": "nope"}, [], ["ok", ["<_io.TextIOWrapp' +
    'er name=''nope'' mode=''a'' encoding=''utf-8''>"], []]]',
    '[{"mode": "a"}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<_' +
    'io.TextIOWrapper name=''in.txt'' mode=''a'' encoding=''utf-8''>"],' +
    ' []]]',
    '[{"mode": "a"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "A' +
    'rgumentError", "argument -f: invalid choice: \"<_io.TextIOWrapper ' +
    'name=''in.txt'' mode=''a'' encoding=''utf-8''>\" (choose from a)"]' +
    ']',
    '[{"mode": "a"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"' +
    '], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''a'' encoding' +
    '=''utf-8''>", "<_io.TextIOWrapper name=''bad'' mode=''a'' encoding' +
    '=''utf-8''>"], []]]',
    '[{"mode": "x"}, {}, ["-f", "in.txt"], ["error", "ArgumentError", "' +
    'argument -f: can''t open ''in.txt'': [Errno 17] File exists: ''in.' +
    'txt''"]]',
    '[{"mode": "x"}, {}, ["-f", "it''s"], ["error", "ArgumentError", "a' +
    'rgument -f: can''t open ''it''s'': [Errno 17] File exists: \"it''s' +
    '\""]]',
    '[{"mode": "x"}, {}, ["-f", "bad"], ["error", "ArgumentError", "arg' +
    'ument -f: can''t open ''bad'': [Errno 17] File exists: ''bad''"]]',
    '[{"mode": "x"}, {}, ["-f", "nope"], ["ok", ["<_io.TextIOWrapper na' +
    'me=''nope'' mode=''x'' encoding=''utf-8''>"], []]]',
    '[{"mode": "x"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper name=' +
    '''<stdout>'' mode=''w'' encoding=''utf-8''>"], []]]',
    '[{"mode": "x"}, {}, ["-f", "d/none"], ["error", "ArgumentError", "' +
    'argument -f: can''t open ''d/none'': [Errno 2] No such file or dir' +
    'ectory: ''d/none''"]]',
    '[{"mode": "x"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "x"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"' +
    '], ["error", "ArgumentError", "argument -f: can''t open ''in.txt''' +
    ': [Errno 17] File exists: ''in.txt''"]]',
    '[{"mode": "x"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "x"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error"' +
    ', "ArgumentError", "argument -f: can''t open ''in.txt'': [Errno 17' +
    '] File exists: ''in.txt''"]]',
    '[{"mode": "x"}, {"default": "in.txt"}, [], ["error", "ArgumentErro' +
    'r", "argument -f: can''t open ''in.txt'': [Errno 17] File exists: ' +
    '''in.txt''"]]',
    '[{"mode": "x"}, {"default": "nope"}, [], ["ok", ["<_io.TextIOWrapp' +
    'er name=''nope'' mode=''x'' encoding=''utf-8''>"], []]]',
    '[{"mode": "x"}, {"default": "nope"}, ["-f", "in.txt"], ["error", "' +
    'ArgumentError", "argument -f: can''t open ''in.txt'': [Errno 17] F' +
    'ile exists: ''in.txt''"]]',
    '[{"mode": "x"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "A' +
    'rgumentError", "argument -f: can''t open ''in.txt'': [Errno 17] Fi' +
    'le exists: ''in.txt''"]]',
    '[{"mode": "x"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"' +
    '], ["error", "ArgumentError", "argument -f: can''t open ''in.txt''' +
    ': [Errno 17] File exists: ''in.txt''"]]',
    '[{"mode": "q"}, {}, ["-f", "in.txt"], ["error", "ArgumentError", "' +
    'argument -f: invalid FileType(''q'') value: ''in.txt''"]]',
    '[{"mode": "q"}, {}, ["-f", "it''s"], ["error", "ArgumentError", "a' +
    'rgument -f: invalid FileType(''q'') value: \"it''s\""]]',
    '[{"mode": "q"}, {}, ["-f", "bad"], ["error", "ArgumentError", "arg' +
    'ument -f: invalid FileType(''q'') value: ''bad''"]]',
    '[{"mode": "q"}, {}, ["-f", "nope"], ["error", "ArgumentError", "ar' +
    'gument -f: invalid FileType(''q'') value: ''nope''"]]',
    '[{"mode": "q"}, {}, ["-f", "-"], ["error", "ArgumentError", "argum' +
    'ent -f: invalid FileType(''q'') value: ''-''"]]',
    '[{"mode": "q"}, {}, ["-f", "d/none"], ["error", "ArgumentError", "' +
    'argument -f: invalid FileType(''q'') value: ''d/none''"]]',
    '[{"mode": "q"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "q"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"' +
    '], ["error", "ArgumentError", "argument -f: invalid FileType(''q''' +
    ') value: ''in.txt''"]]',
    '[{"mode": "q"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "q"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error"' +
    ', "ArgumentError", "argument -f: invalid FileType(''q'') value: ''' +
    'in.txt''"]]',
    '[{"mode": "q"}, {"default": "in.txt"}, [], ["error", "ArgumentErro' +
    'r", "argument -f: invalid FileType(''q'') value: ''in.txt''"]]',
    '[{"mode": "q"}, {"default": "nope"}, [], ["error", "ArgumentError"' +
    ', "argument -f: invalid FileType(''q'') value: ''nope''"]]',
    '[{"mode": "q"}, {"default": "nope"}, ["-f", "in.txt"], ["error", "' +
    'ArgumentError", "argument -f: invalid FileType(''q'') value: ''in.' +
    'txt''"]]',
    '[{"mode": "q"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "A' +
    'rgumentError", "argument -f: invalid FileType(''q'') value: ''in.t' +
    'xt''"]]',
    '[{"mode": "q"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"' +
    '], ["error", "ArgumentError", "argument -f: invalid FileType(''q''' +
    ') value: ''in.txt''"]]',
    '[{"mode": ""}, {}, ["-f", "in.txt"], ["error", "ArgumentError", "a' +
    'rgument -f: invalid FileType('''') value: ''in.txt''"]]',
    '[{"mode": ""}, {}, ["-f", "it''s"], ["error", "ArgumentError", "ar' +
    'gument -f: invalid FileType('''') value: \"it''s\""]]',
    '[{"mode": ""}, {}, ["-f", "bad"], ["error", "ArgumentError", "argu' +
    'ment -f: invalid FileType('''') value: ''bad''"]]',
    '[{"mode": ""}, {}, ["-f", "nope"], ["error", "ArgumentError", "arg' +
    'ument -f: invalid FileType('''') value: ''nope''"]]',
    '[{"mode": ""}, {}, ["-f", "-"], ["error", "ArgumentError", "argume' +
    'nt -f: invalid FileType('''') value: ''-''"]]',
    '[{"mode": ""}, {}, ["-f", "d/none"], ["error", "ArgumentError", "a' +
    'rgument -f: invalid FileType('''') value: ''d/none''"]]',
    '[{"mode": ""}, {}, [], ["ok", [null], []]]',
    '[{"mode": ""}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt"]' +
    ', ["error", "ArgumentError", "argument -f: invalid FileType('''') ' +
    'value: ''in.txt''"]]',
    '[{"mode": ""}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": ""}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error",' +
    ' "ArgumentError", "argument -f: invalid FileType('''') value: ''in' +
    '.txt''"]]',
    '[{"mode": ""}, {"default": "in.txt"}, [], ["error", "ArgumentError' +
    '", "argument -f: invalid FileType('''') value: ''in.txt''"]]',
    '[{"mode": ""}, {"default": "nope"}, [], ["error", "ArgumentError",' +
    ' "argument -f: invalid FileType('''') value: ''nope''"]]',
    '[{"mode": ""}, {"default": "nope"}, ["-f", "in.txt"], ["error", "A' +
    'rgumentError", "argument -f: invalid FileType('''') value: ''in.tx' +
    't''"]]',
    '[{"mode": ""}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "Ar' +
    'gumentError", "argument -f: invalid FileType('''') value: ''in.txt' +
    '''"]]',
    '[{"mode": ""}, {"action": "append"}, ["-f", "in.txt", "-f", "bad"]' +
    ', ["error", "ArgumentError", "argument -f: invalid FileType('''') ' +
    'value: ''in.txt''"]]',
    '[{"mode": "r+"}, {}, ["-f", "in.txt"], ["ok", ["<_io.TextIOWrapper' +
    ' name=''in.txt'' mode=''r+'' encoding=''utf-8''>"], ["one\ntwo\n"]' +
    ']]',
    '[{"mode": "r+"}, {}, ["-f", "it''s"], ["ok", ["<_io.TextIOWrapper ' +
    'name=\"it''s\" mode=''r+'' encoding=''utf-8''>"], ["caf\u00e9\n"]]' +
    ']',
    '[{"mode": "r+"}, {}, ["-f", "bad"], ["ok", ["<_io.TextIOWrapper na' +
    'me=''bad'' mode=''r+'' encoding=''utf-8''>"], ["UnicodeDecodeError' +
    '"]]]',
    '[{"mode": "r+"}, {}, ["-f", "nope"], ["error", "ArgumentError", "a' +
    'rgument -f: can''t open ''nope'': [Errno 2] No such file or direct' +
    'ory: ''nope''"]]',
    '[{"mode": "r+"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper name' +
    '=''<stdin>'' mode=''r'' encoding=''utf-8''>"], []]]',
    '[{"mode": "r+"}, {}, ["-f", "d/none"], ["error", "ArgumentError", ' +
    '"argument -f: can''t open ''d/none'': [Errno 2] No such file or di' +
    'rectory: ''d/none''"]]',
    '[{"mode": "r+"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "r+"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.txt' +
    '"], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r+'' encodi' +
    'ng=''utf-8''>", "<_io.TextIOWrapper name=\"it''s\" mode=''r+'' enc' +
    'oding=''utf-8''>", "<_io.TextIOWrapper name=''in.txt'' mode=''r+''' +
    ' encoding=''utf-8''>"], ["one\ntwo\n", "caf\u00e9\n", "one\ntwo\n"' +
    ']]]',
    '[{"mode": "r+"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "r+"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["error' +
    '", "ArgumentError", "argument -f: can''t open ''nope'': [Errno 2] ' +
    'No such file or directory: ''nope''"]]',
    '[{"mode": "r+"}, {"default": "in.txt"}, [], ["ok", ["<_io.TextIOWr' +
    'apper name=''in.txt'' mode=''r+'' encoding=''utf-8''>"], ["one\ntw' +
    'o\n"]]]',
    '[{"mode": "r+"}, {"default": "nope"}, [], ["error", "ArgumentError' +
    '", "argument -f: can''t open ''nope'': [Errno 2] No such file or d' +
    'irectory: ''nope''"]]',
    '[{"mode": "r+"}, {"default": "nope"}, ["-f", "in.txt"], ["ok", ["<' +
    '_io.TextIOWrapper name=''in.txt'' mode=''r+'' encoding=''utf-8''>"' +
    '], ["one\ntwo\n"]]]',
    '[{"mode": "r+"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", "' +
    'ArgumentError", "argument -f: invalid choice: \"<_io.TextIOWrapper' +
    ' name=''in.txt'' mode=''r+'' encoding=''utf-8''>\" (choose from a)' +
    '"]]',
    '[{"mode": "r+"}, {"action": "append"}, ["-f", "in.txt", "-f", "bad' +
    '"], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r+'' encodi' +
    'ng=''utf-8''>", "<_io.TextIOWrapper name=''bad'' mode=''r+'' encod' +
    'ing=''utf-8''>"], ["one\ntwo\n", "UnicodeDecodeError"]]]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "in.txt"], ["error", "Arg' +
    'umentError", "argument -f: invalid FileType(''r'', 0) value: ''in.' +
    'txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "it''s"], ["error", "Argu' +
    'mentError", "argument -f: invalid FileType(''r'', 0) value: \"it''' +
    's\""]]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "bad"], ["error", "Argume' +
    'ntError", "argument -f: invalid FileType(''r'', 0) value: ''bad''"' +
    ']]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "nope"], ["error", "Argum' +
    'entError", "argument -f: can''t open ''nope'': [Errno 2] No such f' +
    'ile or directory: ''nope''"]]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "-"], ["ok", ["<_io.TextI' +
    'OWrapper name=''<stdin>'' mode=''r'' encoding=''utf-8''>"], []]]',
    '[{"mode": "r", "bufsize": 0}, {}, ["-f", "d/none"], ["error", "Arg' +
    'umentError", "argument -f: can''t open ''d/none'': [Errno 2] No su' +
    'ch file or directory: ''d/none''"]]',
    '[{"mode": "r", "bufsize": 0}, {}, [], ["ok", [null], []]]',
    '[{"mode": "r", "bufsize": 0}, {"nargs": "*"}, ["-f", "in.txt", "it' +
    '''s", "in.txt"], ["error", "ArgumentError", "argument -f: invalid ' +
    'FileType(''r'', 0) value: ''in.txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {"nargs": "*"}, ["-f"], ["ok", [], [' +
    ']]]',
    '[{"mode": "r", "bufsize": 0}, {"nargs": "*"}, ["-f", "in.txt", "no' +
    'pe"], ["error", "ArgumentError", "argument -f: invalid FileType(''' +
    'r'', 0) value: ''in.txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {"default": "in.txt"}, [], ["error",' +
    ' "ArgumentError", "argument -f: invalid FileType(''r'', 0) value: ' +
    '''in.txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {"default": "nope"}, [], ["error", "' +
    'ArgumentError", "argument -f: can''t open ''nope'': [Errno 2] No s' +
    'uch file or directory: ''nope''"]]',
    '[{"mode": "r", "bufsize": 0}, {"default": "nope"}, ["-f", "in.txt"' +
    '], ["error", "ArgumentError", "argument -f: invalid FileType(''r''' +
    ', 0) value: ''in.txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {"choices": ["a"]}, ["-f", "in.txt"]' +
    ', ["error", "ArgumentError", "argument -f: invalid FileType(''r'',' +
    ' 0) value: ''in.txt''"]]',
    '[{"mode": "r", "bufsize": 0}, {"action": "append"}, ["-f", "in.txt' +
    '", "-f", "bad"], ["error", "ArgumentError", "argument -f: invalid ' +
    'FileType(''r'', 0) value: ''in.txt''"]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "in.txt"], ["ok", ["<_io' +
    '.FileIO name=''in.txt'' mode=''rb'' closefd=True>"], ["one\ntwo\n"' +
    ']]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "it''s"], ["ok", ["<_io.' +
    'FileIO name=\"it''s\" mode=''rb'' closefd=True>"], ["caf\u00c3\u00' +
    'a9\n"]]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "bad"], ["ok", ["<_io.Fi' +
    'leIO name=''bad'' mode=''rb'' closefd=True>"], ["\u00ff\n"]]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "nope"], ["error", "Argu' +
    'mentError", "argument -f: can''t open ''nope'': [Errno 2] No such ' +
    'file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "-"], ["ok", ["<_io.Buff' +
    'eredReader name=''<stdin>''>"], []]]',
    '[{"mode": "rb", "bufsize": 0}, {}, ["-f", "d/none"], ["error", "Ar' +
    'gumentError", "argument -f: can''t open ''d/none'': [Errno 2] No s' +
    'uch file or directory: ''d/none''"]]',
    '[{"mode": "rb", "bufsize": 0}, {}, [], ["ok", [null], []]]',
    '[{"mode": "rb", "bufsize": 0}, {"nargs": "*"}, ["-f", "in.txt", "i' +
    't''s", "in.txt"], ["ok", ["<_io.FileIO name=''in.txt'' mode=''rb''' +
    ' closefd=True>", "<_io.FileIO name=\"it''s\" mode=''rb'' closefd=T' +
    'rue>", "<_io.FileIO name=''in.txt'' mode=''rb'' closefd=True>"], [' +
    '"one\ntwo\n", "caf\u00c3\u00a9\n", "one\ntwo\n"]]]',
    '[{"mode": "rb", "bufsize": 0}, {"nargs": "*"}, ["-f"], ["ok", [], ' +
    '[]]]',
    '[{"mode": "rb", "bufsize": 0}, {"nargs": "*"}, ["-f", "in.txt", "n' +
    'ope"], ["error", "ArgumentError", "argument -f: can''t open ''nope' +
    ''': [Errno 2] No such file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 0}, {"default": "in.txt"}, [], ["ok", [' +
    '"<_io.FileIO name=''in.txt'' mode=''rb'' closefd=True>"], ["one\nt' +
    'wo\n"]]]',
    '[{"mode": "rb", "bufsize": 0}, {"default": "nope"}, [], ["error", ' +
    '"ArgumentError", "argument -f: can''t open ''nope'': [Errno 2] No ' +
    'such file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 0}, {"default": "nope"}, ["-f", "in.txt' +
    '"], ["ok", ["<_io.FileIO name=''in.txt'' mode=''rb'' closefd=True>' +
    '"], ["one\ntwo\n"]]]',
    '[{"mode": "rb", "bufsize": 0}, {"choices": ["a"]}, ["-f", "in.txt"' +
    '], ["error", "ArgumentError", "argument -f: invalid choice: \"<_io' +
    '.FileIO name=''in.txt'' mode=''rb'' closefd=True>\" (choose from a' +
    ')"]]',
    '[{"mode": "rb", "bufsize": 0}, {"action": "append"}, ["-f", "in.tx' +
    't", "-f", "bad"], ["ok", ["<_io.FileIO name=''in.txt'' mode=''rb''' +
    ' closefd=True>", "<_io.FileIO name=''bad'' mode=''rb'' closefd=Tru' +
    'e>"], ["one\ntwo\n", "\u00ff\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "in.txt"], ["ok", ["<_i' +
    'o.BufferedReader name=''in.txt''>"], ["one\ntwo\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "it''s"], ["ok", ["<_io' +
    '.BufferedReader name=\"it''s\">"], ["caf\u00c3\u00a9\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "bad"], ["ok", ["<_io.B' +
    'ufferedReader name=''bad''>"], ["\u00ff\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "nope"], ["error", "Arg' +
    'umentError", "argument -f: can''t open ''nope'': [Errno 2] No such' +
    ' file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "-"], ["ok", ["<_io.Buf' +
    'feredReader name=''<stdin>''>"], []]]',
    '[{"mode": "rb", "bufsize": 16}, {}, ["-f", "d/none"], ["error", "A' +
    'rgumentError", "argument -f: can''t open ''d/none'': [Errno 2] No ' +
    'such file or directory: ''d/none''"]]',
    '[{"mode": "rb", "bufsize": 16}, {}, [], ["ok", [null], []]]',
    '[{"mode": "rb", "bufsize": 16}, {"nargs": "*"}, ["-f", "in.txt", "' +
    'it''s", "in.txt"], ["ok", ["<_io.BufferedReader name=''in.txt''>",' +
    ' "<_io.BufferedReader name=\"it''s\">", "<_io.BufferedReader name=' +
    '''in.txt''>"], ["one\ntwo\n", "caf\u00c3\u00a9\n", "one\ntwo\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {"nargs": "*"}, ["-f"], ["ok", [],' +
    ' []]]',
    '[{"mode": "rb", "bufsize": 16}, {"nargs": "*"}, ["-f", "in.txt", "' +
    'nope"], ["error", "ArgumentError", "argument -f: can''t open ''nop' +
    'e'': [Errno 2] No such file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 16}, {"default": "in.txt"}, [], ["ok", ' +
    '["<_io.BufferedReader name=''in.txt''>"], ["one\ntwo\n"]]]',
    '[{"mode": "rb", "bufsize": 16}, {"default": "nope"}, [], ["error",' +
    ' "ArgumentError", "argument -f: can''t open ''nope'': [Errno 2] No' +
    ' such file or directory: ''nope''"]]',
    '[{"mode": "rb", "bufsize": 16}, {"default": "nope"}, ["-f", "in.tx' +
    't"], ["ok", ["<_io.BufferedReader name=''in.txt''>"], ["one\ntwo\n' +
    '"]]]',
    '[{"mode": "rb", "bufsize": 16}, {"choices": ["a"]}, ["-f", "in.txt' +
    '"], ["error", "ArgumentError", "argument -f: invalid choice: \"<_i' +
    'o.BufferedReader name=''in.txt''>\" (choose from a)"]]',
    '[{"mode": "rb", "bufsize": 16}, {"action": "append"}, ["-f", "in.t' +
    'xt", "-f", "bad"], ["ok", ["<_io.BufferedReader name=''in.txt''>",' +
    ' "<_io.BufferedReader name=''bad''>"], ["one\ntwo\n", "\u00ff\n"]]' +
    ']',
    '[{"encoding": "latin-1"}, {}, ["-f", "in.txt"], ["ok", ["<_io.Text' +
    'IOWrapper name=''in.txt'' mode=''r'' encoding=''latin-1''>"], ["on' +
    'e\ntwo\n"]]]',
    '[{"encoding": "latin-1"}, {}, ["-f", "it''s"], ["ok", ["<_io.TextI' +
    'OWrapper name=\"it''s\" mode=''r'' encoding=''latin-1''>"], ["caf\' +
    'u00c3\u00a9\n"]]]',
    '[{"encoding": "latin-1"}, {}, ["-f", "bad"], ["ok", ["<_io.TextIOW' +
    'rapper name=''bad'' mode=''r'' encoding=''latin-1''>"], ["\u00ff\n' +
    '"]]]',
    '[{"encoding": "latin-1"}, {}, ["-f", "nope"], ["error", "ArgumentE' +
    'rror", "argument -f: can''t open ''nope'': [Errno 2] No such file ' +
    'or directory: ''nope''"]]',
    '[{"encoding": "latin-1"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWra' +
    'pper name=''<stdin>'' mode=''r'' encoding=''utf-8''>"], []]]',
    '[{"encoding": "latin-1"}, {}, ["-f", "d/none"], ["error", "Argumen' +
    'tError", "argument -f: can''t open ''d/none'': [Errno 2] No such f' +
    'ile or directory: ''d/none''"]]',
    '[{"encoding": "latin-1"}, {}, [], ["ok", [null], []]]',
    '[{"encoding": "latin-1"}, {"nargs": "*"}, ["-f", "in.txt", "it''s"' +
    ', "in.txt"], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r''' +
    ' encoding=''latin-1''>", "<_io.TextIOWrapper name=\"it''s\" mode=''' +
    'r'' encoding=''latin-1''>", "<_io.TextIOWrapper name=''in.txt'' mo' +
    'de=''r'' encoding=''latin-1''>"], ["one\ntwo\n", "caf\u00c3\u00a9\' +
    'n", "one\ntwo\n"]]]',
    '[{"encoding": "latin-1"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"encoding": "latin-1"}, {"nargs": "*"}, ["-f", "in.txt", "nope"]' +
    ', ["error", "ArgumentError", "argument -f: can''t open ''nope'': [' +
    'Errno 2] No such file or directory: ''nope''"]]',
    '[{"encoding": "latin-1"}, {"default": "in.txt"}, [], ["ok", ["<_io' +
    '.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''latin-1''>"],' +
    ' ["one\ntwo\n"]]]',
    '[{"encoding": "latin-1"}, {"default": "nope"}, [], ["error", "Argu' +
    'mentError", "argument -f: can''t open ''nope'': [Errno 2] No such ' +
    'file or directory: ''nope''"]]',
    '[{"encoding": "latin-1"}, {"default": "nope"}, ["-f", "in.txt"], [' +
    '"ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''l' +
    'atin-1''>"], ["one\ntwo\n"]]]',
    '[{"encoding": "latin-1"}, {"choices": ["a"]}, ["-f", "in.txt"], ["' +
    'error", "ArgumentError", "argument -f: invalid choice: \"<_io.Text' +
    'IOWrapper name=''in.txt'' mode=''r'' encoding=''latin-1''>\" (choo' +
    'se from a)"]]',
    '[{"encoding": "latin-1"}, {"action": "append"}, ["-f", "in.txt", "' +
    '-f", "bad"], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r''' +
    ' encoding=''latin-1''>", "<_io.TextIOWrapper name=''bad'' mode=''r' +
    ''' encoding=''latin-1''>"], ["one\ntwo\n", "\u00ff\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "in.txt"],' +
    ' ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''' +
    'utf-8''>"], ["one\ntwo\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "it''s"], ' +
    '["ok", ["<_io.TextIOWrapper name=\"it''s\" mode=''r'' encoding=''u' +
    'tf-8''>"], ["caf\u00e9\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "bad"], ["' +
    'ok", ["<_io.TextIOWrapper name=''bad'' mode=''r'' encoding=''utf-8' +
    '''>"], ["\ufffd\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "nope"], [' +
    '"error", "ArgumentError", "argument -f: can''t open ''nope'': [Err' +
    'no 2] No such file or directory: ''nope''"]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "-"], ["ok' +
    '", ["<_io.TextIOWrapper name=''<stdin>'' mode=''r'' encoding=''utf' +
    '-8''>"], []]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, ["-f", "d/none"],' +
    ' ["error", "ArgumentError", "argument -f: can''t open ''d/none'': ' +
    '[Errno 2] No such file or directory: ''d/none''"]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {}, [], ["ok", [null]' +
    ', []]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"nargs": "*"}, ["-f"' +
    ', "in.txt", "it''s", "in.txt"], ["ok", ["<_io.TextIOWrapper name=''' +
    'in.txt'' mode=''r'' encoding=''utf-8''>", "<_io.TextIOWrapper name' +
    '=\"it''s\" mode=''r'' encoding=''utf-8''>", "<_io.TextIOWrapper na' +
    'me=''in.txt'' mode=''r'' encoding=''utf-8''>"], ["one\ntwo\n", "ca' +
    'f\u00e9\n", "one\ntwo\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"nargs": "*"}, ["-f"' +
    '], ["ok", [], []]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"nargs": "*"}, ["-f"' +
    ', "in.txt", "nope"], ["error", "ArgumentError", "argument -f: can''' +
    't open ''nope'': [Errno 2] No such file or directory: ''nope''"]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"default": "in.txt"}' +
    ', [], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode=''r'' encod' +
    'ing=''utf-8''>"], ["one\ntwo\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"default": "nope"}, ' +
    '[], ["error", "ArgumentError", "argument -f: can''t open ''nope'':' +
    ' [Errno 2] No such file or directory: ''nope''"]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"default": "nope"}, ' +
    '["-f", "in.txt"], ["ok", ["<_io.TextIOWrapper name=''in.txt'' mode' +
    '=''r'' encoding=''utf-8''>"], ["one\ntwo\n"]]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"choices": ["a"]}, [' +
    '"-f", "in.txt"], ["error", "ArgumentError", "argument -f: invalid ' +
    'choice: \"<_io.TextIOWrapper name=''in.txt'' mode=''r'' encoding=''' +
    'utf-8''>\" (choose from a)"]]',
    '[{"encoding": "utf-8", "errors": "replace"}, {"action": "append"},' +
    ' ["-f", "in.txt", "-f", "bad"], ["ok", ["<_io.TextIOWrapper name=''' +
    'in.txt'' mode=''r'' encoding=''utf-8''>", "<_io.TextIOWrapper name' +
    '=''bad'' mode=''r'' encoding=''utf-8''>"], ["one\ntwo\n", "\ufffd\' +
    'n"]]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "in.txt"], ["erro' +
    'r", "ArgumentError", "argument -f: invalid FileType(''rb'', encodi' +
    'ng=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "it''s"], ["error' +
    '", "ArgumentError", "argument -f: invalid FileType(''rb'', encodin' +
    'g=''utf-8'') value: \"it''s\""]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "bad"], ["error",' +
    ' "ArgumentError", "argument -f: invalid FileType(''rb'', encoding=' +
    '''utf-8'') value: ''bad''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "nope"], ["error"' +
    ', "ArgumentError", "argument -f: invalid FileType(''rb'', encoding' +
    '=''utf-8'') value: ''nope''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "-"], ["ok", ["<_' +
    'io.BufferedReader name=''<stdin>''>"], []]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, ["-f", "d/none"], ["erro' +
    'r", "ArgumentError", "argument -f: invalid FileType(''rb'', encodi' +
    'ng=''utf-8'') value: ''d/none''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"nargs": "*"}, ["-f", "in.t' +
    'xt", "it''s", "in.txt"], ["error", "ArgumentError", "argument -f: ' +
    'invalid FileType(''rb'', encoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"nargs": "*"}, ["-f"], ["ok' +
    '", [], []]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"nargs": "*"}, ["-f", "in.t' +
    'xt", "nope"], ["error", "ArgumentError", "argument -f: invalid Fil' +
    'eType(''rb'', encoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"default": "in.txt"}, [], [' +
    '"error", "ArgumentError", "argument -f: invalid FileType(''rb'', e' +
    'ncoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"default": "nope"}, [], ["e' +
    'rror", "ArgumentError", "argument -f: invalid FileType(''rb'', enc' +
    'oding=''utf-8'') value: ''nope''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"default": "nope"}, ["-f", ' +
    '"in.txt"], ["error", "ArgumentError", "argument -f: invalid FileTy' +
    'pe(''rb'', encoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"choices": ["a"]}, ["-f", "' +
    'in.txt"], ["error", "ArgumentError", "argument -f: invalid FileTyp' +
    'e(''rb'', encoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "rb", "encoding": "utf-8"}, {"action": "append"}, ["-f",' +
    ' "in.txt", "-f", "bad"], ["error", "ArgumentError", "argument -f: ' +
    'invalid FileType(''rb'', encoding=''utf-8'') value: ''in.txt''"]]',
    '[{"mode": "r''"}, {}, ["-f", "in.txt"], ["error", "ArgumentError",' +
    ' "argument -f: invalid FileType(\"r''\") value: ''in.txt''"]]',
    '[{"mode": "r''"}, {}, ["-f", "it''s"], ["error", "ArgumentError", ' +
    '"argument -f: invalid FileType(\"r''\") value: \"it''s\""]]',
    '[{"mode": "r''"}, {}, ["-f", "bad"], ["error", "ArgumentError", "a' +
    'rgument -f: invalid FileType(\"r''\") value: ''bad''"]]',
    '[{"mode": "r''"}, {}, ["-f", "nope"], ["error", "ArgumentError", "' +
    'argument -f: invalid FileType(\"r''\") value: ''nope''"]]',
    '[{"mode": "r''"}, {}, ["-f", "-"], ["ok", ["<_io.TextIOWrapper nam' +
    'e=''<stdin>'' mode=''r'' encoding=''utf-8''>"], []]]',
    '[{"mode": "r''"}, {}, ["-f", "d/none"], ["error", "ArgumentError",' +
    ' "argument -f: invalid FileType(\"r''\") value: ''d/none''"]]',
    '[{"mode": "r''"}, {}, [], ["ok", [null], []]]',
    '[{"mode": "r''"}, {"nargs": "*"}, ["-f", "in.txt", "it''s", "in.tx' +
    't"], ["error", "ArgumentError", "argument -f: invalid FileType(\"r' +
    '''\") value: ''in.txt''"]]',
    '[{"mode": "r''"}, {"nargs": "*"}, ["-f"], ["ok", [], []]]',
    '[{"mode": "r''"}, {"nargs": "*"}, ["-f", "in.txt", "nope"], ["erro' +
    'r", "ArgumentError", "argument -f: invalid FileType(\"r''\") value' +
    ': ''in.txt''"]]',
    '[{"mode": "r''"}, {"default": "in.txt"}, [], ["error", "ArgumentEr' +
    'ror", "argument -f: invalid FileType(\"r''\") value: ''in.txt''"]]',
    '[{"mode": "r''"}, {"default": "nope"}, [], ["error", "ArgumentErro' +
    'r", "argument -f: invalid FileType(\"r''\") value: ''nope''"]]',
    '[{"mode": "r''"}, {"default": "nope"}, ["-f", "in.txt"], ["error",' +
    ' "ArgumentError", "argument -f: invalid FileType(\"r''\") value: ''' +
    'in.txt''"]]',
    '[{"mode": "r''"}, {"choices": ["a"]}, ["-f", "in.txt"], ["error", ' +
    '"ArgumentError", "argument -f: invalid FileType(\"r''\") value: ''' +
    'in.txt''"]]',
    '[{"mode": "r''"}, {"action": "append"}, ["-f", "in.txt", "-f", "ba' +
    'd"], ["error", "ArgumentError", "argument -f: invalid FileType(\"r' +
    '''\") value: ''in.txt''"]]');
  cFileTypeReprs: array[0..5] of string = (
    '[[], "FileType(''r'')"]',
    '[["w"], "FileType(''w'')"]',
    '[["rb", 3], "FileType(''rb'', 3)"]',
    '[["r", -1, "utf-8"], "FileType(''r'', encoding=''utf-8'')"]',
    '[["w", 0, null, "x"], "FileType(''w'', 0, errors=''x'')"]',
    '[["a''", -1, "q\"", "y"], "FileType(\"a''\", encoding=''q\"'', err' +
    'ors=''y'')"]');
