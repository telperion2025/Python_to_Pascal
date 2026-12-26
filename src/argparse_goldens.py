"""Record what CPython's argparse makes of parsers and command lines.

    python3.12 src/argparse_goldens.py

Writes units/fpc/ArgParse/argparse_goldens.inc. A case is a JSON text, which
says how to build the parsers and what to run, and the results of the runs.
"""

import argparse
import contextlib
import io
import json
import os
import random
import tempfile
import warnings

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'ArgParse', 'argparse_goldens.inc')
S = argparse.SUPPRESS
FORMATTERS = {
    'plain': argparse.HelpFormatter,
    'raw': argparse.RawDescriptionHelpFormatter,
    'rawtext': argparse.RawTextHelpFormatter,
    'defaults': argparse.ArgumentDefaultsHelpFormatter,
    'types': argparse.MetavarTypeHelpFormatter,
}


def hexa(text):
    if text == 'bad':
        raise argparse.ArgumentTypeError('no %s here' % text)
    return int(text, 16)


TYPES = {'int': int, 'float': float, 'bool': bool, 'str': str, 'hexa': hexa}


class Shout(argparse.Action):
    """a registered action"""

    def __call__(self, parser, namespace, values, option_string=None):
        setattr(namespace, self.dest, values.upper() + '!')


REGISTRIES = {'type': {'hexa': hexa}, 'action': {'shout': Shout}}


class Skip(Exception):
    """a case whose message Pascal cannot have"""


def new_parser(o):
    kw = {}
    for name in ('prog', 'description', 'epilog', 'usage', 'prefix_chars',
                 'add_help', 'allow_abbrev', 'conflict_handler',
                 'argument_default', 'fromfile_prefix_chars',
                 'exit_on_error'):
        if name in o:
            kw[name] = o[name]
    cls = FORMATTERS[o.get('fmt', 'plain')]
    width, place, indent = o.get('width', 78), o.get('place', 24), o.get(
        'indent', 2)
    kw['formatter_class'] = lambda prog: cls(prog, indent, place, width)
    return argparse.ArgumentParser(**kw)


def build(ops):
    """the containers, and the text of the mistake with the number of its op"""
    made, subs = [], []
    for n, op in enumerate(ops):
        kind = op[0]
        try:
            if kind == 'parser':
                made.append(new_parser(op[1]))
            elif kind == 'group':
                made.append(made[op[1]].add_argument_group(
                    op[2] or None, op[3] or None))
            elif kind == 'mutex':
                made.append(made[op[1]].add_mutually_exclusive_group(
                    required=op[2]))
            elif kind == 'subs':
                kw = dict(op[2])
                subs.append(made[op[1]].add_subparsers(**kw))
            elif kind == 'sub':
                kw = {'aliases': op[3]}
                if op[4]:
                    kw['help'] = op[4]
                parent = op[5]
                kw['formatter_class'] = (
                    lambda prog: argparse.HelpFormatter(prog, width=78))
                if parent:
                    kw['prefix_chars'] = parent
                made.append(subs[op[1]].add_parser(op[2], **kw))
            elif kind == 'defaults':
                made[op[1]].set_defaults(**op[2])
            elif kind == 'register':
                made[op[1]].register(op[2], op[3], REGISTRIES[op[2]][op[4]])
            elif kind == 'parent':
                # what the constructor does with parents=
                made[op[1]]._add_container_actions(made[op[2]])
                made[op[1]]._defaults.update(made[op[2]]._defaults)
            elif kind == 'arg':
                kw = dict(op[3])
                if 'type' in kw:
                    # @name is the name of a registered type
                    kw['type'] = (kw['type'][1:] if kw['type'][0] == '@'
                                  else TYPES[kw['type']])
                if kw.get('action') == 'boolean':
                    kw['action'] = argparse.BooleanOptionalAction
                if isinstance(kw.get('metavar'), list):
                    kw['metavar'] = tuple(kw['metavar'])
                made[op[1]].add_argument(*op[2], **kw)
        except (argparse.ArgumentError, ValueError) as e:
            text = str(e)
            if 'empty group' in text:
                text = 'empty group'
            return made, 'X:' + text, n
        except TypeError as e:
            raise Skip(str(e))
    return made, None, len(ops)


def run(made, what):
    kind, where = what[0], made[what[1]]
    out, err = io.StringIO(), io.StringIO()
    try:
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            if kind == 'help':
                return where.format_help()
            if kind == 'usage':
                return where.format_usage()
            call = {'args': where.parse_args, 'known': where.parse_known_args,
                    'inter': where.parse_intermixed_args,
                    'knowninter': where.parse_known_intermixed_args}[kind]
            r = call(what[2])
            return repr(r)
    except argparse.ArgumentError as e:
        return 'E:%s|%s|%s%s%s' % (e.argument_name, e.message, e,
                                   out.getvalue(), err.getvalue())
    except SystemExit as e:
        return '%s:%s%s' % (e.code, out.getvalue(), err.getvalue())
    except (ValueError, KeyError) as e:
        text = str(e)
        if 'empty group' in text:
            text = 'empty group'
        return 'X:' + text
    except AssertionError:
        raise Skip('the wrapping of the usage lost a space')
    except (TypeError, AttributeError) as e:
        text = str(e)
        if ('NoneType' in text and '__name__' in text or 'nargs=' in text or
                'format' in text or 'sequence item' in text):
            return 'X:' + text
        raise Skip(text)


def record(ops, runs):
    made, mistake, n = build(ops)
    if mistake:
        return json.dumps([ops[:n + 1], []]), mistake
    results = [run(made, r) for r in runs]
    return json.dumps([ops, runs]), '\0'.join(results)


# ---- by hand ----

LONG = ('This is a long text about what the option does, which has to be '
        'wrapped because it does not fit, with a well-known hyphen.')


def P(**kw):
    return ['parser', dict({'prog': 'PROG'}, **kw)]


def A(names, where=0, **kw):
    return ['arg', where, names.split(), kw]


def lines(kind, *texts, where=0):
    return [[kind, where, t.split()] for t in texts]


H = ['help', 0]
U = ['usage', 0]
HAND = [
    # usage that wraps, in the ways it may
    ([P(), A('-a --aaaaaaaaaa', help=LONG), A('-b --bbbbbbbbbbbbbbbb'),
      A('--cccccccccccccccccccc', required=True), A('-d', action='count'),
      A('first'), A('second', nargs='*', help=LONG)], [H, U]),
    ([P(prog='P' * 70), A('-a'), A('b', nargs='+')], [H, U]),
    ([P(prog='P' * 70), A('-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
      A('b' * 40, nargs='+')], [H, U]),
    ([P(), A('x' * 40), A('y' * 40, nargs='+')], [H, U]),
    ([P(prog='P' * 90)], [H, U]),
    ([P(width=30), A('--foo', help=LONG), A('bar', help=LONG)], [H]),
    ([P(width=5), A('--foo', help='some words'), A('bar')], [H]),
    ([P(place=8), A('--foo-bar', help='text'), A('-x', help='y')], [H]),
    ([P(indent=4), ['group', 0, 'more', 'About more'],
      A('--foo-bar', 1, help='text'), A('-x', help='y')], [H]),
    ([P(description='D %(prog)s ' + LONG, epilog='  E\n\n  f ' + LONG,
        usage='%(prog)s [stuff]')], [H, U]),
    ([P(usage=S), A('-x')], [H, U]),
    ([P(usage='100%% of %(prog)s')], [U]),
    ([P(usage='100% of')], [U]),
    ([P(fmt='raw', description='  One\n    two\n\n\n\nthree\r\nfour',
        epilog='e\n'), A('-x', help='a   b\n c')], [H]),
    ([P(fmt='rawtext', description=' One\n two'),
      A('-x', help='a   b\n  c\n\nd'), A('y', help='  z')], [H]),
    ([P(fmt='defaults'), A('-a', default=5, help='five'),
      A('-b', help='none'), A('-c', default=S, help='gone'),
      A('-d', default=[1, 'x', 2.5], help='has %(default)s and %(default)r'),
      A('-e', action='store_true', help='t'),
      A('--flag', action='boolean', default=True, help='bool'),
      A('p', help='pos', default='q'),
      A('q', nargs='?', default='q', help='opt'), A('-f', default=''),
      A('-g', action='version', version='1', help='v')], [H]),
    ([P(fmt='types'), A('-a', type='int'), A('-b', type='float', nargs=2),
      A('c', type='str', metavar='C'), A('d', type='hexa')], [H]),
    ([P(fmt='types'), A('-a')], [H]),
    ([P(fmt='types', add_help=False), A('-a', type='int')], [H]),
    ([P(), A('-x', type='int', choices=[1, 2], default=1, metavar='N',
             nargs='+', help='%(prog)s %(type)s %(choices)s %(default)s '
             '%(nargs)s %(dest)s %(metavar)s %(required)s %(const)s '
             '%(option_strings)s 100%%')], [H]),
    ([P(), A('-x', help='%(nope)s')], [H, U]),
    ([P(), A('-x', help='50% more')], [H]),
    ([P(), A('-x', help='50%')], [H]),
    ([P(), A('-x', help='%d')], [H]),
    ([P(), A('-x', default=7, help='%(default)05d %(default)-4d| %(dest)8s'
             ' %(default).2f %(default)x')], [H]),
    ([P(), A('-x', default='s', help='%(default)d')], [H]),
    ([P(), A('-x', help='   '), A('-y', help='\u00a0'), A('z', help=S)],
     [H]),
    # metavars
    ([P(), A('-a', nargs=2, metavar=['X', 'Y']),
      A('-b', nargs='*', metavar=['X', 'Y']),
      A('-c', nargs='+', metavar=['X', 'Y']),
      A('-d', nargs='?', metavar='Z'), A('-e', metavar=['Q']),
      A('p', nargs='*', metavar=['M', 'N']), A('r', nargs='...')],
     [H] + lines('args', '-a 1', '-b 1 2 3', '-c', '-a 1 2 3 -x 4', '-e')),
    ([P(), A('p', nargs='+', metavar=['M', 'N']), A('q', nargs=2,
                                                    metavar=['K', 'L'])],
     [H] + lines('args', '', '1 2', '1 2 3', '1 2 3 4 5')),
    ([P(), A('-a', nargs=3, metavar=['X', 'Y'])], []),
    ([P(), A('-a', metavar=['X', 'Y'])], []),
    ([P(), A('-a', nargs='+', metavar=['X'])], []),
    # mistakes in the definitions
    ([P(), A('-a', nargs=0)], []),
    ([P(), A('-a', nargs=0, action='append')], []),
    ([P(), A('-a', const=3)], []),
    ([P(), A('-a', const=3, action='append', nargs='*')], []),
    ([P(), A('-a -b c')], []),
    ([P(), A('a b')], []),
    ([P(), A('--')], []),
    ([P(), A('-- -')], []),
    ([P(), A('-a --bb'), A('--cc -a')], []),
    ([P(), A('-a --bb'), A('--bb -a')], []),
    ([P(conflict_handler='nope')], []),
    ([P(), ['mutex', 0, False], A('a', 1)], []),
    ([P(), ['mutex', 0, False], A('-a', 1, required=True)], []),
    ([P(), ['mutex', 0, False]], [U]),
    ([P(), ['subs', 0, {}], ['subs', 0, {}]], []),
    ([P(), ['subs', 0, {'dest': 'cmd'}], ['sub', 0, 'x', ['y'], '', ''],
      ['sub', 0, 'x', [], '', '']], []),
    ([P(), ['subs', 0, {'metavar': 'M'}], ['sub', 0, 'x', ['y'], '', ''],
      ['sub', 0, 'z', ['y'], '', '']], []),
    # conflicts resolved
    ([P(conflict_handler='resolve'), A('-a --bb', help='one'),
      A('--bb', help='two'), A('-h', help='three')],
     [H] + lines('args', '-a 1 --bb 2 -h 3', '--help')),
    ([P(conflict_handler='resolve'), ['group', 0, 'g', ''],
      A('-a', 1, help='one'), A('-a', help='two')],
     [H] + lines('args', '-a 1')),
    # groups
    ([P(), ['group', 0, 'first', 'About the first'], ['group', 0, 'empty', ''],
      ['group', 0, '', 'No title'], ['group', 0, 'told', 'Only told'],
      A('--foo', 1, help='f'), A('bar', 1, help='b'), A('-z', 3)], [H]),
    ([P(), ['group', 0, 'g', 'd'], ['mutex', 1, True], A('-a', 2, help='a'),
      A('-b', 2, help='b')],
     [H] + lines('args', '', '-a 1', '-a 1 -b 2', '-b')),
    # exclusive groups
    ([P(), ['mutex', 0, False], A('--foo', 1, action='store_true'),
      A('--bar', 1), A('baz', 1, nargs='?'), A('-x')],
     [H] + lines('args', '', '--foo', '--foo --bar 1', 'z --foo', 'z',
                 '--foo z', '--bar 2 z')),
    ([P(), ['mutex', 0, True], A('--foo', 1), A('--bar', 1, help=S),
      A('pos', 1, nargs='*')], [H] + lines('args', '', 'a b', '--foo 1 b')),
    ([P(), ['mutex', 0, True], A('--foo', 1, help=S), A('--bar', 1, help=S)],
     [H] + lines('args', '', '--bar 1')),
    ([P(), ['mutex', 0, True], A('--foo', 1), A('--bar', 1, help=S)], [H]),
    ([P(), ['mutex', 0, False], A('-a', 1), A('-x'), A('-b', 1)],
     [H] + lines('args', '-a 1 -b 2')),
    ([P(), ['mutex', 0, False], ['mutex', 0, True], A('-a', 1),
      A('-b', 1), A('-c', 2), A('-d', 2)], [H, U]),
    ([P(), ['mutex', 0, False], ['mutex', 1, False], A('-a', 2),
      A('-b', 2), A('-c', 1)], [H, U]),
    ([P(), ['mutex', 0, False], A('--foo', 1, action='boolean'),
      A('--bar', 1, action='boolean', help='b')],
     [H] + lines('args', '--foo', '--no-foo', '--foo --no-foo --bar')),
    # boolean options
    ([P(), A('-f --foo --feature', action='boolean'),
      A('--bar', action='boolean', required=True, default=False)],
     [H] + lines('args', '--bar', '--no-bar -f', '--no-feature --bar',
                 '--no-f --bar', '--no-fo --bar', '--foo=1 --bar',
                 '--no-foo=x', '')),
    ([P(), A('--no-foo'), A('--foo', action='boolean')], []),
    # the actions
    ([P(), A('-v --verbose', action='count'), A('-q', action='count',
                                                default=3),
      A('-c', action='store_const', const=[1, None]),
      A('-n', action='store_const'), A('-t', action='store_true'),
      A('-F', action='store_false'), A('-a', action='append'),
      A('-A', action='append', nargs='+', type='int', default=[0]),
      A('-k', action='append_const', const='k', dest='a'),
      A('-e', action='extend', nargs='+'), A('-E', action='extend'),
      A('-V', action='version', version='%(prog)s 1.0  beta')],
     [H] + lines('args', '', '-vvqq -c -n -t -F', '-a1 -k -a 2 -kk',
                 '-A 1 2 -A 3', '-e 1 2 -e 3 -E h\u00e9y', '-V', '-vtx',
                 '-vt=x', '-v=3', '-tV', '-vva5', '-vva=5', '-A x', '-E',
                 '--ver', '--verbose=2', '-t-v', '-n1')),
    # abbreviation and the like
    ([P(), A('--foobar'), A('--foobaz', action='store_true'), A('--quux'),
      A('-xyz'), A('-xa'), A('-1', action='store_true')],
     lines('args', '--foob 1', '--foobar=1 --foobaz', '--q 2', '--q=2',
           '--foobaz=', '-xy 3', '-x 3', '-xyz=4', '-xyz', '-1', '-12',
           '-3', '--', '-- x', '- 1', '--quux', '--quux -1', '--quux -2')),
    ([P(allow_abbrev=False), A('--foobar'), A('-f --foo'), A('-g',
                                                             action='count')],
     lines('args', '--foob 1', '--foobar 1', '-gf 2', '-gf2 -gg', '-ggfoo',
           '--fo=1')),
    ([P(), A('-f'), A('-foo'), A('-fob')],
     lines('args', '-f 1', '-foo 1', '-fo 1', '-fob=1', '-fx', '-f=x')),
    # negative numbers
    ([P(), A('-x', type='float'), A('foo', nargs='*', type='float')],
     lines('args', '-x -1', '-x -1.5 -2 -.5', '-1 -2', '-x -1e5', '-1.')),
    ([P(), A('-1', dest='one'), A('foo', nargs='?')],
     lines('args', '-1 X', '-2', '-1 -2')),
    # positional arguments among options
    ([P(), A('a'), A('b', nargs='?'), A('c', nargs='*'), A('-o')],
     [H] + lines('args', '', '1', '1 2', '1 2 3 4', '-o 1 2', '1 -o 2 3',
                 '1 2 -o 3 4', '1 2 3 -o 4 5') +
     lines('inter', '1 -o 2 3 4 5', '1 2 -o 3 4 5', '-o', '1 --x 2 3') +
     lines('knowninter', '1 -o 2 3 4 5', '1 2 --y -o 3 4 -z 5', '') +
     lines('known', '1 -q 2 -o 3 4 5', '1 2 --y=3 4')),
    ([P(), A('a', nargs='...'), A('-x')],
     [H] + lines('args', '1 -x 2 -- 3', '-x 1 -- 2 -y', '-- 1 -- 2') +
     lines('inter', '1')),
    ([P(), A('a', nargs='?', type='int', default='7'), A('b', nargs='*',
                                                         default='x')],
     lines('args', '', '3', '3 4 5', 'x', '--', '-- --', '-- 1 -- 2')),
    ([P(), A('a', nargs=2, type='int'), A('b', nargs='+')],
     lines('args', '1 2 3 4', '1 2', '1 x 3', '1', '')),
    ([P(), A('a', nargs=S), A('b', nargs='A...')],
     [H] + lines('args', 'x -y z', 'x')),
    ([P(), A('-a', nargs='...'), A('-b', nargs='A...'), A('c', nargs='?')],
     [H] + lines('args', '-a 1 -b 2', '-b 1 -a', '-b', '1 -a')),
    ([P(), A('-a', nargs='?', const='5', type='int', default='6'),
      A('-b', nargs='?', const='x', type='int'),
      A('-c', nargs='?', const='z', choices=['x', 'y'])],
     lines('args', '', '-a', '-a 1', '-b', '-c', '-c x', '-c q', '-a=',
           '-c=', '-a -b 1')),
    # choices and types
    ([P(), A('-i', type='int', choices=[1, 2, 10]),
      A('-f', type='float', choices=[0.5, 1.0]), A('-s', choices=['a', "b'"]),
      A('-h2', type='hexa'), A('-z', type='bool'),
      A('n', nargs='*', type='int', choices=[3, 4])],
     [H] + lines('args', '-i 2 -f 1 -s a', '-i 010', '-i 3', '-i x', '-f .5',
                 '-f 2', "-s b'", '-s c', '-h2 ff', '-h2 bad', '-h2 zz',
                 '-z=', '-z False', '3 4 3', '3 5', '')),
    ([P(), A('n', nargs='*', choices=['a', 'b'], default='c')],
     lines('args', '', 'a')),
    ([P(), A('n', nargs='*', choices=['a', 'b'], default='a')],
     lines('args', '', 'a')),
    ([P(), A('--i', type='int'), A('--f', type='float')],
     lines('args', '--i 1_000 --f 1_0.5', '--i _1', '--f nan', '--f -inf',
           '--f=1e400', '--i=+5', '--i 1.0', '--f 1__0', '--i=-0')),
    # defaults
    ([P(argument_default=S), A('-a'), A('-b', default=None), A('c',
                                                               nargs='?')],
     [H] + lines('args', '', '-a 1')),
    ([P(argument_default='dflt'), A('-a'), A('-b', type='int', default='3'),
      A('-t', action='store_true'), A('-V', action='version', version='v')],
     lines('args', '', '-a 1', '-t', '-V')),
    ([P(argument_default='x'), A('-b', type='int')], lines('args', '')),
    ([P(), ['defaults', 0, {'a': 1, 'extra': [1, {'k': None}]}], A('-a'),
      A('-b', type='int'), ['defaults', 0, {'b': '12', 'extra': 'e'}],
      A('--from', dest='extra')], lines('args', '', '-a 2 -b 3')),
    ([P(), A('--foo-bar', dest='x-y'), A('-z', dest='1z')],
     [H] + lines('args', '', '--foo-bar 1')),
    # prefix characters
    ([P(prefix_chars='-+'), A('-f ++foo'), A('+f'), A('++bar',
                                                      action='store_true')],
     [H] + lines('args', '++foo 1 +f 2 ++ba', '-f 1 +f2', '--foo 1',
                 '+-foo', '+ x', '-5')),
    ([P(prefix_chars='/'), A('/x'), A('//long')],
     [H] + lines('args', '/x 1 //lo 2', '-5', '/h')),
    ([P(prefix_chars='\u00a7-'), A('\u00a7\u00a7l\u00e4nge', help='h'),
      A('-\u00e9', action='count')],
     [H] + lines('args', '\u00a7\u00a7l\u00e4 4', '-\u00e9\u00e9',
                 '-\u00e9x')),
    # sub-parsers
    ([P(), A('--top'), A('x', nargs='?'),
      ['subs', 0, {'dest': 'cmd', 'help': 'the commands'}],
      ['sub', 0, 'add', ['a', 'plus'], 'adds ' + LONG, ''],
      ['sub', 0, 'rm', [], '', ''], A('n', 1, type='int', nargs='+'),
      A('--top', 1, default='T'), A('-f', 2, action='store_true')],
     [H, ['help', 1], ['help', 2]] +
     lines('args', '1 add 2 3', 'add 2', 'a 1', '--top 1 z rm -f', 'rm x',
           'z rm x -f y', 'z add', 'z add q', 'z nope', '', 'z', 'z rm -h',
           'rm -- x', '-- z rm -f') +
     lines('known', 'z --bad rm -f --worse', 'z rm 1 2') +
     lines('inter', 'z rm')),
    ([P(), ['subs', 0, {'title': 'T', 'description': 'About them',
                        'metavar': 'CMD', 'required': True}],
      ['sub', 0, 'one', [], 'first', '']], [H] + lines('args', '', 'one')),
    ([P(), ['subs', 0, {'description': 'About', 'prog': 'other prog',
                        'required': True}],
      ['sub', 0, 'one', [], 'first', ''], ['sub', 0, 'two', [], S, '']],
     [H, ['help', 1]] + lines('args', '', 'one', 'one -x', 'three')),
    ([P(usage='%(prog)s <cmd>'), ['subs', 0, {}],
      ['sub', 0, 'one', [], '', '']], [H, ['usage', 1]]),
    ([P(), ['subs', 0, {'required': True}]], lines('args', '') + [H]),
    # parents
    ([P(add_help=False), A('-p', help='from the parent'), A('pos'),
      ['group', 0, 'g', 'of the parent'], A('--gg', 1, help='in it'),
      ['mutex', 1, True], A('-m', 2), A('-n', 2), ['defaults', 0, {'d': 4}],
      P(description='child'), ['group', 3, 'g', 'mine'], ['parent', 3, 0],
      A('-c', 3)],
     [['help', 3]] + lines('args', '1 -p 2 -m 3', '1', '-m 1 -n 2 3',
                           where=3)),
    ([P(), P(), ['parent', 1, 0]], []),
    ([P(add_help=False), P(), ['group', 1, 'g', ''], ['group', 1, 'g', ''],
      ['parent', 1, 0]], []),
    # argument files (their names are filled in by the test)
    ([P(fromfile_prefix_chars='@+'), A('-a'), A('x', nargs='*')],
     lines('args', '@FILE1', '-a @FILE1', '1 +FILE2 2', '@FILE3', '@NONE/x',
           '@FILE4 z')),
    # odd arguments
    ([P(), A('-a'), A('b', nargs='*')],
     [['args', 0, ['', 'x y', '-a', 'p q']], ['args', 0, ['-a b']],
      ['args', 0, ['-ab c']], ['args', 0, ['-x y']], ['args', 0, ['--a b']],
      ['args', 0, ['-a', '']], ['args', 0, ["it's", 'a"b\'', '\n\t\\']],
      ['args', 0, ['--=x']], ['args', 0, ['-=x']], ['args', 0, ['--', '--']],
      ['args', 0, ['-a', '--']], ['args', 0, ['-\n1']], ['args', 0, ['=']]]),
]
HAND += [
    # exit_on_error
    ([P(exit_on_error=False), A('-a', type='int'), A('b', nargs='?',
                                                     choices=['x', 'y']),
      ['mutex', 0, True], A('--foo', 1), A('--bar', 1),
      A('-V', action='version', version='v')],
     lines('args', '--foo 1', '', '-a x', '-a', '--foo 1 --bar 2',
           '--foo 1 z', '--foo 1 x q -r', '--foo 1 --zz', '-h', '-V',
           '--f 1', '--foo 1 -a=') +
     lines('known', '--foo 1 --zz', '-a q') +
     lines('inter', '--foo 1 x q', '-a q', '--foo 1 z') +
     lines('knowninter', '--foo 1 x q', '-a')),
    ([P(exit_on_error=False), A('--food'), A('--foot'), A('n')],
     lines('args', '--foo 1 2', '', '1 2')),
    ([P(exit_on_error=False, fromfile_prefix_chars='@'), A('n')],
     lines('args', '@FILE1', '@FILE4')),
    # the sub-parsers of such a parser exit
    ([P(exit_on_error=False), ['subs', 0, {'dest': 'cmd'}],
      ['sub', 0, 'one', [], '', ''], A('n', 1, type='int')],
     lines('args', 'one 1', 'one x', 'one', 'two', 'one 1 2', 'one 1 -x')),
    # registered types and actions
    ([P(), ['register', 0, 'type', 'hx', 'hexa'],
      ['register', 0, 'action', 'loud', 'shout'],
      A('-a', type='@hx', help='type %(type)s'), A('-b', action='loud'),
      A('-c', action='store_true'), ['group', 0, 'g', ''],
      A('-d', 1, type='@hx', nargs='+', choices=[1, 255], default='1'),
      ['register', 1, 'type', 'more', 'hexa'], A('-e', type='@more'),
      A('-f', action='loud', dest='b')],
     [H] + lines('args', '-a ff', '-a zz', '-a bad', '-b hey', '-d ff 01',
                 '-d 2', '-e 10 -c', '-e x', '-f y -b z', '-b')),
    ([P(), A('-a', type='@nope')], []),
    ([P(), ['register', 0, 'type', 'hx', 'hexa'], A('-a', type='@Hx')], []),
    ([P(), A('-a', action='nope')], []),
    ([P(), ['register', 0, 'action', 'store', 'shout'],
      A('-a', action='store'), A('-b')], lines('args', '-a x -b y')),
    ([P(add_help=False), ['register', 0, 'type', 'hx', 'hexa'],
      A('-a', type='@hx'), P(), ['parent', 1, 0]],
     lines('args', '-a ff') + lines('args', '', '-a ff', where=1)),
    ([P(add_help=False), ['register', 0, 'type', 'hx', 'hexa'],
      A('-a', type='@hx'), P(exit_on_error=False), ['parent', 1, 0],
      ['register', 1, 'type', 'hx', 'hexa']],
     lines('args', '-a ff', '-a x', where=1)),
]
FILES = {'FILE1': 'one\ntwo words\n\n-a\r\nthree', 'FILE2': '@FILE1\nx\x0by',
         'FILE3': '--nope\n', 'FILE4': ''}


# ---- by chance ----

def random_case(rng):
    options = {}
    for name, values in (
            ('description', ['Something.', LONG, 'x\n\ny']),
            ('epilog', ['The end of %(prog)s.', LONG]),
            ('fmt', ['raw', 'rawtext', 'defaults', 'defaults']),
            ('width', [30, 40, 50, 60, 100, 200]), ('place', [10, 30, 50]),
            ('allow_abbrev', [False]), ('conflict_handler', ['resolve']),
            ('add_help', [False]), ('prefix_chars', ['-+'])):
        if rng.random() < 0.2:
            options[name] = rng.choice(values)
    ops = [P(prog=rng.choice(['PROG', 'p', 'a-longer-name.py',
                              'x' * 40]), **options)]
    where, kinds = [0], ['parser']
    for _ in range(rng.choice([0, 0, 0, 1, 1, 2])):
        c = rng.choice([w for w, k in zip(where, kinds) if k == 'parser'])
        if rng.random() < 0.4:
            ops.append(['group', c, rng.choice(['more', 'others', '']),
                        rng.choice(['', 'Told ' + LONG])])
            kinds.append('group')
        else:
            ops.append(['mutex', c, rng.random() < 0.4])
            kinds.append('mutex')
        where.append(len(where))
    names, subs = [], False
    used = set()
    for n in range(rng.randint(1, 6)):
        c = rng.choice(where)
        kw = {}
        if rng.random() < 0.6 or kinds[c] == 'mutex':
            flags = rng.sample(['-a', '-b', '-c', '-x', '--foo', '--foo-bar',
                                '--food', '--bar', '--verbose', '-1', '-xyz',
                                '--long-option-name'], rng.choice([1, 1, 2]))
            if ('conflict_handler' not in options and used & set(flags)):
                continue
            used |= set(flags)
            names += flags
            action = rng.choice([None] * 8 + [
                'store_true', 'store_false', 'count', 'append', 'extend',
                'append_const', 'store_const', 'boolean'])
            if action:
                kw['action'] = action
            if action in ('append_const', 'store_const'):
                kw['const'] = rng.choice([1, 'c', None, 2.5])
            if rng.random() < 0.15 and kinds[c] != 'mutex':
                kw['required'] = True
        else:
            action = None
            flags = [rng.choice(['pos', 'file', 'the-name', 'n%d' % n])]
        if action in (None, 'append', 'extend'):
            kw['nargs'] = rng.choice(
                [None, None, None, '?', '*', '+', 1, 2, 3, '...', S])
            if kw['nargs'] is None:
                del kw['nargs']
            if kinds[c] == 'mutex' and not flags[0].startswith('-'):
                kw['nargs'] = rng.choice('?*')
            kw['type'] = rng.choice(['int', 'int', 'float', 'str', 'hexa',
                                     'str', 'str'])
            if rng.random() < 0.2 and kw['type'] in ('int', 'str'):
                kw['choices'] = ([1, 2, 3] if kw['type'] == 'int' else
                                 ['x', 'y', '1'])
            if rng.random() < 0.2:
                kw['metavar'] = rng.choice(['META', 'm v'])
            if rng.random() < 0.3:
                kw['default'] = (rng.choice(['1', 5, 2.5, None, S, 'x'])
                                 if action is None else
                                 rng.choice([[], [1, 'a'], None]))
            if kw.get('nargs') == '?' and flags[0][0] == '-':
                kw['const'] = rng.choice(['1', 7, None])
        if rng.random() < 0.6:
            kw['help'] = rng.choice(['some help', LONG, S, 'of %(prog)s',
                                     'was %(default)s'])
        if rng.random() < 0.1 and flags[0][0] == '-':
            kw['dest'] = rng.choice(['pos', 'foo', 'dest'])
        ops.append(['arg', c, flags, kw])
    if rng.random() < 0.2:
        ops.append(['subs', 0, rng.choice([{}, {'dest': 'cmd'}, {
            'dest': 'cmd', 'required': True}, {'help': 'commands'}])])
        ops.append(['sub', 0, 'run', rng.choice([[], ['r']]),
                    rng.choice(['', 'runs']), options.get('prefix_chars',
                                                          '')])
        ops.append(['arg', len(where), ['--fast'], {'action': 'store_true'}])
        ops.append(['arg', len(where), ['what'], {'nargs': '*'}])
        subs = True
    words = ['1', '2', '3', 'x', 'y', '-1', '--', '-5', '2.5', '--bogus',
             '--fo', '-z', 'a b'] + (['run', 'r', '--fast'] if subs else [])
    runs = [H, U]
    for _ in range(rng.randint(4, 8)):
        argv = []
        for _ in range(rng.randint(0, 7)):
            pick = rng.random()
            if names and pick < 0.45:
                name = rng.choice(names)
                argv.append(rng.choice([name, name, name, name + '=1',
                                        name + '=', name[:4], name + '3',
                                        '-ab', '-xb1']))
            else:
                argv.append(rng.choice(words))
        runs.append([rng.choice(['args', 'args', 'known', 'inter',
                                 'knowninter']), 0, argv])
    return ops, runs


# ---- writing ----

def pascal(s):
    """a Pascal expression for the UTF-8 bytes of s"""
    data, parts, i = s.encode('utf-8'), [], 0
    while i < len(data):
        text = ''
        while i < len(data) and len(text) < 60:
            c = data[i]
            if 32 <= c < 127:
                j = i
                while (j < len(data) and 32 <= data[j] < 127 and
                       j - i < 60 - len(text)):
                    j += 1
                text += "'%s'" % data[i:j].decode().replace("'", "''")
                i = j
            else:
                text += '#%d' % c
                i += 1
        parts.append(text)
    return ' +\n      '.join(parts) or "''"


def main():
    warnings.simplefilter('ignore')
    rng = random.Random(20261225)
    cases = []
    with tempfile.TemporaryDirectory() as folder:
        os.chdir(folder)
        for name, text in FILES.items():
            with open(name, 'w', newline='') as f:
                f.write(text)
        for ops, runs in HAND:
            cases.append(record(ops, runs))
        skipped = 0
        while len(cases) < len(HAND) + 300:
            try:
                cases.append(record(*random_case(rng)))
            except Skip:
                skipped += 1
        os.chdir('/')
    print(len(cases), 'cases,', skipped, 'skipped')
    with open(OUT, 'w', newline='\n') as f:
        f.write('{ Generated by src/argparse_goldens.py from CPython 3.12.13 '
                'argparse.\n  Do not edit. }\n\nconst\n')
        f.write('  ARGPARSE_GOLDENS: array[0..%d, 0..1] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    (%s,\n     %s)' % (pascal(a), pascal(b))
                           for a, b in cases))
        f.write(');\n')


if __name__ == '__main__':
    main()
