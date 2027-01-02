import string
def t(n, f):
    try: print(n, repr(f()))
    except Exception as e: print(n, type(e).__name__, e)
t('fmt', lambda: string.Formatter().format('{0.real:>5}{a[1]!r}{{}}',3,a='xy'))
t('parse', lambda: list(string.Formatter().parse('a{b!r:>{w}}c{}')))
t('caps', lambda: (string.capwords('a bc  d'), string.ascii_letters, string.punctuation))
