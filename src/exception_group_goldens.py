"""Writes units/fpc/PyErrors/exception_group_goldens.inc: groups of
exceptions in real CPython 3.12.

    python3.12 src/exception_group_goldens.py

A case is a tree, an operation, the classes it asks for and the answer,
with | between them. In a tree a letter is an exception of that class of
LETTERS, and (...) is a group. The message of each is its number in the
order of the letters and groups. The answer has the class and the message
of each exception."""

import contextlib
import os
import random

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   'units', 'fpc', 'PyErrors', 'exception_group_goldens.inc')
CASES = 700
LETTERS = {'V': ValueError, 'T': TypeError, 'K': KeyError, 'L': LookupError,
           'I': IndexError, 'O': OSError, 'B': KeyboardInterrupt,
           'G': BaseExceptionGroup}

rnd = random.Random(20261229)


def make_tree(depth):
    out = '('
    for _ in range(rnd.randrange(1, 5)):
        if depth < 3 and rnd.random() < .3:
            out += make_tree(depth + 1)
        else:
            out += rnd.choice('VTKLIOVTKLIOB')
    return out + ')'


def build(tree):
    stack, number = [], 0
    for c in tree:
        if c == '(':
            stack.append((str(number), []))
        elif c == ')':
            text, items = stack.pop()
            group = BaseExceptionGroup(text, items)
            if not stack:
                return group
            stack[-1][1].append(group)
        else:
            stack[-1][1].append(LETTERS[c](str(number)))
        number += 1


def show(e):
    if e is None:
        return 'None'
    if isinstance(e, BaseExceptionGroup):
        return '%s %s [%s]' % (type(e).__name__, e,
                               ', '.join(map(show, e.exceptions)))
    return '%s %s' % (type(e).__name__, e.args[0])


def run(tree, op, letters):
    classes = tuple(LETTERS[c] for c in letters)
    group = build(tree)
    if op == 'show':
        return show(group)
    if op == 'split':
        return ' + '.join(map(show, group.split(classes)))
    if op == 'subgroup':
        return show(group.subgroup(classes))
    try:
        with contextlib.suppress(*classes):
            raise group
    except BaseException as e:
        return show(e)
    return 'None'


def main():
    out = ['{ Written by src/exception_group_goldens.py from CPython 3.12; '
           'do not edit. }', '', 'const',
           '  CASES: array[0..%d] of string = (' % (CASES - 1)]
    items = []
    for _ in range(CASES):
        tree = make_tree(0)
        op = rnd.choice(['show', 'split', 'split', 'subgroup', 'suppress',
                         'suppress'])
        letters = ''.join(rnd.sample(list('VTKLIOB'), rnd.randrange(1, 4)))
        if rnd.random() < .05:
            letters += 'G'
        text = '|'.join([tree, op, letters, run(tree, op, letters)])
        items.append('    ' + ' +\n      '.join(
            "'%s'" % text[i:i + 66] for i in range(0, len(text), 66)))
    out.append(',\n'.join(items) + ');')
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
