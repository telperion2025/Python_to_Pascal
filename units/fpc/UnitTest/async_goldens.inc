{ Written by src/unittest_async_goldens.py with CPython 3.12.13; do not edit. }

type
  TReportCase = record
    Text, Log, StdOut, StdErr: string;
  end;

const
  cReports: array[0..3] of TReportCase = (
  (Text:
    'test_a (test_UnitTestAsync.TAsyncOrder.test_a) ... ok'#10'test_con' +
    'text (test_UnitTestAsync.TAsyncOrder.test_context) ... ok'#10'test' +
    '_error (test_UnitTestAsync.TAsyncOrder.test_error) ... ERROR'#10't' +
    'est_fail (test_UnitTestAsync.TAsyncOrder.test_fail) ... FAIL'#10't' +
    'est_skip (test_UnitTestAsync.TAsyncOrder.test_skip) ... skipped ''' +
    'no network'''#10'test_subtests (test_UnitTestAsync.TAsyncOrder.tes' +
    't_subtests) ... '#10'  test_subtests (test_UnitTestAsync.TAsyncOrd' +
    'er.test_subtests) (i=1) ... FAIL'#10'test_wrong (test_UnitTestAsyn' +
    'c.TAsyncOrder.test_wrong) ... expected failure'#10'test_x (test_Un' +
    'itTestAsync.TAsyncBadSetUp.test_x) ... ERROR'#10'test_x (test_Unit' +
    'TestAsync.TAsyncBadCleanup.test_x) ... ERROR'#10#10'==============' +
    '========================================================'#10'ERROR' +
    ': test_error (test_UnitTestAsync.TAsyncOrder.test_error)'#10'-----' +
    '-----------------------------------------------------------------'#10 +
    'ValueError: late'#10#10'==========================================' +
    '============================'#10'ERROR: test_x (test_UnitTestAsync' +
    '.TAsyncBadSetUp.test_x)'#10'--------------------------------------' +
    '--------------------------------'#10'RuntimeError: asyncSetUp fail' +
    's'#10#10'=========================================================' +
    '============='#10'ERROR: test_x (test_UnitTestAsync.TAsyncBadClean' +
    'up.test_x)'#10'---------------------------------------------------' +
    '-------------------'#10'RuntimeError: cleanup fails'#10#10'=======' +
    '==============================================================='#10 +
    'FAIL: test_fail (test_UnitTestAsync.TAsyncOrder.test_fail)'#10'---' +
    '------------------------------------------------------------------' +
    '-'#10'AssertionError: 1 != 2'#10#10'==============================' +
    '========================================'#10'FAIL: test_subtests (' +
    'test_UnitTestAsync.TAsyncOrder.test_subtests) (i=1)'#10'----------' +
    '------------------------------------------------------------'#10'A' +
    'ssertionError: 1 == 1'#10#10'-------------------------------------' +
    '---------------------------------'#10'Ran 9 tests in 0.000s'#10#10 +
    'FAILED (failures=2, errors=3, skipped=1, expected failures=1)'#10;
    Log:
    'setUp none|asyncSetUp setUp|a asyncSetUp|asyncTearDown a|tearDown ' +
    'a|asyncCleanup a|cleanup|setUp none|asyncSetUp setUp|enter plain|e' +
    'nter async|body|asyncTearDown asyncSetUp|tearDown asyncSetUp|exit ' +
    'async|exit plain|asyncCleanup asyncSetUp|cleanup|setUp none|asyncS' +
    'etUp setUp|asyncTearDown asyncSetUp|tearDown asyncSetUp|asyncClean' +
    'up asyncSetUp|cleanup|setUp none|asyncSetUp setUp|asyncTearDown as' +
    'yncSetUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|cleanup|setUp' +
    ' none|asyncSetUp setUp|asyncTearDown asyncSetUp|tearDown asyncSetU' +
    'p|asyncCleanup asyncSetUp|cleanup|setUp none|asyncSetUp setUp|asyn' +
    'cTearDown asyncSetUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|c' +
    'leanup|setUp none|asyncSetUp setUp|enter bad|asyncTearDown asyncSe' +
    'tUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|cleanup|first';
    StdOut:
    '';
    StdErr:
    ''),
  (Text:
    'test_a (test_UnitTestAsync.TContexts.test_a) ... ok'#10'test_b (te' +
    'st_UnitTestAsync.TContexts.test_b) ... ERROR'#10'test_equal (test_' +
    'UnitTestAsync.TEquality.test_equal) ... FAIL'#10#10'==============' +
    '========================================================'#10'ERROR' +
    ': test_b (test_UnitTestAsync.TContexts.test_b)'#10'---------------' +
    '-------------------------------------------------------'#10'ValueE' +
    'rror: enter fails'#10#10'=========================================' +
    '============================='#10'FAIL: test_equal (test_UnitTestA' +
    'sync.TEquality.test_equal)'#10'-----------------------------------' +
    '-----------------------------------'#10'AssertionError: 5 is far f' +
    'rom 8'#10#10'-----------------------------------------------------' +
    '-----------------'#10'Ran 3 tests in 0.000s'#10#10'FAILED (failure' +
    's=1, errors=1)'#10;
    Log:
    'enter class|enter one|enter two|body|exit two|exit one|enter one|e' +
    'nter bad|exit one|exit class';
    StdOut:
    '';
    StdErr:
    ''),
  (Text:
    'Ex.FFFEE.E'#10'===================================================' +
    '==================='#10'ERROR: test_error (test_UnitTestAsync.TOut' +
    'put.test_error)'#10'----------------------------------------------' +
    '------------------------'#10'ValueError: bad value'#10#10'Stdout:'#10 +
    'some output'#10#10'Stderr:'#10'some errors'#10#10'================' +
    '======================================================'#10'ERROR: ' +
    'tearDownClass (test_UnitTestAsync.TOutput)'#10'-------------------' +
    '---------------------------------------------------'#10'RuntimeErr' +
    'or: tearDownClass fails'#10#10'Stdout:'#10'in tearDownClass'#10#10 +
    '==================================================================' +
    '===='#10'ERROR: setUpClass (test_UnitTestAsync.TBadOutput)'#10'---' +
    '------------------------------------------------------------------' +
    '-'#10'RuntimeError: class fails'#10#10'Stdout:'#10'before the erro' +
    'r'#10#10'=========================================================' +
    '============='#10'ERROR: test_b (test_UnitTestAsync.TContexts.test' +
    '_b)'#10'----------------------------------------------------------' +
    '------------'#10'ValueError: enter fails'#10#10'==================' +
    '===================================================='#10'FAIL: tes' +
    't_subtests (test_UnitTestAsync.TOutput.test_subtests) (i=0)'#10'--' +
    '------------------------------------------------------------------' +
    '--'#10'AssertionError: no'#10#10'Stdout:'#10'part 0'#10#10'=======' +
    '==============================================================='#10 +
    'FAIL: test_subtests (test_UnitTestAsync.TOutput.test_subtests) (i=' +
    '1)'#10'-----------------------------------------------------------' +
    '-----------'#10'AssertionError: no'#10#10'Stdout:'#10'part 0part 1' +
    #10#10'============================================================' +
    '=========='#10'FAIL: test_z_open (test_UnitTestAsync.TOutput.test_' +
    'z_open)'#10'------------------------------------------------------' +
    '----------------'#10'AssertionError: no'#10#10'Stdout:'#10'no line' +
    ' end'#10#10'------------------------------------------------------' +
    '----------------'#10'Ran 7 tests in 0.000s'#10#10'FAILED (failures' +
    '=3, errors=4, expected failures=1)'#10;
    Log:
    'enter class|enter one|enter two|body|exit two|exit one|enter one|e' +
    'nter bad|exit one|exit class';
    StdOut:
    #10'Stdout:'#10'some output'#10#10'Stdout:'#10'part 0part 1'#10#10'S' +
    'tdout:'#10'no line end'#10#10'Stdout:'#10'in tearDownClass'#10#10'S' +
    'tdout:'#10'before the error'#10;
    StdErr:
    #10'Stderr:'#10'some errors'#10),
  (Text:
    '..EFsFx'#10'======================================================' +
    '================'#10'ERROR: test_error (test_UnitTestAsync.TAsyncO' +
    'rder.test_error)'#10'---------------------------------------------' +
    '-------------------------'#10'ValueError: late'#10#10'============' +
    '=========================================================='#10'FAI' +
    'L: test_fail (test_UnitTestAsync.TAsyncOrder.test_fail)'#10'------' +
    '----------------------------------------------------------------'#10 +
    'AssertionError: 1 != 2'#10#10'====================================' +
    '=================================='#10'FAIL: test_subtests (test_U' +
    'nitTestAsync.TAsyncOrder.test_subtests) (i=1)'#10'----------------' +
    '------------------------------------------------------'#10'Asserti' +
    'onError: 1 == 1'#10#10'-------------------------------------------' +
    '---------------------------'#10'Ran 7 tests in 0.000s'#10#10'FAILE' +
    'D (failures=2, errors=1, skipped=1, expected failures=1)'#10;
    Log:
    'setUp none|asyncSetUp setUp|a asyncSetUp|asyncTearDown a|tearDown ' +
    'a|asyncCleanup a|cleanup|setUp none|asyncSetUp setUp|enter plain|e' +
    'nter async|body|asyncTearDown asyncSetUp|tearDown asyncSetUp|exit ' +
    'async|exit plain|asyncCleanup asyncSetUp|cleanup|setUp none|asyncS' +
    'etUp setUp|asyncTearDown asyncSetUp|tearDown asyncSetUp|asyncClean' +
    'up asyncSetUp|cleanup|setUp none|asyncSetUp setUp|asyncTearDown as' +
    'yncSetUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|cleanup|setUp' +
    ' none|asyncSetUp setUp|asyncTearDown asyncSetUp|tearDown asyncSetU' +
    'p|asyncCleanup asyncSetUp|cleanup|setUp none|asyncSetUp setUp|asyn' +
    'cTearDown asyncSetUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|c' +
    'leanup|setUp none|asyncSetUp setUp|enter bad|asyncTearDown asyncSe' +
    'tUp|tearDown asyncSetUp|asyncCleanup asyncSetUp|cleanup';
    StdOut:
    '';
    StdErr:
    ''));

  cMockLines: array[0..89] of string = (
    '<AsyncMock id=''0''>',
    '<AsyncMock name=''mock.foo'' id=''0''>',
    'AssertionError: Expected mock to have been awaited.',
    'AssertionError: Expected mock to have been awaited once. Awaited 0' +
    ' times.',
    'None',
    'AssertionError: Expected await: mock(1, k=2)'#10'Not awaited',
    'AssertionError: Expected mock to have been awaited once. Awaited 0' +
    ' times.',
    'AssertionError: mock(1, k=2) await not found',
    'AssertionError: Awaits not found.'#10'Expected: [call(1, k=2)]'#10 +
    'Actual: []',
    'AssertionError: (call(1, k=2),) not all found in await list',
    'AssertionError: (call(1, k=2), call(7), call(''x'')) not all found' +
    ' in await list',
    '0',
    '[]',
    '0',
    '[]',
    '3',
    'None',
    'None',
    'AssertionError: Expected mock to not have been awaited. Awaited 1 ' +
    'times.',
    'None',
    'None',
    'None',
    'None',
    'None',
    'AssertionError: (call(7), call(''x'')) not all found in await list',
    '1',
    '[call(1, k=2)]',
    '1',
    '[call(1, k=2)]',
    'call(1, k=2)',
    '3',
    'None',
    'AssertionError: Expected mock to have been awaited once. Awaited 2' +
    ' times.',
    'AssertionError: Expected mock to not have been awaited. Awaited 2 ' +
    'times.',
    'AssertionError: expected await not found.'#10'Expected: mock(1, k=' +
    '2)'#10'  Actual: mock(''x'')',
    'AssertionError: Expected mock to have been awaited once. Awaited 2' +
    ' times.',
    'None',
    'None',
    'None',
    'AssertionError: (call(7),) not all found in await list',
    '2',
    '[call(1, k=2), call(''x'')]',
    '2',
    '[call(1, k=2), call(''x'')]',
    '3',
    '2',
    '3',
    '3',
    '3',
    'call(6)',
    'AssertionError: Expected mock to have been awaited.',
    'AssertionError: Expected mock to have been awaited once. Awaited 0' +
    ' times.',
    'None',
    'AssertionError: Expected await: mock(1, k=2)'#10'Not awaited',
    'AssertionError: Expected mock to have been awaited once. Awaited 0' +
    ' times.',
    'AssertionError: mock(1, k=2) await not found',
    'AssertionError: Awaits not found.'#10'Expected: [call(1, k=2)]'#10 +
    'Actual: []',
    'AssertionError: (call(1, k=2),) not all found in await list',
    'AssertionError: (call(1, k=2), call(7), call(''x'')) not all found' +
    ' in await list',
    '0',
    '[]',
    '0',
    '[]',
    '<AsyncMock name=''gate'' id=''0''>',
    '<AsyncMock name=''gate.send'' id=''0''>',
    '<AsyncMock name=''gate.send()'' id=''0''>',
    '[call.send(''a'')]',
    'None',
    'None',
    'AssertionError: Expected send to not have been awaited. Awaited 1 ' +
    'times.',
    'AssertionError: expected await not found.'#10'Expected: send(1, k=' +
    '2)'#10'  Actual: send(''a'')',
    'AssertionError: expected await not found.'#10'Expected: send(1, k=' +
    '2)'#10'  Actual: send(''a'')',
    'AssertionError: send(1, k=2) await not found',
    'AssertionError: Awaits not found.'#10'Expected: [call(1, k=2)]'#10 +
    'Actual: [call(''a'')]',
    'AssertionError: (call(1, k=2),) not all found in await list',
    'AssertionError: (call(1, k=2), call(7), call(''x'')) not all found' +
    ' in await list',
    '1',
    '[call(''a'')]',
    '1',
    '[call(''a'')]',
    '1',
    'ValueError: bad',
    'default',
    'StopAsyncIteration: ',
    '5',
    'KeyError: ''k''',
    '[1, 2]',
    '[call.send(''a''),'#10' call.send(0),'#10' call.send(1),'#10' call' +
    '.send(2),'#10' call.send(3),'#10' call.send(),'#10' call.send(1, 2' +
    ')]',
    '0',
    'AttributeError: Mock object has no attribute ''other''');
