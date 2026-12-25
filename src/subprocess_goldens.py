"""Goldens of units/fpc/Subprocess from CPython 3.12.

    LIB=.../lib/python3.12 python3.12 src/subprocess_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. The child program is src/subprocess_child.py here and
test_Subprocess --child in Pascal; in the arguments of a command @child
stands for it, @tmp for a scratch directory, @sysroot and @path for
%SystemRoot% and %PATH% (which the Windows child needs in its environment:
it finds the OpenSSL DLLs of ServerKit on the path) and @fd for the fd that openfd
opened. In the answers the child is '<child>' and the directory <tmp>.

The first argument of run, call, check_call, check_output, popen, tofile
and fdout is the options, separated by ';':

    stdin=, stdout=, stderr=  pipe, devnull, stdout or none
    capture text text0 un un0 check shell closefds0 newsession restore0
    encoding=E errors=E timeout=F cwd=D executable=X bufsize=N
    env=K=V,K=V   passfds=N,N   pgroup=N   umask=OCTAL   group=N  user=N
    extragroups=N,N   (or names)   creationflags=N   preexec=ok|fail
    input=TEXT    the last option: it takes the rest

    input=@big    is 500000 bytes

The other arguments are those of the child; a single one that starts with
$ is a str command instead."""

import contextlib
import os
import shutil
import sys
import tempfile

import netscript

subprocess = netscript.module('subprocess')

CHILD = os.path.join(netscript.HERE, 'subprocess_child.py')
EXE = sys.executable
TMP = tempfile.mkdtemp()


def expand(s, fd):
    s = s.replace('@tmp', TMP).replace('@fd', str(fd))
    s = s.replace('@sysroot', os.environ.get('SystemRoot', ''))
    s = s.replace('@path', os.environ.get('PATH', '').replace(',', ';'))
    return s


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.p = None
        self.fd = -1

    def norm(self, r):
        r = r.replace(repr(EXE) + ', ' + repr(CHILD), "'<child>'")
        r = r.replace(EXE + ' ' + CHILD, '<child>')
        r = r.replace(repr(CHILD), "'<script>'")
        r = r.replace(repr(EXE), "'<exe>'")
        return r.replace(TMP, '<tmp>')

    def error(self, e):
        s = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, (subprocess.CalledProcessError,
                          subprocess.TimeoutExpired)):
            s += ' output=%r stderr=%r' % (e.output, e.stderr)
        return s

    def run(self, line):
        return self.norm(super().run(line))

    def args(self, a):
        if len(a) == 1 and a[0].startswith('$'):
            return expand(a[0][1:], self.fd).replace(
                '@child', EXE + ' ' + CHILD)
        res = []
        for x in a:
            if x == '@child':
                res += [EXE, CHILD]
            elif x == '@exe':
                res.append(EXE)
            elif x == '@script':
                res.append(CHILD)
            else:
                res.append(expand(x, self.fd))
        return res

    def opts(self, text):
        kw = {}
        textmode = False
        rest = text
        items = []
        while rest:
            if rest.startswith('input='):
                items.append(rest)
                break
            item, _, rest = rest.partition(';')
            items.append(item)
        std = {'pipe': subprocess.PIPE, 'devnull': subprocess.DEVNULL,
               'stdout': subprocess.STDOUT, 'none': None}
        for item in items:
            k, _, v = item.partition('=')
            v = expand(v, self.fd)
            if k in ('stdin', 'stdout', 'stderr'):
                kw[k] = std[v]
            elif k == 'capture':
                kw['capture_output'] = True
            elif k in ('text', 'un'):
                kw['text' if k == 'text' else 'universal_newlines'] = True
                textmode = True
            elif k in ('text0', 'un0'):
                kw['text' if k == 'text0' else 'universal_newlines'] = False
            elif k in ('encoding', 'errors'):
                kw[k] = v
                textmode = True
            elif k == 'check':
                kw['check'] = True
            elif k == 'shell':
                kw['shell'] = True
            elif k == 'closefds0':
                kw['close_fds'] = False
            elif k == 'newsession':
                kw['start_new_session'] = True
            elif k == 'restore0':
                kw['restore_signals'] = False
            elif k == 'timeout':
                kw['timeout'] = float(v)
            elif k in ('cwd', 'executable'):
                kw[k] = EXE if v == '@exe' else v
            elif k == 'bufsize':
                kw['bufsize'] = int(v)
            elif k == 'env':
                kw['env'] = dict(x.split('=', 1) for x in v.split(',')
                                 if x)
            elif k == 'passfds':
                kw['pass_fds'] = [int(x) for x in v.split(',')]
            elif k == 'extragroups':
                kw['extra_groups'] = [int(x) if x.lstrip('-').isdigit() else x
                                      for x in v.split(',') if x]
            elif k in ('group', 'user') and not v.lstrip('-').isdigit():
                kw[k] = v
            elif k in ('pgroup', 'group', 'user', 'creationflags'):
                kw[{'pgroup': 'process_group'}.get(k, k)] = int(v)
            elif k == 'umask':
                kw['umask'] = int(v, 8)
            elif k == 'preexec':
                kw['preexec_fn'] = (lambda: None) if v == 'ok' else \
                    (lambda: 1 / 0)
            elif k == 'input':
                kw['input'] = v
            elif k:
                raise AssertionError('bad option ' + k)
        if kw.get('input') == '@big':
            kw['input'] = 'abcdefghij' * 50000
        if 'input' in kw and not textmode:
            kw['input'] = kw['input'].encode('utf-8', 'surrogateescape')
        return kw

    def do_run(self, opts, *a):
        return subprocess.run(self.args(a), **self.opts(opts))

    def do_runlen(self, opts, *a):
        r = subprocess.run(self.args(a), **self.opts(opts))
        return '%d %s %s' % (r.returncode, len(r.stdout), r.stdout[-12:])

    def do_call(self, opts, *a):
        return subprocess.call(self.args(a), **self.opts(opts))

    def do_check_call(self, opts, *a):
        return subprocess.check_call(self.args(a), **self.opts(opts))

    def do_check_output(self, opts, *a):
        return subprocess.check_output(self.args(a), **self.opts(opts))

    def do_tofile(self, opts, *a):
        path = os.path.join(TMP, 'out.bin')
        with open(path, 'wb') as f:
            subprocess.run(self.args(a), stdout=f, **self.opts(opts))
        with open(path, 'rb') as f:
            return f.read()

    def do_fdout(self, opts, *a):
        path = os.path.join(TMP, 'out.bin')
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o644)
        try:
            subprocess.run(self.args(a), stdout=fd, **self.opts(opts))
        finally:
            os.close(fd)
        with open(path, 'rb') as f:
            return f.read()

    def do_infile(self, text, *a):
        path = os.path.join(TMP, 'in.bin')
        with open(path, 'wb') as f:
            f.write(text.encode('utf-8', 'surrogateescape'))
        with open(path, 'rb') as f:
            return subprocess.run(self.args(a), stdin=f,
                                  stdout=subprocess.PIPE).stdout

    def do_openfd(self):
        # a number that is free in both programs; dup2() makes it
        # inheritable
        fd = os.open(os.devnull, os.O_RDONLY)
        self.fd = os.dup2(fd, 50)
        os.close(fd)
        return ''

    def do_closefd(self):
        os.close(self.fd)
        self.fd = -1
        return ''

    def do_mkfile(self, name, text):
        with open(os.path.join(TMP, name), 'wb') as f:
            f.write(text.encode('utf-8', 'surrogateescape'))
        return ''

    def do_mkdir(self, name):
        os.mkdir(os.path.join(TMP, name))
        return ''

    def do_popen(self, opts, *a):
        self.p = subprocess.Popen(self.args(a), **self.opts(opts))
        return ''

    def do_repr(self):
        return repr(self.p)

    def do_args(self):
        return self.p.args

    def do_pid(self):
        return self.p.pid > 0

    def do_communicate(self, opts=''):
        kw = self.opts(opts)
        if self.p.text_mode and isinstance(kw.get('input'), bytes):
            kw['input'] = kw['input'].decode('utf-8', 'surrogateescape')
        return self.p.communicate(**kw)

    def do_poll(self):
        return self.p.poll()

    def do_wait(self, timeout=None):
        if timeout is None:
            return self.p.wait()
        return self.p.wait(float(timeout))

    def do_returncode(self):
        return self.p.returncode

    def do_streams(self):
        return '%s %s %s' % tuple(
            'None' if s is None else type(s).__name__
            for s in (self.p.stdin, self.p.stdout, self.p.stderr))

    def do_write(self, text):
        if self.p.text_mode:
            self.p.stdin.write(text)
        else:
            self.p.stdin.write(text.encode('utf-8', 'surrogateescape'))
        self.p.stdin.flush()
        return ''

    def do_closein(self):
        self.p.stdin.close()
        return ''

    def do_read(self):
        return self.p.stdout.read()

    def do_readline(self):
        return self.p.stdout.readline()

    def do_readerr(self):
        return self.p.stderr.read()

    def do_kill(self):
        self.p.kill()
        return ''

    def do_terminate(self):
        self.p.terminate()
        return ''

    def do_signal(self, n):
        self.p.send_signal(int(n))
        return ''

    def do_exit(self):
        p, self.p = self.p, None
        p.__exit__(None, None, None)
        return p.returncode

    def do_close(self):
        p, self.p = self.p, None
        p.__exit__(None, None, None)
        return ''

    def do_list2cmdline(self, *a):
        return subprocess.list2cmdline(a)

    def do_getstatusoutput(self, cmd):
        return subprocess.getstatusoutput(cmd.replace(
            '@child', EXE + ' ' + CHILD))

    def do_getoutput(self, cmd):
        return subprocess.getoutput(cmd.replace('@child', EXE + ' ' + CHILD))

    def do_cperror(self, code, output=None):
        e = subprocess.CalledProcessError(int(code), ['prog', 'x'], output)
        return '%s | %r %r %r' % (e, e.returncode, e.output, e.stdout)

    def do_texpired(self, timeout):
        e = subprocess.TimeoutExpired('prog x', float(timeout))
        return '%s | %r %r' % (e, e.output, e.stderr)


SCRIPTS = r'''
= run and CompletedProcess
run||@child
run||@child|exit|3
run|capture|@child|out|hello\n|err|oops
run|stdout=pipe|@child|out|a
run|stdout=pipe;stderr=stdout|@child|out|a|err|b|out|c
run|stdout=devnull;stderr=pipe|@child|out|a|err|b
run|capture;input=some input|@child|cat
run|capture;input=|@child|len
run|capture;input=x|@child|exit|0
run|check|@child|exit|0
run|check|@child|exit|2
run|check;capture|@child|out|partial|err|why|exit|4
runlen|capture|@child|rep|100000|0123456789
runlen|capture;input=@big|@child|cat
run|capture;input=\x00\xff\r\n|@child|cat
= arguments
run|capture|@child|args|a b|"q"|back\\slash|\\"|tab\there||end
run|capture|@child|args|ünï|€
list2cmdline|a|b c|d"e|f\\|g\\h|\\"x"|
list2cmdline
list2cmdline|a\\\\|b c\\|"
run|capture;executable=@exe|zero|@script|out|ok
= errors before the child runs
run|stdin=pipe;input=x|@child
run|capture;stdout=pipe|@child
check_output|stdout=pipe|@child
check_output|check|@child
run|text;un0|@child
run|text0;un|@child
run|text;un;stdout=devnull|@child|out|x
= text mode
run|capture;text|@child|out|a\r\nb\rc\n
run|capture;un|@child|out|line\r\n
run|capture;encoding=latin-1|@child|out|\\xe9t\\xe9
run|capture;encoding=utf-8;errors=replace|@child|out|a\\xffb
run|capture;errors=strict|@child|out|plain
run|capture;text;input=h\xc3\xa9|@child|cat
run|capture;encoding=latin-1;input=\xc3\xa9|@child|cat
run|capture;text|@child|err|e\r\n|out|o\r\n
check_output|text|@child|out|text\r\n
check_output|text;check;timeout=30|@child|out|x
= call and check_call
call||@child|exit|5
call||@child
call|timeout=30|@child|exit|1
check_call||@child
check_call||@child|exit|7
check_output||@child|out|out
check_output|stderr=stdout|@child|out|1|err|2
check_output||@child|out|x|exit|1
check_output|input=fed|@child|cat
= timeouts
call|timeout=0.5|@child|sleep|5000
cperror|1
cperror|-99|out
cperror|0
texpired|0.5
texpired|2
texpired|1e-05
= stdout to files
tofile||@child|out|to a file
fdout||@child|out|to an fd
fdout|stderr=stdout|@child|err|merged
infile|from\na file|@child|cat
= Popen with pipes
popen|stdin=pipe;stdout=pipe|@child|cat
streams
pid
returncode
poll
write|hello
write| world
closein
read
wait
returncode
poll
exit
popen|stdin=pipe;stdout=pipe|@child|line|out|done
write|first\nsecond\n
readline
closein
read
exit
popen|stdout=pipe;stderr=pipe;text|@child|out|a\r\n|err|b
streams
read
readerr
exit
popen|stdin=pipe;stdout=pipe;text|@child|cat
write|é
closein
read
exit
popen|stdout=pipe;stderr=pipe;bufsize=0|@child|out|x
streams
wait
exit
= Popen.communicate
popen|stdin=pipe;stdout=pipe;stderr=pipe|@child|cat|err|E
communicate|input=data
returncode
communicate
exit
popen|stdout=pipe|@child|out|one
communicate
exit
popen|stderr=pipe|@child|err|two
communicate
exit
popen|stdin=pipe;stdout=devnull|@child|len
communicate|input=1234
exit
popen||@child
communicate
exit
popen|stdout=pipe;stderr=pipe;text|@child|out|x\r\ny|err|z\r
communicate
exit
popen|stdin=pipe;stdout=pipe;text|@child|cat
communicate|input=t\xc3\xa9xt
exit
popen|stdin=pipe;stdout=pipe;stderr=pipe|@child|cat
communicate|timeout=30;input=x
exit
popen|stdin=pipe;stdout=pipe|@child|cat
communicate|input=\x00\x01
communicate|input=more
exit
= Popen.wait and poll
popen||@child|sleep|5000
poll
wait|0.3
kill
close
popen||@child|exit|9
wait
poll
wait|1
exit
popen||@child|exit|0
exit
= the environment
run|capture;env=A=1,B=two,SystemRoot=@sysroot,PATH=@path|@child|env|A|out|,|env|B|out|,|env|C
run|capture;env=SystemRoot=@sysroot,PATH=@path|@child|env|A
run|capture|@child|env|SUBPROCESS_GOLDEN_UNSET
= the working directory
mkdir|work
run|capture;cwd=@tmp/work|@child|cwd
= POSIX: timeouts (Unix)
cperror|-9
run|capture;timeout=0.5|@child|out|before|sleep|5000
check_output|timeout=0.5|@child|sleep|5000
popen|stdout=pipe;stderr=pipe|@child|out|early|sleep|5000|out|late
communicate|timeout=0.5
communicate|input=x
kill
communicate
exit
popen|stdin=pipe;stdout=pipe|@child|out|x|sleep|5000
communicate|timeout=0.5;input=y
kill
wait
exit
popen||@child|sleep|5000
wait|0.3
kill
wait
exit
= POSIX: errors of exec (Unix)
run||no-such-program-xyz
run|capture;cwd=@tmp/nope|@child|cwd
run||/no/such/dir/prog
mkfile|plain.txt|text
run||@tmp/plain.txt
run|env=PATH=@tmp|plain.txt
run|env=PATH=/nowhere|no-such-program-xyz
run|stdin=stdout|@child
run|creationflags=8|@child
run|group=-3|@child
run|user=-2|@child
run|extragroups=-5|@child
= users and groups by name (Unix)
run|user=no such user|@child
run|group=no such group|@child
run|extragroups=no such group|@child
run|extragroups=1,no such group|@child
run|user=no such user;group=no such group|@child
run|preexec=fail|@child
run|capture;preexec=ok|@child|out|ran
= POSIX: shell (Unix)
run|shell;capture|$echo $((6*7)) && exit 3
run|shell;capture|$@child out "in a shell"
run|shell;capture;executable=/bin/sh|$echo hi
check_output|shell|$exit 2
getstatusoutput|echo out; echo err >&2; exit 4
getstatusoutput|printf 'no newline'
getstatusoutput|printf 'two\n\n'
getstatusoutput|kill -9 $$
getoutput|echo x && echo y
= POSIX: signals and repr (Unix)
popen||sh|-c|sleep 5
repr
terminate
wait
repr
exit
popen||sh|-c|sleep 5
kill
wait
returncode
kill
exit
popen||sh|-c|sleep 5
signal|10
wait
exit
popen||sh|-c|exit 3
wait
repr
args
exit
popen|stdout=devnull|sh|-c|echo this is a rather long command line that goes beyond the limit
repr
wait
repr
exit
run||$sleep 0
run|check|sh|-c|kill -15 $$
run|check|sh|-c|kill -2 $$
run|check|sh|-c|kill -40 $$
= POSIX: file descriptors (Unix)
openfd
run|capture|@child|fd|@fd
run|capture;passfds=@fd|@child|fd|@fd
run|capture;passfds=@fd;closefds0|@child|fd|@fd
run|capture;closefds0|@child|fd|@fd
run|capture|@child|fd|0|out| |fd|1|out| |fd|2
run|capture;stdin=devnull|@child|cat
closefd
run|passfds=-1|@child
= POSIX: the child's process state (Unix)
run|capture;env=|@child|env|A
run|capture;umask=077|@child|umask
run|capture;umask=0|@child|umask
run|capture;newsession|@child|sid
run|capture|@child|sid
run|capture;pgroup=0|@child|pgid
'''


def main():
    try:
        netscript.generate('Subprocess', Runner(), SCRIPTS)
    finally:
        shutil.rmtree(TMP)


if __name__ == '__main__':
    main()
