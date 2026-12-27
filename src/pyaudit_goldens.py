#!/usr/bin/env python3
"""Generate the goldens of units/fpc/PyAudit from real CPython 3.12.13: the
audit events of socket, shutil, glob, tempfile and subprocess.

    python3.12 src/pyaudit_goldens.py

The clients of the network have theirs in their own goldens, see
netscript.py. An object is shown as <object>, a DirEntry as its path, a
tuple, list or dict as the repr() of its text, and bytes as text."""

import glob
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile

import pascal_literals

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'PyAudit',
                   'pyaudit_goldens.inc')
PREFIXES = ('socket.', 'shutil.', 'glob.', 'tempfile.', 'subprocess.')

log = None


def show(a):
    if isinstance(a, os.PathLike):
        a = os.fspath(a)
    if isinstance(a, bytes):
        return repr(a)[1:]
    if a is None or isinstance(a, (str, int, float)):
        return repr(a)
    if isinstance(a, (list, tuple, dict)):
        return repr(repr(a))
    return '<object>'


def hook(event, args):
    if log is not None and event.startswith(PREFIXES):
        log.append('%s(%s)' % (event, ', '.join(map(show, args))))


def write(name, text):
    with open(name, 'w') as f:
        f.write(text)


def free(sock):
    sock.close()


def udp(what):
    a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    b.bind(('127.0.0.1', 0))
    try:
        what(a, b.getsockname())
    finally:
        a.close()
        b.close()


def tcp():
    s = socket.create_server(('127.0.0.1', 0))
    c = socket.create_connection(s.getsockname(), 5)
    a, _ = s.accept()
    d = c.dup()
    for x in s, c, a, d:
        x.close()


def unix(name):
    s = socket.socket(socket.AF_UNIX)
    try:
        s.connect(name)
    finally:
        s.close()


def mkstemp():
    fd, name = tempfile.mkstemp('.s', 'p', '.')
    os.close(fd)
    os.unlink(name)


def run(*args, **kw):
    subprocess.run(*args, stdout=subprocess.DEVNULL, **kw)


# '(Unix)' in a name: not on Windows
CASES = [
    ('socket', lambda: free(socket.socket())),
    ('udp', lambda: free(socket.socket(socket.AF_INET, socket.SOCK_DGRAM,
                                       17))),
    ('tcp', tcp),
    ('sendto', lambda: udp(lambda a, to: a.sendto(b'x', to))),
    ('sendmsg (Unix)', lambda: udp(
        lambda a, to: a.sendmsg([b'x'], [], 0, to))),
    ('unix connect (Unix)', lambda: unix('none')),
    ('gethostbyname', lambda: socket.gethostbyname('127.0.0.1')),
    ('gethostbyname_ex', lambda: socket.gethostbyname_ex('127.0.0.1')),
    ('gethostbyaddr', lambda: socket.gethostbyaddr('127.0.0.1')),
    ('gethostname', lambda: socket.gethostname()),
    ('getservbyname', lambda: socket.getservbyname('http', 'tcp')),
    ('getservbyname any', lambda: socket.getservbyname('http')),
    ('getservbyport', lambda: socket.getservbyport(80, 'tcp')),
    ('getservbyport any', lambda: socket.getservbyport(80)),
    ('getaddrinfo', lambda: socket.getaddrinfo('127.0.0.1', 80)),
    ('getaddrinfo text', lambda: socket.getaddrinfo(
        '127.0.0.1', 'http', 2, 1, 6)),
    ('getaddrinfo none', lambda: socket.getaddrinfo(None, '80', 0, 1)),
    ('getnameinfo', lambda: socket.getnameinfo(('127.0.0.1', 80), 3)),
    ('copyfile', lambda: shutil.copyfile('a', 'b')),
    ('copyfile same', lambda: shutil.copyfile('a', 'a')),
    ('copymode', lambda: shutil.copymode('a', 'b')),
    ('copystat', lambda: shutil.copystat('a', 'b')),
    ('copy', lambda: shutil.copy('a', 'b')),
    ('copy2', lambda: shutil.copy2('a', 'b')),
    ('copy into', lambda: shutil.copy('a', 'one')),
    ('copytree', lambda: shutil.copytree('tree', 'tree2')),
    ('copytree none', lambda: shutil.copytree('none', 'tree3')),
    ('move', lambda: shutil.move('b', 'c')),
    ('move into', lambda: shutil.move('c', 'one')),
    ('move none', lambda: shutil.move('none', 'x')),
    ('rmtree', lambda: shutil.rmtree('tree2')),
    ('rmtree none', lambda: shutil.rmtree('none', True)),
    ('make_archive', lambda: shutil.make_archive('arc', 'zip', 'tree')),
    ('make_archive base', lambda: shutil.make_archive(
        'arc2', 'tar', None, 'one')),
    ('make_archive bad', lambda: shutil.make_archive('arc', 'nope')),
    ('unpack_archive', lambda: shutil.unpack_archive('arc.zip', 'out')),
    ('unpack_archive format', lambda: shutil.unpack_archive(
        'arc2.tar', 'out2', 'tar', filter='data')),
    ('unpack_archive here', lambda: shutil.unpack_archive('none.zip')),
    ('chown none', lambda: shutil.chown('a')),
    ('chown unknown', lambda: shutil.chown('a', 'no such user', 5)),
    ('chown (Unix)', lambda: shutil.chown('a', -1)),
    ('glob', lambda: glob.glob('*')),
    ('glob root', lambda: glob.glob('**', root_dir='tree', recursive=True)),
    ('mkstemp', mkstemp),
    ('mkdtemp', lambda: os.rmdir(tempfile.mkdtemp('.d', 'q', '.'))),
    ('run (Unix)', lambda: run(['/bin/echo', "it's", 'x'])),
    ('run text (Unix)', lambda: run('/bin/true')),
    ('run shell (Unix)', lambda: run('exit 0', shell=True)),
    ('run cwd (Unix)', lambda: run(['true'], cwd='tree',
                                   env={'PATH': '/bin:/usr/bin', 'A': ''})),
    ('run executable (Unix)', lambda: run(['name', '-c', ':'],
                                          executable='/bin/sh')),
]


def normal(text):
    """without what differs from one run to the next"""
    text = re.sub(r"(127\.0\.0\.1'), \d{4,5}\b", r'\1, <port>', text)
    return re.sub(r"(mk[sd]temp)\('.*?([pq])\w{8}(\.\w)'\)",
                  r"\1('\2<name>\3')", text)


def main():
    global log
    sys.addaudithook(hook)
    rows = []
    with tempfile.TemporaryDirectory() as top:
        os.chdir(top)
        os.makedirs('tree/sub')
        os.mkdir('one')
        write('a', 'text')
        write('tree/f', 'f')
        write('tree/sub/g', 'g')
        for name, do in CASES:
            log = []
            try:
                do()
            except (OSError, ValueError, LookupError):
                log.append('error')
            rows.append((name, normal('\n'.join(log))))
            log = None
        os.chdir('/')
    lines = ['{ Generated by src/pyaudit_goldens.py from CPython %s. Do not '
             'edit. }' % sys.version.split()[0],
             'const',
             '  GOLDENS: array[0..%d] of array[0..1] of string = ('
             % (len(rows) - 1)]
    lines.append(',\n'.join(
        '    (%s,\n     %s)' % (pascal_literals.pas(n), pascal_literals.pas(t))
        for n, t in rows) + ');')
    with open(OUT, 'w', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')
    print(len(rows), 'cases')


if __name__ == '__main__':
    main()
