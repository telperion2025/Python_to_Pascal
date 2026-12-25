{ Written by src/observables_goldens.py with reactivex 6.1.2. }
const
  RX_GOLDENS: array[0..94] of record
    Name, Want: string;
  end = (
    (Name: 'array'; Want:
    '0 1'#10'0 2'#10'0 3'#10'0 end'),
    (Name: 'range'; Want:
    '0 0'#10'0 1'#10'0 2'#10'0 end'),
    (Name: 'range2'; Want:
    '0 5'#10'0 3'#10'0 1'#10'0 end'),
    (Name: 'just'; Want:
    '0 ''x'''#10'0 end'),
    (Name: 'empty'; Want:
    '0 end'),
    (Name: 'throw'; Want:
    '0 error oh'),
    (Name: 'timer'; Want:
    '2.5 0'#10'2.5 end'),
    (Name: 'interval'; Want:
    '2 0'#10'4 1'#10'6 2'#10'6 end'),
    (Name: 'line'; Want:
    '1 1'#10'2 2'#10'3 3'#10'6 4'#10'7 end'),
    (Name: 'failing'; Want:
    '1 1'#10'2 2'#10'3 error broken'),
    (Name: 'map'; Want:
    '1 10'#10'2 20'#10'3 30'#10'6 40'#10'7 end'),
    (Name: 'map error'; Want:
    '1 10'#10'2 20'#10'3 error three'),
    (Name: 'filter'; Want:
    '1 1'#10'3 3'#10'7 end'),
    (Name: 'scan'; Want:
    '1 1'#10'2 3'#10'3 6'#10'6 10'#10'7 end'),
    (Name: 'scan seed'; Want:
    '1 101'#10'2 103'#10'3 106'#10'6 110'#10'7 end'),
    (Name: 'pairwise'; Want:
    '2 (1, 2)'#10'3 (2, 3)'#10'6 (3, 4)'#10'7 end'),
    (Name: 'buffer 3'; Want:
    '0 [0, 1, 2]'#10'0 [3, 4, 5]'#10'0 [6]'#10'0 end'),
    (Name: 'buffer 3 1'; Want:
    '0 [1, 2, 3]'#10'0 [2, 3, 4]'#10'0 [3, 4]'#10'0 [4]'#10'0 end'),
    (Name: 'buffer 2 3'; Want:
    '0 [0, 1]'#10'0 [3, 4]'#10'0 [6, 7]'#10'0 end'),
    (Name: 'buffer time'; Want:
    '2.25 [1, 2]'#10'4.5 [3]'#10'6.75 [4]'#10'7 []'#10'7 end'),
    (Name: 'take 2'; Want:
    '1 1'#10'2 2'#10'2 end'),
    (Name: 'take 0'; Want:
    '0 end'),
    (Name: 'take last'; Want:
    '7 3'#10'7 4'#10'7 end'),
    (Name: 'take while'; Want:
    '1 1'#10'2 2'#10'3 end'),
    (Name: 'take while inclusive'; Want:
    '1 1'#10'2 2'#10'3 3'#10'3 end'),
    (Name: 'take until'; Want:
    '1 1'#10'2 2'#10'2.5 end'),
    (Name: 'skip 2'; Want:
    '3 3'#10'6 4'#10'7 end'),
    (Name: 'skip while'; Want:
    '0 3'#10'0 1'#10'0 end'),
    (Name: 'distinct'; Want:
    '0 1'#10'0 2'#10'0 3'#10'0 end'),
    (Name: 'distinct key'; Want:
    '0 0'#10'0 1'#10'0 2'#10'0 end'),
    (Name: 'until changed'; Want:
    '0 1'#10'0 2'#10'0 1'#10'0 end'),
    (Name: 'first'; Want:
    '1 1'#10'1 end'),
    (Name: 'first odd'; Want:
    '0 3'#10'0 end'),
    (Name: 'first none'; Want:
    '0 error Sequence contains no elements'),
    (Name: 'first default'; Want:
    '0 9'#10'0 end'),
    (Name: 'last'; Want:
    '7 4'#10'7 end'),
    (Name: 'last odd'; Want:
    '7 3'#10'7 end'),
    (Name: 'last none'; Want:
    '0 error Sequence contains no elements'),
    (Name: 'default'; Want:
    '0 5'#10'0 end'),
    (Name: 'reduce'; Want:
    '7 10'#10'7 end'),
    (Name: 'reduce seed'; Want:
    '0 7'#10'0 end'),
    (Name: 'reduce none'; Want:
    '0 error Sequence contains no elements'),
    (Name: 'count'; Want:
    '7 4'#10'7 end'),
    (Name: 'count odd'; Want:
    '7 2'#10'7 end'),
    (Name: 'count none'; Want:
    '0 0'#10'0 end'),
    (Name: 'sum'; Want:
    '7 10'#10'7 end'),
    (Name: 'sum none'; Want:
    '0 0'#10'0 end'),
    (Name: 'sum floats'; Want:
    '0 3.5'#10'0 end'),
    (Name: 'average'; Want:
    '7 2.5'#10'7 end'),
    (Name: 'average none'; Want:
    '0 error Sequence contains no elements'),
    (Name: 'min'; Want:
    '0 1'#10'0 end'),
    (Name: 'max'; Want:
    '0 4'#10'0 end'),
    (Name: 'min none'; Want:
    '0 error Sequence contains no elements'),
    (Name: 'to list'; Want:
    '7 [1, 2, 3, 4]'#10'7 end'),
    (Name: 'to list none'; Want:
    '0 []'#10'0 end'),
    (Name: 'all'; Want:
    '3 False'#10'3 end'),
    (Name: 'all odd'; Want:
    '0 True'#10'0 end'),
    (Name: 'some'; Want:
    '1 True'#10'1 end'),
    (Name: 'some none'; Want:
    '0 False'#10'0 end'),
    (Name: 'contains'; Want:
    '2 True'#10'2 end'),
    (Name: 'contains not'; Want:
    '7 False'#10'7 end'),
    (Name: 'flat map'; Want:
    '2 10'#10'3 20'#10'3 11'#10'4 30'#10'4 21'#10'4 12'#10'5 31'#10'5 2' +
    '2'#10'6 32'#10'7 40'#10'8 41'#10'9 42'#10'9 end'),
    (Name: 'flat map range'; Want:
    '0 0'#10'0 1'#10'0 1'#10'0 2'#10'0 2'#10'0 3'#10'0 end'),
    (Name: 'concat map'; Want:
    '2 10'#10'3 11'#10'4 12'#10'5 20'#10'6 21'#10'7 22'#10'8 30'#10'9 3' +
    '1'#10'10 32'#10'11 40'#10'12 41'#10'13 42'#10'13 end'),
    (Name: 'switch map'; Want:
    '4 30'#10'5 31'#10'7 40'#10'8 41'#10'9 42'#10'9 end'),
    (Name: 'group count'; Want:
    '0 (''ann'', 3)'#10'0 (''bob'', 2)'#10'0 (''eve'', 1)'#10'0 end'),
    (Name: 'group list'; Want:
    '0 [0, 30, 60]'#10'0 [10, 40]'#10'0 [20, 50]'#10'0 end'),
    (Name: 'group through'; Want:
    '1 1'#10'2 2'#10'3 4'#10'6 6'#10'7 end'),
    (Name: 'group error'; Want:
    '3 error broken'),
    (Name: 'merge'; Want:
    '0.5 10'#10'1 1'#10'2 2'#10'2 20'#10'2.5 30'#10'3 3'#10'6 4'#10'9 4' +
    '0'#10'10 end'),
    (Name: 'merge arrays'; Want:
    '0 1'#10'0 2'#10'0 3'#10'0 4'#10'0 end'),
    (Name: 'merge ranges'; Want:
    '0 0'#10'0 10'#10'0 1'#10'0 11'#10'0 2'#10'0 12'#10'0 end'),
    (Name: 'merge error'; Want:
    '1 1'#10'1 1'#10'2 2'#10'2 2'#10'3 3'#10'3 error broken'),
    (Name: 'concat'; Want:
    '1 1'#10'2 2'#10'3 3'#10'6 4'#10'7.5 10'#10'9 20'#10'9.5 30'#10'16 ' +
    '40'#10'17 end'),
    (Name: 'concat error'; Want:
    '1 1'#10'2 2'#10'3 error broken'),
    (Name: 'zip'; Want:
    '1 (1, 10)'#10'2 (2, 20)'#10'3 (3, 30)'#10'9 (4, 40)'#10'9 end'),
    (Name: 'zip short'; Want:
    '0 (1, 4)'#10'0 (2, 5)'#10'0 end'),
    (Name: 'latest'; Want:
    '1 (1, 10)'#10'2 (2, 10)'#10'2 (2, 20)'#10'2.5 (2, 30)'#10'3 (3, 30' +
    ')'#10'6 (4, 30)'#10'9 (4, 40)'#10'10 end'),
    (Name: 'latest empty'; Want:
    '1 end'),
    (Name: 'with latest'; Want:
    '1 (1, 10)'#10'2 (2, 20)'#10'3 (3, 30)'#10'6 (4, 30)'#10'7 end'),
    (Name: 'start with'; Want:
    '0 8'#10'0 9'#10'1 1'#10'2 2'#10'3 3'#10'6 4'#10'7 end'),
    (Name: 'delay'; Want:
    '2.5 1'#10'3.5 2'#10'4.5 3'#10'7.5 4'#10'8.5 end'),
    (Name: 'delay error'; Want:
    '2.5 1'#10'3 error broken'),
    (Name: 'debounce'; Want:
    '4.5 3'#10'7 4'#10'7 end'),
    (Name: 'debounce short'; Want:
    '1.5 1'#10'2.5 2'#10'3.5 3'#10'6.5 4'#10'7 end'),
    (Name: 'throttle'; Want:
    '1 1'#10'3 3'#10'6 4'#10'7 end'),
    (Name: 'sample'; Want:
    '2.25 2'#10'4.5 3'#10'6.75 4'#10'9 end'),
    (Name: 'timeout'; Want:
    '1 1'#10'2 2'#10'3 3'#10'5 error Timeout'),
    (Name: 'timeout other'; Want:
    '1 1'#10'2 2'#10'3 3'#10'5 77'#10'5 end'),
    (Name: 'catch'; Want:
    '1 1'#10'2 2'#10'3 7'#10'3 end'),
    (Name: 'catch handler'; Want:
    '1 1'#10'2 2'#10'3 ''broken'''#10'3 end'),
    (Name: 'retry'; Want:
    '1 1'#10'2 2'#10'4 1'#10'5 2'#10'6 error broken'),
    (Name: 'retry take'; Want:
    '1 1'#10'2 2'#10'4 1'#10'5 2'#10'7 1'#10'7 end'),
    (Name: 'repeat'; Want:
    '1 1'#10'2 2'#10'3 3'#10'6 4'#10'8 1'#10'9 2'#10'10 3'#10'13 4'#10'1' +
    '4 end'),
    (Name: 'repeat take'; Want:
    '0 1'#10'0 2'#10'0 1'#10'0 2'#10'0 1'#10'0 end')
  );
