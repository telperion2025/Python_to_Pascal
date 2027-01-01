"""Goldens of units/fpc/Tkinter from CPython 3.12 and Tk 8.6.14 on X11.

    xvfb-run -s "-screen 0 1280x1024x24" python3.12 src/tkinter_goldens.py

Reads src/goldens/tkinter_steps.txt and writes
units/fpc/Tkinter/tkinter_steps.inc, a part of test_Tkinter. A line of
tkinter_steps.txt is one of

    %% TITLE            a section: a new root window, and a procedure
    PYTHON              a step; its Pascal is made from the Python
    PYTHON ## PASCAL    a step with its Pascal
    PYTHON ## !         the step is a call of a procedure in Pascal, whose
    PYTHON ## !PASCAL   result is not looked at

This program runs the Python of each step. Traces of Tcl (RECORDER, which
goes into the test too) write down the commands that Tcl gets from
outside. The answer of a step is what the handlers wrote, these commands
and the result. Numbers that differ from run to run are taken out."""

import ast
import os
import re
import sys
import tkinter
from tkinter import *
from tkinter import ttk, messagebox, colorchooser, filedialog, simpledialog
from tkinter.font import Font, nametofont
from tkinter.scrolledtext import ScrolledText
from tkinter.ttk import Style

HERE = os.path.dirname(os.path.abspath(__file__))
STEPS = os.path.join(HERE, 'goldens', 'tkinter_steps.txt')
UNITS = os.path.join(HERE, '..', 'units', 'fpc', 'Tkinter')
STEPS_INC = 'tkinter_steps.inc'
PROGRAMS = ('test_Tkinter', 'src/tkinter_goldens.py')
RECORDER = r'''
set log {}
set quiet 0
set answer yes
proc rec {cmd op} {
  if {!$::quiet && [info level] == 1
      && ![regexp {^(font|image) delete} $cmd]} {lappend ::log $cmd}
}
proc recw {cmd code result op} {
  if {$code == 0 && [string match .* $result]
      && [llength [info commands $result]]} {
    set ::quiet 1
    trace add execution $result enter rec
    set ::quiet 0
  }
}
set dialogs {tk_messageBox tk_chooseColor tk_getOpenFile tk_getSaveFile
  tk_chooseDirectory}
foreach c $dialogs {proc $c args {return $::answer}}
foreach c [concat $dialogs {bell bind bindtags clipboard destroy event
    focus font grab grid image lower option pack place raise selection
    send tk tkwait winfo wm ttk::style ttk::setTheme
    ttk::notebook::enableTraversal tk_setPalette tk_popup trace .}] {
  catch {auto_load $c}
  if {[info commands $c] ne ""} {trace add execution $c enter rec}
}
foreach c {button canvas checkbutton entry frame label labelframe listbox
    menu menubutton message panedwindow radiobutton scale scrollbar
    spinbox text toplevel ttk::button ttk::checkbutton ttk::combobox
    ttk::entry ttk::frame ttk::label ttk::labelframe ttk::menubutton
    ttk::notebook ttk::panedwindow ttk::progressbar ttk::radiobutton
    ttk::scale ttk::scrollbar ttk::separator ttk::sizegrip ttk::spinbox
    ttk::treeview} {
  trace add execution $c enter rec
  trace add execution $c leave recw
}
set log {}
'''

# ---- Recording ----

LOG = []
root = None


def fmt(v):
    """str(), without quotes; '' for an empty string"""
    if v is None:
        return 'None'
    if isinstance(v, (list, tuple)) and not hasattr(v, '_fields'):
        return '(' + ', '.join(map(fmt, v)) + ')'
    if isinstance(v, dict):
        return '{' + ', '.join(f'{k}: {fmt(x)}' for k, x in v.items()) + '}'
    return (repr(v) if isinstance(v, float) else str(v)) or "''"


def normal(s):
    """takes out what differs from run to run, or from Python to Pascal"""
    # names of callbacks: id(func) and the name of the function
    s = re.sub(r"(?<!#)\b\d{4,}[A-Za-z_<]\w*>?", '<cb>', s)
    s = re.sub(r'(?<=-command )\d{12,}', '<cb>', s)
    # in Pascal these three are one class
    s = (s.replace('!_queryinteger', '!querydialog')
         .replace('!_querystring', '!querydialog2')
         .replace('!_queryfloat', '!querydialog3'))
    # ttk.OptionMenu asks for its menu, which the Pascal class keeps
    s = s.replace('.!optionmenu cget -menu; ', '')
    s = re.sub(r'after#\d+', 'after#', s)
    s = re.sub(r'\b0x[0-9a-f]+', '0x', s)
    # the place of a dialog depends on the fonts
    s = re.sub(r'(wm geometry \.!\S+) \+\d+\+\d+', r'\1 +#', s)
    return s.replace('\\', '\\\\').replace('\n', '\\n')


# the handlers of the steps

def cb():
    LOG.append('cb')


def cbargs(*args):
    LOG.append('cbargs ' + fmt(args))


def ret():
    return 'returned'


def ev(event):
    LOG.append(f'ev {event!r} {event.widget}')


def check(text, action):
    LOG.append(f'check {text} {action}')
    return 'x' not in text


def quiet(script):
    root.tk.eval('set quiet 1; ' + script + '; set quiet 0')


TOP = ('foreach w [winfo children .] '
       '{if {[winfo class $w] eq "Toplevel"} {set d $w}}; ')


def press():
    quiet(TOP + '$d.!frame.entry delete 0 end; '
          '$d.!frame.entry insert 0 42; $d.!frame2.!button invoke')


def escape():
    quiet(TOP + '$d.!frame2.!button2 invoke')


def closesimple():
    quiet(TOP + '$d.!frame.!button2 invoke')


def report(kind, value, tb):
    LOG.append('error in a handler: ' + str(value))


def answer(source):
    """runs a step; the text that stands for what it did"""
    LOG.clear()
    result = 'None'
    try:
        try:
            code = compile(source, 'step', 'eval')
        except SyntaxError:
            exec(source, globals())
        else:
            result = fmt(eval(code, globals()))
    except Exception as e:
        name = type(e).__name__
        result = ('!_tkinter.' if name == 'TclError' else '!') + name
        result += ': ' + str(e)
    commands = root.tk.splitlist(root.tk.eval(
        'set quiet 1; set x $log; set log {}; set quiet 0; set x'))
    return (normal('; '.join([*LOG, *commands])) + ' => ' +
            normal(result))


# ---- Pascal ----

HANDLERS = {'cb': '@Cb', 'cbargs': '@CbArgs', 'ret': '@Ret',
            'ev': '@OnEvent', 'check': '@CheckText', 'press': '@Press',
            'escape': '@Escape', 'closesimple': '@CloseSimple'}
RENAMED = {'set': 'SetValue', 'destroy': 'DestroyWidget',
           'register': 'RegisterFunc'}
TYPES = {'Ln': 'Integer', 'It': 'string', 'Im2': 'TPhotoImage',
         'Im3': 'TPhotoImage', 'Im4': 'TPhotoImage'}


def pascal_names():
    """the names in the interfaces of the units, by their lower case"""
    names = {}
    for file in sorted(os.listdir(UNITS)):
        if file.endswith('.pas') and not file.startswith('test'):
            with open(os.path.join(UNITS, file)) as f:
                text = f.read().split('\nimplementation')[0]
            for m in re.finditer(r'(?:function|procedure|property) (\w+)',
                                 text):
                names[m[1].lower()] = m[1]
    return names


NAMES = pascal_names()


def quote(s):
    parts, plain = [], ''
    for c in s:
        if ' ' <= c <= '~':
            plain += "''" if c == "'" else c
            continue
        if plain:
            parts.append(f"'{plain}'")
            plain = ''
        parts += [f'#{b}' if b < 128 else f'#${b:02X}' for b in c.encode()]
    if plain or not parts:
        parts.append(f"'{plain}'")
    return ''.join(parts)


def value(n):
    match n:
        case ast.Constant(value=None):
            return 'TkNone'
        case ast.Constant(value=str(s)):
            return quote(s)
        case ast.Constant(value=v):
            return repr(v)
        case ast.Tuple() | ast.List():
            return 'TkTuple([' + ', '.join(map(value, n.elts)) + '])'
        case ast.UnaryOp():
            return '-' + value(n.operand)
        case ast.Name(id=name) if name in HANDLERS:
            return HANDLERS[name]
    return expression(n)


def class_name(f):
    if isinstance(f, ast.Attribute):
        return 'TkTtk.T' + f.attr
    if f.id in ('Style', 'Font', 'ScrolledText'):
        return 'T' + f.id
    return 'Tkinter.T' + f.id


def method(name):
    if name in RENAMED:
        return RENAMED[name]
    return NAMES.get(name.replace('_', '').lower(), name.capitalize())


def expression(n):
    match n:
        case ast.Name(id=name):
            return name.capitalize()
        case ast.Attribute():
            return expression(n.value) + '.' + method(n.attr)
        case ast.Subscript():
            return f'{expression(n.value)}[{value(n.slice)}]'
        case ast.Call(func=f):
            args = [value(a) for a in n.args]
            if n.keywords:
                args.append('[' + ', '.join(
                    f'{quote(k.arg)}, {value(k.value)}'
                    for k in n.keywords) + ']')
            args = ', '.join(args)
            if isinstance(f, ast.Name) or (isinstance(f.value, ast.Name) and
                                           f.value.id == 'ttk'):
                return f'{class_name(f)}.Create({args})'
            return expression(f) + (f'({args})' if args else '')
    raise ValueError(ast.dump(n))


def statement(source):
    """the Pascal of a step, and True if it is an assignment"""
    n = ast.parse(source).body[0]
    if isinstance(n, ast.Assign):
        return f'{expression(n.targets[0])} := {value(n.value)}', True
    return expression(n.value), False


def wrap(s, indent):
    """lines of a Pascal statement, broken between arguments"""
    words, word = [], ''
    for token in re.findall(r"'(?:[^']|'')*'|[^' ]+|\s", s):
        if token == ' ':
            words.append(word)
            word = ''
        else:
            word += token
    words.append(word)
    lines, line = [], ' ' * indent
    for word in words:
        if len(line) + len(word) + 1 > 78 and line.strip():
            lines.append(line.rstrip())
            line = ' ' * (indent + 2)
        line += word + ' '
    lines.append(line.rstrip())
    return '\n'.join(lines)


def literal(s, indent):
    """a string constant, in parts that fit into a line"""
    parts = []
    while s or not parts:
        size = 72 - indent
        while len(quote(s[:size])) > 75 - indent:
            size -= 1
        parts.append(quote(s[:size]))
        s = s[size:]
    return (' +\n' + ' ' * (indent + 2)).join(parts)


def recorder():
    parts = []
    for line in RECORDER.strip().split('\n'):
        for n in range(0, len(line), 60):
            parts.append(quote(line[n:n + 60]))
        parts[-1] += '#10'
    return ' +\n    '.join(parts)


class Section:
    def __init__(self, title):
        self.title = title
        self.name = 'Test' + re.sub(r'\W', '', title.title())
        self.variables = {}
        self.lines = []

    def add(self, source, pascal, expected):
        call = pascal.startswith('!')
        pascal = pascal.removeprefix('!')
        if pascal:
            assigns = re.match(r'\w+ := ', pascal)
        else:
            pascal, assigns = statement(source)
        if m := re.match(r'(\w+) := (?:([\w.]+)\.Create)?', pascal):
            kind = TYPES.get(m[1]) or m[2] or 'string'
            self.variables[m[1]] = kind
        if not (assigns or call):
            pascal = f'R({pascal})'
        if '=> !' in expected:
            self.lines += ['  try', wrap(pascal + ';', 4), '  except',
                           '    on E: Exception do Err(E);', '  end;']
        else:
            self.lines.append(wrap(pascal + ';', 2))
        source, expected = literal(source, 2), literal(expected, 4)
        line = f'  Step({source}, {expected});'
        if len(line) > 78 or '\n' in line:
            line = f'  Step({source},\n    {expected});'
        self.lines.append(line)

    def text(self):
        result = [f'procedure {self.name};']
        by_type = {}
        for name, kind in self.variables.items():
            by_type.setdefault(kind, []).append(name)
        if by_type:
            result.append('var')
        for kind, names in by_type.items():
            result.append(wrap(', '.join(names) + f': {kind};', 2))
        result += ['begin', f'  Open({quote(self.title)});', *self.lines,
                   'end;']
        return '\n'.join(result)


def main():
    global root
    sections = []
    with open(STEPS) as f:
        for line in f:
            line = line.rstrip('\n')
            if line.startswith('%%'):
                if root is not None:
                    root.destroy()
                sections.append(Section(line[3:]))
                root = Tk()
                root.report_callback_exception = report
                root.tk.eval(RECORDER)
            elif line:
                source, _, pascal = line.partition(' ## ')
                sections[-1].add(source, pascal, answer(source))
    root.destroy()
    path = os.path.join(UNITS, STEPS_INC)
    with open(path, 'w', newline='\n') as f:
        f.write('{ Steps of %s, written by %s from CPython\n' % PROGRAMS +
                f'  {".".join(map(str, sys.version_info[:3]))} and Tk '
                f'{tkinter.Tcl().eval("info patchlevel")}. Do not edit. }}'
                '\n\nconst\n  { writes down the commands that come from '
                'outside of Tcl }\n  Recorder =\n    ' + recorder() + ';\n')
        for s in sections:
            f.write('\n' + s.text() + '\n')
        f.write('\nconst\n  StepProcs: array[0..%d] of TStepProc = (\n%s);\n'
                % (len(sections) - 1, wrap(', '.join(
                    '@' + s.name for s in sections), 4)))


if __name__ == '__main__':
    main()
