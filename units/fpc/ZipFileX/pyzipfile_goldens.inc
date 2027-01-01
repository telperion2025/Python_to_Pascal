{ Written by src/py_compile_goldens.py from CPython 3.12; do not edit. }

const
  PYZIP_CASES: array[0..249, 0..8] of string = (
    ('dir/a.py:2x dir/b.py: dir/pkg2/__init__.py:1 dir/pkg2/bad.py:l10x ' +
    'dir/pkg2/data.txt: dir/pkg2/zeta.py:lx dir/zeta.py: pkg/plain/data' +
    '.txt: pkg/plain/skipme.py:2x1 pkg/plain/zeta.py: pkg/sub/a.py:0lx ' +
    'pkg/sub/b.py: pkg/sub/data.txt: pkg/sub/skipme.py:01x',
    'pkg/sub',
    'top',
    '-1',
    '0',
    '0',
    'top/a.pyc=cached 0 top/b.pyc=compiled top/skipme.pyc=cached 0',
    '',
    ''),
    ('dir/pkg2/__init__.py:lx dir/pkg2/b.py: dir/pkg2/zeta.py:0x2 pkg/__' +
    'init__.py: pkg/a.py: pkg/plain/zeta.py: pkg/sub/__init__.py:02lx p' +
    'kg/sub/bad.py:2 pkg/sub/deep/__init__.py: pkg/sub/skipme.py: pkg/s' +
    'ub/zeta.py:lx12',
    'pkg/sub',
    '',
    '-1',
    '1',
    '0',
    'sub/__init__.pyc=cached 0 sub/bad.pyc=cached 2 sub/deep/__init__.p' +
    'yc=compiled sub/skipme.pyc=compiled sub/zeta.pyc=cached 1',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10'A' +
    'dding sub/bad.pyc'#10'Adding package in pkg/sub/deep as sub/deep'#10 +
    'Compiling pkg/sub/deep/__init__.py'#10'Adding sub/deep/__init__.py' +
    'c'#10'Compiling pkg/sub/skipme.py'#10'Adding sub/skipme.pyc'#10'Ad' +
    'ding sub/zeta.pyc'#10,
    ''),
    ('dir/pkg2/b.py:l dir/pkg2/data.txt: dir/pkg2/skipme.py:10 dir/pkg2/' +
    'zeta.py: pkg/__init__.py: pkg/data.txt: pkg/sub/deep/b.py:lx0 pkg/' +
    'sub/deep/data.txt: pkg/sub/deep/zeta.py:',
    'pkg/sub/deep',
    'top',
    '-1',
    '1',
    '1',
    'top/b.pyc=cached 0 top/zeta.pyc=compiled',
    'Adding files from directory pkg/sub/deep'#10'Adding top/b.pyc'#10'C' +
    'ompiling pkg/sub/deep/zeta.py'#10'Adding top/zeta.pyc'#10,
    ''),
    ('dir/a.py:1l pkg/plain/bad.py:1lx pkg/plain/skipme.py: pkg/sub/data' +
    '.txt: pkg/sub/deep/__init__.py:',
    'pkg/plain',
    '',
    '-1',
    '0',
    '1',
    'bad.pyc=cached 1',
    '',
    ''),
    ('dir/b.py:1x pkg/__init__.py:0l1 pkg/a.py:01 pkg/b.py: pkg/bad.py:l' +
    ' pkg/sub/__init__.py: pkg/sub/b.py:',
    'pkg',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/pkg/__init__.pyc=cached l x/y/pkg/a.pyc=cached 0 x/y/pkg/b.pyc' +
    '=compiled x/y/pkg/bad.pyc=cached l x/y/pkg/sub/__init__.pyc=compil' +
    'ed x/y/pkg/sub/b.pyc=compiled',
    'Adding package in pkg as x/y/pkg'#10'Adding x/y/pkg/__init__.pyc'#10 +
    'Adding x/y/pkg/a.pyc'#10'Compiling pkg/b.py'#10'Adding x/y/pkg/b.p' +
    'yc'#10'Adding x/y/pkg/bad.pyc'#10'Adding package in pkg/sub as x/y' +
    '/pkg/sub'#10'Compiling pkg/sub/__init__.py'#10'Adding x/y/pkg/sub/' +
    '__init__.pyc'#10'Compiling pkg/sub/b.py'#10'Adding x/y/pkg/sub/b.p' +
    'yc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/bad.py: dir/pkg2/skipme.py:l dir/pk' +
    'g2/zeta.py: pkg/__init__.py: pkg/a.py:20x pkg/b.py:120 pkg/skipme.' +
    'py: pkg/sub/__init__.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.' +
    'py:21lx pkg/sub/deep/skipme.py:0 pkg/sub/deep/zeta.py: pkg/sub/ski' +
    'pme.py:2x10',
    'dir/pkg2',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/data.txt: dir/pkg2/__init__.py:120 dir/pkg2/a.py: dir/pkg2/b.p' +
    'y: dir/pkg2/data.txt: dir/pkg2/skipme.py:l2x pkg/sub/__init__.py: ' +
    'pkg/sub/b.py:2x pkg/sub/data.txt: pkg/sub/deep/__init__.py:0 pkg/s' +
    'ub/deep/a.py: pkg/sub/deep/skipme.py:',
    'dir/pkg2',
    '',
    '-1',
    '1',
    '0',
    'pkg2/__init__.pyc=cached 0 pkg2/a.pyc=compiled pkg2/b.pyc=compiled' +
    ' pkg2/skipme.pyc=cached l',
    'Adding package in dir/pkg2 as pkg2'#10'Adding pkg2/__init__.pyc'#10 +
    'Compiling dir/pkg2/a.py'#10'Adding pkg2/a.pyc'#10'Compiling dir/pk' +
    'g2/b.py'#10'Adding pkg2/b.pyc'#10'Adding pkg2/skipme.pyc'#10,
    ''),
    ('dir/bad.py: dir/data.txt: dir/skipme.py: dir/zeta.py:0x pkg/__init' +
    '__.py: pkg/a.py: pkg/bad.py: pkg/plain/bad.py: pkg/sub/deep/__init' +
    '__.py: pkg/sub/deep/a.py:1x2lx pkg/sub/deep/b.py: pkg/sub/deep/zet' +
    'a.py:lx1',
    'pkg/bad.py',
    'top',
    '0',
    '0',
    '0',
    'top/bad.py=source',
    '  File "pkg/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/a.py: dir/bad.py:l2 dir/data.txt: dir/pkg2/__init__.py: dir/pk' +
    'g2/bad.py: dir/zeta.py: pkg/__init__.py:02x pkg/a.py:1x pkg/skipme' +
    '.py:1 pkg/sub/deep/__init__.py: pkg/sub/deep/b.py: pkg/sub/deep/sk' +
    'ipme.py:lx10x pkg/sub/deep/zeta.py:2lx1 pkg/zeta.py:1xlx',
    'pkg/sub/deep',
    '',
    '-1',
    '0',
    '1',
    'deep/__init__.pyc=compiled deep/b.pyc=compiled deep/zeta.pyc=cache' +
    'd 1',
    '',
    ''),
    ('pkg/__init__.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:02 pk' +
    'g/sub/deep/b.py: pkg/sub/deep/bad.py:',
    'pkg/sub/deep',
    '',
    '0',
    '0',
    '0',
    'deep/__init__.pyc=compiled deep/a.pyc=cached 0 deep/b.pyc=compiled' +
    ' deep/bad.py=source',
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/skipme.py:l pkg/__init__.py: pkg/a.py:21 pkg/b.py: pkg/plain/d' +
    'ata.txt: pkg/sub/__init__.py:021x pkg/sub/bad.py:1x02 pkg/sub/data' +
    '.txt: pkg/sub/skipme.py:',
    'pkg/sub',
    'x/y',
    '2',
    '0',
    '0',
    'x/y/sub/__init__.pyc=cached 2 x/y/sub/bad.pyc=cached 2 x/y/sub/ski' +
    'pme.pyc=compiled',
    '',
    ''),
    ('dir/a.py:21 dir/bad.py:0lx1 dir/zeta.py:2xl pkg/plain/b.py:',
    'dir',
    'top',
    '0',
    '1',
    '1',
    'top/a.pyc=compiled top/bad.pyc=cached 0 top/zeta.pyc=compiled',
    'Adding files from directory dir'#10'Compiling dir/a.py'#10'Adding ' +
    'top/a.pyc'#10'Adding top/bad.pyc'#10'Compiling dir/zeta.py'#10'Add' +
    'ing top/zeta.pyc'#10,
    ''),
    ('dir/b.py:0 dir/bad.py:10 dir/data.txt: dir/pkg2/__init__.py:l dir/' +
    'skipme.py:l0 pkg/sub/__init__.py: pkg/sub/a.py:2',
    'pkg/sub',
    '',
    '-1',
    '1',
    '1',
    'sub/__init__.pyc=compiled sub/a.pyc=cached 2',
    'Adding package in pkg/sub as sub'#10'Compiling pkg/sub/__init__.py' +
    #10'Adding sub/__init__.pyc'#10'Adding sub/a.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:0xlx dir/pkg2/data.txt: dir/pk' +
    'g2/skipme.py: pkg/sub/deep/__init__.py:',
    'pkg/sub/deep',
    'top',
    '1',
    '1',
    '1',
    'top/deep/__init__.pyc=compiled',
    'Adding package in pkg/sub/deep as top/deep'#10'Compiling pkg/sub/d' +
    'eep/__init__.py'#10'Adding top/deep/__init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:l1 dir/pkg2/b.py: dir/pkg2/bad.py: dir/pkg2/z' +
    'eta.py:2 pkg/__init__.py: pkg/plain/a.py: pkg/plain/skipme.py: pkg' +
    '/plain/zeta.py: pkg/sub/__init__.py:',
    'pkg/plain',
    '',
    '-1',
    '0',
    '0',
    'a.pyc=compiled skipme.pyc=compiled zeta.pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/pkg2/a.py:l0x dir/pkg2/b.py: dir/skipme.py: pkg/plai' +
    'n/a.py: pkg/plain/bad.py:1l0 pkg/plain/skipme.py:021 pkg/sub/__ini' +
    't__.py: pkg/sub/a.py: pkg/sub/zeta.py:lx0 pkg/zeta.py:1',
    'pkg/sub',
    '',
    '2',
    '0',
    '0',
    'sub/__init__.pyc=compiled sub/a.pyc=compiled sub/zeta.pyc=compiled',
    '',
    ''),
    ('pkg/sub/__init__.py: pkg/sub/a.py:2x pkg/sub/b.py:02xl pkg/sub/bad' +
    '.py:1lx2x pkg/sub/data.txt: pkg/sub/deep/__init__.py: pkg/sub/deep' +
    '/b.py: pkg/sub/deep/bad.py: pkg/sub/deep/zeta.py:',
    'pkg/sub/deep',
    'x/y',
    '2',
    '0',
    '0',
    'x/y/deep/__init__.pyc=compiled x/y/deep/b.pyc=compiled x/y/deep/ba' +
    'd.py=source x/y/deep/zeta.pyc=compiled',
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:l dir/pkg2/bad.py:1x pkg/sub/d' +
    'eep/__init__.py: pkg/sub/deep/bad.py: pkg/sub/deep/data.txt: pkg/s' +
    'ub/deep/skipme.py:',
    'pkg/sub/deep/skipme.py',
    'x/y',
    '2',
    '0',
    '1',
    '',
    '',
    ''),
    ('pkg/plain/b.py: pkg/plain/bad.py: pkg/plain/data.txt: pkg/plain/ze' +
    'ta.py: pkg/sub/deep/__init__.py: pkg/sub/deep/b.py:0l1 pkg/sub/dee' +
    'p/zeta.py:0',
    'pkg/plain',
    'top',
    '1',
    '1',
    '0',
    'top/b.pyc=compiled top/bad.py=source top/zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding top/b.pyc'#10'Compiling pkg/plain/bad.py'#10'  File "pkg' +
    '/plain/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError' +
    ': ''('' was never closed'#10#10'Adding top/bad.py'#10'Compiling pk' +
    'g/plain/zeta.py'#10'Adding top/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py: pkg/plain/bad.py: pkg/plain/d' +
    'ata.txt: pkg/plain/zeta.py:2 pkg/sub/__init__.py:0 pkg/sub/a.py:1x' +
    '0x2x pkg/sub/deep/__init__.py:2x pkg/sub/deep/bad.py:',
    'pkg/plain',
    '',
    '2',
    '0',
    '1',
    'bad.py=source zeta.pyc=cached 2',
    '  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10,
    ''),
    ('pkg/__init__.py: pkg/b.py:0 pkg/bad.py: pkg/plain/skipme.py: pkg/s' +
    'ub/deep/__init__.py:2xlx pkg/sub/deep/a.py: pkg/sub/deep/b.py:l01x' +
    ' pkg/sub/deep/skipme.py:1xl2',
    'pkg',
    'top',
    '0',
    '0',
    '0',
    'top/pkg/__init__.pyc=compiled top/pkg/b.pyc=cached 0 top/pkg/bad.p' +
    'y=source',
    '  File "pkg/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/b.py: dir/bad.py:2xlx dir/data.txt: dir/pkg2/__init__.py: dir/' +
    'pkg2/data.txt: pkg/__init__.py: pkg/a.py:l0x1 pkg/skipme.py:0l pkg' +
    '/sub/deep/data.txt:',
    'dir/pkg2',
    'top',
    '0',
    '1',
    '0',
    'top/pkg2/__init__.pyc=compiled',
    'Adding package in dir/pkg2 as top/pkg2'#10'Compiling dir/pkg2/__in' +
    'it__.py'#10'Adding top/pkg2/__init__.pyc'#10,
    ''),
    ('dir/a.py:0 dir/bad.py:lx0x2 dir/skipme.py: pkg/__init__.py: pkg/pl' +
    'ain/a.py:lx12 pkg/plain/b.py:l pkg/plain/zeta.py: pkg/sub/__init__' +
    '.py: pkg/sub/a.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:20x' +
    'lx pkg/sub/deep/bad.py: pkg/sub/deep/zeta.py:1x0',
    'pkg/plain',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/a.pyc=cached 1 x/y/b.pyc=cached l x/y/zeta.pyc=compiled',
    '',
    ''),
    ('dir/a.py:l dir/b.py: dir/bad.py:01 dir/data.txt: pkg/sub/__init__.' +
    'py: pkg/sub/a.py:2 pkg/sub/zeta.py:102x',
    'dir/bad.py',
    '',
    '-1',
    '1',
    '1',
    'bad.pyc=cached 0',
    'Adding file bad.pyc'#10,
    ''),
    ('dir/a.py: pkg/sub/__init__.py: pkg/sub/a.py: pkg/sub/b.py:1l pkg/s' +
    'ub/zeta.py:1x2lx',
    'pkg/sub',
    '',
    '-1',
    '0',
    '0',
    'sub/__init__.pyc=compiled sub/a.pyc=compiled sub/b.pyc=cached l su' +
    'b/zeta.pyc=cached 2',
    '',
    ''),
    ('dir/bad.py:l0x2 dir/pkg2/__init__.py:1xl0 dir/pkg2/bad.py: dir/pkg' +
    '2/data.txt: dir/pkg2/skipme.py:2l1 pkg/sub/__init__.py:02 pkg/sub/' +
    'b.py:01xl pkg/sub/skipme.py:1 pkg/sub/zeta.py:',
    'pkg/sub',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/b.py: dir/pkg2/__init__.py:1xl0x dir/pkg2/a.py: dir/pkg2/zeta.' +
    'py:0x1 dir/zeta.py: pkg/__init__.py: pkg/a.py:lx10x pkg/bad.py: pk' +
    'g/data.txt: pkg/plain/bad.py: pkg/skipme.py:20 pkg/sub/deep/__init' +
    '__.py:2',
    'pkg/a.py',
    '',
    '1',
    '0',
    '0',
    'a.pyc=cached 1',
    '',
    ''),
    ('dir/b.py:0 dir/pkg2/__init__.py:20 dir/pkg2/a.py:2lx1 dir/pkg2/bad' +
    '.py:12l dir/skipme.py: pkg/sub/__init__.py:',
    'pkg/sub',
    'x/y',
    '-1',
    '0',
    '0',
    'x/y/sub/__init__.pyc=compiled',
    '',
    ''),
    ('pkg/b.py:0l pkg/skipme.py:lx1x pkg/sub/__init__.py:1lx2x pkg/sub/b' +
    'ad.py: pkg/sub/deep/__init__.py:l pkg/sub/deep/skipme.py: pkg/sub/' +
    'deep/zeta.py:201 pkg/sub/skipme.py: pkg/zeta.py:',
    'pkg/sub/deep',
    'top',
    '-1',
    '1',
    '1',
    'top/deep/__init__.pyc=cached l top/deep/zeta.pyc=cached 0',
    'Adding package in pkg/sub/deep as top/deep'#10'Adding top/deep/__i' +
    'nit__.pyc'#10'file ''pkg/sub/deep/skipme.py'' skipped by filterfun' +
    'c'#10'Adding top/deep/zeta.pyc'#10,
    ''),
    ('dir/b.py:0x2lx dir/data.txt: dir/zeta.py:l0 pkg/__init__.py:1x2 pk' +
    'g/a.py: pkg/b.py: pkg/bad.py: pkg/data.txt: pkg/plain/b.py: pkg/pl' +
    'ain/data.txt: pkg/plain/skipme.py: pkg/sub/deep/__init__.py: pkg/s' +
    'ub/deep/b.py:1xl0 pkg/sub/deep/bad.py: pkg/sub/deep/zeta.py:lx0',
    'pkg',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/pkg/__init__.pyc=cached 2 x/y/pkg/a.pyc=compiled x/y/pkg/b.pyc' +
    '=compiled x/y/pkg/bad.py=source',
    '  File "pkg/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:l0x1x dir/pkg2/b.py: dir/pkg2/data.txt: pkg/_' +
    '_init__.py:l10x pkg/sub/__init__.py:1l pkg/sub/b.py: pkg/sub/bad.p' +
    'y: pkg/sub/data.txt: pkg/sub/skipme.py:',
    'pkg/sub',
    'x/y',
    '0',
    '1',
    '1',
    'x/y/sub/__init__.pyc=compiled x/y/sub/b.pyc=compiled x/y/sub/bad.p' +
    'y=source',
    'Adding package in pkg/sub as x/y/sub'#10'Compiling pkg/sub/__init_' +
    '_.py'#10'Adding x/y/sub/__init__.pyc'#10'Compiling pkg/sub/b.py'#10 +
    'Adding x/y/sub/b.pyc'#10'Compiling pkg/sub/bad.py'#10'  File "pkg/' +
    'sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError: ''' +
    '('' was never closed'#10#10'Adding x/y/sub/bad.py'#10'file ''pkg/s' +
    'ub/skipme.py'' skipped by filterfunc'#10,
    ''),
    ('dir/pkg2/a.py: dir/pkg2/data.txt: dir/pkg2/zeta.py: dir/zeta.py: p' +
    'kg/bad.py: pkg/sub/deep/__init__.py:20 pkg/sub/deep/a.py: pkg/sub/' +
    'deep/b.py: pkg/sub/deep/bad.py:',
    'dir/pkg2',
    'top',
    '2',
    '0',
    '1',
    'top/a.pyc=compiled top/zeta.pyc=compiled',
    '',
    ''),
    ('pkg/sub/deep/__init__.py: pkg/sub/deep/skipme.py:',
    'pkg/sub/deep',
    'x/y',
    '-1',
    '0',
    '0',
    'x/y/deep/__init__.pyc=compiled x/y/deep/skipme.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py:1l0 pkg/__init__.py:1x pkg/skipme.py:2x',
    'pkg',
    '',
    '-1',
    '0',
    '0',
    'pkg/__init__.pyc=compiled pkg/skipme.pyc=compiled',
    '',
    ''),
    ('pkg/plain/bad.py:0x pkg/plain/zeta.py: pkg/sub/__init__.py:l10 pkg' +
    '/sub/data.txt:',
    'pkg/plain',
    'top',
    '-1',
    '1',
    '1',
    'top/bad.py=source top/zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/bad.' +
    'py'#10'  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'       ' +
    ' ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding top/bad.p' +
    'y'#10'Compiling pkg/plain/zeta.py'#10'Adding top/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/skipme.py: pkg/__init__.py: pkg/a.p' +
    'y:12 pkg/sub/__init__.py:lx0x pkg/sub/bad.py:',
    'pkg/sub',
    '',
    '1',
    '1',
    '0',
    'sub/__init__.pyc=compiled sub/bad.py=source',
    'Adding package in pkg/sub as sub'#10'Compiling pkg/sub/__init__.py' +
    #10'Adding sub/__init__.pyc'#10'Compiling pkg/sub/bad.py'#10'  File' +
    ' "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxEr' +
    'ror: ''('' was never closed'#10#10'Adding sub/bad.py'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:l dir/pkg2/b.py:lx01 dir/pkg2/' +
    'data.txt: dir/pkg2/skipme.py:0xlx pkg/__init__.py: pkg/data.txt:',
    'dir/pkg2',
    '',
    '-1',
    '0',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=cached l pkg2/b.pyc=cached 0',
    '',
    ''),
    ('dir/a.py: dir/pkg2/__init__.py:1x2xl dir/pkg2/b.py: dir/pkg2/data.' +
    'txt: dir/skipme.py:21xlx pkg/__init__.py:lx2 pkg/b.py:0xl1x pkg/da' +
    'ta.txt: pkg/plain/b.py:1x pkg/plain/zeta.py: pkg/sub/deep/__init__' +
    '.py: pkg/sub/deep/b.py:l20x pkg/sub/deep/data.txt: pkg/sub/deep/sk' +
    'ipme.py: pkg/sub/deep/zeta.py:10',
    'dir',
    'x/y',
    '2',
    '0',
    '1',
    'x/y/a.pyc=compiled',
    '',
    ''),
    ('dir/skipme.py: pkg/sub/__init__.py:2 pkg/sub/b.py: pkg/sub/data.tx' +
    't: pkg/sub/deep/__init__.py:lx pkg/sub/deep/a.py:12x0 pkg/sub/deep' +
    '/bad.py:20x',
    'pkg/sub',
    '',
    '-1',
    '1',
    '1',
    'sub/__init__.pyc=cached 2 sub/b.pyc=compiled sub/deep/__init__.pyc' +
    '=compiled sub/deep/a.pyc=cached 0 sub/deep/bad.pyc=cached 2',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10'C' +
    'ompiling pkg/sub/b.py'#10'Adding sub/b.pyc'#10'Adding package in p' +
    'kg/sub/deep as sub/deep'#10'Compiling pkg/sub/deep/__init__.py'#10 +
    'Adding sub/deep/__init__.pyc'#10'Adding sub/deep/a.pyc'#10'Adding ' +
    'sub/deep/bad.pyc'#10,
    ''),
    ('dir/a.py: dir/b.py: pkg/__init__.py:2 pkg/b.py:0x pkg/bad.py:1l2 p' +
    'kg/plain/b.py: pkg/sub/__init__.py: pkg/sub/deep/__init__.py: pkg/' +
    'sub/deep/zeta.py: pkg/sub/skipme.py:1x02x',
    'dir/b.py',
    '',
    '0',
    '0',
    '0',
    'b.pyc=compiled',
    '',
    ''),
    ('dir/data.txt: dir/skipme.py: dir/zeta.py:1xl2 pkg/__init__.py: pkg' +
    '/a.py:l pkg/sub/deep/__init__.py:02lx',
    'dir',
    '',
    '2',
    '1',
    '0',
    'skipme.pyc=compiled zeta.pyc=cached 2',
    'Adding files from directory dir'#10'Compiling dir/skipme.py'#10'Ad' +
    'ding skipme.pyc'#10'Adding zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/skipme.py:1xl0 pkg/__init__.py: pkg/bad.' +
    'py:10 pkg/plain/b.py: pkg/plain/zeta.py: pkg/sub/deep/__init__.py:' +
    'lx1x pkg/sub/deep/b.py:l1 pkg/sub/deep/bad.py:',
    'pkg/plain',
    'top',
    '1',
    '1',
    '0',
    'top/b.pyc=compiled top/zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding top/b.pyc'#10'Compiling pkg/plain/zeta.py'#10'Adding top' +
    '/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:l2 dir/pkg2/bad.py:lx1x dir/pk' +
    'g2/zeta.py:l01x pkg/a.py: pkg/bad.py: pkg/plain/b.py:0x2x pkg/plai' +
    'n/bad.py:02x1x pkg/plain/data.txt: pkg/sub/__init__.py:lx2 pkg/sub' +
    '/a.py:1lx pkg/sub/zeta.py: pkg/zeta.py:102',
    'pkg/plain',
    'top',
    '0',
    '1',
    '1',
    'top/b.pyc=compiled top/bad.pyc=cached 0',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding top/b.pyc'#10'Adding top/bad.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/plain/a.py: pkg/plain/b.py:01x2 pkg/plain/zet' +
    'a.py: pkg/sub/__init__.py:1x0 pkg/sub/a.py:0 pkg/sub/b.py:1 pkg/su' +
    'b/deep/__init__.py:1x pkg/sub/deep/skipme.py: pkg/sub/deep/zeta.py' +
    ':0x pkg/sub/skipme.py:0',
    'pkg/sub/deep',
    '',
    '0',
    '1',
    '1',
    'deep/__init__.pyc=compiled deep/zeta.pyc=compiled',
    'Adding package in pkg/sub/deep as deep'#10'Compiling pkg/sub/deep/' +
    '__init__.py'#10'Adding deep/__init__.pyc'#10'file ''pkg/sub/deep/s' +
    'kipme.py'' skipped by filterfunc'#10'Compiling pkg/sub/deep/zeta.p' +
    'y'#10'Adding deep/zeta.pyc'#10,
    ''),
    ('dir/data.txt:',
    'dir',
    'x/y',
    '2',
    '0',
    '1',
    '',
    '',
    ''),
    ('pkg/__init__.py:l01 pkg/a.py: pkg/b.py:1xl0x pkg/data.txt: pkg/sub' +
    '/zeta.py: pkg/zeta.py:0x2x',
    'pkg',
    'top',
    '0',
    '1',
    '1',
    'top/pkg/__init__.pyc=cached 0 top/pkg/a.pyc=compiled top/pkg/b.pyc' +
    '=compiled top/pkg/zeta.pyc=compiled',
    'Adding package in pkg as top/pkg'#10'Adding top/pkg/__init__.pyc'#10 +
    'Compiling pkg/a.py'#10'Adding top/pkg/a.pyc'#10'Compiling pkg/b.py' +
    #10'Adding top/pkg/b.pyc'#10'Compiling pkg/zeta.py'#10'Adding top/p' +
    'kg/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py: dir/pkg2/data.txt: pkg/__init' +
    '__.py: pkg/data.txt: pkg/sub/__init__.py: pkg/sub/data.txt: pkg/ze' +
    'ta.py:',
    'pkg/sub',
    'x/y',
    '0',
    '0',
    '0',
    'x/y/sub/__init__.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/skipme.py:2xl pkg/__init__.py:2l0 pkg/ba' +
    'd.py:0 pkg/sub/a.py: pkg/sub/deep/__init__.py:1lx0 pkg/sub/skipme.' +
    'py: pkg/sub/zeta.py: pkg/zeta.py:',
    'pkg/sub',
    'x/y',
    '5',
    '1',
    '1',
    '',
    'Adding files from directory pkg/sub'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/sub/b.py: pkg/sub/bad.py: pkg/sub/data.txt: pkg/sub/deep/__ini' +
    't__.py:12 pkg/sub/zeta.py:2x',
    'pkg/sub',
    '',
    '-1',
    '0',
    '1',
    'b.pyc=compiled bad.py=source zeta.pyc=compiled',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/b.py:0l2 dir/data.txt: dir/pkg2/__init__.py:2x dir/pkg2/data.t' +
    'xt: dir/skipme.py: dir/zeta.py:1x2x pkg/__init__.py: pkg/b.py:1 pk' +
    'g/bad.py:l10 pkg/plain/a.py:2xl pkg/plain/b.py: pkg/plain/data.txt' +
    ': pkg/plain/skipme.py: pkg/sub/deep/__init__.py:1x pkg/sub/deep/ba' +
    'd.py: pkg/sub/deep/data.txt: pkg/sub/deep/skipme.py: pkg/sub/deep/' +
    'zeta.py:lx0',
    'dir/pkg2',
    'top',
    '-1',
    '0',
    '0',
    'top/pkg2/__init__.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py: pkg/b.py:lx pkg/bad.py:02xlx pkg/data.txt: pkg/pl' +
    'ain/a.py: pkg/plain/bad.py:1 pkg/plain/zeta.py: pkg/skipme.py: pkg' +
    '/sub/__init__.py: pkg/sub/deep/__init__.py:',
    'pkg/sub/deep',
    '',
    '-1',
    '1',
    '1',
    'deep/__init__.pyc=compiled',
    'Adding package in pkg/sub/deep as deep'#10'Compiling pkg/sub/deep/' +
    '__init__.py'#10'Adding deep/__init__.pyc'#10,
    ''),
    ('pkg/__init__.py:1lx0x pkg/sub/__init__.py: pkg/sub/deep/__init__.p' +
    'y: pkg/sub/deep/bad.py:',
    'pkg',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/pkg/__init__.pyc=cached 1 x/y/pkg/sub/__init__.pyc=compiled x/' +
    'y/pkg/sub/deep/__init__.pyc=compiled x/y/pkg/sub/deep/bad.py=sourc' +
    'e',
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/bad.py: dir/skipme.py:0x2lx dir/zeta.py:2xl pkg/sub/deep/__ini' +
    't__.py:',
    'dir',
    'top',
    '-1',
    '1',
    '1',
    'top/bad.py=source top/zeta.pyc=cached l',
    'Adding files from directory dir'#10'Compiling dir/bad.py'#10'  Fil' +
    'e "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError' +
    ': ''('' was never closed'#10#10'Adding top/bad.py'#10'file ''dir/s' +
    'kipme.py'' skipped by filterfunc'#10'Adding top/zeta.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/b.py: pkg/plain/bad.py: pkg/plain/data.txt: p' +
    'kg/plain/skipme.py: pkg/skipme.py:1xl0 pkg/sub/__init__.py: pkg/su' +
    'b/deep/__init__.py: pkg/sub/deep/a.py: pkg/sub/deep/skipme.py:',
    'pkg/b.py',
    '',
    '-1',
    '1',
    '1',
    'b.pyc=compiled',
    'Compiling pkg/b.py'#10'Adding file b.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: pkg/__init__.py: pkg/a.py' +
    ':1lx pkg/b.py: pkg/skipme.py:',
    'pkg',
    'top',
    '-1',
    '0',
    '0',
    'top/pkg/__init__.pyc=compiled top/pkg/a.pyc=cached 1 top/pkg/b.pyc' +
    '=compiled top/pkg/skipme.pyc=compiled',
    '',
    ''),
    ('dir/a.py:2l dir/data.txt: dir/pkg2/__init__.py:1x dir/pkg2/b.py: d' +
    'ir/pkg2/bad.py:l0x dir/pkg2/zeta.py:20 dir/skipme.py: dir/zeta.py:' +
    ' pkg/plain/b.py: pkg/sub/deep/__init__.py:20 pkg/sub/deep/bad.py:1' +
    'l0 pkg/sub/deep/skipme.py:21l',
    'dir',
    'top',
    '-1',
    '1',
    '0',
    'top/a.pyc=cached l top/skipme.pyc=compiled top/zeta.pyc=compiled',
    'Adding files from directory dir'#10'Adding top/a.pyc'#10'Compiling' +
    ' dir/skipme.py'#10'Adding top/skipme.pyc'#10'Compiling dir/zeta.py' +
    #10'Adding top/zeta.pyc'#10,
    ''),
    ('dir/bad.py:1x dir/pkg2/__init__.py: dir/pkg2/b.py:1 dir/pkg2/skipm' +
    'e.py:l1x2 dir/zeta.py:21l pkg/plain/a.py:1 pkg/plain/data.txt: pkg' +
    '/plain/zeta.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:1x',
    'pkg/sub/deep/__init__.py',
    'top',
    '2',
    '1',
    '0',
    'top/__init__.pyc=compiled',
    'Compiling pkg/sub/deep/__init__.py'#10'Adding file top/__init__.py' +
    'c'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/skipme.py:2xl0 dir/p' +
    'kg2/zeta.py: pkg/__init__.py:l0 pkg/plain/bad.py:l2x pkg/plain/zet' +
    'a.py:',
    'pkg/plain',
    '',
    '-1',
    '1',
    '1',
    'bad.pyc=cached l zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Adding bad.pyc'#10'Compi' +
    'ling pkg/plain/zeta.py'#10'Adding zeta.pyc'#10,
    ''),
    ('dir/a.py:l21 dir/pkg2/__init__.py: pkg/sub/__init__.py:01x2x pkg/s' +
    'ub/skipme.py: pkg/sub/zeta.py:',
    'dir/pkg2/__init__.py',
    'top',
    '-1',
    '1',
    '1',
    'top/__init__.pyc=compiled',
    'Compiling dir/pkg2/__init__.py'#10'Adding file top/__init__.pyc'#10,
    ''),
    ('dir/bad.py: dir/pkg2/__init__.py:0 dir/pkg2/b.py:0 dir/pkg2/bad.py' +
    ': dir/pkg2/data.txt: dir/pkg2/zeta.py:lx10',
    'dir/pkg2/__init__.py',
    '',
    '-1',
    '0',
    '1',
    '__init__.pyc=cached 0',
    '',
    ''),
    ('dir/data.txt: pkg/__init__.py: pkg/bad.py:0 pkg/data.txt: pkg/skip' +
    'me.py:l0x1 pkg/zeta.py:2',
    'pkg',
    '',
    '-1',
    '1',
    '0',
    'pkg/__init__.pyc=compiled pkg/bad.pyc=cached 0 pkg/skipme.pyc=cach' +
    'ed l pkg/zeta.pyc=cached 2',
    'Adding package in pkg as pkg'#10'Compiling pkg/__init__.py'#10'Add' +
    'ing pkg/__init__.pyc'#10'Adding pkg/bad.pyc'#10'Adding pkg/skipme.' +
    'pyc'#10'Adding pkg/zeta.pyc'#10,
    ''),
    ('pkg/__init__.py:lx0 pkg/a.py:1 pkg/plain/b.py:0lx pkg/plain/skipme' +
    '.py:20 pkg/sub/__init__.py: pkg/sub/data.txt: pkg/sub/deep/__init_' +
    '_.py: pkg/sub/deep/bad.py: pkg/sub/deep/data.txt: pkg/sub/deep/zet' +
    'a.py: pkg/sub/skipme.py: pkg/sub/zeta.py: pkg/zeta.py:1x0xl',
    'pkg/sub',
    '',
    '-1',
    '1',
    '1',
    'sub/__init__.pyc=compiled sub/deep/__init__.pyc=compiled sub/deep/' +
    'bad.py=source sub/deep/zeta.pyc=compiled sub/zeta.pyc=compiled',
    'Adding package in pkg/sub as sub'#10'Compiling pkg/sub/__init__.py' +
    #10'Adding sub/__init__.pyc'#10'Adding package in pkg/sub/deep as s' +
    'ub/deep'#10'Compiling pkg/sub/deep/__init__.py'#10'Adding sub/deep' +
    '/__init__.pyc'#10'Compiling pkg/sub/deep/bad.py'#10'  File "pkg/su' +
    'b/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError' +
    ': ''('' was never closed'#10#10'Adding sub/deep/bad.py'#10'Compili' +
    'ng pkg/sub/deep/zeta.py'#10'Adding sub/deep/zeta.pyc'#10'file ''pk' +
    'g/sub/skipme.py'' skipped by filterfunc'#10'Compiling pkg/sub/zeta' +
    '.py'#10'Adding sub/zeta.pyc'#10,
    ''),
    ('dir/bad.py: dir/pkg2/__init__.py:2x0xl dir/pkg2/bad.py: pkg/__init' +
    '__.py:2 pkg/bad.py:2xlx pkg/data.txt: pkg/plain/bad.py:1 pkg/plain' +
    '/skipme.py:lx1 pkg/plain/zeta.py:1 pkg/skipme.py: pkg/zeta.py:l1x',
    'pkg',
    'top',
    '0',
    '1',
    '0',
    'top/pkg/__init__.pyc=compiled top/pkg/bad.py=source top/pkg/skipme' +
    '.pyc=compiled top/pkg/zeta.pyc=compiled',
    'Adding package in pkg as top/pkg'#10'Compiling pkg/__init__.py'#10 +
    'Adding top/pkg/__init__.pyc'#10'Compiling pkg/bad.py'#10'  File "p' +
    'kg/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError: ''' +
    '('' was never closed'#10#10'Adding top/pkg/bad.py'#10'Compiling pk' +
    'g/skipme.py'#10'Adding top/pkg/skipme.pyc'#10'Compiling pkg/zeta.p' +
    'y'#10'Adding top/pkg/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:20l dir/pkg2/bad.py:0l dir/pkg2/skipme.py:0x1' +
    'xl dir/pkg2/zeta.py: pkg/__init__.py:0x pkg/sub/__init__.py:l1 pkg' +
    '/sub/b.py:21x pkg/sub/bad.py:0xl1 pkg/sub/data.txt: pkg/sub/skipme' +
    '.py:l',
    'pkg/sub',
    'x/y',
    '0',
    '1',
    '0',
    'x/y/sub/__init__.pyc=compiled x/y/sub/b.pyc=compiled x/y/sub/bad.p' +
    'y=source x/y/sub/skipme.pyc=compiled',
    'Adding package in pkg/sub as x/y/sub'#10'Compiling pkg/sub/__init_' +
    '_.py'#10'Adding x/y/sub/__init__.pyc'#10'Compiling pkg/sub/b.py'#10 +
    'Adding x/y/sub/b.pyc'#10'Compiling pkg/sub/bad.py'#10'  File "pkg/' +
    'sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError: ''' +
    '('' was never closed'#10#10'Adding x/y/sub/bad.py'#10'Compiling pk' +
    'g/sub/skipme.py'#10'Adding x/y/sub/skipme.pyc'#10,
    ''),
    ('dir/zeta.py:lx12x pkg/__init__.py: pkg/a.py: pkg/b.py:1 pkg/bad.py' +
    ':lx2x0x pkg/plain/b.py:0 pkg/plain/data.txt: pkg/sub/__init__.py: ' +
    'pkg/sub/b.py:20x1x pkg/sub/bad.py: pkg/sub/deep/__init__.py: pkg/s' +
    'ub/deep/a.py: pkg/sub/deep/skipme.py:2l0x pkg/sub/skipme.py:',
    'pkg/sub',
    'top',
    '-1',
    '0',
    '0',
    'top/sub/__init__.pyc=compiled top/sub/b.pyc=cached 2 top/sub/bad.p' +
    'y=source top/sub/deep/__init__.pyc=compiled top/sub/deep/a.pyc=com' +
    'piled top/sub/deep/skipme.pyc=cached l top/sub/skipme.pyc=compiled',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:0 dir/pkg2/b.py: dir/pkg2/skipme.py: pkg/plai' +
    'n/a.py:2 pkg/plain/b.py: pkg/plain/data.txt:',
    'dir/pkg2',
    '',
    '1',
    '0',
    '0',
    'pkg2/__init__.pyc=compiled pkg2/b.pyc=compiled pkg2/skipme.pyc=com' +
    'piled',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: dir/skipme.py: pkg/__init' +
    '__.py:l12 pkg/a.py: pkg/plain/bad.py:02l pkg/zeta.py:1',
    'dir/pkg2/__init__.py',
    'x/y',
    '0',
    '1',
    '0',
    'x/y/__init__.pyc=compiled',
    'Compiling dir/pkg2/__init__.py'#10'Adding file x/y/__init__.pyc'#10,
    ''),
    ('dir/skipme.py: pkg/__init__.py:l1x0x pkg/sub/__init__.py: pkg/sub/' +
    'a.py: pkg/sub/data.txt: pkg/sub/deep/__init__.py:2x pkg/sub/deep/a' +
    '.py: pkg/sub/deep/bad.py: pkg/sub/deep/zeta.py:0x2x1',
    'pkg/sub',
    'top',
    '-1',
    '1',
    '0',
    'top/sub/__init__.pyc=compiled top/sub/a.pyc=compiled top/sub/deep/' +
    '__init__.pyc=compiled top/sub/deep/a.pyc=compiled top/sub/deep/bad' +
    '.py=source top/sub/deep/zeta.pyc=cached 1',
    'Adding package in pkg/sub as top/sub'#10'Compiling pkg/sub/__init_' +
    '_.py'#10'Adding top/sub/__init__.pyc'#10'Compiling pkg/sub/a.py'#10 +
    'Adding top/sub/a.pyc'#10'Adding package in pkg/sub/deep as top/sub' +
    '/deep'#10'Compiling pkg/sub/deep/__init__.py'#10'Adding top/sub/de' +
    'ep/__init__.pyc'#10'Compiling pkg/sub/deep/a.py'#10'Adding top/sub' +
    '/deep/a.pyc'#10'Compiling pkg/sub/deep/bad.py'#10'  File "pkg/sub/' +
    'deep/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError: ' +
    '''('' was never closed'#10#10'Adding top/sub/deep/bad.py'#10'Addin' +
    'g top/sub/deep/zeta.pyc'#10,
    ''),
    ('dir/data.txt: dir/pkg2/a.py: dir/pkg2/data.txt: dir/pkg2/skipme.py' +
    ':1x2 dir/pkg2/zeta.py: pkg/__init__.py:lx0 pkg/b.py: pkg/data.txt:' +
    ' pkg/plain/b.py: pkg/plain/bad.py:120 pkg/plain/data.txt: pkg/sub/' +
    'deep/a.py:l0x1 pkg/sub/deep/b.py:0 pkg/sub/deep/zeta.py:01',
    'dir/pkg2',
    '',
    '0',
    '0',
    '0',
    'a.pyc=compiled skipme.pyc=compiled zeta.pyc=compiled',
    '',
    ''),
    ('dir/bad.py:lx2x0x dir/data.txt: pkg/plain/a.py: pkg/sub/__init__.p' +
    'y:21 pkg/sub/b.py: pkg/sub/data.txt: pkg/sub/deep/__init__.py:lx p' +
    'kg/sub/deep/skipme.py:10xlx pkg/sub/skipme.py:21 pkg/sub/zeta.py:',
    'pkg/sub',
    '',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:2xl0 dir/pkg2/a.py:0lx2x pkg/plain/a.py:2 pkg' +
    '/plain/b.py: pkg/plain/skipme.py:lx10x',
    'dir/pkg2/a.py',
    '',
    '-1',
    '1',
    '1',
    'a.pyc=cached 0',
    'Adding file a.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: pkg/sub/__init__.py: pkg/sub/deep/b.py: pkg/' +
    'sub/deep/bad.py:1x pkg/sub/deep/skipme.py:12',
    'pkg/sub/deep',
    '',
    '0',
    '1',
    '0',
    'b.pyc=compiled bad.py=source skipme.pyc=compiled',
    'Adding files from directory pkg/sub/deep'#10'Compiling pkg/sub/dee' +
    'p/b.py'#10'Adding b.pyc'#10'Compiling pkg/sub/deep/bad.py'#10'  Fi' +
    'le "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10'Adding bad.py'#10'Compil' +
    'ing pkg/sub/deep/skipme.py'#10'Adding skipme.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt:',
    'dir/pkg2',
    'top',
    '-1',
    '0',
    '0',
    'top/pkg2/__init__.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py: pkg/plain/skipme.py:1 pkg/plain/zeta.py: pkg/sub/' +
    '__init__.py: pkg/sub/a.py:l20 pkg/sub/data.txt: pkg/sub/deep/__ini' +
    't__.py:1x2 pkg/sub/deep/a.py:20 pkg/sub/deep/skipme.py:2 pkg/sub/s' +
    'kipme.py:',
    'pkg/sub/deep/a.py',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:lx21 dir/pkg2/data.txt: dir/pk' +
    'g2/skipme.py:l dir/pkg2/zeta.py:02lx pkg/__init__.py:l21 pkg/data.' +
    'txt: pkg/plain/b.py:1 pkg/plain/zeta.py: pkg/sub/__init__.py:2l0x ' +
    'pkg/sub/data.txt: pkg/sub/deep/__init__.py:1x02 pkg/sub/deep/data.' +
    'txt: pkg/sub/deep/skipme.py:',
    'dir/pkg2',
    '',
    '-1',
    '1',
    '0',
    'pkg2/__init__.pyc=compiled pkg2/b.pyc=cached 1 pkg2/skipme.pyc=cac' +
    'hed l pkg2/zeta.pyc=cached 0',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'Adding pkg2/b.pyc'#10'Adding ' +
    'pkg2/skipme.pyc'#10'Adding pkg2/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: pkg/bad.py: pkg/plain/b.p' +
    'y: pkg/skipme.py: pkg/sub/__init__.py: pkg/sub/b.py:l2 pkg/zeta.py' +
    ':',
    'pkg/plain',
    'top',
    '2',
    '1',
    '1',
    'top/b.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding top/b.pyc'#10,
    ''),
    ('dir/a.py:l dir/pkg2/__init__.py:0 dir/pkg2/b.py:lx0x dir/pkg2/bad.' +
    'py:0x dir/pkg2/data.txt: pkg/plain/b.py: pkg/sub/__init__.py: pkg/' +
    'sub/data.txt: pkg/sub/deep/__init__.py: pkg/sub/deep/b.py:210 pkg/' +
    'sub/deep/bad.py: pkg/sub/deep/skipme.py:',
    'dir/pkg2',
    '',
    '1',
    '0',
    '0',
    'pkg2/__init__.pyc=compiled pkg2/b.pyc=compiled pkg2/bad.py=source',
    '  File "dir/pkg2/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/bad.py: dir/pkg2/__init__.py:21 dir/pkg2/a.py: dir/pkg2/zeta.p' +
    'y: dir/skipme.py: dir/zeta.py: pkg/__init__.py:21 pkg/bad.py: pkg/' +
    'sub/__init__.py: pkg/sub/a.py:21x pkg/sub/data.txt: pkg/sub/skipme' +
    '.py:',
    'dir/pkg2/a.py',
    'top',
    '-1',
    '0',
    '1',
    'top/a.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py:1x dir/pkg2/data.txt: pkg/sub/__init__.py: pk' +
    'g/sub/a.py: pkg/sub/bad.py:1 pkg/sub/zeta.py:l',
    'dir/pkg2',
    'x/y',
    '5',
    '1',
    '0',
    '',
    'Adding package in dir/pkg2 as x/y/pkg2'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/plain/a.py:0x pkg/plain/data.txt: pkg/sub/deep/__init__.py:20x' +
    ' pkg/sub/deep/b.py:1 pkg/sub/deep/data.txt: pkg/sub/deep/skipme.py' +
    ': pkg/sub/deep/zeta.py:',
    'pkg/sub/deep',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/deep/__init__.pyc=cached 2 x/y/deep/b.pyc=cached 1 x/y/deep/ze' +
    'ta.pyc=compiled',
    'Adding package in pkg/sub/deep as x/y/deep'#10'Adding x/y/deep/__i' +
    'nit__.pyc'#10'Adding x/y/deep/b.pyc'#10'file ''pkg/sub/deep/skipme' +
    '.py'' skipped by filterfunc'#10'Compiling pkg/sub/deep/zeta.py'#10 +
    'Adding x/y/deep/zeta.pyc'#10,
    ''),
    ('dir/bad.py: dir/data.txt: dir/zeta.py: pkg/sub/__init__.py:02x pkg' +
    '/sub/a.py: pkg/sub/skipme.py:0l pkg/sub/zeta.py:',
    'dir',
    '',
    '2',
    '1',
    '1',
    'bad.py=source zeta.pyc=compiled',
    'Adding files from directory dir'#10'Compiling dir/bad.py'#10'  Fil' +
    'e "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError' +
    ': ''('' was never closed'#10#10'Adding bad.py'#10'Compiling dir/ze' +
    'ta.py'#10'Adding zeta.pyc'#10,
    ''),
    ('dir/bad.py: dir/pkg2/__init__.py:10xl dir/pkg2/data.txt: dir/zeta.' +
    'py: pkg/__init__.py:l0x2',
    'dir',
    '',
    '2',
    '0',
    '0',
    'bad.py=source zeta.pyc=compiled',
    '  File "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/bad.py:0x dir/zeta.py: pkg/__init__.py: pkg/a.py: pkg/b.py: pk' +
    'g/bad.py: pkg/sub/deep/__init__.py:',
    'pkg',
    '',
    '-1',
    '0',
    '1',
    'pkg/__init__.pyc=compiled pkg/a.pyc=compiled pkg/b.pyc=compiled pk' +
    'g/bad.py=source',
    '  File "pkg/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('pkg/__init__.py:2 pkg/data.txt:',
    'pkg',
    '',
    '-1',
    '1',
    '1',
    'pkg/__init__.pyc=cached 2',
    'Adding package in pkg as pkg'#10'Adding pkg/__init__.pyc'#10,
    ''),
    ('dir/b.py:2 dir/bad.py:1xlx2x dir/skipme.py:1 pkg/sub/__init__.py:',
    'dir',
    'x/y',
    '1',
    '0',
    '1',
    'x/y/b.pyc=compiled x/y/bad.py=source',
    '  File "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('pkg/__init__.py:2 pkg/sub/__init__.py:1l0x pkg/sub/a.py:l10 pkg/su' +
    'b/b.py:0xlx pkg/sub/deep/__init__.py: pkg/sub/zeta.py:012',
    'pkg/sub',
    '',
    '1',
    '1',
    '0',
    'sub/__init__.pyc=cached 1 sub/a.pyc=cached 1 sub/b.pyc=compiled su' +
    'b/deep/__init__.pyc=compiled sub/zeta.pyc=cached 1',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10'A' +
    'dding sub/a.pyc'#10'Compiling pkg/sub/b.py'#10'Adding sub/b.pyc'#10 +
    'Adding package in pkg/sub/deep as sub/deep'#10'Compiling pkg/sub/d' +
    'eep/__init__.py'#10'Adding sub/deep/__init__.pyc'#10'Adding sub/ze' +
    'ta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: pkg/plain/a.py: pkg/plain/b.py:0 pkg/plain/d' +
    'ata.txt: pkg/plain/zeta.py: pkg/sub/__init__.py:l pkg/sub/data.txt' +
    ': pkg/sub/deep/a.py:1x0xl pkg/sub/deep/skipme.py:1x02',
    'pkg/sub/data.txt',
    '',
    '0',
    '0',
    '1',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('pkg/__init__.py:2l0x pkg/plain/b.py: pkg/plain/skipme.py: pkg/sub/' +
    'deep/__init__.py: pkg/sub/deep/b.py:2 pkg/sub/deep/data.txt:',
    'pkg/plain',
    '',
    '-1',
    '1',
    '1',
    'b.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding b.pyc'#10'file ''pkg/plain/skipme.py'' skipped by filter' +
    'func'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:l12 dir/pkg2/data.txt: dir/pkg' +
    '2/skipme.py: dir/pkg2/zeta.py:2 pkg/__init__.py:l pkg/a.py: pkg/b.' +
    'py:01 pkg/plain/a.py: pkg/sub/deep/__init__.py:2x1x pkg/sub/deep/s' +
    'kipme.py:12 pkg/sub/deep/zeta.py:012 pkg/zeta.py:',
    'pkg/plain',
    '',
    '1',
    '1',
    '1',
    'a.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/a.py' +
    #10'Adding a.pyc'#10,
    ''),
    ('dir/b.py:10l dir/pkg2/__init__.py:l2 dir/pkg2/a.py: dir/pkg2/data.' +
    'txt: dir/pkg2/skipme.py: dir/zeta.py:lx2x pkg/a.py:0x pkg/data.txt' +
    ': pkg/skipme.py: pkg/sub/__init__.py: pkg/sub/bad.py:1 pkg/sub/zet' +
    'a.py:2x1x pkg/zeta.py:01x',
    'pkg/sub/zeta.py',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/zeta.pyc=compiled',
    'Compiling pkg/sub/zeta.py'#10'Adding file x/y/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/bad.py:1lx dir/pkg2/data.txt: dir/p' +
    'kg2/skipme.py:0 pkg/__init__.py: pkg/a.py: pkg/b.py:0l1 pkg/data.t' +
    'xt: pkg/plain/bad.py:l pkg/plain/zeta.py: pkg/zeta.py:1x',
    'dir/pkg2',
    'x/y',
    '-1',
    '0',
    '0',
    'x/y/pkg2/__init__.pyc=compiled x/y/pkg2/bad.pyc=cached 1 x/y/pkg2/' +
    'skipme.pyc=cached 0',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: dir/pkg2/skipme.py:0',
    'dir/pkg2',
    '',
    '0',
    '1',
    '0',
    'pkg2/__init__.pyc=compiled pkg2/skipme.pyc=cached 0',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'Adding pkg2/skipme.pyc'#10,
    ''),
    ('dir/a.py:l2x1 dir/b.py:1x dir/data.txt: dir/skipme.py: pkg/plain/b' +
    'ad.py: pkg/plain/skipme.py:0 pkg/plain/zeta.py: pkg/sub/deep/__ini' +
    't__.py: pkg/sub/deep/data.txt:',
    'pkg/sub/deep',
    'top',
    '1',
    '0',
    '0',
    'top/deep/__init__.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: pkg/__init__.py:lx0x pkg/data' +
    '.txt: pkg/skipme.py: pkg/sub/deep/__init__.py: pkg/sub/deep/b.py:2' +
    '0',
    'pkg',
    'top',
    '0',
    '1',
    '1',
    'top/pkg/__init__.pyc=compiled',
    'Adding package in pkg as top/pkg'#10'Compiling pkg/__init__.py'#10 +
    'Adding top/pkg/__init__.pyc'#10'file ''pkg/skipme.py'' skipped by ' +
    'filterfunc'#10,
    ''),
    ('pkg/__init__.py:1x0 pkg/a.py:1l0 pkg/plain/a.py:2l pkg/plain/skipm' +
    'e.py: pkg/plain/zeta.py: pkg/skipme.py:1x20 pkg/sub/__init__.py:20' +
    ' pkg/sub/a.py:12xl pkg/sub/b.py:1xl2x pkg/zeta.py:1lx',
    'pkg/sub',
    'top',
    '1',
    '0',
    '1',
    'top/sub/__init__.pyc=compiled top/sub/a.pyc=cached 1 top/sub/b.pyc' +
    '=compiled',
    '',
    ''),
    ('dir/b.py:l0 dir/bad.py:lx12 dir/pkg2/__init__.py:1l2x dir/zeta.py:' +
    ' pkg/data.txt: pkg/sub/__init__.py:l2x pkg/sub/bad.py:l1x pkg/sub/' +
    'skipme.py:',
    'pkg/sub',
    '',
    '-1',
    '1',
    '1',
    'sub/__init__.pyc=cached l sub/bad.pyc=cached l',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10'A' +
    'dding sub/bad.pyc'#10'file ''pkg/sub/skipme.py'' skipped by filter' +
    'func'#10,
    ''),
    ('pkg/__init__.py:2x pkg/sub/deep/skipme.py:lx',
    'pkg',
    '',
    '-1',
    '0',
    '1',
    'pkg/__init__.pyc=compiled',
    '',
    ''),
    ('dir/data.txt: dir/pkg2/__init__.py:l2 dir/pkg2/a.py:',
    'dir/pkg2',
    '',
    '1',
    '1',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=compiled',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'Compiling dir/pkg2/a.py'#10'A' +
    'dding pkg2/a.pyc'#10,
    ''),
    ('dir/b.py:2l dir/bad.py: dir/data.txt: dir/pkg2/__init__.py: dir/pk' +
    'g2/a.py: dir/pkg2/zeta.py:2 dir/skipme.py: pkg/__init__.py: pkg/pl' +
    'ain/b.py:lx02 pkg/plain/bad.py: pkg/plain/zeta.py: pkg/skipme.py: ' +
    'pkg/sub/__init__.py: pkg/sub/data.txt: pkg/zeta.py:1lx0x',
    'dir',
    '',
    '1',
    '1',
    '1',
    'b.pyc=compiled bad.py=source',
    'Adding files from directory dir'#10'Compiling dir/b.py'#10'Adding ' +
    'b.pyc'#10'Compiling dir/bad.py'#10'  File "dir/bad.py", line 1'#10 +
    '    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed'#10 +
    #10'Adding bad.py'#10'file ''dir/skipme.py'' skipped by filterfunc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/skipme.py: pkg/plain/bad.py: pkg/pl' +
    'ain/data.txt: pkg/plain/zeta.py:0xl2x',
    'dir/pkg2',
    '',
    '0',
    '1',
    '1',
    'pkg2/__init__.pyc=compiled',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'file ''dir/pkg2/skipme.py'' s' +
    'kipped by filterfunc'#10,
    ''),
    ('pkg/__init__.py:2l pkg/a.py: pkg/bad.py:l2',
    'pkg/bad.py',
    '',
    '-1',
    '0',
    '0',
    'bad.pyc=cached l',
    '',
    ''),
    ('dir/zeta.py: pkg/plain/bad.py: pkg/plain/skipme.py:0 pkg/plain/zet' +
    'a.py: pkg/sub/deep/__init__.py:',
    'pkg/plain',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/bad.py=source x/y/zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/bad.' +
    'py'#10'  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'       ' +
    ' ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding x/y/bad.p' +
    'y'#10'file ''pkg/plain/skipme.py'' skipped by filterfunc'#10'Compi' +
    'ling pkg/plain/zeta.py'#10'Adding x/y/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:1 pkg/__init__.py: pkg/b.py: pkg/bad.py:l pkg' +
    '/plain/data.txt: pkg/sub/deep/__init__.py:0xl pkg/zeta.py:',
    'pkg',
    'top',
    '1',
    '1',
    '1',
    'top/pkg/__init__.pyc=compiled top/pkg/b.pyc=compiled top/pkg/bad.p' +
    'y=source top/pkg/zeta.pyc=compiled',
    'Adding package in pkg as top/pkg'#10'Compiling pkg/__init__.py'#10 +
    'Adding top/pkg/__init__.pyc'#10'Compiling pkg/b.py'#10'Adding top/' +
    'pkg/b.pyc'#10'Compiling pkg/bad.py'#10'  File "pkg/bad.py", line 1' +
    #10'    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed' +
    #10#10'Adding top/pkg/bad.py'#10'Compiling pkg/zeta.py'#10'Adding t' +
    'op/pkg/zeta.pyc'#10,
    ''),
    ('dir/bad.py: dir/pkg2/skipme.py:2 dir/skipme.py:02 pkg/plain/data.t' +
    'xt: pkg/sub/__init__.py:l2x pkg/sub/b.py: pkg/sub/deep/__init__.py' +
    ':0',
    'pkg/sub',
    'top',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/a.py:10x dir/bad.py: dir/zeta.py:21x pkg/plain/data.txt: pkg/s' +
    'ub/deep/__init__.py: pkg/sub/deep/data.txt:',
    'dir/bad.py',
    '',
    '-1',
    '0',
    '1',
    'bad.py=source',
    '  File "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/bad.py:lx1x2 dir/pkg' +
    '2/zeta.py:1x0 pkg/sub/deep/__init__.py:2',
    'dir/pkg2/__init__.py',
    '',
    '-1',
    '1',
    '1',
    '__init__.pyc=compiled',
    'Compiling dir/pkg2/__init__.py'#10'Adding file __init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:l dir/pkg2/zeta.py: dir/skipme' +
    '.py: pkg/__init__.py: pkg/plain/data.txt: pkg/sub/deep/__init__.py' +
    ':2l0 pkg/sub/deep/a.py: pkg/sub/deep/bad.py: pkg/sub/deep/data.txt' +
    ': pkg/sub/deep/zeta.py: pkg/zeta.py:lx1',
    'pkg/sub/deep',
    '',
    '0',
    '1',
    '1',
    'deep/__init__.pyc=cached 0 deep/a.pyc=compiled deep/bad.py=source ' +
    'deep/zeta.pyc=compiled',
    'Adding package in pkg/sub/deep as deep'#10'Adding deep/__init__.py' +
    'c'#10'Compiling pkg/sub/deep/a.py'#10'Adding deep/a.pyc'#10'Compil' +
    'ing pkg/sub/deep/bad.py'#10'  File "pkg/sub/deep/bad.py", line 1'#10 +
    '    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed'#10 +
    #10'Adding deep/bad.py'#10'Compiling pkg/sub/deep/zeta.py'#10'Addin' +
    'g deep/zeta.pyc'#10,
    ''),
    ('dir/a.py:1 dir/b.py: pkg/plain/a.py:l01x pkg/plain/skipme.py:1xlx2' +
    'x pkg/plain/zeta.py: pkg/sub/deep/__init__.py:2x pkg/sub/deep/b.py' +
    ': pkg/sub/deep/data.txt: pkg/sub/deep/skipme.py:10xl',
    'pkg/plain',
    '',
    '-1',
    '0',
    '0',
    'a.pyc=cached l skipme.pyc=compiled zeta.pyc=compiled',
    '',
    ''),
    ('dir/b.py:l dir/pkg2/__init__.py:21xlx dir/pkg2/a.py:0xlx dir/pkg2/' +
    'skipme.py:0 dir/pkg2/zeta.py:01lx pkg/__init__.py: pkg/plain/a.py:' +
    ' pkg/plain/b.py:1x pkg/plain/bad.py: pkg/sub/deep/__init__.py: pkg' +
    '/sub/deep/a.py: pkg/sub/deep/b.py: pkg/sub/deep/data.txt: pkg/sub/' +
    'deep/skipme.py:l02x',
    'dir/pkg2/zeta.py',
    'x/y',
    '0',
    '0',
    '1',
    'x/y/zeta.pyc=cached 0',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/bad.py: dir/pkg2/dat' +
    'a.txt: dir/pkg2/zeta.py: pkg/plain/skipme.py: pkg/sub/__init__.py:' +
    '1x pkg/sub/a.py: pkg/sub/data.txt: pkg/sub/zeta.py:1x2x',
    'pkg/sub',
    'x/y',
    '0',
    '1',
    '0',
    'x/y/sub/__init__.pyc=compiled x/y/sub/a.pyc=compiled x/y/sub/zeta.' +
    'pyc=compiled',
    'Adding package in pkg/sub as x/y/sub'#10'Compiling pkg/sub/__init_' +
    '_.py'#10'Adding x/y/sub/__init__.pyc'#10'Compiling pkg/sub/a.py'#10 +
    'Adding x/y/sub/a.pyc'#10'Compiling pkg/sub/zeta.py'#10'Adding x/y/' +
    'sub/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: pkg/plain/b.py: pkg/sub/__init__.py: pkg/sub' +
    '/a.py: pkg/sub/b.py:0x2x pkg/sub/data.txt:',
    'pkg/sub/__init__.py',
    'x/y',
    '0',
    '1',
    '1',
    'x/y/__init__.pyc=compiled',
    'Compiling pkg/sub/__init__.py'#10'Adding file x/y/__init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:l1 dir/pkg2/data.txt: pkg/__init__.py:21x0x p' +
    'kg/bad.py:1x2xl pkg/plain/b.py:10xl pkg/plain/bad.py:lx0 pkg/plain' +
    '/skipme.py: pkg/sub/__init__.py:02x pkg/sub/deep/__init__.py:02 pk' +
    'g/sub/deep/a.py: pkg/sub/deep/bad.py: pkg/sub/deep/zeta.py: pkg/su' +
    'b/skipme.py:l1x',
    'dir/pkg2',
    '',
    '-1',
    '0',
    '1',
    'pkg2/__init__.pyc=cached l',
    '',
    ''),
    ('dir/a.py:0x1 dir/bad.py:02xlx dir/skipme.py:0x pkg/__init__.py: pk' +
    'g/a.py: pkg/data.txt: pkg/plain/a.py:0 pkg/plain/b.py: pkg/plain/z' +
    'eta.py:l0x pkg/skipme.py: pkg/sub/__init__.py: pkg/sub/b.py: pkg/s' +
    'ub/skipme.py:l0 pkg/sub/zeta.py:0 pkg/zeta.py:0l',
    'dir/a.py',
    '',
    '2',
    '1',
    '0',
    'a.pyc=compiled',
    'Compiling dir/a.py'#10'Adding file a.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/data.txt: pkg/sub/deep/__init__.py: pkg/sub/d' +
    'eep/b.py:l1',
    'pkg/sub/deep',
    'x/y',
    '1',
    '0',
    '0',
    'x/y/deep/__init__.pyc=compiled x/y/deep/b.pyc=cached 1',
    '',
    ''),
    ('dir/pkg2/__init__.py:2x0l dir/pkg2/a.py: dir/pkg2/bad.py: pkg/__in' +
    'it__.py:lx pkg/b.py: pkg/bad.py: pkg/data.txt: pkg/sub/a.py: pkg/s' +
    'ub/bad.py:0x1x2 pkg/sub/skipme.py:1x20',
    'dir/pkg2/bad.py',
    '',
    '2',
    '1',
    '1',
    'bad.py=source',
    'Compiling dir/pkg2/bad.py'#10'  File "dir/pkg2/bad.py", line 1'#10 +
    '    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed'#10 +
    #10'Adding file bad.py'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:lx02 dir/pkg2/b.py: dir/pkg2/d' +
    'ata.txt: dir/pkg2/skipme.py:20x1x pkg/__init__.py:021 pkg/a.py:l1 ' +
    'pkg/bad.py:l2 pkg/data.txt: pkg/zeta.py:',
    'pkg',
    '',
    '-1',
    '1',
    '1',
    'pkg/__init__.pyc=cached 0 pkg/a.pyc=cached l pkg/bad.pyc=cached l ' +
    'pkg/zeta.pyc=compiled',
    'Adding package in pkg as pkg'#10'Adding pkg/__init__.pyc'#10'Addin' +
    'g pkg/a.pyc'#10'Adding pkg/bad.pyc'#10'Compiling pkg/zeta.py'#10'A' +
    'dding pkg/zeta.pyc'#10,
    ''),
    ('pkg/plain/b.py:1lx0 pkg/plain/bad.py:l1 pkg/plain/data.txt: pkg/pl' +
    'ain/zeta.py:0lx2x pkg/sub/data.txt:',
    'pkg/sub',
    'top',
    '1',
    '1',
    '1',
    '',
    'Adding files from directory pkg/sub'#10,
    ''),
    ('dir/pkg2/__init__.py:20 dir/pkg2/bad.py:2 pkg/__init__.py: pkg/bad' +
    '.py: pkg/data.txt: pkg/plain/data.txt: pkg/sub/b.py: pkg/sub/data.' +
    'txt: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:0lx pkg/sub/deep/' +
    'skipme.py:1 pkg/sub/zeta.py: pkg/zeta.py:',
    'dir/pkg2',
    '',
    '0',
    '1',
    '0',
    'pkg2/__init__.pyc=cached 0 pkg2/bad.py=source',
    'Adding package in dir/pkg2 as pkg2'#10'Adding pkg2/__init__.pyc'#10 +
    'Compiling dir/pkg2/bad.py'#10'  File "dir/pkg2/bad.py", line 1'#10 +
    '    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed'#10 +
    #10'Adding pkg2/bad.py'#10,
    ''),
    ('pkg/__init__.py:2 pkg/bad.py:0 pkg/data.txt: pkg/skipme.py: pkg/su' +
    'b/__init__.py:0 pkg/sub/data.txt: pkg/sub/deep/__init__.py:l pkg/s' +
    'ub/deep/zeta.py:',
    'pkg/sub',
    '',
    '-1',
    '0',
    '0',
    'sub/__init__.pyc=cached 0 sub/deep/__init__.pyc=cached l sub/deep/' +
    'zeta.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py:2 pkg/a.py:1 pkg/data.txt: pkg/plain/bad.py: pkg/s' +
    'kipme.py:0lx pkg/zeta.py:l20x',
    'pkg',
    'x/y',
    '-1',
    '0',
    '0',
    'x/y/pkg/__init__.pyc=cached 2 x/y/pkg/a.pyc=cached 1 x/y/pkg/skipm' +
    'e.pyc=cached 0 x/y/pkg/zeta.pyc=cached l',
    '',
    ''),
    ('dir/b.py:20 dir/data.txt: dir/pkg2/__init__.py:0x1 dir/pkg2/a.py:0' +
    ' dir/pkg2/b.py: dir/pkg2/zeta.py: dir/zeta.py:1x pkg/__init__.py:0' +
    'l1 pkg/a.py:1x0l pkg/sub/__init__.py: pkg/sub/a.py: pkg/sub/b.py: ' +
    'pkg/sub/bad.py:01 pkg/sub/data.txt: pkg/sub/deep/__init__.py:1l2 p' +
    'kg/sub/deep/data.txt: pkg/zeta.py:',
    'dir/pkg2',
    'top',
    '-1',
    '0',
    '0',
    'top/pkg2/__init__.pyc=cached 1 top/pkg2/a.pyc=cached 0 top/pkg2/b.' +
    'pyc=compiled top/pkg2/zeta.pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/skipme.py: dir/zeta.py:12x pkg/sub/__init__.py: pkg/' +
    'sub/zeta.py:2x1',
    'pkg/sub',
    '',
    '0',
    '0',
    '1',
    'sub/__init__.pyc=compiled sub/zeta.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py:012 pkg/plain/a.py:lx1 pkg/plain/zeta.py:0xl1 pkg/' +
    'sub/b.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:l01 pkg/sub/' +
    'skipme.py: pkg/sub/zeta.py:',
    'pkg/plain/a.py',
    'top',
    '-1',
    '0',
    '1',
    'top/a.pyc=cached 1',
    '',
    ''),
    ('dir/data.txt: pkg/__init__.py:lx12x pkg/b.py: pkg/data.txt: pkg/pl' +
    'ain/skipme.py: pkg/plain/zeta.py: pkg/sub/__init__.py:1lx2 pkg/sub' +
    '/a.py: pkg/sub/bad.py: pkg/sub/data.txt: pkg/sub/deep/__init__.py:' +
    'lx pkg/sub/deep/a.py: pkg/sub/deep/b.py: pkg/sub/deep/data.txt: pk' +
    'g/zeta.py:2',
    'pkg',
    '',
    '5',
    '1',
    '0',
    '',
    'Adding package in pkg as pkg'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/__init__.py:lx0 pkg/a.py:0x2lx pkg/sub/deep/skipme.py:0lx',
    'pkg/__init__.py',
    'top',
    '-1',
    '1',
    '0',
    'top/__init__.pyc=cached 0',
    'Adding file top/__init__.pyc'#10,
    ''),
    ('dir/a.py: dir/b.py: dir/bad.py: dir/data.txt: dir/pkg2/__init__.py' +
    ': dir/pkg2/b.py:2lx dir/pkg2/bad.py: dir/pkg2/zeta.py:lx0 pkg/__in' +
    'it__.py: pkg/b.py: pkg/bad.py:12 pkg/data.txt: pkg/plain/b.py:12x ' +
    'pkg/plain/bad.py:lx0 pkg/plain/zeta.py: pkg/sub/__init__.py:2l pkg' +
    '/sub/b.py: pkg/sub/data.txt: pkg/zeta.py:',
    'dir/pkg2/b.py',
    'x/y',
    '-1',
    '1',
    '0',
    'x/y/b.pyc=cached 2',
    'Adding file x/y/b.pyc'#10,
    ''),
    ('dir/bad.py:l2 dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py: d' +
    'ir/pkg2/b.py:2x0 dir/pkg2/data.txt: dir/pkg2/zeta.py: dir/skipme.p' +
    'y: dir/zeta.py:',
    'dir/pkg2/zeta.py',
    'top',
    '-1',
    '1',
    '1',
    'top/zeta.pyc=compiled',
    'Compiling dir/pkg2/zeta.py'#10'Adding file top/zeta.pyc'#10,
    ''),
    ('dir/a.py: dir/data.txt: dir/pkg2/__init__.py:0 dir/pkg2/bad.py: di' +
    'r/pkg2/skipme.py: dir/skipme.py: pkg/__init__.py: pkg/bad.py:021 p' +
    'kg/data.txt: pkg/sub/__init__.py:1 pkg/sub/deep/a.py: pkg/sub/deep' +
    '/b.py:lx01 pkg/sub/deep/skipme.py: pkg/zeta.py:01lx',
    'pkg/sub',
    '',
    '1',
    '1',
    '0',
    'sub/__init__.pyc=cached 1',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: pkg/sub/deep/__init__.py:2 pkg/sub/deep/a.py' +
    ':',
    'pkg/sub/deep',
    'x/y',
    '2',
    '0',
    '0',
    'x/y/deep/__init__.pyc=cached 2 x/y/deep/a.pyc=compiled',
    '',
    ''),
    ('dir/b.py:21 dir/data.txt: dir/pkg2/__init__.py:2lx dir/pkg2/a.py: ' +
    'dir/pkg2/bad.py:2x1x dir/skipme.py:0x1 dir/zeta.py: pkg/__init__.p' +
    'y: pkg/sub/__init__.py:lx0x1',
    'dir',
    'top',
    '0',
    '0',
    '0',
    'top/b.pyc=compiled top/skipme.pyc=compiled top/zeta.pyc=compiled',
    '',
    ''),
    ('dir/b.py: dir/bad.py: dir/pkg2/__init__.py:2x1 dir/pkg2/zeta.py:0l' +
    ' dir/zeta.py: pkg/sub/__init__.py:20x pkg/sub/b.py: pkg/sub/deep/a' +
    '.py:',
    'dir/pkg2/__init__.py',
    '',
    '5',
    '1',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/__init__.py:0x2 pkg/bad.py:20 pkg/skipme.py: pkg/sub/__init__.' +
    'py:2l0x pkg/sub/a.py: pkg/sub/data.txt: pkg/sub/deep/__init__.py: ' +
    'pkg/sub/deep/bad.py:2 pkg/sub/deep/data.txt: pkg/sub/deep/zeta.py:' +
    ' pkg/zeta.py:0x',
    'pkg/sub/deep/data.txt',
    '',
    '-1',
    '0',
    '0',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('dir/pkg2/__init__.py:02x pkg/sub/__init__.py: pkg/sub/data.txt: pk' +
    'g/sub/zeta.py:',
    'pkg/sub/__init__.py',
    'top',
    '-1',
    '0',
    '0',
    'top/__init__.pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/bad.py:lx dir/skipme.py: pkg/sub/deep/__init__.py: p' +
    'kg/sub/deep/b.py: pkg/sub/deep/skipme.py:',
    'pkg/sub/deep',
    'top',
    '5',
    '1',
    '1',
    '',
    'Adding package in pkg/sub/deep as top/deep'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:0x1x pkg/__init__.py: pkg/skipme.py:2l pkg/su' +
    'b/__init__.py:10',
    'pkg',
    '',
    '-1',
    '1',
    '1',
    'pkg/__init__.pyc=compiled pkg/sub/__init__.pyc=cached 0',
    'Adding package in pkg as pkg'#10'Compiling pkg/__init__.py'#10'Add' +
    'ing pkg/__init__.pyc'#10'file ''pkg/skipme.py'' skipped by filterf' +
    'unc'#10'Adding package in pkg/sub as pkg/sub'#10'Adding pkg/sub/__' +
    'init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/skipme.py: pkg/__ini' +
    't__.py: pkg/b.py:',
    'dir/pkg2',
    '',
    '-1',
    '0',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=compiled',
    '',
    ''),
    ('dir/skipme.py: pkg/__init__.py:lx pkg/bad.py: pkg/plain/bad.py:0 p' +
    'kg/plain/data.txt: pkg/plain/skipme.py:0 pkg/plain/zeta.py: pkg/su' +
    'b/__init__.py:2x1xlx',
    'pkg/plain',
    'top',
    '2',
    '1',
    '0',
    'top/bad.py=source top/skipme.pyc=compiled top/zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/bad.' +
    'py'#10'  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'       ' +
    ' ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding top/bad.p' +
    'y'#10'Compiling pkg/plain/skipme.py'#10'Adding top/skipme.pyc'#10'C' +
    'ompiling pkg/plain/zeta.py'#10'Adding top/zeta.pyc'#10,
    ''),
    ('pkg/plain/b.py:2x1x0 pkg/plain/zeta.py:12 pkg/sub/deep/__init__.py' +
    ':',
    'pkg/sub/deep',
    'x/y',
    '-1',
    '1',
    '0',
    'x/y/deep/__init__.pyc=compiled',
    'Adding package in pkg/sub/deep as x/y/deep'#10'Compiling pkg/sub/d' +
    'eep/__init__.py'#10'Adding x/y/deep/__init__.pyc'#10,
    ''),
    ('pkg/plain/bad.py: pkg/plain/skipme.py:0 pkg/plain/zeta.py:1 pkg/su' +
    'b/__init__.py: pkg/sub/bad.py:02 pkg/sub/skipme.py:lx02',
    'pkg/plain',
    '',
    '-1',
    '1',
    '1',
    'bad.py=source zeta.pyc=cached 1',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/bad.' +
    'py'#10'  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'       ' +
    ' ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding bad.py'#10 +
    'file ''pkg/plain/skipme.py'' skipped by filterfunc'#10'Adding zeta' +
    '.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py: pkg/__init__.py:l pkg/sub/dee' +
    'p/__init__.py: pkg/sub/deep/data.txt: pkg/sub/deep/zeta.py:',
    'pkg/sub/deep',
    'x/y',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py: pkg/sub/__init__.py: pkg/sub/deep/__init__.p' +
    'y: pkg/sub/deep/a.py:lx0x pkg/sub/deep/bad.py:2',
    'pkg/sub/deep',
    '',
    '-1',
    '0',
    '0',
    'deep/__init__.pyc=compiled deep/a.pyc=compiled deep/bad.pyc=cached' +
    ' 2',
    '',
    ''),
    ('dir/pkg2/__init__.py:lx1x2x pkg/plain/a.py:lx2x pkg/plain/zeta.py:' +
    'l2 pkg/sub/__init__.py:1 pkg/sub/b.py: pkg/sub/deep/__init__.py: p' +
    'kg/sub/deep/a.py: pkg/sub/deep/zeta.py:2l pkg/sub/skipme.py:l pkg/' +
    'sub/zeta.py:0x2',
    'dir/pkg2',
    '',
    '-1',
    '1',
    '1',
    'pkg2/__init__.pyc=compiled',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:10x2 dir/pkg2/a.py:1l0 pkg/plain/b.py: pkg/pl' +
    'ain/skipme.py:',
    'dir/pkg2',
    '',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/plain/data.txt: pkg/plain/zeta.py: pkg/sub/deep/__init__.py:01' +
    'l pkg/sub/deep/a.py: pkg/sub/deep/b.py: pkg/sub/deep/bad.py:',
    'pkg/sub/deep',
    'x/y',
    '2',
    '0',
    '1',
    'x/y/deep/__init__.pyc=compiled x/y/deep/a.pyc=compiled x/y/deep/b.' +
    'pyc=compiled x/y/deep/bad.py=source',
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:lx dir/pkg2/bad.py: pkg/plain/a.py:lx pkg/pla' +
    'in/b.py: pkg/plain/skipme.py: pkg/sub/__init__.py:1 pkg/sub/skipme' +
    '.py:0x2x1',
    'dir/pkg2',
    'top',
    '0',
    '1',
    '1',
    'top/pkg2/__init__.pyc=compiled top/pkg2/bad.py=source',
    'Adding package in dir/pkg2 as top/pkg2'#10'Compiling dir/pkg2/__in' +
    'it__.py'#10'Adding top/pkg2/__init__.pyc'#10'Compiling dir/pkg2/ba' +
    'd.py'#10'  File "dir/pkg2/bad.py", line 1'#10'    x = ('#10'      ' +
    '  ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding top/pkg2' +
    '/bad.py'#10,
    ''),
    ('pkg/plain/a.py:2 pkg/plain/data.txt: pkg/sub/deep/__init__.py:0xl2' +
    ' pkg/sub/deep/b.py: pkg/sub/deep/bad.py:',
    'pkg/plain',
    'x/y',
    '5',
    '1',
    '0',
    '',
    'Adding files from directory pkg/plain'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/b.py: dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/bad.py: di' +
    'r/pkg2/zeta.py:1 dir/skipme.py: pkg/plain/a.py:2x0x pkg/plain/b.py' +
    ':12 pkg/plain/zeta.py: pkg/sub/__init__.py:1x2x0 pkg/sub/b.py: pkg' +
    '/sub/data.txt: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py: pkg/su' +
    'b/skipme.py:02l pkg/sub/zeta.py:',
    'pkg/sub/deep',
    '',
    '-1',
    '0',
    '1',
    'deep/__init__.pyc=compiled deep/a.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py:l dir/pkg2/b.py: dir/pkg2/bad.py: dir/pkg2/da' +
    'ta.txt: dir/pkg2/skipme.py: pkg/__init__.py:l02x pkg/bad.py: pkg/p' +
    'lain/bad.py: pkg/skipme.py: pkg/sub/__init__.py: pkg/sub/a.py: pkg' +
    '/sub/b.py: pkg/sub/bad.py:lx10 pkg/sub/data.txt: pkg/sub/deep/__in' +
    'it__.py:021 pkg/sub/deep/b.py: pkg/sub/deep/bad.py:',
    'pkg/sub/deep/bad.py',
    'top',
    '1',
    '1',
    '0',
    'top/bad.py=source',
    'Compiling pkg/sub/deep/bad.py'#10'  File "pkg/sub/deep/bad.py", li' +
    'ne 1'#10'    x = ('#10'        ^'#10'SyntaxError: ''('' was never ' +
    'closed'#10#10'Adding file top/bad.py'#10,
    ''),
    ('dir/b.py: dir/pkg2/__init__.py:0l dir/pkg2/bad.py:02 pkg/__init__.' +
    'py: pkg/a.py:12lx pkg/plain/a.py: pkg/plain/bad.py: pkg/sub/__init' +
    '__.py: pkg/sub/a.py: pkg/sub/b.py: pkg/sub/bad.py:',
    'pkg/plain',
    '',
    '-1',
    '0',
    '1',
    'a.pyc=compiled bad.py=source',
    '  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/a.py: dir/pkg2/data.txt: dir/pkg2/skipme.py: dir/pkg2/zet' +
    'a.py:l1x2 pkg/sub/deep/__init__.py:0x12 pkg/sub/deep/a.py:01 pkg/s' +
    'ub/deep/bad.py: pkg/sub/deep/data.txt:',
    'dir/pkg2',
    '',
    '5',
    '1',
    '0',
    '',
    'Adding files from directory dir/pkg2'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:01lx dir/pkg2/zeta.py: pkg/__i' +
    'nit__.py: pkg/plain/a.py:1lx0x pkg/plain/b.py:l1 pkg/plain/skipme.' +
    'py: pkg/skipme.py: pkg/sub/__init__.py:2lx pkg/sub/a.py: pkg/sub/b' +
    'ad.py: pkg/sub/deep/__init__.py:12 pkg/sub/deep/a.py:1xl2 pkg/sub/' +
    'deep/skipme.py:lx0 pkg/sub/deep/zeta.py:l0x pkg/sub/zeta.py:',
    'pkg/plain',
    '',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/a.py:120x dir/pkg2/data.txt: dir/pkg2/zeta.py: pkg/__init' +
    '__.py: pkg/bad.py: pkg/data.txt: pkg/sub/data.txt: pkg/sub/deep/__' +
    'init__.py: pkg/zeta.py:',
    'dir/pkg2',
    '',
    '1',
    '0',
    '0',
    'a.pyc=cached 1 zeta.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/b.py:l dir/pkg2/data.txt: dir/pkg2/' +
    'skipme.py: dir/pkg2/zeta.py:l pkg/__init__.py:12xlx pkg/a.py: pkg/' +
    'bad.py: pkg/sub/__init__.py:l pkg/sub/deep/__init__.py:lx pkg/sub/' +
    'deep/zeta.py: pkg/sub/zeta.py: pkg/zeta.py:',
    'dir/pkg2',
    'x/y',
    '5',
    '1',
    '0',
    '',
    'Adding package in dir/pkg2 as x/y/pkg2'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:02l dir/pkg2/a.py:21 dir/pkg2/skipme.py: pkg/' +
    '__init__.py:0l pkg/sub/deep/__init__.py:',
    'dir/pkg2',
    '',
    '0',
    '0',
    '1',
    'pkg2/__init__.pyc=cached 0 pkg2/a.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py:2 dir/pkg2/skipme.py: dir/pkg2/zeta.py: pkg/s' +
    'ub/b.py:1 pkg/sub/deep/__init__.py:12x0 pkg/sub/skipme.py:2x1xlx',
    'pkg/sub',
    'x/y',
    '0',
    '0',
    '1',
    'x/y/b.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py:1x pkg/a.py:20 pkg/b.py:2 pkg/data.txt: pkg/plain/' +
    'b.py: pkg/plain/zeta.py:01l pkg/zeta.py:0xl2',
    'pkg/__init__.py',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/__init__.pyc=compiled',
    '',
    ''),
    ('dir/data.txt: dir/pkg2/a.py:2lx1 dir/pkg2/b.py: dir/pkg2/data.txt:' +
    ' dir/pkg2/skipme.py: pkg/__init__.py: pkg/bad.py: pkg/sub/__init__' +
    '.py: pkg/sub/b.py:20x1 pkg/sub/skipme.py: pkg/sub/zeta.py:',
    'dir/pkg2',
    '',
    '-1',
    '1',
    '0',
    'a.pyc=cached 1 b.pyc=compiled skipme.pyc=compiled',
    'Adding files from directory dir/pkg2'#10'Adding a.pyc'#10'Compilin' +
    'g dir/pkg2/b.py'#10'Adding b.pyc'#10'Compiling dir/pkg2/skipme.py'#10 +
    'Adding skipme.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/plain/data.txt: pkg/plain/zeta.py: pkg/skipme' +
    '.py: pkg/sub/__init__.py: pkg/sub/deep/__init__.py:2xl0 pkg/sub/sk' +
    'ipme.py: pkg/sub/zeta.py:1 pkg/zeta.py:',
    'pkg/plain',
    '',
    '2',
    '0',
    '0',
    'zeta.pyc=compiled',
    '',
    ''),
    ('pkg/plain/b.py:0 pkg/plain/zeta.py: pkg/sub/__init__.py: pkg/sub/b' +
    '.py:1x02 pkg/sub/data.txt: pkg/sub/deep/__init__.py:10 pkg/sub/dee' +
    'p/a.py: pkg/sub/deep/data.txt: pkg/sub/deep/skipme.py:012x pkg/sub' +
    '/deep/zeta.py: pkg/sub/skipme.py:',
    'pkg/sub/deep',
    'top',
    '1',
    '0',
    '0',
    'top/deep/__init__.pyc=cached 1 top/deep/a.pyc=compiled top/deep/sk' +
    'ipme.pyc=cached 1 top/deep/zeta.pyc=compiled',
    '',
    ''),
    ('dir/bad.py:l1 dir/data.txt: dir/skipme.py:lx0x2x pkg/__init__.py: ' +
    'pkg/skipme.py:',
    'pkg/skipme.py',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('pkg/__init__.py:0xl1 pkg/a.py: pkg/bad.py:012 pkg/zeta.py:02',
    'pkg',
    'top',
    '2',
    '0',
    '1',
    'top/pkg/__init__.pyc=compiled top/pkg/a.pyc=compiled top/pkg/bad.p' +
    'yc=cached 2 top/pkg/zeta.pyc=cached 2',
    '',
    ''),
    ('dir/a.py:0xlx dir/bad.py: dir/skipme.py:lx1x0 pkg/__init__.py:',
    'dir',
    'top',
    '2',
    '1',
    '0',
    'top/a.pyc=compiled top/bad.py=source top/skipme.pyc=compiled',
    'Adding files from directory dir'#10'Compiling dir/a.py'#10'Adding ' +
    'top/a.pyc'#10'Compiling dir/bad.py'#10'  File "dir/bad.py", line 1' +
    #10'    x = ('#10'        ^'#10'SyntaxError: ''('' was never closed' +
    #10#10'Adding top/bad.py'#10'Compiling dir/skipme.py'#10'Adding top' +
    '/skipme.pyc'#10,
    ''),
    ('dir/a.py: dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py: dir/p' +
    'kg2/b.py:20l dir/pkg2/skipme.py: pkg/__init__.py: pkg/data.txt: pk' +
    'g/sub/__init__.py: pkg/sub/a.py:',
    'dir/pkg2',
    'top',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/bad.py: dir/pkg2/zeta.py: pkg/sub/__init__.py:1l pkg/sub/' +
    'skipme.py:02',
    'pkg/sub/__init__.py',
    '',
    '-1',
    '0',
    '0',
    '__init__.pyc=cached l',
    '',
    ''),
    ('dir/pkg2/__init__.py: pkg/sub/deep/__init__.py: pkg/sub/deep/data.' +
    'txt: pkg/sub/deep/skipme.py:',
    'pkg/sub/deep/data.txt',
    'top',
    '1',
    '1',
    '0',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('dir/b.py:2x pkg/__init__.py: pkg/a.py: pkg/data.txt: pkg/plain/a.p' +
    'y:2 pkg/plain/b.py:l20x pkg/plain/skipme.py: pkg/sub/__init__.py: ' +
    'pkg/sub/a.py: pkg/sub/b.py: pkg/sub/deep/__init__.py: pkg/sub/zeta' +
    '.py:2l pkg/zeta.py:',
    'pkg/sub',
    '',
    '1',
    '0',
    '0',
    'sub/__init__.pyc=compiled sub/a.pyc=compiled sub/b.pyc=compiled su' +
    'b/deep/__init__.pyc=compiled sub/zeta.pyc=compiled',
    '',
    ''),
    ('pkg/sub/__init__.py: pkg/sub/bad.py:',
    'pkg/sub',
    'top',
    '2',
    '0',
    '0',
    'top/sub/__init__.pyc=compiled top/sub/bad.py=source',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/a.py:2x dir/data.txt: dir/zeta.py: pkg/plain/a.py:2x pkg/plain' +
    '/b.py: pkg/plain/bad.py: pkg/plain/data.txt: pkg/sub/deep/__init__' +
    '.py:012x pkg/sub/deep/bad.py:',
    'dir/a.py',
    '',
    '1',
    '0',
    '1',
    'a.pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/b.py:10 dir/pkg2/__init__.py:01 dir/pkg2/bad.py: dir' +
    '/pkg2/data.txt: dir/pkg2/zeta.py: pkg/__init__.py: pkg/bad.py:l1x2' +
    ' pkg/data.txt: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py: pkg/su' +
    'b/deep/b.py:1x pkg/sub/deep/bad.py:0x pkg/sub/deep/data.txt: pkg/z' +
    'eta.py:',
    'pkg/sub/deep',
    '',
    '1',
    '0',
    '0',
    'deep/__init__.pyc=compiled deep/a.pyc=compiled deep/b.pyc=compiled' +
    ' deep/bad.py=source',
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/data.txt:',
    'dir/data.txt',
    '',
    '-1',
    '1',
    '1',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:20',
    'dir/pkg2',
    '',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:2 dir/pkg2/skipme.py: pkg/__init__.py: pkg/su' +
    'b/deep/__init__.py:l21',
    'dir/pkg2',
    'top',
    '0',
    '1',
    '1',
    'top/pkg2/__init__.pyc=compiled',
    'Adding package in dir/pkg2 as top/pkg2'#10'Compiling dir/pkg2/__in' +
    'it__.py'#10'Adding top/pkg2/__init__.pyc'#10'file ''dir/pkg2/skipm' +
    'e.py'' skipped by filterfunc'#10,
    ''),
    ('pkg/__init__.py: pkg/bad.py: pkg/skipme.py:1 pkg/sub/__init__.py: ' +
    'pkg/sub/bad.py:l pkg/sub/deep/__init__.py:2x pkg/sub/deep/a.py:1xl' +
    'x0 pkg/sub/deep/b.py:0x pkg/sub/deep/data.txt: pkg/sub/deep/skipme' +
    '.py:01 pkg/sub/zeta.py:',
    'pkg/sub',
    '',
    '2',
    '0',
    '0',
    'sub/__init__.pyc=compiled sub/bad.py=source sub/deep/__init__.pyc=' +
    'compiled sub/deep/a.pyc=compiled sub/deep/b.pyc=compiled sub/deep/' +
    'skipme.pyc=compiled sub/zeta.pyc=compiled',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:l2 dir/pkg2/data.txt: dir/pkg2/zeta.py:0l pkg' +
    '/__init__.py:2l0 pkg/a.py: pkg/b.py: pkg/bad.py: pkg/plain/b.py: p' +
    'kg/plain/bad.py: pkg/plain/zeta.py:2lx pkg/sub/__init__.py: pkg/su' +
    'b/zeta.py:',
    'dir/pkg2/zeta.py',
    '',
    '-1',
    '1',
    '0',
    'zeta.pyc=cached l',
    'Adding file zeta.pyc'#10,
    ''),
    ('dir/zeta.py:1xl pkg/__init__.py:1 pkg/b.py:20 pkg/data.txt: pkg/su' +
    'b/__init__.py: pkg/sub/a.py: pkg/sub/b.py:l12 pkg/sub/bad.py:',
    'pkg/sub',
    'top',
    '2',
    '0',
    '1',
    'top/sub/__init__.pyc=compiled top/sub/a.pyc=compiled top/sub/b.pyc' +
    '=cached 2 top/sub/bad.py=source',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:2x pkg/__init__.py:10 pkg/b.py: pkg/plain/ski' +
    'pme.py:0 pkg/skipme.py:1 pkg/sub/deep/__init__.py:2 pkg/sub/deep/a' +
    '.py: pkg/sub/deep/zeta.py:10l',
    'pkg/plain',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/data.txt: dir/skipme.py: pkg/__init__.py: pkg/sub/__init_' +
    '_.py:2x pkg/sub/b.py: pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:' +
    '21 pkg/sub/deep/bad.py:l pkg/sub/deep/data.txt: pkg/sub/deep/zeta.' +
    'py: pkg/sub/zeta.py:0 pkg/zeta.py:',
    'pkg/sub/deep',
    '',
    '-1',
    '0',
    '1',
    'deep/__init__.pyc=compiled deep/a.pyc=cached 1 deep/bad.pyc=cached' +
    ' l deep/zeta.pyc=compiled',
    '',
    ''),
    ('dir/bad.py:l1 dir/data.txt: dir/pkg2/a.py: dir/pkg2/bad.py: dir/pk' +
    'g2/zeta.py: pkg/__init__.py: pkg/a.py: pkg/b.py:20x1x pkg/skipme.p' +
    'y:2 pkg/sub/deep/__init__.py:1 pkg/sub/deep/bad.py:0x1 pkg/sub/dee' +
    'p/zeta.py:',
    'dir/pkg2',
    '',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/a.py: dir/pkg2/__init__.py:21x0 dir/pkg2/a.py:l10 dir/pkg2/b.p' +
    'y: dir/pkg2/data.txt: pkg/__init__.py: pkg/a.py: pkg/b.py: pkg/pla' +
    'in/b.py:1x pkg/plain/zeta.py:1 pkg/skipme.py: pkg/sub/deep/__init_' +
    '_.py:10 pkg/sub/deep/b.py: pkg/sub/deep/skipme.py:10',
    'pkg/sub/deep/__init__.py',
    'x/y',
    '0',
    '0',
    '1',
    'x/y/__init__.pyc=cached 0',
    '',
    ''),
    ('dir/a.py:1x dir/data.txt: dir/skipme.py:lx dir/zeta.py:lx0x pkg/pl' +
    'ain/data.txt: pkg/plain/zeta.py:1x02x pkg/sub/deep/skipme.py:2l',
    'pkg/plain/data.txt',
    'x/y',
    '-1',
    '1',
    '1',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('pkg/plain/b.py: pkg/plain/data.txt: pkg/plain/skipme.py:',
    'pkg/plain',
    '',
    '-1',
    '1',
    '0',
    'b.pyc=compiled skipme.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/b.py' +
    #10'Adding b.pyc'#10'Compiling pkg/plain/skipme.py'#10'Adding skipm' +
    'e.pyc'#10,
    ''),
    ('dir/a.py:2 dir/b.py: dir/pkg2/__init__.py: dir/pkg2/b.py:2lx1 dir/' +
    'pkg2/data.txt: dir/zeta.py: pkg/__init__.py:1l2 pkg/b.py:l1x0x pkg' +
    '/bad.py:lx2 pkg/data.txt: pkg/plain/skipme.py:',
    'dir',
    '',
    '-1',
    '1',
    '0',
    'a.pyc=cached 2 b.pyc=compiled zeta.pyc=compiled',
    'Adding files from directory dir'#10'Adding a.pyc'#10'Compiling dir' +
    '/b.py'#10'Adding b.pyc'#10'Compiling dir/zeta.py'#10'Adding zeta.p' +
    'yc'#10,
    ''),
    ('dir/data.txt: dir/pkg2/__init__.py:0lx dir/pkg2/bad.py: dir/pkg2/z' +
    'eta.py: pkg/__init__.py:2 pkg/sub/__init__.py: pkg/sub/a.py: pkg/s' +
    'ub/b.py:',
    'dir/data.txt',
    'top',
    '1',
    '0',
    '0',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('pkg/__init__.py:1 pkg/sub/__init__.py: pkg/sub/zeta.py:',
    'pkg',
    '',
    '-1',
    '1',
    '0',
    'pkg/__init__.pyc=cached 1 pkg/sub/__init__.pyc=compiled pkg/sub/ze' +
    'ta.pyc=compiled',
    'Adding package in pkg as pkg'#10'Adding pkg/__init__.pyc'#10'Addin' +
    'g package in pkg/sub as pkg/sub'#10'Compiling pkg/sub/__init__.py'#10 +
    'Adding pkg/sub/__init__.pyc'#10'Compiling pkg/sub/zeta.py'#10'Addi' +
    'ng pkg/sub/zeta.pyc'#10,
    ''),
    ('dir/data.txt: dir/pkg2/__init__.py:1 dir/skipme.py:l2 dir/zeta.py:' +
    'lx0x2 pkg/__init__.py:0x1x pkg/b.py: pkg/sub/__init__.py:2x',
    'dir/zeta.py',
    '',
    '5',
    '1',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/b.py: pkg/sub/__init__.py: pkg/sub/deep/__init__.py:1 pkg/sub/' +
    'zeta.py:',
    'pkg/sub/__init__.py',
    'top',
    '5',
    '0',
    '1',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/a.py:1 dir/data.txt: dir/pkg2/__init__.py:l01x dir/pkg2/bad.py' +
    ': dir/skipme.py: pkg/__init__.py: pkg/data.txt: pkg/plain/data.txt' +
    ': pkg/sub/deep/__init__.py:2x1 pkg/sub/deep/a.py:',
    'dir',
    '',
    '-1',
    '0',
    '1',
    'a.pyc=cached 1',
    '',
    ''),
    ('pkg/sub/__init__.py:l pkg/sub/data.txt: pkg/sub/deep/__init__.py:',
    'pkg/sub/deep/__init__.py',
    '',
    '-1',
    '0',
    '1',
    '__init__.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py:0 pkg/b.py:2xl pkg/plain/data.txt: pkg/plain/skipm' +
    'e.py: pkg/skipme.py: pkg/sub/__init__.py:l0x pkg/sub/deep/__init__' +
    '.py: pkg/sub/deep/a.py:2lx0 pkg/sub/deep/skipme.py:',
    'pkg/sub/deep/__init__.py',
    '',
    '0',
    '0',
    '0',
    '__init__.pyc=compiled',
    '',
    ''),
    ('pkg/plain/skipme.py:2x1x pkg/plain/zeta.py: pkg/sub/__init__.py:lx' +
    ' pkg/sub/deep/__init__.py:',
    'pkg/sub/deep',
    '',
    '1',
    '0',
    '0',
    'deep/__init__.pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/skipme.py: pkg/sub/deep/a.py:2lx pkg/sub/deep/b.py:0' +
    'x pkg/sub/deep/bad.py: pkg/sub/deep/data.txt:',
    'pkg/sub/deep/a.py',
    '',
    '-1',
    '0',
    '1',
    'a.pyc=cached 2',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: dir/pkg2/zeta.py: pkg/pla' +
    'in/data.txt: pkg/sub/__init__.py:l pkg/sub/a.py:1 pkg/sub/b.py:lx ' +
    'pkg/sub/deep/__init__.py: pkg/sub/deep/a.py:1 pkg/sub/deep/data.tx' +
    't: pkg/sub/deep/zeta.py:120',
    'pkg/sub/deep/a.py',
    '',
    '-1',
    '1',
    '0',
    'a.pyc=cached 1',
    'Adding file a.pyc'#10,
    ''),
    ('dir/data.txt: dir/pkg2/__init__.py: dir/skipme.py: dir/zeta.py: pk' +
    'g/__init__.py: pkg/plain/bad.py:1l2x pkg/plain/zeta.py:012 pkg/sub' +
    '/deep/__init__.py:1 pkg/sub/deep/bad.py: pkg/sub/deep/data.txt: pk' +
    'g/sub/deep/skipme.py:21x0',
    'dir/zeta.py',
    'x/y',
    '0',
    '0',
    '1',
    'x/y/zeta.pyc=compiled',
    '',
    ''),
    ('dir/b.py: dir/data.txt: dir/pkg2/__init__.py:021 dir/pkg2/zeta.py:' +
    'lx2x1x dir/zeta.py: pkg/__init__.py:102x pkg/b.py: pkg/bad.py:1x2x' +
    'l pkg/plain/a.py:1 pkg/plain/skipme.py:1x pkg/sub/__init__.py: pkg' +
    '/sub/b.py: pkg/sub/zeta.py:',
    'dir/pkg2',
    'x/y',
    '5',
    '0',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:lx dir/pkg2/bad.py: dir/pkg2/zeta.py: pkg/__i' +
    'nit__.py: pkg/a.py:2x0x pkg/zeta.py:',
    'dir/pkg2',
    'x/y',
    '0',
    '1',
    '1',
    'x/y/pkg2/__init__.pyc=compiled x/y/pkg2/bad.py=source x/y/pkg2/zet' +
    'a.pyc=compiled',
    'Adding package in dir/pkg2 as x/y/pkg2'#10'Compiling dir/pkg2/__in' +
    'it__.py'#10'Adding x/y/pkg2/__init__.pyc'#10'Compiling dir/pkg2/ba' +
    'd.py'#10'  File "dir/pkg2/bad.py", line 1'#10'    x = ('#10'      ' +
    '  ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding x/y/pkg2' +
    '/bad.py'#10'Compiling dir/pkg2/zeta.py'#10'Adding x/y/pkg2/zeta.py' +
    'c'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py:2 dir/pkg2/bad.py:',
    'dir/pkg2',
    '',
    '0',
    '1',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=compiled pkg2/bad.py=source',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'Compiling dir/pkg2/a.py'#10'A' +
    'dding pkg2/a.pyc'#10'Compiling dir/pkg2/bad.py'#10'  File "dir/pkg' +
    '2/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxError: ''(' +
    ''' was never closed'#10#10'Adding pkg2/bad.py'#10,
    ''),
    ('dir/a.py:0x2 dir/b.py: dir/pkg2/__init__.py: dir/pkg2/b.py:0l2 dir' +
    '/pkg2/bad.py:2l dir/pkg2/data.txt: dir/pkg2/zeta.py:0 pkg/__init__' +
    '.py:1l pkg/bad.py:120 pkg/skipme.py:l21x pkg/sub/deep/__init__.py:' +
    ' pkg/sub/deep/b.py:1xlx pkg/sub/deep/bad.py: pkg/sub/deep/skipme.p' +
    'y:210x pkg/zeta.py:',
    'pkg/sub/deep',
    '',
    '0',
    '1',
    '0',
    'deep/__init__.pyc=compiled deep/b.pyc=compiled deep/bad.py=source ' +
    'deep/skipme.pyc=compiled',
    'Adding package in pkg/sub/deep as deep'#10'Compiling pkg/sub/deep/' +
    '__init__.py'#10'Adding deep/__init__.pyc'#10'Compiling pkg/sub/dee' +
    'p/b.py'#10'Adding deep/b.pyc'#10'Compiling pkg/sub/deep/bad.py'#10 +
    '  File "pkg/sub/deep/bad.py", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10#10'Adding deep/bad.py'#10'C' +
    'ompiling pkg/sub/deep/skipme.py'#10'Adding deep/skipme.pyc'#10,
    ''),
    ('dir/bad.py: dir/data.txt: dir/pkg2/__init__.py:21x0x dir/skipme.py' +
    ': dir/zeta.py:0 pkg/sub/deep/__init__.py:1 pkg/sub/deep/a.py: pkg/' +
    'sub/deep/bad.py:20lx pkg/sub/deep/zeta.py:',
    'pkg/sub/deep/__init__.py',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/__init__.pyc=cached 1',
    'Adding file x/y/__init__.pyc'#10,
    ''),
    ('dir/b.py:l dir/bad.py:1x20x dir/skipme.py: pkg/a.py: pkg/bad.py: p' +
    'kg/data.txt: pkg/plain/a.py:l pkg/plain/b.py: pkg/plain/bad.py:1x2' +
    'l pkg/sub/__init__.py:l2x pkg/sub/skipme.py:l2x1 pkg/zeta.py:',
    'dir',
    'top',
    '-1',
    '0',
    '1',
    'top/b.pyc=cached l top/bad.pyc=cached 2',
    '',
    ''),
    ('dir/a.py:2l1 dir/bad.py:l1 dir/skipme.py:02 pkg/__init__.py: pkg/a' +
    '.py:0 pkg/b.py: pkg/zeta.py:',
    'pkg',
    '',
    '2',
    '1',
    '0',
    'pkg/__init__.pyc=compiled pkg/a.pyc=compiled pkg/b.pyc=compiled pk' +
    'g/zeta.pyc=compiled',
    'Adding package in pkg as pkg'#10'Compiling pkg/__init__.py'#10'Add' +
    'ing pkg/__init__.pyc'#10'Compiling pkg/a.py'#10'Adding pkg/a.pyc'#10 +
    'Compiling pkg/b.py'#10'Adding pkg/b.pyc'#10'Compiling pkg/zeta.py'#10 +
    'Adding pkg/zeta.pyc'#10,
    ''),
    ('dir/a.py: dir/b.py: dir/pkg2/__init__.py:0 pkg/plain/data.txt: pkg' +
    '/skipme.py: pkg/zeta.py:0',
    'dir/pkg2',
    '',
    '1',
    '0',
    '1',
    'pkg2/__init__.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/data.txt: pkg/__init__.py: pkg/bad.' +
    'py:01 pkg/data.txt: pkg/plain/a.py:2x1x0x pkg/plain/b.py: pkg/plai' +
    'n/bad.py: pkg/sub/__init__.py: pkg/sub/b.py: pkg/sub/deep/__init__' +
    '.py: pkg/sub/deep/a.py:1x pkg/sub/deep/b.py:l pkg/sub/deep/skipme.' +
    'py:l pkg/sub/zeta.py:0x2xl',
    'pkg/sub/deep',
    'x/y',
    '1',
    '0',
    '1',
    'x/y/deep/__init__.pyc=compiled x/y/deep/a.pyc=compiled x/y/deep/b.' +
    'pyc=compiled',
    '',
    ''),
    ('dir/a.py: dir/b.py:201 dir/pkg2/__init__.py: dir/pkg2/data.txt: di' +
    'r/zeta.py:2lx pkg/plain/a.py:lx pkg/plain/b.py:0x1x pkg/sub/__init' +
    '__.py: pkg/sub/deep/__init__.py:01l pkg/sub/deep/b.py: pkg/sub/dee' +
    'p/skipme.py:',
    'pkg/sub/deep/b.py',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/b.pyc=compiled',
    'Compiling pkg/sub/deep/b.py'#10'Adding file x/y/b.pyc'#10,
    ''),
    ('dir/b.py:l20x dir/pkg2/__init__.py: pkg/__init__.py:0x12x pkg/a.py' +
    ':2 pkg/skipme.py:',
    'pkg',
    '',
    '-1',
    '1',
    '0',
    'pkg/__init__.pyc=cached 1 pkg/a.pyc=cached 2 pkg/skipme.pyc=compil' +
    'ed',
    'Adding package in pkg as pkg'#10'Adding pkg/__init__.pyc'#10'Addin' +
    'g pkg/a.pyc'#10'Compiling pkg/skipme.py'#10'Adding pkg/skipme.pyc'#10,
    ''),
    ('dir/a.py: dir/zeta.py: pkg/__init__.py:',
    'dir',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/a.pyc=compiled x/y/zeta.pyc=compiled',
    'Adding files from directory dir'#10'Compiling dir/a.py'#10'Adding ' +
    'x/y/a.pyc'#10'Compiling dir/zeta.py'#10'Adding x/y/zeta.pyc'#10,
    ''),
    ('dir/b.py: dir/pkg2/__init__.py:201x dir/pkg2/bad.py:2 pkg/__init__' +
    '.py: pkg/a.py: pkg/b.py: pkg/skipme.py: pkg/sub/__init__.py: pkg/s' +
    'ub/b.py: pkg/sub/data.txt: pkg/sub/deep/__init__.py:0lx pkg/sub/de' +
    'ep/bad.py:1 pkg/sub/deep/skipme.py:210 pkg/sub/zeta.py:',
    'pkg/sub/deep/skipme.py',
    'x/y',
    '-1',
    '0',
    '1',
    '',
    '',
    ''),
    ('dir/a.py: dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py:2l0 di' +
    'r/pkg2/b.py:2x10 dir/pkg2/bad.py:01 pkg/sub/__init__.py:',
    'dir/a.py',
    'top',
    '0',
    '1',
    '1',
    'top/a.pyc=compiled',
    'Compiling dir/a.py'#10'Adding file top/a.pyc'#10,
    ''),
    ('dir/b.py: dir/bad.py:l dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pk' +
    'g2/b.py: dir/pkg2/skipme.py: dir/skipme.py: pkg/sub/deep/__init__.' +
    'py:l',
    'dir/bad.py',
    '',
    '-1',
    '1',
    '1',
    'bad.pyc=cached l',
    'Adding file bad.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:l pkg/sub/deep/__init__.py: pkg/sub/deep/a.py' +
    ': pkg/sub/deep/b.py: pkg/sub/deep/data.txt:',
    'pkg/sub/deep',
    '',
    '-1',
    '1',
    '0',
    'deep/__init__.pyc=compiled deep/a.pyc=compiled deep/b.pyc=compiled',
    'Adding package in pkg/sub/deep as deep'#10'Compiling pkg/sub/deep/' +
    '__init__.py'#10'Adding deep/__init__.pyc'#10'Compiling pkg/sub/dee' +
    'p/a.py'#10'Adding deep/a.pyc'#10'Compiling pkg/sub/deep/b.py'#10'A' +
    'dding deep/b.pyc'#10,
    ''),
    ('dir/b.py: dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py:0lx di' +
    'r/pkg2/skipme.py:1l0x pkg/sub/deep/__init__.py:2x pkg/sub/deep/b.p' +
    'y: pkg/sub/deep/bad.py:21 pkg/sub/deep/zeta.py:lx1',
    'dir/pkg2',
    '',
    '-1',
    '1',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=cached 0',
    'Adding package in dir/pkg2 as pkg2'#10'Compiling dir/pkg2/__init__' +
    '.py'#10'Adding pkg2/__init__.pyc'#10'Adding pkg2/a.pyc'#10'file ''' +
    'dir/pkg2/skipme.py'' skipped by filterfunc'#10,
    ''),
    ('dir/b.py:021 dir/bad.py: dir/data.txt: dir/pkg2/__init__.py:1x dir' +
    '/pkg2/a.py: dir/pkg2/bad.py: dir/pkg2/data.txt: dir/pkg2/skipme.py' +
    ': pkg/__init__.py: pkg/b.py: pkg/zeta.py:',
    'dir/data.txt',
    'top',
    '1',
    '0',
    '0',
    '',
    '',
    'RuntimeError: Files added with writepy() must end with ".py"'),
    ('dir/a.py: dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py:1x2x d' +
    'ir/pkg2/data.txt: dir/skipme.py: pkg/__init__.py:0lx1x pkg/bad.py:' +
    '02',
    'dir/pkg2',
    '',
    '-1',
    '0',
    '1',
    'pkg2/__init__.pyc=compiled pkg2/a.pyc=compiled',
    '',
    ''),
    ('dir/data.txt: pkg/plain/a.py: pkg/plain/zeta.py:l pkg/sub/__init__' +
    '.py:20lx',
    'pkg/plain',
    '',
    '-1',
    '0',
    '0',
    'a.pyc=compiled zeta.pyc=cached l',
    '',
    ''),
    ('dir/pkg2/__init__.py:2x0x1 pkg/plain/a.py:0xl1 pkg/plain/bad.py: p' +
    'kg/plain/zeta.py: pkg/sub/__init__.py:2l',
    'pkg/plain',
    '',
    '-1',
    '0',
    '1',
    'a.pyc=cached l bad.py=source zeta.pyc=compiled',
    '  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/skipme.py:l dir/zeta.py: pkg/sub/deep/__init__.py:2lx1',
    'dir/zeta.py',
    '',
    '0',
    '0',
    '1',
    'zeta.pyc=compiled',
    '',
    ''),
    ('dir/b.py:12 dir/bad.py:1lx dir/pkg2/__init__.py:1l2 dir/pkg2/a.py:' +
    ' dir/pkg2/data.txt: dir/skipme.py: pkg/sub/deep/__init__.py:0l pkg' +
    '/sub/deep/data.txt:',
    'pkg/sub/deep/__init__.py',
    '',
    '-1',
    '1',
    '0',
    '__init__.pyc=cached l',
    'Adding file __init__.pyc'#10,
    ''),
    ('pkg/sub/__init__.py:2x10 pkg/sub/bad.py: pkg/sub/data.txt: pkg/sub' +
    '/deep/__init__.py: pkg/sub/deep/b.py: pkg/sub/deep/skipme.py:',
    'pkg/sub',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/sub/__init__.pyc=cached 0 x/y/sub/bad.py=source x/y/sub/deep/_' +
    '_init__.pyc=compiled x/y/sub/deep/b.pyc=compiled',
    'Adding package in pkg/sub as x/y/sub'#10'Adding x/y/sub/__init__.p' +
    'yc'#10'Compiling pkg/sub/bad.py'#10'  File "pkg/sub/bad.py", line ' +
    '1'#10'    x = ('#10'        ^'#10'SyntaxError: ''('' was never clo' +
    'sed'#10#10'Adding x/y/sub/bad.py'#10'Adding package in pkg/sub/dee' +
    'p as x/y/sub/deep'#10'Compiling pkg/sub/deep/__init__.py'#10'Addin' +
    'g x/y/sub/deep/__init__.pyc'#10'Compiling pkg/sub/deep/b.py'#10'Ad' +
    'ding x/y/sub/deep/b.pyc'#10'file ''pkg/sub/deep/skipme.py'' skippe' +
    'd by filterfunc'#10,
    ''),
    ('dir/data.txt: dir/pkg2/__init__.py:0 dir/pkg2/a.py:1 dir/pkg2/b.py' +
    ':2 dir/pkg2/zeta.py: dir/zeta.py: pkg/sub/__init__.py: pkg/sub/a.p' +
    'y:l1 pkg/sub/b.py: pkg/sub/bad.py: pkg/sub/data.txt:',
    'dir/pkg2',
    'x/y',
    '1',
    '1',
    '0',
    'x/y/pkg2/__init__.pyc=compiled x/y/pkg2/a.pyc=cached 1 x/y/pkg2/b.' +
    'pyc=compiled x/y/pkg2/zeta.pyc=compiled',
    'Adding package in dir/pkg2 as x/y/pkg2'#10'Compiling dir/pkg2/__in' +
    'it__.py'#10'Adding x/y/pkg2/__init__.pyc'#10'Adding x/y/pkg2/a.pyc' +
    #10'Compiling dir/pkg2/b.py'#10'Adding x/y/pkg2/b.pyc'#10'Compiling' +
    ' dir/pkg2/zeta.py'#10'Adding x/y/pkg2/zeta.pyc'#10,
    ''),
    ('pkg/plain/data.txt: pkg/sub/data.txt:',
    'pkg/plain',
    'top',
    '-1',
    '1',
    '0',
    '',
    'Adding files from directory pkg/plain'#10,
    ''),
    ('pkg/__init__.py:2x1xlx pkg/bad.py: pkg/plain/bad.py:2xl pkg/plain/' +
    'zeta.py:2 pkg/sub/__init__.py:l02 pkg/sub/skipme.py: pkg/zeta.py:0' +
    '2',
    'pkg/plain',
    '',
    '0',
    '1',
    '0',
    'bad.py=source zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/bad.' +
    'py'#10'  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'       ' +
    ' ^'#10'SyntaxError: ''('' was never closed'#10#10'Adding bad.py'#10 +
    'Compiling pkg/plain/zeta.py'#10'Adding zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py: dir/pkg2/a.py: dir/pkg2/skipme.py: dir/pkg2/' +
    'zeta.py: pkg/__init__.py:1xl2x pkg/a.py: pkg/bad.py:20',
    'pkg/__init__.py',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/__init__.pyc=cached l',
    'Adding file x/y/__init__.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/b.py: pkg/plain/a.py:0 pkg/plain/data.txt: pk' +
    'g/plain/skipme.py:0x12x pkg/skipme.py: pkg/sub/deep/__init__.py:0x' +
    'l1x pkg/sub/deep/b.py:1xl0x pkg/sub/deep/skipme.py:0xl1x pkg/zeta.' +
    'py:2',
    'pkg/b.py',
    '',
    '0',
    '1',
    '0',
    'b.pyc=compiled',
    'Compiling pkg/b.py'#10'Adding file b.pyc'#10,
    ''),
    ('dir/b.py: dir/bad.py: dir/data.txt: pkg/__init__.py:2 pkg/a.py:l p' +
    'kg/bad.py: pkg/plain/bad.py:2l',
    'dir',
    'x/y',
    '2',
    '0',
    '0',
    'x/y/b.pyc=compiled x/y/bad.py=source',
    '  File "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/a.py: dir/pkg2/__init__.py:21 dir/pkg2/bad.py:1 dir/pkg2/skipm' +
    'e.py: dir/pkg2/zeta.py: dir/skipme.py:2 pkg/__init__.py: pkg/b.py:' +
    ' pkg/plain/bad.py:1x2l pkg/sub/__init__.py: pkg/sub/bad.py: pkg/su' +
    'b/data.txt: pkg/sub/skipme.py: pkg/sub/zeta.py:lx01',
    'pkg/sub',
    '',
    '-1',
    '1',
    '1',
    'sub/__init__.pyc=compiled sub/bad.py=source sub/zeta.pyc=cached 0',
    'Adding package in pkg/sub as sub'#10'Compiling pkg/sub/__init__.py' +
    #10'Adding sub/__init__.pyc'#10'Compiling pkg/sub/bad.py'#10'  File' +
    ' "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'SyntaxEr' +
    'ror: ''('' was never closed'#10#10'Adding sub/bad.py'#10'file ''pk' +
    'g/sub/skipme.py'' skipped by filterfunc'#10'Adding sub/zeta.pyc'#10,
    ''),
    ('dir/pkg2/__init__.py:l dir/pkg2/b.py:lx dir/pkg2/bad.py:0l1 dir/pk' +
    'g2/skipme.py:2x pkg/__init__.py: pkg/a.py:l pkg/plain/a.py:10x2 pk' +
    'g/plain/bad.py:1lx0x pkg/skipme.py: pkg/sub/__init__.py: pkg/sub/a' +
    '.py: pkg/sub/data.txt: pkg/sub/zeta.py:1x2lx pkg/zeta.py:',
    'dir/pkg2/b.py',
    '',
    '-1',
    '0',
    '1',
    'b.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/skipme.py:',
    'dir/pkg2/skipme.py',
    '',
    '5',
    '1',
    '0',
    '',
    '',
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:2x1lx dir/pkg2/b.py: dir/pkg2/zeta.py: pkg/__' +
    'init__.py:12x0 pkg/a.py:l2 pkg/data.txt: pkg/skipme.py: pkg/sub/__' +
    'init__.py:2x pkg/sub/b.py:1l2 pkg/sub/deep/__init__.py:02 pkg/sub/' +
    'deep/a.py: pkg/sub/deep/b.py:l1 pkg/sub/deep/skipme.py:2xlx0',
    'pkg/sub',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/sub/__init__.pyc=compiled x/y/sub/b.pyc=cached l x/y/sub/deep/' +
    '__init__.pyc=cached 0 x/y/sub/deep/a.pyc=compiled x/y/sub/deep/b.p' +
    'yc=cached l',
    '',
    ''),
    ('dir/b.py: dir/data.txt: dir/pkg2/__init__.py: dir/pkg2/a.py:lx dir' +
    '/pkg2/b.py: dir/pkg2/bad.py:1xlx pkg/__init__.py:12lx pkg/bad.py: ' +
    'pkg/sub/__init__.py:0x12x pkg/zeta.py:',
    'pkg/sub',
    '',
    '-1',
    '1',
    '0',
    'sub/__init__.pyc=cached 1',
    'Adding package in pkg/sub as sub'#10'Adding sub/__init__.pyc'#10,
    ''),
    ('pkg/plain/a.py: pkg/plain/b.py: pkg/plain/data.txt: pkg/plain/zeta' +
    '.py:0xlx',
    'pkg/plain',
    '',
    '-1',
    '1',
    '1',
    'a.pyc=compiled b.pyc=compiled zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/a.py' +
    #10'Adding a.pyc'#10'Compiling pkg/plain/b.py'#10'Adding b.pyc'#10'C' +
    'ompiling pkg/plain/zeta.py'#10'Adding zeta.pyc'#10,
    ''),
    ('dir/b.py: dir/pkg2/__init__.py: dir/pkg2/a.py:1 dir/pkg2/data.txt:' +
    ' dir/skipme.py:120 dir/zeta.py: pkg/__init__.py:2 pkg/a.py:lx pkg/' +
    'data.txt: pkg/plain/a.py: pkg/plain/data.txt: pkg/plain/zeta.py: p' +
    'kg/sub/__init__.py:',
    'pkg/plain',
    '',
    '0',
    '1',
    '0',
    'a.pyc=compiled zeta.pyc=compiled',
    'Adding files from directory pkg/plain'#10'Compiling pkg/plain/a.py' +
    #10'Adding a.pyc'#10'Compiling pkg/plain/zeta.py'#10'Adding zeta.py' +
    'c'#10,
    ''),
    ('pkg/__init__.py: pkg/sub/__init__.py:2x0 pkg/sub/bad.py:l01 pkg/su' +
    'b/deep/__init__.py: pkg/sub/deep/data.txt: pkg/sub/deep/zeta.py: p' +
    'kg/sub/skipme.py:0x pkg/sub/zeta.py:',
    'pkg/sub',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/sub/__init__.pyc=cached 0 x/y/sub/bad.pyc=cached l x/y/sub/dee' +
    'p/__init__.pyc=compiled x/y/sub/deep/zeta.pyc=compiled x/y/sub/zet' +
    'a.pyc=compiled',
    '',
    ''),
    ('dir/b.py: pkg/__init__.py: pkg/data.txt: pkg/plain/zeta.py:21 pkg/' +
    'skipme.py: pkg/sub/__init__.py: pkg/sub/deep/__init__.py:1l pkg/su' +
    'b/deep/data.txt: pkg/sub/deep/zeta.py: pkg/sub/zeta.py:',
    'pkg/__init__.py',
    '',
    '1',
    '1',
    '0',
    '__init__.pyc=compiled',
    'Compiling pkg/__init__.py'#10'Adding file __init__.pyc'#10,
    ''),
    ('dir/b.py:2x0 dir/bad.py:2 dir/zeta.py:1 pkg/plain/a.py:02x pkg/pla' +
    'in/bad.py:1xl pkg/sub/__init__.py: pkg/sub/bad.py:',
    'pkg/plain',
    '',
    '2',
    '0',
    '0',
    'a.pyc=compiled bad.py=source',
    '  File "pkg/plain/bad.py", line 1'#10'    x = ('#10'        ^'#10'S' +
    'yntaxError: ''('' was never closed'#10#10,
    ''),
    ('dir/pkg2/__init__.py:2x dir/pkg2/a.py:10 pkg/plain/data.txt: pkg/s' +
    'ub/__init__.py:lx20x pkg/sub/data.txt: pkg/sub/deep/__init__.py:02' +
    ' pkg/sub/deep/b.py:1l pkg/sub/skipme.py:01x',
    'pkg/sub',
    'top',
    '-1',
    '0',
    '0',
    'top/sub/__init__.pyc=cached 2 top/sub/deep/__init__.pyc=cached 0 t' +
    'op/sub/deep/b.pyc=cached l top/sub/skipme.pyc=cached 0',
    '',
    ''),
    ('pkg/__init__.py: pkg/bad.py:lx02 pkg/sub/__init__.py:20x pkg/sub/b' +
    '.py:l pkg/sub/data.txt: pkg/sub/zeta.py: pkg/zeta.py:2',
    'pkg',
    '',
    '-1',
    '1',
    '0',
    'pkg/__init__.pyc=compiled pkg/bad.pyc=cached 0 pkg/sub/__init__.py' +
    'c=cached 2 pkg/sub/b.pyc=cached l pkg/sub/zeta.pyc=compiled pkg/ze' +
    'ta.pyc=cached 2',
    'Adding package in pkg as pkg'#10'Compiling pkg/__init__.py'#10'Add' +
    'ing pkg/__init__.pyc'#10'Adding pkg/bad.pyc'#10'Adding package in ' +
    'pkg/sub as pkg/sub'#10'Adding pkg/sub/__init__.pyc'#10'Adding pkg/' +
    'sub/b.pyc'#10'Compiling pkg/sub/zeta.py'#10'Adding pkg/sub/zeta.py' +
    'c'#10'Adding pkg/zeta.pyc'#10,
    ''),
    ('dir/a.py:01l dir/b.py: dir/bad.py: dir/pkg2/__init__.py:0lx2 dir/p' +
    'kg2/a.py:l20 dir/pkg2/bad.py:1x0l dir/pkg2/skipme.py: pkg/plain/sk' +
    'ipme.py:12 pkg/sub/__init__.py: pkg/sub/data.txt: pkg/sub/deep/__i' +
    'nit__.py:',
    'dir',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/a.pyc=cached l x/y/b.pyc=compiled x/y/bad.py=source',
    '  File "dir/bad.py", line 1'#10'    x = ('#10'        ^'#10'Syntax' +
    'Error: ''('' was never closed'#10#10,
    ''),
    ('dir/bad.py:l1x dir/pkg2/__init__.py: dir/pkg2/zeta.py:0lx2x pkg/su' +
    'b/__init__.py:l2x1 pkg/sub/b.py: pkg/sub/bad.py: pkg/sub/data.txt:',
    'pkg/sub',
    '',
    '-1',
    '0',
    '0',
    'sub/__init__.pyc=cached l sub/b.pyc=compiled sub/bad.py=source',
    '  File "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Sy' +
    'ntaxError: ''('' was never closed'#10#10,
    ''),
    ('pkg/__init__.py:0x1x pkg/a.py: pkg/data.txt: pkg/skipme.py: pkg/su' +
    'b/__init__.py: pkg/sub/b.py:102 pkg/sub/bad.py:2x1l pkg/sub/data.t' +
    'xt: pkg/sub/skipme.py:',
    'pkg',
    'x/y',
    '-1',
    '1',
    '0',
    'x/y/pkg/__init__.pyc=compiled x/y/pkg/a.pyc=compiled x/y/pkg/skipm' +
    'e.pyc=compiled x/y/pkg/sub/__init__.pyc=compiled x/y/pkg/sub/b.pyc' +
    '=cached 0 x/y/pkg/sub/bad.pyc=cached l x/y/pkg/sub/skipme.pyc=comp' +
    'iled',
    'Adding package in pkg as x/y/pkg'#10'Compiling pkg/__init__.py'#10 +
    'Adding x/y/pkg/__init__.pyc'#10'Compiling pkg/a.py'#10'Adding x/y/' +
    'pkg/a.pyc'#10'Compiling pkg/skipme.py'#10'Adding x/y/pkg/skipme.py' +
    'c'#10'Adding package in pkg/sub as x/y/pkg/sub'#10'Compiling pkg/s' +
    'ub/__init__.py'#10'Adding x/y/pkg/sub/__init__.pyc'#10'Adding x/y/' +
    'pkg/sub/b.pyc'#10'Adding x/y/pkg/sub/bad.pyc'#10'Compiling pkg/sub' +
    '/skipme.py'#10'Adding x/y/pkg/sub/skipme.pyc'#10,
    ''),
    ('pkg/__init__.py:21xl pkg/b.py: pkg/bad.py: pkg/skipme.py: pkg/sub/' +
    'deep/__init__.py: pkg/sub/deep/a.py: pkg/sub/deep/skipme.py:1x0xl ' +
    'pkg/sub/deep/zeta.py:1x0xl',
    'pkg/sub/deep',
    'x/y',
    '2',
    '0',
    '0',
    'x/y/deep/__init__.pyc=compiled x/y/deep/a.pyc=compiled x/y/deep/sk' +
    'ipme.pyc=compiled x/y/deep/zeta.pyc=compiled',
    '',
    ''),
    ('pkg/__init__.py:10lx pkg/sub/__init__.py:0x12x',
    'pkg',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/pkg/__init__.pyc=cached 0 x/y/pkg/sub/__init__.pyc=cached 1',
    'Adding package in pkg as x/y/pkg'#10'Adding x/y/pkg/__init__.pyc'#10 +
    'Adding package in pkg/sub as x/y/pkg/sub'#10'Adding x/y/pkg/sub/__' +
    'init__.pyc'#10,
    ''),
    ('dir/b.py: dir/data.txt: dir/pkg2/__init__.py: dir/skipme.py:',
    'dir',
    'top',
    '0',
    '1',
    '0',
    'top/b.pyc=compiled top/skipme.pyc=compiled',
    'Adding files from directory dir'#10'Compiling dir/b.py'#10'Adding ' +
    'top/b.pyc'#10'Compiling dir/skipme.py'#10'Adding top/skipme.pyc'#10,
    ''),
    ('pkg/sub/__init__.py: pkg/sub/a.py: pkg/sub/b.py:0l2 pkg/sub/bad.py' +
    ':',
    'pkg/sub',
    '',
    '0',
    '1',
    '1',
    'sub/__init__.pyc=compiled sub/a.pyc=compiled sub/b.pyc=cached 0 su' +
    'b/bad.py=source',
    'Adding package in pkg/sub as sub'#10'Compiling pkg/sub/__init__.py' +
    #10'Adding sub/__init__.pyc'#10'Compiling pkg/sub/a.py'#10'Adding s' +
    'ub/a.pyc'#10'Adding sub/b.pyc'#10'Compiling pkg/sub/bad.py'#10'  F' +
    'ile "pkg/sub/bad.py", line 1'#10'    x = ('#10'        ^'#10'Synta' +
    'xError: ''('' was never closed'#10#10'Adding sub/bad.py'#10,
    ''),
    ('dir/pkg2/__init__.py:l0x2x pkg/__init__.py:0l pkg/sub/data.txt: pk' +
    'g/sub/deep/__init__.py: pkg/sub/skipme.py:210 pkg/sub/zeta.py:1',
    'pkg/sub/deep/__init__.py',
    '',
    '1',
    '1',
    '0',
    '__init__.pyc=compiled',
    'Compiling pkg/sub/deep/__init__.py'#10'Adding file __init__.pyc'#10,
    ''),
    ('pkg/__init__.py: pkg/skipme.py:20x pkg/sub/deep/__init__.py: pkg/s' +
    'ub/deep/bad.py: pkg/sub/deep/zeta.py:',
    'pkg/sub/deep',
    'x/y',
    '5',
    '1',
    '0',
    '',
    'Adding package in pkg/sub/deep as x/y/deep'#10,
    'ValueError: invalid value for ''optimize'': 5'),
    ('dir/pkg2/__init__.py:0x dir/pkg2/a.py:l2x0 dir/pkg2/bad.py:lx dir/' +
    'pkg2/data.txt: pkg/__init__.py:2x0 pkg/data.txt: pkg/skipme.py: pk' +
    'g/sub/__init__.py:0 pkg/sub/data.txt:',
    'pkg/sub',
    'x/y',
    '-1',
    '0',
    '0',
    'x/y/sub/__init__.pyc=cached 0',
    '',
    ''),
    ('dir/a.py:2 dir/b.py:2x10x dir/pkg2/__init__.py: dir/pkg2/bad.py: d' +
    'ir/zeta.py: pkg/__init__.py:1 pkg/a.py:1l2x pkg/plain/skipme.py:12' +
    'x pkg/plain/zeta.py:lx1 pkg/skipme.py: pkg/sub/deep/__init__.py: p' +
    'kg/sub/deep/zeta.py:l21 pkg/zeta.py:l02x',
    'pkg',
    'x/y',
    '0',
    '0',
    '0',
    'x/y/pkg/__init__.pyc=compiled x/y/pkg/a.pyc=compiled x/y/pkg/skipm' +
    'e.pyc=compiled x/y/pkg/zeta.pyc=cached 0',
    '',
    ''),
    ('dir/pkg2/__init__.py:0x pkg/__init__.py: pkg/b.py:1xlx2x pkg/data.' +
    'txt:',
    'dir/pkg2',
    'x/y',
    '-1',
    '0',
    '1',
    'x/y/pkg2/__init__.pyc=compiled',
    '',
    ''),
    ('dir/pkg2/__init__.py:021 dir/pkg2/bad.py:1x0l dir/pkg2/data.txt: d' +
    'ir/pkg2/skipme.py:0 pkg/plain/b.py: pkg/plain/bad.py: pkg/plain/ze' +
    'ta.py: pkg/sub/__init__.py: pkg/sub/bad.py:20 pkg/sub/deep/__init_' +
    '_.py:2x pkg/sub/deep/a.py:',
    'pkg/sub/deep',
    'x/y',
    '-1',
    '1',
    '1',
    'x/y/deep/__init__.pyc=compiled x/y/deep/a.pyc=compiled',
    'Adding package in pkg/sub/deep as x/y/deep'#10'Compiling pkg/sub/d' +
    'eep/__init__.py'#10'Adding x/y/deep/__init__.pyc'#10'Compiling pkg' +
    '/sub/deep/a.py'#10'Adding x/y/deep/a.pyc'#10,
    ''),
    ('dir/b.py:2 pkg/plain/a.py:0x pkg/plain/b.py: pkg/plain/zeta.py:10 ' +
    'pkg/sub/deep/__init__.py:2 pkg/sub/deep/b.py: pkg/sub/deep/bad.py:' +
    '2x pkg/sub/deep/skipme.py:',
    'pkg/plain',
    '',
    '-1',
    '0',
    '1',
    'a.pyc=compiled b.pyc=compiled zeta.pyc=cached 0',
    '',
    ''),
    ('dir/zeta.py:1x0 pkg/sub/__init__.py: pkg/sub/skipme.py:210',
    'dir',
    '',
    '0',
    '1',
    '0',
    'zeta.pyc=cached 0',
    'Adding files from directory dir'#10'Adding zeta.pyc'#10,
    ''));
