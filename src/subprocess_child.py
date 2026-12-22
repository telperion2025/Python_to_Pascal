"""The child program of the subprocess goldens: test_Subprocess --child is
the same thing in Pascal. It performs its arguments, operations one by one:

    out TEXT      writes TEXT to stdout     err TEXT   the same to stderr
    rep N TEXT    writes TEXT N times to stdout
    cat           copies stdin to stdout    len        writes len(stdin)
    line          copies a line of stdin to stdout
    exit N        exits with N              sleep MS   waits
    env NAME      writes the variable, or <unset>
    cwd           writes the name of the current directory
    args          writes the arguments after it, each between < and >
    fd N          writes open or closed (Unix)
    umask         writes the umask in octal (Unix)
    sid, pgid     write whether the child leads its session, its group (Unix)

TEXT has the escapes \\r \\n \\t \\\\ and \\xNN. Every write goes to the fd at
once."""

import os
import re
import sys
import time


def unescape(s):
    b = s.encode('utf-8', 'surrogateescape')
    return re.sub(rb'\\(x..|.)', lambda m: {
        b'r': b'\r', b'n': b'\n', b't': b'\t', b'\\': b'\\',
    }.get(m[1]) or bytes([int(m[1][1:], 16)]), b)


def write(fd, b):
    while b:
        b = b[os.write(fd, b):]


def readall():
    data = b''
    while True:
        b = os.read(0, 65536)
        if not b:
            return data
        data += b


def main(args):
    i = 0
    while i < len(args):
        op = args[i]
        i += 1
        if op == 'out':
            write(1, unescape(args[i]))
            i += 1
        elif op == 'err':
            write(2, unescape(args[i]))
            i += 1
        elif op == 'rep':
            write(1, unescape(args[i + 1]) * int(args[i]))
            i += 2
        elif op == 'cat':
            write(1, readall())
        elif op == 'len':
            write(1, str(len(readall())).encode())
        elif op == 'line':
            b = b''
            while not b.endswith(b'\n'):
                c = os.read(0, 1)
                if not c:
                    break
                b += c
            write(1, b)
        elif op == 'exit':
            sys.exit(int(args[i]))
        elif op == 'sleep':
            time.sleep(int(args[i]) / 1000)
            i += 1
        elif op == 'env':
            write(1, os.environ.get(args[i], '<unset>').encode())
            i += 1
        elif op == 'cwd':
            write(1, os.path.basename(os.getcwd()).encode())
        elif op == 'args':
            write(1, ''.join('<%s>' % a for a in args[i:]).encode())
            i = len(args)
        elif op == 'fd':
            try:
                os.fstat(int(args[i]))
                write(1, b'open')
            except OSError:
                write(1, b'closed')
            i += 1
        elif op == 'umask':
            m = os.umask(0)
            os.umask(m)
            write(1, oct(m).encode())
        elif op == 'sid':
            write(1, str(os.getsid(0) == os.getpid()).encode())
        elif op == 'pgid':
            write(1, str(os.getpgid(0) == os.getpid()).encode())
        else:
            raise SystemExit('bad op ' + op)


if __name__ == '__main__':
    main(sys.argv[1:])
