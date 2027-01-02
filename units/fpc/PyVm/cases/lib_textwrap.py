def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import textwrap

TEXTS = [
    'hello world foo bar',
    'a b c d e f g h i j k l m n o p q r s t u v w x y z',
    'word',
    '',
    '   leading and trailing   ',
    'a\tb\tc',
    'line one\nline two\nline three',
    'supercalifragilisticexpialidocious',
    'one-two-three-four-five-six',
    'a  b   c    d',
]

# === wrap and fill ===
for t in TEXTS:
    print('== text', repr(t))
    print('wrap10', repr(textwrap.wrap(t, 10)))
    print('wrap5', repr(textwrap.wrap(t, 5)))
    print('wrap20', repr(textwrap.wrap(t, 20)))
    print('fill10', repr(textwrap.fill(t, 10)))
    print('fill1', repr(textwrap.fill(t, 1)))
    print('wrapnw', repr(textwrap.wrap(t, 10, break_long_words=False)))
    print('wrapbh', repr(textwrap.wrap(t, 10, break_on_hyphens=False)))
    print('wrapet', repr(textwrap.wrap(t, 10, expand_tabs=False)))
    print('wrapdw', repr(textwrap.wrap(t, 10, drop_whitespace=False)))
    print('wraprw', repr(textwrap.wrap(t, 10,
                                       replace_whitespace=False)))
    print('wrapfi', repr(textwrap.wrap(t, 10, fix_sentence_endings=True)))
    print('wrapii', repr(textwrap.wrap(t, 10, initial_indent='> ')))
    print('wrapsi', repr(textwrap.wrap(t, 10, subsequent_indent='  ')))
    print('wrapml', repr(textwrap.wrap(t, 10, max_lines=2)))
    print('wrapmlp', repr(textwrap.wrap(t, 10, max_lines=2,
                                        placeholder=' [...]')))
err('wrap0', textwrap.wrap, 'abc', 0)
err('wrapneg', textwrap.wrap, 'abc', -1)
err('wrapint', textwrap.wrap, 1, 10)
err('fillint', textwrap.fill, 1, 10)

# === dedent and indent ===
print('== dedent')
print('dedent1', repr(textwrap.dedent('  a\n  b\n')))
print('dedent2', repr(textwrap.dedent('\ta\n\tb\n')))
print('dedent3', repr(textwrap.dedent('  a\n b\n')))
print('dedent4', repr(textwrap.dedent('a\n  b\n')))
print('dedent5', repr(textwrap.dedent('')))
print('dedent6', repr(textwrap.dedent('  \n  \n')))
print('indent1', repr(textwrap.indent('a\nb\n', '> ')))
print('indent2', repr(textwrap.indent('a\nb\n', '> ',
                                       lambda line: line.strip())))
print('indent3', repr(textwrap.indent('a\n\nb\n', '--')))

# === shorten ===
print('== shorten')
print('shorten1', repr(textwrap.shorten('hello world foo bar', 10)))
print('shorten2', repr(textwrap.shorten('hello world foo bar', 5)))
print('shorten3', repr(textwrap.shorten('hello world', 20)))
print('shorten4', repr(textwrap.shorten('hello world foo bar', 10,
                                        placeholder='...')))
err('shorten0', textwrap.shorten, 'abc', 0)
err('shortenint', textwrap.shorten, 1, 10)

# === TextWrapper ===
print('== TextWrapper')
w = textwrap.TextWrapper(width=12)
print('tw.width', w.width)
print('tw.wrap', repr(w.wrap('hello world foo bar baz')))
print('tw.fill', repr(w.fill('hello world foo bar baz')))
w2 = textwrap.TextWrapper(width=8, initial_indent='* ',
                          subsequent_indent='  ')
print('tw2.wrap', repr(w2.wrap('hello world foo bar')))
w3 = textwrap.TextWrapper(width=10, max_lines=1, placeholder='~')
print('tw3.wrap', repr(w3.wrap('hello world foo bar')))
print('tw.attrs', w.break_long_words, w.break_on_hyphens,
      w.expand_tabs, w.replace_whitespace, w.drop_whitespace,
      w.fix_sentence_endings)
try:
    w4 = textwrap.TextWrapper(width='x')
    print('twbad made', type(w4).__name__)
    print('twbadwrap', repr(w4.wrap('abc')))
except Exception as e:
    print('twbad', type(e).__name__, str(e))
print('done')
