"""Goldens of units/fpc/Tkinter/TkTix from CPython 3.12 with Tix 8.4.3 and
Tk 8.6.14 on X11.

    xvfb-run -s "-screen 0 1280x1024x24" python3.12 src/tix_goldens.py

Reads src/goldens/tix_steps.txt and writes
units/fpc/Tkinter/tix_steps.inc, a part of test_TkTix.
src/tkinter_goldens.py explains the files and does the work; this program
adds the commands of Tix to its traces, and the module as tix."""

import ast
import os
import re
import warnings

warnings.simplefilter('ignore', DeprecationWarning)
from tkinter import tix

import tkinter_goldens as goldens

CLASSES = [n for n in dir(tix) if isinstance(getattr(tix, n), type) and
           getattr(tix, n).__module__ == 'tkinter.tix' and n[0] != '_']
COMMANDS = sorted({m for m in re.findall(
    r"'(tix[A-Z]\w+)'", open(tix.__file__).read())} -
    {'tixForm', 'tixDisplayStyle', 'tixOptionName', 'tixSetSilent'})


def class_name(f, old=goldens.class_name):
    if isinstance(f, ast.Attribute) and f.value.id == 'tix':
        return 'TkTix.T' + f.attr
    return old(f)


def expression(n, old=goldens.expression):
    match n:
        case ast.Call(func=ast.Attribute(value=ast.Name(id='tix'))):
            args = [goldens.value(a) for a in n.args]
            if n.keywords:
                args.append('[' + ', '.join(
                    f'{goldens.quote(k.arg)}, {goldens.value(k.value)}'
                    for k in n.keywords) + ']')
            return f'{class_name(n.func)}.Create({", ".join(args)})'
    return old(n)


def class_methods(unit):
    """the classes of a unit with their parents, and True for each method
    that is a procedure"""
    with open(os.path.join(goldens.UNITS, unit + '.pas')) as file:
        text = file.read().split('\nimplementation')[0]
    result = {}
    for name, parent, body in re.findall(
            r'(?s)\n  (T\w+) = class\(([\w.]+)\)(.*?)\n  end;', text):
        result[unit + '.' + name] = (
            parent if '.' in parent else unit + '.' + parent,
            {m: not re.search(rf'function {m}\b', body) for m in re.findall(
                r'procedure (\w+)', body)})
    return result


METHODS = class_methods('Tkinter') | class_methods('TkTix')


def is_procedure(pascal, variables):
    m = (re.match(r'()(\w+)\.(\w+)(\(.*\))?$', pascal) or
         re.match(r'\(.* as ([\w.]+)\)()\.(\w+)(\(.*\))?$', pascal))
    if not m:
        # an assignment to an option, which has no result
        return '] := ' in pascal
    kind = m[1] or variables.get(m[2], 'TkTix.TTk')
    for unit in ('', 'TkTix.', 'Tkinter.'):
        name = unit + kind
        while name in METHODS:
            parent, methods = METHODS[name]
            if m[3] in methods:
                return methods[m[3]]
            # widgets of this unit descend from those of Tkinter
            name = parent if parent in METHODS else parent.replace(
                'TkTix.', 'Tkinter.')
    return False


class Section(goldens.Section):
    def add(self, source, pascal, expected):
        if pascal[:1] != '!':
            line = pascal or goldens.statement(source)[0]
            if is_procedure(line, self.variables):
                pascal = '!' + line
        super().add(source, pascal, expected)


if __name__ == '__main__':
    goldens.Section = Section
    goldens.TYPES['Pg'] = 'TTixSubWidget'
    goldens.class_name = class_name
    goldens.expression = expression
    goldens.STEPS = os.path.join(goldens.HERE, 'goldens', 'tix_steps.txt')
    goldens.STEPS_INC = 'tix_steps.inc'
    goldens.PROGRAMS = ('test_TkTix', 'src/tix_goldens.py')
    goldens.RECORDER += f'''
foreach c {{tix tixForm tixDisplayStyle tixOptionName tixSetSilent}} {{
  trace add execution $c enter rec
}}
foreach c {{{" ".join(COMMANDS)}}} {{
  if {{[info commands $c] eq ""}} continue
  trace add execution $c enter rec
  trace add execution $c leave recw
}}
set log {{}}
'''
    goldens.Tk = tix.Tk
    vars(goldens)['tix'] = tix
    goldens.main()
