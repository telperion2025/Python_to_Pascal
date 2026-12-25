{ Written by src/unittest_goldens.py with CPython 3.12.3; do not edit. }

type
  TAssertCase = record
    Method, Args, Msg: string;
    HasMsg, LongMessage: Boolean;
    MaxDiff: Integer;
    Expected: string;
  end;
  TReportCase = record
    Text, Repr, Log: string;
  end;

const
  cAssertCases: array[0..828] of TAssertCase = (
  (Method: 'assertEqual'; Args:
    '80049505000000000000004e4e86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049506000000000000004e4b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != 0'),
  (Method: 'assertNotEqual'; Args:
    '80049506000000000000004e4b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950c000000000000004e8c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000004e5d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000004e5d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000004e7d948c0161944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != {''a'': 1}'),
  (Method: 'assertNotEqual'; Args:
    '8004950d000000000000004e7d948c0161944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004e8f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != {1}'),
  (Method: 'assertEqual'; Args:
    '80049508000000000000004e4301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != b''x'''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000004e8a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '80049513000000000000004e8c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != ''one\n2\nthree\n'''),
  (Method: 'assertNotEqual'; Args:
    '80049513000000000000004e8c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bb000000000000004e8cb454686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2021686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'None != ''The quick brown fox jumps over the lazy [136 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004950500000000000000888886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950500000000000000888986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != False'),
  (Method: 'assertNotEqual'; Args:
    '8004950500000000000000888986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950800000000000000888c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != ''a'''),
  (Method: 'assertEqual'; Args:
    '8004950e00000000000000885d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '8004950600000000000000887d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != {}'),
  (Method: 'assertNotEqual'; Args:
    '8004950600000000000000887d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951a00000000000000887d94288c0161944b018c0162945d94284b014b0265' +
    '7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != {''a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '800495bb00000000000000888cb454686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != ''The quick brown fox jumps over the lazy [136 chars]og. '''),
  (Method: 'assertNotEqual'; Args:
    '800495bb00000000000000888cb454686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957600000000000000887d94288c046b657930944b008c046b657931944b01' +
    '8c046b657932944b028c046b657933944b038c046b657934944b048c046b657935' +
    '944b058c046b657936944b068c046b657937944b078c046b657938944b088c046b' +
    '657939944b098c056b65793130944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'True != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars' +
    ']: 11}'),
  (Method: 'assertNotEqual'; Args:
    '8004957600000000000000887d94288c046b657930944b008c046b657931944b01' +
    '8c046b657932944b028c046b657933944b038c046b657934944b048c046b657935' +
    '944b058c046b657936944b068c046b657937944b078c046b657938944b088c046b' +
    '657939944b098c056b65793130944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950500000000000000898886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'False != True'),
  (Method: 'assertNotEqual'; Args:
    '8004950500000000000000898886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950500000000000000898986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951800000000000000895d94285d94284b014b02655d94284b034b04656586' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'False != [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b004b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049507000000000000004b004b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 == 0'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b004b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != 1'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004b004afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != -3'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b005d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != []'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b007d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != {}'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000004b008a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != 10000000000000000000000000'),
  (Method: 'assertNotEqual'; Args:
    '80049512000000000000004b008a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049519000000000000004b005d94285d94284b014b02655d94284b034b046565' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049557000000000000004b005d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38]'),
  (Method: 'assertEqual'; Args:
    '80049578000000000000004b00288c0161948c0162948c0163948c0164948c0165' +
    '948c0166948c0167948c0168946800680168026803680468056806680768006801' +
    '680268036804680568066807680068016802680368046805680668076800680168' +
    '026803680468056806680768006801680268036804680568066807749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 != (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194' +
    ' chars] ''h'')'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b014b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != 0'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b014b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004b014afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != -3'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000004b018a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '80049514000000000000004b018c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != ''one\n2\nthree\n'''),
  (Method: 'assertNotEqual'; Args:
    '80049514000000000000004b018c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049557000000000000004b015d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38]'),
  (Method: 'assertEqual'; Args:
    '80049578000000000000004b01288c0161948c0162948c0163948c0164948c0165' +
    '948c0166948c0167948c0168946800680168026803680468056806680768006801' +
    '680268036804680568066807680068016802680368046805680668076800680168' +
    '026803680468056806680768006801680268036804680568066807749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194' +
    ' chars] ''h'')'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004afdffffff4b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != 0'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004afdffffff4b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != 1'),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000004afdffffff4b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000004afdffffff4afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049512000000000000004afdffffff5d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '8004951e000000000000004afdffffff7d94288c0161944b018c0162945d94284b' +
    '014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != {''a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '80049515000000000000004afdffffff8a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != 10000000000000000000000000'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000004afdffffff8a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000004afdffffff5d94285d94284b014b02655d94284b034b' +
    '05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != [[1, 2], [3, 5]]'),
  (Method: 'assertNotEqual'; Args:
    '8004951c000000000000004afdffffff5d94285d94284b014b02655d94284b034b' +
    '05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000004afdffffff8cb454686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2021686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '-3 != ''The quick brown fox jumps over the lazy [136 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004951500000000000000473ff0000000000000473ff000000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951500000000000000473ff000000000000047400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != 2.5'),
  (Method: 'assertEqual'; Args:
    '8004951500000000000000473ff00000000000007d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != {''a'': 2}'),
  (Method: 'assertNotEqual'; Args:
    '8004951500000000000000473ff00000000000007d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004952200000000000000473ff00000000000007d94288c0161944b018c016294' +
    '5d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != {''a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertNotEqual'; Args:
    '8004952200000000000000473ff00000000000007d94288c0161944b018c016294' +
    '5d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951200000000000000473ff00000000000008f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != {1}'),
  (Method: 'assertNotEqual'; Args:
    '8004951200000000000000473ff00000000000008f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951000000000000000473ff00000000000004301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != b''x'''),
  (Method: 'assertEqual'; Args:
    '8004951600000000000000473ff00000000000008c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != ''one\ntwo'''),
  (Method: 'assertNotEqual'; Args:
    '8004951600000000000000473ff00000000000008c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957e00000000000000473ff00000000000007d94288c046b657930944b008c' +
    '046b657931944b018c046b657932944b028c046b657933944b038c046b65793494' +
    '4b048c046b657935944b058c046b657936944b068c046b657937944b008c046b65' +
    '7938944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b' +
    '0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]' +
    ': 11}'),
  (Method: 'assertEqual'; Args:
    '8004951500000000000000474004000000000000473ff000000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != 1.0'),
  (Method: 'assertEqual'; Args:
    '800495150000000000000047400400000000000047400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '800495150000000000000047400400000000000047400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 == 2.5'),
  (Method: 'assertEqual'; Args:
    '80049519000000000000004740040000000000008a0b0000004a48011416954508' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '80049516000000000000004740040000000000008c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != ''one\ntwo'''),
  (Method: 'assertEqual'; Args:
    '80049509000000000000008c016194680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049509000000000000008c016194680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' == ''a'''),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000008c0161948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''b'''#10'- a'#10'+ b'#10),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000008c0161948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != '''''#10'- a'#10),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c0161948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''caf'#195#169''''#10'- a'#10'+ caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c0161945d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c0161945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '80049511000000000000008c0161945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008c0161948c0e6f6e650a74776f0a74687265650a9486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''one\ntwo\nthree\n'''#10'- a'#10'+ one'#10'+ two'#10'+ t' +
    'hree'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0161948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''one\n2\nthree\n'''#10'- a'#10'+ one'#10'+ 2'#10'+ three' +
    #10'+ '#10),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c0161948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''one\ntwo'''#10'- a'#10'+ one'#10'+ two'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c0161948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''The quick brown fox jumps over the lazy d[135 chars]og.' +
    ' '''#10'- a'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008c0161948cb554686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2078' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''The quick brown fox jumps over the lazy d[136 chars]g. ' +
    'x'''#10'- a'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    'x'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c0161948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2021686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''The quick brown fox jumps over the lazy d[135 chars]og.' +
    ' '''#10'- a'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. !he quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008c0161948cb57854686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' != ''xThe quick brown fox jumps over the lazy [136 chars]og.' +
    ' '''#10'- a'#10'+ xThe quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. The quick brown fox jumps over the lazy dog.' +
    ' '#10),
  (Method: 'assertNotEqual'; Args:
    '800495bf000000000000008c0161948cb57854686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049509000000000000008c0162944b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != 1'),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000008c0162948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''a'''#10'- b'#10'+ a'#10),
  (Method: 'assertEqual'; Args:
    '80049509000000000000008c016294680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049509000000000000008c016294680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' == ''b'''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000008c0162948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != '''''#10'- b'#10),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c0162948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''caf'#195#169''''#10'- b'#10'+ caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c0162945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '80049511000000000000008c0162945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000008c0162944b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != (1, 2)'),
  (Method: 'assertEqual'; Args:
    '80049509000000000000008c0162947d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != {}'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c0162948f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != {1, 2}'),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000008c0162948f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008c0162948c0e6f6e650a74776f0a74687265650a9486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''one\ntwo\nthree\n'''#10'- b'#10'+ one'#10'+ two'#10'+ t' +
    'hree'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0162948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''one\n2\nthree\n'''#10'- b'#10'+ one'#10'+ 2'#10'+ three' +
    #10'+ '#10),
  (Method: 'assertNotEqual'; Args:
    '80049516000000000000008c0162948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c0162948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''one\ntwo'''#10'- b'#10'+ one'#10'+ two'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c0162948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''The quick brown fox jumps over the lazy d[135 chars]og.' +
    ' '''#10'- b'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10),
  (Method: 'assertNotEqual'; Args:
    '800495be000000000000008c0162948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008c0162948cb554686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2078' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''The quick brown fox jumps over the lazy d[136 chars]g. ' +
    'x'''#10'- b'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    'x'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c0162948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2021686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''The quick brown fox jumps over the lazy d[135 chars]og.' +
    ' '''#10'- b'#10'+ The quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. !he quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008c0162948cb57854686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' != ''xThe quick brown fox jumps over the lazy [136 chars]og.' +
    ' '''#10'- b'#10'+ xThe quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. The quick brown fox jumps over the lazy dog.' +
    ' '#10),
  (Method: 'assertNotEqual'; Args:
    '800495bf000000000000008c0162948cb57854686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049507000000000000008c00948986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != False'),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000008c00944afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != -3'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000008c00948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''a'''#10'+ a'#10),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000008c00948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''b'''#10'+ b'#10),
  (Method: 'assertEqual'; Args:
    '80049508000000000000008c0094680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000008c00948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''caf'#195#169''''#10'+ caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '80049510000000000000008c00945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '80049517000000000000008c00948c0e6f6e650a74776f0a74687265650a948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''one\ntwo\nthree\n'''#10'+ one'#10'+ two'#10'+ three'#10),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c00948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''one\n2\nthree\n'''#10'+ one'#10'+ 2'#10'+ three'#10),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000008c00948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049510000000000000008c00948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''one\ntwo'''#10'+ one'#10'+ two'#10),
  (Method: 'assertNotEqual'; Args:
    '80049510000000000000008c00948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955a000000000000008c00945d94284b004b014b024b034b044b054b064b07' +
    '4b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b' +
    '184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b276586' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39]'),
  (Method: 'assertNotEqual'; Args:
    '8004955a000000000000008c00945d94284b004b014b024b034b044b054b064b07' +
    '4b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b' +
    '184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b276586' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955c000000000000008c00945d94284b004b014b024b034b044b054b064b07' +
    '4b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b' +
    '184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01' +
    '6586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]9, 1]'),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008c00948cb454686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e205468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e209486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''The quick brown fox jumps over the lazy d[135 chars]og. ' +
    ''''#10'+ The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertNotEqual'; Args:
    '800495bd000000000000008c00948cb454686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e205468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e209486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c00948cb554686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e205468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e207894' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''The quick brown fox jumps over the lazy d[136 chars]g. x' +
    ''''#10'+ The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. x'#10),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008c00948cb454686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e205468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2021686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e209486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''The quick brown fox jumps over the lazy d[135 chars]og. ' +
    ''''#10'+ The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. !he quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008c00948cb57854686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''''' != ''xThe quick brown fox jumps over the lazy [136 chars]og. ' +
    ''''#10'+ xThe quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertNotEqual'; Args:
    '800495be000000000000008c00948cb57854686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c05636166c3a9948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''a'''#10'- caf'#195#169#10'+ a'#10),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000008c05636166c3a9948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c05636166c3a9948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''b'''#10'- caf'#195#169#10'+ b'#10),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000008c05636166c3a9948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != '''''#10'- caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000008c05636166c3a994680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004950d000000000000008c05636166c3a994680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' == ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000008c05636166c3a9945d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != []'),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c05636166c3a9945d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '8004951f000000000000008c05636166c3a9945d94285d94284b014b02655d9428' +
    '4b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000008c05636166c3a9948c0e6f6e650a74776f0a74687265' +
    '650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''one\ntwo\nthree\n'''#10'- caf'#195#169#10'+' +
    ' one'#10'+ two'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000008c05636166c3a9948c0c6f6e650a320a74687265650a' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''one\n2\nthree\n'''#10'- caf'#195#169#10'+ o' +
    'ne'#10'+ 2'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c05636166c3a9948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''one\ntwo'''#10'- caf'#195#169#10'+ one'#10'+' +
    ' two'#10),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000008c05636166c3a9948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955f000000000000008c05636166c3a9945d94284b004b014b024b034b044b' +
    '054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b15' +
    '4b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b' +
    '264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104' +
    ' chars], 39]'),
  (Method: 'assertEqual'; Args:
    '8004955d000000000000008c05636166c3a9945d94284b004b014b024b034b044b' +
    '054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b15' +
    '4b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b' +
    '266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100' +
    ' chars], 38]'),
  (Method: 'assertNotEqual'; Args:
    '8004955d000000000000008c05636166c3a9945d94284b004b014b024b034b044b' +
    '054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b15' +
    '4b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b' +
    '266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008c05636166c3a9948cb454686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''The quick brown fox jumps over the lazy d[1' +
    '35 chars]og. '''#10'- caf'#195#169#10'+ The quick brown fox jumps ' +
    'over the lazy dog. The quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008c05636166c3a9948cb554686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''The quick brown fox jumps over the lazy d[1' +
    '36 chars]g. x'''#10'- caf'#195#169#10'+ The quick brown fox jumps ' +
    'over the lazy dog. The quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. x'#10),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008c05636166c3a9948cb454686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2021686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''The quick brown fox jumps over the lazy d[1' +
    '35 chars]og. '''#10'- caf'#195#169#10'+ The quick brown fox jumps ' +
    'over the lazy dog. The quick brown fox jumps over the lazy dog. !h' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008c05636166c3a9948cb57854686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e2054686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != ''xThe quick brown fox jumps over the lazy [1' +
    '36 chars]og. '''#10'- caf'#195#169#10'+ xThe quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. T' +
    'he quick brown fox jumps over the lazy dog. The quick brown fox ju' +
    'mps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '80049580000000000000008c05636166c3a994288c0161948c0162948c0163948c' +
    '0164948c0165948c0166948c0167948c0168946801680268036804680568066807' +
    '680868016802680368046805680668076808680168026803680468056806680768' +
    '086801680268036804680568066807680868016802680368046805680668078c01' +
    '7a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''caf'#195#169''' != (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''' +
    'g'', ''h'', [194 chars] ''z'')'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000005d944afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[] != -3'),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000005d944afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049507000000000000005d94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000005d945d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [1]'#10#10'Second list contains 1 additional e' +
    'lements.'#10'First extra element 0:'#10'1'#10#10'- []'#10'+ [1]'#10 +
    '?  +'#10),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d945d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [1, 2, 3]'#10#10'Second list contains 3 additi' +
    'onal elements.'#10'First extra element 0:'#10'1'#10#10'- []'#10'+ ' +
    '[1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [1, 2, 4]'#10#10'Second list contains 3 additi' +
    'onal elements.'#10'First extra element 0:'#10'1'#10#10'- []'#10'+ ' +
    '[1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d945d94285d94284b014b02655d94284b034b046565' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [[1, 2], [3, 4]]'#10#10'Second list contains 2' +
    ' additional elements.'#10'First extra element 0:'#10'[1, 2]'#10#10 +
    '- []'#10'+ [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d945d94285d94284b014b02655d94284b034b056565' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [[1, 2], [3, 5]]'#10#10'Second list contains 2' +
    ' additional elements.'#10'First extra element 0:'#10'[1, 2]'#10#10 +
    '- []'#10'+ [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '80049559000000000000005d945d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103' +
    ' chars], 39]'#10#10'Second list contains 40 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'- []'#10'+ [0,'#10'+  1,'#10'+' +
    '  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10 +
    '+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+' +
    '  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+' +
    '  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+' +
    '  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+' +
    '  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+' +
    '  39]'),
  (Method: 'assertEqual'; Args:
    '80049557000000000000005d945d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 ' +
    'chars], 38]'#10#10'Second list contains 39 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'- []'#10'+ [0,'#10'+  1,'#10'+' +
    '  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10 +
    '+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+' +
    '  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+' +
    '  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+' +
    '  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+' +
    '  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38]'),
  (Method: 'assertNotEqual'; Args:
    '80049557000000000000005d945d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955b000000000000005d945d94284b004b014b024b034b044b054b064b074b' +
    '084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b18' +
    '4b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b0165' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106' +
    ' chars]9, 1]'#10#10'Second list contains 41 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'- []'#10'+ [0,'#10'+  1,'#10'+' +
    '  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10 +
    '+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+' +
    '  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+' +
    '  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+' +
    '  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+' +
    '  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+' +
    '  39,'#10'+  1]'),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000005d948cb57854686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e205468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e209486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[] != ''xThe quick brown fox jumps over the lazy[137 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000005d944b01614afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != -3'),
  (Method: 'assertEqual'; Args:
    '8004950c000000000000005d944b01618c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != ''b'''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000005d944b01615d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != []'#10#10'First list contains 1 additional el' +
    'ements.'#10'First extra element 0:'#10'1'#10#10'- [1]'#10'?  -'#10 +
    #10'+ []'),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000005d944b01615d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000005d944b0161680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000005d944b0161680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] == [1]'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [1, 2, 3]'#10#10'Second list contains 2 addit' +
    'ional elements.'#10'First extra element 1:'#10'2'#10#10'- [1]'#10'+' +
    ' [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [1, 2, 4]'#10#10'Second list contains 2 addit' +
    'ional elements.'#10'First extra element 1:'#10'2'#10#10'- [1]'#10'+' +
    ' [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000005d944b01617d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != {}'),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000005d944b01617d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950c000000000000005d944b01614301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != b''x'''),
  (Method: 'assertEqual'; Args:
    '80049515000000000000005d944b01618a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != 10000000000000000000000000'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000005d944b01618a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000005d944b01615d94285d94284b014b02655d94284b034b' +
    '04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [[1, 2], [3, 4]]'#10#10'First differing eleme' +
    'nt 0:'#10'1'#10'[1, 2]'#10#10'Second list contains 1 additional el' +
    'ements.'#10'First extra element 1:'#10'[3, 4]'#10#10'- [1]'#10'+ [' +
    '[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000005d944b01615d94285d94284b014b02655d94284b034b' +
    '05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [[1, 2], [3, 5]]'#10#10'First differing eleme' +
    'nt 0:'#10'1'#10'[1, 2]'#10#10'Second list contains 1 additional el' +
    'ements.'#10'First extra element 1:'#10'[3, 5]'#10#10'- [1]'#10'+ [' +
    '[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '80049517000000000000005d944b01618c0c6f6e650a320a74687265650a948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != ''one\n2\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '80049512000000000000005d944b01618c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != ''one\ntwo'''),
  (Method: 'assertEqual'; Args:
    '8004955c000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27' +
    '6586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[10' +
    '3 chars], 39]'#10#10'First differing element 0:'#10'1'#10'0'#10#10 +
    'Second list contains 39 additional elements.'#10'First extra eleme' +
    'nt 1:'#10'1'#10#10'- [1]'#10'+ [0,'#10'+  1,'#10'+  2,'#10'+  3,'#10 +
    '+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10'+  10,' +
    #10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+  16,'#10 +
    '+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+  22,'#10'+' +
    '  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+  28,'#10'+' +
    '  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+  34,'#10'+' +
    '  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39]'),
  (Method: 'assertNotEqual'; Args:
    '8004955c000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27' +
    '6586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955a000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99' +
    ' chars], 38]'#10#10'First differing element 0:'#10'1'#10'0'#10#10'S' +
    'econd list contains 38 additional elements.'#10'First extra elemen' +
    't 1:'#10'1'#10#10'- [1]'#10'+ [0,'#10'+  1,'#10'+  2,'#10'+  3,'#10 +
    '+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10'+  10,' +
    #10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+  16,'#10 +
    '+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+  22,'#10'+' +
    '  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+  28,'#10'+' +
    '  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+  34,'#10'+' +
    '  35,'#10'+  36,'#10'+  37,'#10'+  38]'),
  (Method: 'assertNotEqual'; Args:
    '8004955a000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b266586' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955e000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27' +
    '4b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[10' +
    '6 chars]9, 1]'#10#10'First differing element 0:'#10'1'#10'0'#10#10 +
    'Second list contains 40 additional elements.'#10'First extra eleme' +
    'nt 1:'#10'1'#10#10'- [1]'#10'+ [0,'#10'+  1,'#10'+  2,'#10'+  3,'#10 +
    '+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10'+  10,' +
    #10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+  16,'#10 +
    '+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+  22,'#10'+' +
    '  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+  28,'#10'+' +
    '  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+  34,'#10'+' +
    '  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39,'#10'+  1]'),
  (Method: 'assertNotEqual'; Args:
    '8004955e000000000000005d944b01615d94284b004b014b024b034b044b054b06' +
    '4b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b' +
    '174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27' +
    '4b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957a000000000000005d944b01617d94288c046b657930944b008c046b6579' +
    '31944b018c046b657932944b028c046b657933944b038c046b657934944b048c04' +
    '6b657935944b058c046b657936944b068c046b657937944b078c046b657938944b' +
    '088c046b657939944b098c056b65793130944b0a8c056b65793131944b0b758694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]' +
    ': 11}'),
  (Method: 'assertNotEqual'; Args:
    '8004957a000000000000005d944b01617d94288c046b657930944b008c046b6579' +
    '31944b018c046b657932944b028c046b657933944b038c046b657934944b048c04' +
    '6b657935944b058c046b657936944b068c046b657937944b078c046b657938944b' +
    '088c046b657939944b098c056b65793130944b0a8c056b65793131944b0b758694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000005d94284b014b024b03654e86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != None'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b03654b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != 0'),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000005d94284b014b024b03654b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049516000000000000005d94284b014b024b036547400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != 2.5'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b03655d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != []'#10#10'First list contains 3 additio' +
    'nal elements.'#10'First extra element 0:'#10'1'#10#10'- [1, 2, 3]'#10 +
    '+ []'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000005d94284b014b024b03655d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [1]'#10#10'First list contains 2 additi' +
    'onal elements.'#10'First extra element 1:'#10'2'#10#10'- [1, 2, 3]' +
    #10'+ [1]'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b0365680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049517000000000000005d94284b014b024b03655d94284b014b024b04658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [1, 2, 4]'#10#10'First differing elemen' +
    't 2:'#10'3'#10'4'#10#10'- [1, 2, 3]'#10'?        ^'#10#10'+ [1, 2,' +
    ' 4]'#10'?        ^'#10),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b03657d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != {}'),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000005d94284b014b024b03657d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000005d94284b014b024b03654301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != b''x'''),
  (Method: 'assertNotEqual'; Args:
    '80049511000000000000005d94284b014b024b03654301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000005d94284b014b024b03658a0b0000004a480114169545' +
    '0886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != 10000000000000000000000000'),
  (Method: 'assertNotEqual'; Args:
    '8004951a000000000000005d94284b014b024b03658a0b0000004a480114169545' +
    '0886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94284b014b024b03655d94285d94284b014b02655d' +
    '94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [[1, 2], [3, 4]]'#10#10'First differing' +
    ' element 0:'#10'1'#10'[1, 2]'#10#10'First list contains 1 addition' +
    'al elements.'#10'First extra element 2:'#10'3'#10#10'- [1, 2, 3]'#10 +
    '+ [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94284b014b024b03655d94285d94284b014b02655d' +
    '94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [[1, 2], [3, 5]]'#10#10'First differing' +
    ' element 0:'#10'1'#10'[1, 2]'#10#10'First list contains 1 addition' +
    'al elements.'#10'First extra element 2:'#10'3'#10#10'- [1, 2, 3]'#10 +
    '+ [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '80049561000000000000005d94284b014b024b03655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[103 chars], 39]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 37 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 3]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39]'),
  (Method: 'assertEqual'; Args:
    '8004955f000000000000005d94284b014b024b03655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[99 chars], 38]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 36 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 3]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38]'),
  (Method: 'assertEqual'; Args:
    '80049563000000000000005d94284b014b024b03655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[106 chars]9, 1]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 38 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 3]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39,'#10'+' +
    '  1]'),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000005d94284b014b024b03658cb454686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 3] != ''The quick brown fox jumps over the lazy [136 chars]' +
    'og. '''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000005d94284b014b024b04658886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != True'),
  (Method: 'assertEqual'; Args:
    '80049516000000000000005d94284b014b024b046547400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != 2.5'),
  (Method: 'assertNotEqual'; Args:
    '80049516000000000000005d94284b014b024b046547400400000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000005d94284b014b024b04658c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != ''a'''),
  (Method: 'assertEqual'; Args:
    '80049510000000000000005d94284b014b024b04658c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != '''''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b04655d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != []'#10#10'First list contains 3 additio' +
    'nal elements.'#10'First extra element 0:'#10'1'#10#10'- [1, 2, 4]'#10 +
    '+ []'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000005d94284b014b024b04655d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [1]'#10#10'First list contains 2 additi' +
    'onal elements.'#10'First extra element 1:'#10'2'#10#10'- [1, 2, 4]' +
    #10'+ [1]'),
  (Method: 'assertEqual'; Args:
    '80049517000000000000005d94284b014b024b04655d94284b014b024b03658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [1, 2, 3]'#10#10'First differing elemen' +
    't 2:'#10'4'#10'3'#10#10'- [1, 2, 4]'#10'?        ^'#10#10'+ [1, 2,' +
    ' 3]'#10'?        ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049517000000000000005d94284b014b024b04655d94284b014b024b03658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000005d94284b014b024b0465680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049515000000000000005d94284b014b024b04654b014b024b03879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != (1, 2, 3)'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000005d94284b014b024b04654b014b024b03879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000005d94284b014b024b04654301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != b''x'''),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94284b014b024b04655d94285d94284b014b02655d' +
    '94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [[1, 2], [3, 4]]'#10#10'First differing' +
    ' element 0:'#10'1'#10'[1, 2]'#10#10'First list contains 1 addition' +
    'al elements.'#10'First extra element 2:'#10'4'#10#10'- [1, 2, 4]'#10 +
    '+ [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94284b014b024b04655d94285d94284b014b02655d' +
    '94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [[1, 2], [3, 5]]'#10#10'First differing' +
    ' element 0:'#10'1'#10'[1, 2]'#10#10'First list contains 1 addition' +
    'al elements.'#10'First extra element 2:'#10'4'#10#10'- [1, 2, 4]'#10 +
    '+ [[1, 2], [3, 5]]'),
  (Method: 'assertNotEqual'; Args:
    '80049521000000000000005d94284b014b024b04655d94285d94284b014b02655d' +
    '94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049517000000000000005d94284b014b024b04658c076f6e650a74776f948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != ''one\ntwo'''),
  (Method: 'assertNotEqual'; Args:
    '80049517000000000000005d94284b014b024b04658c076f6e650a74776f948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049561000000000000005d94284b014b024b04655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[103 chars], 39]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 37 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 4]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39]'),
  (Method: 'assertEqual'; Args:
    '8004955f000000000000005d94284b014b024b04655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[99 chars], 38]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 36 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 4]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38]'),
  (Method: 'assertEqual'; Args:
    '80049563000000000000005d94284b014b024b04655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 4] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, ' +
    '12,[106 chars]9, 1]'#10#10'First differing element 0:'#10'1'#10'0'#10 +
    #10'Second list contains 38 additional elements.'#10'First extra el' +
    'ement 3:'#10'3'#10#10'- [1, 2, 4]'#10'+ [0,'#10'+  1,'#10'+  2,'#10 +
    '+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10'+  8,'#10'+  9,'#10 +
    '+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+  14,'#10'+  15,'#10'+' +
    '  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+  20,'#10'+  21,'#10'+' +
    '  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+  26,'#10'+  27,'#10'+' +
    '  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+  32,'#10'+  33,'#10'+' +
    '  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+  38,'#10'+  39,'#10'+' +
    '  1]'),
  (Method: 'assertNotEqual'; Args:
    '80049563000000000000005d94284b014b024b04655d94284b004b014b024b034b' +
    '044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b14' +
    '4b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b' +
    '254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000005d94284b014b024b04658cb454686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != ''The quick brown fox jumps over the lazy [136 chars]' +
    'og. '''),
  (Method: 'assertEqual'; Args:
    '800495c5000000000000005d94284b014b024b04658cb57854686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e2054686520717569636b2062726f776e20666f78206a756d7073206f766572' +
    '20746865206c617a7920646f672e2054686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1, 2, 4] != ''xThe quick brown fox jumps over the lazy[137 chars]' +
    'og. '''),
  (Method: 'assertNotEqual'; Args:
    '800495c5000000000000005d94284b014b024b04658cb57854686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e2054686520717569636b2062726f776e20666f78206a756d7073206f766572' +
    '20746865206c617a7920646f672e2054686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000004b014b0286948886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != True'),
  (Method: 'assertNotEqual'; Args:
    '8004950a000000000000004b014b0286948886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000004b014b0286944b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != 0'),
  (Method: 'assertEqual'; Args:
    '8004950c000000000000004b014b0286948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != '''''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000004b014b0286948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '80049513000000000000004b014b0286945d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000004b014b028694680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000004b014b0286944b014b024b03879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2) != (1, 2, 3)'#10#10'Second tuple contains 1 ' +
    'additional elements.'#10'First extra element 2:'#10'3'#10#10'- (1,' +
    ' 2)'#10'+ (1, 2, 3)'#10'?      +++'#10),
  (Method: 'assertEqual'; Args:
    '800495c0000000000000004b014b0286948cb454686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2) != ''The quick brown fox jumps over the lazy [136 chars]og.' +
    ' '''),
  (Method: 'assertNotEqual'; Args:
    '800495c0000000000000004b014b0286948cb454686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957c000000000000004b014b028694288c0161948c0162948c0163948c0164' +
    '948c0165948c0166948c0167948c01689468016802680368046805680668076808' +
    '680168026803680468056806680768086801680268036804680568066807680868' +
    '016802680368046805680668076808680168026803680468056806680768087494' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2) != (''a'', ''b'', ''c'', ''d'', ''e'', ''f''' +
    ', ''g'', ''h'', ''[193 chars] ''h'')'#10#10'First differing elemen' +
    't 0:'#10'1'#10'''a'''#10#10'Second tuple contains 46 additional el' +
    'ements.'#10'First extra element 2:'#10'''c'''#10#10'- (1, 2)'#10'+' +
    ' (''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10 +
    '+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10 +
    '+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10 +
    '+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10 +
    '+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10 +
    '+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10 +
    '+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10 +
    '+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''h'')'),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000004b014b028694288c0161948c0162948c0163948c0164' +
    '948c0165948c0166948c0167948c01689468016802680368046805680668076808' +
    '680168026803680468056806680768086801680268036804680568066807680868' +
    '01680268036804680568066807680868016802680368046805680668078c017a94' +
    '749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2) != (''a'', ''b'', ''c'', ''d'', ''e'', ''f''' +
    ', ''g'', ''h'', ''[193 chars] ''z'')'#10#10'First differing elemen' +
    't 0:'#10'1'#10'''a'''#10#10'Second tuple contains 46 additional el' +
    'ements.'#10'First extra element 2:'#10'''c'''#10#10'- (1, 2)'#10'+' +
    ' (''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10 +
    '+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10 +
    '+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10 +
    '+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10 +
    '+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10 +
    '+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10 +
    '+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10 +
    '+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''z'')'),
  (Method: 'assertNotEqual'; Args:
    '8004957e000000000000004b014b028694288c0161948c0162948c0163948c0164' +
    '948c0165948c0166948c0167948c01689468016802680368046805680668076808' +
    '680168026803680468056806680768086801680268036804680568066807680868' +
    '01680268036804680568066807680868016802680368046805680668078c017a94' +
    '749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049513000000000000004b014b024b0387948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000004b014b024b0387945d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != []'),
  (Method: 'assertEqual'; Args:
    '80049511000000000000004b014b024b0387944b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2, 3) != (1, 2)'#10#10'First tuple contains 1 a' +
    'dditional elements.'#10'First extra element 2:'#10'3'#10#10'- (1, ' +
    '2, 3)'#10'?      ---'#10#10'+ (1, 2)'),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000004b014b024b038794680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049511000000000000004b014b024b0387948f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != {1}'),
  (Method: 'assertEqual'; Args:
    '8004951f000000000000004b014b024b0387945d94285d94284b014b02655d9428' +
    '4b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != [[1, 2], [3, 5]]'),
  (Method: 'assertNotEqual'; Args:
    '8004951f000000000000004b014b024b0387945d94285d94284b014b02655d9428' +
    '4b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000004b014b024b0387948c0c6f6e650a320a74687265650a' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != ''one\n2\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '80049515000000000000004b014b024b0387948c076f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != ''one\ntwo'''),
  (Method: 'assertEqual'; Args:
    '8004955d000000000000004b014b024b0387945d94284b004b014b024b034b044b' +
    '054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b15' +
    '4b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b' +
    '266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars],' +
    ' 38]'),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000004b014b024b0387948cb454686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2021686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != ''The quick brown fox jumps over the lazy [136 chars]' +
    'og. '''),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000004b014b024b0387948cb57854686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e2054686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(1, 2, 3) != ''xThe quick brown fox jumps over the lazy[137 chars]' +
    'og. '''),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000004b014b024b038794288c0161948c0162948c0163948c' +
    '0164948c0165948c0166948c0167948c0168946801680268036804680568066807' +
    '680868016802680368046805680668076808680168026803680468056806680768' +
    '086801680268036804680568066807680868016802680368046805680668076808' +
    '749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2, 3) != (''a'', ''b'', ''c'', ''d'', ''e'', ''' +
    'f'', ''g'', ''h'', ''[193 chars] ''h'')'#10#10'First differing ele' +
    'ment 0:'#10'1'#10'''a'''#10#10'Second tuple contains 45 additional' +
    ' elements.'#10'First extra element 3:'#10'''d'''#10#10'- (1, 2, 3)' +
    #10'+ (''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e''' +
    ','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''' +
    'b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+' +
    '  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10 +
    '+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10 +
    '+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10 +
    '+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10 +
    '+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10 +
    '+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'')'),
  (Method: 'assertEqual'; Args:
    '80049580000000000000004b014b024b038794288c0161948c0162948c0163948c' +
    '0164948c0165948c0166948c0167948c0168946801680268036804680568066807' +
    '680868016802680368046805680668076808680168026803680468056806680768' +
    '086801680268036804680568066807680868016802680368046805680668078c01' +
    '7a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (1, 2, 3) != (''a'', ''b'', ''c'', ''d'', ''e'', ''' +
    'f'', ''g'', ''h'', ''[193 chars] ''z'')'#10#10'First differing ele' +
    'ment 0:'#10'1'#10'''a'''#10#10'Second tuple contains 45 additional' +
    ' elements.'#10'First extra element 3:'#10'''d'''#10#10'- (1, 2, 3)' +
    #10'+ (''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e''' +
    ','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''' +
    'b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+' +
    '  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10 +
    '+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''h'','#10 +
    '+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10'+  ''e'','#10 +
    '+  ''f'','#10'+  ''g'','#10'+  ''h'','#10'+  ''a'','#10'+  ''b'','#10 +
    '+  ''c'','#10'+  ''d'','#10'+  ''e'','#10'+  ''f'','#10'+  ''g'','#10 +
    '+  ''h'','#10'+  ''a'','#10'+  ''b'','#10'+  ''c'','#10'+  ''d'','#10 +
    '+  ''e'','#10'+  ''f'','#10'+  ''g'','#10'+  ''z'')'),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000007d948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000007d945d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000007d94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d947d948c0161944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {''a'': 1}'#10'- {}'#10'+ {''a'': 1}'),
  (Method: 'assertNotEqual'; Args:
    '8004950e000000000000007d947d948c0161944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d947d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {''a'': 2}'#10'- {}'#10'+ {''a'': 2}'),
  (Method: 'assertNotEqual'; Args:
    '8004950e000000000000007d947d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000007d947d94288c0161944b018c0162945d94284b014b02' +
    '657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {''a'': 1, ''b'': [1, 2]}'#10'- {}'#10'+ {''a'': 1, ''b'': [' +
    '1, 2]}'),
  (Method: 'assertNotEqual'; Args:
    '8004951b000000000000007d947d94288c0161944b018c0162945d94284b014b02' +
    '657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000007d948f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {1, 2}'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000007d948a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != 10000000000000000000000000'),
  (Method: 'assertNotEqual'; Args:
    '80049512000000000000007d948a0b0000004a4801141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049514000000000000007d948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != ''one\n2\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '800495bc000000000000007d948cb454686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f' +
    '76657220746865206c617a7920646f672e2054686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != ''The quick brown fox jumps over the lazy [136 chars]og. '''),
  (Method: 'assertNotEqual'; Args:
    '800495bc000000000000007d948cb454686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f' +
    '76657220746865206c617a7920646f672e2054686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d947d94288c046b657930944b008c046b657931944b' +
    '018c046b657932944b028c046b657933944b038c046b657934944b048c046b6579' +
    '35944b058c046b657936944b068c046b657937944b078c046b657938944b088c04' +
    '6b657939944b098c056b65793130944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': [89 chars]' +
    ': 11}'#10'- {}'#10'+ {''key0'': 0,'#10'+  ''key1'': 1,'#10'+  ''ke' +
    'y10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': 2,'#10'+  ''key3' +
    ''': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10'+  ''key6'': 6,' +
    #10'+  ''key7'': 7,'#10'+  ''key8'': 8,'#10'+  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d947d94288c046b657930944b008c046b657931944b' +
    '018c046b657932944b028c046b657933944b038c046b657934944b048c046b6579' +
    '35944b058c046b657936944b068c046b657937944b008c046b657938944b088c04' +
    '6b657939944b098c056b65793130944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': [89 chars]' +
    ': 11}'#10'- {}'#10'+ {''key0'': 0,'#10'+  ''key1'': 1,'#10'+  ''ke' +
    'y10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': 2,'#10'+  ''key3' +
    ''': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10'+  ''key6'': 6,' +
    #10'+  ''key7'': 0,'#10'+  ''key8'': 8,'#10'+  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004957a000000000000007d94288c0161948c0162948c0163948c0164948c0165' +
    '948c0166948c0167948c0168946801680268036804680568066807680868016802' +
    '680368046805680668076808680168026803680468056806680768086801680268' +
    '036804680568066807680868016802680368046805680668078c017a9474948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{} != (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [19' +
    '4 chars] ''z'')'),
  (Method: 'assertEqual'; Args:
    '80049514000000000000007d948c0161944b01738c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != ''caf'#195#169''''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d948c0161944b01737d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {}'#10'- {''a'': 1}'#10'+ {}'),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d948c0161944b0173680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049513000000000000007d948c0161944b01737d9468014b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {''a'': 2}'#10'- {''a'': 1}'#10'?       ^'#10#10'+ {' +
    '''a'': 2}'#10'?       ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049513000000000000007d948c0161944b01737d9468014b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049520000000000000007d948c0161944b01737d942868014b018c0162945d94' +
    '284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {''a'': 1, ''b'': [1, 2]}'#10'- {''a'': 1}'#10'+ {''' +
    'a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertNotEqual'; Args:
    '80049520000000000000007d948c0161944b01737d942868014b018c0162945d94' +
    '284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049512000000000000007d948c0161944b01738f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {1}'),
  (Method: 'assertEqual'; Args:
    '80049520000000000000007d948c0161944b01735d94285d94284b014b02655d94' +
    '284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '80049562000000000000007d948c0161944b01735d94284b004b014b024b034b04' +
    '4b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b' +
    '154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b25' +
    '4b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]' +
    '9, 1]'),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000007d948c0161944b01738cb454686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e2054686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != ''The quick brown fox jumps over the lazy [136 chars' +
    ']og. '''),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d948c0161944b01737d94288c046b657930944b008c' +
    '046b657931944b018c046b657932944b028c046b657933944b038c046b65793494' +
    '4b048c046b657935944b058c046b657936944b068c046b657937944b078c046b65' +
    '7938944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b' +
    '0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[' +
    '88 chars]: 11}'#10'- {''a'': 1}'#10'+ {''key0'': 0,'#10'+  ''key1''' +
    ': 1,'#10'+  ''key10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': ' +
    '2,'#10'+  ''key3'': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10 +
    '+  ''key6'': 6,'#10'+  ''key7'': 7,'#10'+  ''key8'': 8,'#10'+  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d948c0161944b01737d94288c046b657930944b008c' +
    '046b657931944b018c046b657932944b028c046b657933944b038c046b65793494' +
    '4b048c046b657935944b058c046b657936944b068c046b657937944b008c046b65' +
    '7938944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b' +
    '0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[' +
    '88 chars]: 11}'#10'- {''a'': 1}'#10'+ {''key0'': 0,'#10'+  ''key1''' +
    ': 1,'#10'+  ''key10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': ' +
    '2,'#10'+  ''key3'': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10 +
    '+  ''key6'': 6,'#10'+  ''key7'': 0,'#10'+  ''key8'': 8,'#10'+  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '80049514000000000000007d948c0161944b02738c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != ''caf'#195#169''''),
  (Method: 'assertNotEqual'; Args:
    '80049514000000000000007d948c0161944b02738c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d948c0161944b02737d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {}'#10'- {''a'': 2}'#10'+ {}'),
  (Method: 'assertNotEqual'; Args:
    '8004950e000000000000007d948c0161944b02737d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049513000000000000007d948c0161944b02737d9468014b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {''a'': 1}'#10'- {''a'': 2}'#10'?       ^'#10#10'+ {' +
    '''a'': 1}'#10'?       ^'#10),
  (Method: 'assertEqual'; Args:
    '8004950e000000000000007d948c0161944b0273680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049520000000000000007d948c0161944b02737d942868014b018c0162945d94' +
    '284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {''a'': 1, ''b'': [1, 2]}'#10'- {''a'': 2}'#10'+ {''' +
    'a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '80049514000000000000007d948c0161944b02738f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {1, 2}'),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d948c0161944b02737d94288c046b657930944b008c' +
    '046b657931944b018c046b657932944b028c046b657933944b038c046b65793494' +
    '4b048c046b657935944b058c046b657936944b068c046b657937944b078c046b65' +
    '7938944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b' +
    '0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[' +
    '88 chars]: 11}'#10'- {''a'': 2}'#10'+ {''key0'': 0,'#10'+  ''key1''' +
    ': 1,'#10'+  ''key10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': ' +
    '2,'#10'+  ''key3'': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10 +
    '+  ''key6'': 6,'#10'+  ''key7'': 7,'#10'+  ''key8'': 8,'#10'+  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d948c0161944b02737d94288c046b657930944b008c' +
    '046b657931944b018c046b657932944b028c046b657933944b038c046b65793494' +
    '4b048c046b657935944b058c046b657936944b068c046b657937944b008c046b65' +
    '7938944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b' +
    '0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 2} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[' +
    '88 chars]: 11}'#10'- {''a'': 2}'#10'+ {''key0'': 0,'#10'+  ''key1''' +
    ': 1,'#10'+  ''key10'': 10,'#10'+  ''key11'': 11,'#10'+  ''key2'': ' +
    '2,'#10'+  ''key3'': 3,'#10'+  ''key4'': 4,'#10'+  ''key5'': 5,'#10 +
    '+  ''key6'': 6,'#10'+  ''key7'': 0,'#10'+  ''key8'': 8,'#10'+  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '680186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != ''a'''),
  (Method: 'assertEqual'; Args:
    '80049523000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '5d94284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != {}'#10'- {''a'': 1, ''b'': [1, 2]}'#10 +
    '+ {}'),
  (Method: 'assertEqual'; Args:
    '80049520000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d9468014b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != {''a'': 1}'#10'- {''a'': 1, ''b'': [1' +
    ', 2]}'#10'+ {''a'': 1}'),
  (Method: 'assertNotEqual'; Args:
    '80049520000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d9468014b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049520000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d9468014b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != {''a'': 2}'#10'- {''a'': 1, ''b'': [1' +
    ', 2]}'#10'+ {''a'': 2}'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004951b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} == {''a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '8004952a000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '8c0e6f6e650a74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != ''one\ntwo\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '800495d0000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '8cb454686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != ''The quick brown fox jumps over the ' +
    'lazy [136 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004958b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d94288c046b657930944b008c046b657931944b018c046b657932944b028c046b' +
    '657933944b038c046b657934944b048c046b657935944b058c046b657936944b06' +
    '8c046b657937944b078c046b657938944b088c046b657939944b098c056b657931' +
    '30944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != {''key0'': 0, ''key1'': 1, ''key2'': ' +
    '2, ''key3'': 3[88 chars]: 11}'#10'- {''a'': 1, ''b'': [1, 2]}'#10'+' +
    ' {''key0'': 0,'#10'+  ''key1'': 1,'#10'+  ''key10'': 10,'#10'+  ''' +
    'key11'': 11,'#10'+  ''key2'': 2,'#10'+  ''key3'': 3,'#10'+  ''key4' +
    ''': 4,'#10'+  ''key5'': 5,'#10'+  ''key6'': 6,'#10'+  ''key7'': 7,' +
    #10'+  ''key8'': 8,'#10'+  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004958b000000000000007d94288c0161944b018c0162945d94284b014b026575' +
    '7d94288c046b657930944b008c046b657931944b018c046b657932944b028c046b' +
    '657933944b038c046b657934944b048c046b657935944b058c046b657936944b06' +
    '8c046b657937944b008c046b657938944b088c046b657939944b098c056b657931' +
    '30944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''a'': 1, ''b'': [1, 2]} != {''key0'': 0, ''key1'': 1, ''key2'': ' +
    '2, ''key3'': 3[88 chars]: 11}'#10'- {''a'': 1, ''b'': [1, 2]}'#10'+' +
    ' {''key0'': 0,'#10'+  ''key1'': 1,'#10'+  ''key10'': 10,'#10'+  ''' +
    'key11'': 11,'#10'+  ''key2'': 2,'#10'+  ''key3'': 3,'#10'+  ''key4' +
    ''': 4,'#10'+  ''key5'': 5,'#10'+  ''key6'': 6,'#10'+  ''key7'': 0,' +
    #10'+  ''key8'': 8,'#10'+  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004950a000000000000008f94284b01904e86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != None'),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008f94284b01904b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != (1, 2)'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000008f94284b01907d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != {''a'': 2}'),
  (Method: 'assertEqual'; Args:
    '8004950b000000000000008f94284b0190680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004950b000000000000008f94284b0190680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} == {1}'),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008f94284b01908f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Items in the second set but not the first:'#10'2'),
  (Method: 'assertNotEqual'; Args:
    '80049511000000000000008f94284b01908f94284b014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000008f94284b01908c0e6f6e650a74776f0a74687265650a' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != ''one\ntwo\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '800495c1000000000000008f94284b01908cb554686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != ''The quick brown fox jumps over the lazy [137 chars]g. x'''),
  (Method: 'assertEqual'; Args:
    '800495c0000000000000008f94284b01908cb454686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2021686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1} != ''The quick brown fox jumps over the lazy [136 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004950c000000000000008f94284b014b02908886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != True'),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000008f94284b014b02904b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != 1'),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008f94284b014b02908f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Items in the first set but not the second:'#10'2'),
  (Method: 'assertEqual'; Args:
    '8004950d000000000000008f94284b014b0290680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008f94284b014b02908a0b0000004a4801141695450886' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '8004951f000000000000008f94284b014b02905d94285d94284b014b02655d9428' +
    '4b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != [[1, 2], [3, 4]]'),
  (Method: 'assertEqual'; Args:
    '80049561000000000000008f94284b014b02905d94284b004b014b024b034b044b' +
    '054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b15' +
    '4b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b' +
    '264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]9, 1' +
    ']'),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008f94284b014b02908cb454686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != ''The quick brown fox jumps over the lazy [136 chars]og.' +
    ' '''),
  (Method: 'assertEqual'; Args:
    '8004957d000000000000008f94284b014b02907d94288c046b657930944b008c04' +
    '6b657931944b018c046b657932944b028c046b657933944b038c046b657934944b' +
    '048c046b657935944b058c046b657936944b068c046b657937944b008c046b6579' +
    '38944b088c046b657939944b098c056b65793130944b0a8c056b65793131944b0b' +
    '7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{1, 2} != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': [89 ch' +
    'ars]: 11}'),
  (Method: 'assertEqual'; Args:
    '8004950900000000000000430178947d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'b''x'' != {}'),
  (Method: 'assertEqual'; Args:
    '800495090000000000000043017894680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '800495090000000000000043017894680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'b''x'' == b''x'''),
  (Method: 'assertEqual'; Args:
    '8004951600000000000000430178948c0c6f6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'b''x'' != ''one\n2\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '800495be00000000000000430178948cb454686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2054686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2021686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'b''x'' != ''The quick brown fox jumps over the lazy [136 chars]og.' +
    ' '''),
  (Method: 'assertEqual'; Args:
    '8004957900000000000000430178947d94288c046b657930944b008c046b657931' +
    '944b018c046b657932944b028c046b657933944b038c046b657934944b048c046b' +
    '657935944b058c046b657936944b068c046b657937944b008c046b657938944b08' +
    '8c046b657939944b098c056b65793130944b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'b''x'' != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 cha' +
    'rs]: 11}'),
  (Method: 'assertEqual'; Args:
    '80049512000000000000008a0b0000004a480114169545084b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != 0'),
  (Method: 'assertNotEqual'; Args:
    '80049512000000000000008a0b0000004a480114169545084b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049512000000000000008a0b0000004a480114169545084b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != 1'),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008a0b0000004a480114169545084afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != -3'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000008a0b0000004a480114169545084afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008a0b0000004a480114169545085d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != [1]'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000008a0b0000004a480114169545085d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000008a0b0000004a480114169545085d94284b014b024b04' +
    '6586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '8004951a000000000000008a0b0000004a480114169545085d94284b014b024b04' +
    '6586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008a0b0000004a480114169545084b014b024b03879486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != (1, 2, 3)'),
  (Method: 'assertEqual'; Args:
    '8004951d000000000000008a0b0000004a480114169545088a0b0000004a480114' +
    '1695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004951d000000000000008a0b0000004a480114169545088a0b0000004a480114' +
    '1695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 == 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '80049524000000000000008a0b0000004a480114169545085d94285d94284b014b' +
    '02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '80049566000000000000008a0b0000004a480114169545085d94284b004b014b02' +
    '4b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b' +
    '134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b23' +
    '4b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 1' +
    '1, 12[107 chars]9, 1]'),
  (Method: 'assertNotEqual'; Args:
    '80049566000000000000008a0b0000004a480114169545085d94284b004b014b02' +
    '4b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b' +
    '134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b23' +
    '4b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c8000000000000008a0b0000004a480114169545088cb578546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f' +
    '76657220746865206c617a7920646f672e2054686520717569636b2062726f776e' +
    '20666f78206a756d7073206f76657220746865206c617a7920646f672e20546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != ''xThe quick brown fox jumps over th' +
    'e lazy[137 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '80049582000000000000008a0b0000004a480114169545087d94288c046b657930' +
    '944b008c046b657931944b018c046b657932944b028c046b657933944b038c046b' +
    '657934944b048c046b657935944b058c046b657936944b068c046b657937944b00' +
    '8c046b657938944b088c046b657939944b098c056b65793130944b0a8c056b6579' +
    '3131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != {''key0'': 0, ''key1'': 1, ''key2'':' +
    ' 2, ''key3'':[90 chars]: 11}'),
  (Method: 'assertEqual'; Args:
    '80049583000000000000008a0b0000004a48011416954508288c0161948c016294' +
    '8c0163948c0164948c0165948c0166948c0167948c016894680068016802680368' +
    '046805680668076800680168026803680468056806680768006801680268036804' +
    '680568066807680068016802680368046805680668076800680168026803680468' +
    '0568066807749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '10000000000000000000000000 != (''a'', ''b'', ''c'', ''d'', ''e'', ' +
    '''f'', ''g'', ''h'', [194 chars] ''h'')'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000005d94285d94284b014b02655d94284b034b0465658c01' +
    '619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 4]] != ''a'''),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != []'#10#10'First list contains 2 ' +
    'additional elements.'#10'First extra element 0:'#10'[1, 2]'#10#10'-' +
    ' [[1, 2], [3, 4]]'#10'+ []'),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '4b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [1]'#10#10'First differing eleme' +
    'nt 0:'#10'[1, 2]'#10'1'#10#10'First list contains 1 additional ele' +
    'ments.'#10'First extra element 1:'#10'[3, 4]'#10#10'- [[1, 2], [3,' +
    ' 4]]'#10'+ [1]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [1, 2, 3]'#10#10'First differing' +
    ' element 0:'#10'[1, 2]'#10'1'#10#10'Second list contains 1 additio' +
    'nal elements.'#10'First extra element 2:'#10'3'#10#10'- [[1, 2], [' +
    '3, 4]]'#10'+ [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [1, 2, 4]'#10#10'First differing' +
    ' element 0:'#10'[1, 2]'#10'1'#10#10'Second list contains 1 additio' +
    'nal elements.'#10'First extra element 2:'#10'4'#10#10'- [[1, 2], [' +
    '3, 4]]'#10'+ [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951d000000000000005d94285d94284b014b02655d94284b034b0465654b01' +
    '4b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 4]] != (1, 2)'),
  (Method: 'assertEqual'; Args:
    '8004951d000000000000005d94285d94284b014b02655d94284b034b0465658f94' +
    '284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 4]] != {1}'),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0465656800' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004952b000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '285d94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [[1, 2], [3, 5]]'#10#10'First di' +
    'ffering element 1:'#10'[3, 4]'#10'[3, 5]'#10#10'- [[1, 2], [3, 4]]' +
    #10'?              ^'#10#10'+ [[1, 2], [3, 5]]'#10'?              ^' +
    #10),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0465658c07' +
    '6f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 4]] != ''one\ntwo'''),
  (Method: 'assertNotEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0465658c07' +
    '6f6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004956b000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[103 chars], 39]'#10#10'First differing element 0:'#10'[' +
    '1, 2]'#10'0'#10#10'Second list contains 38 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 4]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38,'#10'+  39]'),
  (Method: 'assertEqual'; Args:
    '80049569000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[99 chars], 38]'#10#10'First differing element 0:'#10'[1' +
    ', 2]'#10'0'#10#10'Second list contains 37 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 4]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38]'),
  (Method: 'assertEqual'; Args:
    '8004956d000000000000005d94285d94284b014b02655d94284b034b0465655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 4]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[106 chars]9, 1]'#10#10'First differing element 0:'#10'[' +
    '1, 2]'#10'0'#10#10'Second list contains 39 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 4]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38,'#10'+  39,'#10'+  1]'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000005d94285d94284b014b02655d94284b034b0565658c01' +
    '629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] != ''b'''),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != []'#10#10'First list contains 2 ' +
    'additional elements.'#10'First extra element 0:'#10'[1, 2]'#10#10'-' +
    ' [[1, 2], [3, 5]]'#10'+ []'),
  (Method: 'assertNotEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '4b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [1]'#10#10'First differing eleme' +
    'nt 0:'#10'[1, 2]'#10'1'#10#10'First list contains 1 additional ele' +
    'ments.'#10'First extra element 1:'#10'[3, 5]'#10#10'- [[1, 2], [3,' +
    ' 5]]'#10'+ [1]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [1, 2, 3]'#10#10'First differing' +
    ' element 0:'#10'[1, 2]'#10'1'#10#10'Second list contains 1 additio' +
    'nal elements.'#10'First extra element 2:'#10'3'#10#10'- [[1, 2], [' +
    '3, 5]]'#10'+ [1, 2, 3]'),
  (Method: 'assertEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [1, 2, 4]'#10#10'First differing' +
    ' element 0:'#10'[1, 2]'#10'1'#10#10'Second list contains 1 additio' +
    'nal elements.'#10'First extra element 2:'#10'4'#10#10'- [[1, 2], [' +
    '3, 5]]'#10'+ [1, 2, 4]'),
  (Method: 'assertNotEqual'; Args:
    '80049521000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565657d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] != {}'),
  (Method: 'assertNotEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565657d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004952d000000000000005d94285d94284b014b02655d94284b034b0565657d94' +
    '288c0161944b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] != {''a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '8004952b000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '285d94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [[1, 2], [3, 4]]'#10#10'First di' +
    'ffering element 1:'#10'[3, 5]'#10'[3, 4]'#10#10'- [[1, 2], [3, 5]]' +
    #10'?              ^'#10#10'+ [[1, 2], [3, 4]]'#10'?              ^' +
    #10),
  (Method: 'assertEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565656800' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049519000000000000005d94285d94284b014b02655d94284b034b0565656800' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] == [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '8004956b000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[103 chars], 39]'#10#10'First differing element 0:'#10'[' +
    '1, 2]'#10'0'#10#10'Second list contains 38 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 5]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38,'#10'+  39]'),
  (Method: 'assertEqual'; Args:
    '80049569000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[99 chars], 38]'#10#10'First differing element 0:'#10'[1' +
    ', 2]'#10'0'#10#10'Second list contains 37 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 5]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38]'),
  (Method: 'assertNotEqual'; Args:
    '80049569000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004956d000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [[1, 2], [3, 5]] != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1' +
    '0, 11, 12,[106 chars]9, 1]'#10#10'First differing element 0:'#10'[' +
    '1, 2]'#10'0'#10#10'Second list contains 39 additional elements.'#10 +
    'First extra element 2:'#10'2'#10#10'- [[1, 2], [3, 5]]'#10'+ [0,'#10 +
    '+  1,'#10'+  2,'#10'+  3,'#10'+  4,'#10'+  5,'#10'+  6,'#10'+  7,'#10 +
    '+  8,'#10'+  9,'#10'+  10,'#10'+  11,'#10'+  12,'#10'+  13,'#10'+ ' +
    ' 14,'#10'+  15,'#10'+  16,'#10'+  17,'#10'+  18,'#10'+  19,'#10'+ ' +
    ' 20,'#10'+  21,'#10'+  22,'#10'+  23,'#10'+  24,'#10'+  25,'#10'+ ' +
    ' 26,'#10'+  27,'#10'+  28,'#10'+  29,'#10'+  30,'#10'+  31,'#10'+ ' +
    ' 32,'#10'+  33,'#10'+  34,'#10'+  35,'#10'+  36,'#10'+  37,'#10'+ ' +
    ' 38,'#10'+  39,'#10'+  1]'),
  (Method: 'assertNotEqual'; Args:
    '8004956d000000000000005d94285d94284b014b02655d94284b034b0565655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cf000000000000005d94285d94284b014b02655d94284b034b0565658cb5' +
    '7854686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e2054686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] != ''xThe quick brown fox jumps over the lazy[137' +
    ' chars]og. '''),
  (Method: 'assertEqual'; Args:
    '8004958c000000000000005d94285d94284b014b02655d94284b034b056565288c' +
    '0161948c0162948c0163948c0164948c0165948c0166948c0167948c0168946803' +
    '680468056806680768086809680a6803680468056806680768086809680a680368' +
    '0468056806680768086809680a6803680468056806680768086809680a68036804' +
    '680568066807680868098c017a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[[1, 2], [3, 5]] != (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g' +
    ''', ''h'', [194 chars] ''z'')'),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c0e6f6e650a74776f0a74687265650a948986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != False'),
  (Method: 'assertNotEqual'; Args:
    '80049515000000000000008c0e6f6e650a74776f0a74687265650a948986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008c0e6f6e650a74776f0a74687265650a948c01619486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''a'''#10'+ a'#10'- one'#10'- two'#10'- t' +
    'hree'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008c0e6f6e650a74776f0a74687265650a948c01629486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''b'''#10'+ b'#10'- one'#10'- two'#10'- t' +
    'hree'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049517000000000000008c0e6f6e650a74776f0a74687265650a948c00948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != '''''#10'- one'#10'- two'#10'- three'#10),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000008c0e6f6e650a74776f0a74687265650a948c05636166' +
    'c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''caf'#195#169''''#10'+ caf'#195#169#10'-' +
    ' one'#10'- two'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000008c0e6f6e650a74776f0a74687265650a948f94284b01' +
    '9086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != {1}'),
  (Method: 'assertEqual'; Args:
    '80049518000000000000008c0e6f6e650a74776f0a74687265650a944301789486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != b''x'''),
  (Method: 'assertNotEqual'; Args:
    '80049518000000000000008c0e6f6e650a74776f0a74687265650a944301789486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0e6f6e650a74776f0a74687265650a94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049523000000000000008c0e6f6e650a74776f0a74687265650a948c0c6f6e65' +
    '0a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''one\n2\nthree\n'''#10'  one'#10'- two'#10 +
    '+ 2'#10'  three'#10),
  (Method: 'assertNotEqual'; Args:
    '80049523000000000000008c0e6f6e650a74776f0a74687265650a948c0c6f6e65' +
    '0a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951e000000000000008c0e6f6e650a74776f0a74687265650a948c076f6e65' +
    '0a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''one\ntwo'''#10'  one'#10'  two'#10'- th' +
    'ree'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '8004956a000000000000008c0e6f6e650a74776f0a74687265650a945d94284b00' +
    '4b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b' +
    '114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b21' +
    '4b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12' +
    '[107 chars]9, 1]'),
  (Method: 'assertNotEqual'; Args:
    '8004956a000000000000008c0e6f6e650a74776f0a74687265650a945d94284b00' +
    '4b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b' +
    '114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b21' +
    '4b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cb000000000000008c0e6f6e650a74776f0a74687265650a948cb4546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''The quick brown fox jumps over the lazy' +
    ' d[135 chars]og. '''#10'+ The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. The quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. '#10'- one'#10'- two'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495cc000000000000008c0e6f6e650a74776f0a74687265650a948cb5546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2054686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''The quick brown fox jumps over the lazy' +
    ' d[136 chars]g. x'''#10'+ The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. The quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. x'#10'- one'#10'- two'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495cb000000000000008c0e6f6e650a74776f0a74687265650a948cb4546865' +
    '20717569636b2062726f776e20666f78206a756d7073206f76657220746865206c' +
    '617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d70' +
    '73206f76657220746865206c617a7920646f672e2021686520717569636b206272' +
    '6f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e20' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''The quick brown fox jumps over the lazy' +
    ' d[135 chars]og. '''#10'+ The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. !he quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. '#10'- one'#10'- two'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495cc000000000000008c0e6f6e650a74776f0a74687265650a948cb5785468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo\nthree\n'' != ''xThe quick brown fox jumps over the laz' +
    'y [136 chars]og. '''#10'+ xThe quick brown fox jumps over the lazy' +
    ' dog. The quick brown fox jumps over the lazy dog. The quick brown' +
    ' fox jumps over the lazy dog. The quick brown fox jumps over the l' +
    'azy dog. '#10'- one'#10'- two'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0c6f6e650a320a74687265650a948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''a'''#10'+ a'#10'- one'#10'- 2'#10'- three' +
    #10'- '#10),
  (Method: 'assertNotEqual'; Args:
    '80049516000000000000008c0c6f6e650a320a74687265650a948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0c6f6e650a320a74687265650a948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''b'''#10'+ b'#10'- one'#10'- 2'#10'- three' +
    #10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c0c6f6e650a320a74687265650a948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != '''''#10'- one'#10'- 2'#10'- three'#10),
  (Method: 'assertEqual'; Args:
    '8004951a000000000000008c0c6f6e650a320a74687265650a948c05636166c3a9' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''caf'#195#169''''#10'+ caf'#195#169#10'- o' +
    'ne'#10'- 2'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049514000000000000008c0c6f6e650a320a74687265650a947d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != {}'),
  (Method: 'assertEqual'; Args:
    '8004951b000000000000008c0c6f6e650a320a74687265650a947d948c0161944b' +
    '027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != {''a'': 2}'),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c0c6f6e650a320a74687265650a944301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != b''x'''),
  (Method: 'assertNotEqual'; Args:
    '80049516000000000000008c0c6f6e650a320a74687265650a944301789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049523000000000000008c0c6f6e650a320a74687265650a948c0e6f6e650a74' +
    '776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''one\ntwo\nthree\n'''#10'  one'#10'- 2'#10 +
    '+ two'#10'  three'#10),
  (Method: 'assertNotEqual'; Args:
    '80049523000000000000008c0c6f6e650a320a74687265650a948c0e6f6e650a74' +
    '776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049514000000000000008c0c6f6e650a320a74687265650a94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049514000000000000008c0c6f6e650a320a74687265650a94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' == ''one\n2\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000008c0c6f6e650a320a74687265650a948c076f6e650a74' +
    '776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''one\ntwo'''#10'  one'#10'+ two'#10'- 2'#10 +
    '- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000008c0c6f6e650a320a74687265650a948cb45468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''The quick brown fox jumps over the lazy d' +
    '[135 chars]og. '''#10'+ The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. The quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. '#10'- one'#10'- 2'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495ca000000000000008c0c6f6e650a320a74687265650a948cb55468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''The quick brown fox jumps over the lazy d' +
    '[136 chars]g. x'''#10'+ The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. The quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. x'#10'- one'#10'- 2'#10'- three'#10'- '#10),
  (Method: 'assertNotEqual'; Args:
    '800495ca000000000000008c0c6f6e650a320a74687265650a948cb55468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2054686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000008c0c6f6e650a320a74687265650a948cb45468652071' +
    '7569636b2062726f776e20666f78206a756d7073206f76657220746865206c617a' +
    '7920646f672e2054686520717569636b2062726f776e20666f78206a756d707320' +
    '6f76657220746865206c617a7920646f672e2021686520717569636b2062726f77' +
    '6e20666f78206a756d7073206f76657220746865206c617a7920646f672e205468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''The quick brown fox jumps over the lazy d' +
    '[135 chars]og. '''#10'+ The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. !he quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. '#10'- one'#10'- 2'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '800495ca000000000000008c0c6f6e650a320a74687265650a948cb57854686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2054686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2054' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\n2\nthree\n'' != ''xThe quick brown fox jumps over the lazy ' +
    '[136 chars]og. '''#10'+ xThe quick brown fox jumps over the lazy d' +
    'og. The quick brown fox jumps over the lazy dog. The quick brown f' +
    'ox jumps over the lazy dog. The quick brown fox jumps over the laz' +
    'y dog. '#10'- one'#10'- 2'#10'- three'#10'- '#10),
  (Method: 'assertEqual'; Args:
    '80049512000000000000008c076f6e650a74776f944afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != -3'),
  (Method: 'assertNotEqual'; Args:
    '80049512000000000000008c076f6e650a74776f944afdffffff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c076f6e650a74776f94473ff000000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != 1.0'),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c076f6e650a74776f948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''a'''#10'+ a'#10'- one'#10'- two'#10),
  (Method: 'assertEqual'; Args:
    '80049511000000000000008c076f6e650a74776f948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''b'''#10'+ b'#10'- one'#10'- two'#10),
  (Method: 'assertEqual'; Args:
    '80049510000000000000008c076f6e650a74776f948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != '''''#10'- one'#10'- two'#10),
  (Method: 'assertNotEqual'; Args:
    '80049510000000000000008c076f6e650a74776f948c009486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049515000000000000008c076f6e650a74776f948c05636166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''caf'#195#169''''#10'+ caf'#195#169#10'- one'#10'-' +
    ' two'#10),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c076f6e650a74776f945d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != []'),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000008c076f6e650a74776f945d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049516000000000000008c076f6e650a74776f947d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != {''a'': 2}'),
  (Method: 'assertNotEqual'; Args:
    '80049516000000000000008c076f6e650a74776f947d948c0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951e000000000000008c076f6e650a74776f948c0e6f6e650a74776f0a7468' +
    '7265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''one\ntwo\nthree\n'''#10'  one'#10'  two'#10'+ th' +
    'ree'#10'+ '#10),
  (Method: 'assertNotEqual'; Args:
    '8004951e000000000000008c076f6e650a74776f948c0e6f6e650a74776f0a7468' +
    '7265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004951c000000000000008c076f6e650a74776f948c0c6f6e650a320a74687265' +
    '650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''one\n2\nthree\n'''#10'  one'#10'- two'#10'+ 2'#10 +
    '+ three'#10'+ '#10),
  (Method: 'assertNotEqual'; Args:
    '8004951c000000000000008c076f6e650a74776f948c0c6f6e650a320a74687265' +
    '650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950f000000000000008c076f6e650a74776f94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '8004950f000000000000008c076f6e650a74776f94680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' == ''one\ntwo'''),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008c076f6e650a74776f948cb454686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''The quick brown fox jumps over the lazy d[135 ch' +
    'ars]og. '''#10'+ The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. The quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. '#10 +
    '- one'#10'- two'#10),
  (Method: 'assertEqual'; Args:
    '800495c5000000000000008c076f6e650a74776f948cb554686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''The quick brown fox jumps over the lazy d[136 ch' +
    'ars]g. x'''#10'+ The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. The quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. x' +
    #10'- one'#10'- two'#10),
  (Method: 'assertNotEqual'; Args:
    '800495c5000000000000008c076f6e650a74776f948cb554686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2054686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008c076f6e650a74776f948cb454686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e2021686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''The quick brown fox jumps over the lazy d[135 ch' +
    'ars]og. '''#10'+ The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. !he quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. '#10 +
    '- one'#10'- two'#10),
  (Method: 'assertEqual'; Args:
    '800495c5000000000000008c076f6e650a74776f948cb57854686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e2054686520717569636b2062726f776e20666f78206a756d7073206f766572' +
    '20746865206c617a7920646f672e2054686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != ''xThe quick brown fox jumps over the lazy [136 ch' +
    'ars]og. '''#10'+ xThe quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10'- one'#10'- two'#10),
  (Method: 'assertNotEqual'; Args:
    '800495c5000000000000008c076f6e650a74776f948cb57854686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e2054686520717569636b2062726f776e20666f78206a756d7073206f766572' +
    '20746865206c617a7920646f672e2054686520717569636b2062726f776e20666f' +
    '78206a756d7073206f76657220746865206c617a7920646f672e20546865207175' +
    '69636b2062726f776e20666f78206a756d7073206f76657220746865206c617a79' +
    '20646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957f000000000000008c076f6e650a74776f947d94288c046b657930944b00' +
    '8c046b657931944b018c046b657932944b028c046b657933944b038c046b657934' +
    '944b048c046b657935944b058c046b657936944b068c046b657937944b078c046b' +
    '657938944b088c046b657939944b098c056b65793130944b0a8c056b6579313194' +
    '4b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[' +
    '90 chars]: 11}'),
  (Method: 'assertEqual'; Args:
    '8004957f000000000000008c076f6e650a74776f947d94288c046b657930944b00' +
    '8c046b657931944b018c046b657932944b028c046b657933944b038c046b657934' +
    '944b048c046b657935944b058c046b657936944b068c046b657937944b008c046b' +
    '657938944b088c046b657939944b098c056b65793130944b0a8c056b6579313194' +
    '4b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''one\ntwo'' != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[' +
    '90 chars]: 11}'),
  (Method: 'assertEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != []'#10#10'First list contains 40 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'+ []'#10'- [0,'#10'-  1,'#10'-' +
    '  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10 +
    '-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-' +
    '  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-' +
    '  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-' +
    '  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-' +
    '  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-' +
    '  39]'),
  (Method: 'assertEqual'; Args:
    '8004955c000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d944b01' +
    '6186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [1]'#10#10'First differing element 0:'#10'0'#10'1'#10#10 +
    'First list contains 39 additional elements.'#10'First extra elemen' +
    't 1:'#10'1'#10#10'+ [1]'#10'- [0,'#10'-  1,'#10'-  2,'#10'-  3,'#10 +
    '-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10'-  10,' +
    #10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-  16,'#10 +
    '-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-  22,'#10'-' +
    '  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-  28,'#10'-' +
    '  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-  34,'#10'-' +
    '  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39]'),
  (Method: 'assertNotEqual'; Args:
    '8004955c000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d944b01' +
    '6186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049561000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [1, 2, 3]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 37 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 3]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '80049561000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [1, 2, 4]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 37 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 4]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27657d948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39] != {}'),
  (Method: 'assertEqual'; Args:
    '80049560000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27657d948c01' +
    '61944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39] != {''a''' +
    ': 1}'),
  (Method: 'assertNotEqual'; Args:
    '80049560000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27657d948c01' +
    '61944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049560000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27657d948c01' +
    '61944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39] != {''a''' +
    ': 2}'),
  (Method: 'assertNotEqual'; Args:
    '80049560000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27657d948c01' +
    '61944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004956b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94285d' +
    '94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [[1, 2], [3, 4]]'#10#10'First differing element 0:'#10'0' +
    #10'[1, 2]'#10#10'First list contains 38 additional elements.'#10'F' +
    'irst extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 4]]'#10'- [0,'#10 +
    '-  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38,'#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '8004956b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94285d' +
    '94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [[1, 2], [3, 5]]'#10#10'First differing element 0:'#10'0' +
    #10'[1, 2]'#10#10'First list contains 38 additional elements.'#10'F' +
    'irst extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 5]]'#10'- [0,'#10 +
    '-  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38,'#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b276568008694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b276568008694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,' +
    ' 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 3' +
    '5, 36, 37, 38, 39] == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 1' +
    '3, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29,' +
    ' 30, 31, 32, 33, 34, 35, 36, 37, 38, 39]'),
  (Method: 'assertEqual'; Args:
    '800495a9000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b10' +
    '4b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b' +
    '214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[82 chars]24, 25, 26, 27, 28, 29, 30, 31, 32, 3' +
    '3, 34, 35, 36, 37, 38, 39] != [0, 1[82 chars]24, 25, 26, 27, 28, 2' +
    '9, 30, 31, 32, 33, 34, 35, 36, 37, 38]'#10#10'First list contains ' +
    '1 additional elements.'#10'First extra element 39:'#10'39'#10#10' ' +
    ' [0,'#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10 +
    '   7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   ' +
    '13,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   ' +
    '19,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   ' +
    '25,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   ' +
    '31,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   ' +
    '37,'#10'-  38,'#10'?    ^'#10#10'+  38]'#10'?    ^'#10#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '800495ad000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b10' +
    '4b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b' +
    '214b224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[85 chars] 25, 26, 27, 28, 29, 30, 31, 32, 33, ' +
    '34, 35, 36, 37, 38, 39] != [0, 1[85 chars] 25, 26, 27, 28, 29, 30,' +
    ' 31, 32, 33, 34, 35, 36, 37, 38, 39, 1]'#10#10'Second list contain' +
    's 1 additional elements.'#10'First extra element 40:'#10'1'#10#10' ' +
    ' [0,'#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10 +
    '   7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   ' +
    '13,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   ' +
    '19,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   ' +
    '25,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   ' +
    '31,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   ' +
    '37,'#10'   38,'#10'-  39]'#10'?    ^'#10#10'+  39,'#10'?    ^'#10#10 +
    '+  1]'),
  (Method: 'assertEqual'; Args:
    '8004950f010000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27658cb57854' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39] != ''xTh' +
    'e quick brown fox jumps over the lazy[137 chars]og. '''),
  (Method: 'assertEqual'; Args:
    '80049557000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != []'#10#10'First list contains 39 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'+ []'#10'- [0,'#10'-  1,'#10'-' +
    '  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10 +
    '-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-' +
    '  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-' +
    '  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-' +
    '  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-' +
    '  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38]'),
  (Method: 'assertNotEqual'; Args:
    '80049557000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955a000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d944b016186' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != [1]'#10#10'First differing element 0:'#10'0'#10'1'#10#10'F' +
    'irst list contains 38 additional elements.'#10'First extra element' +
    ' 1:'#10'1'#10#10'+ [1]'#10'- [0,'#10'-  1,'#10'-  2,'#10'-  3,'#10 +
    '-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10'-  10,' +
    #10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-  16,'#10 +
    '-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-  22,'#10'-' +
    '  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-  28,'#10'-' +
    '  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-  34,'#10'-' +
    '  35,'#10'-  36,'#10'-  37,'#10'-  38]'),
  (Method: 'assertNotEqual'; Args:
    '8004955a000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d944b016186' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955f000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b014b' +
    '024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != [1, 2, 3]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 36 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 3]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38]'),
  (Method: 'assertEqual'; Args:
    '8004955f000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b014b' +
    '024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != [1, 2, 4]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 36 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 4]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38]'),
  (Method: 'assertEqual'; Args:
    '8004955b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26654b014b028694' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38] != (1, 2' +
    ')'),
  (Method: 'assertEqual'; Args:
    '8004955d000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26654b014b024b03' +
    '879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38] != (1, 2' +
    ', 3)'),
  (Method: 'assertEqual'; Args:
    '80049557000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26657d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38] != {}'),
  (Method: 'assertEqual'; Args:
    '8004956b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26657d94288c0161' +
    '944b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38] != {''a''' +
    ': 1, ''b'': [1, 2]}'),
  (Method: 'assertNotEqual'; Args:
    '8004956b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26657d94288c0161' +
    '944b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b2665430178948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38] != b''x'''),
  (Method: 'assertNotEqual'; Args:
    '80049559000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b2665430178948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049569000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94285d9428' +
    '4b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != [[1, 2], [3, 4]]'#10#10'First differing element 0:'#10'0'#10 +
    '[1, 2]'#10#10'First list contains 37 additional elements.'#10'Firs' +
    't extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 4]]'#10'- [0,'#10'-' +
    '  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38]'),
  (Method: 'assertEqual'; Args:
    '80049569000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94285d9428' +
    '4b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[99 chars]' +
    ', 38] != [[1, 2], [3, 5]]'#10#10'First differing element 0:'#10'0'#10 +
    '[1, 2]'#10#10'First list contains 37 additional elements.'#10'Firs' +
    't extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 5]]'#10'- [0,'#10'-' +
    '  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38]'),
  (Method: 'assertEqual'; Args:
    '800495a9000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b004b' +
    '014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b11' +
    '4b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b' +
    '224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[82 chars]24, 25, 26, 27, 28, 29, 30, 31, 32, 3' +
    '3, 34, 35, 36, 37, 38] != [0, 1[82 chars]24, 25, 26, 27, 28, 29, 3' +
    '0, 31, 32, 33, 34, 35, 36, 37, 38, 39]'#10#10'Second list contains' +
    ' 1 additional elements.'#10'First extra element 39:'#10'39'#10#10' ' +
    ' [0,'#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10 +
    '   7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   ' +
    '13,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   ' +
    '19,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   ' +
    '25,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   ' +
    '31,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   ' +
    '37,'#10'-  38]'#10'?    ^'#10#10'+  38,'#10'?    ^'#10#10'+  39]'),
  (Method: 'assertNotEqual'; Args:
    '800495a9000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b004b' +
    '014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b11' +
    '4b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b' +
    '224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049557000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b2665680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '80049557000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b2665680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,' +
    ' 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 3' +
    '5, 36, 37, 38] == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 1' +
    '4, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30,' +
    ' 31, 32, 33, 34, 35, 36, 37, 38]'),
  (Method: 'assertEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b004b' +
    '014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b11' +
    '4b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b' +
    '224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[85 chars] 25, 26, 27, 28, 29, 30, 31, 32, 33, ' +
    '34, 35, 36, 37, 38] != [0, 1[85 chars] 25, 26, 27, 28, 29, 30, 31,' +
    ' 32, 33, 34, 35, 36, 37, 38, 39, 1]'#10#10'Second list contains 2 ' +
    'additional elements.'#10'First extra element 39:'#10'39'#10#10'  [' +
    '0,'#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10 +
    '   7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   ' +
    '13,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   ' +
    '19,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   ' +
    '25,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   ' +
    '31,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   ' +
    '37,'#10'-  38]'#10'?    ^'#10#10'+  38,'#10'?    ^'#10#10'+  39,'#10 +
    '+  1]'),
  (Method: 'assertNotEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b26655d94284b004b' +
    '014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b11' +
    '4b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b' +
    '224b234b244b254b264b274b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955a000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01654e86' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]9, 1] != None'),
  (Method: 'assertEqual'; Args:
    '8004955b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != []'#10#10'First list contains 41 additional elements.'#10 +
    'First extra element 0:'#10'0'#10#10'+ []'#10'- [0,'#10'-  1,'#10'-' +
    '  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10 +
    '-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-' +
    '  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-' +
    '  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-' +
    '  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-' +
    '  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-' +
    '  39,'#10'-  1]'),
  (Method: 'assertEqual'; Args:
    '8004955e000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '4b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != [1]'#10#10'First differing element 0:'#10'0'#10'1'#10#10 +
    'First list contains 40 additional elements.'#10'First extra elemen' +
    't 1:'#10'1'#10#10'+ [1]'#10'- [0,'#10'-  1,'#10'-  2,'#10'-  3,'#10 +
    '-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10'-  10,' +
    #10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-  16,'#10 +
    '-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-  22,'#10'-' +
    '  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-  28,'#10'-' +
    '  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-  34,'#10'-' +
    '  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39,'#10'-  1]'),
  (Method: 'assertNotEqual'; Args:
    '8004955e000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '4b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049563000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != [1, 2, 3]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 38 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 3]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39,'#10'-' +
    '  1]'),
  (Method: 'assertEqual'; Args:
    '80049563000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '284b014b024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != [1, 2, 4]'#10#10'First differing element 0:'#10'0'#10'1'#10 +
    #10'First list contains 38 additional elements.'#10'First extra ele' +
    'ment 3:'#10'3'#10#10'+ [1, 2, 4]'#10'- [0,'#10'-  1,'#10'-  2,'#10 +
    '-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10 +
    '-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-' +
    '  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-' +
    '  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-' +
    '  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-' +
    '  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'-  38,'#10'-  39,'#10'-' +
    '  1]'),
  (Method: 'assertEqual'; Args:
    '8004956d000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '285d94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != [[1, 2], [3, 4]]'#10#10'First differing element 0:'#10'0' +
    #10'[1, 2]'#10#10'First list contains 39 additional elements.'#10'F' +
    'irst extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 4]]'#10'- [0,'#10 +
    '-  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38,'#10'-  39,'#10'-  1]'),
  (Method: 'assertNotEqual'; Args:
    '8004956d000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '285d94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004956d000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '285d94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[106 chars' +
    ']9, 1] != [[1, 2], [3, 5]]'#10#10'First differing element 0:'#10'0' +
    #10'[1, 2]'#10#10'First list contains 39 additional elements.'#10'F' +
    'irst extra element 2:'#10'2'#10#10'+ [[1, 2], [3, 5]]'#10'- [0,'#10 +
    '-  1,'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10'-  6,'#10'-  7,'#10 +
    '-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  12,'#10'-  13,'#10'- ' +
    ' 14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  18,'#10'-  19,'#10'- ' +
    ' 20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  24,'#10'-  25,'#10'- ' +
    ' 26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  30,'#10'-  31,'#10'- ' +
    ' 32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  36,'#10'-  37,'#10'- ' +
    ' 38,'#10'-  39,'#10'-  1]'),
  (Method: 'assertNotEqual'; Args:
    '8004956d000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '285d94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495ad000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[85 chars] 25, 26, 27, 28, 29, 30, 31, 32, 33, ' +
    '34, 35, 36, 37, 38, 39, 1] != [0, 1[85 chars] 25, 26, 27, 28, 29, ' +
    '30, 31, 32, 33, 34, 35, 36, 37, 38, 39]'#10#10'First list contains' +
    ' 1 additional elements.'#10'First extra element 40:'#10'1'#10#10' ' +
    ' [0,'#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10 +
    '   7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   ' +
    '13,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   ' +
    '19,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   ' +
    '25,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   ' +
    '31,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   ' +
    '37,'#10'   38,'#10'-  39,'#10'?    ^'#10#10'+  39]'#10'?    ^'#10#10 +
    '-  1]'),
  (Method: 'assertEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [0, 1[85 chars] 25, 26, 27, 28, 29, 30, 31, 32, 33, ' +
    '34, 35, 36, 37, 38, 39, 1] != [0, 1[85 chars] 25, 26, 27, 28, 29, ' +
    '30, 31, 32, 33, 34, 35, 36, 37, 38]'#10#10'First list contains 2 a' +
    'dditional elements.'#10'First extra element 39:'#10'39'#10#10'  [0' +
    ','#10'   1,'#10'   2,'#10'   3,'#10'   4,'#10'   5,'#10'   6,'#10' ' +
    '  7,'#10'   8,'#10'   9,'#10'   10,'#10'   11,'#10'   12,'#10'   1' +
    '3,'#10'   14,'#10'   15,'#10'   16,'#10'   17,'#10'   18,'#10'   1' +
    '9,'#10'   20,'#10'   21,'#10'   22,'#10'   23,'#10'   24,'#10'   2' +
    '5,'#10'   26,'#10'   27,'#10'   28,'#10'   29,'#10'   30,'#10'   3' +
    '1,'#10'   32,'#10'   33,'#10'   34,'#10'   35,'#10'   36,'#10'   3' +
    '7,'#10'-  38,'#10'?    ^'#10#10'+  38]'#10'?    ^'#10#10'-  39,'#10 +
    '-  1]'),
  (Method: 'assertNotEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01655d94' +
    '284b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f' +
    '4b104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b' +
    '204b214b224b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004955b000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01656800' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cb000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01657d94' +
    '288c046b657930944b008c046b657931944b018c046b657932944b028c046b6579' +
    '33944b038c046b657934944b048c046b657935944b058c046b657936944b068c04' +
    '6b657937944b078c046b657938944b088c046b657939944b098c056b6579313094' +
    '4b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]9, 1] != {''ke' +
    'y0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11}'),
  (Method: 'assertNotEqual'; Args:
    '800495cb000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b01657d94' +
    '288c046b657930944b008c046b657931944b018c046b657932944b028c046b6579' +
    '33944b038c046b657934944b048c046b657935944b058c046b657936944b068c04' +
    '6b657937944b078c046b657938944b088c046b657939944b098c056b6579313094' +
    '4b0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495ce000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b274b0165288c' +
    '0161948c0162948c0163948c0164948c0165948c0166948c0167948c0168946801' +
    '680268036804680568066807680868016802680368046805680668076808680168' +
    '026803680468056806680768086801680268036804680568066807680868016802' +
    '680368046805680668078c017a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[107 chars]9, 1] != (''a''' +
    ', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 chars] ''z' +
    ''')'),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c016194' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'a'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ a' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c016294' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'b'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ b' +
    #10),
  (Method: 'assertNotEqual'; Args:
    '800495be000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c016294' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c009486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    ''''#10'- The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c056361' +
    '66c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'caf'#195#169''''#10'- The quick brown fox jumps over the lazy dog.' +
    ' The quick brown fox jumps over the lazy dog. The quick brown fox ' +
    'jumps over the lazy dog. The quick brown fox jumps over the lazy d' +
    'og. '#10'+ caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20945d94284b' +
    '014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != [1,' +
    ' 2, 3]'),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20947d948c01' +
    '61944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != {''' +
    'a'': 2}'),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948f94284b' +
    '014b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != {1,' +
    ' 2}'),
  (Method: 'assertEqual'; Args:
    '800495ce000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20945d94285d' +
    '94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != [[1' +
    ', 2], [3, 5]]'),
  (Method: 'assertNotEqual'; Args:
    '800495ce000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20945d94285d' +
    '94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cb000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c0e6f6e' +
    '650a74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\ntwo\nthree\n'''#10'- The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. The quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. '#10'+ one'#10'+ two'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c0c6f6e' +
    '650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\n2\nthree\n'''#10'- The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. The quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. '#10'+ one'#10'+ 2'#10'+ three'#10'+ '#10),
  (Method: 'assertNotEqual'; Args:
    '800495c9000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c0c6f6e' +
    '650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c076f6e' +
    '650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\ntwo'''#10'- The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. The quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. '#10 +
    '+ one'#10'+ two'#10),
  (Method: 'assertEqual'; Args:
    '800495bc000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e209468008694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb55468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [115 chars]r the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. '' != ''The [115 chars]r the lazy dog. The quick brown' +
    ' fox jumps over the lazy dog. x'''#10'- The quick brown fox jumps ' +
    'over the lazy dog. The quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. '#10'+ The quick brown fox jumps over the la' +
    'zy dog. The quick brown fox jumps over the lazy dog. The quick bro' +
    'wn fox jumps over the lazy dog. The quick brown fox jumps over the' +
    ' lazy dog. x'#10'?                                                ' +
    '                                                                  ' +
    '                                                                  ' +
    ' +'#10),
  (Method: 'assertNotEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb55468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049571010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb45468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2021686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [81 chars]dog. The quick brown fox jumps over the lazy d[45 ' +
    'chars]og. '' != ''The [81 chars]dog. !he quick brown fox jumps ove' +
    'r the lazy d[45 chars]og. '''#10'- The quick brown fox jumps over ' +
    'the lazy dog. The quick brown fox jumps over the lazy dog. The qui' +
    'ck brown fox jumps over the lazy dog. The quick brown fox jumps ov' +
    'er the lazy dog. '#10'?                                           ' +
    '                                                ^'#10'+ The quick ' +
    'brown fox jumps over the lazy dog. The quick brown fox jumps over ' +
    'the lazy dog. !he quick brown fox jumps over the lazy dog. The qui' +
    'ck brown fox jumps over the lazy dog. '#10'?                      ' +
    '                                                                  ' +
    '   ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049571010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb45468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2021686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb57854' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'xThe quick brown fox jumps over the lazy [136 chars]og. '''#10'- T' +
    'he quick brown fox jumps over the lazy dog. The quick brown fox ju' +
    'mps over the lazy dog. The quick brown fox jumps over the lazy dog' +
    '. The quick brown fox jumps over the lazy dog. '#10'+ xThe quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. The quic' +
    'k brown fox jumps over the lazy dog. '#10'? +'#10),
  (Method: 'assertEqual'; Args:
    '8004952c010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20947d94288c' +
    '046b657930944b008c046b657931944b018c046b657932944b028c046b65793394' +
    '4b038c046b657934944b048c046b657935944b058c046b657936944b068c046b65' +
    '7937944b008c046b657938944b088c046b657939944b098c056b65793130944b0a' +
    '8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != {''' +
    'key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11}'),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0161' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'a'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. x'#10'+ ' +
    'a'#10),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0162' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'b'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. x'#10'+ ' +
    'b'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    ''''#10'- The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. x'#10),
  (Method: 'assertNotEqual'; Args:
    '800495be000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0563' +
    '6166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'caf'#195#169''''#10'- The quick brown fox jumps over the lazy dog.' +
    ' The quick brown fox jumps over the lazy dog. The quick brown fox ' +
    'jumps over the lazy dog. The quick brown fox jumps over the lazy d' +
    'og. x'#10'+ caf'#195#169#10),
  (Method: 'assertNotEqual'; Args:
    '800495c3000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0563' +
    '6166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cf000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078945d9428' +
    '5d94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [137 chars]g. x'' != [[1' +
    ', 2], [3, 4]]'),
  (Method: 'assertNotEqual'; Args:
    '800495cf000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078945d9428' +
    '5d94284b014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495cc000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0e6f' +
    '6e650a74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'one\ntwo\nthree\n'''#10'- The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. The quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. x'#10'+ one'#10'+ two'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495ca000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0c6f' +
    '6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'one\n2\nthree\n'''#10'- The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. The quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. x'#10'+ one'#10'+ 2'#10'+ three'#10'+ '#10),
  (Method: 'assertNotEqual'; Args:
    '800495ca000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c0c6f' +
    '6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c5000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c076f' +
    '6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'one\ntwo'''#10'- The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. The quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. x' +
    #10'+ one'#10'+ two'#10),
  (Method: 'assertNotEqual'; Args:
    '800495c5000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948c076f' +
    '6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004950f010000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078945d9428' +
    '4b004b014b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b' +
    '104b114b124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b20' +
    '4b214b224b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [137 chars]g. x'' != [0,' +
    ' 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39]'),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [115 chars]r the lazy dog. The quick brown fox jumps over th' +
    'e lazy dog. x'' != ''The [115 chars]r the lazy dog. The quick brow' +
    'n fox jumps over the lazy dog. '''#10'- The quick brown fox jumps ' +
    'over the lazy dog. The quick brown fox jumps over the lazy dog. Th' +
    'e quick brown fox jumps over the lazy dog. The quick brown fox jum' +
    'ps over the lazy dog. x'#10'?                                     ' +
    '                                                                  ' +
    '                                                                  ' +
    '            -'#10'+ The quick brown fox jumps over the lazy dog. T' +
    'he quick brown fox jumps over the lazy dog. The quick brown fox ju' +
    'mps over the lazy dog. The quick brown fox jumps over the lazy dog' +
    '. '#10),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e207894680086' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotEqual'; Args:
    '800495bd000000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e207894680086' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy dog. The quick brown fox' +
    ' jumps over the lazy dog. The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. x'' == ''The qui' +
    'ck brown fox jumps over the lazy dog. The quick brown fox jumps ov' +
    'er the lazy dog. The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. x'''),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2021686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [81 chars]dog. The quick brown fox jumps over the lazy d[46 ' +
    'chars]g. x'' != ''The [81 chars]dog. !he quick brown fox jumps ove' +
    'r the lazy d[45 chars]og. '''#10'Diff is 646 characters long. Set ' +
    'self.maxDiff to None to see it.'),
  (Method: 'assertNotEqual'; Args:
    '80049572010000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2021686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049573010000000000008cb554686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2078948cb578' +
    '54686520717569636b2062726f776e20666f78206a756d7073206f766572207468' +
    '65206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a' +
    '756d7073206f76657220746865206c617a7920646f672e2054686520717569636b' +
    '2062726f776e20666f78206a756d7073206f76657220746865206c617a7920646f' +
    '672e2054686520717569636b2062726f776e20666f78206a756d7073206f766572' +
    '20746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[136 chars]g. x'' != ''' +
    'xThe quick brown fox jumps over the lazy [136 chars]og. '''#10'- T' +
    'he quick brown fox jumps over the lazy dog. The quick brown fox ju' +
    'mps over the lazy dog. The quick brown fox jumps over the lazy dog' +
    '. The quick brown fox jumps over the lazy dog. x'#10'?            ' +
    '                                                                  ' +
    '                                                                  ' +
    '                                     -'#10'+ xThe quick brown fox ' +
    'jumps over the lazy dog. The quick brown fox jumps over the lazy d' +
    'og. The quick brown fox jumps over the lazy dog. The quick brown f' +
    'ox jumps over the lazy dog. '#10'? +'#10),
  (Method: 'assertEqual'; Args:
    '800495bb000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20944e86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != Non' +
    'e'),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e2094473ff000' +
    '000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != 1.0'),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c016194' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'a'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. !he quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ a' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c016294' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'b'''#10'- The quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. !he quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ b' +
    #10),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c009486' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    ''''#10'- The quick brown fox jumps over the lazy dog. The quick br' +
    'own fox jumps over the lazy dog. !he quick brown fox jumps over th' +
    'e lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c056361' +
    '66c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'caf'#195#169''''#10'- The quick brown fox jumps over the lazy dog.' +
    ' The quick brown fox jumps over the lazy dog. !he quick brown fox ' +
    'jumps over the lazy dog. The quick brown fox jumps over the lazy d' +
    'og. '#10'+ caf'#195#169#10),
  (Method: 'assertEqual'; Args:
    '800495c2000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20944b014b02' +
    '4b03879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != (1,' +
    ' 2, 3)'),
  (Method: 'assertEqual'; Args:
    '800495d0000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20947d94288c' +
    '0161944b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != {''' +
    'a'': 1, ''b'': [1, 2]}'),
  (Method: 'assertEqual'; Args:
    '800495ce000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20945d94285d' +
    '94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy [136 chars]og. '' != [[1' +
    ', 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '800495cb000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c0e6f6e' +
    '650a74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\ntwo\nthree\n'''#10'- The quick brown fox jumps over the lazy ' +
    'dog. The quick brown fox jumps over the lazy dog. !he quick brown ' +
    'fox jumps over the lazy dog. The quick brown fox jumps over the la' +
    'zy dog. '#10'+ one'#10'+ two'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c0c6f6e' +
    '650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\n2\nthree\n'''#10'- The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. !he quick brown fo' +
    'x jumps over the lazy dog. The quick brown fox jumps over the lazy' +
    ' dog. '#10'+ one'#10'+ 2'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c076f6e' +
    '650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'one\ntwo'''#10'- The quick brown fox jumps over the lazy dog. The ' +
    'quick brown fox jumps over the lazy dog. !he quick brown fox jumps' +
    ' over the lazy dog. The quick brown fox jumps over the lazy dog. '#10 +
    '+ one'#10'+ two'#10),
  (Method: 'assertNotEqual'; Args:
    '800495c4000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948c076f6e' +
    '650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049571010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb45468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [81 chars]dog. !he quick brown fox jumps over the lazy d[45 ' +
    'chars]og. '' != ''The [81 chars]dog. The quick brown fox jumps ove' +
    'r the lazy d[45 chars]og. '''#10'- The quick brown fox jumps over ' +
    'the lazy dog. The quick brown fox jumps over the lazy dog. !he qui' +
    'ck brown fox jumps over the lazy dog. The quick brown fox jumps ov' +
    'er the lazy dog. '#10'?                                           ' +
    '                                                ^'#10'+ The quick ' +
    'brown fox jumps over the lazy dog. The quick brown fox jumps over ' +
    'the lazy dog. The quick brown fox jumps over the lazy dog. The qui' +
    'ck brown fox jumps over the lazy dog. '#10'?                      ' +
    '                                                                  ' +
    '   ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049571010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb45468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb55468' +
    '6520717569636b2062726f776e20666f78206a756d7073206f7665722074686520' +
    '6c617a7920646f672e2054686520717569636b2062726f776e20666f78206a756d' +
    '7073206f76657220746865206c617a7920646f672e2054686520717569636b2062' +
    '726f776e20666f78206a756d7073206f76657220746865206c617a7920646f672e' +
    '2054686520717569636b2062726f776e20666f78206a756d7073206f7665722074' +
    '6865206c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The [81 chars]dog. !he quick brown fox jumps over the lazy d[45 ' +
    'chars]og. '' != ''The [81 chars]dog. The quick brown fox jumps ove' +
    'r the lazy d[46 chars]g. x'''#10'Diff is 646 characters long. Set ' +
    'self.maxDiff to None to see it.'),
  (Method: 'assertEqual'; Args:
    '800495bc000000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e209468008694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb57854' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''The quick brown fox jumps over the lazy d[135 chars]og. '' != ''' +
    'xThe quick brown fox jumps over the lazy [136 chars]og. '''#10'- T' +
    'he quick brown fox jumps over the lazy dog. The quick brown fox ju' +
    'mps over the lazy dog. !he quick brown fox jumps over the lazy dog' +
    '. The quick brown fox jumps over the lazy dog. '#10'?             ' +
    '                                                                  ' +
    '            ^'#10'+ xThe quick brown fox jumps over the lazy dog. ' +
    'The quick brown fox jumps over the lazy dog. The quick brown fox j' +
    'umps over the lazy dog. The quick brown fox jumps over the lazy do' +
    'g. '#10'? +                                                       ' +
    '                                   ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049572010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2021686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb57854' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bc000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2094888694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy[137 chars]og. '' != Tru' +
    'e'),
  (Method: 'assertNotEqual'; Args:
    '800495bc000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2094888694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0161' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'a'''#10'- xThe quick brown fox jumps over the lazy dog. The quick ' +
    'brown fox jumps over the lazy dog. The quick brown fox jumps over ' +
    'the lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ ' +
    'a'#10),
  (Method: 'assertEqual'; Args:
    '800495bf000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0162' +
    '9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'b'''#10'- xThe quick brown fox jumps over the lazy dog. The quick ' +
    'brown fox jumps over the lazy dog. The quick brown fox jumps over ' +
    'the lazy dog. The quick brown fox jumps over the lazy dog. '#10'+ ' +
    'b'#10),
  (Method: 'assertEqual'; Args:
    '800495be000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0094' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    ''''#10'- xThe quick brown fox jumps over the lazy dog. The quick b' +
    'rown fox jumps over the lazy dog. The quick brown fox jumps over t' +
    'he lazy dog. The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '800495c3000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0563' +
    '6166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'caf'#195#169''''#10'- xThe quick brown fox jumps over the lazy dog' +
    '. The quick brown fox jumps over the lazy dog. The quick brown fox' +
    ' jumps over the lazy dog. The quick brown fox jumps over the lazy ' +
    'dog. '#10'+ caf'#195#169#10),
  (Method: 'assertNotEqual'; Args:
    '800495c3000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0563' +
    '6166c3a99486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c4000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20947d948c' +
    '0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy[137 chars]og. '' != {''' +
    'a'': 2}'),
  (Method: 'assertNotEqual'; Args:
    '800495c4000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20947d948c' +
    '0161944b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c1000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948f9428' +
    '4b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy[137 chars]og. '' != {1}'),
  (Method: 'assertEqual'; Args:
    '800495cc000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0e6f' +
    '6e650a74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'one\ntwo\nthree\n'''#10'- xThe quick brown fox jumps over the lazy' +
    ' dog. The quick brown fox jumps over the lazy dog. The quick brown' +
    ' fox jumps over the lazy dog. The quick brown fox jumps over the l' +
    'azy dog. '#10'+ one'#10'+ two'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495ca000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c0c6f' +
    '6e650a320a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'one\n2\nthree\n'''#10'- xThe quick brown fox jumps over the lazy d' +
    'og. The quick brown fox jumps over the lazy dog. The quick brown f' +
    'ox jumps over the lazy dog. The quick brown fox jumps over the laz' +
    'y dog. '#10'+ one'#10'+ 2'#10'+ three'#10'+ '#10),
  (Method: 'assertEqual'; Args:
    '800495c5000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948c076f' +
    '6e650a74776f9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'one\ntwo'''#10'- xThe quick brown fox jumps over the lazy dog. The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    #10'+ one'#10'+ two'#10),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'The quick brown fox jumps over the lazy d[135 chars]og. '''#10'- x' +
    'The quick brown fox jumps over the lazy dog. The quick brown fox j' +
    'umps over the lazy dog. The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. '#10'? -'#10'+ The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    'The quick brown fox jumps over the lazy dog. '#10),
  (Method: 'assertEqual'; Args:
    '80049573010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948cb554' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2054686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e20789486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'The quick brown fox jumps over the lazy d[136 chars]g. x'''#10'- x' +
    'The quick brown fox jumps over the lazy dog. The quick brown fox j' +
    'umps over the lazy dog. The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. '#10'? -'#10'+ The' +
    ' quick brown fox jumps over the lazy dog. The quick brown fox jump' +
    's over the lazy dog. The quick brown fox jumps over the lazy dog. ' +
    'The quick brown fox jumps over the lazy dog. x'#10'?              ' +
    '                                                                  ' +
    '                                                                  ' +
    '                                   +'#10),
  (Method: 'assertEqual'; Args:
    '80049572010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2021686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy [136 chars]og. '' != ''' +
    'The quick brown fox jumps over the lazy d[135 chars]og. '''#10'- x' +
    'The quick brown fox jumps over the lazy dog. The quick brown fox j' +
    'umps over the lazy dog. The quick brown fox jumps over the lazy do' +
    'g. The quick brown fox jumps over the lazy dog. '#10'? -          ' +
    '                                                                  ' +
    '              ^'#10'+ The quick brown fox jumps over the lazy dog.' +
    ' The quick brown fox jumps over the lazy dog. !he quick brown fox ' +
    'jumps over the lazy dog. The quick brown fox jumps over the lazy d' +
    'og. '#10'?                                                        ' +
    '                                   ^'#10),
  (Method: 'assertNotEqual'; Args:
    '80049572010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20948cb454' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e2054686520717569636b2062726f776e20666f78206a75' +
    '6d7073206f76657220746865206c617a7920646f672e2021686520717569636b20' +
    '62726f776e20666f78206a756d7073206f76657220746865206c617a7920646f67' +
    '2e2054686520717569636b2062726f776e20666f78206a756d7073206f76657220' +
    '746865206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495bd000000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e2094680086' +
    '942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004952d010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20947d9428' +
    '8c046b657930944b008c046b657931944b018c046b657932944b028c046b657933' +
    '944b038c046b657934944b048c046b657935944b058c046b657936944b068c046b' +
    '657937944b078c046b657938944b088c046b657939944b098c056b65793130944b' +
    '0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''xThe quick brown fox jumps over the lazy[137 chars]og. '' != {''' +
    'key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11}'),
  (Method: 'assertNotEqual'; Args:
    '8004952d010000000000008cb57854686520717569636b2062726f776e20666f78' +
    '206a756d7073206f76657220746865206c617a7920646f672e2054686520717569' +
    '636b2062726f776e20666f78206a756d7073206f76657220746865206c617a7920' +
    '646f672e2054686520717569636b2062726f776e20666f78206a756d7073206f76' +
    '657220746865206c617a7920646f672e2054686520717569636b2062726f776e20' +
    '666f78206a756d7073206f76657220746865206c617a7920646f672e20947d9428' +
    '8c046b657930944b008c046b657931944b018c046b657932944b028c046b657933' +
    '944b038c046b657934944b048c046b657935944b058c046b657936944b068c046b' +
    '657937944b078c046b657938944b088c046b657939944b098c056b65793130944b' +
    '0a8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049576000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b758986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= False'),
  (Method: 'assertNotEqual'; Args:
    '80049576000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b758986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049579000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b758c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= ''b'''),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': [89 chars]: 11} ' +
    '!= {}'#10'+ {}'#10'- {''key0'': 0,'#10'-  ''key1'': 1,'#10'-  ''ke' +
    'y10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': 2,'#10'-  ''key3' +
    ''': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10'-  ''key6'': 6,' +
    #10'-  ''key7'': 7,'#10'-  ''key8'': 8,'#10'-  ''key9'': 9}'),
  (Method: 'assertNotEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 1}'#10'+ {''a'': 1}'#10'- {''key0'': 0,'#10'-  ''key1''' +
    ': 1,'#10'-  ''key10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': ' +
    '2,'#10'-  ''key3'': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10 +
    '-  ''key6'': 6,'#10'-  ''key7'': 7,'#10'-  ''key8'': 8,'#10'-  ''k' +
    'ey9'': 9}'),
  (Method: 'assertNotEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 2}'#10'+ {''a'': 2}'#10'- {''key0'': 0,'#10'-  ''key1''' +
    ': 1,'#10'-  ''key10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': ' +
    '2,'#10'-  ''key3'': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10 +
    '-  ''key6'': 6,'#10'-  ''key7'': 7,'#10'-  ''key8'': 8,'#10'-  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004958b000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c016194' +
    '4b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 1, ''b'': [1, 2]}'#10'+ {''a'': 1, ''b'': [1, 2]}'#10'-' +
    ' {''key0'': 0,'#10'-  ''key1'': 1,'#10'-  ''key10'': 10,'#10'-  ''' +
    'key11'': 11,'#10'-  ''key2'': 2,'#10'-  ''key3'': 3,'#10'-  ''key4' +
    ''': 4,'#10'-  ''key5'': 5,'#10'-  ''key6'': 6,'#10'-  ''key7'': 7,' +
    #10'-  ''key8'': 8,'#10'-  ''key9'': 9}'),
  (Method: 'assertNotEqual'; Args:
    '8004958b000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c016194' +
    '4b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049582000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b758a0b0000004a48' +
    '01141695450886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= 10000000000000000000000000'),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39]'),
  (Method: 'assertEqual'; Args:
    '800495c7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38]'),
  (Method: 'assertNotEqual'; Args:
    '800495c7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b75680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495e7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c046b65' +
    '7930944b008c046b657931944b018c046b657932944b028c046b657933944b038c' +
    '046b657934944b048c046b657935944b058c046b657936944b068c046b65793794' +
    '4b008c046b657938944b088c046b657939944b098c056b65793130944b0a8c056b' +
    '65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key[68 chars]: 6, ''key7'': 7, ''key8'': 8, ''key9'': 9, ''key1' +
    '0'': 10, ''key11'': 11} != {''key[68 chars]: 6, ''key7'': 0, ''key' +
    '8'': 8, ''key9'': 9, ''key10'': 10, ''key11'': 11}'#10'  {''key0''' +
    ': 0,'#10'   ''key1'': 1,'#10'   ''key10'': 10,'#10'   ''key11'': 1' +
    '1,'#10'   ''key2'': 2,'#10'   ''key3'': 3,'#10'   ''key4'': 4,'#10 +
    '   ''key5'': 5,'#10'   ''key6'': 6,'#10'-  ''key7'': 7,'#10'?     ' +
    '     ^'#10#10'+  ''key7'': 0,'#10'?          ^'#10#10'   ''key8'':' +
    ' 8,'#10'   ''key9'': 9}'),
  (Method: 'assertNotEqual'; Args:
    '800495e7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c046b65' +
    '7930944b008c046b657931944b018c046b657932944b028c046b657933944b038c' +
    '046b657934944b048c046b657935944b058c046b657936944b068c046b65793794' +
    '4b008c046b657938944b088c046b657939944b098c056b65793130944b0a8c056b' +
    '65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495e8000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b078c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b75288c0161948c01' +
    '62948c0163948c0164948c0165948c0166948c0167948c016894680d680e680f68' +
    '106811681268136814680d680e680f68106811681268136814680d680e680f6810' +
    '6811681268136814680d680e680f68106811681268136814680d680e680f681068' +
    '11681268136814749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 ch' +
    'ars] ''h'')'),
  (Method: 'assertEqual'; Args:
    '80049576000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b758886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= True'),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b754b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= 0'),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': [89 chars]: 11} ' +
    '!= {}'#10'+ {}'#10'- {''key0'': 0,'#10'-  ''key1'': 1,'#10'-  ''ke' +
    'y10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': 2,'#10'-  ''key3' +
    ''': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10'-  ''key6'': 6,' +
    #10'-  ''key7'': 0,'#10'-  ''key8'': 8,'#10'-  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 1}'#10'+ {''a'': 1}'#10'- {''key0'': 0,'#10'-  ''key1''' +
    ': 1,'#10'-  ''key10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': ' +
    '2,'#10'-  ''key3'': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10 +
    '-  ''key6'': 6,'#10'-  ''key7'': 0,'#10'-  ''key8'': 8,'#10'-  ''k' +
    'ey9'': 9}'),
  (Method: 'assertNotEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004957e000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d948c0161944b' +
    '027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 2}'#10'+ {''a'': 2}'#10'- {''key0'': 0,'#10'-  ''key1''' +
    ': 1,'#10'-  ''key10'': 10,'#10'-  ''key11'': 11,'#10'-  ''key2'': ' +
    '2,'#10'-  ''key3'': 3,'#10'-  ''key4'': 4,'#10'-  ''key5'': 5,'#10 +
    '-  ''key6'': 6,'#10'-  ''key7'': 0,'#10'-  ''key8'': 8,'#10'-  ''k' +
    'ey9'': 9}'),
  (Method: 'assertEqual'; Args:
    '8004958b000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c016194' +
    '4b018c0162945d94284b014b02657586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'': 3[88 chars]: 11}' +
    ' != {''a'': 1, ''b'': [1, 2]}'#10'+ {''a'': 1, ''b'': [1, 2]}'#10'-' +
    ' {''key0'': 0,'#10'-  ''key1'': 1,'#10'-  ''key10'': 10,'#10'-  ''' +
    'key11'': 11,'#10'-  ''key2'': 2,'#10'-  ''key3'': 3,'#10'-  ''key4' +
    ''': 4,'#10'-  ''key5'': 5,'#10'-  ''key6'': 6,'#10'-  ''key7'': 0,' +
    #10'-  ''key8'': 8,'#10'-  ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '80049589000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94285d94284b' +
    '014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [[1, 2], [3, 4]]'),
  (Method: 'assertNotEqual'; Args:
    '80049589000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94285d94284b' +
    '014b02655d94284b034b04656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049589000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94285d94284b' +
    '014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [[1, 2], [3, 5]]'),
  (Method: 'assertNotEqual'; Args:
    '80049589000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94285d94284b' +
    '014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c9000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[104 chars], 39]'),
  (Method: 'assertNotEqual'; Args:
    '800495c9000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b264b276586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495c7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b755d94284b004b01' +
    '4b024b034b044b054b064b074b084b094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b' +
    '124b134b144b154b164b174b184b194b1a4b1b4b1c4b1d4b1e4b1f4b204b214b22' +
    '4b234b244b254b266586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12[100 chars], 38]'),
  (Method: 'assertEqual'; Args:
    '800495e7000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b757d94288c046b65' +
    '7930944b008c046b657931944b018c046b657932944b028c046b657933944b038c' +
    '046b657934944b048c046b657935944b058c046b657936944b068c046b65793794' +
    '4b078c046b657938944b088c046b657939944b098c056b65793130944b0a8c056b' +
    '65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key[68 chars]: 6, ''key7'': 0, ''key8'': 8, ''key9'': 9, ''key1' +
    '0'': 10, ''key11'': 11} != {''key[68 chars]: 6, ''key7'': 7, ''key' +
    '8'': 8, ''key9'': 9, ''key10'': 10, ''key11'': 11}'#10'  {''key0''' +
    ': 0,'#10'   ''key1'': 1,'#10'   ''key10'': 10,'#10'   ''key11'': 1' +
    '1,'#10'   ''key2'': 2,'#10'   ''key3'': 3,'#10'   ''key4'': 4,'#10 +
    '   ''key5'': 5,'#10'   ''key6'': 6,'#10'-  ''key7'': 0,'#10'?     ' +
    '     ^'#10#10'+  ''key7'': 7,'#10'?          ^'#10#10'   ''key8'':' +
    ' 8,'#10'   ''key9'': 9}'),
  (Method: 'assertEqual'; Args:
    '80049577000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b75680086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495ea000000000000007d94288c046b657930944b008c046b657931944b018c' +
    '046b657932944b028c046b657933944b038c046b657934944b048c046b65793594' +
    '4b058c046b657936944b068c046b657937944b008c046b657938944b088c046b65' +
    '7939944b098c056b65793130944b0a8c056b65793131944b0b75288c0161948c01' +
    '62948c0163948c0164948c0165948c0166948c0167948c016894680d680e680f68' +
    '106811681268136814680d680e680f68106811681268136814680d680e680f6810' +
    '6811681268136814680d680e680f68106811681268136814680d680e680f681068' +
    '11681268138c017a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '{''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 chars]: 11} !' +
    '= (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 ch' +
    'ars] ''z'')'),
  (Method: 'assertEqual'; Args:
    '8004957800000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774944b0086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != 0'),
  (Method: 'assertEqual'; Args:
    '8004958000000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774945d94284b014b' +
    '024b046586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != [1, 2, 4]'),
  (Method: 'assertEqual'; Args:
    '8004957c00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774944b014b028694' +
    '86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''' +
    'h'', ''[193 chars] ''h'') != (1, 2)'#10#10'First differing element' +
    ' 0:'#10'''a'''#10'1'#10#10'First tuple contains 46 additional elem' +
    'ents.'#10'First extra element 2:'#10'''c'''#10#10'+ (1, 2)'#10'- (' +
    '''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10 +
    '-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10 +
    '-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10 +
    '-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10 +
    '-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10 +
    '-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10 +
    '-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10 +
    '-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'')'),
  (Method: 'assertEqual'; Args:
    '8004957e00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774944b014b024b03' +
    '879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''' +
    'h'', ''[193 chars] ''h'') != (1, 2, 3)'#10#10'First differing elem' +
    'ent 0:'#10'''a'''#10'1'#10#10'First tuple contains 45 additional e' +
    'lements.'#10'First extra element 3:'#10'''d'''#10#10'+ (1, 2, 3)'#10 +
    '- (''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10 +
    '-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10 +
    '-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10 +
    '-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10 +
    '-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10 +
    '-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10 +
    '-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10 +
    '-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'')'),
  (Method: 'assertEqual'; Args:
    '8004957800000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774947d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != {}'),
  (Method: 'assertEqual'; Args:
    '8004957f00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774947d948c016194' +
    '4b027386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != {''a'': 2}'),
  (Method: 'assertEqual'; Args:
    '8004958700000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774948c0e6f6e650a' +
    '74776f0a74687265650a9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != ''one\ntwo\nthree\n'''),
  (Method: 'assertEqual'; Args:
    '8004952d01000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '0368046805680668076800680168026803680468056806680774948cb454686520' +
    '717569636b2062726f776e20666f78206a756d7073206f76657220746865206c61' +
    '7a7920646f672e2054686520717569636b2062726f776e20666f78206a756d7073' +
    '206f76657220746865206c617a7920646f672e2021686520717569636b2062726f' +
    '776e20666f78206a756d7073206f76657220746865206c617a7920646f672e2054' +
    '686520717569636b2062726f776e20666f78206a756d7073206f76657220746865' +
    '206c617a7920646f672e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''h'') != ''The quick brown fox jumps over the lazy [136 chars]' +
    'og. '''),
  (Method: 'assertEqual'; Args:
    '8004957800000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '036804680568066807680068016802680368046805680668077494680886942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495db00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '036804680568066807680068016802680368046805680668077494286800680168' +
    '026803680468056806680768006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a94749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'',[172 chars]d'', ''e'', ''f'', ''g'', ''h'', ' +
    '''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'') != (''a'',' +
    '[172 chars]d'', ''e'', ''f'', ''g'', ''h'', ''a'', ''b'', ''c'', ''' +
    'd'', ''e'', ''f'', ''g'', ''z'')'#10#10'First differing element 47' +
    ':'#10'''h'''#10'''z'''#10#10'  (''a'','#10'   ''b'','#10'   ''c'',' +
    #10'   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10'   ''h''' +
    ','#10'   ''a'','#10'   ''b'','#10'   ''c'','#10'   ''d'','#10'   ''' +
    'e'','#10'   ''f'','#10'   ''g'','#10'   ''h'','#10'   ''a'','#10' ' +
    '  ''b'','#10'   ''c'','#10'   ''d'','#10'   ''e'','#10'   ''f'','#10 +
    '   ''g'','#10'   ''h'','#10'   ''a'','#10'   ''b'','#10'   ''c'','#10 +
    '   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10'   ''h'','#10 +
    '   ''a'','#10'   ''b'','#10'   ''c'','#10'   ''d'','#10'   ''e'','#10 +
    '   ''f'','#10'   ''g'','#10'   ''h'','#10'   ''a'','#10'   ''b'','#10 +
    '   ''c'','#10'   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10 +
    '-  ''h'')'#10'?   ^'#10#10'+  ''z'')'#10'?   ^'#10),
  (Method: 'assertEqual'; Args:
    '8004957900000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474948986942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''z'') != False'),
  (Method: 'assertEqual'; Args:
    '8004957d00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474944afdffff' +
    'ff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''z'') != -3'),
  (Method: 'assertNotEqual'; Args:
    '8004957d00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474944afdffff' +
    'ff86942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004958100000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a94749447400400' +
    '000000000086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''z'') != 2.5'),
  (Method: 'assertEqual'; Args:
    '8004957e00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474944b014b02' +
    '869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''' +
    'h'', ''[193 chars] ''z'') != (1, 2)'#10#10'First differing element' +
    ' 0:'#10'''a'''#10'1'#10#10'First tuple contains 46 additional elem' +
    'ents.'#10'First extra element 2:'#10'''c'''#10#10'+ (1, 2)'#10'- (' +
    '''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10 +
    '-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10 +
    '-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10 +
    '-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10 +
    '-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10 +
    '-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10 +
    '-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10 +
    '-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''z'')'),
  (Method: 'assertNotEqual'; Args:
    '8004957e00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474944b014b02' +
    '869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '8004958000000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474944b014b02' +
    '4b03879486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''' +
    'h'', ''[193 chars] ''z'') != (1, 2, 3)'#10#10'First differing elem' +
    'ent 0:'#10'''a'''#10'1'#10#10'First tuple contains 45 additional e' +
    'lements.'#10'First extra element 3:'#10'''d'''#10#10'+ (1, 2, 3)'#10 +
    '- (''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10 +
    '-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10 +
    '-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10 +
    '-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10'-  ''a'','#10 +
    '-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10'-  ''f'','#10 +
    '-  ''g'','#10'-  ''h'','#10'-  ''a'','#10'-  ''b'','#10'-  ''c'','#10 +
    '-  ''d'','#10'-  ''e'','#10'-  ''f'','#10'-  ''g'','#10'-  ''h'','#10 +
    '-  ''a'','#10'-  ''b'','#10'-  ''c'','#10'-  ''d'','#10'-  ''e'','#10 +
    '-  ''f'','#10'-  ''g'','#10'-  ''z'')'),
  (Method: 'assertEqual'; Args:
    '8004958c00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474945d94285d' +
    '94284b014b02655d94284b034b05656586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''z'') != [[1, 2], [3, 5]]'),
  (Method: 'assertEqual'; Args:
    '800495ea00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474947d94288c' +
    '046b657930944b008c046b657931944b018c046b657932944b028c046b65793394' +
    '4b038c046b657934944b048c046b657935944b058c046b657936944b068c046b65' +
    '7937944b008c046b657938944b088c046b657939944b098c056b65793130944b0a' +
    '8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''h'', [194 char' +
    's] ''z'') != {''key0'': 0, ''key1'': 1, ''key2'': 2, ''key3'':[90 ' +
    'chars]: 11}'),
  (Method: 'assertNotEqual'; Args:
    '800495ea00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a9474947d94288c' +
    '046b657930944b008c046b657931944b018c046b657932944b028c046b65793394' +
    '4b038c046b657934944b048c046b657935944b058c046b657936944b068c046b65' +
    '7937944b008c046b657938944b088c046b657939944b098c056b65793130944b0a' +
    '8c056b65793131944b0b7586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '800495db00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a94749428680068' +
    '016802680368046805680668076800680168026803680468056806680768006801' +
    '680268036804680568066807680068016802680368046805680668076800680168' +
    '026803680468056806680768006801680268036804680568066807749486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Tuples differ: (''a'',[172 chars]d'', ''e'', ''f'', ''g'', ''h'', ' +
    '''a'', ''b'', ''c'', ''d'', ''e'', ''f'', ''g'', ''z'') != (''a'',' +
    '[172 chars]d'', ''e'', ''f'', ''g'', ''h'', ''a'', ''b'', ''c'', ''' +
    'd'', ''e'', ''f'', ''g'', ''h'')'#10#10'First differing element 47' +
    ':'#10'''z'''#10'''h'''#10#10'  (''a'','#10'   ''b'','#10'   ''c'',' +
    #10'   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10'   ''h''' +
    ','#10'   ''a'','#10'   ''b'','#10'   ''c'','#10'   ''d'','#10'   ''' +
    'e'','#10'   ''f'','#10'   ''g'','#10'   ''h'','#10'   ''a'','#10' ' +
    '  ''b'','#10'   ''c'','#10'   ''d'','#10'   ''e'','#10'   ''f'','#10 +
    '   ''g'','#10'   ''h'','#10'   ''a'','#10'   ''b'','#10'   ''c'','#10 +
    '   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10'   ''h'','#10 +
    '   ''a'','#10'   ''b'','#10'   ''c'','#10'   ''d'','#10'   ''e'','#10 +
    '   ''f'','#10'   ''g'','#10'   ''h'','#10'   ''a'','#10'   ''b'','#10 +
    '   ''c'','#10'   ''d'','#10'   ''e'','#10'   ''f'','#10'   ''g'','#10 +
    '-  ''z'')'#10'?   ^'#10#10'+  ''h'')'#10'?   ^'#10),
  (Method: 'assertEqual'; Args:
    '8004957a00000000000000288c0161948c0162948c0163948c0164948c0165948c' +
    '0166948c0167948c01689468006801680268036804680568066807680068016802' +
    '680368046805680668076800680168026803680468056806680768006801680268' +
    '03680468056806680768006801680268036804680568068c017a94749468098694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: 'sum'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 != 2 : sum'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: 'sum'; HasMsg: True; LongMessage: False; MaxDiff: 640;
    Expected:
    'sum'),
  (Method: 'assertEqual'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: ''; HasMsg: False; LongMessage: False; MaxDiff: 640;
    Expected:
    '1 != 2'),
  (Method: 'assertEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '274b264b254b244b234b224b214b204b1f4b1e4b1d4b1c4b1b4b1a4b194b184b17' +
    '4b164b154b144b134b124b114b104b0f4b0e4b0d4b0c4b0b4b0a4b094b084b074b' +
    '064b054b044b034b024b014b006586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: -1;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [39, 38, 37, 36, 35, 34, 33, 32, 31, 30, 2[103 chars]1, ' +
    '0]'#10#10'First differing element 0:'#10'0'#10'39'#10#10'- [0,'#10 +
    '+ [39,'#10'+  38,'#10'+  37,'#10'+  36,'#10'+  35,'#10'+  34,'#10'+' +
    '  33,'#10'+  32,'#10'+  31,'#10'+  30,'#10'+  29,'#10'+  28,'#10'+' +
    '  27,'#10'+  26,'#10'+  25,'#10'+  24,'#10'+  23,'#10'+  22,'#10'+' +
    '  21,'#10'+  20,'#10'+  19,'#10'+  18,'#10'+  17,'#10'+  16,'#10'+' +
    '  15,'#10'+  14,'#10'+  13,'#10'+  12,'#10'+  11,'#10'+  10,'#10'+' +
    '  9,'#10'+  8,'#10'+  7,'#10'+  6,'#10'+  5,'#10'+  4,'#10'+  3,'#10 +
    '+  2,'#10'   1,'#10'+  0]'#10'-  2,'#10'-  3,'#10'-  4,'#10'-  5,'#10 +
    '-  6,'#10'-  7,'#10'-  8,'#10'-  9,'#10'-  10,'#10'-  11,'#10'-  1' +
    '2,'#10'-  13,'#10'-  14,'#10'-  15,'#10'-  16,'#10'-  17,'#10'-  1' +
    '8,'#10'-  19,'#10'-  20,'#10'-  21,'#10'-  22,'#10'-  23,'#10'-  2' +
    '4,'#10'-  25,'#10'-  26,'#10'-  27,'#10'-  28,'#10'-  29,'#10'-  3' +
    '0,'#10'-  31,'#10'-  32,'#10'-  33,'#10'-  34,'#10'-  35,'#10'-  3' +
    '6,'#10'-  37,'#10'-  38,'#10'-  39]'),
  (Method: 'assertEqual'; Args:
    '800495ab000000000000005d94284b004b014b024b034b044b054b064b074b084b' +
    '094b0a4b0b4b0c4b0d4b0e4b0f4b104b114b124b134b144b154b164b174b184b19' +
    '4b1a4b1b4b1c4b1d4b1e4b1f4b204b214b224b234b244b254b264b27655d94284b' +
    '274b264b254b244b234b224b214b204b1f4b1e4b1d4b1c4b1b4b1a4b194b184b17' +
    '4b164b154b144b134b124b114b104b0f4b0e4b0d4b0c4b0b4b0a4b094b084b074b' +
    '064b054b044b034b024b014b006586942e';
    Msg: 'reversed'; HasMsg: True; LongMessage: True; MaxDiff: 40;
    Expected:
    'Lists differ: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,[103 chars' +
    '], 39] != [39, 38, 37, 36, 35, 34, 33, 32, 31, 30, 2[103 chars]1, ' +
    '0]'#10#10'First differing element 0:'#10'0'#10'39'#10#10'Diff is 5' +
    '34 characters long. Set self.maxDiff to None to see it. : reversed'),
  (Method: 'assertEqual'; Args:
    '80049513000000000000005d94284b014b02655d94284b014b036586942e';
    Msg: 'lists'; HasMsg: True; LongMessage: True; MaxDiff: 5;
    Expected:
    'Lists differ: [1, 2] != [1, 3]'#10#10'First differing element 1:'#10 +
    '2'#10'3'#10#10'Diff is 36 characters long. Set self.maxDiff to Non' +
    'e to see it. : lists'),
  (Method: 'assertEqual'; Args:
    '80049571010000000000008cb454686520717569636b2062726f776e20666f7820' +
    '6a756d7073206f76657220746865206c617a7920646f672e205468652071756963' +
    '6b2062726f776e20666f78206a756d7073206f76657220746865206c617a792064' +
    '6f672e2054686520717569636b2062726f776e20666f78206a756d7073206f7665' +
    '7220746865206c617a7920646f672e2054686520717569636b2062726f776e2066' +
    '6f78206a756d7073206f76657220746865206c617a7920646f672e20948cb45448' +
    '4520515549434b2042524f574e20464f58204a554d5053204f5645522054484520' +
    '4c415a5920444f472e2054484520515549434b2042524f574e20464f58204a554d' +
    '5053204f56455220544845204c415a5920444f472e2054484520515549434b2042' +
    '524f574e20464f58204a554d5053204f56455220544845204c415a5920444f472e' +
    '2054484520515549434b2042524f574e20464f58204a554d5053204f5645522054' +
    '4845204c415a5920444f472e209486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 100;
    Expected:
    '''The quick brown fox jumps over the lazy do[134 chars]og. '' != ''' +
    'THE QUICK BROWN FOX JUMPS OVER THE LAZY DO[134 chars]OG. '''#10'Di' +
    'ff is 367 characters long. Set self.maxDiff to None to see it.'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.00000001 within 7 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.00000001 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.00000001 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff0000002af31dc4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.00000001 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 != 1.0000001 within 7 places (1.0000000005838672e-07 differenc' +
    'e)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0000001 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0000001 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff000001ad7f29b4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0000001 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5e-08 within 7 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5e-08 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5e-08 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f29abcaf484b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5e-08 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 != 5.0000001e-08 within 7 places (5.0000001e-08 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5.0000001e-08 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5.0000001e-08 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000470000000000000000473e6ad7f2a3be87184b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0.0 == 5.0000001e-08 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '3.14159 != 3.14 within 7 places (0.0015899999999997583 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '3.14159 == 3.14 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '3.14159 == 3.14 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '800495170000000000000047400921f9f01b866e4740091eb851eb851f4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '3.14159 == 3.14 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0 within 7 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0 within 2 places'),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000473ff0000000000000473ff00000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.0 == 1.0 within 1 places'),
  (Method: 'assertAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != 3.0 within 7 places (0.5 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 == 3.0 within 0 places'),
  (Method: 'assertAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != 3.0 within 2 places (0.5 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2.5 != 3.0 within 1 places (0.5 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '80049517000000000000004740040000000000004740080000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'inf != 1.0 within 7 places (inf difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'inf != 1.0 within 0 places (inf difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'inf != 1.0 within 2 places (inf difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'inf != 1.0 within 1 places (inf difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477ff0000000000000473ff00000000000004b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1e+300 != 2e+300 within 7 places (1e+300 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b078794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1e+300 != 2e+300 within 0 places (1e+300 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b008794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1e+300 != 2e+300 within 2 places (1e+300 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b028794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1e+300 != 2e+300 within 1 places (1e+300 difference)'),
  (Method: 'assertNotAlmostEqual'; Args:
    '8004951700000000000000477e37e43c8800759c477e47e43c8800759c4b018794' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertSequenceEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertListEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Second sequence is not a list: (1, 2)'),
  (Method: 'assertTupleEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: [1, 2]'),
  (Method: 'assertSequenceEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b03869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Sequences differ: [1, 2] != (1, 3)'#10#10'First differing element ' +
    '1:'#10'2'#10'3'#10#10'- [1, 2]'#10'+ (1, 3)'),
  (Method: 'assertListEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b03869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Second sequence is not a list: (1, 3)'),
  (Method: 'assertTupleEqual'; Args:
    '80049511000000000000005d94284b014b02654b014b03869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: [1, 2]'),
  (Method: 'assertSequenceEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Sequences differ: [1] != [1, 2, 3]'#10#10'Second sequence contains' +
    ' 2 additional elements.'#10'First extra element 1:'#10'2'#10#10'- ' +
    '[1]'#10'+ [1, 2, 3]'),
  (Method: 'assertListEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1] != [1, 2, 3]'#10#10'Second list contains 2 addit' +
    'ional elements.'#10'First extra element 1:'#10'2'#10#10'- [1]'#10'+' +
    ' [1, 2, 3]'),
  (Method: 'assertTupleEqual'; Args:
    '80049512000000000000005d944b01615d94284b014b024b036586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: [1]'),
  (Method: 'assertSequenceEqual'; Args:
    '80049512000000000000005d94284b014b024b03655d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Sequences differ: [1, 2, 3] != [1]'#10#10'First sequence contains ' +
    '2 additional elements.'#10'First extra element 1:'#10'2'#10#10'- [' +
    '1, 2, 3]'#10'+ [1]'),
  (Method: 'assertListEqual'; Args:
    '80049512000000000000005d94284b014b024b03655d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [1, 2, 3] != [1]'#10#10'First list contains 2 additi' +
    'onal elements.'#10'First extra element 1:'#10'2'#10#10'- [1, 2, 3]' +
    #10'+ [1]'),
  (Method: 'assertTupleEqual'; Args:
    '80049512000000000000005d94284b014b024b03655d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: [1, 2, 3]'),
  (Method: 'assertSequenceEqual'; Args:
    '8004950c000000000000005d945d948c0161946186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Sequences differ: [] != [''a'']'#10#10'Second sequence contains 1 ' +
    'additional elements.'#10'First extra element 0:'#10'''a'''#10#10'-' +
    ' []'#10'+ [''a'']'),
  (Method: 'assertListEqual'; Args:
    '8004950c000000000000005d945d948c0161946186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Lists differ: [] != [''a'']'#10#10'Second list contains 1 addition' +
    'al elements.'#10'First extra element 0:'#10'''a'''#10#10'- []'#10'+' +
    ' [''a'']'),
  (Method: 'assertTupleEqual'; Args:
    '8004950c000000000000005d945d948c0161946186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: []'),
  (Method: 'assertSequenceEqual'; Args:
    '8004950a000000000000004b035d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence has no length.    Non-sequence?'#10'- 3'#10'+ [1]'),
  (Method: 'assertListEqual'; Args:
    '8004950a000000000000004b035d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a list: 3'),
  (Method: 'assertTupleEqual'; Args:
    '8004950a000000000000004b035d944b016186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'First sequence is not a tuple: 3'),
  (Method: 'assertDictEqual'; Args:
    '80049507000000000000004b017d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 is not an instance of <class ''dict''> : First argument is not a' +
    ' dictionary'),
  (Method: 'assertDictEqual'; Args:
    '8004950a000000000000007d945d944b026186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[2] is not an instance of <class ''dict''> : Second argument is no' +
    't a dictionary'),
  (Method: 'assertSetEqual'; Args:
    '8004950e000000000000008f94284b01905d944b026186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'second argument does not support set difference: ''list'' object h' +
    'as no attribute ''difference'''),
  (Method: 'assertSetEqual'; Args:
    '8004950e000000000000005d944b01618f94284b029086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'first argument does not support set difference: ''list'' object ha' +
    's no attribute ''difference'''),
  (Method: 'assertSetEqual'; Args:
    '80049517000000000000008f94284b014b024b03908f94284b024b034b04908694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Items in the first set but not the second:'#10'1'#10'Items in the ' +
    'second set but not the first:'#10'4'),
  (Method: 'assertCountEqual'; Args:
    '80049517000000000000005d94284b004b014b01655d94284b014b004b01658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertCountEqual'; Args:
    '80049517000000000000005d94284b014b004b01655d94284b004b014b01658694' +
    '2e';
    Msg: 'again'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertCountEqual'; Args:
    '80049515000000000000005d94284b004b004b01655d94284b004b016586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Element counts were not equal:'#10'First has 2, Second has 1:  0'),
  (Method: 'assertCountEqual'; Args:
    '80049515000000000000005d94284b004b01655d94284b004b004b016586942e';
    Msg: 'again'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    'Element counts were not equal:'#10'First has 1, Second has 2:  0 :' +
    ' again'),
  (Method: 'assertCountEqual'; Args:
    '8004951f000000000000005d94285d944b01615d944b0261655d94285d944b0261' +
    '5d944b03616586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Element counts were not equal:'#10'First has 1, Second has 0:  [1]' +
    #10'First has 0, Second has 1:  [3]'),
  (Method: 'assertCountEqual'; Args:
    '8004951f000000000000005d94285d944b02615d944b0361655d94285d944b0161' +
    '5d944b02616586942e';
    Msg: 'again'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    'Element counts were not equal:'#10'First has 1, Second has 0:  [3]' +
    #10'First has 0, Second has 1:  [1] : again'),
  (Method: 'assertCountEqual'; Args:
    '80049517000000000000005d94288c0161948c016294655d942868026801658694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertCountEqual'; Args:
    '80049517000000000000005d94288c0162948c016194655d942868026801658694' +
    '2e';
    Msg: 'again'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIn'; Args:
    '8004950d000000000000004b015d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotIn'; Args:
    '8004950d000000000000004b015d94284b014b026586942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 unexpectedly found in [1, 2] : note'),
  (Method: 'assertIn'; Args:
    '8004950d000000000000004b035d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '3 not found in [1, 2]'),
  (Method: 'assertNotIn'; Args:
    '8004950d000000000000004b035d94284b014b026586942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIn'; Args:
    '8004950d000000000000008c0161948c036361629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotIn'; Args:
    '8004950d000000000000008c0161948c036361629486942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' unexpectedly found in ''cab'' : note'),
  (Method: 'assertIn'; Args:
    '8004950d000000000000008c017a948c036361629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''z'' not found in ''cab'''),
  (Method: 'assertNotIn'; Args:
    '8004950d000000000000008c017a948c036361629486942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIn'; Args:
    '8004950e000000000000008c016b947d9468004b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotIn'; Args:
    '8004950e000000000000008c016b947d9468004b017386942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    '''k'' unexpectedly found in {''k'': 1} : note'),
  (Method: 'assertIn'; Args:
    '80049510000000000000008c0171947d948c016b944b017386942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''q'' not found in {''k'': 1}'),
  (Method: 'assertNotIn'; Args:
    '80049510000000000000008c0171947d948c016b944b017386942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIn'; Args:
    '8004950b000000000000004b024b014b02869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotIn'; Args:
    '8004950b000000000000004b024b014b02869486942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    '2 unexpectedly found in (1, 2) : note'),
  (Method: 'assertIn'; Args:
    '8004950b000000000000004b058f94284b019086942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '5 not found in {1}'),
  (Method: 'assertNotIn'; Args:
    '8004950b000000000000004b058f94284b019086942e';
    Msg: 'note'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLess'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLessEqual'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreater'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 not greater than 2'),
  (Method: 'assertGreaterEqual'; Args:
    '80049507000000000000004b014b0286942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 not greater than or equal to 2'),
  (Method: 'assertLess'; Args:
    '80049507000000000000004b024b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2 not less than 1'),
  (Method: 'assertLessEqual'; Args:
    '80049507000000000000004b024b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '2 not less than or equal to 1'),
  (Method: 'assertGreater'; Args:
    '80049507000000000000004b024b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreaterEqual'; Args:
    '80049507000000000000004b024b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLess'; Args:
    '80049507000000000000004b014b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 not less than 1'),
  (Method: 'assertLessEqual'; Args:
    '80049507000000000000004b014b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreater'; Args:
    '80049507000000000000004b014b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1 not greater than 1'),
  (Method: 'assertGreaterEqual'; Args:
    '80049507000000000000004b014b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLess'; Args:
    '8004950e00000000000000473ff80000000000004b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.5 not less than 1'),
  (Method: 'assertLessEqual'; Args:
    '8004950e00000000000000473ff80000000000004b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '1.5 not less than or equal to 1'),
  (Method: 'assertGreater'; Args:
    '8004950e00000000000000473ff80000000000004b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreaterEqual'; Args:
    '8004950e00000000000000473ff80000000000004b0186942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLess'; Args:
    '8004950b000000000000008c0161948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLessEqual'; Args:
    '8004950b000000000000008c0161948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreater'; Args:
    '8004950b000000000000008c0161948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' not greater than ''b'''),
  (Method: 'assertGreaterEqual'; Args:
    '8004950b000000000000008c0161948c01629486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''a'' not greater than or equal to ''b'''),
  (Method: 'assertLess'; Args:
    '8004950b000000000000008c0162948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' not less than ''a'''),
  (Method: 'assertLessEqual'; Args:
    '8004950b000000000000008c0162948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''b'' not less than or equal to ''a'''),
  (Method: 'assertGreater'; Args:
    '8004950b000000000000008c0162948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreaterEqual'; Args:
    '8004950b000000000000008c0162948c01619486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLess'; Args:
    '80049510000000000000005d944b01615d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertLessEqual'; Args:
    '80049510000000000000005d944b01615d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreater'; Args:
    '80049510000000000000005d944b01615d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] not greater than [1, 2]'),
  (Method: 'assertGreaterEqual'; Args:
    '80049510000000000000005d944b01615d94284b014b026586942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[1] not greater than or equal to [1, 2]'),
  (Method: 'assertLess'; Args:
    '8004950d000000000000004b0285944b014b05869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(2,) not less than (1, 5)'),
  (Method: 'assertLessEqual'; Args:
    '8004950d000000000000004b0285944b014b05869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '(2,) not less than or equal to (1, 5)'),
  (Method: 'assertGreater'; Args:
    '8004950d000000000000004b0285944b014b05869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertGreaterEqual'; Args:
    '8004950d000000000000004b0285944b014b05869486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIsNone'; Args:
    '80049504000000000000004e85942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIsNotNone'; Args:
    '80049504000000000000004e85942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'unexpectedly None'),
  (Method: 'assertIsNone'; Args:
    '80049505000000000000004b0085942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '0 is not None'),
  (Method: 'assertIsNotNone'; Args:
    '80049505000000000000004b0085942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIsNone'; Args:
    '80049507000000000000008c01789485942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '''x'' is not None'),
  (Method: 'assertIsNotNone'; Args:
    '80049507000000000000008c01789485942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertIsNone'; Args:
    '80049507000000000000005d944e6185942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    '[None] is not None'),
  (Method: 'assertIsNotNone'; Args:
    '80049507000000000000005d944e6185942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertRegex'; Args:
    '80049517000000000000008c0b68656c6c6f20776f726c64948c03776f72948694' +
    '2e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotRegex'; Args:
    '80049517000000000000008c0b68656c6c6f20776f726c64948c03776f72948694' +
    '2e';
    Msg: 'pattern'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    'Regex matched: ''wor'' matches ''wor'' in ''hello world'' : patter' +
    'n'),
  (Method: 'assertRegex'; Args:
    '80049512000000000000008c0568656c6c6f948c045e782b249486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    'Regex didn''t match: ''^x+$'' not found in ''hello'''),
  (Method: 'assertNotRegex'; Args:
    '80049512000000000000008c0568656c6c6f948c045e782b249486942e';
    Msg: 'pattern'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertRegex'; Args:
    '80049512000000000000008c0469742773948c055b612d7a5d9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotRegex'; Args:
    '80049512000000000000008c0469742773948c055b612d7a5d9486942e';
    Msg: 'pattern'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    'Regex matched: ''i'' matches ''[a-z]'' in "it''s" : pattern'),
  (Method: 'assertRegex'; Args:
    '80049512000000000000008c06616263313233948c035c642b9486942e';
    Msg: ''; HasMsg: False; LongMessage: True; MaxDiff: 640;
    Expected:
    ''),
  (Method: 'assertNotRegex'; Args:
    '80049512000000000000008c06616263313233948c035c642b9486942e';
    Msg: 'pattern'; HasMsg: True; LongMessage: True; MaxDiff: 640;
    Expected:
    'Regex matched: ''123'' matches ''\\d+'' in ''abc123'' : pattern'));

  cReports: array[0..7] of TReportCase = (
  (Text:
    'ExF.ssFFEu.FEEs..'#10'============================================' +
    '=========================='#10'ERROR: test_error (test_UnitTest.TP' +
    'lain.test_error)'#10'---------------------------------------------' +
    '-------------------------'#10'ValueError: bad value'#10#10'=======' +
    '==============================================================='#10 +
    'ERROR: test_subtests (test_UnitTest.TPlain.test_subtests) (b=2, a=' +
    '''y'')'#10'-------------------------------------------------------' +
    '---------------'#10'KeyError: ''k'''#10#10'=======================' +
    '==============================================='#10'ERROR: test_x ' +
    '(test_UnitTest.TBadSetUp.test_x)'#10'-----------------------------' +
    '-----------------------------------------'#10'RuntimeError: setUp ' +
    'fails'#10#10'=====================================================' +
    '================='#10'ERROR: setUpClass (test_UnitTest.TBadClass)'#10 +
    '------------------------------------------------------------------' +
    '----'#10'RuntimeError: class fails'#10#10'========================' +
    '=============================================='#10'FAIL: test_fail' +
    ' (test_UnitTest.TPlain.test_fail)'#10'----------------------------' +
    '------------------------------------------'#10'AssertionError: 1 !' +
    '= 2'#10#10'=======================================================' +
    '==============='#10'FAIL: test_subtests (test_UnitTest.TPlain.test' +
    '_subtests) (i=1)'#10'---------------------------------------------' +
    '-------------------------'#10'AssertionError: 1 != 0'#10#10'======' +
    '================================================================'#10 +
    'FAIL: test_subtests (test_UnitTest.TPlain.test_subtests) (i=3)'#10 +
    '------------------------------------------------------------------' +
    '----'#10'AssertionError: 1 != 0'#10#10'===========================' +
    '==========================================='#10'FAIL: test_b (test' +
    '_UnitTest.TFixtures.test_b)'#10'----------------------------------' +
    '------------------------------------'#10'AssertionError: no'#10#10 +
    '==================================================================' +
    '===='#10'UNEXPECTED SUCCESS: test_unexpected (test_UnitTest.TPlain' +
    '.test_unexpected)'#10'--------------------------------------------' +
    '--------------------------'#10'Ran 14 tests in 0.000s'#10#10'FAILE' +
    'D (failures=4, errors=4, skipped=3, expected failures=1, unexpecte' +
    'd successes=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=14 errors=4 failures=4>';
    Log:
    'setUpModule|setUpClass|setUp test_a|a|tearDown|cleanup 2|cleanup 1' +
    '|setUp test_b|b|tearDown|cleanup 2|cleanup 1|tearDownClass|classCl' +
    'eanup|tearDownModule'),
  (Text:
    'test_error (test_UnitTest.TPlain.test_error) ... ERROR'#10'test_ex' +
    'pected (test_UnitTest.TPlain.test_expected) ... expected failure'#10 +
    'test_fail (test_UnitTest.TPlain.test_fail) ... FAIL'#10'test_pass ' +
    '(test_UnitTest.TPlain.test_pass)'#10'First line. ... ok'#10'test_s' +
    'kip_inside (test_UnitTest.TPlain.test_skip_inside) ... skipped ''h' +
    'alfway'''#10'test_skipped (test_UnitTest.TPlain.test_skipped) ... ' +
    'skipped ''not now'''#10'test_subtests (test_UnitTest.TPlain.test_s' +
    'ubtests) ... '#10'  test_subtests (test_UnitTest.TPlain.test_subte' +
    'sts) (i=1) ... FAIL'#10'  test_subtests (test_UnitTest.TPlain.test' +
    '_subtests) (i=3) ... FAIL'#10'  test_subtests (test_UnitTest.TPlai' +
    'n.test_subtests) (b=2, a=''y'') ... ERROR'#10'test_unexpected (tes' +
    't_UnitTest.TPlain.test_unexpected) ... unexpected success'#10'test' +
    '_a (test_UnitTest.TFixtures.test_a) ... ok'#10'test_b (test_UnitTe' +
    'st.TFixtures.test_b) ... FAIL'#10'test_x (test_UnitTest.TBadSetUp.' +
    'test_x) ... ERROR'#10'setUpClass (test_UnitTest.TBadClass) ... ERR' +
    'OR'#10'test_x (test_UnitTest.TSkipClass.test_x) ... skipped ''whol' +
    'e class'''#10'test_1 (test_UnitTest.TGood.test_1) ... ok'#10'test_' +
    '2 (test_UnitTest.TGood.test_2) ... ok'#10#10'=====================' +
    '================================================='#10'ERROR: test_' +
    'error (test_UnitTest.TPlain.test_error)'#10'----------------------' +
    '------------------------------------------------'#10'ValueError: b' +
    'ad value'#10#10'==================================================' +
    '===================='#10'ERROR: test_subtests (test_UnitTest.TPlai' +
    'n.test_subtests) (b=2, a=''y'')'#10'------------------------------' +
    '----------------------------------------'#10'KeyError: ''k'''#10#10 +
    '==================================================================' +
    '===='#10'ERROR: test_x (test_UnitTest.TBadSetUp.test_x)'#10'------' +
    '----------------------------------------------------------------'#10 +
    'RuntimeError: setUp fails'#10#10'=================================' +
    '====================================='#10'ERROR: setUpClass (test_' +
    'UnitTest.TBadClass)'#10'------------------------------------------' +
    '----------------------------'#10'RuntimeError: class fails'#10#10'=' +
    '==================================================================' +
    '==='#10'FAIL: test_fail (test_UnitTest.TPlain.test_fail)'#10'-----' +
    '-----------------------------------------------------------------'#10 +
    'AssertionError: 1 != 2'#10#10'====================================' +
    '=================================='#10'FAIL: test_subtests (test_U' +
    'nitTest.TPlain.test_subtests) (i=1)'#10'--------------------------' +
    '--------------------------------------------'#10'AssertionError: 1' +
    ' != 0'#10#10'=====================================================' +
    '================='#10'FAIL: test_subtests (test_UnitTest.TPlain.te' +
    'st_subtests) (i=3)'#10'-------------------------------------------' +
    '---------------------------'#10'AssertionError: 1 != 0'#10#10'====' +
    '==================================================================' +
    #10'FAIL: test_b (test_UnitTest.TFixtures.test_b)'#10'-------------' +
    '---------------------------------------------------------'#10'Asse' +
    'rtionError: no'#10#10'============================================' +
    '=========================='#10'UNEXPECTED SUCCESS: test_unexpected' +
    ' (test_UnitTest.TPlain.test_unexpected)'#10'----------------------' +
    '------------------------------------------------'#10'Ran 14 tests ' +
    'in 0.000s'#10#10'FAILED (failures=4, errors=4, skipped=3, expected' +
    ' failures=1, unexpected successes=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=14 errors=4 failures=4>';
    Log:
    'setUpModule|setUpClass|setUp test_a|a|tearDown|cleanup 2|cleanup 1' +
    '|setUp test_b|b|tearDown|cleanup 2|cleanup 1|tearDownClass|classCl' +
    'eanup|tearDownModule'),
  (Text:
    '==================================================================' +
    '===='#10'ERROR: test_error (test_UnitTest.TPlain.test_error)'#10'-' +
    '------------------------------------------------------------------' +
    '---'#10'ValueError: bad value'#10#10'=============================' +
    '========================================='#10'ERROR: test_subtests' +
    ' (test_UnitTest.TPlain.test_subtests) (b=2, a=''y'')'#10'---------' +
    '-------------------------------------------------------------'#10'K' +
    'eyError: ''k'''#10#10'============================================' +
    '=========================='#10'ERROR: test_x (test_UnitTest.TBadSe' +
    'tUp.test_x)'#10'--------------------------------------------------' +
    '--------------------'#10'RuntimeError: setUp fails'#10#10'========' +
    '=============================================================='#10 +
    'ERROR: setUpClass (test_UnitTest.TBadClass)'#10'------------------' +
    '----------------------------------------------------'#10'RuntimeEr' +
    'ror: class fails'#10#10'==========================================' +
    '============================'#10'FAIL: test_fail (test_UnitTest.TP' +
    'lain.test_fail)'#10'----------------------------------------------' +
    '------------------------'#10'AssertionError: 1 != 2'#10#10'=======' +
    '==============================================================='#10 +
    'FAIL: test_subtests (test_UnitTest.TPlain.test_subtests) (i=1)'#10 +
    '------------------------------------------------------------------' +
    '----'#10'AssertionError: 1 != 0'#10#10'===========================' +
    '==========================================='#10'FAIL: test_subtest' +
    's (test_UnitTest.TPlain.test_subtests) (i=3)'#10'-----------------' +
    '-----------------------------------------------------'#10'Assertio' +
    'nError: 1 != 0'#10#10'============================================' +
    '=========================='#10'FAIL: test_b (test_UnitTest.TFixtur' +
    'es.test_b)'#10'---------------------------------------------------' +
    '-------------------'#10'AssertionError: no'#10#10'================' +
    '======================================================'#10'UNEXPEC' +
    'TED SUCCESS: test_unexpected (test_UnitTest.TPlain.test_unexpected' +
    ')'#10'------------------------------------------------------------' +
    '----------'#10'Ran 14 tests in 0.000s'#10#10'FAILED (failures=4, e' +
    'rrors=4, skipped=3, expected failures=1, unexpected successes=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=14 errors=4 failures=4>';
    Log:
    'setUpModule|setUpClass|setUp test_a|a|tearDown|cleanup 2|cleanup 1' +
    '|setUp test_b|b|tearDown|cleanup 2|cleanup 1|tearDownClass|classCl' +
    'eanup|tearDownModule'),
  (Text:
    'test_error (test_UnitTest.TPlain.test_error) ... ERROR'#10#10'====' +
    '==================================================================' +
    #10'ERROR: test_error (test_UnitTest.TPlain.test_error)'#10'-------' +
    '---------------------------------------------------------------'#10 +
    'ValueError: bad value'#10#10'-------------------------------------' +
    '---------------------------------'#10'Ran 1 test in 0.000s'#10#10'F' +
    'AILED (errors=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=1 errors=1 failures=0>';
    Log:
    'setUpModule|tearDownModule'),
  (Text:
    '..'#10'-----------------------------------------------------------' +
    '-----------'#10'Ran 2 tests in 0.000s'#10#10'OK'#10;
    Repr: '<unittest.runner.TextTestResult run=2 errors=0 failures=0>';
    Log:
    'setUpModule|tearDownModule'),
  (Text:
    's'#10'------------------------------------------------------------' +
    '----------'#10'Ran 1 test in 0.000s'#10#10'OK (skipped=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=1 errors=0 failures=0>';
    Log:
    'setUpModule|tearDownModule'),
  (Text:
    #10'---------------------------------------------------------------' +
    '-------'#10'Ran 0 tests in 0.000s'#10#10'NO TESTS RAN'#10;
    Repr: '<unittest.runner.TextTestResult run=0 errors=0 failures=0>';
    Log:
    ''),
  (Text:
    'E'#10'============================================================' +
    '=========='#10'ERROR: test_error (test_UnitTest.TPlain.test_error)' +
    #10'---------------------------------------------------------------' +
    '-------'#10'ValueError: bad value'#10#10'-------------------------' +
    '---------------------------------------------'#10'Ran 1 test in 0.' +
    '000s'#10#10'FAILED (errors=1)'#10;
    Repr: '<unittest.runner.TextTestResult run=1 errors=1 failures=0>';
    Log:
    'setUpModule|tearDownModule'));
