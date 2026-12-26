"""Generate CPython 3.12 goldens for units/fpc/ContextLib/ContextGen.pas and
ContextAsync.pas: @contextmanager and @asynccontextmanager.

Every combination of these parts is run, once as a normal and once as an
asynchronous generator:

    setup     what happens before the yield: ok, raise, or no yield at all
    handler   how the yield is guarded: none, finally, swallow, reraise,
              new (another exception), same (a new exception like the
              caught one), only (swallows ValueError)
    after     what follows: end, raise, yield (again), dirty (a second yield
              with a finally that raises), stubborn (yields once more when
              it is closed)
    body      pass, or the class that the body raises
    use       with, stack (enter_context of an ExitStack, below another exit
              function) or decorator (a function that is called twice)

A line holds the parts, the log and the outcome of both runs. Writes
units/fpc/ContextLib/contextgen_goldens.inc.

Run: python3.12 -I src/contextgen_goldens.py
"""
import asyncio
import itertools
import os
import sys
from contextlib import (AsyncExitStack, ExitStack, asynccontextmanager,
                        contextmanager)

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'ContextLib',
                   'contextgen_goldens.inc')
SETUPS = ('ok', 'raise', 'noyield')
HANDLERS = ('none', 'finally', 'swallow', 'reraise', 'new', 'same', 'only')
AFTERS = ('end', 'raise', 'yield', 'dirty', 'stubborn')
BODIES = ('pass', 'ValueError', 'KeyError', 'RuntimeError')
USES = ('with', 'stack', 'decorator')
log = []


def text(e):
    return type(e).__name__ + '(' + ','.join(map(str, e.args)) + ')'


# The source of both generators; the asynchronous one waits in between.
SOURCE = '''
{a}def gen(setup, handler, after):
    log.append('start')
    {w}
    if setup == 'raise':
        raise LookupError('setup')
    if setup == 'noyield':
        return
    if handler == 'none':
        yield 7
    elif handler == 'finally':
        try:
            yield 7
        finally:
            log.append('finally')
            {w}
    elif handler == 'swallow':
        try:
            yield 7
        except Exception as e:
            {w}
            log.append('caught ' + text(e))
    elif handler == 'reraise':
        try:
            yield 7
        except Exception as e:
            log.append('caught ' + text(e))
            {w}
            raise
    elif handler == 'new':
        try:
            yield 7
        except Exception:
            raise TypeError('new')
    elif handler == 'same':
        try:
            yield 7
        except Exception as e:
            same = type(e)(*e.args)
        else:
            same = None
        if same is not None:
            log.append('again')
            raise same
    else:
        try:
            yield 7
        except ValueError:
            log.append('only')
    log.append('after')
    {w}
    if after == 'raise':
        raise LookupError('after')
    if after == 'yield':
        yield 8
        log.append('never')
    if after == 'dirty':
        try:
            yield 8
        finally:
            {w}
            raise TypeError('cleanup')
    if after == 'stubborn':
        try:
            yield 8
        except BaseException as e:
            log.append('closed by ' + type(e).__name__)
        yield 9


{a}def run(setup, handler, after, body, use):
    def fail():
        if body != 'pass':
            raise {{'ValueError': ValueError, 'KeyError': KeyError,
                   'RuntimeError': RuntimeError}}[body]('body')

    make = lambda: manager(gen)(setup, handler, after)
    if use == 'with':
        {a}with make() as value:
            log.append('body %s' % value)
            {w}
            fail()
    elif use == 'stack':
        {a}with Stack() as stack:
            {push}
            value = {enter}(make())
            log.append('body %s' % value)
            fail()
    else:
        @make()
        {a}def func():
            log.append('call')
            {w}
            fail()
        {await_}func()
        log.append('second')
        {await_}func()
'''


SYNC = {'log': log, 'text': text, 'manager': contextmanager,
        'Stack': ExitStack}
ASYNC = {'log': log, 'text': text, 'manager': asynccontextmanager,
         'Stack': AsyncExitStack, 'asyncio': asyncio}


def below(typ, value, tb):
    log.append('below ' + (text(value) if value else 'None'))


SYNC['below'] = ASYNC['below'] = below
exec(SOURCE.format(a='', w='pass', await_='', push='stack.push(below)',
                   enter='stack.enter_context'), SYNC)
exec(SOURCE.format(a='async ', w='await asyncio.sleep(0)', await_='await ',
                   push='stack.push(below)',
                   enter='await stack.enter_async_context'), ASYNC)


def outcome(func):
    log.clear()
    try:
        func()
        result = 'ok'
    except Exception as e:
        result = text(e)
    return ';'.join(log) + '|' + result


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    lines = []
    for case in itertools.product(SETUPS, HANDLERS, AFTERS, BODIES, USES):
        if case[0] != 'ok' and (case[1], case[2]) != ('none', 'end'):
            continue
        lines.append('|'.join((
            ' '.join(case), outcome(lambda: SYNC['run'](*case)),
            outcome(lambda: asyncio.run(ASYNC['run'](*case))))))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/contextgen_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  Goldens: array[0..%d] of string = (\n' % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases')


if __name__ == '__main__':
    main()
