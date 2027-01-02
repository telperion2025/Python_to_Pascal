def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import _sre
import re
import re._compiler as compiler

# === the constants of the module ===
print('MAGIC', _sre.MAGIC)
print('CODESIZE', _sre.CODESIZE)
print('MAXREPEAT', _sre.MAXREPEAT)
print('MAXGROUPS', _sre.MAXGROUPS)
print('copyright', repr(_sre.copyright))
print('getcodesize', _sre.getcodesize())
print('doc', repr(_sre.__doc__)[:60])

# === the character functions ===
for c in [0, 65, 90, 97, 122, 48, 57, 0xDF, 0x130, 0x131, 0x17F,
          0x212A, 0x1D400, 0x10FFFF]:
    print('iscased', c, _sre.ascii_iscased(c), _sre.unicode_iscased(c))
for c in [0, 65, 90, 97, 122, 0xC0, 0xDF, 0x130, 0x131, 0x17F, 0x212A,
          0x1D400, 0x10FFFF]:
    print('tolower', c, _sre.ascii_tolower(c), _sre.unicode_tolower(c))
err('iscased0', _sre.ascii_iscased)
err('iscased2', _sre.ascii_iscased, 1, 2)
err('iscasedkw', _sre.ascii_iscased, ch=65)
err('iscasedstr', _sre.ascii_iscased, 'a')
err('tolower0', _sre.ascii_tolower)
err('tolowerbig', _sre.unicode_tolower, 2**40)
err('tolowerneg', _sre.unicode_tolower, -1)
err('getcodesize1', _sre.getcodesize, 1)
err('getcodesizekw', _sre.getcodesize, x=1)

# === capture the code lists that re._compiler makes ===
captured = []
orig_compile = _sre.compile


def spy(pattern, flags, code, groups, groupindex, indexgroup):
    captured.append((pattern, flags, list(code), groups,
                     dict(groupindex), tuple(indexgroup)))
    return orig_compile(pattern, flags, code, groups, groupindex,
                        indexgroup)


_sre.compile = spy

PATTERNS = [
    ('a', 0), ('abc', 0), ('a|b', 0), ('(a)(b)', 0), ('(a)(b)?', 0),
    ('a*', 0), ('a+?', 0), ('a{2,4}', 0), ('a*+', 0), ('(?>a|ab)c', 0),
    ('[a-z]', 0), ('[^a-z]', 0), ('[abc]', 0), ('\\d+', 0),
    ('\\w+', 0), ('\\s', 0), ('\\babc\\b', 0), ('^abc$', 0),
    ('a.b', 0), ('a.b', re.S), ('(a)\\1', 0), ('(?P<n>a)(?P=n)', 0),
    ('(?=a)a', 0), ('(?!a)b', 0), ('(?<=a)b', 0), ('(?<!a)b', 0),
    ('(a)(?(1)b|c)', 0), ('a{2,}', 0), ('a{,3}', 0), ('', 0),
    ('[\\u0100-\\u017f]', 0), ('\\U0001d400', 0), ('é', re.I),
    ('^a$', re.M), ('a b', re.X),
    (b'a', 0), (b'(a)(b)', 0), (b'\\d+', 0), (b'a.b', re.S),
    (b'[a-f]', re.I), (b'(?P<n>a)\\1', 0),
]

CODES = []
for pat, flags in PATTERNS:
    del captured[:]
    try:
        compiler.compile(pat, flags)
    except Exception as e:
        print('compiler', repr(pat), type(e).__name__, str(e))
        continue
    p, fl, code, groups, gi, ig = captured[0]
    CODES.append((p, fl, code, groups, gi, ig))
_sre.compile = orig_compile
print('captured', len(CODES))


def codeof(pat, flags=0):
    for p, fl, code, groups, gi, ig in CODES:
        if p == pat and (int(fl) & ~int(re.U)) == (flags & ~int(re.U)):
            return code, groups, gi, ig
    raise KeyError(repr(pat))


# === _sre.compile directly, and the pattern objects ===
STR_TEXTS = ['', 'a', 'ab', 'abc', 'aab', 'banana', 'ABC', 'a1b2',
             'a\nb', 'xxx', 'ää', '𝐀𝐀', 'a b']
BYTE_TEXTS = [b'', b'a', b'ab', b'abc', b'ABC', b'a1b2', b'a\nb']

for i, (p, fl, code, groups, gi, ig) in enumerate(CODES):
    print('== pattern', i, repr(p), int(fl))
    r = err('compile', _sre.compile, p, fl, code, groups, gi, ig)
    if not r.startswith('compile OK'):
        continue
    P = _sre.compile(p, fl, code, groups, gi, ig)
    print('repr', repr(P))
    print('flags', P.flags, 'groups', P.groups)
    print('pattern', repr(P.pattern))
    print('groupindex', repr(P.groupindex))
    print('sizeof', P.__sizeof__() > 0)
    print('copy', P.__copy__() is P, P.__deepcopy__(0) is P)
    P2 = _sre.compile(p, fl, code, groups, gi, ig)
    print('eq', P == P2, P != P2, P == 0)
    print('classgetitem', type(P)[int])
    texts = BYTE_TEXTS if isinstance(p, bytes) else STR_TEXTS
    for t in texts:
        m = err('match', P.match, t)
        print('match', repr(t), m)
        print('search', repr(t), err('search', P.search, t))
        print('fullmatch', repr(t), err('fullmatch', P.fullmatch, t))
        if m.startswith('match OK <'):
            M = P.match(t)
            print('m.repr', repr(M))
            print('m.group', repr(M.group()), repr(M.group(0)))
            print('m.groups', repr(M.groups()), repr(M.groups('D')))
            print('m.groupdict', repr(M.groupdict()),
                  repr(M.groupdict('D')))
            print('m.span', M.span(), M.start(), M.end())
            if groups >= 1:
                print('m.span1', M.span(1), M.start(1), M.end(1))
            print('m.regs', repr(M.regs))
            print('m.lastindex', repr(M.lastindex))
            print('m.lastgroup', repr(M.lastgroup))
            print('m.string', repr(M.string)[:20])
            print('m.re', repr(M.re)[:40])
            print('m.pos', M.pos, M.endpos)
            print('m.getitem', repr(M[0]))
            print('m.bool', bool(M))
            print('m.copy', M.__copy__() is M,
                  M.__deepcopy__(0) is M)
            print('m.sizeof', M.__sizeof__() > 0)
            if isinstance(p, bytes):
                print('m.expand', err('me', M.expand, b'<\\g<0>>'))
            else:
                print('m.expand', err('me', M.expand, '<\\g<0>>'))
        print('findall', repr(t), err('fa', P.findall, t))
        print('split', repr(t), err('sp', P.split, t))
        if isinstance(p, bytes):
            print('sub', repr(t), err('su', P.sub, b'X', t))
            print('subn', repr(t), err('sn', P.subn, b'X', t))
        else:
            print('sub', repr(t), err('su', P.sub, 'X', t))
            print('subn', repr(t), err('sn', P.subn, 'X', t))
            print('subf', repr(t), err('sf', P.sub, lambda m: 'Y', t))
        it = P.finditer(t)
        print('finditer', repr(t), [repr(m.group()) for m in it])
        sc = P.scanner(t)
        print('scanner', repr(t), type(sc).__name__)
        print('scmatch', repr(t), err('sm', sc.match))
        print('scsearch', repr(t), err('ss', sc.search))
        print('scsearch2', repr(t), err('s2', sc.search))
        err('scmatch1', sc.match, 1)
        err('scsearchkw', sc.search, x=1)
    err('matchkw', P.match, texts[1], x=1)
    err('match4', P.match, texts[1], 0, 1, 2)
    err('searchbad', P.search, 1)
    err('subcount', P.sub, 'X', 'a', 'b')
    err('splitmax', P.split, 'a', 'x')
    err('findallkw', P.findall, 'a', x=1)
    err('copykw', P.__copy__, x=1)
    err('copy1', P.__copy__, 1)
    err('deepcopy0', P.__deepcopy__)
    err('deepcopykw', P.__deepcopy__, x=1)
    # __sizeof__ is inherited from object: a direct call and a call of
    # the bound method name it differently in CPython; this machine
    # gives the message of the direct call, so call it directly here
    err('sizeofkw', lambda: P.__sizeof__(x=1))
    err('sizeof1', lambda: P.__sizeof__(1))
    err('cgikw', P.__class_getitem__, x=1)
    err('cgi0', P.__class_getitem__)
    err('typecall', type(P), 'a')

# === match method errors on one pattern ===
code, groups, gi, ig = codeof('(a)(b)?')
P = _sre.compile('(a)(b)?', 0, code, groups, gi, ig)
M = P.match('a')
print('== match errors')
err('group9', M.group, 9)
err('groupname', M.group, 'zzz')
# group is METH_VARARGS: a direct call and a call of the bound method
# name it differently in CPython; call it directly, as the machine
# gives the message of the direct call (see the header of VmModSre)
err('groupkw', lambda: M.group(x=1))
err('start9', M.start, 9)
err('start2', M.start, 1, 2)
err('startkw', M.start, x=1)
err('endkw', M.end, x=1)
err('span2', M.span, 1, 2)
err('spankw', M.span, x=1)
err('groups2', M.groups, 1, 2)
err('groupskw', M.groups, x=1)
err('groupdictkw', M.groupdict, x=1)
err('expand0', M.expand)
err('expand2', M.expand, 'a', 'b')
err('expandkw', M.expand, 'a', x=1)
err('expandbad', M.expand, '\\g<9>')
err('expandint', M.expand, 5)
err('mcopy1', M.__copy__, 1)
err('mcopykw', M.__copy__, x=1)
err('mdeepcopy0', M.__deepcopy__)
err('mdeepcopykw', M.__deepcopy__, x=1)
err('msizeofkw', lambda: M.__sizeof__(x=1))
err('msizeof1', lambda: M.__sizeof__(1))
err('mcgikw', M.__class_getitem__, x=1)
err('mgetitem9', M.__getitem__, 9)
err('typecallm', type(M), 'a')
print('m1.lastindex', M.lastindex, repr(M.lastgroup))
M2 = P.match('ab')
print('m2.groups', repr(M2.groups()), M2.span(2), M2.lastindex,
      repr(M2.lastgroup))
print('m2.groupdict', repr(M2.groupdict()))
print('m2.expand', repr(M2.expand('\\g<1>-\\g<2>')))

# === named groups ===
for p, fl, code, groups, gi, ig in CODES:
    if gi:
        P = _sre.compile(p, fl, code, groups, gi, ig)
        t = b'a' if isinstance(p, bytes) else 'a'
        M = P.search(t)
        print('named', repr(p), repr(P.groupindex))
        if M is not None:
            name = next(iter(gi))
            print('named.m', repr(M.group(name)), repr(M.groupdict()))

# === the template ===
print('== template')
code, groups, gi, ig = codeof('(a)(b)?')
P = _sre.compile('(a)(b)?', 0, code, groups, gi, ig)
M = P.match('ab')
t = _sre.template(P, ['', 1, '-', 2, ''])
print('template.type', type(t).__name__)
print('template.sizeof', t.__sizeof__() > 0)
print('template.expand', repr(M.expand('\\g<1>-\\g<2>')))
err('template0', _sre.template)
err('template1', _sre.template, P)
err('template3', _sre.template, P, [], 1)
err('templatenotlist', _sre.template, P, 'x')
err('templateeven', _sre.template, P, [])
err('templateidx', _sre.template, P, ['', 1.5, ''])
err('templateidxneg', _sre.template, P, ['', -1, ''])
err('templatekw', _sre.template, P, [], x=1)
err('tsizeofkw', lambda: t.__sizeof__(x=1))
err('tsizeof1', lambda: t.__sizeof__(1))
err('templatetype', type(t), 'a')

# === buffer targets: bytearray and memoryview ===
print('== buffers')
code, groups, gi, ig = codeof(b'(a)(b)')
PB = _sre.compile(b'(a)(b)', 0, code, groups, gi, ig)
for t in [bytearray(b'xab'), memoryview(b'xab'), b'xab']:
    m = err('buf', PB.search, t)
    print('buf', type(t).__name__, m)
    if m.startswith('buf OK <'):
        M = PB.search(t)
        print('buf.m', M.span(), repr(M.group(1)),
              type(M.string).__name__)
PS = _sre.compile('a', 0, *codeof('a'))
for t in [bytearray(b'a'), memoryview(b'a')]:
    err('bufstr', PS.search, t)
sc = PB.scanner(bytearray(b'ab'))
print('buf.sc', err('bs', sc.search), err('bs2', sc.search))
ba = bytearray(b'ab')
M = PB.search(ba)
print('buf.expand', err('be', M.expand, b'<\\1>'))
ba[0] = 120
print('buf.changed', err('bc', PB.search, ba))

# === compile errors: the validation of the code ===
print('== compile errors')
err('c0', _sre.compile)
err('c7', _sre.compile, 1, 2, 3, 4, 5, 6, 7)
err('cbadpattern', _sre.compile, 1, 0, [], 0, {}, (None,))
err('cbadflags', _sre.compile, 'a', 'x', [], 0, {}, (None,))
err('cbadcode', _sre.compile, 'a', 0, 'x', 0, {}, (None,))
err('cbadgroups', _sre.compile, 'a', 0, [], 'x', {}, (None,))
err('cbadgi', _sre.compile, 'a', 0, [], 0, 'x', (None,))
err('cbadig', _sre.compile, 'a', 0, [], 0, {}, 'x')
err('cnegative', _sre.compile, 'a', 0, [-1], 0, {}, (None,))
err('cbig', _sre.compile, 'a', 0, [2**40], 0, {}, (None,))
err('chuge', _sre.compile, 'a', 0, [2**70], 0, {}, (None,))
err('cfloat', _sre.compile, 'a', 0, [1.5], 0, {}, (None,))
err('cinvalid', _sre.compile, 'a', 0, [0], 0, {}, (None,))
err('cinvalid2', _sre.compile, 'a', 0, [1], 0, {}, (None,))
err('cmagic', _sre.compile, 'a', 0, [14, 8, 3, 1, 1, 1, 1, 97, 0,
                                   16, 97, 999], 0, {}, (None,))
err('ckw', _sre.compile, pattern='a', flags=0, code=[], groups=0,
    groupindex={}, indexgroup=(None,), x=1)
print('done')
