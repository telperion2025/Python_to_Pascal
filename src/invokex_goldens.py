"""What programs of the package invoke print, for test_InvokeX.pas.

Writes units/extras/InvokeX/invokex_goldens.inc: for command lines the
output, the errors and the exit code of two programs of tasks. Their core
options are those that InvokeX has, too.

Usage: python3.12 src/invokex_goldens.py   (needs invoke)
"""

import contextlib
import io
import os
import sys
from pathlib import Path

from invoke import Collection, Exit, Program, task

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' /
       'InvokeX' / 'invokex_goldens.inc')

# options that InvokeX does not have
OTHERS = ('--complete', '--config', '--debug', '--list-depth',
          '--list-format', '--print-completion-script',
          '--prompt-for-sudo-password', '--pty', '--write-pyc')


class Tasks(Program):
    def print_columns(self, tuples):
        super().print_columns([
            row for row in tuples
            if row[0].split(', ')[-1].split('=')[0] not in OTHERS])


HELP = {}


def show(name, context, /, **values):
    text = ', '.join(f'{k}={v!r}' for k, v in values.items())
    print(f'{name}({text}) [{context.remainder}]')


@task
def clean(c, deep=False):
    show('clean', c, deep=deep)


@task
def report(c):
    show('report', c)


@task(help={'p1': 'Lat,Lon', 'p2': 'Lat,Lon', 'u': 'Unit: KM, MI, NM'})
def distance(c, p1, p2, u='KM'):
    """Compute distance between two points."""
    show('distance', c, p1=p1, p2=p2, u=u)


@task(pre=[clean], post=[report], aliases=['b', 'make_it'],
      iterable=['only'], incrementable=['verbose'], optional=['log'],
      help={'fast': 'Leave out the checks, which take a long time and are '
                    'seldom needed twice in a day',
            'log': 'Écrire un journal', 'out_dir': 'Where to'})
def build_all(c, target, out_dir='build', jobs=4, fast=False, color=True,
              only=None, verbose=0, log=None, ratio=0.5, tag=None):
    """
    Build everything.

    The target is a name; see the list of names.
    """
    show('build_all', c, target=target, out_dir=out_dir, jobs=jobs,
         fast=fast, color=color, only=only, verbose=verbose, log=log,
         ratio=ratio, tag=tag)


@task(auto_shortflags=False)
def plain(c, name='x', loud=False):
    show('plain', c, name=name, loud=loud)


@task
def stop(c, message='', code=0):
    show('stop', c, message=message, code=code)
    raise Exit(message or None, code=code or None)


@task
def shell(c, command):
    result = c.run(command)
    print(f'{result.exited} {result.stdout!r} {result.stderr!r}')


@task(default=True)
def hello(c, who='World'):
    """Say hello."""
    show('hello', c, who=who)


CASES = [
    '', '--help', '-h', '--list', '-l', '--version', '-V',
    '--help distance', '-h distance', 'distance --help', 'report --help',
    'distance 1,2 3,4 --help', '-h=build-all', 'b --help', 'plain -h',
    'shell -h', '--help nothing', 'build-all x -h', 'clean -h', 'stop -h',
    'nothing', '--nothing', '-x', 'distance', 'distance 1,2',
    'distance 1,2 3,4', 'distance 1,2 3,4 -u NM', 'distance 1,2 3,4 -uNM',
    'distance --p1 1,2 --p2=3,4 -u=MI', 'distance 1,2 --p1 5,6 3,4',
    'distance -p 1 -p 2', 'distance --p2 1,2 3,4',
    'distance -1,2 -3,4', 'distance --p1=-1,2 --p2=-3,4',
    'distance 1 2 3', 'distance 1 2 -u', 'distance 1 2 -u NM -u MI',
    'distance 1 2 clean', 'clean clean', 'clean clean --deep',
    'clean -d report clean -d', 'clean --no-deep',
    'build-all app', 'b app', 'make-it app', 'make_it app', 'build_all app',
    'b app -o out -j 8 -f', 'b app --out-dir out --jobs=8 --fast',
    'b app --out_dir out', 'b app -fj8', 'b app -fvv', 'b app -vvv -v',
    'b app --verbose --verbose', 'b app --no-color', 'b app --color',
    'b app -c', 'b app --only a --only=b', 'b app -n a -n b', 'b app --only',
    'b app --log', 'b app --log now', 'b app --log=now', 'b app -l now',
    'b app --log -f', 'b app --log clean', 'b --log app', 'b app -l',
    'b app -j x', 'b app --jobs 1_0', 'b app --ratio 0.25', 'b app -r 2',
    'b app --tag t', 'b app --tag', 'b app -t t', 'b app -t -f',
    'b app --only -f', 'b one b one', 'b one b two', 'clean b app report',
    'plain -n y', 'plain --name y --loud', 'plain --loud=x', 'plain y',
    'stop', 'stop -m done', 'stop -m done --code 3', 'stop -c 4',
    'stop clean', 'clean -- a b', 'clean -- --deep c', '-- a', '- ',
    'hello -w Ann', 'hello --who', 'hello --who=', 'hello -w a=b',
    'hello --who=a=b', '-e hello', '-w -e hello', '-we hello',
    'hello -e', 'hello -w', '-T 5 hello', '-T hello', '--hide both hello',
    '--hide', '--list nothing', '-l hello', '-hl', '-e -h',
    'shell true', 'shell false', '-w shell false', '--hide out shell false',
    '--hide both shell false', '-R shell false', '-e shell true',
    '--dry shell true', '--hide both -e shell true', 'shell pwd=1',
]

COMMANDS = [
    ['shell', 'echo hi; echo oops >&2; exit 3'],
    ['--hide', 'both', 'shell', 'echo hi; echo oops >&2; exit 3'],
    ['--hide', 'stderr', 'shell', 'echo oops >&2; exit 4'],
    ['--hide', 'stdout', 'shell', 'seq 1 12; exit 5'],
    ['--hide', 'both', 'shell', "echo \"it's\"; exit 6"],
    ['--hide', 'both', 'shell', 'echo hi; echo oops >&2'],
    ['-w', '--hide', 'both', 'shell', 'echo hi; exit 9'],
    ['-e', 'shell', 'echo hi'],
    ['-R', 'shell', 'echo hi', 'clean'],
]


def attempt(program, args):
    out, err = io.StringIO(), io.StringIO()
    code = 0
    # invoke takes the texts out when it makes the help
    for name, body in program.namespace.tasks.items():
        body.help = dict(HELP.setdefault((id(program), name), body.help))
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            program.run(['trip', *args])
        except SystemExit as exc:
            code = exc.code or 0
        except ValueError as exc:
            # not caught by invoke
            print(exc, file=sys.stderr)
            code = 1
    return out.getvalue(), err.getvalue(), code


def main():
    sys.stdin = open(os.devnull, encoding='utf-8')
    every = Collection(clean, report, distance, build_all, plain, stop,
                       shell, hello)
    small = Collection(clean, distance)
    rows = [(0, args.split(' ') if args else []) for args in CASES]
    rows += [(0, args) for args in COMMANDS]
    rows += [(1, args) for args in ([], ['--list'], ['-h'], ['clean'])]
    programs = [Tasks(namespace=every, name='Trip', version='1.0'),
                Tasks(namespace=small)]
    texts = []
    for which, args in rows:
        out, err, code = attempt(programs[which], args)
        texts.append((str(which), '\x1f'.join(args), out, err, str(code)))
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write('{ made by src/invokex_goldens.py from invoke }\n\nconst\n')
        for i, name in enumerate(('PROGRAMS', 'LINES', 'OUTPUTS', 'ERRORS',
                                  'CODES')):
            f.write(f'  {name}: array[0..{len(texts) - 1}] of string = (\n')
            f.write(',\n'.join('    ' + pas(row[i]) for row in texts))
            f.write(');\n\n')


if __name__ == '__main__':
    main()
