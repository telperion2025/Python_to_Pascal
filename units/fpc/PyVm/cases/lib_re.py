def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import re
import copy

# === the flags ===
print('flags', int(re.I), int(re.L), int(re.M), int(re.S), int(re.U),
      int(re.X), int(re.A))
print('flagrepr', repr(re.I), repr(re.M | re.S))
print('noFlag', int(re.NOFLAG))

# === escape ===
for s in ['', 'abc', 'a.b', 'a*b+c?', 'a(b)', 'a[b]', 'a{b}', 'a^b$',
          'a|b', 'a\\b', 'a b', 'a\tb', 'a\nb', '#x', ' &~']:
    print('escape', repr(s), repr(re.escape(s)))
print('escapebytes', repr(re.escape(b'a.b')))
err('escapeint', re.escape, 1)

# === compile and the pattern methods ===
CASES = [
    ('a', 0, 'aaa'),
    ('a+', 0, 'caaat'),
    ('(a)(b)?', 0, 'xab'),
    ('(?P<w>\\w+)', 0, 'hello world'),
    ('\\d+', 0, 'a1b22c333'),
    ('^a', re.M, 'b\na\nc'),
    ('a.b', re.S, 'a\nb'),
    ('a.b', 0, 'a\nb'),
    ('[a-c]+', re.I, 'ABCdef'),
    ('(?<=a)b', 0, 'ab cb'),
    ('(?<!a)b', 0, 'ab cb'),
    ('(a)(?(1)b|c)', 0, 'ab ac'),
    ('(?P<n>a)(?(n)b|c)', 0, 'ab ac'),
    ('a|ab', 0, 'ab'),
    ('(?>a|ab)c', 0, 'abc'),
    ('a*+a', 0, 'aaa'),
    ('', 0, 'ab'),
    ('\\babc\\b', 0, 'abc xabc abcX'),
]
for pat, flags, text in CASES:
    print('== case', repr(pat), int(flags), repr(text))
    try:
        p = re.compile(pat, flags)
    except Exception as e:
        print('compile', type(e).__name__, str(e))
        continue
    print('repr', repr(p))
    print('flags', int(p.flags), 'groups', p.groups)
    print('pattern', repr(p.pattern))
    print('groupindex', repr(p.groupindex))
    print('match', repr(p.match(text)))
    print('search', repr(p.search(text)))
    print('fullmatch', repr(p.fullmatch(text)))
    print('matchpos', repr(p.match(text, 1)), repr(p.match(text, 0, 2)))
    print('findall', repr(p.findall(text)))
    print('finditer', [m.span() for m in p.finditer(text)])
    print('split', repr(p.split(text)))
    print('split1', repr(p.split(text, 1)))
    print('sub', repr(p.sub('X', text)))
    print('sub1', repr(p.sub('X', text, 1)))
    print('subn', repr(p.subn('X', text)))
    print('subf', repr(p.sub(lambda m: 'Y', text)))
    print('subtmpl', repr(p.sub('\\g<0>\\g<0>', text)))
    m = p.search(text)
    if m is not None:
        print('m.repr', repr(m))
        print('m.group', repr(m.group()), repr(m.group(0)))
        print('m.groups', repr(m.groups()), repr(m.groups('D')))
        print('m.groupdict', repr(m.groupdict()),
              repr(m.groupdict('D')))
        print('m.span', m.span(), m.start(), m.end())
        print('m.regs', repr(m.regs))
        print('m.lastindex', repr(m.lastindex))
        print('m.lastgroup', repr(m.lastgroup))
        print('m.pos', m.pos, m.endpos)
        print('m.string', repr(m.string)[:20])
        print('m.re', repr(m.re)[:40])
        print('m.getitem', repr(m[0]))
        print('m.bool', bool(m))
        print('m.expand', repr(m.expand('\\g<0>!')))
    err('matchint', p.match, 1)
    err('searchint', p.search, 1)
    err('subbad', p.sub, 'X')
    err('subbadcount', p.sub, 'X', text, 'x')
    err('subbadtmpl', p.sub, '\\g<9>', text)
    err('splitbad', p.split, text, 'x')

# === bytes ===
print('== bytes')
pb = re.compile(b'(a)(b)?')
print('brepr', repr(pb))
print('bmatch', repr(pb.match(b'ab')))
print('bsearch', repr(pb.search(b'xab')))
print('bfindall', repr(pb.findall(b'ab ab')))
print('bsplit', repr(pb.split(b'ab')))
print('bsub', repr(pb.sub(b'X', b'ab')))
mb = pb.search(b'ab')
print('bm.groups', repr(mb.groups()), repr(mb.group(1)))
print('bm.string', repr(mb.string))
err('bmatchstr', pb.match, 'ab')
ps = re.compile('(a)')
err('smatchbytes', ps.match, b'a')
err('smatchbytes2', ps.search, b'a')

# === module-level functions ===
print('== module functions')
print('m.search', repr(re.search('a+', 'caaat')))
print('m.match', repr(re.match('a+', 'aaab')))
print('m.fullmatch', repr(re.fullmatch('a+', 'aaa')))
print('m.findall', repr(re.findall('\\d+', 'a1b22')))
print('m.finditer', [m.span() for m in re.finditer('a', 'aba')])
print('m.split', repr(re.split(',', 'a,b,c')))
print('m.split1', repr(re.split(',', 'a,b,c', 1)))
print('m.splitcap', repr(re.split('(,)', 'a,b,c')))
print('m.sub', repr(re.sub('a', 'X', 'banana')))
print('m.subn', repr(re.subn('a', 'X', 'banana')))
print('m.subf', repr(re.sub('a', lambda m: 'Y', 'banana')))
print('m.escape', repr(re.escape('a.b')))
print('m.compile', repr(re.compile('a')))
p1 = re.compile('a')
print('m.compileagain', re.compile(p1) is p1)
print('m.purge', re.purge())
err('m.searchint', re.search, 'a', 1)
err('m.subbad', re.sub, 'a', 'X')
err('m.compileint', re.compile, 1)
err('m.compileflags', re.compile, 'a', 'x')

# === named groups, lookbehind, conditionals ===
print('== advanced')
pn = re.compile('(?P<first>\\w+) (?P<last>\\w+)')
mn = pn.match('Alan Turing')
print('n.groups', repr(mn.groups()))
print('n.groupdict', repr(mn.groupdict()))
print('n.groupname', repr(mn.group('first')), repr(mn.group('last')))
print('n.lastgroup', repr(mn.lastgroup), mn.lastindex)
print('n.expand', repr(mn.expand('\\g<last>, \\g<first>')))
pn2 = re.compile('(?P<n>a)(?P=n)')
print('n.backref', repr(pn2.search('aa')), repr(pn2.search('ab')))
pl = re.compile('(?<=ab)c')
print('l.pos', repr(pl.search('abc')), repr(pl.search('xbc')))
pl2 = re.compile('(?<!ab)c')
print('l.neg', repr(pl2.search('abc')), repr(pl2.search('xbc')))
pc = re.compile('(a)?b(?(1)c|d)')
print('c.cond', repr(pc.search('abc')), repr(pc.search('bd')),
      repr(pc.search('bc')))
pcn = re.compile('(?P<x>a)?b(?(x)c|d)')
print('c.condname', repr(pcn.search('abc')), repr(pcn.search('bd')))
pi = re.compile('(?i)abc')
print('i.inline', repr(pi.search('ABC')))
pis = re.compile('(?i:abc)def')
print('i.scoped', repr(pis.search('ABCdef')), repr(pis.search('ABCDEF')))
pm = re.compile('(?m)^b')
print('m.inline', repr(pm.search('a\nb')))
px = re.compile(r'''(?x)
  a  # comment
  b
''')
print('x.inline', repr(px.search('ab')), repr(px.search('a b')))
pa = re.compile(r'(?a)\w+')
print('a.inline', repr(pa.search('é')), repr(pa.search('abc')))

# === copy ===
print('== copy')
pc1 = re.compile('(a+)', re.I)
print('copy.eq', copy.copy(pc1) is pc1, copy.deepcopy(pc1) is pc1)
m1 = pc1.search('AA')
print('copy.m', copy.copy(m1) is m1, copy.deepcopy(m1) is m1)

# === the classes ===
print('== classes')
print('c.pattern', re.Pattern is type(pc1))
print('c.match', re.Match is type(m1))
print('c.isinstance', isinstance(pc1, re.Pattern),
      isinstance(m1, re.Match))
print('c.subscript', re.Pattern[str], re.Match[bytes])
print('c.error', repr(re.error), issubclass(re.error, Exception))
err('c.patterncall', re.Pattern, 'a')
err('c.matchcall', re.Match, 'a')

# === the texts of re.error ===
print('== re.error')
BAD = [
    '(', ')', 'a)', '(a', '[a', '[]', '[z-a]', '*a', 'a**', 'a{2,1}',
    'a{', 'a{1', 'a{1,', '\\', 'a\\', '\\x', '\\x1', '\\u12',
    '\\U0001', '\\8', '(a)\\9',
    '(?P<1>a)', '(?P<>a)', '(?P<n', '(?P=n)', '(?P< n>a)', '(?#',
    '(?', '(?q)', '(?i', '(?i-', '(?-i)', '(?P<n>a)(?P<n>b)',
    '(?(<a)', '(?P=>)', '\\g<', '\\g<0', '(?(1)a)', '(?(9)a|b)',
    '(?(n)a|b)', '(?<=a*)b', '(?<=a|bc)d', '(?<!a{2,3})b', '[\\d-z]',
    '[a-\\d]', '\\p{L}', '(?a)(?u)', '\\420',
]
for pat in BAD:
    err('bad', re.compile, pat)
print('done')
