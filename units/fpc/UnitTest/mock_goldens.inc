{ Recorded by src/mock_goldens.py; do not edit. }

const
  cMockLines: array[0..105] of string = (
    '<Mock id=''0''>',
    'AssertionError: Expected ''mock'' to have been called.',
    'AssertionError: Expected ''mock'' to have been called once. Called' +
    ' 0 times.',
    'None',
    'AssertionError: expected call not found.'#10'Expected: mock(1, ''a' +
    ''', key=None)'#10'  Actual: not called.',
    'AssertionError: Expected ''mock'' to be called once. Called 0 time' +
    's.',
    'AssertionError: mock(1) call not found',
    'AssertionError: Calls not found.'#10'Expected: [call(1)]',
    '<Mock name=''mock()'' id=''0''>',
    '<Mock name=''mock.foo'' id=''0''>',
    '<Mock name=''mock.foo.bar'' id=''0''>',
    '<Mock name=''mock.foo().bar'' id=''0''>',
    '<Mock name=''mock().x()()'' id=''0''>',
    '3',
    'call(1, "it''s", [1, 2.5], key={''a'': (1,)})',
    '3',
    '[call(), call(), call(1, "it''s", [1, 2.5], key={''a'': (1,)})]',
    '[call(),'#10' call.foo(),'#10' call(),'#10' call().x(),'#10' call(' +
    ').x()(),'#10' call(1, "it''s", [1, 2.5], key={''a'': (1,)})]',
    '[call.foo()]',
    'AssertionError: Expected ''mock'' to have been called once. Called' +
    ' 3 times.'#10'Calls: [call(),'#10' call.foo(),'#10' call(),'#10' c' +
    'all().x(),'#10' call().x()(),'#10' call(1, "it''s", [1, 2.5], key=' +
    '{''a'': (1,)})].',
    'AssertionError: Expected ''mock'' to not have been called. Called ' +
    '3 times.'#10'Calls: [call(),'#10' call.foo(),'#10' call(),'#10' ca' +
    'll().x(),'#10' call().x()(),'#10' call(1, "it''s", [1, 2.5], key={' +
    '''a'': (1,)})].',
    'AssertionError: expected call not found.'#10'Expected: mock(1)'#10 +
    '  Actual: mock(1, "it''s", [1, 2.5], key={''a'': (1,)})',
    'None',
    'AssertionError: Expected ''mock'' to be called once. Called 3 time' +
    's.'#10'Calls: [call(),'#10' call.foo(),'#10' call(),'#10' call().x' +
    '(),'#10' call().x()(),'#10' call(1, "it''s", [1, 2.5], key={''a'':' +
    ' (1,)})].',
    'None',
    'AssertionError: mock(2, b=1) call not found',
    '[]',
    '[]',
    '3',
    '<Mock name=''gateway'' id=''0''>',
    '<Mock name=''gateway.send'' id=''0''>',
    '<Mock name=''gateway()'' id=''0''>',
    '[call(),'#10' call.send(''a'', 1),'#10' call.send(''b'', retry=Tru' +
    'e),'#10' call.log.info(''x''),'#10' call.log.info().done()]',
    '[call.send(''a'', 1), call.send(''b'', retry=True), call.log.info(' +
    '''x'')]',
    '[call.info(''x''), call.info().done()]',
    '[call(''x''), call().done()]',
    'AssertionError: Expected ''send'' to have been called once. Called' +
    ' 2 times.'#10'Calls: [call(''a'', 1), call(''b'', retry=True)].',
    'AssertionError: Expected ''send'' to be called once. Called 2 time' +
    's.'#10'Calls: [call(''a'', 1), call(''b'', retry=True)].',
    'AssertionError: expected call not found.'#10'Expected: send(''b'')' +
    #10'  Actual: send(''b'', retry=True)',
    'None',
    'AssertionError: Calls not found.'#10'Expected: [call.send(''b'', r' +
    'etry=True), call.send(''a'', 1)]'#10'  Actual: [call(),'#10' call.' +
    'send(''a'', 1),'#10' call.send(''b'', retry=True),'#10' call.log.i' +
    'nfo(''x''),'#10' call.log.info().done()]',
    'None',
    'AssertionError: ''gateway'' does not contain all of (call.send(''c' +
    '''),) in its call list, found [call(), call.send(''b'', retry=True' +
    '), call.log.info(''x''), call.log.info().done()] instead',
    'AssertionError: ''gateway'' does not contain all of (call.send(''c' +
    '''), call.send(''d'')) in its call list, found [call(), call.send(' +
    '''a'', 1), call.send(''b'', retry=True), call.log.info(''x''), cal' +
    'l.log.info().done()] instead',
    'None',
    'None',
    'True',
    '1',
    'ValueError: wrong',
    'default',
    'None',
    'StopIteration: ',
    'KeyError: ''k''',
    '8',
    '9',
    'default',
    'default',
    '10',
    '[call(),'#10' call(),'#10' call(),'#10' call(),'#10' call(),'#10' ' +
    'call(),'#10' call(4),'#10' call(4, b=1),'#10' call(4),'#10' call(5' +
    ')]',
    '<Mock name=''mock.read'' id=''0''>',
    'AttributeError: Mock object has no attribute ''write''',
    '3',
    'False',
    'AttributeError: Mock object has no attribute ''write''',
    'AttributeError: ''assert_foo'' is not a valid assertion. Use a spe' +
    'c for the mock if ''assert_foo'' is meant to be an attribute.',
    'AttributeError: ''called_once'' is not a valid assertion. Use a sp' +
    'ec for the mock if ''called_once'' is meant to be an attribute.',
    'AttributeError: ''has_calls'' is not a valid assertion. Use a spec' +
    ' for the mock if ''has_calls'' is meant to be an attribute.',
    'AttributeError: gone',
    '7',
    'text',
    '5',
    '9',
    '[call.a.b(), call.a(), call.d()]',
    'AttributeError: mock.new',
    'AttributeError: mock.a.new',
    '7',
    'AttributeError: Cannot set mock.new',
    '7',
    '<Mock name=''own'' id=''0''>',
    '<Mock name=''mock.step'' id=''0''>',
    '[call.step(1), call.other(2)]',
    '[call.step(1), call.other(2)]',
    '<Mock name=''mock()'' id=''0''>',
    '[call(), call().run(1)]',
    '[]',
    'False',
    'sentinel.thing',
    'True',
    'False',
    'sentinel.DEFAULT',
    '<ANY>',
    'True',
    'False',
    'False',
    'call(1, ''x'', k=None)',
    'call.a.b(3)',
    '[call.step(0, name=''step number 0''),'#10' call.step(1, name=''st' +
    'ep number 1''),'#10' call.step(2, name=''step number 2''),'#10' ca' +
    'll.step(3, name=''step number 3''),'#10' call.step(4, name=''step ' +
    'number 4''),'#10' call.step(5, name=''step number 5''),'#10' call.' +
    'step(6, name=''step number 6''),'#10' call.step(7, name=''step num' +
    'ber 7''),'#10' call.step(8, name=''step number 8''),'#10' call.ste' +
    'p(9, name=''step number 9''),'#10' call.step(10, name=''step numbe' +
    'r 10''),'#10' call.step(11, name=''step number 11'')]',
    'AssertionError: Expected ''step'' to have been called once. Called' +
    ' 12 times.'#10'Calls: [call(0, name=''step number 0''),'#10' call(' +
    '1, name=''step number 1''),'#10' call(2, name=''step number 2''),'#10 +
    ' call(3, name=''step number 3''),'#10' call(4, name=''step number ' +
    '4''),'#10' call(5, name=''step number 5''),'#10' call(6, name=''st' +
    'ep number 6''),'#10' call(7, name=''step number 7''),'#10' call(8,' +
    ' name=''step number 8''),'#10' call(9, name=''step number 9''),'#10 +
    ' call(10, name=''step number 10''),'#10' call(11, name=''step numb' +
    'er 11'')].',
    'one'#10't',
    'wo'#10'three',
    'one'#10,
    '[''two\n'', ''three'']',
    '',
    'None',
    'AssertionError: expected call not found.'#10'Expected: open(''out.' +
    'txt'', ''r'')'#10'  Actual: open(''out.txt'', ''w'')',
    '[call.write(''hello''), call.close()]');
