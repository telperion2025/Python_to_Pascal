{ Written by src/string_template_goldens.py from CPython 3.12; do not edit. }

const
  CLASSES: array[0..14] of string = (
    '$'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1,
    '%'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1,
    '&&'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1,
    '$'#1'[a-z]+'#1#1'2'#1,
    '$'#1'[a-z]+'#1#1'0'#1,
    '$'#1'[_a-z][._a-z0-9]*'#1#1'2'#1,
    '$'#1'(?a:[_a-z][_a-z0-9]*)'#1'(?a:[_a-z][._a-z0-9 -]*)'#1'2'#1,
    '$'#1'\d+'#1'\w+'#1'0'#1,
    '$'#1'[a-z]*'#1#1'2'#1,
    '# '#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1,
    '.*'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1,
    #226#130#172#1'\w+'#1#1'2'#1,
    #1'[A-Z]'#1#1'0'#1,
    '@'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1#10'        (?P<escaped>@{2}) ' +
    '            |'#10'        @(?P<named>[_a-z][._a-z0-9]*) |'#10'    ' +
    '    @{(?P<braced>[_a-z][._a-z0-9]*)} |'#10'        (?P<invalid>@)',
    '$'#1'(?a:[_a-z][_a-z0-9]*)'#1#1'2'#1'(?P<escaped>\$\$)|<(?P<named>' +
    '\w+)>|<<(?P<braced>\w+)>>|(?P<invalid><)|(\$x)');
  NAMES: array[0..12] of string = (
    'who'#1'tim',
    'what'#1'ham',
    'a'#1'A1',
    'WHO'#1'big',
    '1'#1'one',
    '12'#1'dozen',
    'a.b'#1'dots',
    'a-b c'#1'odd',
    #1'empty',
    #195#164#195#182#1'umlaut',
    'x_1'#1'$who',
    'A'#1'capital',
    'i'#1'eye');
  CASES: array[0..1499] of string = (
    '6'#1'is_valid'#1'<x_1>${a-b c}${a}$Anobody'#1'True',
    '3'#1'substitute'#1'$i'#1'eye',
    '5'#1'safe_substitute'#1'$who$WHO$12$x_11'#1'timbig$12$x_11',
    '1'#1'safe_substitute'#1'<>'#1'<>',
    '2'#1'substitute'#1'&&&&&&&&i'#1'&&&&i',
    '7'#1'substitute'#1#196#177'$a-b c'#1'!ValueError Invalid placehold' +
    'er in string: line 1, col 2',
    '4'#1'is_valid'#1'$a$a'#1'True',
    '9'#1'substitute'#1'# a-b c# {nobody}# a.b'#226#128#168#1'!KeyError' +
    ' nobody',
    '3'#1'safe_substitute'#1'${who}$a.b$a.b'#1'timA1.bA1.b',
    '5'#1'safe_substitute'#1'${a-b c}$i$1<a.b>nobody'#1'${a-b c}eye$1<a' +
    '.b>nobody',
    '3'#1'substitute'#1'${A}what$a-b c'#13#10#1'capitalwhatA1-b c'#13#10,
    '0'#1'substitute'#1'$1${'#195#164#195#182'}{<nobody>$'#195#164#195#182 +
    #1'!ValueError Invalid placeholder in string: line 1, col 1',
    '2'#1'substitute'#1'&&12<&&x_1'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 2',
    '3'#1'substitute'#1'$WHO'#1'big',
    '5'#1'safe_substitute'#1'$a-b c<${}$who'#1'A1-b c<${}tim',
    '9'#1'substitute'#1'# a-b c'#1'A1-b c',
    '12'#1'safe_substitute'#1'A'#1'capital',
    '6'#1'substitute'#1'$a.b$$${what}'#1'A1.b$ham',
    '10'#1'substitute'#1'.*who'#1'tim',
    '6'#1'substitute'#1'WHOwhat$x'#1'!KeyError x',
    '6'#1'get_identifiers'#1'${}${A}$A$a.b{'#1'ids'#2'A'#2'a',
    '14'#1'safe_substitute'#1'$$$>>$1$$'#1'$$>>$1$',
    '8'#1'is_valid'#1'<$x'#1'True',
    '6'#1'safe_substitute'#1'{$a'#1'{A1',
    '13'#1'get_identifiers'#1'@{A}'#10'@{a.b}'#1'ids'#2'A'#2'a.b',
    '1'#1'safe_substitute'#1'>a.b'#194#133'<x_1>.'#1'>a.b'#194#133'<x_1' +
    '>.',
    '5'#1'is_valid'#1'${A}'#1'True',
    '0'#1'substitute'#1'$nobody'#1'!KeyError nobody',
    '10'#1'substitute'#1'.*.*.*.*what.*{nobody}.*'#195#164#195#182#1'!K' +
    'eyError nobody',
    '3'#1'is_valid'#1#226#128#168#1'True',
    '7'#1'substitute'#1'$12'#1'dozen',
    '14'#1'is_valid'#1'<1>'#1'True',
    '6'#1'safe_substitute'#1'${12}i1${1}WHO'#1'${12}i1${1}WHO',
    '11'#1'is_valid'#1'<a>'#226#130#172#194#133'<12>'#1'False',
    '0'#1'get_identifiers'#1'$nobodyA'#195#164#195#182#1'ids'#2'nobodyA',
    '8'#1'get_identifiers'#1'${i}$nobody<$x'#1'!ValueError Unrecognized' +
    ' named group in pattern',
    '3'#1'get_identifiers'#1'WHO<a>${a}'#1'ids'#2'a',
    '3'#1'safe_substitute'#1'$a.b${i}'#1'A1.beye',
    '14'#1'substitute'#1'$nobody${a-b c}12<>'#1'!ValueError Invalid pla' +
    'ceholder in string: line 1, col 17',
    '11'#1'substitute'#1'1'#226#130#172'{x_1}'#1'1$who',
    '6'#1'substitute'#1'$a.b'#1'A1.b',
    '10'#1'safe_substitute'#1'who.*a.*what'#1'whoA1ham',
    '10'#1'get_identifiers'#1'.*.*.*'#1'ids',
    '0'#1'is_valid'#1#196#177'$WHO'#1'True',
    '0'#1'substitute'#1'$what$$$'#228#184#128'A$$$'#1'!ValueError Inval' +
    'id placeholder in string: line 1, col 8',
    '5'#1'substitute'#1'<what>'#1'<what>',
    '4'#1'safe_substitute'#1'<>nobody '#1'<>nobody ',
    '3'#1'substitute'#1'$i${what}nobodya.b'#1'eyehamnobodya.b',
    '13'#1'get_identifiers'#1'@{}'#1'ids',
    '11'#1'substitute'#1#226#130#172'{WHO}'#226#130#172'<1>'#1'!ValueEr' +
    'ror Invalid placeholder in string: line 1, col 7',
    '5'#1'substitute'#1'$i'#1'eye',
    '11'#1'safe_substitute'#1#226#130#172'x_1'#226#130#172'what'#226#130 +
    #172'{a}'#226#130#172'{A}'#1'$whohamA1capital',
    '9'#1'get_identifiers'#1'# 12'#1'ids',
    '4'#1'substitute'#1'$i<1>$a'#1'eye<1>A1',
    '14'#1'substitute'#1'<x_1>$12'#196#177'${12}'#1'$who$12'#196#177'${' +
    '12}',
    '6'#1'get_identifiers'#1#194#133#1'ids',
    '0'#1'safe_substitute'#1'${nobody}'#1'${nobody}',
    '3'#1'substitute'#1'$$$$a$x_1'#1'!KeyError x',
    '2'#1'substitute'#1'&&A&&&&&&><i>'#1'!ValueError Invalid placeholde' +
    'r in string: line 1, col 9',
    '5'#1'safe_substitute'#1'$what$nobody$$<what>'#1'ham$nobody$<what>',
    '0'#1'get_identifiers'#1'}$x_1nobody'#1'ids'#2'x_1nobody',
    '12'#1'safe_substitute'#1'><what>'#1'><what>',
    '5'#1'substitute'#1'12'#1'12',
    '10'#1'substitute'#1#194#133#1#194#133,
    '6'#1'substitute'#1'$a${A}who'#1'A1capitalwho',
    '13'#1'is_valid'#1'$x@x_1'#1'True',
    '10'#1'substitute'#1'.*{a-b c}.*{a}{.*.*.*'#1'!ValueError Invalid p' +
    'laceholder in string: line 1, col 2',
    '8'#1'get_identifiers'#1'$WHO<a.b>$x_1<i>'#1'ids'#2'WHO'#2'x',
    '2'#1'get_identifiers'#1'&&who&&'#1'ids'#2'who',
    '12'#1'safe_substitute'#1#228#184#128'1'#1#228#184#128'1',
    '0'#1'is_valid'#1'$x$WHO$12'#1'False',
    '2'#1'substitute'#1'12&&1&&whox_1'#1'!ValueError Invalid placeholde' +
    'r in string: line 1, col 4',
    '3'#1'substitute'#1'x_1$A'#1'x_1capital',
    '0'#1'is_valid'#1'x_1$'#195#164#195#182#195#164#195#182'$$$'#1'Fals' +
    'e',
    '12'#1'substitute'#1'{a.b}'#195#164#195#182'x_1what'#1'{a.b}'#195#164 +
    #195#182'x_1what',
    '0'#1'substitute'#1'i$'#1'!ValueError Invalid placeholder in string' +
    ': line 1, col 2',
    '12'#1'substitute'#1'what'#1'what',
    '11'#1'substitute'#1#226#130#172'{a.b}'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 1',
    '5'#1'substitute'#1'-a'#1'-a',
    '13'#1'safe_substitute'#1'@{a}@i'#1'A1eye',
    '3'#1'safe_substitute'#1'$WHO>'#1'big>',
    '11'#1'is_valid'#1#226#130#172'iwhat'#226#130#172'WHO'#1'True',
    '3'#1'substitute'#1'$nobody'#1'!KeyError nobody',
    '12'#1'get_identifiers'#1'{what}$x'#1'ids',
    '10'#1'safe_substitute'#1'<WHO>.*{12}.*a.b.*x_1-'#1'<WHO>.*{12}A1.b' +
    '$who-',
    '5'#1'substitute'#1'$a.b${1}'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 5',
    '4'#1'get_identifiers'#1' '#1'ids',
    '9'#1'get_identifiers'#1'# {nobody}'#1'ids'#2'nobody',
    '12'#1'is_valid'#1'<awhat'#1'True',
    '3'#1'substitute'#1'${what}-${1}<who>'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 9',
    '8'#1'get_identifiers'#1'${A}${who}$x_1A'#1'!ValueError Unrecognize' +
    'd named group in pattern',
    '2'#1'is_valid'#1'&&&&{nobody}'#1'True',
    '12'#1'substitute'#1'{i}who<a.b>'#1'{i}who<a.b>',
    '2'#1'safe_substitute'#1'&&WHO&&'#226#128#168'a&&'#1'big&&'#226#128 +
    #168'a&&',
    '13'#1'get_identifiers'#1'@i@{what}'#195#164#195#182'@@'#194#133#1'i' +
    'ds'#2'i'#2'what',
    '9'#1'substitute'#1'# {x_1}# a# {a-b c}# '#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 12',
    '12'#1'is_valid'#1'a-b c{12}a'#1'True',
    '5'#1'substitute'#1'${a-b c}${}'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 1',
    '12'#1'get_identifiers'#1#195#164#195#182'x_1{what}12'#1'ids',
    '5'#1'safe_substitute'#1'$a.b{.'#1'dots{.',
    '6'#1'substitute'#1'${a}.>'#1'A1.>',
    '3'#1'substitute'#1'$$$${A}$WHO'#1'$${A}big',
    '6'#1'substitute'#1'${'#195#164#195#182'}$i${a}${a.b}'#1'!ValueErro' +
    'r Invalid placeholder in string: line 1, col 1',
    '14'#1'safe_substitute'#1#1,
    '3'#1'is_valid'#1'$$$$a-b c${a.b}$who'#1'False',
    '0'#1'substitute'#1'$1'#1'!ValueError Invalid placeholder in string' +
    ': line 1, col 1',
    '10'#1'is_valid'#1'.*x_1.*'#195#164#195#182#1'False',
    '1'#1'substitute'#1'A%i'#1'Aeye',
    '0'#1'safe_substitute'#1#1,
    '10'#1'is_valid'#1'.*{x_1}'#1'True',
    '11'#1'substitute'#1'x_1'#226#130#172'i'#228#184#128#226#130#172'{A' +
    '}'#226#130#172'{who}'#1'!KeyError i'#228#184#128,
    '7'#1'substitute'#1'a-b c$what${x_1}$$${WHO}'#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 6',
    '3'#1'substitute'#1'${12}'#1'!ValueError Invalid placeholder in str' +
    'ing: line 1, col 1',
    '13'#1'safe_substitute'#1'12@a.b@{i}@@@'#1'12dotseye@@',
    '9'#1'is_valid'#1#1'True',
    '13'#1'substitute'#1'@@$x@A@@'#1'@$xcapital@',
    '3'#1'safe_substitute'#1'.$nobody'#196#177#1'.$nobody'#196#177,
    '14'#1'get_identifiers'#1'$$$$a-b c a-b c'#1'ids',
    '9'#1'safe_substitute'#1'# {'#195#164#195#182'}# a.b# {i}'#1'# {'#195 +
    #164#195#182'}A1.beye',
    '1'#1'safe_substitute'#1'%{}%{}%{i}'#1'%{}%{}eye',
    '2'#1'substitute'#1'&&what&&{who}>>'#1'hamtim>>',
    '11'#1'substitute'#1#226#130#172'WHO'#226#130#172'{nobody}'#1'!KeyE' +
    'rror nobody',
    '7'#1'substitute'#1'$$'#1'$',
    '12'#1'is_valid'#1'{nobody}'#195#164#195#182'nobody'#1'True',
    '11'#1'safe_substitute'#1#226#130#172'{who}'#226#130#172'{'#195#164 +
    #195#182'}'#226#130#172'WHO'#226#130#172'i<a.b>'#1'timumlautbigeye<' +
    'a.b>',
    '6'#1'is_valid'#1'$a.b$WHO'#1'True',
    '5'#1'get_identifiers'#1'$x'#1'ids'#2'x',
    '5'#1'substitute'#1'$nobody'#196#177'${nobody}$12'#226#128#168#1'!K' +
    'eyError nobody'#196#177,
    '0'#1'is_valid'#1'$i${WHO}$a.b$i'#1'True',
    '4'#1'substitute'#1'${12}${}'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '4'#1'get_identifiers'#1'$WHO$x$x_1${}'#1'ids'#2'x',
    '0'#1'get_identifiers'#1'a-b cWHO$i'#1'ids'#2'i',
    '1'#1'safe_substitute'#1'%a.b%x_1%WHO'#1'A1.b$whobig',
    '1'#1'substitute'#1'>>%a%1%a'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 5',
    '13'#1'substitute'#1'@nobody@{who}@who'#1'!KeyError nobody',
    '9'#1'get_identifiers'#1'<a-b c># {a}# A# {12}# {'#195#164#195#182'}' +
    #1'ids'#2'a'#2'A',
    '1'#1'substitute'#1'{%{nobody}<WHO>%{nobody}'#1'!KeyError nobody',
    '0'#1'get_identifiers'#1'.a.b$i$x_1'#1'ids'#2'i'#2'x_1',
    '13'#1'substitute'#1'@i@@@'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 4',
    '5'#1'substitute'#1'${12}${x_1}A<WHO>'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 1',
    '12'#1'get_identifiers'#1'a<A>{who}>what'#1'ids'#2'A',
    '6'#1'is_valid'#1'$12$what$who${a-b c}'#1'False',
    '7'#1'get_identifiers'#1#196#177'$a-b c'#1'ids',
    '8'#1'get_identifiers'#1'$a<what><x_1>'#1'ids'#2'a',
    '12'#1'safe_substitute'#1'>>{nobody}{WHO}'#1'>>{nobody}{WHO}',
    '13'#1'substitute'#1'@@>a-b c@nobody'#1'!KeyError nobody',
    '8'#1'substitute'#1'${x_1}$Anobody$1-'#1'!ValueError Unrecognized n' +
    'amed group in pattern',
    '14'#1'get_identifiers'#1'${what}$a.bwho$i'#1'ids',
    '7'#1'safe_substitute'#1#10'$A$nobody'#13#10#1#10'$A$nobody'#13#10,
    '0'#1'is_valid'#1'$i'#13#10'a-b c$$$'#1'False',
    '1'#1'safe_substitute'#1'A'#1'A',
    '0'#1'substitute'#1'who$i'#1'whoeye',
    '10'#1'substitute'#1'.*1<<'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 2',
    '11'#1'is_valid'#1#226#130#172#226#130#172#226#130#172#226#130#172'a' +
    '-b c'#226#130#172'a.b'#1'True',
    '1'#1'safe_substitute'#1'1%{}%1 '#1'1%{}%1 ',
    '2'#1'safe_substitute'#1#194#133#1#194#133,
    '1'#1'is_valid'#1'%{a.b}'#13#10#194#133#1'False',
    '12'#1'substitute'#1'<{a-b c}'#1'<{a-b c}',
    '12'#1'is_valid'#1#194#133'<a>A<12>'#1'True',
    '0'#1'safe_substitute'#1'${}<who>$i$a'#1'${}<who>eyeA1',
    '2'#1'substitute'#1'a-b c&&{12} '#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 7',
    '7'#1'get_identifiers'#1'a-b cwhat'#1'ids',
    '1'#1'is_valid'#1'%{WHO}%WHO%nobody<a>1'#1'True',
    '0'#1'safe_substitute'#1'$12'#195#164#195#182#10#1'$12'#195#164#195 +
    #182#10,
    '8'#1'is_valid'#1'$$1${1}'#1'True',
    '8'#1'substitute'#1'WHO${1}'#1'!ValueError Unrecognized named group' +
    ' in pattern',
    '14'#1'get_identifiers'#1'a.b$$$$${i}'#1'ids',
    '8'#1'is_valid'#1'${a.b}}>$'#195#164#195#182'$12'#1'True',
    '5'#1'is_valid'#1'${A}'#1'True',
    '0'#1'is_valid'#1'${}$A1<1>'#1'False',
    '10'#1'substitute'#1'.*nobody.*.*.*x_1'#1'!KeyError nobody',
    '10'#1'substitute'#1'.*{a-b c}'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 2',
    '11'#1'substitute'#1#226#130#172#226#130#172#226#130#172'<>'#226#130 +
    #172'nobody'#1'!ValueError Invalid placeholder in string: line 1, c' +
    'ol 3',
    '11'#1'safe_substitute'#1#226#130#172'{12}'#226#130#172#226#130#172 +
    #1'dozen'#226#130#172,
    '10'#1'get_identifiers'#1'.*'#1'ids',
    '1'#1'is_valid'#1'%{a}1<'#195#164#195#182'>%{nobody}'#1'True',
    '1'#1'safe_substitute'#1'%A'#1'capital',
    '4'#1'substitute'#1'${a-b c}$12'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 1',
    '12'#1'substitute'#1'what1'#1'what1',
    '6'#1'substitute'#1'$$$'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 3',
    '13'#1'is_valid'#1'@A'#1'True',
    '6'#1'safe_substitute'#1'${a}$who$$$a.b'#1'A1tim$A1.b',
    '7'#1'get_identifiers'#1#194#133'${x_1}$a-b c<<'#1'ids'#2'x_1',
    '4'#1'get_identifiers'#1'$'#195#164#195#182'$$$$x$$<what>'#1'ids',
    '9'#1'substitute'#1'# what# {x_1}'#1'ham$who',
    '10'#1'substitute'#1'a.b.*{what}'#1'a.bham',
    '14'#1'substitute'#1'$$a-b c${what}${who}$a'#1'$a-b c${what}${who}$' +
    'a',
    '8'#1'substitute'#1'a-b c{'#1'a-b c{',
    '3'#1'get_identifiers'#1'$x_1'#1'ids'#2'x',
    '11'#1'get_identifiers'#1#226#130#172#195#164#195#182#226#130#172'W' +
    'HO'#1'ids'#2#195#164#195#182#2'WHO',
    '1'#1'is_valid'#1'%a.b<1>'#1'True',
    '14'#1'safe_substitute'#1'$1what'#1'$1what',
    '10'#1'safe_substitute'#1'.*i>>.*{a}'#1'eye>>A1',
    '10'#1'is_valid'#1'nobody.*.*.*'#1'False',
    '8'#1'is_valid'#1'x_1$$$$who'#1'True',
    '12'#1'is_valid'#1'Aa.bWHO{what}'#1'True',
    '10'#1'safe_substitute'#1'<a>.*nobodynobody.*a.b'#1'<a>.*nobodynobo' +
    'dyA1.b',
    '0'#1'substitute'#1'<what>$A-${a}'#1'<what>capital-A1',
    '8'#1'get_identifiers'#1'$who$$nobody'#1'ids'#2'who',
    '12'#1'get_identifiers'#1'x_1'#1'ids',
    '8'#1'substitute'#1'who$A'#1'whocapital',
    '2'#1'get_identifiers'#1'>'#1'ids',
    '9'#1'substitute'#1'# who'#10'# # -# x_1'#1'tim'#10'# -$who',
    '4'#1'substitute'#1#196#177'<i>'#1#196#177'<i>',
    '8'#1'get_identifiers'#1'${}'#1'!ValueError Unrecognized named grou' +
    'p in pattern',
    '3'#1'safe_substitute'#1'${A}${who}'#1'capitaltim',
    '4'#1'safe_substitute'#1'${nobody}${a.b}'#1'${nobody}${a.b}',
    '13'#1'get_identifiers'#1'<what>@{a.b}'#1'ids'#2'a.b',
    '2'#1'safe_substitute'#1'<<-'#1'<<-',
    '4'#1'substitute'#1'$what'#1'ham',
    '2'#1'get_identifiers'#1'WHO<a>'#1'ids',
    '13'#1'safe_substitute'#1'@@i'#1'@i',
    '0'#1'substitute'#1'${1}'#1'!ValueError Invalid placeholder in stri' +
    'ng: line 1, col 1',
    '2'#1'is_valid'#1'&&a-b c.'#1'True',
    '9'#1'substitute'#1'# {a-b c}'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 2',
    '11'#1'substitute'#1'<12>'#226#130#172'{A}'#226#130#172'a.b'#226#130 +
    #172'{a}'#1'<12>capitalA1.bA1',
    '8'#1'safe_substitute'#1'<who><12>'#1'<who><12>',
    '7'#1'get_identifiers'#1'${who}a-b c'#1'ids'#2'who',
    '6'#1'safe_substitute'#1'${x_1}$$$<12>12<a>'#1'$who$$<12>12<a>',
    '5'#1'is_valid'#1'a-b c$$$ax_1'#1'True',
    '9'#1'is_valid'#1'{# ax_1# {a-b c}<a>'#1'False',
    '11'#1'safe_substitute'#1'<nobody>'#226#130#172'{a-b c}'#226#130#172 +
    'nobody'#1'<nobody>'#226#130#172'{a-b c}'#226#130#172'nobody',
    '9'#1'safe_substitute'#1'# # # '#1'# # ',
    '14'#1'substitute'#1'$1<A><a>'#1'$1capitalA1',
    '2'#1'is_valid'#1'nobody'#1'True',
    '0'#1'is_valid'#1'${a}${nobody}$'#228#184#128#1'False',
    '4'#1'substitute'#1'$$$'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 3',
    '0'#1'is_valid'#1'$i${x_1}'#1'True',
    '9'#1'safe_substitute'#1'# {x_1}what'#1'$whowhat',
    '4'#1'substitute'#1'${who}$'#195#164#195#182'$<A>'#1'!ValueError In' +
    'valid placeholder in string: line 1, col 7',
    '0'#1'substitute'#1'${a.b}<<$a-b cWHO'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 1',
    '11'#1'substitute'#1'12'#1'12',
    '5'#1'safe_substitute'#1'<A>$nobody${12}$1'#1'<A>$nobody${12}$1',
    '10'#1'substitute'#1'.*'#195#164#195#182'.*'#13#10'.*{i}'#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 2',
    '3'#1'substitute'#1'x_1$$$'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 6',
    '7'#1'get_identifiers'#1'$${${x_1}$'#195#164#195#182#1'ids'#2'x_1',
    '10'#1'substitute'#1'.*.*.*A.*x_1..*12'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 15',
    '9'#1'safe_substitute'#1'# who'#1'tim',
    '6'#1'get_identifiers'#1'${what}<i>$$'#1'ids'#2'what',
    '4'#1'is_valid'#1#228#184#128'x_1$'#195#164#195#182'$'#195#164#195#182 +
    #1'False',
    '9'#1'safe_substitute'#1'.# who.'#1'.tim.',
    '3'#1'substitute'#1'$'#195#164#195#182'${a}'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 1',
    '2'#1'get_identifiers'#1'&&12'#1'ids',
    '10'#1'is_valid'#1'.*nobodywhat.*a.b.*{a.b}'#1'False',
    '10'#1'is_valid'#1'a.b.*{12}.*{x_1}.*{what}'#1'False',
    '8'#1'is_valid'#1'what${'#195#164#195#182'}'#1'True',
    '2'#1'is_valid'#1#196#177'&&{a-b c}'#1'False',
    '4'#1'substitute'#1'${who}$$who'#194#133'${a}'#1'tim$who'#194#133'A' +
    '1',
    '7'#1'safe_substitute'#1'$nobodya-b c<<'#195#164#195#182'<1>'#1'$no' +
    'bodya-b c<<'#195#164#195#182'<1>',
    '1'#1'safe_substitute'#1'%A'#1'capital',
    '1'#1'get_identifiers'#1'<12>%WHO<1>'#1'ids'#2'WHO',
    '6'#1'substitute'#1'$nobody${who}${1}$x${x_1}'#1'!KeyError nobody',
    '12'#1'substitute'#1'-'#1'-',
    '0'#1'is_valid'#1'$i<i>'#1'True',
    '9'#1'substitute'#1'# a-b c# i'#1'A1-b ceye',
    '0'#1'substitute'#1'${A}${nobody}${who}${a.b}'#1'!KeyError nobody',
    '7'#1'substitute'#1'<WHO>$a-b c${'#195#164#195#182'}'#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 6',
    '10'#1'substitute'#1'who.*{what}.*a'#13#10'x_1'#1'whohamA1'#13#10'x' +
    '_1',
    '11'#1'is_valid'#1#226#130#172'{nobody}>>'#1'True',
    '10'#1'is_valid'#1'WHO.*{a}.*{nobody}12.*nobody'#1'True',
    '11'#1'get_identifiers'#1' }WHO'#1'ids',
    '5'#1'safe_substitute'#1'${x_1}$x'#1'$who$x',
    '7'#1'get_identifiers'#1'<>'#13#10#1'ids',
    '0'#1'substitute'#1'${a.b}$a.b$x_1i$'#195#164#195#182#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 1',
    '2'#1'substitute'#1'&&a.b<12>&&a-b c&&{WHO}&&who'#1'A1.b<12>A1-b cb' +
    'igtim',
    '13'#1'substitute'#1'@ia.b@who@{what}'#1'!KeyError ia.b',
    '5'#1'is_valid'#1'$A'#194#133#196#177'${12}$$$'#1'False',
    '1'#1'is_valid'#1'<'#195#164#195#182'>%WHO'#1'True',
    '14'#1'substitute'#1'<who>'#1'tim',
    '5'#1'is_valid'#1'${}'#1'False',
    '7'#1'safe_substitute'#1'$what'#194#133'${who}'#1'$what'#194#133'ti' +
    'm',
    '12'#1'substitute'#1'what{a}'#1'what{a}',
    '12'#1'safe_substitute'#1'<i>}'#1'<i>}',
    '3'#1'substitute'#1'${A}.${A}'#10#1'capital.capital'#10,
    '9'#1'get_identifiers'#1'# a-b c'#1'ids'#2'a',
    '1'#1'safe_substitute'#1'%%%%{nobody}-'#1'%%{nobody}-',
    '6'#1'substitute'#1'<a-b c>'#1'<a-b c>',
    '8'#1'is_valid'#1'${who}<12>$a$x_1'#1'True',
    '13'#1'substitute'#1#194#133'@{nobody}-@{WHO}'#1'!KeyError nobody',
    '14'#1'is_valid'#1'$who'#10'>>'#1'True',
    '12'#1'get_identifiers'#1#194#133#1'ids',
    '1'#1'safe_substitute'#1'<nobody>'#1'<nobody>',
    '2'#1'substitute'#1'<WHO>what&&a.b&&{1}'#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 16',
    '3'#1'safe_substitute'#1'$$$$<12>$a.b'#1'$$<12>A1.b',
    '1'#1'is_valid'#1'%nobody'#1'True',
    '10'#1'is_valid'#1'.*{a-b c}.*who'#194#133'>'#1'False',
    '3'#1'get_identifiers'#1'$12A'#1'ids',
    '13'#1'is_valid'#1'@{nobody}@{1}@{'#195#164#195#182'}@{a-b c}'#1'Fa' +
    'lse',
    '1'#1'is_valid'#1'%{i}%%i%who'#1'True',
    '10'#1'substitute'#1'.*{A}.*{'#195#164#195#182'}.*i{<A>'#1'!ValueEr' +
    'ror Invalid placeholder in string: line 1, col 7',
    '3'#1'substitute'#1'${a}${x_1}${WHO}'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 5',
    '0'#1'safe_substitute'#1'.${x_1}Awhat-'#1'.$whoAwhat-',
    '2'#1'substitute'#1'&&12&&&&{nobody}&&&&x_1'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 2',
    '10'#1'safe_substitute'#1'.*.*.*'#1'.*.*',
    '11'#1'substitute'#1#226#130#172'A'#226#130#172'{1}'#226#130#172'a-' +
    'b c'#1'capitaloneA1-b c',
    '5'#1'get_identifiers'#1'<nobody>$what}'#1'ids'#2'what',
    '12'#1'safe_substitute'#1'what1a-b cwhat'#1'what1a-b cwhat',
    '9'#1'substitute'#1'# WHO<nobody>12x_1'#1'big<nobody>12x_1',
    '6'#1'get_identifiers'#1'$x'#195#164#195#182#1'ids'#2'x',
    '14'#1'safe_substitute'#1'$x_1WHO ${a.b}what'#1'!ValueError Unrecog' +
    'nized named group in pattern',
    '13'#1'substitute'#1'@'#195#164#195#182#194#133'-@{a}'#1'!ValueErro' +
    'r Invalid placeholder in string: line 1, col 1',
    '6'#1'safe_substitute'#1'$a$$$${what} $$'#1'A1$${what} $',
    '4'#1'is_valid'#1'$i'#1'True',
    '6'#1'safe_substitute'#1'$WHO$'#195#164#195#182'$'#195#164#195#182'>' +
    '$WHO'#1'big$'#195#164#195#182'$'#195#164#195#182'>big',
    '7'#1'get_identifiers'#1'$what$12'#194#133'$$-'#1'ids'#2'12',
    '8'#1'get_identifiers'#1'${i}${12}'#1'!ValueError Unrecognized name' +
    'd group in pattern',
    '10'#1'substitute'#1'.*{who}A'#1'timA',
    '1'#1'get_identifiers'#1'%a%%%1%a%a-b c'#1'ids'#2'a',
    '1'#1'substitute'#1'<who>}'#1'<who>}',
    '3'#1'safe_substitute'#1'$a-b c$$'#1'A1-b c$',
    '4'#1'substitute'#1'$'#195#164#195#182'$who$A$$$<a.b>'#1'!ValueErro' +
    'r Invalid placeholder in string: line 1, col 1',
    '9'#1'is_valid'#1'nobody# {i}# '#194#133'# nobody'#1'False',
    '14'#1'safe_substitute'#1'${12}${}a$12'#1'${12}${}a$12',
    '14'#1'substitute'#1'$12who${x_1}$who'#1'$12who${x_1}$who',
    '11'#1'safe_substitute'#1'<12>'#226#130#172'{a}'#226#130#172'1'#226 +
    #130#172'a<<'#1'<12>A1oneA1<<',
    '14'#1'substitute'#1'${a.b}${1}$i'#1'${a.b}${1}$i',
    '13'#1'substitute'#1'@{A}'#228#184#128'@@@'#195#164#195#182#1'!Valu' +
    'eError Invalid placeholder in string: line 1, col 7',
    '4'#1'get_identifiers'#1'nobody$who$12$WHO'#1'ids'#2'who',
    '13'#1'is_valid'#1'nobody'#1'True',
    '4'#1'get_identifiers'#1'$'#195#164#195#182'${12}'#10'${what}${a-b ' +
    'c}'#1'ids'#2'what',
    '3'#1'substitute'#1'${12}${A}<A>${'#195#164#195#182'}$nobody'#1'!Va' +
    'lueError Invalid placeholder in string: line 1, col 1',
    '6'#1'substitute'#1'$a.b'#1'A1.b',
    '12'#1'safe_substitute'#1'a1{A}i<nobody>'#1'a1capitali<nobody>',
    '13'#1'substitute'#1'@'#195#164#195#182'$x}'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 1',
    '5'#1'is_valid'#1'>${}>$'#195#164#195#182'$x_1'#1'False',
    '2'#1'safe_substitute'#1'&&WHO&&i&&a'#1'bigeyeA1',
    '2'#1'substitute'#1'&&{A}&&{x_1}&&i&&who&&{}'#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 22',
    '7'#1'safe_substitute'#1'<a-b c><.'#1'<a-b c><.',
    '5'#1'substitute'#1'$${a-b c}${who}}a.b'#1'${a-b c}tim}a.b',
    '10'#1'is_valid'#1'.*{a-b c}.*.*.*.*i.*.*.*.*'#1'False',
    '11'#1'substitute'#1#226#130#172'who'#226#130#172#1'!ValueError Inv' +
    'alid placeholder in string: line 1, col 5',
    '7'#1'substitute'#1'i${12}$i$$'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 7',
    '5'#1'substitute'#1'${a-b c}$i$a$$$<a>'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 1',
    '6'#1'is_valid'#1'<${a}'#1'True',
    '1'#1'is_valid'#1'%who'#1'True',
    '4'#1'substitute'#1'$$$$$$12'#1'$$$12',
    '10'#1'substitute'#1'.*'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 2',
    '9'#1'substitute'#1'# '#195#164#195#182'anobody'#1'!ValueError Inva' +
    'lid placeholder in string: line 1, col 2',
    '11'#1'get_identifiers'#1#226#130#172'{1}'#1'ids'#2'1',
    '11'#1'substitute'#1#226#130#172'nobody'#1'!KeyError nobody',
    '12'#1'get_identifiers'#1'A{12}'#1'ids'#2'A',
    '4'#1'is_valid'#1'${nobody}$$${A}'#10#1'False',
    '8'#1'substitute'#1'$12${}$$'#1'!ValueError Unrecognized named grou' +
    'p in pattern',
    '6'#1'substitute'#1'>${x_1}'#1'>$who',
    '9'#1'substitute'#1'# {a.b}# A# {a}'#1'!ValueError Invalid placehol' +
    'der in string: line 1, col 2',
    '3'#1'substitute'#1'x_1${a.b}<x_1>}1'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 4',
    '8'#1'safe_substitute'#1'nobody$'#1'!ValueError Unrecognized named ' +
    'group in pattern',
    '7'#1'get_identifiers'#1'-$nobody$a.b<a>'#1'ids',
    '11'#1'substitute'#1#226#130#172'{'#195#164#195#182'}1'#1'umlaut1',
    '9'#1'substitute'#1'<what><1><a.b># {1}'#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 16',
    '3'#1'safe_substitute'#1'${'#195#164#195#182'}$i$i'#1'${'#195#164#195 +
    #182'}eyeeye',
    '12'#1'is_valid'#1'<a.b>'#196#177#1'True',
    '11'#1'is_valid'#1#226#130#172'nobody$x<a>A}'#1'True',
    '11'#1'is_valid'#1#226#130#172'{12} '#226#130#172'a>'#1'True',
    '10'#1'safe_substitute'#1'WHO.*{'#195#164#195#182'}'#1'WHO.*{'#195#164 +
    #195#182'}',
    '1'#1'substitute'#1#194#133#1#194#133,
    '11'#1'get_identifiers'#1#226#130#172'{what}'#226#130#172'{WHO}<i>'#1 +
    'ids'#2'what'#2'WHO',
    '1'#1'is_valid'#1'<a>%a-b c%a'#1'True',
    '8'#1'substitute'#1#226#128#168#1#226#128#168,
    '7'#1'safe_substitute'#1'${}'#1'${}',
    '14'#1'get_identifiers'#1'${a}'#10'$xx_1${A}'#1'!ValueError Unrecog' +
    'nized named group in pattern',
    '8'#1'is_valid'#1'i$nobody$$'#1'True',
    '7'#1'is_valid'#1'${A}'#1'True',
    '5'#1'safe_substitute'#1'${a-b c}>>${a-b c}'#1'${a-b c}>>${a-b c}',
    '14'#1'substitute'#1' -$'#195#164#195#182'1'#1' -$'#195#164#195#182 +
    '1',
    '11'#1'is_valid'#1#226#130#172'a.b.'#228#184#128#1'True',
    '10'#1'substitute'#1'who'#1'who',
    '1'#1'substitute'#1'x_1WHO'#10#1'x_1WHO'#10,
    '13'#1'is_valid'#1'@WHO@@@@@@@'#1'False',
    '0'#1'substitute'#1'$a-b c$what$xa.b'#1'!KeyError xa',
    '1'#1'get_identifiers'#1'<nobody>%{nobody}%%%x_1%A'#1'ids'#2'nobody' +
    #2'x_1'#2'A',
    '13'#1'get_identifiers'#1'@'#1'ids',
    '11'#1'is_valid'#1#226#130#172'1>>'#1'True',
    '4'#1'safe_substitute'#1#194#133'a.b${a}'#1#194#133'a.bA1',
    '1'#1'substitute'#1'%a.b%%<WHO><a.b>%who'#1'A1.b%<WHO><a.b>tim',
    '6'#1'substitute'#1'<<$1who$a'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 3',
    '12'#1'substitute'#1'{what}<a-b c>aa-b c'#195#164#195#182#1'{what}<' +
    'a-b c>aa-b c'#195#164#195#182,
    '11'#1'get_identifiers'#1#226#130#172'{12}'#1'ids'#2'12',
    '7'#1'substitute'#1'${a-b c}'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '0'#1'safe_substitute'#1'${WHO}1$'#1'big1$',
    '2'#1'substitute'#1'&&{a-b c}&&a-b c&&WHO'#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 2',
    '3'#1'substitute'#1#13#10'$nobody$$$'#195#164#195#182'$'#1'!KeyErro' +
    'r nobody',
    '0'#1'safe_substitute'#1'12A'#1'12A',
    '1'#1'substitute'#1'%who%{WHO}'#1'timbig',
    '11'#1'substitute'#1'Aa'#226#130#172'Aa<>'#1'!KeyError Aa',
    '14'#1'safe_substitute'#1'$who$12'#1'$who$12',
    '12'#1'substitute'#1'1a.b-a<'#1'1a.b-a<',
    '8'#1'get_identifiers'#1'<<x_1>${1}'#1'!ValueError Unrecognized nam' +
    'ed group in pattern',
    '13'#1'is_valid'#1'@{a.b}<a>@x_1@1'#1'False',
    '2'#1'is_valid'#1'&&WHO&&{A}&&&&{x_1}'#1'True',
    '12'#1'is_valid'#1'x_1'#1'True',
    '10'#1'safe_substitute'#1'1WHO.*nobody'#1'1WHO.*nobody',
    '4'#1'substitute'#1'<'#195#164#195#182'>$a-b c$A'#1'!ValueError Inv' +
    'alid placeholder in string: line 1, col 11',
    '5'#1'is_valid'#1'<'#1'True',
    '10'#1'is_valid'#1'.*{a-b c}'#1'False',
    '13'#1'substitute'#1'@{i}'#1'eye',
    '1'#1'safe_substitute'#1'%12'#1'%12',
    '10'#1'substitute'#1'.*.*.*.*.*'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 10',
    '7'#1'substitute'#1'$nobody$nobodyWHO'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 1',
    '10'#1'substitute'#1'what.*12'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 6',
    '11'#1'get_identifiers'#1#226#130#172#1'ids',
    '4'#1'is_valid'#1'$$$a$WHO$'#1'False',
    '4'#1'is_valid'#1'$${1}'#1'True',
    '14'#1'substitute'#1'${a.b}'#1'${a.b}',
    '1'#1'safe_substitute'#1'>>'#1'>>',
    '10'#1'substitute'#1'.*{12}.*i.*{nobody}.*a-b c'#1'!ValueError Inva' +
    'lid placeholder in string: line 1, col 2',
    '3'#1'substitute'#1#194#133'>${i}${'#195#164#195#182'}'#1'!ValueErr' +
    'or Invalid placeholder in string: line 2, col 6',
    '2'#1'safe_substitute'#1'{&&what'#1'{ham',
    '7'#1'get_identifiers'#1'<what>$$$'#1'ids',
    '14'#1'substitute'#1'<what>$i$$$$'#195#164#195#182#1'ham$i$$'#195#164 +
    #195#182,
    '9'#1'substitute'#1'# # # {nobody}<A><<}'#1'!KeyError nobody',
    '3'#1'is_valid'#1'$'#195#164#195#182#1'False',
    '12'#1'get_identifiers'#1' '#1'ids',
    '4'#1'get_identifiers'#1#228#184#128'$$><A>$i'#1'ids'#2'i',
    '13'#1'substitute'#1'<what>a-b c'#1'<what>a-b c',
    '5'#1'substitute'#1'${'#195#164#195#182'}nobodyx_1$$who'#1'!ValueEr' +
    'ror Invalid placeholder in string: line 1, col 1',
    '3'#1'substitute'#1'who${1}'#1'!ValueError Invalid placeholder in s' +
    'tring: line 1, col 4',
    '6'#1'is_valid'#1'><x_1>$i'#1'True',
    '12'#1'is_valid'#1'<what>'#13#10'WHOwho'#1'True',
    '0'#1'safe_substitute'#1'$a-b c'#1'A1-b c',
    '8'#1'get_identifiers'#1#13#10'-'#1'ids',
    '5'#1'is_valid'#1'A$a.b$i$$'#1'True',
    '10'#1'is_valid'#1'}.*{12}.*'#195#164#195#182'.*A.*'#1'False',
    '1'#1'is_valid'#1'%A%{nobody}'#226#128#168'%'#1'False',
    '5'#1'get_identifiers'#1'$WHO'#194#133'$$$a.b${12}'#1'ids'#2'WHO'#2 +
    'a.b',
    '14'#1'is_valid'#1'<'#195#164#195#182'>>>$12'#1'True',
    '7'#1'substitute'#1'a-b c${i}$Ai$A'#1'!ValueError Invalid placehold' +
    'er in string: line 1, col 10',
    '10'#1'substitute'#1'.*'#195#164#195#182'.*.*'#1'!ValueError Invali' +
    'd placeholder in string: line 1, col 2',
    '3'#1'substitute'#1'1'#1'1',
    '3'#1'safe_substitute'#1'<${}$'#195#164#195#182#1'<${}$'#195#164#195 +
    #182,
    '8'#1'is_valid'#1'<a-b c><x_1>'#10#1'True',
    '3'#1'substitute'#1'<A>${'#195#164#195#182'}who$$A'#1'!ValueError I' +
    'nvalid placeholder in string: line 1, col 4',
    '12'#1'substitute'#1'Awho.1{x_1}'#1'capitalwho.1{x_1}',
    '12'#1'is_valid'#1'WHO'#1'True',
    '13'#1'get_identifiers'#1'12>@x_1'#13#10#196#177#1'ids'#2'x_1',
    '11'#1'is_valid'#1'-x_1'#226#130#172#195#164#195#182#226#130#172'{x' +
    '_1}'#1'True',
    '12'#1'is_valid'#1'<<'#1'True',
    '7'#1'is_valid'#1'$x_1${12}'#1'False',
    '4'#1'is_valid'#1'i$$12'#1'True',
    '6'#1'safe_substitute'#1'<a>$$a.b'#1'<a>$a.b',
    '10'#1'get_identifiers'#1'.*.*.*.*what'#1'ids',
    '0'#1'is_valid'#1'nobody.${who}'#1'True',
    '7'#1'substitute'#1'$WHO'#1'!ValueError Invalid placeholder in stri' +
    'ng: line 1, col 1',
    '3'#1'substitute'#1#10' $'#1'!ValueError Invalid placeholder in str' +
    'ing: line 2, col 2',
    '8'#1'safe_substitute'#1'$1$A<<${nobody}$$'#1'!ValueError Unrecogni' +
    'zed named group in pattern',
    '12'#1'safe_substitute'#1'a-b c{WHO}'#1'a-b c{WHO}',
    '6'#1'substitute'#1'{'#1'{',
    '11'#1'substitute'#1#226#130#172'x_1'#226#130#172#226#130#172#226#130 +
    #172#1'!ValueError Invalid placeholder in string: line 1, col 7',
    '11'#1'is_valid'#1'<<'#1'True',
    '10'#1'substitute'#1'.*{a.b}.*A'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 2',
    '8'#1'safe_substitute'#1'${a-b c}<$who${nobody}$A'#1'!ValueError Un' +
    'recognized named group in pattern',
    '8'#1'substitute'#1'x_1$whowhat$a'#1'!KeyError whowhat',
    '13'#1'safe_substitute'#1'@'#195#164#195#182'nobody@'#226#128#168#1 +
    '@'#195#164#195#182'nobody@'#226#128#168,
    '6'#1'is_valid'#1'>>$A$x{${WHO}'#1'True',
    '2'#1'get_identifiers'#1#196#177'&&&&&&'#194#133'&&i'#1'ids'#2'i',
    '7'#1'substitute'#1'$i$'#195#164#195#182'>>'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 1',
    '9'#1'get_identifiers'#1'# nobody# # {who}# {WHO}# {i}'#1'ids'#2'no' +
    'body'#2'WHO'#2'i',
    '5'#1'safe_substitute'#1'12${nobody}$x_1'#196#177#1'12${nobody}$x_1' +
    #196#177,
    '2'#1'substitute'#1'x_1}'#1'x_1}',
    '12'#1'substitute'#1'WHO{a-b c}ia-b c'#1'!KeyError W',
    '2'#1'substitute'#1'&&&&&&{'#195#164#195#182'}'#1'!ValueError Inval' +
    'id placeholder in string: line 1, col 6',
    '3'#1'get_identifiers'#1'$$$'#1'ids',
    '9'#1'get_identifiers'#1'what'#1'ids',
    '6'#1'substitute'#1'<a-b c><WHO><who>$$$$i'#1'<a-b c><WHO><who>$$i',
    '11'#1'is_valid'#1'$x'#226#130#172'A'#226#130#172#226#130#172#1'Tru' +
    'e',
    '1'#1'get_identifiers'#1'%WHO%{'#195#164#195#182'}%{WHO}'#1'ids'#2'W' +
    'HO',
    '14'#1'is_valid'#1#10#1'True',
    '4'#1'get_identifiers'#1'<a-b c>${nobody}i$A$$'#1'ids'#2'nobody',
    '7'#1'safe_substitute'#1'$12${'#195#164#195#182'}$'#195#164#195#182 +
    #1'dozenumlaut$'#195#164#195#182,
    '6'#1'substitute'#1'$'#195#164#195#182'$12$'#195#164#195#182'$x_1}'#1 +
    '!ValueError Invalid placeholder in string: line 1, col 1',
    '7'#1'is_valid'#1#194#133'$'#195#164#195#182#1'False',
    '7'#1'get_identifiers'#1'a'#1'ids',
    '9'#1'substitute'#1'<nobody># nobody<nobody># x_1'#1'!KeyError nobo' +
    'dy',
    '5'#1'substitute'#1'WHO-<a.b><i>${who}'#1'WHO-<a.b><i>tim',
    '14'#1'safe_substitute'#1'$$$who<a-b c>'#1'$$who<a-b c>',
    '13'#1'substitute'#1'{'#1'{',
    '4'#1'is_valid'#1'$$a-b cA$$$<a-b c>'#1'False',
    '14'#1'get_identifiers'#1'${1}'#1'ids',
    '9'#1'substitute'#1#10#1#10,
    '1'#1'substitute'#1'a.b%{a}%A%%'#1'a.bA1capital%',
    '12'#1'get_identifiers'#1'{x_1}{'#195#164#195#182'}'#1'ids',
    '7'#1'safe_substitute'#1'<a.b>a-b c'#13#10'$x'#1'<a.b>a-b c'#13#10'$' +
    'x',
    '1'#1'safe_substitute'#1'<a>%{a.b}'#1'<a>%{a.b}',
    '13'#1'safe_substitute'#1'@@what@@@<a.b>@a-b c'#1'@what@@<a.b>A1-b ' +
    'c',
    '3'#1'get_identifiers'#1'whata<WHO>'#1'ids',
    '3'#1'substitute'#1'a-b c'#1'a-b c',
    '10'#1'substitute'#1'.*1.*{who}'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 2',
    '4'#1'get_identifiers'#1'$a1'#1'ids'#2'a',
    '4'#1'is_valid'#1'${i}$'#195#164#195#182'$A'#1'False',
    '5'#1'get_identifiers'#1'<${}$who'#1'ids'#2'who',
    '1'#1'get_identifiers'#1'<%'#1'ids',
    '12'#1'substitute'#1'<what>a{A}'#1'<what>acapital',
    '9'#1'safe_substitute'#1'# WHOnobody<'#195#164#195#182'>nobody# 12'#1 +
    '# WHOnobody<'#195#164#195#182'>nobody# 12',
    '9'#1'get_identifiers'#1'# {WHO}# {WHO}# # {1}'#1'ids'#2'WHO',
    '6'#1'substitute'#1'}${}${what}'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 2',
    '2'#1'get_identifiers'#1'&&&&&&x_1&&'#1'ids'#2'x_1',
    '12'#1'is_valid'#1'<who>'#1'True',
    '11'#1'substitute'#1#226#130#172'{12}.'#226#130#172'what'#1'dozen.h' +
    'am',
    '5'#1'get_identifiers'#1'${i}$nobodyA$'#195#164#195#182#1'ids'#2'i'#2 +
    'nobodyA',
    '8'#1'is_valid'#1'$${WHO}-${'#195#164#195#182'}$a-b c'#1'True',
    '9'#1'substitute'#1'nobody<12># {12}'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 12',
    '7'#1'get_identifiers'#1'$1${i}$a-b c>>'#1'ids'#2'1'#2'i',
    '3'#1'substitute'#1'$x_1$who${x_1}'#1'!KeyError x',
    '10'#1'safe_substitute'#1#194#133'a-b c.*a-b c.*x_1'#1#194#133'a-b ' +
    'cA1-b c$who',
    '14'#1'safe_substitute'#1#10'<A>$a12'#1#10'capital$a12',
    '13'#1'is_valid'#1'a@what@1<who>'#1'False',
    '3'#1'safe_substitute'#1'$'#1'$',
    '7'#1'safe_substitute'#1'$WHO'#1'$WHO',
    '6'#1'safe_substitute'#1'>'#1'>',
    '1'#1'substitute'#1'%'#195#164#195#182'%a-b c%{1}<12>%{who}'#1'!Val' +
    'ueError Invalid placeholder in string: line 1, col 1',
    '1'#1'is_valid'#1'i%<a>'#1'False',
    '5'#1'substitute'#1'${}$1a.b'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '11'#1'substitute'#1#226#130#172'{who}'#1'tim',
    '0'#1'safe_substitute'#1'what$'#1'what$',
    '14'#1'get_identifiers'#1'$nobody$A${'#195#164#195#182'}$$'#1'ids',
    '4'#1'substitute'#1'$nobody'#1'!KeyError nobody',
    '1'#1'safe_substitute'#1'<12>'#1'<12>',
    '9'#1'is_valid'#1#226#128#168'# x_1# {WHO}'#1'True',
    '6'#1'is_valid'#1'${x_1}${x_1}'#1'True',
    '9'#1'safe_substitute'#1'nobody# {A}# nobody# a-b c'#1'nobodycapita' +
    'l# nobodyA1-b c',
    '4'#1'substitute'#1'$A'#13#10'$who$nobody'#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 1',
    '0'#1'get_identifiers'#1'a-b c$A'#196#177'$what '#1'ids'#2'A'#2'wha' +
    't',
    '8'#1'substitute'#1'12$1'#1'!ValueError Unrecognized named group in' +
    ' pattern',
    '11'#1'get_identifiers'#1#226#130#172#226#130#172'{i}<'#226#130#172 +
    '{a}'#1'ids'#2'a',
    '2'#1'get_identifiers'#1'A>&&A&&i'#1'ids'#2'A'#2'i',
    '9'#1'is_valid'#1'what# i# {who}'#1'True',
    '14'#1'get_identifiers'#1'$1$nobody${12}'#1'ids',
    '2'#1'substitute'#1'< &&{12}<>&&{a.b}'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 4',
    '7'#1'substitute'#1'$a-b c'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 1',
    '5'#1'substitute'#1'$WHO'#1'big',
    '0'#1'safe_substitute'#1'$a.b$'#195#164#195#182#1'A1.b$'#195#164#195 +
    #182,
    '9'#1'is_valid'#1'# 1# {a.b}># x_1 '#1'False',
    '6'#1'safe_substitute'#1'$$a.b$$<i>'#1'$a.b$<i>',
    '11'#1'substitute'#1'}'#226#130#172#226#130#172#226#130#172'i'#226#130 +
    #172'{12}'#1'}'#226#130#172'eyedozen',
    '11'#1'substitute'#1#226#130#172#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 1',
    '11'#1'get_identifiers'#1#226#130#172'{who}aa.b'#226#130#172#1'ids'#2 +
    'who',
    '2'#1'is_valid'#1'&&WHO'#1'True',
    '11'#1'is_valid'#1#226#130#172'a-b c'#1'True',
    '5'#1'substitute'#1'${x_1}'#1'$who',
    '5'#1'substitute'#1'${x_1}$x_1$A'#1'$who$whocapital',
    '0'#1'get_identifiers'#1'12'#1'ids',
    '0'#1'substitute'#1'WHO$'#1'!ValueError Invalid placeholder in stri' +
    'ng: line 1, col 4',
    '3'#1'is_valid'#1'<1>'#1'True',
    '13'#1'substitute'#1'$x@'#195#164#195#182'1@a.b@{}'#1'!ValueError I' +
    'nvalid placeholder in string: line 1, col 2',
    '3'#1'substitute'#1'${a.b}1$$$'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 1',
    '2'#1'safe_substitute'#1#13#10#1#13#10,
    '13'#1'get_identifiers'#1'@'#1'ids',
    '3'#1'safe_substitute'#1'$what<1>'#195#164#195#182'$$$$'#1'ham<1>'#195 +
    #164#195#182'$$',
    '6'#1'get_identifiers'#1#13#10'a.b<nobody>$'#195#164#195#182#1'ids',
    '14'#1'safe_substitute'#1'$who$$x_1$$'#1'$who$x_1$',
    '10'#1'safe_substitute'#1'.*x_1'#196#177#1'$who'#196#177,
    '11'#1'substitute'#1#226#130#172'a-b c'#226#130#172'{'#195#164#195#182 +
    '}'#226#130#172'{nobody}'#226#130#172'a-b c'#1'!KeyError nobody',
    '14'#1'safe_substitute'#1'<$a'#1'<$a',
    '13'#1'is_valid'#1'@a-b c'#1'True',
    '12'#1'substitute'#1'<<'#1'<<',
    '4'#1'safe_substitute'#1'$a-b c$i$$'#1'A1-b ceye$',
    '12'#1'substitute'#1'{}what'#1'{}what',
    '9'#1'substitute'#1'<<# {'#195#164#195#182'}'#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 4',
    '0'#1'substitute'#1'${i}$$nobody$12${who}'#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 13',
    '7'#1'safe_substitute'#1'$121$nobody$x_1'#1'$121$nobody$x_1',
    '14'#1'get_identifiers'#1'1$what$'#195#164#195#182'$who'#1'ids',
    '13'#1'substitute'#1'<x_1>'#1'<x_1>',
    '1'#1'is_valid'#1'%x_1a.b%{1}%{}'#1'False',
    '0'#1'substitute'#1'$$${a-b c}WHO$who'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 3',
    '4'#1'substitute'#1'$a'#13#10'$'#1'!ValueError Invalid placeholder ' +
    'in string: line 2, col 1',
    '6'#1'substitute'#1#1,
    '12'#1'get_identifiers'#1'whoa.bx_1'#1'ids',
    '0'#1'get_identifiers'#1'${a-b c}$a'#1'ids'#2'a',
    '4'#1'is_valid'#1'<i>$1<WHO>'#1'False',
    '11'#1'safe_substitute'#1#226#130#172'12'#226#130#172'a-b c'#195#164 +
    #195#182#226#130#172#1'dozenA1-b c'#195#164#195#182#226#130#172,
    '11'#1'get_identifiers'#1#226#130#172'{12}'#226#130#172'{what}'#226 +
    #130#172'nobody'#226#130#172'{x_1}'#1'ids'#2'12'#2'what'#2'nobody'#2 +
    'x_1',
    '6'#1'substitute'#1'${what}a${a}$x_1$i'#1'hamaA1$whoeye',
    '8'#1'substitute'#1'{$WHO$$'#1'{big$',
    '9'#1'substitute'#1'# '#228#184#128'who.'#1'!ValueError Invalid pla' +
    'ceholder in string: line 1, col 2',
    '14'#1'substitute'#1'$nobody$a-b c{$$$'#1'$nobody$a-b c{$$',
    '5'#1'is_valid'#1'$a.b$a.b'#196#177'$what$who'#1'True',
    '5'#1'is_valid'#1'$$$a-b c${x_1}'#196#177'a-b c'#1'True',
    '3'#1'substitute'#1'{$i<>'#10#1'{eye<>'#10,
    '4'#1'substitute'#1'$what$i{'#226#128#168#1'hameye{'#226#128#168,
    '1'#1'substitute'#1'%{nobody}>%a-b c'#1'!KeyError nobody',
    '4'#1'substitute'#1' $WHO<<$'#195#164#195#182#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 2',
    '4'#1'substitute'#1'${12}'#1'!ValueError Invalid placeholder in str' +
    'ing: line 1, col 1',
    '13'#1'safe_substitute'#1'@{what}<x_1>'#1'ham<x_1>',
    '5'#1'substitute'#1'${a.b}<<A'#226#128#168#1'dots<<A'#226#128#168,
    '5'#1'is_valid'#1'<1>{WHO${a}$$$'#1'False',
    '5'#1'is_valid'#1'${a}<a.b>$a.b-$'#1'False',
    '4'#1'safe_substitute'#1'<nobody>${A}$A'#1'<nobody>${A}$A',
    '5'#1'safe_substitute'#1'$i$$${1}'#1'eye$${1}',
    '1'#1'get_identifiers'#1'%who'#195#164#195#182'%A%{what}'#1'ids'#2'w' +
    'ho'#2'A'#2'what',
    '3'#1'substitute'#1'${who}'#13#10'1'#1'tim'#13#10'1',
    '4'#1'substitute'#1'{$x'#1'!KeyError x',
    '13'#1'substitute'#1'>>@'#195#164#195#182'.@@@'#1'!ValueError Inval' +
    'id placeholder in string: line 1, col 2',
    '1'#1'is_valid'#1'what%who%1%{1}'#1'False',
    '10'#1'get_identifiers'#1'.*.*.*{i}'#1'ids'#2'i',
    '3'#1'substitute'#1'$whata.b$a.b$$$'#195#164#195#182#1'!KeyError wh' +
    'ata',
    '1'#1'is_valid'#1'<'#195#164#195#182'>%{a}'#1'True',
    '5'#1'substitute'#1'<who><A><x_1>${a}'#1'<who><A><x_1>A1',
    '14'#1'get_identifiers'#1'<who>$A'#1'ids'#2'who',
    '8'#1'safe_substitute'#1'${1}$a.b$WHO${a.b}'#1'!ValueError Unrecogn' +
    'ized named group in pattern',
    '6'#1'safe_substitute'#1'$'#195#164#195#182'$$a-b c$A$x'#1'$'#195#164 +
    #195#182'$a-b ccapital$x',
    '2'#1'substitute'#1'a&&{a.b}'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 3',
    '10'#1'safe_substitute'#1'1.*.*.*a-b c.*{a}'#1'1.*A1-b cA1',
    '12'#1'is_valid'#1'{who}{1}Ai'#1'True',
    '6'#1'is_valid'#1'$A$nobody'#1'True',
    '4'#1'get_identifiers'#1'what.$'#1'ids',
    '12'#1'safe_substitute'#1#196#177'x_1{WHO}i'#1#196#177'x_1{WHO}i',
    '11'#1'safe_substitute'#1#226#130#172'A<12>'#10'<i>'#1'capital<12>'#10 +
    '<i>',
    '10'#1'safe_substitute'#1'.*{i}.*what.*{a-b c}.*nobody'#1'eyeham.*{' +
    'a-b c}.*nobody',
    '14'#1'safe_substitute'#1'}'#1'}',
    '9'#1'get_identifiers'#1'># who# .# '#1'ids'#2'who',
    '11'#1'substitute'#1#226#130#172'{a-b c} '#226#130#172'i'#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 1',
    '6'#1'substitute'#1#226#128#168'${1}<1>${who}'#1'!ValueError Invali' +
    'd placeholder in string: line 2, col 1',
    '4'#1'is_valid'#1'${}'#13#10'${12}'#1'False',
    '7'#1'substitute'#1'$whata-b c'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 1',
    '9'#1'substitute'#1'# 12# 1'#1'!ValueError Invalid placeholder in s' +
    'tring: line 1, col 2',
    '10'#1'safe_substitute'#1'.*1>'#10'<a-b c>'#1'.*1>'#10'<a-b c>',
    '13'#1'substitute'#1'a.b'#1'a.b',
    '11'#1'substitute'#1'<nobody>'#1'<nobody>',
    '13'#1'safe_substitute'#1'@a-b c'#196#177'@@1'#1'A1-b c'#196#177'@1',
    '1'#1'get_identifiers'#1'%a.b%{'#195#164#195#182'}%-'#1'ids'#2'a',
    '6'#1'is_valid'#1'${a}1<who><a-b c>'#1'True',
    '6'#1'get_identifiers'#1'<WHO>'#1'ids',
    '1'#1'substitute'#1'<x_1>'#1'<x_1>',
    '3'#1'get_identifiers'#1'<a>$$$A'#1'ids'#2'A',
    '2'#1'substitute'#1'&&who&&a'#1'timA1',
    '9'#1'get_identifiers'#1'# {}# a-b c# # '#1'ids'#2'a',
    '3'#1'substitute'#1'$a.b$WHO$x_1WHO$1'#1'!KeyError x',
    '5'#1'get_identifiers'#1'$$$${'#195#164#195#182'}$1'#1'ids',
    '1'#1'get_identifiers'#1'x_1%%%'#1'ids',
    '12'#1'substitute'#1'i{'#195#164#195#182'}'#1'i{'#195#164#195#182'}',
    '10'#1'safe_substitute'#1'.*{who}.*A'#1'timcapital',
    '10'#1'safe_substitute'#1#194#133'.*.*what'#13#10'<A>'#1#194#133'.*' +
    'what'#13#10'<A>',
    '14'#1'substitute'#1'<a>$$$'#1'A1$$',
    '9'#1'safe_substitute'#1'# WHO# # a-b c'#1'big# a-b c',
    '0'#1'substitute'#1'<1>$'#195#164#195#182'$'#195#164#195#182#1'!Val' +
    'ueError Invalid placeholder in string: line 1, col 4',
    '7'#1'safe_substitute'#1'>$${what}whatnobody'#1'>${what}whatnobody',
    '10'#1'substitute'#1'x_1.*a-b c.*'#1'!ValueError Invalid placeholde' +
    'r in string: line 1, col 12',
    '0'#1'is_valid'#1'${x_1}A$'#195#164#195#182'$'#1'False',
    '8'#1'safe_substitute'#1'$what$x$who'#1'ham$xtim',
    '12'#1'substitute'#1#195#164#195#182#13#10'<WHO>{a-b c}'#1'!KeyErro' +
    'r W',
    '1'#1'safe_substitute'#1'1%{i} '#1'1eye ',
    '13'#1'substitute'#1'WHO@x_1@{x_1}@{'#195#164#195#182'}'#1'!ValueEr' +
    'ror Invalid placeholder in string: line 1, col 13',
    '3'#1'substitute'#1'<12>$1${12}${who}'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 5',
    '2'#1'substitute'#1'&&who&&{a-b c}&&{i}'#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 7',
    '2'#1'get_identifiers'#1'<what>'#1'ids',
    '1'#1'substitute'#1'<WHO>'#194#133'a-b c'#1'<WHO>'#194#133'a-b c',
    '11'#1'substitute'#1'$x'#226#130#172'WHO'#1'$xbig',
    '4'#1'is_valid'#1'i'#1'True',
    '8'#1'is_valid'#1'$i$iA'#1'True',
    '7'#1'safe_substitute'#1'< <who>${A}'#13#10#1'< <who>capital'#13#10,
    '5'#1'substitute'#1'${a-b c}$a.b$<<-'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 1',
    '9'#1'substitute'#1'# {a}# 12# nobody'#228#184#128#1'!ValueError In' +
    'valid placeholder in string: line 1, col 7',
    '10'#1'get_identifiers'#1'.*WHO'#1'ids'#2'WHO',
    '1'#1'substitute'#1'%%%%%WHO.'#1'%%big.',
    '14'#1'substitute'#1'${x_1}<a.b>$'#195#164#195#182'{'#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 6',
    '10'#1'substitute'#1'a.b'#1'a.b',
    '1'#1'substitute'#1'x_1%a%%%'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 8',
    '12'#1'substitute'#1'<A><who><nobody>'#1'<capital><who><nobody>',
    '9'#1'substitute'#1'<who> '#10#1'<who> '#10,
    '12'#1'substitute'#1'nobody<>nobodyA12'#1'nobody<>nobodycapital12',
    '10'#1'is_valid'#1'.*i.*{1}.*'#1'False',
    '14'#1'substitute'#1'${what}${a}'#1'${what}${a}',
    '9'#1'substitute'#1'12# nobody# {a-b c}'#1'!KeyError nobody',
    '0'#1'substitute'#1'${}'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 1',
    '12'#1'safe_substitute'#1#194#133'x_1'#1#194#133'x_1',
    '3'#1'substitute'#1'${who}$1'#195#164#195#182#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 7',
    '7'#1'get_identifiers'#1'$who$whatnobody'#1'ids',
    '10'#1'safe_substitute'#1#13#10'.*x_1>.*nobody.*12'#1#13#10'$who>.*' +
    'nobody.*12',
    '11'#1'safe_substitute'#1#226#130#172'1what<a>'#1#226#130#172'1what' +
    '<a>',
    '12'#1'safe_substitute'#1'{who}'#228#184#128'i'#13#10'<WHO>'#1'{who' +
    '}'#228#184#128'i'#13#10'<WHO>',
    '14'#1'substitute'#1'$a.b$a-b c$'#195#164#195#182'$nobody>>'#1'$a.b' +
    '$a-b c$'#195#164#195#182'$nobody>>',
    '5'#1'get_identifiers'#1'<x_1>whonobody<>'#1'ids',
    '1'#1'get_identifiers'#1'%12%{'#195#164#195#182'}%{nobody}'#1'ids'#2 +
    'nobody',
    '5'#1'get_identifiers'#1'nobody'#1'ids',
    '8'#1'is_valid'#1'12who'#1'True',
    '5'#1'is_valid'#1'$$<i>'#1'True',
    '9'#1'safe_substitute'#1'$x# '#194#133'# '#1'$x# '#194#133'# ',
    '5'#1'safe_substitute'#1'$i'#1'eye',
    '13'#1'substitute'#1'<i>@@who<12>-'#1'<i>@who<12>-',
    '14'#1'safe_substitute'#1'$'#195#164#195#182'${'#195#164#195#182'}$' +
    #195#164#195#182'$$$$'#195#164#195#182#1'$'#195#164#195#182'${'#195 +
    #164#195#182'}$'#195#164#195#182'$$'#195#164#195#182,
    '12'#1'safe_substitute'#1'{a.b}-'#1'{a.b}-',
    '6'#1'substitute'#1'-'#226#128#168'$1$i'#1'!ValueError Invalid plac' +
    'eholder in string: line 2, col 1',
    '10'#1'is_valid'#1'1'#1'True',
    '11'#1'is_valid'#1#226#130#172'who'#226#130#172'{}'#226#130#172'a'#226 +
    #130#172'x_1<'#1'False',
    '9'#1'safe_substitute'#1'# a-b c# 12>'#1'A1-b c# 12>',
    '0'#1'substitute'#1'<what>$nobodyx_1${x_1}'#1'!KeyError nobodyx_1',
    '8'#1'is_valid'#1'${1}$12${what}${'#195#164#195#182'}'#1'True',
    '13'#1'is_valid'#1'@{what}'#1'True',
    '13'#1'is_valid'#1'@{x_1}a<what>@@@$x'#1'False',
    '8'#1'substitute'#1'<a-b c>$'#195#164#195#182'$who>>'#1'!ValueError' +
    ' Unrecognized named group in pattern',
    '14'#1'safe_substitute'#1'$>>${'#195#164#195#182'}${what}$$$'#1'$>>' +
    '${'#195#164#195#182'}${what}$$',
    '14'#1'substitute'#1#196#177'$'#195#164#195#182'$a.b${nobody}$1'#1#196 +
    #177'$'#195#164#195#182'$a.b${nobody}$1',
    '6'#1'is_valid'#1'$<<${what}1}'#1'False',
    '1'#1'substitute'#1#13#10'%%<a-b c>'#1#13#10'%<a-b c>',
    '13'#1'safe_substitute'#1'@{12}a@1@'#1'@{12}a@1@',
    '14'#1'substitute'#1'}'#1'}',
    '4'#1'substitute'#1'<who>${12}'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 6',
    '1'#1'is_valid'#1'%{WHO}%1<<'#1'False',
    '11'#1'safe_substitute'#1#226#130#172#195#164#195#182'>>who'#1'umla' +
    'ut>>who',
    '8'#1'safe_substitute'#1'${a-b c}<a-b c>'#1'!ValueError Unrecognize' +
    'd named group in pattern',
    '0'#1'substitute'#1'$'#195#164#195#182'${'#195#164#195#182'}$x'#1'!' +
    'ValueError Invalid placeholder in string: line 1, col 1',
    '2'#1'safe_substitute'#1'&&Awho'#195#164#195#182'<<&&{12}'#1'&&Awho' +
    #195#164#195#182'<<&&{12}',
    '3'#1'substitute'#1#194#133'$WHOi$who$a'#1'!KeyError WHOi',
    '10'#1'substitute'#1'.*.*i.*{x_1}.*{x_1}{'#1'.*i$who$who{',
    '2'#1'safe_substitute'#1'&&a-b c&&'#1'A1-b c&&',
    '12'#1'substitute'#1'WHO1'#1'!KeyError W',
    '3'#1'substitute'#1'$what<A>$nobody'#228#184#128#1'!KeyError nobody',
    '12'#1'safe_substitute'#1'what'#1'what',
    '6'#1'safe_substitute'#1'${1}'#1'${1}',
    '5'#1'get_identifiers'#1'${i}$x'#1'ids'#2'i'#2'x',
    '7'#1'substitute'#1'${WHO}<12>${nobody}'#1'!KeyError nobody',
    '5'#1'get_identifiers'#1'<$what$who<A>'#1'ids'#2'what'#2'who',
    '8'#1'substitute'#1'${a-b c}${who}${WHO}'#1'!ValueError Unrecognize' +
    'd named group in pattern',
    '2'#1'substitute'#1'>>'#1'>>',
    '14'#1'substitute'#1'12<'#195#164#195#182'>'#1'12umlaut',
    '10'#1'substitute'#1'.*a.b.*{nobody}>what.*a-b c'#1'!KeyError nobod' +
    'y',
    '12'#1'substitute'#1'a.b12<a.b>{a}'#1'a.b12<a.b>{a}',
    '10'#1'substitute'#1'{'#1'{',
    '9'#1'is_valid'#1'# who'#1'True',
    '6'#1'substitute'#1'>{$$a.b'#1'>{$a.b',
    '3'#1'safe_substitute'#1'${a.b}'#228#184#128'>>$$'#1'${a.b}'#228#184 +
    #128'>>$',
    '4'#1'safe_substitute'#1'who$x_1'#1'who$x_1',
    '9'#1'substitute'#1#195#164#195#182'# {who}'#1#195#164#195#182'tim',
    '2'#1'substitute'#1'<'#195#164#195#182'>'#13#10'&&{a.b}'#1'!ValueEr' +
    'ror Invalid placeholder in string: line 2, col 2',
    '10'#1'substitute'#1'a-b c.*{x_1}'#1'a-b c$who',
    '3'#1'safe_substitute'#1'a.bwhat$who$$$$'#1'a.bwhattim$$',
    '14'#1'is_valid'#1'${x_1}'#1'True',
    '11'#1'get_identifiers'#1'-1}'#1'ids',
    '11'#1'safe_substitute'#1'x_1x_1'#226#130#172'{}'#196#177#226#130#172 +
    '1'#1'x_1x_1'#226#130#172'{}'#196#177'one',
    '2'#1'is_valid'#1'-&&whox_1'#1'True',
    '11'#1'get_identifiers'#1#226#130#172'a'#226#130#172'1'#226#130#172 +
    '12'#226#130#172'a'#1'ids'#2'a'#2'1'#2'12',
    '2'#1'substitute'#1'&&1-'#1'!ValueError Invalid placeholder in stri' +
    'ng: line 1, col 2',
    '4'#1'is_valid'#1#13#10'<a<a-b c>'#1'True',
    '10'#1'is_valid'#1'<.*WHO.*.*.*'#13#10'.*a-b c'#1'False',
    '1'#1'is_valid'#1'%A'#1'True',
    '5'#1'is_valid'#1'$a-b c'#1'True',
    '12'#1'get_identifiers'#1'WHO{WHO}'#1'ids'#2'W'#2'H'#2'O',
    '7'#1'safe_substitute'#1'${a.b}${nobody}<a.b>${a-b c}'#1'${a.b}${no' +
    'body}<a.b>${a-b c}',
    '7'#1'is_valid'#1'$i${}'#1'False',
    '7'#1'safe_substitute'#1'$'#1'$',
    '11'#1'substitute'#1'12'#1'12',
    '11'#1'substitute'#1#226#130#172'{A}'#13#10'>'#226#130#172'nobody$x' +
    #1'!KeyError nobody',
    '11'#1'substitute'#1#226#130#172'{nobody}'#1'!KeyError nobody',
    '11'#1'substitute'#1#226#130#172'{A}'#226#130#172'whata-b c'#226#130 +
    #172'{a}WHO'#1'!KeyError whata',
    '1'#1'substitute'#1'x_1%%who%a'#1'x_1%whoA1',
    '9'#1'is_valid'#1'<'#195#164#195#182'># {}1# {nobody}# a.b'#1'False',
    '11'#1'get_identifiers'#1'1'#195#164#195#182'<'#226#130#172#195#164 +
    #195#182#1'ids'#2#195#164#195#182,
    '6'#1'substitute'#1'${12}$anobody$what'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 1',
    '14'#1'safe_substitute'#1'$who$A$$$'#195#164#195#182#1'$who$A$$'#195 +
    #164#195#182,
    '0'#1'safe_substitute'#1'$1<1>$12<'#1'$1<1>$12<',
    '12'#1'safe_substitute'#1'12x_1'#1'12x_1',
    '8'#1'substitute'#1'$x$12${1}A'#1'!KeyError x',
    '2'#1'get_identifiers'#1'&&{x_1}&&{1}&&{a}&&a.b&&12'#1'ids'#2'x_1'#2 +
    'a',
    '11'#1'substitute'#1#226#130#172#195#164#195#182#226#130#172'{who}'#226 +
    #130#172#226#130#172#226#130#172' '#1'!ValueError Invalid placehold' +
    'er in string: line 1, col 12',
    '13'#1'substitute'#1'@WHO@@x_1'#1'big@x_1',
    '10'#1'get_identifiers'#1'.*A'#1'ids'#2'A',
    '8'#1'substitute'#1'${x_1}what$'#195#164#195#182'<a-b c>'#228#184#128 +
    #1'!ValueError Unrecognized named group in pattern',
    '13'#1'substitute'#1'@{a}@x_1@@@@@nobody'#1'!KeyError nobody',
    '6'#1'get_identifiers'#1#10'$WHO$what$$$'#1'ids'#2'WHO'#2'what',
    '0'#1'substitute'#1'${what}>>$12'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 10',
    '13'#1'substitute'#1#13#10'@{a}'#1#13#10'A1',
    '10'#1'is_valid'#1'.*a-b cwhat.*A'#1'True',
    '13'#1'safe_substitute'#1'@12'#1'@12',
    '4'#1'get_identifiers'#1#195#164#195#182'${i}$what'#1'ids'#2'i'#2'w' +
    'hat',
    '8'#1'get_identifiers'#1'${a}'#1'!ValueError Unrecognized named gro' +
    'up in pattern',
    '9'#1'safe_substitute'#1'# # # '#1'# # ',
    '5'#1'get_identifiers'#1'$a<what>$x_1'#196#177#1'ids'#2'a'#2'x_1'#196 +
    #177,
    '8'#1'substitute'#1'${WHO}$$who1A'#1'!ValueError Unrecognized named' +
    ' group in pattern',
    '6'#1'safe_substitute'#1'$WHO'#1'big',
    '7'#1'get_identifiers'#1'{'#1'ids',
    '7'#1'is_valid'#1'a${nobody}$12}'#1'True',
    '14'#1'substitute'#1#13#10'$who'#1#13#10'$who',
    '12'#1'substitute'#1'a.b'#1'a.b',
    '1'#1'get_identifiers'#1'%%%'#226#128#168'A'#1'ids',
    '11'#1'get_identifiers'#1#226#130#172#226#130#172#226#130#172#196#177 +
    #1'ids'#2#196#177,
    '6'#1'is_valid'#1'$12$'#194#133'${'#195#164#195#182'}${1}'#1'False',
    '1'#1'is_valid'#1'%{x_1}%{i}%{who}'#1'True',
    '11'#1'get_identifiers'#1#226#130#172'who'#226#130#172'A'#226#130#172 +
    '1'#1'ids'#2'who'#2'A'#2'1',
    '7'#1'substitute'#1'<<${12}$a.b12'#196#177#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 8',
    '10'#1'substitute'#1'nobody'#1'nobody',
    '13'#1'substitute'#1'@{a}@{}@@$x@{1}'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 4',
    '1'#1'substitute'#1'%{a-b c}A%{nobody}<'#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 1',
    '14'#1'substitute'#1'${WHO}'#1'${WHO}',
    '9'#1'substitute'#1'# # '#1'# ',
    '8'#1'get_identifiers'#1'$a.b'#1'ids'#2'a',
    '1'#1'get_identifiers'#1'<>%who%{x_1}$x%{i}'#1'ids'#2'who'#2'x_1'#2 +
    'i',
    '14'#1'is_valid'#1'$$who$x_1${x_1}$i'#1'!ValueError Unrecognized na' +
    'med group in pattern',
    '11'#1'is_valid'#1#226#130#172#226#130#172#226#130#172#1'False',
    '5'#1'substitute'#1'$a'#1'A1',
    '3'#1'is_valid'#1'${1}'#1'False',
    '10'#1'is_valid'#1'>>'#1'True',
    '9'#1'safe_substitute'#1#10'# {x_1}a# {'#195#164#195#182'}.'#1#10'$' +
    'whoa# {'#195#164#195#182'}.',
    '6'#1'safe_substitute'#1'$i${WHO}$a-b ca.b1'#1'eyebigA1-b ca.b1',
    '7'#1'is_valid'#1'$a.b${WHO}${i}1'#1'False',
    '13'#1'safe_substitute'#1'@1@{A}<a.b>'#10#1'@1capital<a.b>'#10,
    '14'#1'substitute'#1'a.b${who}'#1'a.b${who}',
    '14'#1'substitute'#1'nobody'#1'nobody',
    '6'#1'get_identifiers'#1'<x_1>A${x_1}$12'#1'ids'#2'x_1',
    '13'#1'substitute'#1'a.b<nobody>A>>'#1'a.b<nobody>A>>',
    '13'#1'substitute'#1'<>@i @a.ba-b c'#1'!KeyError a.ba',
    '10'#1'is_valid'#1'x_1.*12.*'#195#164#195#182'.*{}x_1'#1'False',
    '6'#1'substitute'#1#195#164#195#182'$'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 3',
    '13'#1'get_identifiers'#1'<A>@'#195#164#195#182'@@@'#1'ids',
    '4'#1'safe_substitute'#1'$12$x_1'#195#164#195#182'$'#1'$12$x_1'#195 +
    #164#195#182'$',
    '6'#1'substitute'#1'<A>what$a$a.b'#1'<A>whatA1A1.b',
    '7'#1'substitute'#1'$$'#1'$',
    '14'#1'get_identifiers'#1'12i-'#1'ids',
    '14'#1'safe_substitute'#1'$$$$$$$'#1'$$$$',
    '3'#1'substitute'#1'${who}${a.b}a.b'#1'!ValueError Invalid placehol' +
    'der in string: line 1, col 7',
    '2'#1'is_valid'#1'&&{a}&&who&&1'#1'False',
    '7'#1'safe_substitute'#1'$a.b'#196#177'$x_1$who{'#1'$a.b'#196#177'$' +
    'x_1$who{',
    '6'#1'safe_substitute'#1'$'#1'$',
    '11'#1'substitute'#1'a-b c'#226#130#172'{'#195#164#195#182'}a-b c'#226 +
    #130#172'a<<'#1'a-b cumlauta-b cA1<<',
    '7'#1'substitute'#1'${a}${WHO}$12$<nobody>'#1'!ValueError Invalid p' +
    'laceholder in string: line 1, col 14',
    '11'#1'get_identifiers'#1#226#130#172'who$x'#1'ids'#2'who',
    '13'#1'is_valid'#1'@{who}'#1'True',
    '11'#1'substitute'#1#226#130#172'x_1'#226#130#172#226#130#172#226#130 +
    #172'<who>'#1'!ValueError Invalid placeholder in string: line 1, co' +
    'l 7',
    '10'#1'safe_substitute'#1#196#177'.*a'#196#177'1<A>'#1#196#177'A1'#196 +
    #177'1<A>',
    '0'#1'get_identifiers'#1'$a '#1'ids'#2'a',
    '5'#1'substitute'#1'1$1$1<'#195#164#195#182'>${what}'#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 2',
    '6'#1'get_identifiers'#1'$nobody'#1'ids'#2'nobody',
    '0'#1'safe_substitute'#1'${x_1}a${what}${x_1}'#1'$whoaham$who',
    '0'#1'is_valid'#1'$x_1$12${A} $what'#1'False',
    '8'#1'get_identifiers'#1' '#1'ids',
    '14'#1'safe_substitute'#1'a'#1'a',
    '11'#1'substitute'#1'1'#226#130#172'what'#226#130#172'WHO'#1'1hambi' +
    'g',
    '9'#1'substitute'#1'# {nobody}# # <a-b c># # # # who'#1'!KeyError n' +
    'obody',
    '11'#1'substitute'#1#226#130#172#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 1',
    '7'#1'substitute'#1'${12}${12}'#1'dozendozen',
    '10'#1'substitute'#1'<a>$x-'#1'<a>$x-',
    '0'#1'substitute'#1#196#177'$'#195#164#195#182#1'!ValueError Invali' +
    'd placeholder in string: line 1, col 2',
    '6'#1'get_identifiers'#1'<WHO>1'#1'ids',
    '11'#1'is_valid'#1#226#130#172'what'#226#130#172'{}'#226#130#172'{x' +
    '_1}'#1'False',
    '5'#1'substitute'#1#194#133'$a-b c'#1#194#133'A1-b c',
    '6'#1'is_valid'#1'$'#195#164#195#182'nobody'#1'False',
    '2'#1'get_identifiers'#1'&&i&&'#195#164#195#182#1'ids'#2'i',
    '5'#1'get_identifiers'#1'$'#1'ids',
    '2'#1'substitute'#1'&&{12}&&&&&&'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 2',
    '4'#1'is_valid'#1'$$$a-b c$i$$$'#1'False',
    '12'#1'substitute'#1'<a.b><who>'#1'<a.b><who>',
    '3'#1'safe_substitute'#1'$a-b c$WHO'#1'A1-b cbig',
    '11'#1'get_identifiers'#1#226#130#172'a-b c'#226#128#168#1'ids'#2'a',
    '12'#1'substitute'#1#194#133'1{who}'#1#194#133'1{who}',
    '11'#1'substitute'#1' '#1' ',
    '14'#1'safe_substitute'#1'>${a}$$what$'#1'>${a}$what$',
    '8'#1'safe_substitute'#1'a-b c$$$'#1'!ValueError Unrecognized named' +
    ' group in pattern',
    '7'#1'substitute'#1'$a$$$A'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 1',
    '11'#1'is_valid'#1#226#130#172'{a-b c}'#226#130#172'who'#226#130#172 +
    'i'#1'False',
    '10'#1'get_identifiers'#1'a.b.*{who}.*{x_1}'#1'ids'#2'who'#2'x_1',
    '0'#1'get_identifiers'#1#194#133'<A><a.b>'#1'ids',
    '11'#1'get_identifiers'#1#226#130#172'a'#226#130#172#226#130#172#226 +
    #130#172#1'ids'#2'a',
    '4'#1'is_valid'#1'${nobody}$><a.b>'#1'False',
    '3'#1'substitute'#1'<<<1>'#1'<<<1>',
    '4'#1'substitute'#1'$'#1'!ValueError Invalid placeholder in string:' +
    ' line 1, col 1',
    '12'#1'get_identifiers'#1'<12><who>>>>who'#1'ids',
    '2'#1'get_identifiers'#1'&&{WHO}1'#1'ids'#2'WHO',
    '1'#1'substitute'#1'%i%a'#1'eyeA1',
    '13'#1'is_valid'#1'@@{'#195#164#195#182'}@@@@what'#1'True',
    '11'#1'is_valid'#1'{'#226#130#172'a.b '#1'True',
    '6'#1'get_identifiers'#1'${i}nobody'#1'ids'#2'i',
    '3'#1'is_valid'#1'12$nobody$WHO'#1'True',
    '2'#1'safe_substitute'#1'&&{i}&&&&&&'#1'eye&&&&',
    '9'#1'is_valid'#1'# {i}a.b'#1'True',
    '12'#1'substitute'#1'{}<a-b c>'#1'{}<a-b c>',
    '13'#1'substitute'#1'>@a-b c@WHO'#1'>A1-b cbig',
    '5'#1'safe_substitute'#1'a$a-b c'#1'aA1-b c',
    '4'#1'substitute'#1#194#133'<<${nobody}'#1'!KeyError nobody',
    '13'#1'substitute'#1'@{A}'#1'capital',
    '14'#1'is_valid'#1'WHO$$$${12}$A${a-b c}'#1'True',
    '4'#1'substitute'#1'{.'#1'{.',
    '4'#1'substitute'#1'${1}<<$$'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '1'#1'substitute'#1'<a.b>%who%x_1'#194#133'%{i}'#1'<a.b>tim$who'#194 +
    #133'eye',
    '5'#1'get_identifiers'#1'A'#1'ids',
    '4'#1'is_valid'#1'a-b c}'#226#128#168'$1${'#195#164#195#182'}'#1'Fa' +
    'lse',
    '10'#1'substitute'#1'.*{A}.*1'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 7',
    '5'#1'safe_substitute'#1'${what}$${}'#1'ham${}',
    '4'#1'get_identifiers'#1'${nobody}'#1'ids'#2'nobody',
    '0'#1'substitute'#1#1,
    '14'#1'safe_substitute'#1'$$$$$1${A}'#1'$$$1${A}',
    '13'#1'safe_substitute'#1'<A><a.b>@{x_1}'#1'<A><a.b>$who',
    '4'#1'safe_substitute'#1'$A'#1'$A',
    '11'#1'get_identifiers'#1#226#130#172'x_1'#226#130#172'{WHO}'#194#133 +
    #226#130#172'who'#1'ids'#2'x_1'#2'WHO'#2'who',
    '8'#1'substitute'#1'-'#1'-',
    '13'#1'is_valid'#1'@{a-b c}<who>'#1'False',
    '12'#1'get_identifiers'#1#196#177#1'ids',
    '5'#1'substitute'#1'$who12a-b c$$$'#1'!KeyError who12a',
    '9'#1'safe_substitute'#1#10'{what# # # {a.b}'#1#10'{what# # {a.b}',
    '5'#1'get_identifiers'#1'$what<12>${WHO}'#1'ids'#2'what'#2'WHO',
    '8'#1'is_valid'#1'{'#1'True',
    '10'#1'substitute'#1'.*i.*WHO}.*a-b c'#1'eyebig}A1-b c',
    '11'#1'substitute'#1#226#130#172'i'#226#130#172'{who}'#194#133#194#133 +
    #1'eyetim'#194#133#194#133,
    '1'#1'safe_substitute'#1'%WHO'#1'big',
    '11'#1'substitute'#1#226#130#172#195#164#195#182#1'umlaut',
    '6'#1'safe_substitute'#1'<i>'#1'<i>',
    '9'#1'is_valid'#1'# nobody'#228#184#128'whonobody# # '#1'True',
    '13'#1'is_valid'#1'@a-b c@{a}'#13#10'@{WHO}@{12}'#1'False',
    '5'#1'safe_substitute'#1'WHO>$a>${a.b}'#1'WHO>A1>dots',
    '8'#1'substitute'#1'${a.b}.'#10#1'!ValueError Unrecognized named gr' +
    'oup in pattern',
    '14'#1'substitute'#1'$what<$WHO '#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 5',
    '13'#1'substitute'#1'@who'#1'tim',
    '12'#1'substitute'#1'nobody1'#1'nobody1',
    '12'#1'substitute'#1'A>>'#1'capital>>',
    '9'#1'safe_substitute'#1'i# # a-b c'#194#133#1'i# a-b c'#194#133,
    '4'#1'substitute'#1'${what}$what'#1'hamham',
    '7'#1'substitute'#1'a-b c'#1'a-b c',
    '5'#1'safe_substitute'#1'A'#1'A',
    '3'#1'substitute'#1'$nobodya.b'#1'!KeyError nobodya',
    '1'#1'get_identifiers'#1#195#164#195#182'%{a-b c}'#1'ids',
    '7'#1'substitute'#1'<i>'#194#133#1'<i>'#194#133,
    '1'#1'substitute'#1'%{a.b}'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 1',
    '8'#1'is_valid'#1'<>${x_1}<a.b>$'#195#164#195#182#1'True',
    '5'#1'substitute'#1'A<x_1>${x_1}'#1'A<x_1>$who',
    '7'#1'substitute'#1'$'#195#164#195#182'${a}'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 1',
    '14'#1'substitute'#1'$x_1<x_1>'#1'!ValueError Unrecognized named gr' +
    'oup in pattern',
    '0'#1'substitute'#1'who'#1'who',
    '9'#1'get_identifiers'#1'# who# # # # '#1'ids'#2'who',
    '11'#1'get_identifiers'#1#226#130#172'{a}'#226#130#172#1'ids'#2'a',
    '11'#1'substitute'#1'$x'#226#130#172'i'#228#184#128#226#130#172'i'#1 +
    '!KeyError i'#228#184#128,
    '5'#1'substitute'#1'$a${1}1$what'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 3',
    '5'#1'is_valid'#1'>>'#1'True',
    '12'#1'substitute'#1'a.b{'#195#164#195#182'}'#1'a.b{'#195#164#195#182 +
    '}',
    '3'#1'is_valid'#1'$WHO${nobody}'#1'True',
    '1'#1'substitute'#1'%{A}%12'#1'!ValueError Invalid placeholder in s' +
    'tring: line 1, col 5',
    '0'#1'substitute'#1'$'#195#164#195#182#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 1',
    '14'#1'get_identifiers'#1#228#184#128#1'ids',
    '11'#1'is_valid'#1#226#130#172'i'#226#130#172'{i}'#226#130#172'12'#1 +
    'True',
    '2'#1'substitute'#1'&&a-b c'#1'A1-b c',
    '7'#1'substitute'#1#10#194#133'${a-b c}${x_1}A'#1'!ValueError Inval' +
    'id placeholder in string: line 3, col 1',
    '7'#1'substitute'#1'$WHO$nobody}'#196#177#1'!ValueError Invalid pla' +
    'ceholder in string: line 1, col 1',
    '4'#1'safe_substitute'#1'${i}${A}$nobody${a.b}'#1'eye${A}$nobody${a' +
    '.b}',
    '5'#1'is_valid'#1'$who$a-b c'#196#177'$a.b'#1'True',
    '12'#1'safe_substitute'#1'nobody{'#195#164#195#182'}what{a-b c}'#1'n' +
    'obody{'#195#164#195#182'}what{a-b c}',
    '3'#1'is_valid'#1'${i}$$$'#1'False',
    '4'#1'substitute'#1'${WHO}${a}1'#195#164#195#182'$'#1'!ValueError I' +
    'nvalid placeholder in string: line 1, col 1',
    '6'#1'is_valid'#1'$what$i<x_1>${1}'#1'False',
    '8'#1'safe_substitute'#1'$A${A}$'#1'!ValueError Unrecognized named ' +
    'group in pattern',
    '13'#1'get_identifiers'#1'@{12}a'#1'ids',
    '9'#1'is_valid'#1'# {who}'#1'True',
    '14'#1'get_identifiers'#1'$x_1a.b<a-b c>$i'#1'!ValueError Unrecogni' +
    'zed named group in pattern',
    '10'#1'substitute'#1#228#184#128'<>'#1#228#184#128'<>',
    '13'#1'is_valid'#1'@what@{nobody}@WHO'#1'True',
    '14'#1'is_valid'#1'$xA${}${}'#1'!ValueError Unrecognized named grou' +
    'p in pattern',
    '3'#1'safe_substitute'#1'<a.b>'#1'<a.b>',
    '1'#1'substitute'#1'%x_1'#1'$who',
    '1'#1'substitute'#1'%a.b'#194#133#1'A1.b'#194#133,
    '13'#1'substitute'#1'a<>@{i}<a>'#1'a<>eye<a>',
    '7'#1'is_valid'#1'WHO${a-b c}$$$'#1'False',
    '7'#1'substitute'#1'${what}>>a.b'#1'ham>>a.b',
    '9'#1'get_identifiers'#1'# {12}# A# '#195#164#195#182#1'ids'#2'A',
    '1'#1'substitute'#1'%{i}}%{WHO}%%%nobody'#1'!KeyError nobody',
    '7'#1'get_identifiers'#1#13#10'$a$$$'#1'ids',
    '8'#1'safe_substitute'#1'$who<what>${a}'#1'!ValueError Unrecognized' +
    ' named group in pattern',
    '12'#1'is_valid'#1'{1}'#195#164#195#182'A'#1'True',
    '9'#1'get_identifiers'#1'# {i}# a.b# # i# WHO'#1'ids'#2'i'#2'a'#2'W' +
    'HO',
    '14'#1'substitute'#1'<a>a-b c'#1'A1a-b c',
    '9'#1'get_identifiers'#1'# # # # WHO# a-b c'#1'ids'#2'a',
    '9'#1'is_valid'#1#195#164#195#182'# 12'#1'False',
    '1'#1'substitute'#1'%1i%i%{what}<'#1'!ValueError Invalid placeholde' +
    'r in string: line 1, col 1',
    '3'#1'is_valid'#1'$a-b c<'#1'True',
    '4'#1'substitute'#1'$A'#1'!ValueError Invalid placeholder in string' +
    ': line 1, col 1',
    '8'#1'substitute'#1'nobody'#1'nobody',
    '7'#1'substitute'#1'${i}<1><<what>'#1'eye<1><<what>',
    '0'#1'substitute'#1'$$$$A${'#195#164#195#182'}'#195#164#195#182'$wh' +
    'o'#1'!ValueError Invalid placeholder in string: line 1, col 6',
    '1'#1'substitute'#1'%%a-b c'#1'%a-b c',
    '13'#1'substitute'#1'@nobody'#1'!KeyError nobody',
    '4'#1'is_valid'#1'${'#195#164#195#182'}'#1'False',
    '14'#1'substitute'#1'}'#1'}',
    '4'#1'is_valid'#1'$a$A${i}'#1'False',
    '12'#1'get_identifiers'#1'<i>i1'#1'ids',
    '9'#1'substitute'#1'# WHO# '#1'!ValueError Invalid placeholder in s' +
    'tring: line 1, col 7',
    '10'#1'is_valid'#1'.*who'#1'True',
    '10'#1'substitute'#1'.*{what}.*{a-b c}a.b<who>.*'#1'!ValueError Inv' +
    'alid placeholder in string: line 1, col 10',
    '9'#1'substitute'#1'# i# {a}'#1'eyeA1',
    '14'#1'get_identifiers'#1'$12>><'#1'ids',
    '0'#1'is_valid'#1'${}<WHO>${}$i'#1'False',
    '5'#1'get_identifiers'#1'a<>'#228#184#128'${what}'#1'ids'#2'what',
    '11'#1'substitute'#1#228#184#128#1#228#184#128,
    '0'#1'substitute'#1'$A$i$$$${x_1}'#1'capitaleye$${x_1}',
    '0'#1'get_identifiers'#1'${1}'#1'ids',
    '7'#1'substitute'#1'$'#1'!ValueError Invalid placeholder in string:' +
    ' line 1, col 1',
    '12'#1'get_identifiers'#1'i'#1'ids',
    '9'#1'get_identifiers'#1'# # # '#1'ids',
    '1'#1'safe_substitute'#1'%{WHO}A%{12} '#1'bigA%{12} ',
    '2'#1'substitute'#1'&&{i}'#1'eye',
    '0'#1'get_identifiers'#1'${i}$a$$'#1'ids'#2'i'#2'a',
    '13'#1'safe_substitute'#1'@who@i@what@{i}@{what}'#1'timeyehameyeham',
    '9'#1'get_identifiers'#1#226#128#168' # '#1'ids',
    '2'#1'substitute'#1#228#184#128'$x{&&{who}<'#195#164#195#182'>'#1#228 +
    #184#128'$x{tim<'#195#164#195#182'>',
    '12'#1'substitute'#1'<a.b><A>what'#1'<a.b><capital>what',
    '11'#1'substitute'#1#226#130#172'{'#195#164#195#182'}'#226#130#172'w' +
    'ho-WHO'#1'umlauttim-WHO',
    '14'#1'substitute'#1'$nobody${who}'#195#164#195#182'who$what'#1'$no' +
    'body${who}'#195#164#195#182'who$what',
    '10'#1'substitute'#1'.*1x_1'#1'!ValueError Invalid placeholder in s' +
    'tring: line 1, col 2',
    '0'#1'substitute'#1'<nobody>${1}$'#195#164#195#182'${nobody}'#1'!Va' +
    'lueError Invalid placeholder in string: line 1, col 9',
    '2'#1'get_identifiers'#1'&&who<a.b>12'#195#164#195#182#1'ids'#2'who',
    '1'#1'is_valid'#1'%'#1'False',
    '7'#1'substitute'#1'${a.b}$$$'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 1',
    '7'#1'safe_substitute'#1'${who}${1}$$$'#194#133#1'timone$$'#194#133,
    '4'#1'get_identifiers'#1'$what$WHO '#1'ids'#2'what',
    '7'#1'get_identifiers'#1'${WHO}$1'#1'ids'#2'WHO'#2'1',
    '1'#1'safe_substitute'#1'%<a.b>%12'#1'%<a.b>%12',
    '8'#1'get_identifiers'#1'$'#195#164#195#182'{${1}${'#195#164#195#182 +
    '}'#1'!ValueError Unrecognized named group in pattern',
    '7'#1'is_valid'#1'<<1WHO'#1'True',
    '2'#1'is_valid'#1'&&a'#1'True',
    '9'#1'is_valid'#1'# 12# # # # nobody# a.b'#1'False',
    '7'#1'substitute'#1'${x_1}$$$'#1'!ValueError Invalid placeholder in' +
    ' string: line 1, col 9',
    '4'#1'is_valid'#1'<a.b>${}${1'#1'False',
    '7'#1'is_valid'#1'1a-b cwhatWHO'#1'True',
    '14'#1'get_identifiers'#1'${i}'#1'ids',
    '12'#1'substitute'#1#1,
    '5'#1'substitute'#1'$i'#1'eye',
    '5'#1'safe_substitute'#1'${x_1}$nobody'#195#164#195#182'$'#1'$who$n' +
    'obody'#195#164#195#182'$',
    '12'#1'is_valid'#1'a-b ca'#1'True',
    '13'#1'substitute'#1'a.b@{x_1}@x_1@@@'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 15',
    '13'#1'substitute'#1'@1'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 1',
    '8'#1'substitute'#1' $ia'#1'!KeyError ia',
    '7'#1'get_identifiers'#1'${a-b c}{${i}'#1'ids'#2'i',
    '2'#1'get_identifiers'#1'<>&&12'#1'ids',
    '14'#1'safe_substitute'#1'$a${A}$i'#1'$a${A}$i',
    '5'#1'get_identifiers'#1'${}$$$'#1'ids',
    '10'#1'substitute'#1'.*1.*{12}.*aa-b c.*'#195#164#195#182#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 2',
    '12'#1'safe_substitute'#1'{a.b}x_1'#1'{a.b}x_1',
    '5'#1'substitute'#1'$${a-b c}$$$$WHO'#228#184#128#1'${a-b c}$$WHO'#228 +
    #184#128,
    '1'#1'is_valid'#1'%{nobody}'#1'True',
    '10'#1'substitute'#1'.*a.*{A}.*a.*{12}'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 13',
    '2'#1'substitute'#1'&&nobodya.b'#1'!KeyError nobodya',
    '0'#1'safe_substitute'#1'$'#1'$',
    '0'#1'substitute'#1'${nobody}'#1'!KeyError nobody',
    '6'#1'is_valid'#1'$$'#195#164#195#182'<<a-b c'#1'True',
    '7'#1'get_identifiers'#1'$WHOa.b<12>'#1'ids',
    '14'#1'substitute'#1'>>{'#1'>>{',
    '2'#1'safe_substitute'#1'&&who'#1'tim',
    '4'#1'is_valid'#1'${WHO}WHOWHO$$$$a'#1'False',
    '4'#1'substitute'#1'a-b c$WHO<what>$a-b c'#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 6',
    '4'#1'substitute'#1'${'#195#164#195#182'}<1>$what$$'#1'!ValueError ' +
    'Invalid placeholder in string: line 1, col 1',
    '11'#1'safe_substitute'#1'1'#226#130#172'{a-b c}'#226#130#172'{x_1}' +
    #1'1'#226#130#172'{a-b c}$who',
    '8'#1'safe_substitute'#1'$$<x_1>${i}$'#196#177#1'!ValueError Unreco' +
    'gnized named group in pattern',
    '2'#1'substitute'#1'&&{a}what$x'#1'A1what$x',
    '2'#1'get_identifiers'#1'&&&&&&&&a.b'#1'ids',
    '4'#1'get_identifiers'#1'$what}$ax_1$WHO'#1'ids'#2'what'#2'ax',
    '10'#1'get_identifiers'#1'.*{x_1}.*'#1'ids'#2'x_1',
    '6'#1'safe_substitute'#1'${A}>>$$$${i}'#1'capital>>$${i}',
    '6'#1'get_identifiers'#1'$$'#1'ids',
    '13'#1'is_valid'#1'><i>who'#1'True',
    '12'#1'safe_substitute'#1'ia-b c{x_1}{nobody}'#1'ia-b c{x_1}{nobody' +
    '}',
    '12'#1'substitute'#1#10#1#10,
    '1'#1'substitute'#1'%{nobody}'#1'!KeyError nobody',
    '4'#1'safe_substitute'#1'<i>$$${12}${12}'#1'<i>$${12}${12}',
    '1'#1'safe_substitute'#1'%nobody%12%%<a.b>'#1'%nobody%12%<a.b>',
    '0'#1'is_valid'#1'>>${12}$x_1'#1'False',
    '13'#1'substitute'#1#194#133'@{WHO}>>@who'#1#194#133'big>>tim',
    '12'#1'safe_substitute'#1'<A>'#1'<capital>',
    '13'#1'safe_substitute'#1'@{a}@12@{x_1}@{what}'#1'A1@12$whoham',
    '5'#1'substitute'#1'$$'#1'$',
    '2'#1'is_valid'#1'&&i'#1'True',
    '0'#1'safe_substitute'#1'<what>>$a-b c'#1'<what>>A1-b c',
    '6'#1'safe_substitute'#1'whoa-b c'#1'whoa-b c',
    '14'#1'substitute'#1'$'#195#164#195#182#1'$'#195#164#195#182,
    '8'#1'substitute'#1'${'#195#164#195#182'}$$${}$who$a-b c'#1'!ValueE' +
    'rror Unrecognized named group in pattern',
    '2'#1'get_identifiers'#1#196#177'$x&&{WHO}<WHO>'#226#128#168#1'ids'#2 +
    'WHO',
    '1'#1'get_identifiers'#1'%'#195#164#195#182'%WHO<A>%{12}'#1'ids'#2'W' +
    'HO',
    '12'#1'get_identifiers'#1'.'#1'ids',
    '2'#1'safe_substitute'#1'&&&&12&&{12}&&1&&A'#1'&&12&&{12}&&1capital',
    '12'#1'substitute'#1'{'#195#164#195#182'}'#1'{'#195#164#195#182'}',
    '9'#1'substitute'#1'# a.b# what# # # <1># # # '#1'!ValueError Inval' +
    'id placeholder in string: line 1, col 17',
    '13'#1'substitute'#1'<'#1'<',
    '6'#1'substitute'#1'${}$what'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '4'#1'get_identifiers'#1'$$$<a-b c>'#1'ids',
    '2'#1'get_identifiers'#1'&&&&'#10#1'ids',
    '8'#1'substitute'#1'$'#1'!ValueError Unrecognized named group in pa' +
    'ttern',
    '11'#1'is_valid'#1#226#130#172'a'#1'True',
    '8'#1'substitute'#1'$Aa-b c$nobody'#1'!KeyError Aa',
    '7'#1'safe_substitute'#1'nobody$<who>$1'#1'nobody$<who>one',
    '13'#1'substitute'#1#195#164#195#182'@a'#1#195#164#195#182'A1',
    '7'#1'substitute'#1'$12${A}$who'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 8',
    '3'#1'get_identifiers'#1'${what}$a.b${}'#194#133'<12>'#1'ids'#2'wha' +
    't'#2'a',
    '5'#1'substitute'#1'$a.b$$'#1'dots$',
    '5'#1'substitute'#1'${nobody}$a-b c'#1'!KeyError nobody',
    '9'#1'safe_substitute'#1'-# {who}# aa'#13#10#1'-tim# aa'#13#10,
    '3'#1'is_valid'#1'$$WHO$a-b c'#1'True',
    '5'#1'substitute'#1'${WHO}>$a.b'#1'big>dots',
    '7'#1'substitute'#1'x_1.${A}$x'#1'!ValueError Invalid placeholder i' +
    'n string: line 1, col 9',
    '5'#1'substitute'#1'a.b$nobody'#1'!KeyError nobody',
    '2'#1'substitute'#1'$x'#1'$x',
    '14'#1'safe_substitute'#1'${a.b}'#1'${a.b}',
    '11'#1'is_valid'#1#226#130#172#195#164#195#182#1'True',
    '1'#1'get_identifiers'#1'%nobody12%'#196#177#1'ids'#2'nobody12',
    '3'#1'is_valid'#1'$a'#1'True',
    '11'#1'get_identifiers'#1'<'#226#128#168#1'ids',
    '9'#1'get_identifiers'#1'# {WHO}# '#195#164#195#182'{a<a.b>'#1'ids'#2 +
    'WHO',
    '9'#1'substitute'#1'<a-b c><A>'#1'<a-b c><A>',
    '8'#1'substitute'#1'${who}$i'#226#128#168'$a.b'#1'!ValueError Unrec' +
    'ognized named group in pattern',
    '9'#1'substitute'#1'<'#195#164#195#182#1'<'#195#164#195#182,
    '6'#1'is_valid'#1'${WHO}'#1'True',
    '11'#1'is_valid'#1'1x_1x_1'#1'True',
    '1'#1'substitute'#1'%1%12'#1'!ValueError Invalid placeholder in str' +
    'ing: line 1, col 1',
    '12'#1'substitute'#1#194#133'{what}x_1'#1#194#133'{what}x_1',
    '7'#1'substitute'#1'a'#1'a',
    '11'#1'substitute'#1'<1>'#226#130#172#226#130#172#226#130#172#1'!Va' +
    'lueError Invalid placeholder in string: line 1, col 6',
    '6'#1'safe_substitute'#1'${nobody}$x_1$who'#1'${nobody}$whotim',
    '6'#1'substitute'#1'${who}'#1'tim',
    '1'#1'substitute'#1'%a%x_1%%%%a-b c%{'#195#164#195#182'}'#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 16',
    '0'#1'substitute'#1'${a.b}$12<1><a.b>'#1'!ValueError Invalid placeh' +
    'older in string: line 1, col 1',
    '6'#1'get_identifiers'#1#10'$nobody${a-b c}'#1'ids'#2'nobody'#2'a-b' +
    ' c',
    '5'#1'is_valid'#1'${A}$1'#1'False',
    '14'#1'is_valid'#1'$a.b$i$WHO<x_1>'#1'True',
    '4'#1'safe_substitute'#1'${WHO}'#13#10'$'#1'${WHO}'#13#10'$',
    '13'#1'substitute'#1'@nobody'#1'!KeyError nobody',
    '6'#1'is_valid'#1'$$<${a.b}$x'#1'True',
    '14'#1'substitute'#1'$$$x_1'#1'!ValueError Unrecognized named group' +
    ' in pattern',
    '0'#1'safe_substitute'#1'${i}$nobody<1>$'#195#164#195#182#1'eye$nob' +
    'ody<1>$'#195#164#195#182,
    '8'#1'substitute'#1'${nobody}'#1'!ValueError Unrecognized named gro' +
    'up in pattern',
    '0'#1'safe_substitute'#1'$a.b-<<'#1'A1.b-<<',
    '3'#1'is_valid'#1'>>$WHO <x_1>nobody'#1'True',
    '10'#1'substitute'#1'.*a'#1'A1',
    '14'#1'is_valid'#1'${i}<a.b>$'#195#164#195#182#194#133'$A'#1'False',
    '3'#1'substitute'#1'${i}$$a$x_1'#1'!KeyError x',
    '8'#1'substitute'#1'$nobody>>12A'#1'!KeyError nobody',
    '0'#1'is_valid'#1'${what}${WHO}${nobody}'#1'True',
    '4'#1'get_identifiers'#1'$$$$'#1'ids',
    '0'#1'get_identifiers'#1'$a-b c'#13#10'$WHO12'#1'ids'#2'a'#2'WHO12',
    '14'#1'safe_substitute'#1'$who$who'#1'$who$who',
    '9'#1'get_identifiers'#1'# '#13#10'# 1# # '#1'ids',
    '0'#1'get_identifiers'#1'$12$1$a-b c'#1'ids'#2'a',
    '10'#1'safe_substitute'#1'.*WHO.*what.*{WHO}.*.*'#1'bighambig.*',
    '10'#1'substitute'#1'.*.*i'#1'.*i',
    '0'#1'substitute'#1'<$$$1'#1'!ValueError Invalid placeholder in str' +
    'ing: line 1, col 4',
    '8'#1'is_valid'#1'<a><a>$a.b'#1'True',
    '7'#1'substitute'#1'$$$$what$a.b'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 9',
    '11'#1'get_identifiers'#1#226#130#172#226#130#172'{i}'#226#130#172'{' +
    'a}'#1'ids'#2'a',
    '0'#1'substitute'#1'$${1}<12>$x_1${i}'#1'${1}<12>$whoeye',
    '14'#1'safe_substitute'#1'<nobody>$WHO$$i$a-b c'#1'<nobody>$WHO$i$a' +
    '-b c',
    '2'#1'get_identifiers'#1#194#133'&&{}&&{a-b c}i'#196#177#1'ids',
    '7'#1'safe_substitute'#1#194#133'${x_1}${a-b c}'#1#194#133'$who${a-' +
    'b c}',
    '12'#1'is_valid'#1'ix_1'#10#1'True',
    '10'#1'substitute'#1'<what>.*a<<<1>.*x_1'#1'<what>A1<<<1>$who',
    '2'#1'is_valid'#1'a.b'#1'True',
    '14'#1'substitute'#1'$'#195#164#195#182'${what}<a-b c>'#1'!ValueErr' +
    'or Invalid placeholder in string: line 1, col 10',
    '3'#1'safe_substitute'#1'<a-b c>a.b${}'#1'<a-b c>a.b${}',
    '4'#1'safe_substitute'#1'$a-b c'#1'A1-b c',
    '7'#1'substitute'#1'$$${<'#1'!ValueError Invalid placeholder in str' +
    'ing: line 1, col 3',
    '7'#1'safe_substitute'#1'$$$'#1'$$',
    '10'#1'substitute'#1'<x_1>>>.*{what}'#1'<x_1>>>ham',
    '8'#1'safe_substitute'#1'<x_1>a-b c'#1'<x_1>a-b c',
    '4'#1'safe_substitute'#1'<$a$$'#1'<A1$',
    '5'#1'get_identifiers'#1'$1${i}a-b c$$$${a-b c}'#1'ids'#2'i',
    '7'#1'substitute'#1'<a-b c><A>'#1'<a-b c><A>',
    '4'#1'get_identifiers'#1'$'#196#177'$x_1$what'#1'ids'#2'x'#2'what',
    '8'#1'substitute'#1#195#164#195#182#1#195#164#195#182,
    '10'#1'substitute'#1'.*'#195#164#195#182'.*{A}.*{1}'#1'!ValueError ' +
    'Invalid placeholder in string: line 1, col 2',
    '6'#1'get_identifiers'#1'$$$.$x${who}'#1'ids'#2'x'#2'who',
    '8'#1'safe_substitute'#1'${who}'#1'!ValueError Unrecognized named g' +
    'roup in pattern',
    '4'#1'safe_substitute'#1'$${'#195#164#195#182'}{'#1'${'#195#164#195 +
    #182'}{',
    '11'#1'safe_substitute'#1#195#164#195#182#1#195#164#195#182,
    '8'#1'substitute'#1'$$${a-b c}${nobody}'#1'!ValueError Unrecognized' +
    ' named group in pattern',
    '4'#1'safe_substitute'#1'${what}'#1'ham',
    '11'#1'is_valid'#1#226#130#172'a.b'#226#130#172'x_1'#226#130#172#1'F' +
    'alse',
    '10'#1'substitute'#1'<<'#1'<<',
    '11'#1'safe_substitute'#1'A<12>-'#226#130#172'a-b c'#1'A<12>-A1-b c',
    '12'#1'safe_substitute'#1'<A1WHO{WHO}'#1'<capital1WHO{WHO}',
    '11'#1'substitute'#1'a'#194#133#1'a'#194#133,
    '11'#1'safe_substitute'#1#226#130#172'{a}>>1x_1'#226#130#172'{x_1}'#1 +
    'A1>>1x_1$who',
    '6'#1'is_valid'#1'${12}>i'#1'False',
    '12'#1'is_valid'#1'{12}'#1'True',
    '0'#1'substitute'#1#228#184#128'<a-b c>$'#1'!ValueError Invalid pla' +
    'ceholder in string: line 1, col 9',
    '5'#1'is_valid'#1'${a.b}$$$'#194#133'$nobody'#1'False',
    '2'#1'is_valid'#1'&&who&&{12}'#1'False',
    '6'#1'get_identifiers'#1'${}$Aa.b$what${what}'#1'ids'#2'Aa'#2'what',
    '10'#1'safe_substitute'#1'.*{WHO}.*A.*A.*'#1'bigcapitalcapital.*',
    '0'#1'is_valid'#1'$i$$$${who}$$$$nobody'#1'True',
    '4'#1'safe_substitute'#1'${1}$a.b$i${what}'#1'${1}A1.beyeham',
    '5'#1'get_identifiers'#1'$A${12}${}'#1'ids'#2'A',
    '3'#1'substitute'#1'$A${i}$12$nobody'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 7',
    '5'#1'get_identifiers'#1'$who$$$$12$$$$$'#1'ids'#2'who',
    '6'#1'get_identifiers'#1'$what<a><what>$12'#1'ids'#2'what',
    '2'#1'get_identifiers'#1'.&&{a}&&&&x_1<1>'#1'ids'#2'a',
    '11'#1'substitute'#1#10'<a-b c>nobodya-b c'#226#130#172#195#164#195 +
    #182#1#10'<a-b c>nobodya-b cumlaut',
    '11'#1'substitute'#1'A'#1'A',
    '6'#1'safe_substitute'#1'.$'#1'.$',
    '2'#1'get_identifiers'#1'&&&&&&who'#1'ids'#2'who',
    '10'#1'get_identifiers'#1'<a-b c>.*{12}'#196#177'.*a.b<<'#1'ids'#2'a',
    '10'#1'safe_substitute'#1'.*{nobody}'#1'.*{nobody}',
    '4'#1'substitute'#1'<<nobody'#1'<<nobody',
    '12'#1'substitute'#1'who{}1what'#1'who{}1what',
    '10'#1'is_valid'#1'.*.*.*.*<'#1'True',
    '5'#1'is_valid'#1'>$what'#1'True',
    '3'#1'substitute'#1'${1}who$who>>${x_1}'#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 1',
    '12'#1'substitute'#1'WHOa-b cawho'#1'!KeyError W',
    '13'#1'is_valid'#1'@a-b c'#1'True',
    '14'#1'substitute'#1'<who>'#13#10#1'tim'#13#10,
    '2'#1'is_valid'#1'&&&&- <1>&&&&&&'#1'False',
    '2'#1'get_identifiers'#1'a.b&&{i}&&{12}&&{12}'#1'ids'#2'i',
    '8'#1'is_valid'#1'$$$${i}'#1'True',
    '13'#1'safe_substitute'#1'<>'#1'<>',
    '10'#1'substitute'#1'.*a.b'#1'A1.b',
    '6'#1'substitute'#1#13#10'<x_1>${1}'#1'!ValueError Invalid placehol' +
    'der in string: line 2, col 6',
    '3'#1'is_valid'#1'$.${i}'#1'False',
    '2'#1'get_identifiers'#1'&&{i}&&{a.b}'#1'ids'#2'i',
    '9'#1'get_identifiers'#1'# {what}# iwho# x_1# x_1'#1'ids'#2'what'#2 +
    'iwho'#2'x_1',
    '5'#1'is_valid'#1'${a-b c}<12><>'#1'False',
    '0'#1'safe_substitute'#1#196#177'a.b$x_1$1$nobody'#1#196#177'a.b$wh' +
    'o$1$nobody',
    '1'#1'substitute'#1'%nobodywho%$x%{WHO}'#1'!KeyError nobodywho',
    '12'#1'substitute'#1'ix_1'#1'ix_1',
    '14'#1'get_identifiers'#1'$$$$$<x_1>${1}'#1'ids'#2'x_1',
    '13'#1'safe_substitute'#1'<WHO>'#1'<WHO>',
    '9'#1'substitute'#1'$x'#1'$x',
    '5'#1'substitute'#1'>>$nobody${}'#1'!KeyError nobody',
    '0'#1'substitute'#1'--$$$>'#1'!ValueError Invalid placeholder in st' +
    'ring: line 1, col 5',
    '10'#1'get_identifiers'#1'.*A.*{A}.'#1'ids'#2'A',
    '2'#1'is_valid'#1'a-b c}&&{12}'#1'False',
    '12'#1'is_valid'#1#1'True',
    '5'#1'is_valid'#1'${A}$WHO'#1'True',
    '3'#1'substitute'#1'{${1}x_1'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 2',
    '4'#1'is_valid'#1#195#164#195#182'$WHO$'#195#164#195#182#1'False',
    '0'#1'safe_substitute'#1'a.b${a-b c}${who}<x_1>${who}'#1'a.b${a-b c' +
    '}tim<x_1>tim',
    '3'#1'is_valid'#1'$A${}'#1'False',
    '9'#1'substitute'#1'12# {who}# who# {i}'#1'12timtimeye',
    '12'#1'substitute'#1'a-b cwhat<<what>'#195#164#195#182#1'a-b cwhat<' +
    '<what>'#195#164#195#182,
    '12'#1'is_valid'#1'{a.b} a<A>'#10#1'True',
    '0'#1'safe_substitute'#1'$$$${i}${nobody}$what'#1'$${i}${nobody}ham',
    '2'#1'is_valid'#1'<i>&&{a}<<'#1'True',
    '12'#1'get_identifiers'#1' '#1'ids',
    '8'#1'safe_substitute'#1#10#13#10#1#10#13#10,
    '13'#1'substitute'#1#195#164#195#182'what@{a}a-b c'#1#195#164#195#182 +
    'whatA1a-b c',
    '2'#1'get_identifiers'#1'&&WHOwho'#1'ids'#2'WHOwho',
    '6'#1'get_identifiers'#1'$a.b$a.b1'#1'ids'#2'a',
    '9'#1'safe_substitute'#1'a-b c# {WHO}'#1'a-b cbig',
    '7'#1'get_identifiers'#1'$'#195#164#195#182'${1}A${a}'#1'ids'#2'1'#2 +
    'a',
    '3'#1'substitute'#1'${a-b c}${nobody}{'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 1',
    '12'#1'substitute'#1'i'#195#164#195#182'{a.b}{a.b}'#194#133#1'i'#195 +
    #164#195#182'{a.b}{a.b}'#194#133,
    '12'#1'substitute'#1'x_1{'#195#164#195#182'}{i}1{a}'#1'x_1{'#195#164 +
    #195#182'}{i}1{a}',
    '3'#1'substitute'#1'x_11'#1'x_11',
    '0'#1'safe_substitute'#1'${a}$i'#1'A1eye',
    '9'#1'substitute'#1'# {nobody}'#1'!KeyError nobody',
    '9'#1'safe_substitute'#1'# nobody# {a-b c}<i>}# who'#1'# nobody# {a' +
    '-b c}<i>}tim',
    '9'#1'is_valid'#1'# a'#1'True',
    '11'#1'get_identifiers'#1'<WHO>'#226#130#172'{WHO}'#1'ids'#2'WHO',
    '0'#1'safe_substitute'#1'a.b${1}<A>$12'#1'a.b${1}<A>$12',
    '6'#1'is_valid'#1#13#10'${}$nobody'#1'False',
    '14'#1'substitute'#1'$i$WHO<nobody>'#1'!KeyError nobody',
    '13'#1'safe_substitute'#1'@nobody@@@@{nobody}'#1'@nobody@@{nobody}',
    '14'#1'get_identifiers'#1'$i${WHO}nobody'#1'ids',
    '9'#1'is_valid'#1'># A'#1'True',
    '12'#1'get_identifiers'#1'<who><>WHO'#1'ids'#2'W'#2'H'#2'O',
    '3'#1'is_valid'#1'$i'#1'True',
    '10'#1'substitute'#1'.*{nobody}'#1'!KeyError nobody',
    '7'#1'substitute'#1'${}'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 1',
    '14'#1'substitute'#1'1>$a'#1'1>$a',
    '13'#1'substitute'#1#10'@@{nobody}'#1#10'@{nobody}',
    '13'#1'substitute'#1'{}'#1'{}',
    '1'#1'is_valid'#1'%{a}'#195#164#195#182'%i%12'#1'False',
    '10'#1'is_valid'#1'<WHO>..*1'#1'False',
    '0'#1'substitute'#1'${what}$A$$$'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 12',
    '12'#1'substitute'#1'1a.'#1'1a.',
    '7'#1'substitute'#1'$12'#1'dozen',
    '7'#1'substitute'#1'$'#195#164#195#182'<what>${who}'#1'!ValueError ' +
    'Invalid placeholder in string: line 1, col 1',
    '2'#1'substitute'#1'&&&&&&&&12&&'#195#164#195#182'&&'#195#164#195#182 +
    #1'!ValueError Invalid placeholder in string: line 1, col 12',
    '6'#1'safe_substitute'#1'>${a}what'#1'>A1what',
    '3'#1'substitute'#1'$'#195#164#195#182'$12'#1'!ValueError Invalid p' +
    'laceholder in string: line 1, col 1',
    '0'#1'safe_substitute'#1'${WHO}-${x_1}1$1'#1'big-$who1$1',
    '3'#1'get_identifiers'#1'${x_1}$x_1'#196#177'<x_1>'#1'ids'#2'x',
    '6'#1'substitute'#1'$iWHO'#228#184#128'$'#195#164#195#182'$'#1'!Key' +
    'Error iWHO',
    '10'#1'substitute'#1'.*x_1.*'#195#164#195#182'.*{12}.*a-b c'#1'!Val' +
    'ueError Invalid placeholder in string: line 1, col 7',
    '4'#1'is_valid'#1'nobody<12>$a'#13#10#226#128#168#1'True',
    '11'#1'safe_substitute'#1#226#130#172#228#184#128#226#130#172#1#226 +
    #130#172#228#184#128#226#130#172,
    '6'#1'substitute'#1'$'#1'!ValueError Invalid placeholder in string:' +
    ' line 1, col 1',
    '13'#1'is_valid'#1'@{x_1}a.b'#1'True',
    '12'#1'substitute'#1'{1}12<12>'#1'{1}12<12>',
    '4'#1'substitute'#1#195#164#195#182'<1>'#1#195#164#195#182'<1>',
    '4'#1'get_identifiers'#1'$who'#1'ids'#2'who',
    '12'#1'substitute'#1'x_1{}{nobody}ia-b c'#1'x_1{}{nobody}ia-b c',
    '4'#1'get_identifiers'#1'<x_1>'#13#10#1'ids',
    '12'#1'is_valid'#1'what'#1'True',
    '6'#1'get_identifiers'#1'x_1$'#1'ids',
    '5'#1'substitute'#1'${a-b c}'#10'$$$'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 1',
    '5'#1'substitute'#1'who'#195#164#195#182'>>${'#195#164#195#182'}'#1 +
    '!ValueError Invalid placeholder in string: line 1, col 8',
    '10'#1'substitute'#1'WHO.*.*a'#1'WHO.*a',
    '5'#1'safe_substitute'#1'${who}$$$}$$$'#1'tim$$}$$',
    '4'#1'substitute'#1'who${what}$'#195#164#195#182'<1>'#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 11',
    '10'#1'substitute'#1#195#164#195#182'.*i..*.*.*.*{12}'#1#195#164#195 +
    #182'eye..*.*{12}',
    '1'#1'is_valid'#1'A%WHO<%A'#1'True',
    '10'#1'substitute'#1'.*what'#1'ham',
    '12'#1'get_identifiers'#1'x_1{12}'#195#164#195#182'nobody'#1'ids',
    '10'#1'substitute'#1'<x_1>nobody.*{WHO}.*nobody'#1'!KeyError nobody',
    '1'#1'substitute'#1'%{i}'#1'eye',
    '8'#1'substitute'#1'<<'#1'<<',
    '11'#1'is_valid'#1#226#130#172'{a}'#226#130#172'{12}<A>'#226#130#172 +
    '{a}'#1'True',
    '4'#1'is_valid'#1'$A$nobody-<1>'#1'False',
    '10'#1'substitute'#1'.*'#195#164#195#182#1'!ValueError Invalid plac' +
    'eholder in string: line 1, col 2',
    '9'#1'substitute'#1'# {a-b c}# {who}'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 2',
    '7'#1'substitute'#1'}${1}'#1'}one',
    '3'#1'get_identifiers'#1'$A-${A}$a.bwhat'#1'ids'#2'A'#2'a',
    '0'#1'safe_substitute'#1'${a-b c}<i><A>'#1'${a-b c}<i><A>',
    '4'#1'substitute'#1'$'#1'!ValueError Invalid placeholder in string:' +
    ' line 1, col 1',
    '12'#1'substitute'#1'<'#195#164#195#182'>.'#1'<'#195#164#195#182'>.',
    '14'#1'substitute'#1'$whatwhatA${'#195#164#195#182'}'#1'$whatwhatA$' +
    '{'#195#164#195#182'}',
    '12'#1'substitute'#1#10'a-b c<<'#1#10'a-b c<<',
    '10'#1'get_identifiers'#1'.*WHO.*a-b c12'#1'ids'#2'WHO'#2'a',
    '14'#1'get_identifiers'#1#228#184#128'$${x_1}$who$a.b'#1'ids',
    '1'#1'substitute'#1'%{1}<12>'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 1',
    '3'#1'substitute'#1'$$$$who-'#1'$$who-',
    '6'#1'is_valid'#1'$$$$'#1'True',
    '5'#1'substitute'#1'$a-b c${12}${nobody}$$>'#1'!ValueError Invalid ' +
    'placeholder in string: line 1, col 7',
    '8'#1'substitute'#1'${who}'#1'!ValueError Unrecognized named group ' +
    'in pattern',
    '4'#1'substitute'#1'${WHO}$${who}}$WHO'#1'!ValueError Invalid place' +
    'holder in string: line 1, col 1',
    '7'#1'substitute'#1'${nobody}'#1'!KeyError nobody',
    '12'#1'safe_substitute'#1'WHO-'#1'WHO-',
    '8'#1'is_valid'#1'${WHO}'#1'True',
    '11'#1'substitute'#1#226#130#172'12'#1'dozen',
    '1'#1'safe_substitute'#1'%{i}%a.b%{WHO}'#1'eyeA1.bbig',
    '11'#1'substitute'#1#226#130#172'{}-'#226#130#172'{what}'#226#130#172 +
    'a'#226#130#172'1'#1'!ValueError Invalid placeholder in string: lin' +
    'e 1, col 1',
    '0'#1'substitute'#1'$who'#1'tim',
    '0'#1'safe_substitute'#1'$$$${a-b c}>>'#1'$${a-b c}>>',
    '13'#1'get_identifiers'#1'@{A}@{what}@@'#1'ids'#2'A'#2'what',
    '2'#1'substitute'#1'&&&&&&&&'#228#184#128'&&a.b'#1'&&&&'#228#184#128 +
    'A1.b',
    '5'#1'substitute'#1'a-b c'#10#1'a-b c'#10,
    '14'#1'get_identifiers'#1'${what}<<>$$$${a}'#1'ids',
    '0'#1'substitute'#1'<nobody>$$$'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 11',
    '2'#1'is_valid'#1'&&a-b c<who>'#1'True',
    '4'#1'safe_substitute'#1'$'#1'$',
    '13'#1'get_identifiers'#1'@nobody'#1'ids'#2'nobody',
    '14'#1'substitute'#1'$nobody$A'#1'$nobody$A',
    '3'#1'is_valid'#1'WHO${}who<who>'#1'False',
    '6'#1'substitute'#1'$AWHO$who${12}'#1'!KeyError AWHO',
    '14'#1'safe_substitute'#1'$x_1${'#195#164#195#182'}${A}$'#1'!ValueE' +
    'rror Unrecognized named group in pattern',
    '2'#1'get_identifiers'#1'what-&&a'#1'ids'#2'a',
    '0'#1'substitute'#1'$$$'#1'!ValueError Invalid placeholder in strin' +
    'g: line 1, col 3',
    '10'#1'substitute'#1'>.*who<1>'#1'>tim<1>',
    '10'#1'is_valid'#1#196#177'<<'#1'True',
    '0'#1'substitute'#1'whatx_1'#1'whatx_1',
    '13'#1'safe_substitute'#1'@what@{12}'#1'ham@{12}',
    '8'#1'substitute'#1'<<12>$$$'#1'!ValueError Unrecognized named grou' +
    'p in pattern',
    '7'#1'substitute'#1'$a-b c$'#195#164#195#182'$aa${a.b}'#1'!ValueErr' +
    'or Invalid placeholder in string: line 1, col 1',
    '1'#1'safe_substitute'#1'%%'#1'%',
    '0'#1'safe_substitute'#1'${i}${1}'#196#177'A'#1'eye${1}'#196#177'A',
    '13'#1'get_identifiers'#1'<a-b c><x_1>'#1'ids',
    '12'#1'get_identifiers'#1'whata.b'#1'ids',
    '13'#1'substitute'#1'@a.b@@@'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 6',
    '3'#1'get_identifiers'#1'a'#1'ids',
    '1'#1'substitute'#1'a.b'#1'a.b',
    '11'#1'is_valid'#1'i'#1'True',
    '5'#1'get_identifiers'#1'$a-b c$<a.b>>>${what}'#1'ids'#2'a'#2'what',
    '5'#1'is_valid'#1'$$'#1'True',
    '7'#1'get_identifiers'#1'$1${nobody}'#1'ids'#2'1'#2'nobody',
    '10'#1'is_valid'#1'.*{nobody}.*a-b c.*'#1'False',
    '5'#1'substitute'#1#226#128#168'$WHO'#1#226#128#168'big',
    '4'#1'substitute'#1'$nobody$A'#1'!KeyError nobody',
    '1'#1'get_identifiers'#1'%a-b c%%%<>'#1'ids'#2'a',
    '12'#1'substitute'#1'{who}'#1'{who}',
    '2'#1'substitute'#1'&&{a}&&{12}x_1<what>1'#1'!ValueError Invalid pl' +
    'aceholder in string: line 1, col 7',
    '6'#1'substitute'#1'$$$-$what$x'#1'!ValueError Invalid placeholder ' +
    'in string: line 1, col 3',
    '1'#1'get_identifiers'#1'%%%A<%{a}'#1'ids'#2'A'#2'a',
    '9'#1'safe_substitute'#1'# i# x_1# 12# WHO<nobody>'#1'eye$who# 12bi' +
    'g<nobody>',
    '7'#1'is_valid'#1'Anobody$12'#226#128#168#1'True',
    '0'#1'get_identifiers'#1'who$a$a-b c${1}'#1'ids'#2'a',
    '13'#1'safe_substitute'#1'@'#195#164#195#182#1'@'#195#164#195#182,
    '3'#1'is_valid'#1'${x_1}<<${a}${A}'#1'False',
    '3'#1'safe_substitute'#1'${nobody}$a-b c$x$a-b c$a-b c'#1'${nobody}' +
    'A1-b c$xA1-b cA1-b c',
    '14'#1'substitute'#1'$$$$a.b'#195#164#195#182'-'#1'$$a.b'#195#164#195 +
    #182'-',
    '0'#1'safe_substitute'#1'$x_1'#1'$who',
    '12'#1'substitute'#1'iwhoa-b c{what}'#1'iwhoa-b c{what}',
    '9'#1'substitute'#1'# 12# 12'#195#164#195#182#1'!ValueError Invalid' +
    ' placeholder in string: line 1, col 2',
    '4'#1'safe_substitute'#1'$1$-${}'#228#184#128#1'$1$-${}'#228#184#128,
    '8'#1'get_identifiers'#1'12'#1'ids',
    '14'#1'substitute'#1'$$${x_1}'#1'$${x_1}',
    '2'#1'get_identifiers'#1'&&&&&&&&&&'#1'ids',
    '6'#1'substitute'#1'. $<'#1'!ValueError Invalid placeholder in stri' +
    'ng: line 1, col 3',
    '1'#1'get_identifiers'#1'%who%whatx_1%{}%i'#1'ids'#2'who'#2'whatx_1' +
    #2'i',
    '10'#1'substitute'#1#196#177'.*{nobody}.*what'#1'!KeyError nobody',
    '2'#1'get_identifiers'#1'&&{'#195#164#195#182'}&&{WHO}<a>&&{nobody}' +
    '&&&&'#1'ids'#2'WHO'#2'nobody',
    '3'#1'safe_substitute'#1'${'#195#164#195#182'}who'#1'${'#195#164#195 +
    #182'}who',
    '12'#1'substitute'#1'{A}<who>{1}'#1'capital<who>{1}',
    '14'#1'substitute'#1'$WHO${1}'#1'$WHO${1}',
    '9'#1'is_valid'#1'# who'#1'True',
    '4'#1'substitute'#1'$i'#228#184#128'>>${nobody}$12'#1'!KeyError nob' +
    'ody',
    '2'#1'substitute'#1'&&{nobody}<x_1>'#1'!KeyError nobody',
    '4'#1'safe_substitute'#1'$$$nobody$$$'#1'$$nobody$$',
    '0'#1'substitute'#1'$'#1'!ValueError Invalid placeholder in string:' +
    ' line 1, col 1',
    '9'#1'substitute'#1'# {A}# a-b c'#196#177'# what# A'#1'capitalA1-b ' +
    'c'#196#177'hamcapital',
    '13'#1'substitute'#1'what@i@a-b c@12'#1'!ValueError Invalid placeho' +
    'lder in string: line 1, col 12',
    '11'#1'substitute'#1#226#130#172'WHO'#1'big',
    '11'#1'substitute'#1#226#130#172'a-b c1<>'#1'A1-b c1<>',
    '8'#1'is_valid'#1'${who}'#1'True',
    '8'#1'substitute'#1'a-b c>>${what}'#1'!ValueError Unrecognized name' +
    'd group in pattern',
    '6'#1'substitute'#1#194#133'$12'#13#10#1'!ValueError Invalid placeh' +
    'older in string: line 2, col 1',
    '8'#1'safe_substitute'#1'${WHO}'#1'!ValueError Unrecognized named g' +
    'roup in pattern',
    '7'#1'substitute'#1'$$1'#194#133#1'$1'#194#133,
    '3'#1'get_identifiers'#1'$a.b'#1'ids'#2'a',
    '2'#1'substitute'#1'>'#1'>',
    '4'#1'is_valid'#1'${who}$$$$who'#1'True',
    '1'#1'get_identifiers'#1'%a.b'#195#164#195#182'a-b c'#194#133'%12'#1 +
    'ids'#2'a',
    '12'#1'is_valid'#1'12'#228#184#128'{what}{'#195#164#195#182'}'#1'Tr' +
    'ue',
    '2'#1'substitute'#1'<nobody>&&12'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 10',
    '8'#1'get_identifiers'#1'${A}$$$a.bWHO${a-b c}'#1'!ValueError Unrec' +
    'ognized named group in pattern',
    '0'#1'substitute'#1'$$WHO'#1'$WHO',
    '13'#1'get_identifiers'#1'@what>>'#1'ids'#2'what',
    '14'#1'substitute'#1'A'#1'A',
    '1'#1'substitute'#1#10'%{nobody}%{WHO}'#1'!KeyError nobody',
    '6'#1'substitute'#1'$$$nobody${x_1}'#1'!KeyError nobody',
    '11'#1'get_identifiers'#1'<'#195#164#195#182'>'#1'ids',
    '0'#1'safe_substitute'#1'${WHO}{'#1'big{',
    '9'#1'safe_substitute'#1'>><who>a# a.b'#1'>><who>aA1.b',
    '6'#1'get_identifiers'#1#228#184#128#1'ids',
    '13'#1'get_identifiers'#1' @a-b c@{'#195#164#195#182'}a.b@what'#1'i' +
    'ds'#2'a'#2'what',
    '8'#1'substitute'#1'$${}$nobody'#1'!KeyError nobody',
    '9'#1'is_valid'#1'# {12}# Ax_1what'#1'False',
    '8'#1'substitute'#1'<who>'#1'<who>',
    '11'#1'safe_substitute'#1'a.b'#226#130#172'{a}'#226#128#168'{'#1'a.' +
    'bA1'#226#128#168'{',
    '13'#1'safe_substitute'#1'<WHO>@{x_1}@12@who@@'#1'<WHO>$who@12tim@',
    '4'#1'substitute'#1'>x_1$aa.b'#1'!KeyError aa',
    '8'#1'safe_substitute'#1'${WHO}$a${a.b}'#1'!ValueError Unrecognized' +
    ' named group in pattern',
    '14'#1'substitute'#1'who$what'#1'who$what',
    '13'#1'get_identifiers'#1'>@{WHO}@'#1'ids'#2'WHO',
    '0'#1'is_valid'#1#10'$nobody}$what$'#1'False',
    '12'#1'safe_substitute'#1#196#177'what12a.b{a.b}'#1#196#177'what12a' +
    '.b{a.b}',
    '13'#1'is_valid'#1'@a.b<'#195#164#195#182'>$x@{a.b}'#1'True',
    '3'#1'substitute'#1'${1}<what><a>'#1'!ValueError Invalid placeholde' +
    'r in string: line 1, col 1',
    '2'#1'safe_substitute'#1'who'#1'who',
    '2'#1'get_identifiers'#1'<A>&&{WHO}'#1'ids'#2'WHO',
    '3'#1'safe_substitute'#1'$$$${a}'#1'$${a}',
    '7'#1'substitute'#1'${i}'#1'eye',
    '10'#1'substitute'#1'}.*x_1.*A'#1'}$whocapital',
    '13'#1'get_identifiers'#1'@@{a}@{1}'#1'ids',
    '6'#1'substitute'#1'$nobody$what<WHO>${WHO}a-b c'#1'!KeyError nobod' +
    'y',
    '11'#1'get_identifiers'#1'12x_1'#1'ids',
    '2'#1'substitute'#1'&&i'#1'eye',
    '12'#1'safe_substitute'#1'whowho'#1'whowho',
    '14'#1'substitute'#1#228#184#128'A$a-b c${nobody}'#1#228#184#128'A$' +
    'a-b c${nobody}',
    '0'#1'get_identifiers'#1'nobody${a}what'#1'ids'#2'a',
    '13'#1'safe_substitute'#1'x_1'#1'x_1',
    '2'#1'get_identifiers'#1'&&&&&&<12>1&&{}'#1'ids',
    '10'#1'is_valid'#1'.*{a.b}.*a-b c.*.*.*{A} '#1'False',
    '0'#1'substitute'#1'$nobodywhat${i}>>'#1'!KeyError nobodywhat',
    '9'#1'safe_substitute'#1'-<what>i# who# nobody'#1'-<what>itim# nobo' +
    'dy',
    '7'#1'safe_substitute'#1#196#177'${A}$1${WHO}'#1#196#177'capitalone' +
    'big',
    '9'#1'is_valid'#1'# what# # '#226#128#168#1'True',
    '8'#1'substitute'#1'$i<'#195#164#195#182'>'#194#133'$$$>>'#1'!Value' +
    'Error Unrecognized named group in pattern',
    '6'#1'get_identifiers'#1'${1}'#13#10'$a-b c'#1'ids'#2'a',
    '8'#1'get_identifiers'#1'<a.b>'#1'ids',
    '10'#1'is_valid'#1'>>'#1'True',
    '11'#1'safe_substitute'#1'x_1'#226#130#172'{i}'#226#130#172'i'#1'x_' +
    '1eyeeye',
    '8'#1'is_valid'#1'$$${1}'#1'True',
    '14'#1'substitute'#1'$12'#1'$12',
    '6'#1'get_identifiers'#1'{a'#1'ids',
    '3'#1'substitute'#1'${A}${WHO}<'#195#164#195#182'>$a-b c'#1'capital' +
    'big<'#195#164#195#182'>A1-b c',
    '4'#1'substitute'#1'${who}$-'#1'!ValueError Invalid placeholder in ' +
    'string: line 1, col 7',
    '1'#1'is_valid'#1#10#1'True',
    '7'#1'is_valid'#1'<A>'#1'True',
    '3'#1'substitute'#1'$$who$A'#1'$whocapital',
    '0'#1'substitute'#1'${1}$a$'#195#164#195#182'${WHO}.'#1'!ValueError' +
    ' Invalid placeholder in string: line 1, col 1',
    '5'#1'substitute'#1'$$A'#1'$A',
    '2'#1'is_valid'#1'&&{a}'#1'True',
    '4'#1'safe_substitute'#1'${x_1}$$$i'#1'${x_1}$eye',
    '5'#1'substitute'#1'-$$${what}<what>'#1'-$ham<what>',
    '4'#1'safe_substitute'#1'${WHO}'#10'$<'#1'${WHO}'#10'$<',
    '8'#1'get_identifiers'#1'${who}$x_1$$$${nobody}$WHO'#1'!ValueError ' +
    'Unrecognized named group in pattern',
    '2'#1'substitute'#1'&&&&{a-b c}&&x_1'#10#1'&&{a-b c}$who'#10,
    '13'#1'safe_substitute'#1'@{1}1<>@a.b'#1'@{1}1<>dots',
    '5'#1'get_identifiers'#1'${12}<a.b>'#1'ids',
    '12'#1'substitute'#1'1'#1'1',
    '0'#1'substitute'#1'<who>12'#1'<who>12',
    '12'#1'is_valid'#1'{WHO}'#1'True',
    '0'#1'substitute'#1'$nobody${A}'#1'!KeyError nobody',
    '12'#1'substitute'#1#1,
    '7'#1'substitute'#1'$$'#1'$',
    '6'#1'is_valid'#1'a-b c$$$nobody$'#228#184#128#1'False',
    '14'#1'safe_substitute'#1'$$x_1>>${a}'#228#184#128#1'$x_1>>${a}'#228 +
    #184#128,
    '8'#1'is_valid'#1'a.b'#1'True',
    '10'#1'substitute'#1'.<WHO>'#1'.<WHO>',
    '13'#1'is_valid'#1'a-b c@{12}A'#1'False',
    '8'#1'get_identifiers'#1'.1$x'#1'ids'#2'x',
    '10'#1'substitute'#1'.*{what}.*12'#10'.*'#195#164#195#182#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 10',
    '9'#1'get_identifiers'#1'# '#1'ids',
    '3'#1'is_valid'#1'$i$$$'#1'False',
    '1'#1'is_valid'#1'%1x_1%{nobody}'#1'False',
    '12'#1'get_identifiers'#1'x_1a12'#195#164#195#182#1'ids',
    '0'#1'substitute'#1'$Ai$x_1'#1'!KeyError Ai',
    '1'#1'get_identifiers'#1'%%%{i}%{A}%{what}<what>'#1'ids'#2'i'#2'A'#2 +
    'what',
    '4'#1'safe_substitute'#1'$WHO$'#1'$WHO$',
    '3'#1'substitute'#1'${a}'#1'A1',
    '13'#1'substitute'#1'@{nobody}'#1'!KeyError nobody',
    '5'#1'get_identifiers'#1'$$${WHO}<-$nobody'#1'ids'#2'WHO'#2'nobody',
    '7'#1'safe_substitute'#1'${12}$x_1$A'#228#184#128'12'#1'dozen$x_1$A' +
    #228#184#128'12',
    '3'#1'is_valid'#1'who'#1'True',
    '13'#1'substitute'#1'x_1@{who}{@nobody@{'#195#164#195#182'}'#1'!Key' +
    'Error nobody',
    '6'#1'substitute'#1'$who-$$$WHO'#1'tim-$big',
    '14'#1'substitute'#1'$whowhat$what'#1'$whowhat$what',
    '11'#1'is_valid'#1#226#130#172#228#184#128'<WHO>'#226#130#172#226#130 +
    #172#226#130#172#1'False',
    '1'#1'get_identifiers'#1'%who'#1'ids'#2'who',
    '2'#1'substitute'#1'&&12&&&&12&&'#1'!ValueError Invalid placeholder' +
    ' in string: line 1, col 2',
    '14'#1'substitute'#1'$x_1$x_1$'#1'!ValueError Unrecognized named gr' +
    'oup in pattern',
    '8'#1'is_valid'#1'$12'#1'True',
    '9'#1'get_identifiers'#1'# nobody'#1'ids'#2'nobody',
    '7'#1'get_identifiers'#1'$a$12>><<'#1'ids'#2'12',
    '13'#1'is_valid'#1'@WHO'#1'True',
    '12'#1'substitute'#1'a{}{a}'#1'a{}{a}',
    '12'#1'get_identifiers'#1'x_1{i}{a}x_1'#1'ids',
    '14'#1'substitute'#1'who$$$what'#1'who$$what',
    '7'#1'substitute'#1'$what$'#195#164#195#182'<who>$nobody'#1'!ValueE' +
    'rror Invalid placeholder in string: line 1, col 1',
    '13'#1'get_identifiers'#1'i1'#196#177#1'ids',
    '14'#1'is_valid'#1#228#184#128#1'True');
  WORDS: array[0..299] of string = (
    '-B- '#195#159#1#226#128#137#1'-b- '#195#159,
    'xb'#195#132'A'#1#1'Xb'#195#164'a',
    #226#128#137#195#164'a-'#199#134' A'#1' '#1#226#128#137#195#164'a-'#199 +
    #134' A',
    'xx'#9#195#164#9#1#1'Xx '#195#132,
    #199#134#9'x '#206#163'b '#1'x'#1#199#133#9'x '#207#131'b ',
    #206#163'Ab'#9' '#195#164#196#176'b'#9'a'#1#1#206#163'ab '#195#132'i' +
    #204#135'b A',
    #199#134#199#134#196#176'b-b'#9'xb'#226#128#137#194#160#1'-'#1#199#133 +
    #199#134'i'#204#135'b-B'#9'xb'#226#128#137#194#160,
    #9#1' '#1#9,
    #206#163#9#195#159' '#206#163#9'Axb'#195#164'x'#1#1#206#163' Ss '#206 +
    #163' Axb'#195#164'x',
    #9#226#128#137#9' a'#206#163' '#1'-'#1#9#226#128#137#9' a'#207#130' ',
    'b-'#1' '#1'B-',
    #239#172#129'-'#1#1'Fi-',
    'aB'#226#128#137'B'#226#128#137#1'-'#1'Ab'#226#128#137'b'#226#128#137,
    #206#163'A'#226#128#137'B'#1'-'#1#206#163'a'#226#128#137'b',
    #1' '#1,
    '-'#194#160'Ba-'#1'-'#1'-'#194#160'ba-',
    #199#134'A'#9'x'#226#128#137'b'#195#159#207#131#207#131#195#132#195 +
    #159#1#1#199#133'a X B'#195#159#207#131#207#131#195#164#195#159,
    #195#159#195#159'-'#196#176#195#132'B-a'#206#163#199#134#1'-'#1'Ss'#195 +
    #159'-'#196#176#195#164'b-A'#207#131#199#134,
    'a'#194#160#195#164#199#134#1' '#1'A'#194#160#195#164#199#134,
    #239#172#129#199#134#206#163#206#163#226#128#137'a'#207#131#196#176 +
    #206#163#1'-'#1'Fi'#199#134#207#131#207#130#226#128#137'a'#207#131'i' +
    #204#135#207#130,
    #196#176#1' '#1#196#176,
    #9'-'#1#1'-',
    'a'#1'-'#1'A',
    #199#134#226#128#137'b '#195#164#199#134#226#128#137'b'#1' '#1#199#133 +
    #226#128#137'b '#195#132#199#134#226#128#137'b',
    'x'#196#176'-'#195#164#206#163#199#134'b'#195#164#1'x'#1'x'#196#176 +
    '-'#195#164#207#131#199#134'b'#195#164,
    #239#172#129'xx'#239#172#129#206#163#1'x'#1'FixxFi'#207#130,
    'A'#1'x'#1'A',
    #226#128#137'-'#195#159#199#134#207#131'A'#1#1'-'#195#159#199#134#207 +
    #131'a',
    'aBa'#195#159' '#1#226#128#137#1'Aba'#195#159' ',
    'a-'#195#132'-'#1'-'#1'A-'#195#132'-',
    'a'#195#159#9'b'#1#1'A'#195#159' B',
    #194#160#196#176'bA'#194#160#199#134#207#131#196#176#226#128#137#195 +
    #132'-'#1#1#196#176'ba '#199#133#207#131'i'#204#135' '#195#132'-',
    'B'#239#172#129#194#160#239#172#129#226#128#137#1'-'#1'B'#239#172#129 +
    #194#160#239#172#129#226#128#137,
    #1'-'#1,
    #207#131#196#176#199#134#1#1#206#163'i'#204#135#199#134,
    'B'#9#207#131#1' '#1'B'#9#207#131,
    #195#164#194#160'B'#1' '#1#195#132#194#160'b',
    'B'#226#128#137#196#176'A'#1#1'B '#196#176'a',
    #199#134'-'#207#131'B'#226#128#137#239#172#129#195#132'A'#239#172#129 +
    'B'#1#226#128#137#1#199#133'-'#207#131'b'#226#128#137'Fi'#195#164'a' +
    #239#172#129'b',
    'a'#207#131#239#172#129#194#160#195#132' '#226#128#137#1' '#1'A'#207 +
    #131#239#172#129#194#160#195#164' '#226#128#137,
    #196#176#195#164#1' '#1#196#176#195#164,
    #1' '#1,
    #199#134'b'#195#132#1#1#199#133'b'#195#164,
    #1'-'#1,
    '-'#9#9'b'#196#176#1#1'- Bi'#204#135,
    'b'#206#163' '#207#131#9'A'#1#226#128#137#1'B'#207#130' '#207#131#9 +
    'a',
    'xx'#195#164'BBx'#196#176#195#159#194#160'A'#199#134#1'-'#1'Xx'#195 +
    #164'bbxi'#204#135#195#159#194#160'a'#199#134,
    'x'#207#131#226#128#137' '#1' '#1'X'#207#131#226#128#137' ',
    #239#172#129#195#164'xb-Ab '#1#1'Fi'#195#164'xb-ab',
    #239#172#129'aa'#1#1'Fiaa',
    #226#128#137#1' '#1#226#128#137,
    #1#1,
    #206#163#195#159#195#132#1'-'#1#206#163#195#159#195#164,
    ' '#206#163#206#163' '#207#131#9#206#163#226#128#137#195#164#1#226#128 +
    #137#1' '#207#131#207#130' '#207#131#9#207#131#226#128#137#195#132,
    'B'#1#226#128#137#1'B',
    #194#160'A'#206#163#207#131'A'#199#134#1#1'A'#207#131#207#131'a'#199 +
    #134,
    #1#1,
    'B'#195#159#1'-'#1'B'#195#159,
    #195#164#207#131#207#131#195#164#199#134'B'#207#131#195#159#1'-'#1#195 +
    #132#207#131#207#131#195#164#199#134'b'#207#131#195#159,
    #195#132'a'#207#131#194#160#239#172#129'xb'#207#131'b '#1'-'#1#195#132 +
    'a'#207#131#194#160#239#172#129'xb'#207#131'b ',
    #195#164#195#132' '#195#132#195#159#195#132' '#195#159'-'#239#172#129 +
    ' '#1'x'#1#195#132#195#164' '#195#164#195#159#195#164' '#195#159'-'#239 +
    #172#129' ',
    #226#128#137' '#195#132#207#131#196#176' '#1#1#195#132#207#131'i'#204 +
    #135,
    #195#159#1#1'Ss',
    #206#163#226#128#137#206#163#1'x'#1#206#163#226#128#137#207#131,
    #1'x'#1,
    #1#1,
    ' x'#195#132'A '#9#1'-'#1' x'#195#164'a '#9,
    #199#134#226#128#137'B'#194#160#207#131#239#172#129'x-xa'#1'x'#1#199 +
    #133#226#128#137'b'#194#160#207#131#239#172#129'x-xA',
    #195#132#196#176#195#159'a'#199#134'A '#9'B'#194#160#1#1#195#132'i'#204 +
    #135#195#159'a'#199#134'a B',
    #194#160#207#131#195#164'bx'#207#131#1#1#206#163#195#164'bx'#207#131,
    'A'#207#131#226#128#137'x'#9'a'#206#163#199#134#1#1'A'#207#131' X A' +
    #207#131#199#134,
    'a'#199#134#199#134'A-'#9#195#164'b'#226#128#137'a'#239#172#129#1#1 +
    'A'#199#134#199#134'a- '#195#132'b A'#239#172#129,
    #195#164#207#131#207#131#1'-'#1#195#132#207#131#207#131,
    #239#172#129#199#134#199#134'x'#239#172#129#199#134#207#131#226#128 +
    #137#195#164#1'x'#1'Fi'#199#134#199#134'xFi'#199#134#207#131#226#128 +
    #137#195#164,
    #239#172#129#1#226#128#137#1'Fi',
    #199#134'xBb'#1#226#128#137#1#199#133'xbb',
    #196#176#195#164#1#1#196#176#195#164,
    #195#164'-'#226#128#137#9#226#128#137#226#128#137#226#128#137#195#159 +
    #195#164'b'#1'x'#1#195#132'-'#226#128#137#9#226#128#137#226#128#137 +
    #226#128#137#195#159#195#164'b',
    'A'#226#128#137#196#176#199#134#226#128#137#207#131#207#131#196#176 +
    #206#163#194#160#196#176#1'-'#1'A'#226#128#137'i'#204#135#199#134#226 +
    #128#137#207#131#207#131'i'#204#135#207#130#194#160'i'#204#135,
    'Ax'#199#134'-'#226#128#137'- -Aaa'#1'-'#1'Ax'#199#134'-'#226#128#137 +
    '- -Aaa',
    ' '#195#164'A'#226#128#137#226#128#137#239#172#129#1#1#195#132'a Fi',
    #9#199#134'ax '#194#160#1#1#199#133'ax',
    #1' '#1,
    #1'-'#1,
    #195#159'Bb'#226#128#137'bb'#199#134#226#128#137' '#195#159#1'-'#1'S' +
    'sbb'#226#128#137'bb'#199#134#226#128#137' '#195#159,
    'A'#226#128#137#195#159#195#164#207#131#1' '#1'A'#226#128#137#195#159 +
    #195#164#207#131,
    'x'#195#164#199#134'x'#1' '#1'X'#195#164#199#134'x',
    'BAA'#199#134#239#172#129'B'#207#131#9' '#196#176#195#159#1'-'#1'Ba' +
    'a'#199#134#239#172#129'b'#207#131#9' i'#204#135#195#159,
    'x'#195#132#207#131#226#128#137'A'#206#163#195#159'A'#195#159#1' '#1 +
    'X'#195#164#207#131#226#128#137'a'#207#131#195#159'a'#195#159,
    #1#226#128#137#1,
    #9'b'#195#132#1#1'B'#195#164,
    #9'bb'#1'x'#1#9'bb',
    #9'-a'#207#131'b'#206#163'xx'#1'-'#1#9'-A'#207#131'b'#207#131'xx',
    #226#128#137'a-'#9'x'#195#159#195#164#239#172#129#194#160#1'-'#1#226 +
    #128#137'a-'#9'x'#195#159#195#164#239#172#129#194#160,
    #196#176#195#164#9#195#164#194#160#226#128#137'A-b'#1#226#128#137#1 +
    #196#176#195#164#9#195#164#194#160#226#128#137'A-b',
    #226#128#137'xA'#195#132#207#131#199#134#9'- '#9#1#1'Xa'#195#164#207 +
    #131#199#134' -',
    #206#163#207#131#9#9'-'#226#128#137' '#196#176#1#1#206#163#207#131' ' +
    '- '#196#176,
    #199#134#206#163#206#163'A'#1#1#199#133#207#131#207#131'a',
    #195#132'x'#1#226#128#137#1#195#132'x',
    #226#128#137#196#176#195#132#206#163#206#163#194#160#194#160'A'#226 +
    #128#137'B'#196#176#1'x'#1#226#128#137'i'#204#135#195#164#207#131#207 +
    #130#194#160#194#160'a'#226#128#137'bi'#204#135,
    'ax'#196#176#195#159#1#1'Axi'#204#135#195#159,
    'B'#196#176#199#134'A '#1'-'#1'Bi'#204#135#199#134'a ',
    'a'#226#128#137'A'#1'x'#1'A'#226#128#137'a',
    #226#128#137#196#176'a'#196#176'b'#206#163'a'#1#1#196#176'ai'#204#135 +
    'b'#207#131'a',
    #195#159'x A'#199#134#195#164'x'#1' '#1'Ssx A'#199#134#195#164'x',
    'ab-'#206#163'a'#1#1'Ab-'#207#131'a',
    '-BAbxA '#1#226#128#137#1'-babxa ',
    #195#164#195#159' x'#226#128#137#207#131'b'#1#1#195#132#195#159' X ' +
    #206#163'b',
    #9'bxB'#196#176#195#164#9#9#195#159#1#1'Bxbi'#204#135#195#164' Ss',
    #207#131#1#1#206#163,
    #226#128#137#194#160#195#132' '#206#163#1' '#1#226#128#137#194#160#195 +
    #164' '#206#163,
    #9'b'#206#163#199#134#206#163#195#132#1' '#1#9'b'#207#131#199#134#207 +
    #131#195#164,
    #206#163#195#164'bB'#194#160#207#131#9'xa'#226#128#137#196#176#1'x'#1 +
    #206#163#195#164'bb'#194#160#207#131#9'xA'#226#128#137'i'#204#135,
    #206#163#196#176#195#159#194#160#9#1#1#206#163'i'#204#135#195#159,
    #1'-'#1,
    #195#164'a-'#199#134#9#199#134#1#1#195#132'a-'#199#134' '#199#133,
    'a'#207#131#1' '#1'A'#207#131,
    #1'x'#1,
    ' '#206#163#199#134#9#1#1#206#163#199#134,
    #199#134#9#195#159#239#172#129#195#159#239#172#129#195#159'a'#1'x'#1 +
    #199#133#9#195#159#239#172#129#195#159#239#172#129#195#159'a',
    #195#132'Ax'#194#160#1' '#1#195#132'ax'#194#160,
    'xAa'#196#176#207#131#9' A'#196#176'ba'#1#1'Xaai'#204#135#207#131' ' +
    'Ai'#204#135'ba',
    #194#160#1'x'#1#194#160,
    'x'#207#131#199#134'A'#195#132'-'#207#131#9#1#226#128#137#1'X'#207#131 +
    #199#134'a'#195#164'-'#207#131#9,
    #194#160'xAb'#1#1'Xab',
    #194#160#1'-'#1#194#160,
    'b'#195#164#194#160#207#131#199#134'A'#226#128#137#199#134'a '#1#1'B' +
    #195#164' '#206#163#199#134'a '#199#133'a',
    #194#160'x'#1#226#128#137#1#194#160'x',
    'aB'#1#1'Ab',
    'B'#1'-'#1'B',
    #199#134'baB'#1#1#199#133'bab',
    'Aa A'#1'x'#1'Aa a',
    'bB'#195#132'a'#195#159#9#226#128#137#1#1'Bb'#195#164'a'#195#159,
    #195#159#195#164#207#131'BxA'#1'-'#1'Ss'#195#164#207#131'bxa',
    #194#160#1#1,
    'B'#195#164#195#132#239#172#129'A'#207#131#195#132' '#207#131#1#1'B' +
    #195#164#195#164#239#172#129'a'#207#131#195#164' '#206#163,
    #206#163#199#134'-xb'#1'-'#1#206#163#199#134'-Xb',
    #207#131#194#160#206#163#194#160#194#160#206#163#199#134'b'#195#159 +
    '-'#1#1#206#163' '#206#163' '#206#163#199#134'b'#195#159'-',
    'b- '#206#163'-'#239#172#129#195#159#239#172#129#1#1'B- '#206#163'-' +
    #239#172#129#195#159#239#172#129,
    #1'-'#1,
    #226#128#137#195#164#239#172#129'aaAb'#195#132'-'#1#1#195#132#239#172 +
    #129'aaab'#195#164'-',
    #226#128#137'x'#195#132#195#164#1#226#128#137#1#226#128#137'X'#195#164 +
    #195#164,
    #199#134#206#163'B'#1' '#1#199#133#207#131'b',
    #195#159#9'B'#195#132#226#128#137#9#9#207#131#1#1'Ss B'#195#164' '#206 +
    #163,
    #1' '#1,
    'bab'#195#159#195#164'b'#1'x'#1'Bab'#195#159#195#164'b',
    #194#160#226#128#137#194#160#207#131#1#1#206#163,
    #9#207#131#207#131#194#160'B '#1'-'#1#9#207#131#207#131#194#160'b ',
    ' '#195#159#9#1#226#128#137#1' '#195#159#9,
    'x'#206#163#199#134'a'#206#163#206#163#196#176'A'#195#164#1'-'#1'X'#207 +
    #131#199#134'a'#207#131#207#131'i'#204#135'a'#195#164,
    #226#128#137#195#159' '#9#9#1#1'Ss',
    #195#159#199#134#195#132#195#159#194#160#194#160'BbA'#1'-'#1'Ss'#199 +
    #134#195#164#195#159#194#160#194#160'bba',
    'A'#194#160#199#134#9#1#1'A '#199#133,
    #199#134'b'#196#176#206#163#239#172#129#1' '#1#199#133'bi'#204#135#207 +
    #131#239#172#129,
    '  '#206#163'-'#206#163' '#1'-'#1'  '#207#131'-'#206#163' ',
    #194#160'Ax-'#194#160#1'-'#1#194#160'ax-'#194#160,
    #195#159#195#132#207#131#226#128#137'b'#239#172#129'A'#194#160#1#226 +
    #128#137#1'Ss'#195#164#207#131#226#128#137'B'#239#172#129'a'#194#160,
    #199#134#196#176#9' '#207#131#195#159'a'#194#160'x'#1#1#199#133'i'#204 +
    #135' '#206#163#195#159'a X',
    ' '#9'b'#195#159#194#160#1' '#1' '#9'b'#195#159#194#160,
    #226#128#137#239#172#129#1#1'Fi',
    #195#164#239#172#129'x'#195#159#199#134#9#1'x'#1#195#132#239#172#129 +
    'xSs'#199#134#9,
    'A'#195#164#1#1'A'#195#164,
    'A-'#239#172#129#195#132#9#195#164#195#159#1'x'#1'A-'#239#172#129#195 +
    #164#9#195#164#195#159,
    ' B-x'#1' '#1' B-x',
    'A'#207#131#226#128#137#196#176#1#1'A'#207#131' '#196#176,
    #207#131#206#163#1'x'#1#206#163#207#130,
    #239#172#129#195#132' '#9#196#176'x'#194#160' '#207#131#1#1'Fi'#195 +
    #164' '#196#176'x '#206#163,
    #194#160'-b'#206#163'A'#1' '#1#194#160'-b'#207#131'a',
    #199#134#207#131#195#159#9'B'#207#131#199#134#199#134#206#163#1'-'#1 +
    #199#133#207#131#195#159#9'b'#207#131#199#134#199#134#207#130,
    'a'#1'-'#1'A',
    #196#176#1#1#196#176,
    #207#131#226#128#137#1#226#128#137#1#206#163#226#128#137,
    'A'#239#172#129'AA'#1#1'A'#239#172#129'aa',
    'b'#207#131#195#159#206#163#239#172#129#226#128#137' '#239#172#129#195 +
    #132#1' '#1'B'#207#131#195#159#207#131#239#172#129#226#128#137' Fi'#195 +
    #164,
    #199#134#199#134#206#163#195#159'x'#207#131#1#1#199#133#199#134#207 +
    #131#195#159'x'#207#131,
    'b'#226#128#137'  -bb B'#1#1'B -bb B',
    #1#226#128#137#1,
    #1#1,
    #239#172#129#195#159#194#160'A'#226#128#137#207#131#206#163' '#194#160 +
    #195#164#1'x'#1'Fi'#195#159#194#160'a'#226#128#137#207#131#207#130' ' +
    #194#160#195#164,
    #1'x'#1,
    'A'#226#128#137#1'-'#1'A'#226#128#137,
    #194#160#194#160#195#132#239#172#129#239#172#129#194#160'xa'#226#128 +
    #137#195#164#1#1#195#132#239#172#129#239#172#129' Xa '#195#132,
    #194#160#1'-'#1#194#160,
    '-'#195#164#206#163'x a'#239#172#129'b'#206#163'a'#1#1'-'#195#164#207 +
    #131'x A'#239#172#129'b'#207#131'a',
    #239#172#129#195#164#1'x'#1'Fi'#195#164,
    #195#159#195#164'A'#199#134#195#164#239#172#129'BbxB'#226#128#137#1 +
    #226#128#137#1'Ss'#195#164'a'#199#134#195#164#239#172#129'bbxb'#226 +
    #128#137,
    '-'#1' '#1'-',
    #195#132#196#176#195#159#1'x'#1#195#132'i'#204#135#195#159,
    'Bb'#9#196#176'B'#194#160#1'x'#1'Bb'#9'i'#204#135'b'#194#160,
    #239#172#129'A'#1'x'#1'Fia',
    'b'#206#163#195#164#194#160'-'#194#160#1'x'#1'B'#207#131#195#164#194 +
    #160'-'#194#160,
    #195#132'b'#207#131#195#164'Bx xxA'#239#172#129#1#1#195#132'b'#207#131 +
    #195#164'bx Xxa'#239#172#129,
    '-xa'#9' a'#1' '#1'-xa'#9' A',
    #226#128#137#195#164#206#163#199#134'Ax'#207#131#195#159#239#172#129 +
    'b'#1#1#195#132#207#131#199#134'ax'#207#131#195#159#239#172#129'b',
    #1' '#1,
    #195#132'a'#1#1#195#132'a',
    #194#160#206#163#1#1#206#163,
    'A'#9'b'#195#132'a'#199#134#1'x'#1'A'#9'b'#195#164'a'#199#134,
    #1' '#1,
    #199#134'x'#195#159' '#195#159#195#132#9'a'#1'-'#1#199#133'x'#195#159 +
    ' '#195#159#195#164#9'a',
    #226#128#137#206#163#195#132'A'#199#134#195#159#194#160#195#132'BBb' +
    #1#226#128#137#1#226#128#137#206#163#195#164'a'#199#134#195#159#194 +
    #160#195#164'bbb',
    'b-'#226#128#137#1'-'#1'B-'#226#128#137,
    #195#164'A'#195#132#199#134'-A'#195#132'x'#206#163' '#207#131#1#1#195 +
    #132'a'#195#164#199#134'-a'#195#164'x'#207#130' '#206#163,
    #195#159'baB'#195#132#194#160#199#134#239#172#129#1'x'#1'Ssbab'#195 +
    #164#194#160#199#134#239#172#129,
    #195#159#199#134'aa'#239#172#129#1' '#1'Ss'#199#134'aa'#239#172#129,
    #206#163#195#164#206#163'-a'#195#164#195#159#207#131'a'#195#159#1'x' +
    #1#206#163#195#164#207#130'-a'#195#164#195#159#207#131'a'#195#159,
    #1#226#128#137#1,
    #9'x'#195#159#226#128#137#195#164#195#159#9#1' '#1#9'x'#195#159#226 +
    #128#137#195#164#195#159#9,
    'bxb '#1'-'#1'Bxb ',
    #196#176#239#172#129#1'x'#1#196#176#239#172#129,
    'a'#195#159#195#132#195#132'B'#1#226#128#137#1'A'#195#159#195#164#195 +
    #164'b',
    #194#160'bB'#199#134'B b'#195#159#1#1'Bb'#199#134'b B'#195#159,
    #195#159#226#128#137'x'#199#134#1'x'#1'Ss'#226#128#137'x'#199#133,
    'a AABa'#1#226#128#137#1'A aaba',
    ' '#226#128#137'B'#207#131#226#128#137#195#132#195#132' -'#239#172#129 +
    'b'#1'x'#1' '#226#128#137'b'#207#131#226#128#137#195#164#195#164' -' +
    #239#172#129'b',
    'a'#195#164#1#226#128#137#1'A'#195#164,
    #9'aa'#206#163'-'#207#131'bB'#226#128#137'x'#196#176#1#226#128#137#1 +
    #9'aa'#207#130'-'#207#131'bb'#226#128#137'Xi'#204#135,
    'a-'#226#128#137#1#1'A-',
    #206#163'B'#195#132#195#164'x'#194#160'A'#195#159#206#163#199#134#239 +
    #172#129#1'x'#1#206#163'b'#195#164#195#164'x'#194#160'a'#195#159#207 +
    #131#199#134#239#172#129,
    #196#176#206#163#195#132#9#1'-'#1#196#176#207#131#195#164#9,
    'x'#9'a'#226#128#137#194#160#226#128#137#207#131#206#163#199#134#226 +
    #128#137#1'-'#1'X'#9'a'#226#128#137#194#160#226#128#137#207#131#207 +
    #131#199#134#226#128#137,
    '-'#199#134#206#163'A'#239#172#129'B'#195#132'ax'#196#176' '#1#1'-'#199 +
    #134#207#131'a'#239#172#129'b'#195#164'axi'#204#135,
    #1'-'#1,
    #194#160#206#163#195#159#1#226#128#137#1#194#160#207#131#195#159,
    #195#164#195#132#196#176#9'AA'#196#176#206#163#195#164#239#172#129#1 +
    #1#195#132#195#164'i'#204#135' Aai'#204#135#207#131#195#164#239#172 +
    #129,
    #195#164#196#176'B'#207#131#207#131#195#164'aa'#9'A'#1#1#195#132'i'#204 +
    #135'b'#207#131#207#131#195#164'aa A',
    #199#134#207#131#1'-'#1#199#133#207#131,
    #195#132'aA'#195#132#1'-'#1#195#132'aa'#195#164,
    #1#226#128#137#1,
    #195#159#195#164#226#128#137#194#160'A'#199#134#9'b'#195#164#207#131 +
    #1#226#128#137#1'Ss'#195#164#226#128#137#194#160'a'#199#134#9'b'#195 +
    #164#207#131,
    #195#132#194#160#239#172#129'A'#239#172#129#196#176#1#1#195#132' Fi' +
    'a'#239#172#129'i'#204#135,
    #194#160#206#163#206#163#9#195#164#199#134#196#176#1'x'#1#194#160#207 +
    #131#207#130#9#195#164#199#134'i'#204#135,
    #196#176#1' '#1#196#176,
    'bb b-B'#194#160#195#132#195#132#1#226#128#137#1'Bb b-b'#194#160#195 +
    #164#195#164,
    'b'#196#176#206#163'B'#9#1#226#128#137#1'Bi'#204#135#207#131'b'#9,
    #195#164#199#134#207#131#239#172#129#195#132#195#164#226#128#137#195 +
    #159#9#9#239#172#129#1'x'#1#195#132#199#134#207#131#239#172#129#195 +
    #164#195#164#226#128#137#195#159#9#9#239#172#129,
    #239#172#129#1' '#1'Fi',
    #1#1,
    #206#163#195#164'-'#194#160'Ba'#1#226#128#137#1#206#163#195#164'-'#194 +
    #160'ba',
    #1#226#128#137#1,
    #1#1,
    'ba'#199#134'A'#206#163#195#159#196#176#194#160#1#1'Ba'#199#134'a'#207 +
    #131#195#159'i'#204#135,
    #1'x'#1,
    #195#164#194#160#195#164#1#1#195#132' '#195#132,
    #196#176'x'#226#128#137#206#163#1#226#128#137#1#196#176'x'#226#128#137 +
    #206#163,
    'bA'#195#132#195#164'-'#1'x'#1'Ba'#195#164#195#164'-',
    '-'#206#163#195#159#1'x'#1'-'#207#131#195#159,
    #199#134' '#195#164#1' '#1#199#133' '#195#132,
    #199#134#226#128#137#195#132'B-'#239#172#129#1#226#128#137#1#199#133 +
    #226#128#137#195#132'b-'#239#172#129,
    ' a'#195#159'a'#1'x'#1' a'#195#159'a',
    #199#134'x'#194#160#226#128#137#1' '#1#199#133'x'#194#160#226#128#137,
    #226#128#137'a'#206#163'b-a'#207#131'B'#194#160'-'#1' '#1#226#128#137 +
    'a'#207#131'b-a'#207#131'b'#194#160'-',
    #239#172#129'A'#1'x'#1'Fia',
    #1#1,
    #226#128#137#196#176'a'#1#1#196#176'a',
    'AA '#226#128#137'-'#1#226#128#137#1'Aa '#226#128#137'-',
    #206#163#9#1'-'#1#206#163#9,
    #9#196#176'BA'#1#226#128#137#1#9'i'#204#135'ba',
    #195#159'xA'#195#132#195#132#226#128#137#194#160#1#1'Ssxa'#195#164#195 +
    #164,
    #9'A'#207#131'a'#1'x'#1#9'a'#207#131'a',
    #195#132#1'x'#1#195#132,
    #196#176#9'AbA'#226#128#137'B'#196#176#196#176#226#128#137#1#1#196#176 +
    ' Aba Bi'#204#135'i'#204#135,
    #239#172#129#196#176#207#131'xab'#207#131'-'#1#1'Fii'#204#135#207#131 +
    'xab'#207#131'-',
    #194#160#206#163'-'#226#128#137#194#160'Bx'#1'x'#1#194#160#207#131'-' +
    #226#128#137#194#160'bx',
    #239#172#129#207#131'B'#195#164'-'#195#164'A'#226#128#137#1#1'Fi'#207 +
    #131'b'#195#164'-'#195#164'a',
    #1'x'#1,
    #199#134#199#134#9#1#226#128#137#1#199#133#199#134#9,
    'a'#199#134'A'#1' '#1'A'#199#134'a',
    #195#132'x'#1' '#1#195#132'x',
    #239#172#129#1#1'Fi',
    #195#164#207#131#199#134'a '#196#176'x'#199#134#199#134'-'#1'-'#1#195 +
    #132#207#131#199#134'a i'#204#135'x'#199#134#199#134'-',
    #195#132#1#226#128#137#1#195#132,
    #207#131' '#199#134#226#128#137'Bxa'#207#131#1' '#1#206#163' '#199#133 +
    #226#128#137'bxa'#207#131,
    #9#195#164'B'#199#134#195#159#1'x'#1#9#195#164'b'#199#134#195#159,
    'B'#9#195#132#195#132#206#163'-A'#199#134'A'#239#172#129#206#163#1'-' +
    #1'B'#9#195#164#195#164#207#130'-A'#199#134'a'#239#172#129#207#130,
    'x'#1#1'X',
    'x'#195#164#9#195#159'B'#195#132'bx'#9#1'-'#1'X'#195#164#9#195#159'b' +
    #195#164'bx'#9,
    #196#176#194#160#196#176'A'#1#1#196#176' '#196#176'a',
    #239#172#129#206#163#1#1'Fi'#207#130,
    '-'#207#131#199#134#239#172#129#194#160#226#128#137#195#164#1'-'#1'-' +
    #206#163#199#134#239#172#129#194#160#226#128#137#195#164,
    '-aa'#9#1#1'-aa',
    #239#172#129#207#131#226#128#137#207#131#196#176#1#1'Fi'#207#131' '#206 +
    #163'i'#204#135,
    #206#163'B '#226#128#137'A x'#1'x'#1#206#163'b '#226#128#137'a x',
    #195#164'--'#207#131#206#163#1' '#1#195#132'--'#207#131#207#130,
    'a'#239#172#129#239#172#129'-'#206#163#1#1'A'#239#172#129#239#172#129 +
    '-'#207#131,
    #195#132#239#172#129#1#1#195#132#239#172#129,
    '  '#1'x'#1'  ',
    #239#172#129#226#128#137#199#134#9#199#134#226#128#137'x'#9#1#226#128 +
    #137#1'Fi'#226#128#137#199#133#9#199#134#226#128#137'X'#9,
    #199#134'Ax'#195#159#206#163#1#226#128#137#1#199#133'ax'#195#159#207 +
    #130,
    #1#1,
    '-- B'#1'-'#1'-- b',
    #207#131'b'#194#160#226#128#137'a'#1#1#206#163'b A',
    'b'#1#1'B',
    #194#160#195#132' '#196#176#226#128#137#1' '#1#194#160#195#164' '#196 +
    #176#226#128#137,
    #195#132#239#172#129#239#172#129#195#159#1'-'#1#195#132#239#172#129 +
    #239#172#129#195#159,
    #194#160'A'#195#132#239#172#129#206#163' '#199#134#1#1'A'#195#164#239 +
    #172#129#207#130' '#199#133,
    'x'#196#176#199#134#1#226#128#137#1'Xi'#204#135#199#134,
    #1#1,
    #194#160#195#164#1#1#195#132,
    #195#159#199#134#195#132'A'#196#176#206#163'A'#1#226#128#137#1'Ss'#199 +
    #134#195#164'ai'#204#135#207#131'a');
