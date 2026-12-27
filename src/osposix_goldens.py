#!/usr/bin/env python3
"""Goldens of units/fpc/OsPosix and units/fpc/OsPopen from CPython 3.12.13.

    python3.12 src/osposix_goldens.py

A session is a list of steps "verb|argument|..." in an empty directory, and
the answer of real CPython to each. A directory that is open has a name of
one letter; '.' is no dir_fd at all, and '!' a number that is not open."""

import os
import platform
import random
import re
import signal
import stat
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'OsPosix',
                   'os_posix_goldens.inc')
POUT = os.path.join(HERE, '..', 'units', 'fpc', 'OsPopen',
                    'os_popen_goldens.inc')
BAD = 9999


def b(x):
    return '1' if x else '0'


def order(entries):
    return sorted(entries, key=lambda e: e.name)


class Session:
    def __init__(self):
        self.fds = {}
        self.pipe = None

    def fd(self, name):
        return BAD if name == '!' else self.fds[name]

    def at(self, name):
        return None if name == '.' else self.fd(name)

    def close(self):
        for fd in self.fds.values():
            try:
                os.close(fd)
            except OSError:
                pass

    def run(self, op):
        try:
            r = self.do(*op.split('|'))
        except Exception as e:  # noqa: BLE001
            # the number of an open file differs from run to run
            return 'ERR %s: %s' % (type(e).__name__,
                                   re.sub(r': \d+$', ': <fd>', str(e)))
        return 'ok' if r is None else str(r)

    def walk(self, top, dir_, topdown, follow, prune):
        errors = []
        out = []
        prune = prune.split(',')
        it = os.fwalk(top, topdown == '1', lambda e: errors.append(str(e)),
                      follow_symlinks=follow == '1', dir_fd=self.at(dir_))
        for path, dirs, files, fd in it:
            n = sum(os.stat(f, dir_fd=fd, follow_symlinks=False).st_size
                    for f in files)
            same = os.path.samestat(os.fstat(fd), os.stat(
                path, dir_fd=None if path.startswith('/') else self.at(dir_)))
            out.append('%s[%s][%s]%d%s' % (
                path, ','.join(sorted(dirs)), ','.join(sorted(files)), n,
                b(same)))
            if topdown == '1':
                # an order that does not depend on the file system
                dirs[:] = sorted(d for d in dirs if d not in prune)
        if topdown != '1':
            out.sort()
        return ' '.join(out + errors)

    def spawn(self, func, path, args, env, actions, opts):
        """The lists have '~' between their items; '' is no item."""
        def items(s):
            return s.split('~') if s else []

        args = ['' if x == '<empty>' else x for x in items(args)]
        env = dict(x.split(':', 1) for x in items(env))
        kw = {}
        if actions:
            kw['file_actions'] = todo = []
            for x in items(actions):
                kind, *r = x.split(',')
                if kind == 'open':
                    todo.append((os.POSIX_SPAWN_OPEN, int(r[0]), r[1],
                                 {'r': os.O_RDONLY,
                                  'w': os.O_WRONLY | os.O_CREAT | os.O_TRUNC,
                                  }[r[2]], int(r[3], 8)))
                elif kind == 'close':
                    todo.append((os.POSIX_SPAWN_CLOSE, int(r[0])))
                elif kind == 'dup2':
                    todo.append((os.POSIX_SPAWN_DUP2, int(r[0]), int(r[1])))
                else:
                    todo.append((7,))
        for x in items(opts):
            name, _, v = x.partition('=')
            if name in ('resetids', 'setsid'):
                kw[name] = v == '1'
            elif name == 'setpgroup':
                kw[name] = int(v)
            elif name == 'scheduler':
                pol, prio = v.split(',')
                kw[name] = (None if pol == 'None' else int(pol),
                            os.sched_param(int(prio)))
            else:
                kw[name] = [int(n) for n in v.split(',') if n]
        pid = getattr(os, func)(path, args, env, **kw)
        same = 'group%s sid%s' % (b(os.getpgid(pid) == pid),
                                  b(os.getsid(pid) == pid))
        _, status = os.waitpid(pid, 0)
        return '%s exit%d' % (same, os.waitstatus_to_exitcode(status))

    def do(self, k, *a):
        if k == 'spawn':
            return self.spawn(*a)
        # files, with the functions that Os has
        if k == 'w':
            with open(a[0], 'w') as f:
                f.write(a[1])
            return None
        if k == 'cat':
            with open(a[0]) as f:
                return f.read()
        if k == 'dirs':
            return os.makedirs(a[0])
        if k == 'ls':
            return ','.join(sorted(os.listdir(a[0])))
        if k == 'opendir':
            self.fds[a[0]] = os.open(a[1], os.O_RDONLY | os.O_DIRECTORY)
            return None
        if k == 'close':
            return os.close(self.fds.pop(a[0]))
        # with an open directory
        if k == 'open':
            fl = {'r': os.O_RDONLY, 'w': os.O_RDWR | os.O_CREAT,
                  'x': os.O_RDWR | os.O_CREAT | os.O_EXCL}[a[3]]
            self.fds[a[0]] = os.open(a[2], fl, int(a[4], 8),
                                     dir_fd=self.at(a[1]))
            return b(os.get_inheritable(self.fds[a[0]]))
        if k == 'write':
            return os.write(self.fd(a[0]), a[1].encode())
        if k == 'stat':
            st = os.stat(a[1], dir_fd=self.at(a[0]),
                         follow_symlinks=a[2] == '1')
            r = '%o' % st.st_mode
            if not stat.S_ISDIR(st.st_mode):
                r += ' %d %d' % (st.st_size, st.st_nlink)
            return r
        if k == 'times':
            st = os.stat(a[1], dir_fd=self.at(a[0]), follow_symlinks=False)
            return '%d %d' % (st.st_atime_ns, st.st_mtime_ns)
        if k == 'access':
            return b(os.access(a[1], int(a[2]), dir_fd=self.at(a[0]),
                               effective_ids=a[3] == '1',
                               follow_symlinks=a[4] == '1'))
        if k == 'chmod':
            return os.chmod(a[1], int(a[2], 8), dir_fd=self.at(a[0]))
        if k == 'chown':
            u = os.getuid() if a[2] == 'me' else int(a[2])
            g = os.getgid() if a[3] == 'me' else int(a[3])
            return os.chown(a[1], u, g, dir_fd=self.at(a[0]),
                            follow_symlinks=a[4] == '1')
        if k == 'link':
            return os.link(a[1], a[3], src_dir_fd=self.at(a[0]),
                           dst_dir_fd=self.at(a[2]),
                           follow_symlinks=a[4] == '1')
        if k == 'mkdir':
            return os.mkdir(a[1], int(a[2], 8), dir_fd=self.at(a[0]))
        if k == 'mkfifo':
            return os.mkfifo(a[1], int(a[2], 8), dir_fd=self.at(a[0]))
        if k == 'mknod':
            return os.mknod(a[1], int(a[2], 8), dir_fd=self.at(a[0]))
        if k == 'readlink':
            return os.readlink(a[1], dir_fd=self.at(a[0]))
        if k == 'rename':
            return os.rename(a[1], a[3], src_dir_fd=self.at(a[0]),
                             dst_dir_fd=self.at(a[2]))
        if k == 'rmdir':
            return os.rmdir(a[1], dir_fd=self.at(a[0]))
        if k == 'symlink':
            return os.symlink(a[0], a[2], dir_fd=self.at(a[1]))
        if k == 'unlink':
            return os.unlink(a[1], dir_fd=self.at(a[0]))
        if k == 'utime':
            return os.utime(a[1], ns=(int(a[2]), int(a[3])),
                            dir_fd=self.at(a[0]),
                            follow_symlinks=a[4] == '1')
        if k == 'lsfd':
            return ','.join(sorted(os.listdir(self.fd(a[0]))))
        if k == 'scan':
            fd = self.fd(a[0])
            out = []
            for e in order(os.scandir(fd)):
                out.append('%s:%s%s%s%s%s:%o' % (
                    e.path, b(e.is_dir()), b(e.is_file()),
                    b(e.is_symlink()), b(e.is_dir(follow_symlinks=False)),
                    b(e.is_file(follow_symlinks=False)),
                    stat.S_IFMT(e.stat(follow_symlinks=False).st_mode)))
            return ' '.join(out)
        if k == 'fwalk':
            return self.walk(*a)
        # files
        if k == 'fchmod':
            return os.fchmod(self.fd(a[0]), int(a[1], 8))
        if k == 'fchown':
            return os.fchown(self.fd(a[0]), int(a[1]), int(a[2]))
        if k == 'fchdir':
            return os.fchdir(self.fd(a[0]))
        if k == 'chroot':
            return os.chroot(a[0])
        if k == 'dev':
            d = int(a[0])
            return '%d %d %d' % (os.major(d), os.minor(d),
                                 os.makedev(os.major(d), os.minor(d)))
        if k == 'statvfs':
            return repr(type(os.statvfs(a[0])).__name__)
        if k == 'fstatvfs':
            return repr(type(os.fstatvfs(self.fd(a[0]))).__name__)
        if k == 'lockf':
            return os.lockf(self.fd(a[0]), int(a[1]), int(a[2]))
        if k == 'fallocate':
            return os.posix_fallocate(self.fd(a[0]), int(a[1]), int(a[2]))
        if k == 'fadvise':
            return os.posix_fadvise(self.fd(a[0]), int(a[1]), int(a[2]),
                                    int(a[3]))
        if k == 'fdatasync':
            return os.fdatasync(self.fd(a[0]))
        if k == 'sendfile':
            return os.sendfile(self.fd(a[0]), self.fd(a[1]),
                               None if a[2] == '' else int(a[2]), int(a[3]))
        if k == 'splice':
            r, w = os.pipe()
            try:
                n = os.splice(self.fd(a[1]), w, int(a[3]),
                              offset_src=None if a[2] == '' else int(a[2]))
                m = os.splice(r, self.fd(a[0]), n)
                return '%d %d' % (n, m)
            finally:
                os.close(r)
                os.close(w)
        if k == 'readv':
            bufs = [bytearray(int(n)) for n in a[1].split(',')]
            if len(a) > 2:
                n = os.preadv(self.fd(a[0]), bufs, int(a[2]))
            else:
                n = os.readv(self.fd(a[0]), bufs)
            return '%d %s' % (n, '/'.join(
                x.decode().replace('\0', '~') for x in bufs))
        if k == 'writev':
            bufs = [x.encode() for x in a[1].split(',')]
            if len(a) > 2:
                return os.pwritev(self.fd(a[0]), bufs, int(a[2]))
            return os.writev(self.fd(a[0]), bufs)
        if k == 'seek':
            return os.lseek(self.fd(a[0]), int(a[1]), int(a[2]))
        if k == 'eventfd':
            fd = os.eventfd(int(a[0]), int(a[1]))
            try:
                out = []
                for step in a[2].split(','):
                    try:
                        if step == 'r':
                            out.append(str(os.eventfd_read(fd)))
                        else:
                            os.eventfd_write(fd, int(step))
                    except OSError as e:
                        out.append(type(e).__name__ + ' %s' % e)
                return ' '.join(out)
            finally:
                os.close(fd)
        if k == 'memfd':
            self.fds[a[0]] = os.memfd_create(a[1], int(a[2]))
            return b(os.get_inheritable(self.fds[a[0]]))
        # extended attributes
        if k == 'setx':
            return os.setxattr(a[0], a[1], a[2].encode() * int(a[3]),
                               int(a[4]), follow_symlinks=a[5] == '1')
        if k == 'getx':
            v = os.getxattr(a[0], a[1], follow_symlinks=a[2] == '1')
            return '%d %s' % (len(v), v[:20].decode())
        if k == 'listx':
            v = os.listxattr(a[0], follow_symlinks=a[1] == '1')
            return ','.join(sorted(x for x in v if x.startswith('user.')))
        if k == 'delx':
            return os.removexattr(a[0], a[1], follow_symlinks=a[2] == '1')
        if k == 'fsetx':
            return os.setxattr(self.fd(a[0]), a[1], a[2].encode())
        if k == 'fgetx':
            return os.getxattr(self.fd(a[0]), a[1]).decode()
        if k == 'flistx':
            v = os.listxattr(self.fd(a[0]))
            return ','.join(sorted(x for x in v if x.startswith('user.')))
        if k == 'fdelx':
            return os.removexattr(self.fd(a[0]), a[1])
        # terminals
        if k == 'termsize':
            return repr(os.get_terminal_size(self.fd(a[0])))
        if k == 'ttyname':
            return os.ttyname(self.fd(a[0]))
        if k == 'ctermid':
            return os.ctermid()
        if k == 'pty':
            m, s = os.openpty()
            try:
                import fcntl
                import struct
                import termios
                fcntl.ioctl(m, termios.TIOCSWINSZ,
                            struct.pack('HHHH', int(a[0]), int(a[1]), 0, 0))
                return '%s %s %s %s' % (
                    b(os.isatty(m)), b(os.get_inheritable(s)),
                    b(os.ttyname(s).startswith('/dev/pts/')),
                    os.get_terminal_size(s))
            finally:
                os.close(m)
                os.close(s)
        if k == 'tcget':
            return os.tcgetpgrp(self.fd(a[0]))
        if k == 'tcset':
            return os.tcsetpgrp(self.fd(a[0]), 1)
        # processes
        if k == 'getpgid':
            return b(os.getpgid(int(a[0])) == os.getpgrp())
        if k == 'setpgid':
            return os.setpgid(int(a[0]), int(a[1]))
        if k == 'getsid':
            return b(os.getsid(int(a[0])) > 0)
        if k == 'killpg':
            return os.killpg(int(a[0]), int(a[1]))
        if k == 'getprio':
            return b(-21 < os.getpriority(int(a[0]), int(a[1])) < 20)
        if k == 'setprio':
            return os.setpriority(int(a[0]), int(a[1]), 0)
        if k == 'setid':
            f = getattr(os, a[0])
            return f(*[int(x) for x in a[1:]])
        if k == 'grouplist':
            return ','.join(map(str, os.getgrouplist(a[0], int(a[1]))))
        if k == 'child':
            return self.child(*a)
        if k == 'status':
            s = int(a[0])
            return b(os.WCOREDUMP(s)) + b(os.WIFCONTINUED(s))
        if k == 'waitid':
            r = os.waitid(int(a[0]), int(a[1]), int(a[2]))
            return repr(r)
        if k == 'wait3':
            return os.wait3(0)[0]
        if k == 'setns':
            return os.setns(self.fd(a[0]), int(a[1]))
        if k == 'unshare':
            return os.unshare(int(a[0]))
        if k == 'pidfd':
            return os.pidfd_open(int(a[0]), int(a[1]))
        # the scheduler
        if k == 'prio':
            return '%d %d' % (os.sched_get_priority_min(int(a[0])),
                              os.sched_get_priority_max(int(a[0])))
        if k == 'sched':
            return '%d %d' % (os.sched_getscheduler(int(a[0])),
                              os.sched_getparam(int(a[0])).sched_priority)
        if k == 'setsched':
            return os.sched_setscheduler(int(a[0]), int(a[1]),
                                         os.sched_param(int(a[2])))
        if k == 'setparam':
            return os.sched_setparam(int(a[0]), os.sched_param(int(a[1])))
        if k == 'interval':
            return b(os.sched_rr_get_interval(int(a[0])) >= 0)
        if k == 'yield':
            return os.sched_yield()
        if k == 'affinity':
            c = os.sched_getaffinity(int(a[0]))
            os.sched_setaffinity(int(a[0]), c)
            return b(os.sched_getaffinity(0) == c)
        if k == 'setaff':
            return os.sched_setaffinity(
                0, [int(x) for x in a[0].split(',') if x])
        # the limits
        if k == 'sysconf':
            n = int(a[0]) if a[0].lstrip('-').isdigit() else a[0]
            return os.sysconf(n)
        if k == 'confstr':
            n = int(a[0]) if a[0].lstrip('-').isdigit() else a[0]
            return repr(os.confstr(n))
        if k == 'pathconf':
            n = int(a[1]) if a[1].isdigit() else a[1]
            return os.pathconf(a[0], n)
        if k == 'fpathconf':
            n = int(a[1]) if a[1].isdigit() else a[1]
            return os.fpathconf(self.fd(a[0]), n)
        # popen
        if k == 'popen':
            p = os.popen(a[0], *a[1:2], **(
                {'buffering': int(a[2])} if len(a) > 2 else {}))
            self.pipe = p
            return None
        if k == 'pread':
            return repr(self.pipe.read(int(a[0])))
        if k == 'pline':
            return repr(self.pipe.readline())
        if k == 'plines':
            return repr(list(self.pipe))
        if k == 'pwrite':
            return self.pipe.write(a[0].replace('~', '\n'))
        if k == 'pflush':
            return self.pipe.flush()
        if k == 'pclose':
            return self.pipe.close()
        if k == 'fdopen':
            fd = os.open(a[0], {'r': os.O_RDONLY}.get(
                a[1][0], os.O_WRONLY | os.O_CREAT | os.O_TRUNC))
            with os.fdopen(fd, a[1], encoding=a[2] or None) as f:
                if a[1][0] == 'r':
                    return repr(f.read())
                return f.write(a[3])
        if k == 'fdopenbad':
            return os.fdopen(BAD, a[0])
        raise AssertionError(k)

    def child(self, how, n):
        """a child that ends with a code or a signal, and three ways to
        wait for it"""
        n = int(n)
        pid = os.fork()
        if pid == 0:
            if n < 0:
                os.kill(os.getpid(), -n)
                signal.pause()
            os._exit(n)
        if how == 'waitid':
            r = os.waitid(os.P_PID, pid, os.WEXITED)
            assert r.si_pid == pid
            return '%d %d %d' % (r.si_signo, r.si_status, r.si_code)
        if how == 'nowait':
            r = os.waitid(os.P_PID, pid, os.WEXITED | os.WNOWAIT)
            p, s = os.waitpid(pid, 0)
            return '%d %d %d' % (r.si_status, b(p == pid) == '1', s)
        if how == 'wait4':
            p, s, u = os.wait4(pid, 0)
        else:
            p, s, u = os.wait3(0)
        return '%s %d %s' % (b(p == pid), s, b(u.ru_utime >= 0))


TREE = ['dirs|t/a/deep/er', 'dirs|t/b', 'dirs|t/c', 'w|t/one|1',
        'w|t/two|22', 'w|t/a/three|333', 'w|t/a/deep/four|4444',
        'w|t/a/deep/er/five|55555', 'w|t/b/six|666666',
        'symlink|a|.|t/la', 'symlink|one|.|t/lf', 'symlink|gone|.|t/lx',
        'opendir|t|t']

SESSIONS = [
    # open, and what the names are relative to
    TREE + ['open|f|t|one|r|0', 'close|f', 'open|f|t|new|w|600',
            'write|f|hello', 'cat|t/new', 'stat|t|new|1',
            'open|g|t|new|x|600', 'open|g|t|nodir/x|w|600',
            'open|g|!|x|w|600', 'open|g|.|one|r|0', 'open|g|.|t/one|r|0',
            'open|g|f|x|r|0', 'open|g|t||r|0'],
    # stat and access
    TREE + ['stat|t|one|1', 'stat|t|la|1', 'stat|t|la|0', 'stat|t|lf|1',
            'stat|t|lf|0', 'stat|t|lx|1', 'stat|t|lx|0', 'stat|t|a|1',
            'stat|t|none|1', 'stat|!|one|1', 'stat|.|t/one|1',
            'stat|.|one|1', 'stat|t||1', 'stat|t|one/x|1',
            'access|t|one|0|0|1', 'access|t|one|4|0|1',
            'access|t|one|4|1|1', 'access|t|lx|0|0|1',
            'access|t|lx|0|0|0', 'access|t|none|0|0|1',
            'access|!|one|0|0|1', 'access|t|a|1|0|1',
            'access|t|a|1|1|0'],
    # chmod, chown and utime
    TREE + ['chmod|t|one|640', 'stat|t|one|1', 'chmod|t|lf|604',
            'stat|t|one|1', 'chmod|t|none|600', 'chmod|.|t/two|711',
            'stat|.|t/two|1', 'chown|t|one|me|me|1',
            'chown|t|lx|me|-1|0', 'chown|t|lx|me|-1|1',
            'chown|t|none|-1|-1|1', 'chown|t|one|-2|-1|1',
            'chown|t|one|-1|4294967296|1', 'chown|.|t/one|-1|-1|1',
            'utime|t|one|1000000001|2000000002|1', 'times|t|one',
            'utime|t|one|-1|-1500000000|1', 'times|t|one',
            'utime|t|lf|5|6|0', 'times|t|lf', 'times|t|one',
            'utime|t|lf|7000000000|8|1', 'times|t|one',
            'utime|t|none|1|1|1'],
    # links
    TREE + ['link|t|one|t|hard|1', 'stat|t|hard|1', 'link|t|lf|t|h2|1',
            'stat|t|h2|0', 'link|t|lf|t|h3|0', 'stat|t|h3|0',
            'link|.|t/lf|.|h4|1', 'stat|.|h4|0', 'link|t|one|.|h5|1',
            'cat|h5', 'link|t|none|t|x|1', 'link|t|one|t|two|1',
            'link|!|one|t|x|1', 'readlink|t|la', 'readlink|t|one',
            'readlink|t|none', 'readlink|.|t/lx', 'symlink|x y|t|new',
            'readlink|t|new', 'symlink|x|t|new', 'symlink||t|e',
            'symlink|x|!|new'],
    # directories, renames and removals
    TREE + ['mkdir|t|n|750', 'stat|t|n|1', 'mkdir|t|n|750',
            'mkdir|t|no/n|750', 'mkdir|.|m|777', 'stat|.|m|1',
            'rmdir|t|n', 'rmdir|t|n', 'rmdir|t|a', 'rmdir|t|one',
            'rename|t|one|t|uno', 'ls|t', 'opendir|m|m',
            'rename|t|two|m|due', 'ls|m', 'ls|t', 'rename|t|zz|m|x',
            'rename|t|a|t|b', 'rename|t|b/six|.|six', 'cat|six',
            'unlink|t|uno', 'unlink|t|uno', 'unlink|t|a', 'unlink|t|la',
            'ls|t', 'mkfifo|t|p|600', 'stat|t|p|1', 'mkfifo|t|p|600',
            'mkfifo|.|q|644', 'mknod|t|r|100640', 'stat|t|r|1',
            'mknod|t|s|10600', 'stat|t|s|1', 'mknod|t|r|100640',
            'mknod|!|r|100640', 'mkfifo|t|no/p|600'],
    # the files of an open directory
    TREE + ['lsfd|t', 'lsfd|t', 'scan|t', 'open|f|t|one|r|0', 'lsfd|f',
            'opendir|e|t/c', 'lsfd|e', 'scan|e', 'lsfd|!', 'scan|!'],
    # fwalk
    TREE + ['fwalk|t|.|1|0|', 'fwalk|t|.|0|0|', 'fwalk|t|.|1|1|',
            'fwalk|t|.|0|1|', 'fwalk|a|t|1|0|', 'fwalk|a|t|0|0|',
            'fwalk|.|t|1|0|', 'fwalk|t/|.|1|0|', 'fwalk|t|.|1|0|a,la',
            'fwalk|t|.|1|0|deep', 'fwalk|t/one|.|1|0|',
            'fwalk|t/la|.|1|0|', 'fwalk|t/la|.|1|1|', 'fwalk|none|.|1|0|',
            'fwalk|none|t|0|1|', 'fwalk|la|t|1|1|', 'fwalk|a|!|1|0|',
            'fwalk|t/one|.|1|1|'],
    # what goes on with the descriptor alone
    TREE + ['open|f|t|one|w|600', 'fchmod|f|644', 'stat|t|one|1',
            'fchmod|!|644', 'fchown|f|-1|-1', 'fchown|!|-1|-1',
            'fchown|f|-2|1', 'fchdir|t', 'ls|.', 'fchdir|f', 'fchdir|!',
            'chroot|none', 'statvfs|.', 'statvfs|none', 'fstatvfs|f',
            'fstatvfs|!', 'lockf|f|1|0', 'lockf|f|3|0', 'lockf|f|0|0',
            'lockf|f|9|0', 'lockf|!|1|0', 'fallocate|f|0|100',
            'stat|.|one|1', 'fallocate|f|-1|5', 'fallocate|f|0|0',
            'fallocate|!|0|5', 'fadvise|f|0|0|1', 'fadvise|f|0|0|3',
            'fadvise|f|0|0|77', 'fadvise|!|0|0|1', 'fdatasync|f',
            'fdatasync|!'],
    # copies and lists of buffers
    ['w|src|abcdefghijklmnopqrstuvwxyz', 'open|s|.|src|r|0',
     'open|d|.|dst|w|600', 'sendfile|d|s|2|5', 'sendfile|d|s||3',
     'sendfile|d|s||4', 'sendfile|d|s|26|4', 'cat|dst',
     'sendfile|d|!||4', 'splice|d|s|10|6', 'splice|d|s||4', 'cat|dst',
     'readv|s|2,3,1', 'readv|s|5,100', 'readv|s|5', 'readv|s|3,3|20',
     'readv|s|3,3|25', 'readv|!|3', 'writev|d|ab,cde,,f', 'cat|dst',
     'writev|d|XY,Z|1', 'cat|dst', 'writev|s|x', 'writev|!|x|0',
     'seek|d|0|1', 'memfd|m|scratch|1', 'write|m|12345', 'seek|m|0|0',
     'readv|m|3', 'memfd|n|scratch|0', 'memfd|n|x|4096'],
    ['eventfd|3|524288|r,5,6,r', 'eventfd|2|2049|r,r,r,7,r',
     'eventfd|0|2048|r,18446744073709551614,1,r', 'eventfd|0|77|r'],
    ['dev|%d' % d for d in
     [0, 1, 255, 256, 2049, 64768, 1048576, 1048577, 17592186044416,
      18446744073709551614, 72057594037927935, 4294967295, 4294967296]],
    # terminals
    ['w|f|x', 'open|f|.|f|r|0', 'termsize|f', 'termsize|!', 'ttyname|f',
     'ttyname|!', 'ctermid', 'pty|24|80', 'pty|50|132', 'tcget|f',
     'tcget|!', 'tcset|f', 'tcset|!'],
    # processes
    ['getpgid|0', 'getpgid|99999999', 'getpgid|-1', 'setpgid|0|99999999',
     'setpgid|99999999|0', 'setpgid|0|-5', 'getsid|0', 'getsid|99999999',
     'killpg|99999999|0', 'killpg|-1|0', 'getprio|0|0', 'getprio|1|0',
     'getprio|9|0', 'getprio|0|99999999', 'setprio|0|99999999',
     'setprio|9|0', 'setid|setuid|-2', 'setid|setuid|4294967296',
     'setid|setgid|-3', 'setid|setegid|4294967296', 'setid|seteuid|-2',
     'setid|setreuid|-1|-1', 'setid|setregid|-1|-1',
     'setid|setresuid|-1|-1|-1', 'setid|setresgid|-1|-1|-1',
     'setid|setreuid|-1|-2', 'setid|setresgid|0|0|4294967296',
     'grouplist|nosuchuser|77', 'grouplist|nosuchuser|4294967295',
     'grouplist|nosuchuser|-2'],
    ['child|waitid|0', 'child|waitid|3', 'child|waitid|-9',
     'child|waitid|-15', 'child|nowait|4', 'child|nowait|-9',
     'child|wait4|0', 'child|wait4|7', 'child|wait4|-9', 'child|wait3|255',
     'child|wait3|-15', 'waitid|0|0|4', 'waitid|0|0|0', 'waitid|9|0|4',
     'waitid|1|1|5', 'wait3', 'status|0', 'status|128', 'status|139',
     'status|11', 'status|65535', 'status|32895', 'setns|!|0',
     'unshare|77', 'pidfd|99999999|0', 'pidfd|1|77'],
    # the scheduler
    ['prio|0', 'prio|1', 'prio|2', 'prio|3', 'prio|5', 'prio|99',
     'sched|0', 'sched|99999999', 'sched|-1', 'setsched|0|0|0',
     'setsched|0|0|5', 'setsched|0|99|0', 'setsched|99999999|0|0',
     'setparam|0|0', 'setparam|0|9', 'interval|0', 'interval|99999999',
     'yield', 'affinity|0', 'affinity|99999999', 'setaff|', 'setaff|-1',
     'setaff|2147483647', 'setaff|100000'],
    # the limits
    ['w|f|x', 'open|f|.|f|r|0', 'sysconf|SC_CLK_TCK',
     'sysconf|SC_2_C_BIND', 'sysconf|SC_CHAR_BIT', 'sysconf|SC_VERSION',
     'sysconf|SC_THREAD_KEYS_MAX', 'sysconf|SC_AIO_MAX', 'sysconf|nope',
     'sysconf|sc_clk_tck', 'sysconf|', 'sysconf|2', 'sysconf|99999',
     'sysconf|-5', 'confstr|CS_PATH', 'confstr|CS_LFS_CFLAGS',
     'confstr|99999',
     'confstr|nope', 'confstr|0', 'pathconf|.|PC_PIPE_BUF',
     'pathconf|.|PC_PATH_MAX',
     'pathconf|none|PC_LINK_MAX', 'pathconf|.|nope', 'pathconf|.|5',
     'pathconf|.|999', 'fpathconf|f|PC_PIPE_BUF',
     'fpathconf|!|PC_PIPE_BUF', 'fpathconf|f|nope', 'fpathconf|f|999'],
]

# only where the file system has them
SH = '/bin/sh'


def sp(script='', env='', actions='', opts='', func='posix_spawn', path=SH,
       args=None):
    if args is None:
        args = 'sh~-c~' + script
    return '|'.join(['spawn', func, path, args, env, actions, opts])


OUT1 = 'open,1,out,w,644'
GREP = 'grep~SigBlk~/proc/self/status'
SPAWN = [
    [sp('exit 0'), sp('exit 7'), sp('kill -9 $$'), sp('kill -15 $$'),
     sp('echo "$A$B" $#; exit 3', 'A:x~B:=y z', OUT1), 'cat|out',
     sp('echo ${A-none}; exit $#', '', OUT1), 'cat|out',
     sp(args='other name~-c~echo $0 $# $1~zero~one~~',
        actions=OUT1), 'cat|out',
     sp('exit 0', func='posix_spawnp', path='sh'),
     sp('exit 0', func='posix_spawnp'),
     sp('exit 0', path='sh'),
     sp('exit 0', func='posix_spawnp', path='no such program'),
     sp('exit 0', path='/no such/program'),
     sp('exit 0', path='.'), sp('exit 0', path='')],
    # what is wrong with the arguments
    [sp(func=f, **k) for f in ('posix_spawn', 'posix_spawnp') for k in (
        {'args': ''}, {'args': '<empty>'}, {'args': '<empty>~x'},
        {'env': ':x'}, {'env': 'A=B:x'}, {'env': '=A:x'}, {'env': '=A=:x'},
        {'actions': 'bad'}, {'opts': 'setsigmask=0'},
        {'opts': 'setsigdef=65'}, {'opts': 'setsigmask=1,-4,99'},
        {'actions': 'bad', 'opts': 'setsigdef=65'},
        {'args': '<empty>', 'env': 'A=B:x'})],
    # the files of the child
    ['w|in|some text\nand more',
     sp('cat; echo err >&2', actions='open,0,in,r,0~open,1,out,w,600~'
        'open,2,err,w,666'),
     'cat|out', 'cat|err', 'stat|.|out|1', 'stat|.|err|1',
     sp('echo both; echo err >&2', actions=OUT1 + '~dup2,1,2'), 'cat|out',
     sp('echo to three >&3', actions='open,3,out,w,644'), 'cat|out',
     sp('echo x >&3', actions=OUT1.replace(',1,', ',3,') +
        '~open,2,err,w,644~close,3'), 'cat|out',
     sp('echo x', actions='close,1~open,2,err,w,644'),
     sp(actions='open,0,missing,r,0'), sp(actions='open,1,.,w,0'),
     sp(actions='dup2,700,1'), sp(actions='close,700'),
     sp(actions='close,-1'), sp(actions='dup2,-1,1'),
     sp(actions='dup2,1,-1'), sp(actions='open,-1,out,r,0'),
     sp(actions='dup2,1,1')],
    # the process group, the signals and the scheduler. This CPython is made
    # without setsid, so that is only in the test program
    [sp(opts='setpgroup=0'), sp(opts='setsid=0'),
     sp(opts='resetids=1'), sp(opts='resetids=0'),
     sp(opts='setpgroup=1'),
     sp(opts='setpgroup=-5'),
     sp(func='posix_spawnp', path='grep', args=GREP, actions=OUT1,
        opts='setsigmask=1,10,34,64'),
     'cat|out',
     sp(func='posix_spawnp', path='grep', args=GREP, actions=OUT1,
        opts='setsigmask='),
     'cat|out',
     sp('kill -USR1 $$; exit 4', opts='setsigmask=10'),
     sp('kill -USR1 $$; exit 4', opts='setsigmask=12~setsigdef=10'),
     sp(opts='setsigdef=9,19,13'), sp(opts='setsigdef='),
     sp(opts='scheduler=0,0'), sp(opts='scheduler=None,0'),
     sp(opts='scheduler=0,5'), sp(opts='scheduler=None,3'),
     sp(opts='scheduler=77,0'), sp(opts='scheduler=3,0'),
     sp(opts='scheduler=5,0'), sp(opts='scheduler=3,1')],
]

XATTR = [
    ['w|f|x', 'symlink|f|.|l', 'open|d|.|f|r|0', 'listx|f|1',
     'setx|f|user.a|one|1|0|1', 'setx|f|user.b||1|0|1', 'listx|f|1',
     'getx|f|user.a|1', 'getx|f|user.b|1', 'getx|l|user.a|1',
     'getx|l|user.a|0', 'listx|l|1', 'listx|l|0',
     'setx|f|user.a|two|1|1|1', 'setx|f|user.a|two|1|2|1',
     'setx|f|user.c|x|1|2|1', 'getx|f|user.a|1', 'setx|f|user.d|ab|100|0|1',
     'getx|f|user.d|1', 'getx|f|user.none|1', 'getx|none|user.a|1',
     'listx|none|1', 'delx|f|user.d|1', 'delx|f|user.d|1',
     'delx|none|user.a|1', 'delx|l|user.b|1', 'listx|f|1',
     'getx|f|noname|1', 'fsetx|d|user.e|five', 'fgetx|d|user.e',
     'flistx|d', 'fdelx|d|user.e', 'fdelx|d|user.e', 'fgetx|d|user.e',
     'fgetx|!|user.a', 'fsetx|!|user.a|x', 'flistx|!', 'fdelx|!|user.a'],
]


def random_session(rng):
    """steps with open directories, over a few names"""
    names = ['a', 'b', 'c', 'd/a', 'd/b', '../a']
    dirs = ['.', 'p', 'q']
    ops = ['dirs|p/d', 'dirs|q/d', 'dirs|d', 'opendir|p|p', 'opendir|q|q']

    def n():
        return rng.choice(dirs) + '|' + rng.choice(names)

    def bad(x):
        # ../a from the directory itself would be out of the session
        return '.|../a' in x
    while len(ops) < 30:
        k = rng.randrange(14)
        op = [lambda: 'open|f|' + n() + '|%s|%s' % (
                  rng.choice('rwx'), rng.choice(['600', '644', '755'])),
              lambda: 'mkdir|' + n() + '|755',
              lambda: 'rmdir|' + n(),
              lambda: 'unlink|' + n(),
              lambda: 'rename|' + n() + '|' + n(),
              lambda: 'link|' + n() + '|' + n() + '|' + rng.choice('01'),
              lambda: 'symlink|%s|' % rng.choice(names) + n(),
              lambda: 'readlink|' + n(),
              lambda: 'stat|' + n() + '|' + rng.choice('01'),
              lambda: 'chmod|' + n() + '|' + rng.choice(['600', '755']),
              lambda: 'access|' + n() + '|0|0|' + rng.choice('01'),
              lambda: 'mkfifo|' + n() + '|644',
              lambda: 'scan|' + rng.choice('pq'),
              lambda: 'fwalk|%s|%s|%s|%s|' % (
                  rng.choice(['.', 'd']), rng.choice(dirs),
                  rng.choice('01'), '0')][k]()
        if bad(op):
            continue
        # opening a pipe with nothing at the other end waits
        if op.startswith('open|'):
            ops.append('stat|' + '|'.join(op.split('|')[2:4]) + '|1')
            continue
        ops.append(op)
    return ops


POPEN = [
    ['popen|echo hello', 'pread|-1', 'pread|-1', 'pclose', 'pclose',
     'pread|-1'],
    ['popen|printf "a\\nb\\nc"|r', 'pline', 'plines', 'pclose'],
    ['popen|printf "one\\r\\ntwo\\n"|r', 'plines', 'pclose'],
    ['popen|echo abcdef|r|1', 'pread|2', 'pread|100', 'pclose'],
    ['popen|exit 3', 'pread|-1', 'pclose', 'pclose'],
    ['popen|kill -9 $$', 'pread|-1', 'pclose'],
    ['popen|nosuchcommand 2>/dev/null', 'pread|-1', 'pclose'],
    ['popen|cat >out|w', 'pwrite|one~two~', 'pflush', 'pwrite|three',
     'pclose', 'cat|out', 'pwrite|x'],
    ['popen|cat >out; exit 5|w', 'pwrite|x', 'pclose', 'cat|out'],
    ['popen|echo x|rb', 'popen|echo x|', 'popen|echo x|r|0',
     'popen|echo x|w+', "popen|echo x|it's"],
    ['popen|echo out|w', 'pread|-1', 'pclose'],
    ['popen|echo out|r', 'pwrite|x', 'pread|-1', 'pclose'],
    ['popen|printf "\\303\\251\\342\\202\\254"|r', 'pread|1', 'pread|-1',
     'pclose'],
    ['fdopen|f|w|utf-8|h\xe9llo', 'fdopen|f|r|utf-8', 'fdopen|f|rb|',
     'fdopen|f|r|latin-1', 'fdopenbad|r', 'fdopenbad|q', 'fdopen|f|w||hi',
     'fdopen|f|r|ascii'],
]


def remove(p):
    st = os.lstat(p)
    if stat.S_ISDIR(st.st_mode):
        os.chmod(p, 0o700)
        for n in os.listdir(p):
            remove(os.path.join(p, n))
        os.rmdir(p)
    else:
        os.remove(p)


def play(sessions):
    rows = []
    old = os.getcwd()
    os.umask(0o022)
    for ops in sessions:
        top = tempfile.mkdtemp()
        os.chdir(top)
        s = Session()
        rows.append([(op, s.run(op)) for op in ops])
        s.close()
        os.chdir(old)
        remove(top)
    return rows


def lit(s):
    out, inq = [], False
    parts = []
    for ch in s.encode('utf-8', 'surrogateescape'):
        if 32 <= ch < 127:
            if not inq:
                out.append("'")
                inq = True
            out.append("''" if ch == 39 else chr(ch))
        else:
            if inq:
                out.append("'")
                inq = False
            out.append('#%d' % ch)
        if len(out) > 60 and inq:
            parts.append(''.join(out) + "'")
            out, inq = [], False
    if inq:
        out.append("'")
    if out or not parts:
        parts.append(''.join(out) or "''")
    return ' +\n      '.join(parts)


def write(path, tables):
    text = ('{ Generated by src/osposix_goldens.py from CPython %s on Linux.'
            '\n  Do not edit. A row of Op '"''"' starts a session. }\n\ntype\n'
            '  TStep = record\n    Op, Res: string;\n  end;\n\nconst\n'
            % platform.python_version())
    for name, sessions in tables:
        rows = []
        for ses in play(sessions):
            rows.append(('', ''))
            rows += ses
        body = ',\n'.join('    (Op: %s;\n     Res: %s)' % (lit(o), lit(r))
                          for o, r in rows)
        text += '  %s: array[0..%d] of TStep = (\n%s);\n' % (
            name, len(rows) - 1, body)
        print(name, len(rows), 'rows',
              sum(r.startswith('ERR') for _, r in rows), 'errors',
              file=sys.stderr)
    if path == OUT:
        for name, names in [
                ('cSupportsDirFd', os.supports_dir_fd),
                ('cSupportsEffectiveIds', os.supports_effective_ids),
                ('cSupportsFd', os.supports_fd),
                ('cSupportsFollowSymlinks', os.supports_follow_symlinks)]:
            text += '  %s =\n      %s;\n' % (
                name, lit(','.join(sorted(f.__name__ for f in names))))
    with open(path, 'w', encoding='ascii', newline='\n') as f:
        f.write(text)


def main():
    rng = random.Random(20261226)
    write(OUT, [('Steps', SESSIONS + [random_session(rng)
                                      for _ in range(60)]),
                ('SpawnSteps', SPAWN), ('XattrSteps', XATTR)])
    write(POUT, [('PopenSteps', POPEN)])


if __name__ == '__main__':
    main()
