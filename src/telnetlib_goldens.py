"""Generate units/fpc/Telnetlib/telnetlib_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/telnetlib_goldens.py CERTDIR

CERTDIR is Lib/test/certdata of CPython. netscript.py explains the steps."""

import os
import re
import select
import sys
import warnings

import netscript

warnings.simplefilter('ignore')
telnetlib = netscript.module('telnetlib')


def raw(s):
    """text of a step, where \\xNN stands for a byte"""
    return s.encode('utf-8', 'surrogateescape')


class Runner(netscript.Runner):
    tn = None

    def close(self):
        telnetlib.DEBUGLEVEL = 0
        tn, self.tn = self.tn, None
        if tn:
            tn.close()

    def run(self, line):
        port = self.server.port if self.server else 0
        # the errors of selectors show the client with its address
        return re.sub(r'(?m)^(Telnet\([^,]*),%d\)' % port, r'\1,<port>)',
                      super().run(line).split(': <telnetlib')[0])

    def about(self):
        t = self.tn
        return '%s %s %s' % (t.host, 'socket' if t.get_socket() else 'None',
                             bool(t.eof))

    def do_connect(self, host='127.0.0.1', timeout='20'):
        self.close()
        self.tn = telnetlib.Telnet(host, self.server.port, float(timeout))
        return self.about()

    def do_connectdebug(self, level):
        self.close()
        telnetlib.DEBUGLEVEL = int(level)
        self.tn = telnetlib.Telnet('127.0.0.1', self.server.port, 20)
        return self.about()

    def do_new(self):
        self.close()
        self.tn = telnetlib.Telnet()
        return self.about()

    def do_open(self):
        self.tn.open('127.0.0.1', self.server.port, 20)
        return self.about()

    def do_about(self):
        return self.about()

    def do_debug(self, level):
        self.tn.set_debuglevel(int(level))

    def do_close(self):
        self.tn.close()
        return self.about()

    def do_fileno(self):
        return self.tn.fileno() >= 0

    def do_wait(self):
        """until the server has sent something or has closed"""
        assert select.select([self.tn], [], [], netscript.WAIT)[0]

    def do_write(self, data=''):
        self.tn.write(raw(data))

    def do_until(self, match='', timeout=None):
        return self.tn.read_until(raw(match), timeout and float(timeout))

    def do_all(self):
        return self.tn.read_all()

    def do_some(self):
        return self.tn.read_some()

    def do_very_eager(self):
        return self.tn.read_very_eager()

    def do_eager(self):
        return self.tn.read_eager()

    def do_lazy(self):
        return self.tn.read_lazy()

    def do_very_lazy(self):
        return self.tn.read_very_lazy()

    def do_sb(self):
        return self.tn.read_sb_data()

    def do_callback(self, on='1'):
        def callback(sock, command, option):
            print(sock is self.tn.sock, ord(command), ord(option),
                  self.tn.read_sb_data() if command == telnetlib.SE else '-')
        self.tn.set_option_negotiation_callback(callback if on == '1' else None)

    def do_expect(self, timeout='', *patterns):
        i, m, text = self.tn.expect([raw(p) for p in patterns],
                                    float(timeout) if timeout else None)
        groups = m and [(m.span(k), m[k] or b'')
                        for k in range(m.re.groups + 1)]
        return '%d %r %r' % (i, groups, text)

    def do_interact(self, text='', close=''):
        """with TEXT on the standard input, which then ends if CLOSE"""
        r, w = os.pipe()
        os.write(w, raw(text))
        if close:
            os.close(w)
        old = sys.stdin
        sys.stdin = open(r)
        try:
            self.tn.interact()
        finally:
            sys.stdin.close()
            sys.stdin = old
            if not close:
                os.close(w)


SCRIPT = r'''
= Reading
server
 send hello login:\x20
 line
 send Password:\x20
 line
 send one two three
connect
until|login:\x20
write|bob\n
until|word:\x20
write|secret\n
until|two
until|
until|not there
until|x
end
server
 send ab
 line
 send cd
 line
connect
until|zz|0.5
until|zz|0
until||0
write|\n
until|d|20
write|\n
all
all
some
until|x
lazy
very_lazy
eager
very_eager
end
server
 rep 30 0123456789
 send END rest
connect
until|9END
all
end
server
 rep 20 0123456789
connect
all
end
server
 send abc
 line
 send d
 line
connect
some
write|\n
some
write|\n
some
some
end
server
 send abc
 line
 rep 12 0123456789
 line
connect
very_lazy
wait
very_lazy
lazy
eager
write|\n
wait
eager
until|789012
very_eager
very_eager
write|\n
wait
very_eager
very_eager
end
server
 line
connect
eager
very_eager
lazy
write|a\xffb\xff\xff\n
wait
eager
end
server
 pause 600
connect|127.0.0.1|0.2
some
end
= The connection
server
 send hello
new
open
some
close
close
about
fileno
write|x
lazy
all
some
eager
very_eager
until|x
end
new
about
fileno
write|x
all
some
lazy
very_lazy
until|x
eager
expect||x
debug|1
write|x
end
server
 send hello
connect|localhost
fileno
about
some
some
about
fileno
end
= Options
server
 send a\xff\xfd\x01b\xff\xfe\x02c\xff\xfb\x03d\xff\xfc\x04e\r\n
 bytes 12
 send done
connect
until|\n
until|done
sb
all
end
server
 send a\x00b\x11c\xff\xffd\xff\xf1e\xff\xf0f\xff\xfa\x18\x01\xff\xff\x00z\xff\xf0g
connect
all
sb
sb
end
server
 send a\xff\xfa\x18\x01
 line
 send bc\xff\xf0d
connect
until|a
sb
write|\n
until|d
sb
end
server
 send a\xff
 line
 send \xfd
 line
 send \x01b
 bytes 3
 send c
connect
until|a
write|\n
wait
eager
write|\n
until|b
until|c
end
server
 send a\xff\xfd
connect
until|a
some
all
end
server
 send a\xff\xfd\x01b\xff\xf9c\xff\xfaxyz\xff\xf0d\xff\xfaq\xff\xfb\x05\xff\xf0e\xff\xfe\xff\n
 line
 send \xff\xfd\x06f
 bytes 3
 send g
connect
callback
until|\n
sb
write|\n
callback|0
until|g
end
server
 send \xff\xfd\x01b\xff\xf9c\xff\xfaxyz\xff\xf0d\xff\xfe\x02\xff\xfb\x02\xff\xfc\x02e
 bytes 12
connectdebug|1
until|e
sb
write|it's\xff
debug|0
all
end
= Expect
server
 send Welcome user42 to host-7\r\nlogin:\x20
 line
 send x\xe9\xff\xffz rest
 line
connect
expect||nothing|user(\\d+)|Welcome
expect|20|(a)?host-(?P<n>\\d)(\\w)?
expect|0.3|LOGIN
expect|0|a|b
write|\n
expect||\xe9(.)z
expect||r\\w+|(?i)REST
write|\n
expect||a
expect||a
end
server
 send aaa
 line
 send bbb
 line
connect
expect||b|a+$
write|\n
expect||[^\\W\\d]b(b)
expect||x*
expect|0.1
write|\n
expect||x
end
server
 send aaa
connect
until|a
expect||x|y
expect||x|y
end
server
 send a b
connect
expect||(
expect||\xe9|\\w \\w
end
server
 rep 9 0123456789
 send END
connect
expect||(9)(E)(N)(D)
all
end
= Interact (Unix)
server
 send hello\r\n
 line
 send echo\r\n
connect
until|\n
interact|one\n
end
server
 line
 line
connect
interact|one|close
end
server
 line
connect
interact||close
end
new
interact
end
= Audit events
server
 line
 bytes 4
audit|telnetlib.
connect
write|bob\n
write|a\tb'
veto|telnetlib.Telnet.write
write|c
audited
end
'''

if __name__ == '__main__':
    netscript.generate('Telnetlib', Runner(sys.argv[1]), SCRIPT)
