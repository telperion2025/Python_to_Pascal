"""Generates units/fpc/Asyncio/asyncwin_goldens.inc from CPython for Windows.

    LIB=<cpython>/Lib python.exe src/asyncwin_goldens.py <certdir> [-v]

The programs are of the same kind as in src/asyncnet_goldens.py, whose
classes run them, over the proactor event loop. It also runs in Wine. A child
process is a small program with a verb, CHILD below; units/fpc/Asyncio/
asyncwin_program.inc has the same verbs.

-j K/N records only every N-th program from K on, into a file of its own;
with -m FILE... the parts are put together."""

import json
import logging
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import netscript                                             # noqa: E402

RANDOM_STREAMS = 60

# Wine has other texts for the errors than Windows
TEXTS = (
    ("'Connection refused'",
     "'The remote computer refused the network connection'"),
    ("'Broken pipe'", "'The pipe has been ended'"),
    ("'File not found'", "'The system cannot find the file specified'"),
    ("'Directory name invalid'", "'The directory name is invalid'"),
    # a datagram to a port where nobody is: Wine has another error, too
    ("error ConnectionRefusedError(22, 'The remote computer refused the "
     "network connection', None, 1225, None)",
     "error OSError(22, 'No service is operating at the destination network "
     "endpoint on the remote system', None, 1234, None)"))

CHILD = r'''
import os, sys, time
verb, args = sys.argv[1], sys.argv[2:]
i, o, e = sys.stdin, sys.stdout, sys.stderr
def out(f, s):
    f.buffer.write(s)
    f.buffer.flush()
if verb == 'cat':
    while True:
        d = os.read(0, 65536)
        if not d:
            break
        os.write(1, d)
elif verb == 'echo':
    out(o, ' '.join(args).encode() + b'\n')
elif verb == 'both':
    out(o, i.buffer.read())
    out(e, b'err\n')
    sys.exit(3)
elif verb == 'outerr':
    out(o, b'out\n')
    out(e, b'err\n')
elif verb == 'env':
    out(o, (os.getcwd() + '\n' + os.environ['A'] + os.environ['B'] +
            '\n').encode())
elif verb == 'exit':
    sys.exit(int(args[0]))
elif verb == 'sleep':
    time.sleep(float(args[0]))
elif verb == 'read':
    out(o, i.buffer.readline())
    out(e, b'err\n')
    sys.exit(5)
'''


def extra_programs(P):
    yield P('processes', [
        ['exec', 'p', ['%child', 'both'], {}], ['pcode', 'p'],
        ['comm', 'p', 'some input'], ['pcode', 'p'], ['pwait', 'p'],
        ['repr', 'p'], ['sleep', 200], ['pterm', 'p'],
        ['exec', 'p', ['%child', 'echo', 'a b', 'c"d', '\\', ''], {
            'stdin': 'none', 'stderr': 'null'}],
        ['comm', 'p', None], ['exec', 'p', ['nosuchprogram'], {}],
        ['exec', 'p', ['%child', 'echo'], {'cwd': 'C:\\nosuchdir'}],
        ['exec', 'p', ['%child', 'outerr'], {'stderr': 'stdout'}],
        ['comm', 'p', None], ['exec', 'p', ['%child', 'exit', '7'], {
            'stdin': 'null', 'stdout': 'null', 'stderr': 'null'}],
        ['pwait', 'p'], ['pcode', 'p']])
    yield P('environment', [
        ['exec', 'p', ['%child', 'env'], {'cwd': 'C:\\', 'env': {
            'A': '1', 'B': 'zwei'}}], ['comm', 'p', None]])
    yield P('shell', [
        ['exec', 'p', 'echo out& echo err>&2& exit 7', {}],
        ['comm', 'p', None], ['pcode', 'p'],
        # its return code is 1 or 9009, as the cmd.exe wants it
        ['exec', 'p', 'nosuchprogram', {'stderr': 'null'}],
        ['comm', 'p', None]])
    yield P('process with a lot', [
        ['exec', 'p', ['%child', 'cat'], {}],
        ['comm', 'p', ['*', '0123456789', 100000]],
        ['exec', 'p', ['%child', 'exit', '0'], {}],
        ['comm', 'p', ['*', '0123456789', 100000]], ['pcode', 'p']])
    yield P('process, step by step', [
        ['exec', 'p', ['%child', 'cat'], {'stderr': 'none', 'limit': 10}],
        ['w', 'p.w', 'one\ntwo\n'], ['drain', 'p.w'], ['rl', 'p.r'],
        ['rl', 'p.r'], ['w', 'p.w', '0123456789abcdef\n'], ['rl', 'p.r'],
        ['close', 'p.w'], ['waitclosed', 'p.w'], ['rn', 'p.r', -1],
        ['pwait', 'p']])
    yield P('signals to a process', [
        ['exec', 'p', ['%child', 'sleep', '30'], {}], ['pterm', 'p'],
        ['pwait', 'p'], ['pcode', 'p'],
        ['exec', 'p', ['%child', 'sleep', '30'], {}], ['pkill', 'p'],
        ['pwait', 'p'], ['exec', 'p', ['%child', 'sleep', '30'], {}],
        ['psignal', 'p', 15], ['pwait', 'p'],
        ['sleep', 200], ['psignal', 'p', 15]])
    yield P('waiting for a process is cancelled', [
        ['exec', 'p', ['%child', 'sleep', '30'], {}], ['spawn', 'x', 'x'],
        ['yield', 2], ['cancel', 'x'], ['join', 'x'], ['pkill', 'p'],
        ['pwait', 'p']], x=[['comm', 'p', None]])
    yield P('process protocol', [
        ['pexec', 'p', ['%child', 'read'], {}],
        ['pinfo', 'p'], ['pipew', 'p', 'line\n'], ['wait', 'p.lost'],
        ['pinfo', 'p'], ['tsignal', 'p', 15]])
    yield P('process protocol, closed pipe', [
        ['pexec', 'q', ['%child', 'cat'], {'stderr': 'null'}],
        ['pinfo', 'q'], ['pipew', 'q', 'all of it'], ['pipeclose', 'q', 0],
        ['wait', 'q.lost'], ['pinfo', 'q']])
    yield P('process protocol, closed', [
        ['pexec', 'k', ['%child', 'sleep', '30'], {}], ['close', 'k.t'],
        ['close', 'k.t'], ['wait', 'k.lost'], ['pinfo', 'k'],
        ['pexec', 'n', ['nosuchprogram'], {}]])
    yield P('processes not closed', [
        ['exec', 'p', ['%child', 'sleep', '2'], {
            'stdin': 'none', 'stdout': 'none', 'stderr': 'null'}],
        ['yield', 3]])
    yield P('pipe server', [
        ['pserve', 's', {'echo': 1}], ['popen', 'c', 's', {}],
        ['trepr', 'c.t'], ['w', 'c.t', 'hello'], ['wait', 'c.data'],
        ['clear', 'c.data'], ['caneof', 'c.t'], ['reading', 'c.t'],
        ['pausereading', 'c.t'], ['reading', 'c.t'], ['w', 'c.t', ' again'],
        ['resumereading', 'c.t'], ['wait', 'c.data'],
        ['popen', 'd', 's', {}], ['w', 'd.t', 'second'],
        ['wait', 'd.data'], ['close', 'd.t'], ['wait', 'd.lost'],
        ['wait', 's#2.lost'], ['close', 'c.t'], ['wait', 'c.lost'],
        ['wait', 's#1.lost'], ['trepr', 'c.t'], ['w', 'c.t', 'late'],
        ['psclose', 's'], ['popen', 'e', 's', {}]])
    yield P('pipe server with a lot', [
        ['pserve', 's', {}], ['popen', 'c', 's', {}], ['getlimits', 'c.t'],
        ['w', 'c.t', ['*', 'abcdefgh', 100000]], ['close', 'c.t'],
        ['wait', 's#1.lost'], ['wait', 'c.lost'], ['psclose', 's']])
    yield P('pipe server closes', [
        ['pserve', 's', {'eof': True}], ['popen', 'c', 's', {}],
        ['yield', 3], ['abort', 's#1.t'], ['wait', 'c.lost'],
        ['psclose', 's'], ['psclose', 's'],
        ['popen', 'e', 'nobody', {}]])
    yield P('not for this loop', [
        ['sockpair', 'a', 'b'], ['addreader', 'a'], ['removereader', 'a'],
        ['listen', 's', {'unix': 1}]])


def main():
    import asyncnet_goldens as g
    asyncio = g.asyncio
    from importlib import import_module
    utils = import_module(asyncio.__name__ + '.windows_utils')

    class Program(g.Program):
        def clean(self, text):
            text = super().clean(text)
            text = text.replace(repr(sys.executable), "'EXE'")
            text = text.replace(repr(CHILD), "'CHILD'")
            text = re.sub(r' at 0x[0-9a-fA-F]+', ' at 0x', text)
            text = re.sub(r'PipeHandle handle=\d+',
                          'PipeHandle handle=N', text)
            text = text.replace('asyncwin-%d' % os.getpid(), 'asyncwin-N')
            for wine, windows in TEXTS:
                text = text.replace(wine, windows)
            # OpenSSL decides how long its messages are
            text = re.sub(r'finished result=\d+', 'finished result=N', text)
            # an unknown command, as the cmd.exe wants it
            text = text.replace('return code 9009', 'return code 1')
            return re.sub(r' created at [^ >]+:\d+(?=>)', '', text)

        def debug_line(self, text):
            # how far a child is when it is written is a matter of luck
            text = re.sub(r'^(INFO .*<_WindowsSubprocessTransport) .*>',
                          r'\1>', self.clean(text))
            return re.sub(r'read=<[^>]*>', 'read=F', text)

        def args(self, args):
            if isinstance(args, list) and args[0] == '%child':
                return [sys.executable, '-c', CHILD, *args[1:]]
            return args

        async def do_exec(self, scope, name, args, opts):
            return await super().do_exec(scope, name, self.args(args),
                                         self.whole(opts))

        async def do_pexec(self, scope, name, args, opts):
            await super().do_pexec(scope, name, self.args(args),
                                   self.whole(opts))

        def whole(self, opts):
            # Python does not start without some variables of the system
            if 'env' in opts:
                opts = {**opts, 'env': {**os.environ, **opts['env']}}
            return opts

        async def do_pipes(self, scope, reader, writer, ropts, wopts):
            r, w = utils.pipe(duplex=True, overlapped=(True, True))
            r, w = utils.PipeHandle(r), utils.PipeHandle(w)
            if reader:
                t, p = await self.loop.connect_read_pipe(
                    self.factory(reader, ropts, False), r)
                self.vars[reader + '.t'] = t
            else:
                self.owned.append(r)
                self.vars[writer + '.end'] = r
            if writer:
                t, p = await self.loop.connect_write_pipe(
                    self.factory(writer, wopts, False), w)
                self.vars[writer + '.t'] = t
            else:
                self.owned.append(w)
                self.vars[reader + '.end'] = w

        def address(self, name):
            return r'\\.\pipe\asyncwin-%d-%s' % (os.getpid(), name)

        async def do_pserve(self, scope, name, opts):
            self.vars[name], = await self.loop.start_serving_pipe(
                self.factory(name, opts), self.address(name))

        async def do_popen(self, scope, name, server, opts):
            t, p = await self.loop.create_pipe_connection(
                self.factory(name, opts, False), self.address(server))
            self.vars[name + '.t'] = t

        async def do_psclose(self, scope, name):
            self.vars[name].close()

    g.Program = Program
    logging.getLogger('asyncio').addHandler(g.Handler())
    logging.getLogger('asyncio').propagate = False
    sources = []
    for title, source in [*g.PROGRAMS, *extra_programs(g.P)]:
        text = json.dumps(source)
        mine = 'exec"' in text and '%child' not in text and \
            'exit 7' not in text
        if mine or '"unix"' in text and 'not for' not in title or \
                'cat; echo' in text or 'not closed' in title and \
                '"sleep", "5"' in text or title.startswith('files are') or \
                title == 'handshake with no TLS':
            # the last one: the server closes before or after the accept
            continue
        if title.startswith('raise in') and ['eof', 'c.t'] in source['main']:
            # the end of the stream comes when the error is over, or it
            # would hang on the speed of the system which one is first
            at = source['main'].index(['eof', 'c.t'])
            source['main'].insert(at, ['sleep', 50])
        sources.append((title.strip(), source, 4))
        if title == 'not closed':
            # with debug the garbage collector gives the order of the end
            continue
        if not g.LONG.search(title):
            sources.append((title.strip() + ', debug',
                            {**source, 'debug': 1}, 4))
    count = seed = 0
    while count < RANDOM_STREAMS:
        seed += 1
        source = g.Maker(seed).streams()
        if '"unix"' in json.dumps(source):
            # asyncio has no start_unix_server on Windows
            continue
        sources.append(('streams %d' % seed, source, 2))
        count += 1
    part, parts = 0, 1
    if '-j' in sys.argv:
        part, parts = map(int, sys.argv[sys.argv.index('-j') + 1].split('/'))
    steps = []
    for number, (title, source, times) in enumerate(sources):
        if number % parts != part:
            continue
        if '-t' in sys.argv and sys.argv[-1] not in title:
            continue
        source = json.loads(json.dumps(source))
        logs = {g.run(source) for _ in range(times)}
        if len(logs) != 1 or None in logs:
            print('not the same each time:', title)
            if '-v' in sys.argv:
                for log in logs:
                    print(log)
            continue
        log = logs.pop()
        text = json.dumps({'title': title, **source}, separators=(',', ':'))
        steps.append((number, text, log))
        if '-v' in sys.argv:
            print('=', text, '\n' + log)
    if '-t' in sys.argv:
        return
    if parts > 1:
        with open('asyncwin-%d.json' % part, 'w') as f:
            json.dump(steps, f)
    else:
        write(steps)


def write(steps):
    path = os.path.join(netscript.UNITS, 'Asyncio', 'asyncwin_goldens.inc')
    quote = netscript.quote
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/asyncwin_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  WIN_STEPS: array[0..%d] of TKitStep = (\n' %
                (len(steps) - 1))
        f.write(',\n'.join('  (C: %s;\n    R: %s)' % (quote(c), quote(r))
                           for _, c, r in steps) + ');\n')
    print(len(steps), 'steps')


if __name__ == '__main__':
    if '-m' in sys.argv:
        parts = []
        for name in sys.argv[sys.argv.index('-m') + 1:]:
            with open(name) as f:
                parts += json.load(f)
        write(sorted(parts))
    else:
        main()
