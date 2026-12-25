{ made by src/invokex_goldens.py from invoke }

const
  PROGRAMS: array[0..133] of string = (
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '1',
    '1',
    '1',
    '1');

  LINES: array[0..133] of string = (
    '',
    '--help',
    '-h',
    '--list',
    '-l',
    '--version',
    '-V',
    '--help'#31'distance',
    '-h'#31'distance',
    'distance'#31'--help',
    'report'#31'--help',
    'distance'#31'1,2'#31'3,4'#31'--help',
    '-h=build-all',
    'b'#31'--help',
    'plain'#31'-h',
    'shell'#31'-h',
    '--help'#31'nothing',
    'build-all'#31'x'#31'-h',
    'clean'#31'-h',
    'stop'#31'-h',
    'nothing',
    '--nothing',
    '-x',
    'distance',
    'distance'#31'1,2',
    'distance'#31'1,2'#31'3,4',
    'distance'#31'1,2'#31'3,4'#31'-u'#31'NM',
    'distance'#31'1,2'#31'3,4'#31'-uNM',
    'distance'#31'--p1'#31'1,2'#31'--p2=3,4'#31'-u=MI',
    'distance'#31'1,2'#31'--p1'#31'5,6'#31'3,4',
    'distance'#31'-p'#31'1'#31'-p'#31'2',
    'distance'#31'--p2'#31'1,2'#31'3,4',
    'distance'#31'-1,2'#31'-3,4',
    'distance'#31'--p1=-1,2'#31'--p2=-3,4',
    'distance'#31'1'#31'2'#31'3',
    'distance'#31'1'#31'2'#31'-u',
    'distance'#31'1'#31'2'#31'-u'#31'NM'#31'-u'#31'MI',
    'distance'#31'1'#31'2'#31'clean',
    'clean'#31'clean',
    'clean'#31'clean'#31'--deep',
    'clean'#31'-d'#31'report'#31'clean'#31'-d',
    'clean'#31'--no-deep',
    'build-all'#31'app',
    'b'#31'app',
    'make-it'#31'app',
    'make_it'#31'app',
    'build_all'#31'app',
    'b'#31'app'#31'-o'#31'out'#31'-j'#31'8'#31'-f',
    'b'#31'app'#31'--out-dir'#31'out'#31'--jobs=8'#31'--fast',
    'b'#31'app'#31'--out_dir'#31'out',
    'b'#31'app'#31'-fj8',
    'b'#31'app'#31'-fvv',
    'b'#31'app'#31'-vvv'#31'-v',
    'b'#31'app'#31'--verbose'#31'--verbose',
    'b'#31'app'#31'--no-color',
    'b'#31'app'#31'--color',
    'b'#31'app'#31'-c',
    'b'#31'app'#31'--only'#31'a'#31'--only=b',
    'b'#31'app'#31'-n'#31'a'#31'-n'#31'b',
    'b'#31'app'#31'--only',
    'b'#31'app'#31'--log',
    'b'#31'app'#31'--log'#31'now',
    'b'#31'app'#31'--log=now',
    'b'#31'app'#31'-l'#31'now',
    'b'#31'app'#31'--log'#31'-f',
    'b'#31'app'#31'--log'#31'clean',
    'b'#31'--log'#31'app',
    'b'#31'app'#31'-l',
    'b'#31'app'#31'-j'#31'x',
    'b'#31'app'#31'--jobs'#31'1_0',
    'b'#31'app'#31'--ratio'#31'0.25',
    'b'#31'app'#31'-r'#31'2',
    'b'#31'app'#31'--tag'#31't',
    'b'#31'app'#31'--tag',
    'b'#31'app'#31'-t'#31't',
    'b'#31'app'#31'-t'#31'-f',
    'b'#31'app'#31'--only'#31'-f',
    'b'#31'one'#31'b'#31'one',
    'b'#31'one'#31'b'#31'two',
    'clean'#31'b'#31'app'#31'report',
    'plain'#31'-n'#31'y',
    'plain'#31'--name'#31'y'#31'--loud',
    'plain'#31'--loud=x',
    'plain'#31'y',
    'stop',
    'stop'#31'-m'#31'done',
    'stop'#31'-m'#31'done'#31'--code'#31'3',
    'stop'#31'-c'#31'4',
    'stop'#31'clean',
    'clean'#31'--'#31'a'#31'b',
    'clean'#31'--'#31'--deep'#31'c',
    '--'#31'a',
    '-'#31,
    'hello'#31'-w'#31'Ann',
    'hello'#31'--who',
    'hello'#31'--who=',
    'hello'#31'-w'#31'a=b',
    'hello'#31'--who=a=b',
    '-e'#31'hello',
    '-w'#31'-e'#31'hello',
    '-we'#31'hello',
    'hello'#31'-e',
    'hello'#31'-w',
    '-T'#31'5'#31'hello',
    '-T'#31'hello',
    '--hide'#31'both'#31'hello',
    '--hide',
    '--list'#31'nothing',
    '-l'#31'hello',
    '-hl',
    '-e'#31'-h',
    'shell'#31'true',
    'shell'#31'false',
    '-w'#31'shell'#31'false',
    '--hide'#31'out'#31'shell'#31'false',
    '--hide'#31'both'#31'shell'#31'false',
    '-R'#31'shell'#31'false',
    '-e'#31'shell'#31'true',
    '--dry'#31'shell'#31'true',
    '--hide'#31'both'#31'-e'#31'shell'#31'true',
    'shell'#31'pwd=1',
    'shell'#31'echo hi; echo oops >&2; exit 3',
    '--hide'#31'both'#31'shell'#31'echo hi; echo oops >&2; exit 3',
    '--hide'#31'stderr'#31'shell'#31'echo oops >&2; exit 4',
    '--hide'#31'stdout'#31'shell'#31'seq 1 12; exit 5',
    '--hide'#31'both'#31'shell'#31'echo "it''s"; exit 6',
    '--hide'#31'both'#31'shell'#31'echo hi; echo oops >&2',
    '-w'#31'--hide'#31'both'#31'shell'#31'echo hi; exit 9',
    '-e'#31'shell'#31'echo hi',
    '-R'#31'shell'#31'echo hi'#31'clean',
    '',
    '--list',
    '-h',
    'clean');

  OUTPUTS: array[0..133] of string = (
    'hello(who=''World'') []'#10,
    'Usage: trip [--core-opts] <subcommand> [--subcommand-opts] ...'#10 +
    #10'Core options:'#10#10'  --hide=STRING                   Set defa' +
    'ult value of run()''s ''hide'' kwarg.'#10'  -e, --echo            ' +
    '          Echo executed commands before running.'#10'  -h [STRING]' +
    ', --help[=STRING]    Show core or per-task help and exit.'#10'  -l' +
    ' [STRING], --list[=STRING]    List available tasks, optionally lim' +
    'ited to a'#10'                                  namespace.'#10'  -' +
    'R, --dry                       Echo commands instead of running.'#10 +
    '  -T INT, --command-timeout=INT   Specify a global command executi' +
    'on timeout,'#10'                                  in seconds.'#10' ' +
    ' -V, --version                   Show version and exit.'#10'  -w, ' +
    '--warn-only                 Warn, instead of failing, when shell c' +
    'ommands'#10'                                  fail.'#10#10'Subcomm' +
    'ands:'#10#10'  build-all (b, make-it)   Build everything.'#10'  cl' +
    'ean'#10'  distance                 Compute distance between two po' +
    'ints.'#10'  hello                    Say hello.'#10'  plain'#10'  ' +
    'report'#10'  shell'#10'  stop'#10#10'Default task: hello'#10#10,
    'Usage: trip [--core-opts] <subcommand> [--subcommand-opts] ...'#10 +
    #10'Core options:'#10#10'  --hide=STRING                   Set defa' +
    'ult value of run()''s ''hide'' kwarg.'#10'  -e, --echo            ' +
    '          Echo executed commands before running.'#10'  -h [STRING]' +
    ', --help[=STRING]    Show core or per-task help and exit.'#10'  -l' +
    ' [STRING], --list[=STRING]    List available tasks, optionally lim' +
    'ited to a'#10'                                  namespace.'#10'  -' +
    'R, --dry                       Echo commands instead of running.'#10 +
    '  -T INT, --command-timeout=INT   Specify a global command executi' +
    'on timeout,'#10'                                  in seconds.'#10' ' +
    ' -V, --version                   Show version and exit.'#10'  -w, ' +
    '--warn-only                 Warn, instead of failing, when shell c' +
    'ommands'#10'                                  fail.'#10#10'Subcomm' +
    'ands:'#10#10'  build-all (b, make-it)   Build everything.'#10'  cl' +
    'ean'#10'  distance                 Compute distance between two po' +
    'ints.'#10'  hello                    Say hello.'#10'  plain'#10'  ' +
    'report'#10'  shell'#10'  stop'#10#10'Default task: hello'#10#10,
    'Subcommands:'#10#10'  build-all (b, make-it)   Build everything.'#10 +
    '  clean'#10'  distance                 Compute distance between tw' +
    'o points.'#10'  hello                    Say hello.'#10'  plain'#10 +
    '  report'#10'  shell'#10'  stop'#10#10'Default task: hello'#10#10,
    'Subcommands:'#10#10'  build-all (b, make-it)   Build everything.'#10 +
    '  clean'#10'  distance                 Compute distance between tw' +
    'o points.'#10'  hello                    Say hello.'#10'  plain'#10 +
    '  report'#10'  shell'#10'  stop'#10#10'Default task: hello'#10#10,
    'Trip 1.0'#10,
    'Trip 1.0'#10,
    'Usage: trip [--core-opts] distance [--options] [other tasks here .' +
    '..]'#10#10'Docstring:'#10'  Compute distance between two points.'#10 +
    #10'Options:'#10'  -2 STRING, --p2=STRING   Lat,Lon'#10'  -p STRING' +
    ', --p1=STRING   Lat,Lon'#10'  -u STRING                Unit: KM, M' +
    'I, NM'#10#10,
    'Usage: trip [--core-opts] distance [--options] [other tasks here .' +
    '..]'#10#10'Docstring:'#10'  Compute distance between two points.'#10 +
    #10'Options:'#10'  -2 STRING, --p2=STRING   Lat,Lon'#10'  -p STRING' +
    ', --p1=STRING   Lat,Lon'#10'  -u STRING                Unit: KM, M' +
    'I, NM'#10#10,
    '',
    'Usage: trip [--core-opts] report [other tasks here ...]'#10#10'Doc' +
    'string:'#10'  none'#10#10'Options:'#10'  none'#10#10,
    'Usage: trip [--core-opts] distance [--options] [other tasks here .' +
    '..]'#10#10'Docstring:'#10'  Compute distance between two points.'#10 +
    #10'Options:'#10'  -2 STRING, --p2=STRING   Lat,Lon'#10'  -p STRING' +
    ', --p1=STRING   Lat,Lon'#10'  -u STRING                Unit: KM, M' +
    'I, NM'#10#10,
    'Usage: trip [--core-opts] build-all [--options] [other tasks here ' +
    '...]'#10#10'Docstring:'#10'  Build everything.'#10#10'  The target' +
    ' is a name; see the list of names.'#10#10'Options:'#10'  -a STRING' +
    ', --tag=STRING'#10'  -c, --[no-]color'#10'  -f, --fast            ' +
    '        Leave out the checks, which take a long time'#10'         ' +
    '                       and are seldom needed twice in a day'#10'  ' +
    '-j INT, --jobs=INT'#10'  -l [STRING], --log[=STRING]   '#195#137'c' +
    'rire un journal'#10'  -n, --only'#10'  -o STRING, --out-dir=STRING' +
    '   Where to'#10'  -r, --ratio'#10'  -t STRING, --target=STRING'#10 +
    '  -v INT, --verbose=INT'#10#10,
    'clean(deep=False) []'#10'build_all(target=''--help'', out_dir=''bu' +
    'ild'', jobs=4, fast=False, color=True, only=[], verbose=0, log=Non' +
    'e, ratio=0.5, tag=None) []'#10'report() []'#10,
    'Usage: trip [--core-opts] plain [--options] [other tasks here ...]' +
    #10#10'Docstring:'#10'  none'#10#10'Options:'#10'  --loud'#10'  --n' +
    'ame=STRING'#10#10,
    '',
    '',
    'Usage: trip [--core-opts] build-all [--options] [other tasks here ' +
    '...]'#10#10'Docstring:'#10'  Build everything.'#10#10'  The target' +
    ' is a name; see the list of names.'#10#10'Options:'#10'  -a STRING' +
    ', --tag=STRING'#10'  -c, --[no-]color'#10'  -f, --fast            ' +
    '        Leave out the checks, which take a long time'#10'         ' +
    '                       and are seldom needed twice in a day'#10'  ' +
    '-j INT, --jobs=INT'#10'  -l [STRING], --log[=STRING]   '#195#137'c' +
    'rire un journal'#10'  -n, --only'#10'  -o STRING, --out-dir=STRING' +
    '   Where to'#10'  -r, --ratio'#10'  -t STRING, --target=STRING'#10 +
    '  -v INT, --verbose=INT'#10#10,
    'Usage: trip [--core-opts] clean [--options] [other tasks here ...]' +
    #10#10'Docstring:'#10'  none'#10#10'Options:'#10'  -d, --deep'#10#10,
    'Usage: trip [--core-opts] stop [--options] [other tasks here ...]'#10 +
    #10'Docstring:'#10'  none'#10#10'Options:'#10'  -c INT, --code=INT'#10 +
    '  -m STRING, --message=STRING'#10#10,
    '',
    '',
    '',
    '',
    '',
    'distance(p1=''1,2'', p2=''3,4'', u=''KM'') []'#10,
    'distance(p1=''1,2'', p2=''3,4'', u=''NM'') []'#10,
    'distance(p1=''1,2'', p2=''3,4'', u=''NM'') []'#10,
    'distance(p1=''1,2'', p2=''3,4'', u=''MI'') []'#10,
    '',
    'distance(p1=''1'', p2=''2'', u=''KM'') []'#10,
    'distance(p1=''3,4'', p2=''1,2'', u=''KM'') []'#10,
    '',
    'distance(p1=''-1,2'', p2=''-3,4'', u=''KM'') []'#10,
    '',
    '',
    '',
    'distance(p1=''1'', p2=''2'', u=''KM'') []'#10'clean(deep=False) []' +
    #10,
    'clean(deep=False) []'#10,
    'clean(deep=False) []'#10'clean(deep=True) []'#10,
    'clean(deep=True) []'#10'report() []'#10,
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    '',
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''out''' +
    ', jobs=8, fast=True, color=True, only=[], verbose=0, log=None, rat' +
    'io=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''out''' +
    ', jobs=8, fast=True, color=True, only=[], verbose=0, log=None, rat' +
    'io=0.5, tag=None) []'#10'report() []'#10,
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=-8, fast=True, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=True, color=True, only=[], verbose=2, log=None, r' +
    'atio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=4, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=2, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=False, only=[], verbose=0, log=None,' +
    ' ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[''a'', ''b''], verbose=0' +
    ', log=None, ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[''a'', ''b''], verbose=0' +
    ', log=None, ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=True, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=''now''' +
    ', ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=''now''' +
    ', ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=''now''' +
    ', ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=True, color=True, only=[], verbose=0, log=True, r' +
    'atio=0.5, tag=None) []'#10'report() []'#10,
    '',
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=True, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=10, fast=False, color=True, only=[], verbose=0, log=None,' +
    ' ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.25, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=2.0, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=''t'') []'#10'report() []'#10,
    '',
    '',
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=True, color=True, only=[], verbose=0, log=None, r' +
    'atio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''app'', out_dir=''build' +
    ''', jobs=4, fast=True, color=True, only=[], verbose=0, log=None, r' +
    'atio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''one'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10,
    'clean(deep=False) []'#10'build_all(target=''one'', out_dir=''build' +
    ''', jobs=4, fast=False, color=True, only=[], verbose=0, log=None, ' +
    'ratio=0.5, tag=None) []'#10'report() []'#10'build_all(target=''two' +
    ''', out_dir=''build'', jobs=4, fast=False, color=True, only=[], ve' +
    'rbose=0, log=None, ratio=0.5, tag=None) []'#10,
    'clean(deep=False) []'#10'clean(deep=False) []'#10'build_all(target' +
    '=''app'', out_dir=''build'', jobs=4, fast=False, color=True, only=' +
    '[], verbose=0, log=None, ratio=0.5, tag=None) []'#10'report() []'#10,
    '',
    'plain(name=''y'', loud=True) []'#10,
    '',
    '',
    'stop(message='''', code=0) []'#10,
    'stop(message=''done'', code=0) []'#10,
    'stop(message=''done'', code=3) []'#10,
    'stop(message='''', code=4) []'#10,
    'stop(message='''', code=0) []'#10,
    'clean(deep=False) [a b]'#10,
    'clean(deep=False) [--deep c]'#10,
    'hello(who=''World'') [a]'#10,
    '',
    'hello(who=''Ann'') []'#10,
    '',
    'hello(who='''') []'#10,
    'hello(who=''a=b'') []'#10,
    'hello(who=''a=b'') []'#10,
    'hello(who=''World'') []'#10,
    'hello(who=''World'') []'#10,
    'hello(who=''World'') []'#10,
    'hello(who=''World'') []'#10,
    '',
    'hello(who=''World'') []'#10,
    '',
    'hello(who=''World'') []'#10,
    '',
    '',
    '',
    '',
    'Usage: trip [--core-opts] <subcommand> [--subcommand-opts] ...'#10 +
    #10'Core options:'#10#10'  --hide=STRING                   Set defa' +
    'ult value of run()''s ''hide'' kwarg.'#10'  -e, --echo            ' +
    '          Echo executed commands before running.'#10'  -h [STRING]' +
    ', --help[=STRING]    Show core or per-task help and exit.'#10'  -l' +
    ' [STRING], --list[=STRING]    List available tasks, optionally lim' +
    'ited to a'#10'                                  namespace.'#10'  -' +
    'R, --dry                       Echo commands instead of running.'#10 +
    '  -T INT, --command-timeout=INT   Specify a global command executi' +
    'on timeout,'#10'                                  in seconds.'#10' ' +
    ' -V, --version                   Show version and exit.'#10'  -w, ' +
    '--warn-only                 Warn, instead of failing, when shell c' +
    'ommands'#10'                                  fail.'#10#10'Subcomm' +
    'ands:'#10#10'  build-all (b, make-it)   Build everything.'#10'  cl' +
    'ean'#10'  distance                 Compute distance between two po' +
    'ints.'#10'  hello                    Say hello.'#10'  plain'#10'  ' +
    'report'#10'  shell'#10'  stop'#10#10'Default task: hello'#10#10,
    '0 '''' '''''#10,
    '',
    '1 '''' '''''#10,
    '',
    '',
    #27'[1;37mfalse'#27'[0m'#10'0 '''' '''''#10,
    #27'[1;37mtrue'#27'[0m'#10'0 '''' '''''#10,
    #27'[1;37mtrue'#27'[0m'#10'0 '''' '''''#10,
    #27'[1;37mtrue'#27'[0m'#10'0 '''' '''''#10,
    '0 '''' '''''#10,
    'hi'#10,
    '',
    '',
    '',
    '',
    '0 ''hi\n'' ''oops\n'''#10,
    '9 ''hi\n'' '''''#10,
    #27'[1;37mecho hi'#27'[0m'#10'hi'#10'0 ''hi\n'' '''''#10,
    #27'[1;37mecho hi'#27'[0m'#10'0 '''' '''''#10'clean(deep=False) []'#10,
    'Usage: trip [--core-opts] <subcommand> [--subcommand-opts] ...'#10 +
    #10'Core options:'#10#10'  --hide=STRING                   Set defa' +
    'ult value of run()''s ''hide'' kwarg.'#10'  -e, --echo            ' +
    '          Echo executed commands before running.'#10'  -h [STRING]' +
    ', --help[=STRING]    Show core or per-task help and exit.'#10'  -l' +
    ' [STRING], --list[=STRING]    List available tasks, optionally lim' +
    'ited to a'#10'                                  namespace.'#10'  -' +
    'R, --dry                       Echo commands instead of running.'#10 +
    '  -T INT, --command-timeout=INT   Specify a global command executi' +
    'on timeout,'#10'                                  in seconds.'#10' ' +
    ' -V, --version                   Show version and exit.'#10'  -w, ' +
    '--warn-only                 Warn, instead of failing, when shell c' +
    'ommands'#10'                                  fail.'#10#10'Subcomm' +
    'ands:'#10#10'  clean'#10'  distance   Compute distance between two' +
    ' points.'#10#10,
    'Subcommands:'#10#10'  clean'#10'  distance   Compute distance betw' +
    'een two points.'#10#10,
    'Usage: trip [--core-opts] <subcommand> [--subcommand-opts] ...'#10 +
    #10'Core options:'#10#10'  --hide=STRING                   Set defa' +
    'ult value of run()''s ''hide'' kwarg.'#10'  -e, --echo            ' +
    '          Echo executed commands before running.'#10'  -h [STRING]' +
    ', --help[=STRING]    Show core or per-task help and exit.'#10'  -l' +
    ' [STRING], --list[=STRING]    List available tasks, optionally lim' +
    'ited to a'#10'                                  namespace.'#10'  -' +
    'R, --dry                       Echo commands instead of running.'#10 +
    '  -T INT, --command-timeout=INT   Specify a global command executi' +
    'on timeout,'#10'                                  in seconds.'#10' ' +
    ' -V, --version                   Show version and exit.'#10'  -w, ' +
    '--warn-only                 Warn, instead of failing, when shell c' +
    'ommands'#10'                                  fail.'#10#10'Subcomm' +
    'ands:'#10#10'  clean'#10'  distance   Compute distance between two' +
    ' points.'#10#10,
    'clean(deep=False) []'#10);

  ERRORS: array[0..133] of string = (
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '''distance'' did not receive required positional arguments: ''p2''' +
    #10,
    '',
    '',
    '',
    '',
    '',
    'bash: -c: option requires an argument'#10,
    'No idea what ''nothing'' is!'#10,
    '',
    '',
    '',
    'No idea what ''nothing'' is!'#10,
    'No idea what ''--nothing'' is!'#10,
    'No idea what ''-x'' is!'#10,
    '''distance'' did not receive required positional arguments: ''p1''' +
    ', ''p2'''#10,
    '''distance'' did not receive required positional arguments: ''p2''' +
    #10,
    '',
    '',
    '',
    '',
    'No idea what ''3,4'' is!'#10,
    '',
    '',
    'No idea what ''-3'' is!'#10,
    '',
    'No idea what ''3'' is!'#10,
    'Flag <Argument: u> needed value and was not given one!'#10,
    'No idea what ''MI'' is!'#10,
    '',
    '',
    '',
    '',
    'No idea what ''--no-deep'' is!'#10,
    '',
    '',
    '',
    'No idea what ''make_it'' is!'#10,
    'No idea what ''build_all'' is!'#10,
    '',
    '',
    'No idea what ''--out_dir'' is!'#10,
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '''clean'' is ambiguous when given after an optional-value flag'#10,
    '''app'' is ambiguous when given after an optional-value flag'#10,
    '',
    'invalid literal for int() with base 10: ''x'''#10,
    '',
    '',
    '',
    '',
    'Flag <Argument: tag (a)> needed value and was not given one!'#10,
    'No idea what ''t'' is!'#10,
    '',
    '',
    '',
    '',
    '',
    'No idea what ''-n'' is!'#10,
    '',
    'No idea what ''x'' is!'#10,
    'No idea what ''y'' is!'#10,
    '',
    'done'#10,
    'done'#10,
    '',
    '',
    '',
    '',
    '',
    'No idea what ''-'' is!'#10,
    '',
    'Flag <Argument: who (w)> needed value and was not given one!'#10,
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    'Flag <Argument: who (w)> needed value and was not given one!'#10,
    '',
    'invalid literal for int() with base 10: ''hello'''#10,
    '',
    'Flag <Argument: hide> needed value and was not given one!'#10,
    'Sub-collection ''nothing'' not found!'#10,
    'Sub-collection ''hello'' not found!'#10,
    'No idea what ''l'' is!'#10,
    '',
    '',
    '',
    '',
    'Encountered a bad command exit code!'#10#10'Command: ''false'''#10 +
    #10'Exit code: 1'#10#10'Stdout:'#10#10#10#10'Stderr: already printe' +
    'd'#10#10,
    'Encountered a bad command exit code!'#10#10'Command: ''false'''#10 +
    #10'Exit code: 1'#10#10'Stdout:'#10#10#10#10'Stderr:'#10#10#10#10,
    '',
    '',
    '',
    '',
    '',
    'oops'#10,
    'Encountered a bad command exit code!'#10#10'Command: ''echo hi; ec' +
    'ho oops >&2; exit 3'''#10#10'Exit code: 3'#10#10'Stdout:'#10#10'hi' +
    #10#10'Stderr:'#10#10'oops'#10#10,
    'Encountered a bad command exit code!'#10#10'Command: ''echo oops >' +
    '&2; exit 4'''#10#10'Exit code: 4'#10#10'Stdout: already printed'#10 +
    #10'Stderr:'#10#10'oops'#10#10,
    'Encountered a bad command exit code!'#10#10'Command: ''seq 1 12; e' +
    'xit 5'''#10#10'Exit code: 5'#10#10'Stdout:'#10#10'3'#10'4'#10'5'#10 +
    '6'#10'7'#10'8'#10'9'#10'10'#10'11'#10'12'#10#10'Stderr: already pr' +
    'inted'#10#10,
    'Encountered a bad command exit code!'#10#10'Command: ''echo "it\''' +
    's"; exit 6'''#10#10'Exit code: 6'#10#10'Stdout:'#10#10'it''s'#10#10 +
    'Stderr:'#10#10#10#10,
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '');

  CODES: array[0..133] of string = (
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '0',
    '0',
    '0',
    '0',
    '2',
    '1',
    '0',
    '0',
    '0',
    '1',
    '1',
    '1',
    '1',
    '1',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '0',
    '1',
    '0',
    '1',
    '1',
    '1',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '0',
    '0',
    '1',
    '1',
    '0',
    '0',
    '1',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '1',
    '1',
    '0',
    '1',
    '0',
    '0',
    '0',
    '0',
    '1',
    '1',
    '0',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '1',
    '1',
    '0',
    '1',
    '3',
    '4',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '1',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '1',
    '0',
    '1',
    '0',
    '1',
    '1',
    '1',
    '1',
    '0',
    '0',
    '1',
    '0',
    '1',
    '1',
    '0',
    '0',
    '0',
    '0',
    '0',
    '3',
    '3',
    '4',
    '5',
    '6',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0',
    '0');

