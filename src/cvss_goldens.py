#!/usr/bin/env python3
"""Scores of random vectors by the package cvss, for the tests of Cvss.

    python3 src/cvss_goldens.py > units/fpc/Cvss/cvss_goldens.inc
"""
import random
from importlib.metadata import version

from cvss import CVSS2, CVSS3

random.seed(11)
V2 = [('AV', 'LAN'), ('AC', 'HML'), ('Au', 'MSN'), ('C', 'NPC'),
      ('I', 'NPC'), ('A', 'NPC')]
V2_MORE = [('E', 'U POC F H ND'), ('RL', 'OF TF W U ND'),
           ('RC', 'UC UR C ND'), ('CDP', 'N L LM MH H ND'),
           ('TD', 'N L M H ND'), ('CR', 'L M H ND'), ('IR', 'L M H ND'),
           ('AR', 'L M H ND')]
V3 = [('AV', 'NALP'), ('AC', 'LH'), ('PR', 'NLH'), ('UI', 'NR'),
      ('S', 'UC'), ('C', 'HLN'), ('I', 'HLN'), ('A', 'HLN')]
V3_MORE = [('E', 'XHFPU'), ('RL', 'XUWTO'), ('RC', 'XCRU'), ('CR', 'XHML'),
           ('IR', 'XHML'), ('AR', 'XHML')] + [
               ('M' + n, 'X' + v) for n, v in V3]


def vector(base, more, chance):
    parts = ['%s:%s' % (n, random.choice(v)) for n, v in base]
    for name, values in more:
        if random.random() < chance:
            values = values.split() if ' ' in values else values
            parts.append('%s:%s' % (name, random.choice(values)))
    return '/'.join(parts)


rows = []
for i in range(400):
    chance = (0, 0.3, 1)[i % 3]
    if i % 4 == 0:
        text = vector(V2, V2_MORE, chance)
        c = CVSS2(text)
    else:
        text = 'CVSS:3.%d/' % (i % 4 != 1) + vector(V3, V3_MORE, chance)
        c = CVSS3(text)
    s = [c.base_score, c.temporal_score, c.environmental_score]
    if i % 4 == 0:
        s[1] = s[0] if s[1] is None else s[1]
        s[2] = s[1] if s[2] is None else s[2]
    rows.append("    ('%s',\n      '%s')" % (text, ' '.join(
        '%.1f' % x for x in s)))
print('{ cvss %s, written by src/cvss_goldens.py }\nconst' % version('cvss'))
print('  SCORES: array[0..%d, 0..1] of string = (' % (len(rows) - 1))
print(',\n'.join(rows) + ');')
