def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import re
import re._compiler
import re._parser
import re._constants

# === compile and the pattern object ===
p = re.compile('a(b)c')
print('pattern', repr(p))
print('p.pattern', repr(p.pattern))
print('p.flags', p.flags)
print('p.groups', p.groups)
print('p.groupindex', repr(p.groupindex))
print('type', type(p).__name__)
print('eq', p == re.compile('a(b)c'), p == re.compile('a(b)d'))
print('ne', p != re.compile('a(b)c'), p != re.compile('a(b)d'))
print('hash-eq', hash(p) == hash(re.compile('a(b)c')))
print('copy', repr(p.__copy__()))
print('deepcopy', repr(p.__deepcopy__({})))
print('classgetitem', repr(re.Pattern[str]))
err('compile0', re.compile)
err('compile2', re.compile, 'a', 0, 0)
err('compilebad', re.compile, 5)
err('compilekw', re.compile, pattern='a', flags=0)

# === search, match, fullmatch ===
print('search', repr(re.search('b.', 'abcde')))
print('search-none', repr(re.search('z', 'abcde')))
print('match', repr(re.match('a.', 'abcde')))
print('match-none', repr(re.match('b', 'abcde')))
print('fullmatch', repr(re.fullmatch('a.*e', 'abcde')))
print('fullmatch-none', repr(re.fullmatch('a.*', 'abcde')))
print('search-pos', repr(re.compile('b').search('abcabc', 3)))
print('search-endpos', repr(re.compile('b').search('abcabc', 0, 3)))
print('match-pos', repr(re.compile('b').match('abcabc', 1)))
err('search0', re.search)
err('search1', re.search, 'a')
err('searchkw', re.search, pattern='a', string='a')

# === the match object ===
m = re.search('(a)(b)?(c)', 'xac')
print('m', repr(m))
print('m.group0', repr(m.group(0)))
print('m.group1', repr(m.group(1)))
print('m.group2', repr(m.group(2)))
print('m.group3', repr(m.group(3)))
print('m.group-none', repr(m.group(2)))
print('m.groups', repr(m.groups()))
print('m.groups-default', repr(m.groups('D')))
print('m.groupdict', repr(m.groupdict()))
print('m.groupdict-default', repr(m.groupdict('D')))
print('m.start', m.start(), m.start(1), m.start(2), m.start(3))
print('m.end', m.end(), m.end(1), m.end(2), m.end(3))
print('m.span', m.span(), m.span(1), m.span(2))
print('m.lastindex', m.lastindex)
print('m.lastgroup', m.lastgroup)
print('m.string', repr(m.string))
print('m.re', repr(m.re))
print('m.pos', m.pos, 'm.endpos', m.endpos)
print('m.regs', repr(m.regs))
print('m-getitem', repr(m[0]), repr(m[1]), repr(m[2]))
print('m-copy', repr(m.__copy__()))
print('m-deepcopy', repr(m.__deepcopy__({})))
print('m-classgetitem', repr(re.Match[str]))
err('m-group-bad', m.group, 5)
err('m-group-neg', m.group, -2)
err('m-group-str', m.group, 'nope')
err('m-start-bad', m.start, 9)
err('m-getitem-bad', m.__getitem__, 9)
err('m-expand-bad', m.expand, 5)

# === named groups ===
nm = re.search('(?P<first>a)(?P<second>b)', 'ab')
print('named', repr(nm.group('first')), repr(nm.group('second')))
print('named-groupdict', repr(nm.groupdict()))
print('named-lastgroup', nm.lastgroup, nm.lastindex)
print('named-index', repr(re.compile('(?P<x>a)').groupindex))
err('named-unknown', nm.group, 'third')
err('named-redefine', re.compile, '(?P<x>a)(?P<x>b)')

# === findall, finditer ===
print('findall', repr(re.findall('(a)(b)', 'abaxbay')))
print('findall-1group', repr(re.findall('(a)', 'abaxbay')))
print('findall-0group', repr(re.findall('a.', 'abaxbay')))
print('findall-none', repr(re.findall('z', 'abaxbay')))
it = re.finditer('(a)', 'abaxbay')
print('finditer', repr([(x.group(1), x.start()) for x in it]))
print('finditer-empty', repr(list(re.finditer('z', 'abc'))))
err('findall0', re.findall)
err('finditer0', re.finditer)

# === split ===
print('split', repr(re.split(',', 'a,b,c')))
print('split-group', repr(re.split('(,)', 'a,b,c')))
print('split-max', repr(re.split(',', 'a,b,c', 1)))
print('split-none', repr(re.split('z', 'abc')))
print('split-empty', repr(re.split('x*', 'abc')))
err('split0', re.split)
err('split-badmax', re.split, ',', 'a,b', 'x')

# === sub, subn with templates and functions ===
print('sub', repr(re.sub('a', 'X', 'banana')))
print('sub-count', repr(re.sub('a', 'X', 'banana', 2)))
print('sub-group', repr(re.sub('(a)(n)', r'\2\1', 'an')))
print('sub-named', repr(re.sub('(?P<x>a)', r'\g<x>\g<x>', 'a')))
print('sub-func', repr(re.sub('a', lambda m: m.group(0).upper(), 'banana')))
print('sub-func-groups', repr(re.sub('(a)', lambda m: m.group(1) * 2, 'a')))
print('subn', repr(re.subn('a', 'X', 'banana')))
print('subn-count', repr(re.subn('a', 'X', 'banana', 1)))
print('sub-template', repr(re.sub('(?P<x>a)(b)', r'\g<x>-[\1]-\\', 'ab')))
err('sub0', re.sub)
err('sub1', re.sub, 'a')
err('sub-badrepl', re.sub, 'a', 5, 'a')
err('sub-badgroup', re.sub, '(a)', r'\2', 'a')
err('sub-badescape', re.sub, 'a', r'\q', 'a')
err('sub-kwcount', re.sub, 'a', 'X', 'a', count='x')

# === escape ===
print('escape', repr(re.escape('a*b+c?')))
print('escape-empty', repr(re.escape('')))
print('escape-special', repr(re.escape('()[]{}.*+?^$|\\')))
print('escape-space', repr(re.escape('a b\tc\nd')))
print('escape-bytes', repr(re.escape(b'a*b')))
print('escape-unicode', repr(re.escape('héllo')))
err('escape0', re.escape)
err('escape2', re.escape, 'a', 'b')

# === flags ===
print('flags', re.I, re.L, re.U, re.M, re.S, re.X, re.A, re.ASCII)
print('flags-names', repr([f.name for f in re.RegexFlag if f.name]))
print('compile-I', repr(re.compile('a', re.I).flags))
print('search-I', repr(re.search('A', 'a', re.I)))
print('search-M', repr(re.search('^b', 'a\nb', re.M)))
print('search-S', repr(re.search('a.b', 'a\nb', re.S)))
print('search-X', repr(re.search('a  # comment\n b', 'ab', re.X)))
print('search-A', repr(re.search(r'\w', 'é', re.A)))
print('search-U', repr(re.search(r'\w', 'é')))
print('search-L-err', repr(err('L', re.search, r'\w', 'é', re.L)))
print('flag-or', repr(re.compile('a', re.I | re.M).flags))
err('badflag', re.compile, 'a', 'x')

# === lookbehind, lookahead, conditionals ===
print('lookbehind', repr(re.search('(?<=a)b', 'ab')))
print('lookbehind-none', repr(re.search('(?<=a)b', 'cb')))
print('neg-lookbehind', repr(re.search('(?<!a)b', 'cb')))
print('lookahead', repr(re.search('a(?=b)', 'ab')))
print('neg-lookahead', repr(re.search('a(?!b)', 'ac')))
print('conditional-yes', repr(re.search('(a)?b(?(1)c|d)', 'abc')))
print('conditional-no', repr(re.search('(a)?b(?(1)c|d)', 'bd')))
print('conditional-name', repr(re.search(
    '(?P<x>a)?b(?(x)c|d)', 'bd')))
err('lookbehind-fixed', re.compile, '(?<=a*)b')
err('conditional-bad', re.compile, '(a)?b(?(2)c|d)')

# === atomic groups and possessive quantifiers ===
print('atomic', repr(re.search('(?>a|ab)c', 'abc')))
print('atomic-none', repr(re.search('(?>a|ab)c', 'ac')))
print('possessive', repr(re.search('a*+a', 'aaa')))
print('possessive-ok', repr(re.search('a*+', 'aaa')))
print('possessive-plus', repr(re.search('a++a', 'aaa')))

# === backreferences ===
print('backref', repr(re.search(r'(a)\1', 'aa')))
print('backref-none', repr(re.search(r'(a)\1', 'ab')))
print('backref-name', repr(re.search(r'(?P<x>a)(?P=x)', 'aa')))
err('backref-bad', re.compile, r'(a)\2')

# === boundaries and anchors ===
print('word-b', repr(re.findall(r'\b\w+\b', 'foo bar')))
print('word-B', repr(re.findall(r'\B\w+', 'foo bar')))
print('begin', repr(re.search(r'\Aabc', 'abc')))
print('end', repr(re.search(r'abc\Z', 'abc')))
print('dollar', repr(re.findall('a$', 'a\na', re.M)))
print('caret', repr(re.findall('^a', 'a\na', re.M)))

# === categories ===
print('digit', repr(re.findall(r'\d+', 'a1b22')))
print('Digit', repr(re.findall(r'\D+', 'a1b22')))
print('word', repr(re.findall(r'\w+', 'a_1 é')))
print('Word', repr(re.findall(r'\W+', 'a_1 é')))
print('space', repr(re.findall(r'\s+', 'a b\tc')))
print('Space', repr(re.findall(r'\S+', 'a b\tc')))
print('digit-unicode', repr(re.findall(r'\d', '١٢3')))
print('digit-ascii', repr(re.findall(r'\d', '١٢3', re.A)))

# === bytes patterns ===
bp = re.compile(b'a(b)+')
bm = bp.search(b'xabby')
print('bytes', repr(bm))
print('bytes-groups', repr(bm.groups()))
print('bytes-sub', repr(re.sub(b'a', b'X', b'banana')))
print('bytes-findall', repr(re.findall(b'(a)', b'abac')))
print('bytes-split', repr(re.split(b',', b'a,b')))
print('bytes-escape', repr(re.escape(b'a*b')))
err('bytes-mixed', re.search, 'a', b'a')
err('bytes-mixed2', re.search, b'a', 'a')
print('bytes-flags', repr(re.compile(b'a', re.I).search(b'A')))

# === scanner ===
sc = re.compile('(a)').scanner('aXa')
print('scanner', repr(sc.match()))
print('scanner2', repr(sc.search()))
print('scanner3', repr(sc.search()))
print('scanner4', repr(sc.search()))
print('scanner-pattern', repr(sc.pattern))
err('scanner0', re.compile('a').scanner)

# === re.error texts ===
for pat in ['(', 'a)', '[a', 'a{2,1}', '*a', 'a**', '(?P<1>a)',
            '(?P=x)', '\\', '[z-a]', '(?<=a*)b', '(?(1)a)',
            'a{1,2}{3}', '(?i', '(?#']:
    err('err:' + pat, re.compile, pat)

# === module surface ===
print('all', repr(sorted(re.__all__)))
print('compile-doc', repr(re.compile.__doc__[:40]))
print('match-doc', repr(re.Match.group.__doc__[:40]))
print('pattern-doc', repr(re.Pattern.match.__doc__[:40]))
print('error-class', re.error.__name__, re.error.__mro__[1].__name__)
print('purge', repr(re.purge()))
print('cache', repr(len(re._cache)))
re.purge()
print('cache-after-purge', repr(len(re._cache)))
print('parse', repr(re._parser.parse('a(b)|c', 0).data))
print('compiler-compile', repr(re._compiler.compile('a(b)', 0)))
