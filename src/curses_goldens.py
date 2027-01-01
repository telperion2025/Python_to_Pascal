"""Generate units/fpc/Curses/curses_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/curses_goldens.py

Needs _curses and _curses_panel for the ncurses library of the system; if
Python comes without them, build them from Modules/_cursesmodule.c and
_curses_panel.c and name their directory in PYTHONPATH.

Each script runs in a process of its own, with a pseudo terminal of 24 lines
and 80 columns. The type of the terminal is xterm-256color, or the word in
brackets at the end of the title. The compiled terminfo entries go into the
goldens as well, so the test does not depend on the system's.

    NAME.METHOD|ARG...        calls a method of a window, panel or textbox
    FUNCTION|ARG...           calls a function of curses
    NEW=NAME.METHOD|ARG...    keeps the result under a name
    del|NAME

Arguments: a number, 'str, "bytes, @NAME, or the name of a constant; these
can be added with +. More verbs:

    type|TEXT                 types on the terminal
    NAME.shot                 the text of the window, with | at the ends of
                              lines
    NAME.cells|Y|X|N          inch() of N cells
    NEW=copy|@NAME            putwin() and getwin()
    get|NAME                  a variable of curses
    ascii|NAME                a function of curses.ascii for many numbers
    ascii_text|NAME|TEXT      the same function for a str
    has_key_emulated|KEY      curses.has_key.has_key()
    has_keys                  the numbers of all keys for which it is True
    wrap|TEXT                 wrapper() with a function that reads a key and
                              raises ValueError(TEXT), unless that is ''"""

import fcntl
import io
import json
import os
import pty
import re
import struct
import sys
import tempfile
import termios
import threading

import netscript

DB = '/usr/share/terminfo'
TERMS = ['xterm-256color', 'vt100', 'dumb', 'xterm']


class Runner(netscript.Runner):
    def __init__(self, master):
        super().__init__(None)
        self.master = master
        self.names = {}
        self.curses = netscript.module('curses')
        import curses.ascii
        # the submodule would take the place of the function
        import _curses
        from curses.has_key import has_key as emulated
        self.curses.has_key = _curses.has_key
        self.emulated = emulated
        import curses.panel
        import curses.textpad
        self.ascii = curses.ascii
        self.functions = {
            'has_key_emulated': emulated,
            'new_panel': curses.panel.new_panel,
            'top_panel': curses.panel.top_panel,
            'bottom_panel': curses.panel.bottom_panel,
            'update_panels': curses.panel.update_panels,
            'rectangle': curses.textpad.rectangle,
            'textbox': curses.textpad.Textbox}

    def value(self, a):
        if a[:1] == "'":
            return a[1:]
        if a[:1] == '"':
            return a[1:].encode('utf-8', 'surrogateescape')
        if a[:1] == '@':
            return self.names[a[1:]]
        return sum(getattr(self.curses, x) if x[0].isalpha() else int(x)
                   for x in a.split('+'))

    def show(self, r):
        if r is None:
            return ''
        if isinstance(r, tuple) and hasattr(r, '_fields'):
            r = tuple(r)
        for n, v in self.names.items():
            if v is r:
                return '@' + n
        if type(r).__module__.startswith(('_curses', 'curses')):
            return '<%s>' % type(r).__name__.lower()
        return repr(r)

    def run(self, line):
        verb, _, rest = line.partition('|')
        args = [netscript.unescape(a).decode('utf-8', 'surrogateescape')
                for a in rest.split('|')] if rest else []
        new = ''
        if '=' in verb:
            new, _, verb = verb.partition('=')
        try:
            if hasattr(self, 'do_' + verb):
                r = getattr(self, 'do_' + verb)(*args)
            elif '.' in verb:
                name, _, verb = verb.partition('.')
                r = self.names[name]
                if hasattr(self, 'win_' + verb):
                    r = getattr(self, 'win_' + verb)(r, *map(int, args))
                elif verb == 'set_encoding':
                    r.encoding = args[0]
                    r = None
                elif verb in ('stripspaces', 'insert_mode'):
                    setattr(r, verb, int(args[0]))
                    r = None
                elif verb in ('encoding', 'lastcmd'):
                    r = getattr(r, verb)
                else:
                    r = getattr(r, verb)(*map(self.value, args))
            else:
                f = self.functions.get(verb) or getattr(self.curses, verb)
                r = f(*map(self.value, args))
            if new:
                self.names[new] = r
                return ''
            return self.show(r)
        except Exception as e:
            return '%s: %s' % (type(e).__name__, e)

    def do_type(self, text):
        os.write(self.master, text.encode('utf-8', 'surrogateescape'))

    def do_del(self, name):
        del self.names[name]

    def do_get(self, name):
        return getattr(self.curses, name)

    def do_ascii(self, name):
        f = getattr(self.ascii, name)
        return ' '.join(str(f(i)) for i in range(-1, 300))

    def do_ascii_text(self, name, text=''):
        return getattr(self.ascii, name)(text)

    def do_has_keys(self):
        return ' '.join(str(i) for i in range(-1, 700)
                        if self.emulated(i))

    def do_copy(self, name):
        f = io.BytesIO()
        self.value(name).putwin(f)
        f.seek(0)
        return self.curses.getwin(f)

    def do_wrap(self, text=''):
        def main(scr, *args):
            scr.addstr(0, 0, 'wrapped')
            self.seen = scr.instr(0, 0, 7), scr.getch()
            if text:
                raise ValueError(text)
            return 5
        try:
            r = self.curses.wrapper(main)
        finally:
            print(self.seen)
        return self.seen, r, self.curses.isendwin()

    def win_shot(self, w):
        y, x = w.getyx()
        rows = [w.instr(i, 0).decode() for i in range(w.getmaxyx()[0])]
        w.move(y, x)
        while len(rows) > 1 and not rows[-1].strip():
            rows.pop()
        return ''.join(re.sub(' +$', '', r) + '|\n' for r in rows)

    def win_cells(self, w, y, x, n):
        cur = w.getyx()
        r = ' '.join('%x' % w.inch(y, x + i) for i in range(n))
        w.move(*cur)
        return r


def child(cmds, term, terminfo, master, slave, out):
    os.setsid()
    fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('4H', 24, 80, 0, 0))
    for fd in 0, 1, 2:
        os.dup2(slave, fd)
    os.environ.update(TERM=term, TERMINFO=terminfo)
    for n in 'LINES', 'COLUMNS', 'ESCDELAY', 'NCURSES_NO_UTF8_ACS':
        os.environ.pop(n, None)
    sys.path[:0] = os.environ.get('PYTHONPATH', '').split(':')
    r = Runner(master)
    with os.fdopen(out, 'w') as f:
        json.dump([r.run(c) for c in cmds], f)


def script(cmds, term, terminfo):
    master, slave = pty.openpty()
    back, out = os.pipe()
    sys.stdout.flush()
    pid = os.fork()
    if not pid:
        try:
            os.close(back)
            child(cmds, term, terminfo, master, slave, out)
        except BaseException:
            import traceback
            with open('/tmp/w/curses.err', 'w') as f:
                traceback.print_exc(file=f)
            os._exit(1)
        os._exit(0)
    os.close(out)
    os.close(slave)

    def drain():
        try:
            while os.read(master, 4096):
                pass
        except OSError:
            pass
    threading.Thread(target=drain, daemon=True).start()
    with os.fdopen(back) as f:
        res = f.read()
    os.waitpid(pid, 0)
    return json.loads(res)


SCRIPT = r'''
= Before the start
beep
endwin
newwin|2|2
newpad|2|2
has_colors
start_color
color_pair|1
color_pair|-1
color_content|0
color_content|-1
init_pair|1|1|1
init_color|0|1|1|1
getmouse
unctrl|'a
ungetch|'a
unget_wch|'a
keyname|65
termname
longname
tigetstr|'cup
tigetnum|'colors
tigetflag|'am
typeahead|0
top_panel
bottom_panel
update_panels
set_escdelay|0
set_escdelay|50
get_escdelay
set_tabsize|0
set_tabsize|-4
set_tabsize|4
get_tabsize
has_extended_color_support
filter
use_env|1
resizeterm|5|5
= Terminfo
setupterm|'no-such-terminal
setupterm|'xterm-256color
setupterm|'vt100
tigetstr|'cup
tigetstr|'smcup
tigetstr|'nosuch
tigetstr|'am
tigetstr|'kf12
tigetstr|'kcuu1
tigetstr|'a\x00b
tigetnum|'colors
tigetnum|'cols
tigetnum|'nosuch
tigetnum|'cup
tigetnum|'vt
tigetflag|'am
tigetflag|'hc
tigetflag|'nosuch
tigetflag|'cols
tparm|"\x1b[%i%p1%d;%p2%dH|5|3
tparm|"%p1%d %p2%x %p3%o %p4%c|255|255|8|65
tparm|"%?%p1%{8}%<%t3%p1%d%e%p1%{16}%<%t9%p1%{8}%-%d%e38;5;%p1%d%;m|200
tparm|"%?%p1%{8}%<%t3%p1%d%e%p1%{16}%<%t9%p1%{8}%-%d%e38;5;%p1%d%;m|12
tparm|"%p9%d%p8%d|1|2|3|4|5|6|7|8|9
tparm|"%p1%03d|-5
tparm|"
putp|"abc
initscr
endwin
= Terminfo of a small terminal (vt100)
setupterm
tigetnum|'colors
tigetnum|'cols
tigetflag|'xenl
tigetstr|'cup
tigetstr|'setaf
tigetstr|'kf1
= The screen
s=initscr
get|LINES
get|COLS
s.getmaxyx
s.getbegyx
s.getparyx
s.getyx
s.encoding
s.addstr|'Hello
s.getyx
s.addstr|2|3|'at 2, 3
s.addstr|3|0|'bold|A_BOLD
s.addstr|'again|A_REVERSE+A_UNDERLINE
s.addstr|"bytes
s.addstr|4|0|"more bytes
s.addstr|5|0|"more bytes|A_DIM
s.addstr|6|75|'wraps around
s.addstr|8|0|'tab\there\nnew line
s.addstr|10|0|'\x01\x7f\x1b
s.addstr|65
s.addstr|'nul\x00
s.addstr|"nul\x00
s.addstr|30|0|'x
s.addstr|0|80|"x
s.addstr|23|78|'xyz
s.addstr|23|78|"xyz
s.addstr|30|0|'x|A_BOLD
s.shot
s.cells|0|0|6
s.cells|3|0|10
s.getyx
s.getbkgd
isendwin
s.refresh
s.is_wintouched
s.touchwin
s.is_wintouched
s.untouchwin
s.is_wintouched
s.is_linetouched|1
s.touchline|1|2
s.is_linetouched|0
s.is_linetouched|1
s.is_linetouched|2
s.is_linetouched|3
s.is_linetouched|24
s.is_linetouched|-1
s.touchline|1|1|0
s.is_linetouched|1
s.touchline|30|1
s.touchline|0|5|1
endwin
isendwin
t=initscr
isendwin
t.shot
endwin
= Characters
s=initscr
s.addch|'a
s.addch|'b|A_BOLD
s.addch|1|1|'c
s.addch|2|2|'d|A_BLINK
s.addch|"e
s.addch|102
s.addch|103|A_BOLD
s.addch|4|0|104
s.addch|4|5|"i|A_REVERSE
s.addch|'ab
s.addch|'
s.addch|"ab
s.addch|"
s.addch|-1
s.addch|4294967296
s.addch|5|0|'é
s.addch|5|2|'漢
s.addch|5|5|'😀
s.addch|5|8|'\xcc\x81
s.addch|5|10|233
s.addch|24|0|'x
s.addch|23|79|'x
s.addch|0|0|ACS_HLINE
s.addch|0|1|ACS_ULCORNER|A_BOLD
s.addch|6|0|'\n
s.addch|6|0|'\x01
s.addch|7|0|1
s.shot
s.cells|0|0|4
s.cells|4|0|7
s.insch|1|0|'z
s.insch|'y
s.insch|'x|A_BOLD
s.insch|1|1|"w|A_BOLD
s.insch|1|1|'é
s.insch|'ab
s.insch|40|0|'a
s.delch
s.delch|1|3
s.delch|1|80
s.delch|2|2
s.shot
s.echochar|'q
s.echochar|'r|A_BOLD
s.echochar|'é
s.echochar|'漢
s.getyx
s.move|5|5
s.getyx
s.move|24|0
s.move|0|-1
s.getyx
unctrl|1
unctrl|'a
unctrl|127
unctrl|255
unctrl|'é
unctrl|"\xe9
unctrl|-1
unctrl|'ab
keyname|65
keyname|1
keyname|KEY_UP
keyname|KEY_F1
keyname|-1
keyname|99999
keyname|200
endwin
= Strings with limits
s=initscr
s.addnstr|'abcdef|3
s.addnstr|1|0|'abcdef|3
s.addnstr|2|0|'abcdef|3|A_BOLD
s.addnstr|'xyz|2|A_REVERSE
s.addnstr|"bytes|3
s.addnstr|3|0|"bytes|-1
s.addnstr|5|0|'text|-1
s.addnstr|6|0|'漢字é|2
s.addnstr|40|0|'x|1
s.addnstr|7|1
s.insstr|0|0|'>>
s.insstr|0|1|"-|A_BOLD
s.insstr|'漢
s.insstr|30|0|'x
s.insstr|30|0|"x
s.insnstr|1|0|'12345|2
s.insnstr|1|0|"6789|2
s.insnstr|1|0|"6789|2|A_BOLD
s.insnstr|'uvw|1
s.insnstr|'uvw|1|A_BOLD
s.insnstr|50|0|'x|1
s.insnstr|50|0|"x|1
s.shot
s.cells|0|0|8
s.cells|1|0|8
s.instr
s.instr|0|0|3
s.instr|0|0
s.instr|2
s.instr|-1
s.instr|0|0|-1
s.instr|0|0|2000
s.instr|30|0
s.instr|6|0|4
endwin
= Lines and boxes
s=initscr
w=newwin|5|10|2|3
w.border
w.shot
w.getbegyx
w.getmaxyx
w.border|'l|'r|'t|'b|'1|'2|'3|'4
w.shot
w.border|0|0|'-|'-
w.shot
w.box
w.box|'!|'-
w.shot
w.box|"!|45
w.erase
w.hline|'-|4
w.hline|1|1|'=|4
w.hline|2|1|"=|4|A_BOLD
w.hline|3|0|0|3
w.hline|9|1|'=|4
w.vline|'!|2
w.vline|1|8|'!|2
w.vline|1|9|'!|9|A_BOLD
w.vline|9|1|'=|4
w.hline|'漢|2
w.shot
w.cells|2|0|6
w.cells|3|0|4
rectangle|@s|8|10|12|20
s.shot
s.cells|8|10|3
rectangle|@s|20|10|30|20
del|w
endwin
= Attributes
s=initscr
s.attron|A_BOLD
s.addstr|'a
s.attron|A_REVERSE
s.addstr|'b
s.attroff|A_BOLD
s.addstr|'c
s.attrset|A_UNDERLINE
s.addstr|'d
s.standout
s.addstr|'e
s.standend
s.addstr|'f
s.attrset|A_ITALIC
s.addstr|'g|0
s.addstr|'h
s.attrset|0
s.cells|0|0|8
s.chgat|0|0|2|A_DIM
s.cells|0|0|8
s.chgat|0|5|A_BOLD
s.cells|0|0|9
s.move|0|1
s.chgat|1|A_REVERSE
s.chgat|A_BLINK
s.getyx
s.cells|0|0|9
s.chgat|40|0|1|A_BOLD
s.bkgd|'.
s.getbkgd
s.cells|0|6|4
s.bkgd|'-|A_BOLD
s.cells|0|6|4
s.bkgd|'漢
s.bkgdset|' |A_REVERSE
s.bkgdset|'ab
s.getbkgd
s.addch|1|0|'x
s.cells|1|0|2
termattrs
endwin
= Erasing and moving lines
s=initscr
w=newwin|5|12|0|0
w.addstr|0|0|'line 0
w.addstr|1|0|'line 1
w.addstr|2|0|'line 2
w.addstr|3|0|'line 3
w.addstr|4|0|'line 4
w.move|1|0
w.deleteln
w.shot
w.insertln
w.shot
w.insdelln|2
w.shot
w.insdelln|-1
w.shot
w.move|0|3
w.clrtoeol
w.shot
w.scroll
w.scrollok|1
w.scroll
w.shot
w.scroll|-2
w.shot
w.setscrreg|1|3
w.scroll|1
w.shot
w.setscrreg|3|1
w.setscrreg|0|9
w.setscrreg|0|4
w.addstr|4|10|'scrolls
w.shot
w.move|2|1
w.clrtobot
w.shot
w.erase
w.shot
w.addstr|'x
w.clear
w.shot
w.idcok|0
w.idlok|1
w.immedok|0
w.leaveok|1
w.leaveok|0
w.clearok|1
w.notimeout|1
w.redrawwin
w.redrawln|0|2
w.redrawln|-1|2
w.syncok|1
w.syncup
w.syncdown
w.cursyncup
w.refresh
w.noutrefresh
doupdate
w.refresh|0|0|0|0|1|1
w.noutrefresh|0|0|0|0|1|1
del|w
endwin
= Windows in windows
s=initscr
w=newwin|6|20|1|1
d=w.derwin|3|5|1|2
d.getbegyx
d.getparyx
d.getmaxyx
d.addstr|'der
w.shot
e=w.derwin|2|2
e.getmaxyx
f=w.derwin|9|9|9|9
u=w.subwin|2|4|4|4
u.getbegyx
u.getparyx
u.addstr|'sub
w.shot
u.mvderwin|0|0
u.getparyx
u.mvderwin|50|0
v=w.subwin|3|3
v.getmaxyx
v=w.subwin|0|0
x=w.subwin|90|90|1|1
w.getparyx
w.mvwin|3|3
w.getbegyx
w.mvwin|30|3
w.resize|3|8
w.getmaxyx
w.shot
w.resize|0|0
w.enclose|3|3
w.enclose|1|1
w.set_encoding|latin-1
w.encoding
g=w.subwin|1|3|3|3
g.encoding
g.insch|0|0|'é
g.cells|0|0|1
g.insch|'漢
w.set_encoding|é
h=newwin|0|0
h.getmaxyx
h=newwin|0|0|5|70
h.getmaxyx
h.getbegyx
h=newwin|3|3|30|0
h=newwin|-1|3
i=copy|@w
i.getmaxyx
i.shot
i.getbegyx
del|g
del|d
del|e
del|u
del|v
del|w
endwin
= Copies of windows
s=initscr
a=newwin|3|6|0|0
b=newwin|3|6|1|2
a.addstr|0|0|'aaaaa
a.addstr|1|0|'a a a
a.addstr|2|0|'aaaaa
b.addstr|0|0|'bbbbb
b.addstr|1|0|'bbbbb
a.overlay|@b
b.shot
a.overwrite|@b
b.shot
b.erase
a.overwrite|@b|1|0|0|0|1|2
b.shot
b.erase
b.addstr|0|0|'bbbb
a.overlay|@b|1|0|0|0|1|2
b.shot
a.overlay|@b|9|9|0|0|1|2
a.overwrite|@b|0|0|9|9|1|2
c=newwin|2|2|10|10
a.overlay|@c
a.overwrite|@c
endwin
= Pads
s=initscr
p=newpad|30|100
p.getmaxyx
p.addstr|0|0|'in the pad
p.addstr|1|95|'end
p.refresh
p.noutrefresh
p.refresh|0|0|0|0|5|20
p.noutrefresh|0|0|0|0|5|20
p.refresh|0|0|5|20|0|0
p.noutrefresh|0|0|50|20|60|30
p.echochar|'x
q=p.subpad|2|10|0|3
q.shot
r=p.subpad|5|5
r.getmaxyx
r=p.subwin|2|3|1|1
r.getparyx
r=p.subpad|2|3|40|1
t=s.subpad|2|3|4|5
t.getbegyx
p.mvwin|1|1
p.instr|1|90|10
newpad|0|0
o=newpad|-1|5
del|q
del|r
del|p
endwin
= Colors
s=initscr
has_colors
can_change_color
color_pair|1
pair_number|256
pair_content|1
use_default_colors
start_color
get|COLORS
get|COLOR_PAIRS
color_pair|0
color_pair|1
color_pair|5
color_pair|255
color_pair|256
color_pair|-1
pair_number|1280
pair_content|0
pair_content|1
init_pair|1|COLOR_RED|COLOR_BLUE
pair_content|1
init_pair|1|-1|-1
use_default_colors
init_pair|1|-1|-1
pair_content|1
init_pair|2|200|100
pair_content|2
init_pair|2|256|1
init_pair|2|1|999
init_pair|0|1|1
init_pair|99999|1|1
init_pair|-1|1|1
pair_content|99999
pair_content|-1
init_pair|300|3|4
pair_content|300
color_content|0
color_content|1
color_content|256
color_content|-1
init_color|20|100|200|300
color_content|20
init_color|20|1001|0|0
init_color|20|0|-1|0
init_color|20|0|0|1500
init_color|256|0|0|0
init_color|-1|0|0|0
s.addstr|0|0|'red|256+A_BOLD
s.addch|1|0|'x|512
s.cells|0|0|4
s.cells|1|0|2
s.chgat|0|0|1|512
s.cells|0|0|2
s.bkgd|' |256
s.cells|5|0|1
endwin
= No colors (vt100)
s=initscr
termname
longname
has_colors
can_change_color
start_color
get|COLORS
get|COLOR_PAIRS
color_pair|0
init_pair|1|1|1
color_content|0
curs_set|0
has_ic
has_il
has_key|KEY_UP
has_key|KEY_F12
flash
beep
s.addch|ACS_HLINE
s.cells|0|0|1
endwin
= A terminal without anything (dumb)
s=initscr
get|LINES
get|COLS
termname
longname
has_colors
start_color
curs_set|1
has_ic
s.addstr|1|2|'text
s.shot
s.refresh
flash
beep
endwin
= Modes
s=initscr
cbreak
cbreak|0
nocbreak
echo
echo|0
noecho
nl
nl|0
nonl
raw
raw|0
noraw
qiflush
qiflush|0
noqiflush
meta|1
intrflush|1
halfdelay|5
halfdelay|0
nocbreak
curs_set|0
curs_set|1
curs_set|2
curs_set|9
curs_set|-1
savetty
resetty
def_prog_mode
def_shell_mode
reset_prog_mode
reset_shell_mode
baudrate
erasechar
killchar
termname
longname
has_ic
has_il
has_key|KEY_UP
has_key|KEY_F1
has_key|KEY_SHELP
has_key|65
typeahead|0
typeahead|-1
napms|1
delay_output|1
flushinp
beep
flash
getsyx
s.move|3|4
s.refresh
getsyx
setsyx|5|6
getsyx
setsyx|-1|-1
getsyx
get_escdelay
set_escdelay|30
get_escdelay
get_tabsize
set_tabsize|3
get_tabsize
s.addstr|0|0|'\tx
s.shot
putp|"\x07
setupterm|'no-such-terminal
endwin
= The size
s=initscr
is_term_resized|24|80
is_term_resized|30|80
resizeterm|30|90
get|LINES
get|COLS
s.getmaxyx
is_term_resized|30|90
resize_term|20|70
get|LINES
get|COLS
s.getmaxyx
update_lines_cols
s.resize|10|10
s.getmaxyx
resizeterm|0|0
resizeterm|-1|5
endwin
= Keys
s=initscr
cbreak
noecho
s.keypad|1
type|ab\r
s.getch
s.getkey
s.getch
type|\x1b[A\x1bOB\x1bOP\x1b[15~
s.getch
s.getkey
s.getkey
s.getch
type|é漢q
s.getch
s.getch
s.get_wch
s.get_wch
type|\x1bOA
s.get_wch
type|\xe9
s.getkey
type|x
s.getch|3|3
s.getyx
type|y
s.getkey|4|4
type|z
s.get_wch|5|5
s.getyx
s.nodelay|1
s.getch
s.getkey
s.get_wch
s.nodelay|0
s.timeout|20
s.getch
s.timeout|-1
ungetch|'a
ungetch|KEY_LEFT
ungetch|"b
ungetch|'é
ungetch|'ab
s.getch
s.getch
s.getch
unget_wch|'漢
unget_wch|233
unget_wch|'ab
unget_wch|'
unget_wch|"a
unget_wch|4294967296
s.get_wch
s.get_wch
s.keypad|0
type|\x1b[A
s.getch
s.getch
s.getch
s.nodelay|1
type|pq
napms|50
flushinp
s.getch
halfdelay|1
s.nodelay|0
s.getch
endwin
= Reading strings
s=initscr
echo
type|hello\n
s.getstr
type|limited\n
s.getstr|3
type|at place\n
s.getstr|5|5
s.shot
type|both\n
s.getstr|6|6|2
s.getstr|-1
s.getstr|1|1|-1
type|\n
s.getstr
type|\n
s.getstr|50|1
type|abc\x7f\x7fd\n
s.getstr
type|é\n
s.getstr
noecho
type|unseen\n
s.getstr|10|0
s.shot
endwin
= The mouse
s=initscr
mousemask|ALL_MOUSE_EVENTS
mousemask|BUTTON1_PRESSED
mouseinterval|10
mouseinterval|-1
getmouse
ungetmouse|0|5|6|0|BUTTON1_PRESSED
s.keypad|1
s.getch
getmouse
getmouse
ungetmouse|3|5|6|7|BUTTON1_PRESSED
getmouse
mousemask|ALL_MOUSE_EVENTS+REPORT_MOUSE_POSITION
type|\x1b[<0;10;5M
s.getch
getmouse
type|\x1b[<0;10;5m
s.getch
getmouse
mousemask|0
endwin
= Panels
s=initscr
top_panel
bottom_panel
w1=newwin|3|5|0|0
w2=newwin|3|5|1|1
w3=newwin|3|5|2|2
p1=new_panel|@w1
p2=new_panel|@w2
p3=new_panel|@w3
top_panel
bottom_panel
p1.above
p1.below
p3.above
p3.below
p2.window
p1.top
top_panel
bottom_panel
p1.bottom
bottom_panel
p2.hidden
p2.hide
p2.hidden
p2.above
p1.above
p2.hide
p2.show
p2.hidden
top_panel
p2.show
p2.move|5|6
w2.getbegyx
p2.move|50|6
p2.move|-1|6
p2.userptr
w4=newwin|2|2|3|3
p2.replace|@w4
p2.window
update_panels
doupdate
del|p3
top_panel
del|p2
del|p1
top_panel
endwin
= Editing
s=initscr
w=newwin|3|10|2|2
t=textbox|@w
t.lastcmd
t.do_command|97
t.do_command|98
t.do_command|99
t.lastcmd
w.getyx
t.do_command|2
t.do_command|120
w.shot
t.do_command|1
w.getyx
t.do_command|5
w.getyx
t.do_command|10
t.do_command|100
t.do_command|KEY_UP
w.getyx
t.do_command|14
w.getyx
t.do_command|KEY_LEFT
t.do_command|KEY_LEFT
w.getyx
t.do_command|KEY_RIGHT
t.do_command|6
w.getyx
t.do_command|8
w.shot
t.do_command|KEY_BACKSPACE
t.do_command|127
w.shot
t.do_command|15
w.shot
t.do_command|1
t.do_command|11
w.shot
t.do_command|11
w.shot
t.do_command|4
t.do_command|12
t.do_command|16
t.do_command|7
t.do_command|200
t.gather
w.erase
w.move|0|0
type|one two\rthree\x07
t.edit
type|\x01\x04X\x07
t.edit
t.stripspaces|0
t.gather
t.do_command|5
w.getyx
t.do_command|10
t.do_command|2
w.getyx
t.stripspaces|1
w.move|2|0
type|0123456789abc\x07
t.edit
w.getyx
t.insert_mode|1
w.move|0|0
type|<<\x07
t.edit
w.getyx
w.move|1|0
type|ab cd ef gh ij\x07
t.edit
del|t
o=newwin|1|5|0|0
t=textbox|@o|1
type|abcdefg\r
t.edit
o.getyx
type|\x02\x02Z\r
t.edit
o.shot
endwin
= The wrapper
type|k
wrap
type|k
wrap|failed
isendwin
= The variables
get|A_BOLD
s=initscr
get|ACS_ULCORNER
get|ACS_LLCORNER
get|ACS_URCORNER
get|ACS_LRCORNER
get|ACS_LTEE
get|ACS_RTEE
get|ACS_BTEE
get|ACS_TTEE
get|ACS_HLINE
get|ACS_VLINE
get|ACS_PLUS
get|ACS_S1
get|ACS_S3
get|ACS_S7
get|ACS_S9
get|ACS_DIAMOND
get|ACS_CKBOARD
get|ACS_DEGREE
get|ACS_PLMINUS
get|ACS_BULLET
get|ACS_LARROW
get|ACS_RARROW
get|ACS_DARROW
get|ACS_UARROW
get|ACS_BOARD
get|ACS_LANTERN
get|ACS_BLOCK
get|ACS_LEQUAL
get|ACS_GEQUAL
get|ACS_PI
get|ACS_NEQUAL
get|ACS_STERLING
get|ACS_BSSB
get|ACS_SSBB
get|ACS_BBSS
get|ACS_SBBS
get|ACS_SBSS
get|ACS_SSSB
get|ACS_SSBS
get|ACS_BSSS
get|ACS_BSBS
get|ACS_SBSB
get|ACS_SSSS
endwin
= ASCII
ascii|isalnum
ascii|isalpha
ascii|isascii
ascii|isblank
ascii|iscntrl
ascii|isctrl
ascii|isdigit
ascii|isgraph
ascii|islower
ascii|ismeta
ascii|isprint
ascii|ispunct
ascii|isspace
ascii|isupper
ascii|isxdigit
ascii|ascii
ascii|ctrl
ascii|alt
ascii|unctrl
= ASCII with texts
ascii_text|isalnum|a
ascii_text|isalnum|Z
ascii_text|isalnum|5
ascii_text|isalnum| 
ascii_text|isalnum|\x01
ascii_text|isalnum|\x7f
ascii_text|isalnum|é
ascii_text|isalnum|€
ascii_text|isalnum|😀
ascii_text|isalpha|a
ascii_text|isalpha|Z
ascii_text|isalpha|5
ascii_text|isalpha| 
ascii_text|isalpha|\x01
ascii_text|isalpha|\x7f
ascii_text|isalpha|é
ascii_text|isalpha|€
ascii_text|isalpha|😀
ascii_text|isascii|a
ascii_text|isascii|Z
ascii_text|isascii|5
ascii_text|isascii| 
ascii_text|isascii|\x01
ascii_text|isascii|\x7f
ascii_text|isascii|é
ascii_text|isascii|€
ascii_text|isascii|😀
ascii_text|isblank|a
ascii_text|isblank|Z
ascii_text|isblank|5
ascii_text|isblank| 
ascii_text|isblank|\x01
ascii_text|isblank|\x7f
ascii_text|isblank|é
ascii_text|isblank|€
ascii_text|isblank|😀
ascii_text|iscntrl|a
ascii_text|iscntrl|Z
ascii_text|iscntrl|5
ascii_text|iscntrl| 
ascii_text|iscntrl|\x01
ascii_text|iscntrl|\x7f
ascii_text|iscntrl|é
ascii_text|iscntrl|€
ascii_text|iscntrl|😀
ascii_text|isctrl|a
ascii_text|isctrl|Z
ascii_text|isctrl|5
ascii_text|isctrl| 
ascii_text|isctrl|\x01
ascii_text|isctrl|\x7f
ascii_text|isctrl|é
ascii_text|isctrl|€
ascii_text|isctrl|😀
ascii_text|isdigit|a
ascii_text|isdigit|Z
ascii_text|isdigit|5
ascii_text|isdigit| 
ascii_text|isdigit|\x01
ascii_text|isdigit|\x7f
ascii_text|isdigit|é
ascii_text|isdigit|€
ascii_text|isdigit|😀
ascii_text|isgraph|a
ascii_text|isgraph|Z
ascii_text|isgraph|5
ascii_text|isgraph| 
ascii_text|isgraph|\x01
ascii_text|isgraph|\x7f
ascii_text|isgraph|é
ascii_text|isgraph|€
ascii_text|isgraph|😀
ascii_text|islower|a
ascii_text|islower|Z
ascii_text|islower|5
ascii_text|islower| 
ascii_text|islower|\x01
ascii_text|islower|\x7f
ascii_text|islower|é
ascii_text|islower|€
ascii_text|islower|😀
ascii_text|ismeta|a
ascii_text|ismeta|Z
ascii_text|ismeta|5
ascii_text|ismeta| 
ascii_text|ismeta|\x01
ascii_text|ismeta|\x7f
ascii_text|ismeta|é
ascii_text|ismeta|€
ascii_text|ismeta|😀
ascii_text|isprint|a
ascii_text|isprint|Z
ascii_text|isprint|5
ascii_text|isprint| 
ascii_text|isprint|\x01
ascii_text|isprint|\x7f
ascii_text|isprint|é
ascii_text|isprint|€
ascii_text|isprint|😀
ascii_text|ispunct|a
ascii_text|ispunct|Z
ascii_text|ispunct|5
ascii_text|ispunct| 
ascii_text|ispunct|\x01
ascii_text|ispunct|\x7f
ascii_text|ispunct|é
ascii_text|ispunct|€
ascii_text|ispunct|😀
ascii_text|isspace|a
ascii_text|isspace|Z
ascii_text|isspace|5
ascii_text|isspace| 
ascii_text|isspace|\x01
ascii_text|isspace|\x7f
ascii_text|isspace|é
ascii_text|isspace|€
ascii_text|isspace|😀
ascii_text|isupper|a
ascii_text|isupper|Z
ascii_text|isupper|5
ascii_text|isupper| 
ascii_text|isupper|\x01
ascii_text|isupper|\x7f
ascii_text|isupper|é
ascii_text|isupper|€
ascii_text|isupper|😀
ascii_text|isxdigit|a
ascii_text|isxdigit|Z
ascii_text|isxdigit|5
ascii_text|isxdigit| 
ascii_text|isxdigit|\x01
ascii_text|isxdigit|\x7f
ascii_text|isxdigit|é
ascii_text|isxdigit|€
ascii_text|isxdigit|😀
ascii_text|ascii|a
ascii_text|ascii|Z
ascii_text|ascii|5
ascii_text|ascii| 
ascii_text|ascii|\x01
ascii_text|ascii|\x7f
ascii_text|ascii|é
ascii_text|ascii|€
ascii_text|ascii|😀
ascii_text|ctrl|a
ascii_text|ctrl|Z
ascii_text|ctrl|5
ascii_text|ctrl| 
ascii_text|ctrl|\x01
ascii_text|ctrl|\x7f
ascii_text|ctrl|é
ascii_text|ctrl|€
ascii_text|ctrl|😀
ascii_text|alt|a
ascii_text|alt|Z
ascii_text|alt|5
ascii_text|alt| 
ascii_text|alt|\x01
ascii_text|alt|\x7f
ascii_text|alt|é
ascii_text|alt|€
ascii_text|alt|😀
ascii_text|unctrl|a
ascii_text|unctrl|Z
ascii_text|unctrl|5
ascii_text|unctrl| 
ascii_text|unctrl|\x01
ascii_text|unctrl|\x7f
ascii_text|unctrl|é
ascii_text|unctrl|€
ascii_text|unctrl|😀
ascii_text|isalpha|
ascii_text|ctrl|ab
ascii_text|unctrl|éé
ascii_text|ascii|
= The emulation of has_key before the start
has_key_emulated|KEY_UP
= The emulation of has_key
setupterm
has_key_emulated|KEY_UP
has_keys
= The emulation of has_key in a small terminal (vt100)
setupterm
has_key_emulated|KEY_UP
has_keys
'''


def numbers(cmd, curses):
    """the constants that are known before initscr() as numbers"""
    verb, *args = cmd.split('|')
    if verb.split('=')[-1] in ('type', 'get', 'ascii', 'ascii_text', 'wrap'):
        return cmd
    for i, a in enumerate(args):
        if a[:1].isalpha():
            args[i] = '+'.join(str(getattr(curses, x, x))
                               for x in a.split('+'))
            if args[i].count('+'):
                args[i] = str(eval(args[i]))
    return '|'.join([verb, *args])


def main():
    import curses
    show = '-v' in sys.argv
    quote = netscript.quote
    body = []
    with tempfile.TemporaryDirectory() as tmp:
        files = []
        for t in TERMS:
            with open(os.path.join(DB, t[0], t), 'rb') as f:
                data = f.read()
            os.makedirs(os.path.join(tmp, t[0]), exist_ok=True)
            with open(os.path.join(tmp, t[0], t), 'wb') as f:
                f.write(data)
            files.append("  (C: %s;\n    R: %s)" % (quote(t), quote(
                data.decode('utf-8', 'surrogateescape'))))
        for title, cmds in netscript.scripts(SCRIPT):
            term = re.search(r'\((\S+)\)$', title)
            cmds = [numbers(c, curses) for c in cmds]
            res = script(cmds, term[1] if term else TERMS[0], tmp)
            body.append("  (C: ''; R: %s)" % quote(title))
            if show:
                print('=', title)
            for c, r in zip(cmds, res, strict=True):
                if show:
                    print(c, '=>', r)
                body.append('  (C: %s;\n    R: %s)' % (quote(c), quote(r)))
    path = os.path.join(netscript.UNITS, 'Curses', 'curses_goldens.inc')
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/curses_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  TERMINFO: array[0..%d] of TKitStep = (\n%s);\n' % (
            len(files) - 1, ',\n'.join(files)))
        f.write('  STEPS: array[0..%d] of TKitStep = (\n' % (len(body) - 1))
        f.write(',\n'.join(body) + ');\n')
    print(len(body), 'steps')


if __name__ == '__main__':
    main()
