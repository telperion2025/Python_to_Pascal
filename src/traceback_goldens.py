"""Generate units/fpc/Traceback/traceback_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/traceback_goldens.py

The exceptions come from the small programs below, which run here. Each one
becomes a step with all that traceback reads from the exception, as JSON,
and the test builds its exception from that.

    file|NAME|CONTENT      writes a file in a new directory, whose name is
                           <dir> in the steps and answers
    exc|JSON               the exception for the next steps
    format, format|OPTION=VALUE...   format_exception(), or a
                           TracebackException with options
    only                   format_exception_only()
    te                     the attributes of the TracebackException
    tb|LIMIT               format_tb()
    limit|N                sys.tracebacklimit
    eq|JSON|JSON           whether two exceptions have the same summary
    frame|JSON...          a StackSummary of these frames: repr, line, text
    lev|A|B|MAX            _levenshtein_distance()
    anchors|TEXT           _extract_caret_anchors_from_line_segment()
    width|TEXT|N           _display_width()
    builtins|NAME...       the names in builtins, for suggestions"""

import builtins
import json
import os
import re
import shutil
import sys
import tempfile
import textwrap
import types

import netscript

linecache = netscript.module('linecache')
traceback = netscript.module('traceback')
traceback.linecache = linecache

BUILTINS = sorted(dir(builtins))


def frames(tb, names):
    r = []
    for f, (line, end, col, endcol) in \
            traceback._walk_tb_with_full_positions(tb):
        f = f.f_code.co_filename, line, f.f_code.co_name, end, col, endcol, {
            k: repr(v) for k, v in f.f_locals.items()
            if names}
        r.append(f)
    return r


def hints(e):
    if isinstance(e, ImportError):
        if e.name_from is not None:
            return {'kind': 'import', 'wrong': e.name_from,
                    'names': dir(sys.modules[e.name])}
    elif isinstance(e, AttributeError):
        if isinstance(e.name, str):
            return {'kind': 'attribute', 'wrong': e.name,
                    'names': [n for n in dir(e.obj) if n[:2] != '__']}
    elif isinstance(e, NameError) and e.name is not None:
        r = {'kind': 'name', 'wrong': e.name, 'names': [], 'self': False,
             'module': e.name in sys.stdlib_module_names}
        tb = e.__traceback__
        if tb:
            while tb.tb_next:
                tb = tb.tb_next
            f = tb.tb_frame
            r['names'] = [*f.f_locals, *(n for n in f.f_globals
                                         if n[:2] != '__')]
            r['self'] = 'self' in f.f_locals and \
                hasattr(f.f_locals['self'], e.name)
        return r


def fixed(text):
    """without addresses"""
    return re.sub('0x[0-9a-f]{6,}', '0x1234', text)


def describe(top, names=False):
    """all that traceback reads from an exception"""
    todo, ids = [top], {id(top): 0}

    def number(e):
        if e is None:
            return None
        if id(e) not in ids:
            ids[id(e)] = len(todo)
            todo.append(e)
        return ids[id(e)]

    r = []
    for e in todo:
        t = type(e)
        name = t.__qualname__
        if t.__module__ not in ('builtins', '__main__'):
            name = t.__module__ + '.' + name
        d = {'type': name, 'text': traceback._safe_string(e, 'exception'),
             'stack': frames(e.__traceback__, names)}
        if e.__cause__ is not None:
            d['cause'] = number(e.__cause__)
        if e.__context__ is not None:
            d['context'] = number(e.__context__)
        if e.__suppress_context__:
            d['suppress'] = True
        notes = getattr(e, '__notes__', None)
        if isinstance(notes, (list, tuple)):
            d['notes'] = [str(n) for n in notes]
        elif notes is not None:
            d['notes_repr'] = repr(notes)
        if isinstance(e, BaseExceptionGroup):
            d['group'] = [number(x) for x in e.exceptions]
        if isinstance(e, SyntaxError):
            d['syntax'] = [e.filename, e.lineno, e.end_lineno, e.offset,
                           e.end_offset, e.text, e.msg]
        h = hints(e)
        if h:
            d['hint'] = h
        r.append(d)
    return r


def frame(d):
    file, line, name, end, col, endcol, names = d
    f = traceback.FrameSummary(file, line, name, lookup_line=False,
                               end_lineno=end, colno=col, end_colno=endcol)
    f.locals = names or None
    return f


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.dir = tempfile.mkdtemp()
        self.known = {}
        self.exc = None
        self.end()

    def end(self):
        shutil.rmtree(self.dir)
        os.mkdir(self.dir)
        linecache.clearcache()
        return ''

    def run(self, line):
        return fixed(super().run(line)).replace(self.dir, '<dir>')

    def do_builtins(self, *names):
        return ''

    def do_file(self, name, content=''):
        with open(os.path.join(self.dir, name), 'w', newline='') as f:
            f.write(content)
        return ''

    def do_exc(self, text):
        self.exc = self.known[text]
        return type(self.exc).__name__

    def te(self, options):
        o = dict(x.split('=') for x in options)
        o = {k: int(v) for k, v in o.items()}
        chain = o.pop('chain', 1)
        return traceback.TracebackException.from_exception(
            self.exc, **o), chain

    def do_format(self, *options):
        if not options:
            return ''.join(traceback.format_exception(self.exc))
        te, chain = self.te(options)
        return ''.join(te.format(chain=chain))

    def do_list(self):
        return traceback.format_exception(self.exc)

    def do_only(self):
        return traceback.format_exception_only(self.exc)

    def do_te(self):
        t, _ = self.te(())
        r = [str(t), t.__suppress_context__, t.__cause__ is not None,
             t.__context__ is not None, len(t.stack),
             -1 if t.exceptions is None else len(t.exceptions)]
        if isinstance(self.exc, SyntaxError):
            r += [t.filename or '', t.lineno, t.end_lineno, t.text or '',
                  t.offset, t.end_offset, t.msg or '']
        return '/'.join(map(str, r))

    def do_tb(self, limit=None):
        return ''.join(traceback.format_tb(
            self.exc.__traceback__, limit and int(limit)))

    def do_limit(self, n=None):
        if n:
            sys.tracebacklimit = int(n)
        else:
            del sys.tracebacklimit
        return ''

    def do_eq(self, a, b):
        a, b = (traceback.TracebackException.from_exception(self.known[x])
                for x in (a, b))
        return a == b

    def do_frame(self, *texts):
        s = []
        for t in texts:
            d = json.loads(t)
            d[0] = d[0].replace('<dir>', self.dir)
            s.append(frame(d))
        s = traceback.StackSummary.from_list(s)
        return '\n'.join([repr(f) + ' ' + repr(f.line or '') for f in s] +
                         [repr(f == g) for f in s for g in s] +
                         s.format())

    def do_lev(self, a, b, most):
        return traceback._levenshtein_distance(a, b, int(most))

    def do_anchors(self, text=''):
        try:
            a = traceback._extract_caret_anchors_from_line_segment(text)
        except Exception as e:
            return None
        return a and '%d %d' % a[:2]

    def do_width(self, text, n):
        return traceback._display_width(text, int(n))


def esc(s):
    return s.replace('\\', '\\\\').replace('\n', '\\n').replace(
        '\r', '\\r').replace('|', '\\p')


# ---- the programs ----

PROGRAMS = r'''
=== nested
def inner(x):
    return x / 0

def outer(a,
          b):
    return inner(a) + b

value = outer(1, 2)
=== empty message
raise ValueError
=== message with lines
raise KeyError('a\nb')
=== text with lines
raise RuntimeError('one\n\ntwo\n')
=== operators
a = [1, 2]
def f(i):
    if i == 0: return a[0] + 'x'
    if i == 1: return (a[0]  //  0)
    if i == 2: return a[5]
    if i == 3: return a[0][1]
    if i == 4: return a [ 5 ] 
    if i == 5: return  1 + (2 * (3 ** 'x')) + 4
    if i == 6: return a[0] @ a[1] ; x = 1
    if i == 7: return {'a': {'b': None}}['a']['b']['c']
    if i == 8: return a[0](1)(2)
    if i == 9: return a.x.y
def g(i):
    try:
        f(i)
    except Exception as e:
        try:
            if i < 9:
                g(i + 1)
        except Exception as e2:
            raise e2
        raise
g(0)
=== several lines
x = [
    1,
    2 +
    3 / 0,
]
=== call over lines
def f(*a):
    raise TypeError('no')
r = 1 + f(
    1,
    2)
=== wide characters
漢字 = 0
def ｆ(é):
    return 漢字 + é / 漢字 + '😀'
print("漢字é", ｆ('漢') + 1, "字")
=== wide index
d = {'漢字': {}}
print("ｗ", d['漢字']['é漢'] , 1)
=== tabs and spaces
if 1:
	if 2:
		 x = 1 / 0  	
=== whole line
def f():
    raise KeyError(1)
f()
=== recursion 3
def f(n):
    if n: f(n - 1)
    else: raise ValueError(n)
f(3)
=== recursion 4
def f(n):
    if n: f(n - 1)
    else: raise ValueError(n)
f(4)
=== recursion 9
def f(n):
    if n: return f(n - 1)
    raise ValueError(n)
def g(): f(5); f(1)
try: g()
except ValueError: f(9)
=== two functions in turn
def a(n):
    b(n)
def b(n):
    if n: a(n - 1)
    1 / 0
a(3)
=== recursion at the end
def f(n):
    if not n: return
    f(n - 1) if n > 1 else int('x')
f(6)
=== cause
def f():
    try:
        {}['a']
    except KeyError as e:
        raise ValueError('bad') from e
f()
=== context
try:
    try:
        1 / 0
    except ZeroDivisionError:
        [][1]
except IndexError:
    int('z')
=== from None
try:
    1 / 0
except ZeroDivisionError:
    raise ValueError('quiet') from None
=== cause and context
try:
    1 / 0
except ZeroDivisionError:
    raise ValueError('both') from OSError(2, 'No such file', 'x')
=== cause of a cause
try:
    try:
        raise A
    except NameError as e:
        raise ValueError('one') from e
except ValueError as e:
    try:
        e.x
    except AttributeError as f:
        raise RuntimeError('two') from f
=== cycle
a = ValueError('a')
b = ValueError('b')
a.__cause__ = b
b.__cause__ = a
b.__context__ = a
raise a
=== own cause
a = ValueError('self')
a.__cause__ = a
a.__context__ = KeyError('k')
raise a
=== cycle of contexts
a = ValueError('a'); b = KeyError('b'); c = OSError('c')
a.__context__ = b; b.__context__ = c; c.__context__ = b
raise a
=== notes
e = ValueError('noted')
e.add_note('first')
e.add_note('')
e.add_note('two\nlines\n')
e.add_note('漢字')
raise e
=== notes that are a text
e = ValueError('noted')
e.__notes__ = 'it\'s'
raise e
=== notes that are a number
e = ValueError()
e.__notes__ = 42
raise e
=== notes of other types
e = ValueError('x')
e.__notes__ = [1, None, 'three']
raise e
=== no notes
e = ValueError('x')
e.__notes__ = []
raise e
=== classes
class A(Exception):
    class B(ValueError): pass
def f():
    class C(A.B):
        def __str__(self): return 1 / 0
    raise C
try: f()
except Exception:
    try: raise A.B('b')
    except Exception: raise A
=== other modules
class E(Exception): pass
E.__module__ = 'some.module'
raise E('from there')
=== system exit
raise SystemExit(3)
=== group
def f():
    raise ExceptionGroup('two', [ValueError(1), TypeError('t')])
f()
=== group with stacks
def get(f):
    try: f()
    except Exception as e: return e
def sub(): raise ExceptionGroup('inner', [get(lambda: 1 / 0), OSError('o')])
raise ExceptionGroup('outer', [get(lambda: {}['k']), get(sub), get(lambda: int('q'))])
=== group with notes
a = ValueError('a'); a.add_note('note\nof a')
g = ExceptionGroup('g', [a, KeyError('b')])
g.add_note('note of g'); g.add_note('more\n')
raise g
=== group with cause
def get(f):
    try: f()
    except Exception as e: return e
def c():
    try: 1 / 0
    except Exception as e: raise ValueError('v') from e
def d():
    try: c()
    except Exception as e: raise ValueError('w')
try:
    raise ExceptionGroup('first', [get(c), get(d)])
except ExceptionGroup as g:
    raise ExceptionGroup('second', [get(d), KeyError(1)]) from g
=== group as the context
try:
    raise ExceptionGroup('g', [ValueError(1)])
except ExceptionGroup:
    raise KeyError('later')
=== group of 15
raise ExceptionGroup('many', [ValueError(i) for i in range(15)])
=== group of 16
raise ExceptionGroup('many', [ValueError(i) for i in range(16)])
=== group of 20
raise BaseExceptionGroup('many', [KeyboardInterrupt(i) for i in range(20)])
=== deep group
e = ValueError('deep')
for i in range(12): e = ExceptionGroup('level %d' % i, [TypeError(i), e])
raise e
=== deep single group
e = ValueError('deep')
for i in range(4): e = ExceptionGroup('level %d' % i, [e])
raise e
=== same exception twice
e = ValueError('same')
e.__cause__ = KeyError('cause')
raise ExceptionGroup('g', [e, e])
=== group that ends with a chain
def f():
    try: raise ExceptionGroup('x', [ValueError(1), ValueError(2)])
    except Exception: raise KeyError('after')
try: f()
except Exception as e: k = e
raise ExceptionGroup('g', [TypeError('t'), k])
=== group of a split
class G(ExceptionGroup):
    def derive(self, e): return G(self.message, e)
try:
    raise G('eg', [ValueError(1), G('n', [KeyError(2), ValueError(3)])])
except* KeyError as e:
    raise
=== syntax error
compile('x = (1,\n  y z\n', 'f.py', 'exec')
=== syntax error in a line
compile('a = 1\nif a = 2: pass\n', 'f.py', 'exec')
=== syntax error over lines
compile('f(x for x in y,\n 1)\n', '<string>', 'exec')
=== syntax error with tabs
compile('if 1:\n\t\tx\ty = 3\n', 'f.py', 'exec')
=== syntax error with wide characters
compile('漢字 = 漢字 字é 1\n', '漢.py', 'exec')
=== indentation
compile('if 1:\nx = 1\n', 'f.py', 'exec')
=== tab error
compile('if 1:\n        x\n\ty\n', 'f.py', 'exec')
=== unterminated
compile('  \nx = "abc\n', 'f.py', 'exec')
=== null
compile('return\n', 'f.py', 'exec')
=== int
int('12x')
=== syntax error by hand
raise SyntaxError('msg')
=== syntax error without message
raise SyntaxError
=== syntax error with a file
e = SyntaxError('msg'); e.filename = 'f.py'; e.add_note('note')
raise e
=== syntax error without a file
raise SyntaxError('msg', (None, 3, 2, 'a b c\n'))
=== syntax error without offset
raise SyntaxError('msg', ('f', 3, None, '  a b c\n\n'))
=== syntax error without text
raise SyntaxError('msg', ('f', 3, 5, None))
=== syntax error at 0
raise SyntaxError('msg', ('f', 3, 0, 'abc\n'))
=== syntax error at -1
raise SyntaxError('msg', ('f', 3, 1, 'abc\n', 3, -1))
=== syntax error in the indentation
raise SyntaxError('msg', ('f', 3, 2, '    abc\n', 3, 4))
=== syntax error far behind
raise SyntaxError('msg', ('f', 3, 9, 'a\tb\n', 3, 12))
=== syntax error backwards
raise SyntaxError('msg', ('f', 3, 5, 'abcdef', 3, 3))
=== syntax error on other lines
raise SyntaxError('msg', ('f', 3, 3, ' \f abcdef', 5, 0))
=== syntax error with odd spaces
raise SyntaxError('msg', ('f', 3, 6, 'a\x0b\u3000\tbcd', 3, 7))
=== syntax error with an empty line
raise SyntaxError('', ('', 3, 1, '', 3, 1))
=== name from locals
def f():
    counter = 1; count = 2
    return coutner
f()
=== name from globals
some_value = 1
def f(): return som_value
f()
=== name from builtins
prnt('x')
=== name with other case
value = 1
VALUE
=== name of self
class A:
    def __init__(self): self.blech = 1
    def f(self):
        bluch = 2
        return blech
A().f()
=== name of a module
time.sleep(1)
=== name of a module and another
tme = 1
time
=== name like nothing
def f(): return qqqqqqqqqq
f()
=== one letter
a = b = 1
c
=== long name
v = {}
exec('x' * 41, {'x' * 40: 1})
=== long name that is close
xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx = 1
xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxy
=== name in Unicode
größe = 1
GRÖßE
=== unbound
def f():
    print(xy)
    xy = xz = 1
f()
=== name without a traceback
try: undefinedname
except NameError as e: x = e
x.__traceback__ = None
KeyErrr = 1
x.name = 'KeyEror'
raise ValueError('v') from x
=== attribute
class A: blech = blach = bluch = 1
A().bluck
=== attribute with other case
class A: fooBar = 1; foobaz = 1
A.foobar
=== attribute like nothing
class A: x = 1
A().something_else
=== attribute first of equals
class A: abcx = abcy = abcz = 1
A.abcd
=== attribute swapped
class A: noise = more_noise = a = bc = noise2 = 1
A().nosie
=== attribute of a list
[].apend(1)
=== import
from shapes import circl
=== import with other case
from shapes import SQUARE
=== import of nothing
from shapes import unrelated_name
=== import of a missing module
import no_such_module
'''

shapes = types.ModuleType('shapes')
shapes.circle = shapes.square = shapes.triangle = 1
sys.modules['shapes'] = shapes

EXTRA = {
    'nested': ['only', 'tb', 'tb|1', 'tb|2', 'tb|0', 'tb|-1', 'tb|-2',
               'tb|-9', 'tb|9', 'format|limit=1', 'format|limit=-1',
               'format|limit=0', 'format|capture_locals=1',
               'format|lookup_lines=0', 'limit|1', 'format', 'tb', 'tb|2',
               'format|limit=2', 'limit|0', 'format', 'limit|-3', 'format',
               'limit'],
    'recursion 9': ['format|limit=5', 'format|limit=-5',
                    'format|capture_locals=1', 'tb|-4'],
    'cause': ['format|chain=0', 'format|compact=1', 'list'],
    'context': ['format|chain=0', 'format|limit=1'],
    'from None': ['format|chain=0', 'format|compact=1'],
    'cause and context': ['format|compact=1', 'format|compact=0'],
    'group with cause': ['format|chain=0', 'list'],
    'group of 16': ['format|max_group_width=3', 'format|max_group_width=1',
                    'format|max_group_width=16', 'format|max_group_width=0'],
    'deep group': ['format|max_group_depth=2', 'format|max_group_depth=0',
                   'format|max_group_depth=20',
                   'format|max_group_depth=1|max_group_width=1'],
    'classes': ['format|capture_locals=1'],
    'group with stacks': ['format|limit=1', 'format|chain=0'],
}

REST = r'''
= Frames
file|a.py|first\n    second line  \n\n  漢字 + 漢 \nlast
frame|["<dir>/a.py", 1, "f", null, null, null, {}]
frame|["<dir>/a.py", 2, "f", 2, 4, 10, {}]
frame|["<dir>/a.py", 2, "f", 2, 4, 15, {}]
frame|["<dir>/a.py", 2, "f", 2, 4, 17, {}]
frame|["<dir>/a.py", 2, "f", 3, 4, 1, {}]
frame|["<dir>/a.py", 2, "f", 3, 11, 1, {}]
frame|["<dir>/a.py", 2, "f", 2, 11, 5, {}]
frame|["<dir>/a.py", 2, "f", 2, 4, null, {}]
frame|["<dir>/a.py", 2, "f", null, 4, 10, {}]
frame|["<dir>/a.py", 2, "f", 2, 0, 90, {}]
frame|["<dir>/a.py", 3, "f", 3, 0, 1, {}]
frame|["<dir>/a.py", 4, "f", 4, 2, 14, {}]
frame|["<dir>/a.py", 4, "f", 4, 2, 7, {}]
frame|["<dir>/a.py", 4, "f", 4, 3, 13, {}]
frame|["<dir>/a.py", 5, "f", 5, 1, 2, {"b": "2", "a": "'x'", "B": "", "é": "[]", "_": "1"}]
frame|["<dir>/a.py", 99, "f", 99, 1, 2, {}]
frame|["<dir>/a.py", null, "f", null, null, null, {}]
frame|["<dir>/a.py", null, "f", null, null, null, {}]|["<dir>/a.py", null, "f", null, null, null, {}]
frame|["<dir>/none.py", 1, "<module>", 1, 1, 2, {"x": "1"}]
frame|["a", 1, "f", null, null, null, {}]|["a", 1, "g", null, null, null, {}]|["b", 1, "f", null, null, null, {}]|["a", 2, "f", null, null, null, {}]|["a", 1, "f", 1, 2, 3, {}]|["a", 1, "f", null, null, null, {"a": "1"}]
end
= Distances
lev|||0
lev||a|2
lev|a||10
lev|a|a|0
lev|a|A|1
lev|a|b|2
lev|a|b|1
lev|abc|abcde|4
lev|abcde|abc|4
lev|abcde|abc|3
lev|kitten|sitting|20
lev|Apple|Aple|10
lev|Banana|B@n@n@|10
lev|Cherry|Cherry!|10
lev|---0---|------|10
lev|abc|y|10
lev|aa|bb|10
lev|aaaaa|AAAAA|10
lev|wxyz|wXyZ|10
lev|wxyz|wXyZ123|10
lev|Python|Java|20
lev|Java|C#|20
lev|AbstractFoobarManager|abstract_foobar_manager|11
lev|CPython|PyPy|20
lev|CPython|pypy|20
lev|AttributeError|AttributeErrop|2
lev|AttributeError|AttributeErrorTests|10
lev|ABA|AAB|10
lev|größe|GRÖSSE|20
lev|漢字|字漢|20
lev|aéb|aÉb|20
lev|xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaax|yaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaay|50
lev|xaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaax|yaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaay|50
lev|abcdefgh|hgfedcba|6
lev|abcdefgh|hgfedcba|60
end
= Parts of a line
anchors|a + b
anchors|a+b
anchors|a  **  b
anchors|a // b
anchors|a <<b
anchors|(a) + (b)
anchors|(a + b)
anchors|((a) ) + b
anchors|(a) # x\n + b
anchors|a + b * c
anchors|a * b + c
anchors|a - b - c
anchors|a[b]
anchors|a [ b ] 
anchors|a[b][c]
anchors|a[b:c]
anchors|a[b, c]
anchors|a[(b)]
anchors|(a)[(b) ]
anchors|a[b].c
anchors|a.b[c]
anchors|a(b)[c](d)
anchors|a(b)
anchors|a.b
anchors|a
anchors|
anchors|a < b
anchors|a and b
anchors|-a
anchors|a; b
anchors|a = b + c
anchors|return a
anchors|a +
anchors|a[
anchors| a + b
anchors|漢字 + é
anchors|漢字['é漢']
anchors|'漢' % 漢字
anchors|漢字(é) + 漢字(漢)[1]
anchors|"a" "b" % c
anchors|x if y else z + 1
anchors|await a + b
anchors|a\\\n + b
anchors|{'a': 1}['b']
anchors|f'{a}' + f'{b}'
anchors|1 if a else b[c]
anchors|a @ b
anchors|a+(b)
anchors|a +\tb
end
= Widths
width|abc|2
width|abc|9
width|漢字é|1
width|漢字é|2
width|漢字é|3
width|漢字é|9
width|ｆ😀ﾊ한e\xcc\x81|0
width|ｆ😀ﾊ한e\xcc\x81|3
width|ｆ😀ﾊ한e\xcc\x81|9
end
'''


def source(programs):
    """runs the programs, and gives the steps for them"""
    runner = Runner()
    lines = ['= The names', 'builtins|' + '|'.join(BUILTINS)]
    texts = {}
    for number, part in enumerate(programs.split('\n=== ')[1:]):
        title, _, code = part.partition('\n')
        name = os.path.join(runner.dir, 'p%d.py' % number)
        content = code + '\n' if number % 9 else code
        with open(name, 'w') as f:
            f.write(content)
        space = {'__name__': '__main__'}
        try:
            exec(compile(content, name, 'exec'), space)
        except BaseException as e:
            exc = e
        exc.__traceback__ = exc.__traceback__.tb_next
        del space['__builtins__']
        extra = EXTRA.get(title, [])
        text = describe(exc, 'format|capture_locals=1' in extra)
        text = fixed(json.dumps(text, ensure_ascii=False)).replace(
            runner.dir, '<dir>')
        texts[title] = text
        runner.known[text] = exc
        lines += ['= ' + title[0].upper() + title[1:],
                  'file|p%d.py|%s' % (number, esc(content)),
                  'exc|' + esc(text)]
        lines += ['format', 'only', 'te'] + extra + ['end']
    lines.append('= Equality')
    names = ['nested', 'cause', 'notes', 'group', 'syntax error',
             'recursion 3', 'recursion 4', 'from None']
    for a in names:
        for b in names[names.index(a):]:
            lines.append('eq|%s|%s' % (esc(texts[a]), esc(texts[b])))
    lines.append('end')
    return runner, '\n'.join(lines) + REST


if __name__ == '__main__':
    netscript.generate('Traceback', *source(textwrap.dedent(PROGRAMS)))
