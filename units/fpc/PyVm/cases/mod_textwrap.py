def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import textwrap

# === wrap and fill ===
print('wrap', repr(textwrap.wrap('aaa bbb ccc', 5)))
print('wrap-wide', repr(textwrap.wrap('aaa bbb ccc', 100)))
print('wrap-empty', repr(textwrap.wrap('', 5)))
print('wrap-spaces', repr(textwrap.wrap('  a  b  ', 3)))
print('wrap-long', repr(textwrap.wrap('abcdefgh', 3)))
print('fill', repr(textwrap.fill('aaa bbb ccc', 5)))
print('fill-wide', repr(textwrap.fill('aaa bbb ccc', 100)))
print('fill-empty', repr(textwrap.fill('', 5)))
print('wrap-tabs', repr(textwrap.wrap('a\tb c', 4)))
print('wrap-newline', repr(textwrap.wrap('a\nb c', 4)))
err('wrap0', textwrap.wrap)
err('wrap1', textwrap.wrap, 'a')
err('wrap-badwidth', textwrap.wrap, 'a', 'x')
err('fill0', textwrap.fill)

# === dedent and indent ===
print('dedent', repr(textwrap.dedent('  a\n  b\n')))
print('dedent-mixed', repr(textwrap.dedent('  a\n b\n')))
print('dedent-tabs', repr(textwrap.dedent('\ta\n\tb\n')))
print('dedent-empty', repr(textwrap.dedent('')))
print('dedent-none', repr(textwrap.dedent('a\nb\n')))
print('indent', repr(textwrap.indent('a\nb\n', '  ')))
print('indent-pred', repr(textwrap.indent('a\n\nb\n', ' ',
      lambda line: line.strip())))
print('indent-empty', repr(textwrap.indent('', ' ')))
err('dedent0', textwrap.dedent)
err('indent0', textwrap.indent)
err('indent1', textwrap.indent, 'a')

# === shorten ===
print('shorten', repr(textwrap.shorten('aaa bbb ccc', 7)))
print('shorten-wide', repr(textwrap.shorten('aaa bbb ccc', 100)))
print('shorten-placeholder', repr(textwrap.shorten('aaa bbb ccc', 7,
      placeholder='...')))
print('shorten-empty', repr(textwrap.shorten('', 7)))
err('shorten-small', textwrap.shorten, 'aaa bbb', 3)
err('shorten0', textwrap.shorten)
err('shorten1', textwrap.shorten, 'a')

# === TextWrapper options ===
w = textwrap.TextWrapper(width=5)
print('tw-width', w.width)
print('tw-wrap', repr(w.wrap('aaa bbb ccc')))
print('tw-fill', repr(w.fill('aaa bbb ccc')))
w2 = textwrap.TextWrapper(width=5, expand_tabs=False)
print('tw-notabs', repr(w2.wrap('a\tb c')))
w3 = textwrap.TextWrapper(width=5, replace_whitespace=False)
print('tw-nowhitespace', repr(w3.wrap('a\tb c')))
w4 = textwrap.TextWrapper(width=5, drop_whitespace=False)
print('tw-nodrop', repr(w4.wrap('  a  b  ')))
w5 = textwrap.TextWrapper(width=3, break_long_words=False)
print('tw-nobreak', repr(w5.wrap('abcdefgh')))
w6 = textwrap.TextWrapper(width=5, break_on_hyphens=False)
print('tw-nohyphens', repr(w6.wrap('aaa-bbb ccc')))
w7 = textwrap.TextWrapper(width=5, break_on_hyphens=True)
print('tw-hyphens', repr(w7.wrap('aaa-bbb ccc')))
w8 = textwrap.TextWrapper(width=10, max_lines=1)
print('tw-maxlines', repr(w8.wrap('aaa bbb ccc ddd')))
w9 = textwrap.TextWrapper(width=10, max_lines=1, placeholder=' [...]')
print('tw-placeholder', repr(w9.wrap('aaa bbb ccc ddd')))
w10 = textwrap.TextWrapper(width=5, initial_indent='> ')
print('tw-initial', repr(w10.wrap('aaa bbb ccc')))
w11 = textwrap.TextWrapper(width=5, subsequent_indent='  ')
print('tw-subsequent', repr(w11.wrap('aaa bbb ccc')))
w12 = textwrap.TextWrapper(width=5, fix_sentence_endings=True)
print('tw-sentences', repr(w12.wrap('a b. c d.')))
print('tw-attrs', w.width, w.expand_tabs, w.replace_whitespace,
      w.drop_whitespace, w.break_long_words, w.break_on_hyphens,
      w.max_lines, repr(w.placeholder))
print('tw-defaults', repr(textwrap.TextWrapper().width))
err('tw-badwidth', lambda: textwrap.TextWrapper(width='x').wrap('a'))
err('tw-badmax', lambda: textwrap.TextWrapper(max_lines='x').wrap('a'))
err('tw-wrap0', textwrap.TextWrapper().wrap)
err('tw-badattr', lambda: textwrap.TextWrapper().nope)

# === chunking details ===
print('chunks', repr(textwrap.TextWrapper(width=5)._split('aaa bbb')))
print('chunks-ws', repr(textwrap.TextWrapper(
    width=5)._split('a  b\tc')))
print('munge', repr(textwrap.TextWrapper()._munge_whitespace('a\tb\nc')))
print('munge-noexpand', repr(textwrap.TextWrapper(
    expand_tabs=False)._munge_whitespace('a\tb')))
print('handle-long', repr(textwrap.TextWrapper(
    width=3)._handle_long_word(['abcdef'], [], 0, 3)))
print('wrap-chunks', repr(textwrap.TextWrapper(
    width=5)._wrap_chunks(['aaa', ' ', 'bbb'])))
err('handle-long-empty', textwrap.TextWrapper(
    width=3)._handle_long_word, [], [], 0, 0)

# === module surface ===
print('all', repr(sorted(textwrap.__all__)))
print('doc', repr(textwrap.__doc__[:40]))
print('wrap-doc', repr(textwrap.wrap.__doc__[:30]))
print('dedent-doc', repr(textwrap.dedent.__doc__[:30]))

# === a matrix of widths over one text ===
TEXT = 'The quick brown fox jumps over the lazy dog.'
for width in [1, 2, 3, 5, 8, 13, 21, 34, 55, 100]:
    print('matrix', width, repr(textwrap.wrap(TEXT, width)))

# === a matrix of texts at one width ===
TEXTS = [
    'a', 'a b', 'a  b', ' a b ', 'a\tb', 'a\nb', 'a-b', 'a--b',
    'abc-def-ghi', 'word.', 'a. b. c.', 'x' * 20, 'a b ' * 10,
    '\t\ta\t\tb', 'a\u00a0b', 'a\u2003b',
]
for t in TEXTS:
    print('texts', repr(t), repr(textwrap.wrap(t, 6)))

# === max_lines matrix ===
for ml in [1, 2, 3]:
    for ph in [' [...]', '...', '']:
        w = textwrap.TextWrapper(width=8, max_lines=ml, placeholder=ph)
        print('maxlines', ml, repr(ph), repr(w.wrap(TEXT)))

# === indent matrix ===
for ii, si in [('', ''), ('> ', ''), ('', '  '), ('>> ', '.. ')]:
    w = textwrap.TextWrapper(width=10, initial_indent=ii,
                             subsequent_indent=si)
    print('indents', repr(ii), repr(si), repr(w.wrap(TEXT)))

# === whitespace option matrix ===
for et in [True, False]:
    for rw in [True, False]:
        for dw in [True, False]:
            w = textwrap.TextWrapper(width=6, expand_tabs=et,
                                     replace_whitespace=rw,
                                     drop_whitespace=dw)
            print('wsopts', et, rw, dw, repr(w.wrap('a\tb  c\nd')))

# === hyphen and long-word matrix ===
for blw in [True, False]:
    for bh in [True, False]:
        w = textwrap.TextWrapper(width=6, break_long_words=blw,
                                 break_on_hyphens=bh)
        print('brkopts', blw, bh, repr(w.wrap('abcdef-ghijkl mn')),
              repr(w.wrap('ab-cd-ef-gh')))

# === sentence endings ===
for fse in [True, False]:
    w = textwrap.TextWrapper(width=12, fix_sentence_endings=fse)
    print('sentences', fse, repr(w.wrap('One. Two! Three? Four.')))

# === more errors ===
err('wrap-kw', textwrap.wrap, 'a', width='x')
err('wrap-kw2', textwrap.wrap, text='a', width=5)
err('fill-kw', textwrap.fill, text='a', width=5)
err('shorten-kw', textwrap.shorten, text='a', width=5)
err('dedent-kw', textwrap.dedent, text='a')
err('indent-kw', textwrap.indent, text='a', prefix=' ')
err('tw-wrap-kw', textwrap.TextWrapper().wrap, text='a')
err('tw-fill-kw', textwrap.TextWrapper().fill, text='a')
print('shorten-kw-ok', repr(textwrap.shorten('aaa bbb ccc', width=7,
      placeholder=' [...]')))

# === dedent and indent matrix ===
DEDENTS = [
    'a\nb\n', '  a\n  b\n', '  a\n b\n', '\ta\n\tb\n', ' \ta\n \tb\n',
    'a\n  b\n', '   \n  a\n', 'a\n\nb\n', '  a\n\n  b\n',
]
for t in DEDENTS:
    print('dedents', repr(t), repr(textwrap.dedent(t)))
INDENTS = [
    ('a\nb\n', ' '), ('a\n\nb\n', ' '), ('', ' '), ('a\n', ''),
    ('a\nb\n', '\t'),
]
for t, p in INDENTS:
    print('indents2', repr(t), repr(p), repr(textwrap.indent(t, p)))
print('indent-pred2', repr(textwrap.indent('a\n\nb\n', '--',
      lambda s: s)))
print('indent-pred3', repr(textwrap.indent('a\n\nb\n', '--',
      lambda s: False)))

# === shorten matrix ===
for width in [5, 8, 11, 14, 20, 50]:
    print('shortens', width, repr(textwrap.shorten(TEXT, width)))
for ph in [' [...]', '...', '', ' ~~']:
    print('shortph', repr(ph), repr(textwrap.shorten(TEXT, 12,
          placeholder=ph)))
err('shorten-tiny', textwrap.shorten, 'aa bb', 2)
err('shorten-tiny2', textwrap.shorten, 'aa bb', 4, placeholder=' [...]')

# === wrap with kwargs ===
print('wrap-kwargs', repr(textwrap.wrap(TEXT, width=10,
      expand_tabs=False)))
print('fill-kwargs', repr(textwrap.fill(TEXT, width=10,
      subsequent_indent='  ')))
err('wrap-none-width', textwrap.wrap, 'a b c', None)
err('wrap-neg', textwrap.wrap, 'a', -1)
err('wrap-zero', textwrap.wrap, 'a', 0)
