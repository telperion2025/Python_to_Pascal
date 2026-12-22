"""Generate units/fpc/Locale/locale_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 -X utf8=0 src/locale_goldens.py

The steps are "verb|argument|...", as netscript.py writes them. The scripts
from '= Compiled' on need locales, which 'compile' makes with localedef in a
new directory; the test leaves these scripts out if there is no localedef.
Values are Python literals:

    set|CATEGORY|NAME     setlocale; without NAME it asks
    tuple|CATEGORY|LANGUAGE|ENCODING
    conv|NAME=VALUE...    _override_localeconv
    format|OPTIONS|FORMAT|VALUES    OPTIONS has g and m
    currency|OPTIONS|VALUE          OPTIONS has g, i, and n for no symbol
    env|NAME|VALUE        in the environment
    mo|PATH|HEX           writes a message catalog"""

import ast
import os
import shutil
import subprocess
import tempfile

import netscript

locale = netscript.module('locale')
CATEGORIES = {n[3:]: getattr(locale, n) for n in dir(locale)
              if n.startswith('LC_')}
VARIABLES = ('LC_ALL', 'LC_CTYPE', 'LANG', 'LANGUAGE')


def flat(conv):
    return '\n'.join('%s=%r' % kv for kv in sorted(conv.items()))


class Runner(netscript.Runner):
    directory = None

    def __init__(self):
        super().__init__(None)
        self.end()

    def error(self, e):
        name = type(e).__name__
        # a KeyError shows its key like a message in the port
        return '%s: %s' % (name, e)

    def end(self):
        locale._override_localeconv = {}
        for v in VARIABLES + ('LOCPATH',):
            os.environ.pop(v, None)
        locale.setlocale(locale.LC_ALL, 'C')
        locale.textdomain('messages')
        if self.directory:
            shutil.rmtree(self.directory)
            self.directory = None
        return ''

    def do_set(self, category, name=None):
        return locale.setlocale(CATEGORIES[category], name)

    def do_setnumber(self, category):
        return locale.setlocale(int(category))

    def do_tuple(self, category, language, encoding):
        return locale.setlocale(CATEGORIES[category],
                                (language or None, encoding or None))

    def do_get(self, category='CTYPE'):
        return locale.getlocale(CATEGORIES[category])

    def do_env(self, name, value):
        os.environ[name] = value
        return ''

    def do_default(self, *variables):
        if variables:
            return locale.getdefaultlocale(variables)
        return locale.getdefaultlocale()

    def do_reset(self, category='ALL'):
        locale.resetlocale(CATEGORIES[category])
        return ''

    def do_encoding(self):
        return locale.getencoding()

    def do_preferred(self, do_setlocale='1'):
        return locale.getpreferredencoding(do_setlocale == '1')

    def do_localeconv(self):
        return flat(locale.localeconv())

    def do_conv(self, *items):
        locale._override_localeconv = {
            k: ast.literal_eval(v) for k, _, v in
            (i.partition('=') for i in items)}
        return ''

    def do_format(self, options, fmt, values):
        return locale.format_string(fmt, ast.literal_eval(values),
                                    'g' in options, 'm' in options)

    def do_currency(self, options, value):
        return locale.currency(float(value), 'n' not in options,
                               'g' in options, 'i' in options)

    def do_str(self, value):
        return locale.str(float(value))

    def do_atof(self, text):
        return repr(locale.atof(text))

    def do_atoi(self, text):
        return locale.atoi(text)

    def do_delocalize(self, text):
        return locale.delocalize(text)

    def do_localize(self, options, text):
        return locale.localize(text, 'g' in options, 'm' in options)

    def do_normalize(self, *names):
        return '\n'.join(map(locale.normalize, names))

    def do_parse(self, name):
        return locale._parse_localename(name)

    def do_build(self, language='', encoding=''):
        return locale._build_localename((language or None, encoding or None))

    def do_windows(self, number):
        return locale.windows_locale.get(int(number, 16), '')

    def do_coll(self, a, b):
        r = locale.strcoll(a, b)
        return (r > 0) - (r < 0)

    def do_sort(self, *words):
        # by the keys, which must be the order of strcoll as well
        res = sorted(words, key=locale.strxfrm)
        for a, b in zip(res, res[1:]):
            assert locale.strcoll(a, b) <= 0
        return ' '.join(res)

    def do_xfrm(self, text=''):
        return locale.strxfrm(text)

    def do_info(self, *names):
        return '\n'.join(
            '%s=%s' % (n, locale.nl_langinfo(
                getattr(locale, n) if n[0].isalpha() else int(n)))
            for n in names)

    def do_compile(self, *names):
        self.directory = tempfile.mkdtemp()
        os.environ['LOCPATH'] = self.directory
        for name in names:
            source, _, charmap = name.partition('.')
            charmap, at, modifier = charmap.partition('@')
            # the C library looks for UTF-8 in utf8 as well
            path = os.path.join(self.directory, source + '.' + charmap
                                .replace('-', '').lower() + at + modifier)
            subprocess.run(['localedef', '-i', source + at + modifier,
                            '-f', charmap, path], check=False)
        return ''

    def do_mo(self, path, data):
        path = os.path.join(self.directory, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as f:
            f.write(bytes.fromhex(data))
        return ''

    def do_gettext(self, message=''):
        return locale.gettext(message)

    def do_dgettext(self, domain, message):
        return locale.dgettext(domain or None, message)

    def do_dcgettext(self, domain, message, category):
        return locale.dcgettext(domain or None, message,
                                CATEGORIES[category])

    def do_textdomain(self, domain=''):
        return locale.textdomain(domain or None)

    def do_bind(self, domain='', directory=''):
        if directory:
            directory = self.directory
        r = locale.bindtextdomain(domain, directory or None)
        return r.replace(self.directory, '<dir>')

    def do_codeset(self, domain, codeset=''):
        return locale.bind_textdomain_codeset(domain, codeset or None)


def catalog(messages):
    """a .mo file, in hexadecimal"""
    import struct
    ids = sorted(messages)
    n = len(ids)
    offset = 28 + 16 * n
    tables, data = [[], []], b''
    for k, texts in enumerate((ids, [messages[i] for i in ids])):
        for t in texts:
            b = t.encode()
            tables[k] += [len(b), offset + len(data)]
            data += b + b'\0'
    return (struct.pack('<7I', 0x950412de, 0, n, 28, 28 + 8 * n, 0, 0) +
            struct.pack('<%dI' % (4 * n), *tables[0], *tables[1]) +
            data).hex()


def names():
    """all the names that the tables have, some made harder"""
    all_names = sorted(locale.locale_alias)
    res = []
    for i in range(0, len(all_names), 40):
        res.append('normalize|' + '|'.join(all_names[i:i + 40]))
    words = ('en', 'EN_us', 'de_DE', 'sr_RS@latin', 'sr@cyrillic', 'ca_ES',
             'ja', 'ru', 'ks_IN', 'nosuch', 'c', 'POSIX', 'french', '')
    encodings = ('UTF-8', 'utf8', 'latin1', 'ISO-8859-1', 'iso8859_15',
                 'cp1252', 'windows-1251', 'ujis', 'eucJP', 'Shift_JIS',
                 'koi8-r', 'ascii', '88591', 'x-unknown', 'en', 'a.b', '--')
    for w in words:
        w, at, m = w.partition('@')
        line = []
        for e in encodings:
            line += [w + '.' + e + at + m, w + ':' + e + '@euro',
                     w + '.' + e + '@foo']
        res.append('normalize|' + '|'.join(
            line + [w + '@euro', w + '@foo', w + '@latin', w + '@', w + '.']))
    return '\n'.join(res)


EN = ("decimal_point='.'|thousands_sep=','|grouping=[3, 3, 0]|"
      "mon_decimal_point='.'|mon_thousands_sep=','|mon_grouping=[3, 3, 0]|"
      "currency_symbol='$'|int_curr_symbol='USD '|frac_digits=2|"
      "int_frac_digits=2|p_cs_precedes=1|n_cs_precedes=1|p_sep_by_space=0|"
      "n_sep_by_space=0|p_sign_posn=1|n_sign_posn=1|positive_sign=''|"
      "negative_sign='-'")
FR = ("decimal_point=','|thousands_sep=' '|grouping=[3, 3, 0]|"
      "mon_decimal_point=','|mon_thousands_sep=' '|mon_grouping=[3, 3, 0]|"
      "currency_symbol='\u20ac'|int_curr_symbol='EUR '|frac_digits=2|"
      "int_frac_digits=2|p_cs_precedes=0|n_cs_precedes=0|p_sep_by_space=1|"
      "n_sep_by_space=1|p_sign_posn=1|n_sign_posn=1|positive_sign=''|"
      "negative_sign='-'")
NARROW = "thousands_sep='\u202f'|grouping=[3, 0]|decimal_point='\u066b'"

FORMATS = r'''format||%f|1e9
format|g|%f|1e9
format|g|%.2f|1234567.891
format|g|%d|1234567
format|g|%d|-1234567
format|g|%+d|1234567
format|g|%i %u|(1000, 2000)
format|g|%10.f|4200
format|g|%-10.f|4200
format|g|%+10.f|-4200
format|g|%-10.f|-4200
format|g|%15d|1234567
format|g|%-15d<|1234567
format|g|%015d|1234567
format|g|%012.2f|-1234.5
format|g|%e|1234567.0
format|g|%G|1234567.0
format|g|%.12g|1234567.5
format|g|%x %o %X|(100000, 100000, 100000)
format|g|%s %r|(1234567.5, 'a.b')
format|g|%d%%|12345
format|g|%5.*f|(3, 12345.6789)
format|g|%*.*f|(15, 2, 12345.6789)
format|g|%*d|(12, 1234567)
format|gm|%.2f|1234567.891
format|gm|%d items|1234567
format|g|%(a)d and %(b).1f %%|{'a': 12345, 'b': 6789.25}
format|g|%(a)s|{'a': 12345.5}
format|g|none|()
format|g|%d|0
format|g|%d|999
format|g|%d|1000
format|g|%d|True
format|g|%f|1e300
format|g|%f|float
localize|g|1234567.89
localize|g|-1234567
localize|gm|1234567.89
localize||1234.5
localize|g|12.345.678
localize|g|  1234567  
localize|g|abc1234
delocalize|1,234,567.89
delocalize|1 234 567,89
atof|1,234.5
atof|1 234,5
atof| 12.5 
atof|1e3
atof|x
atoi|1,234
atoi|1 234
atoi|-12
atoi|1.5
str|1234567.891
str|0.1
str|1e100
currency||1234567.891
currency|g|1234567.891
currency|g|-1234567.891
currency|gi|1234567.891
currency|gi|-1234567.891
currency|gn|-1234567.891
currency||0
currency||-0.004'''.replace("format|g|%f|float\n", '')

SIGNS = '\n'.join(
    "conv|%s|p_sign_posn=%d|n_sign_posn=%d|positive_sign='+'|p_cs_precedes=%d|"
    "n_cs_precedes=%d|p_sep_by_space=%d|n_sep_by_space=%d\n"
    'currency|g|1234.5\ncurrency|g|-1234.5\ncurrency|gi|-1234.5\n'
    'currency|n|-1234.5' % (EN, p, p, c, c, 1 - c, 1 - c)
    for p in (0, 1, 2, 3, 4, 127) for c in (0, 1))

SCRIPT = r'''
= The C locale
set|ALL
set|ALL|C
set|NUMERIC|C
set|ALL|no_such_locale
set|ALL|a\x00b
localeconv
get
get|NUMERIC
get|ALL
coll|a|b
coll|b|a
coll|a|a
coll||a
coll|a\x00|a
coll|\xe9|z
xfrm|abc
xfrm|
xfrm|a\x00b
sort|b|B|a|A|_|0
currency||1
FORMATS
end
= Names
NAMES
parse|en_US
parse|de_DE.UTF-8
parse|de_DE@euro
parse|C
parse|POSIX
parse|UTF-8
parse|utf8
parse|C.UTF-8
parse|en_US.UTF-8@foo
parse|xx
parse|xx.yy
parse|xx.yy.zz
parse|sr_RS@latin
parse|LC_CTYPE=C;LC_TIME=C
build|en_US|UTF-8
build|en_US|
build||UTF-8
build||
windows|0409
windows|0407
windows|0436
windows|0c0a
windows|ffff
windows|0
end
= Other conventions
conv|EN
FORMATS
end
conv|FR
FORMATS
end
conv|NARROW
format|g|%d|1234567
format|g|%20.2f|-1234567.891
format|g|%-20.2f<|1234567.891
delocalize|1\xe2\x80\xaf234\xd9\xab5
end
conv|thousands_sep=','|grouping=[3, 2, 0]
format|g|%d|123456789012
format|g|%.1f|1234567.0
end
conv|thousands_sep=','|grouping=[3, 127]
format|g|%d|1234567890
end
conv|thousands_sep=','|grouping=[3]
format|g|%d|1234567890
end
conv|thousands_sep=','|grouping=[1, 2, 3, 0]
format|g|%d|12345678901234
end
conv|thousands_sep=','|grouping=[0]
format|g|%d|1234567890
end
conv|thousands_sep=','|grouping=[127]
format|g|%d|1234567890
end
conv|thousands_sep=''|grouping=[3, 0]
format|g|%d|1234567890
end
conv|thousands_sep='<>'|grouping=[3, 0]
format|g|%15d|1234567
format|g|%-15d|1234567
end
conv|decimal_point=''
delocalize|1,5
str|1.5
end
= Signs of money
SIGNS
end
conv|currency_symbol=''|int_curr_symbol=''|frac_digits=0|int_frac_digits=3
currency||1234.5
currency|i|1234.5
currency||2.5
end
conv|EN|p_cs_precedes=0|int_curr_symbol=''
currency|i|1
end
= Errors of formats
format||%d|()
format||%d %d|1
format||%d|'x'
format||%d|(1, 2)
format||%f|'x'
format||%c|'ab'
format||%(a)d|{'b': 1}
format||%(a)d|5
format||%y|1
format||%|1
format||100% sure|1
format||%.*f|(2,)
format||%*d|1
format||%c%c|('a', 98)
format||%hd %ld %Ld|(1, 2, 3)
format||%#x %#o|(255, 8)
format||% d|5
format||%s|None
format||%s|[1, 2]
format||%(a)s|({'a': 5},)
format||%s and %s|([1, 'a'], 5)
format||%s and %s|([1, 'a'], (2, 3))
format||%s \xc3\xa9 %d|('\xc3\xa9', 5)
end
= Environment (Unix)
default
env|LANG|de_DE.UTF-8
default
env|LC_CTYPE|fr_FR@euro
default
env|LC_ALL|ja_JP.eucJP
default
default|LANG
default|LANGUAGE|LANG
env|LANGUAGE|sv:de:en
default|LANGUAGE
end
env|LANG|nosuch
default
reset
env|LANG|C
default
reset
set|ALL
end
env|LC_ALL|C.UTF-8
set|CTYPE
encoding
preferred
preferred|0
set|CTYPE
set|CTYPE|
encoding
get
end
env|LC_ALL|nosuch
set|ALL|
preferred
encoding
end
coll|\xf0\x9f\x98\x80|\xef\xbd\xa1
setnumber|77
setnumber|-1
info|CODESET|RADIXCHAR|THOUSEP|CRNCYSTR|YESEXPR|NOEXPR
info|DAY_1|DAY_7|ABDAY_1|ABDAY_7|MON_1|MON_12|ABMON_1|ABMON_12
info|AM_STR|PM_STR|D_T_FMT|D_FMT|T_FMT|T_FMT_AMPM
info|ERA|ERA_D_FMT|ERA_D_T_FMT|ERA_T_FMT|ALT_DIGITS
info|999
info|131117
info|131122
gettext|hello
gettext|
textdomain
textdomain|other
textdomain
dgettext||hello
dgettext|other|hello
dcgettext|other|hello|MESSAGES
bind|
set|CTYPE|C.UTF-8
encoding
set|ALL
get|ALL
sort|b|\xc3\xa9|B|a|\xf0\x9f\x98\x80
xfrm|\xc3\xa9\xf0\x9f\x98\x80
tuple|CTYPE|C|UTF-8
tuple|CTYPE||
tuple|CTYPE|C|utf8
tuple|CTYPE|nosuch|
end
= Compiled: German (Unix)
compile|de_DE.UTF-8|de_DE.ISO-8859-1|de_DE.ISO-8859-15@euro
set|ALL|de_DE.UTF-8
get
get|ALL
localeconv
FORMATS
info|CODESET|RADIXCHAR|THOUSEP|CRNCYSTR|YESEXPR|NOEXPR
info|DAY_1|DAY_7|ABDAY_1|MON_3|MON_12|ABMON_3|D_FMT|T_FMT
sort|z|a|\xc3\xa4|A|b|\xc3\x9f|ss|st
tuple|ALL|de_DE|UTF-8
tuple|ALL|de_DE|ISO8859-1
encoding
get
localeconv
info|MON_3|CRNCYSTR
set|CTYPE|C.UTF-8
localeconv
set|ALL|de_DE.ISO-8859-15@euro
localeconv
env|LANG|de_DE.UTF-8
set|ALL|C
set|ALL|
preferred
set|CTYPE|C
preferred
encoding
preferred|0
set|CTYPE
reset
set|ALL
reset|NUMERIC
currency|g|-1234.5
end
= Compiled: other countries (Unix)
compile|en_IN.UTF-8|fr_FR.UTF-8|sv_SE.UTF-8|ja_JP.UTF-8|fa_IR.UTF-8
set|ALL|en_IN.UTF-8
localeconv
format|g|%d|1234567890
currency|g|-1234567.5
set|ALL|fr_FR.UTF-8
localeconv
FORMATS
sort|cote|cot\xc3\xa9|c\xc3\xb4te|c\xc3\xb4t\xc3\xa9|Cote
set|ALL|sv_SE.UTF-8
sort|\xc3\xb6|\xc3\xa5|\xc3\xa4|z|o|a
coll|\xc3\xb6|z
set|ALL|ja_JP.UTF-8
localeconv
currency|g|1234.5
info|ERA_D_FMT|ERA_D_T_FMT|ERA_T_FMT|DAY_2|AM_STR
set|ALL|fa_IR.UTF-8
localeconv
get|TIME
end
= Compiled: messages (Unix)
compile|de_DE.UTF-8
mo|de/LC_MESSAGES/greet.mo|CATALOG
set|ALL|de_DE.UTF-8
bind|greet|dir
bind|greet
gettext|hello
textdomain|greet
gettext|hello
gettext|street
gettext|unknown
dgettext|greet|hello
dgettext|none|hello
dcgettext|greet|hello|MESSAGES
codeset|greet
codeset|greet|UTF-8
codeset|greet
textdomain
end
'''

if __name__ == '__main__':
    for key, value in (
            ('FORMATS', FORMATS), ('NAMES', names()), ('SIGNS', SIGNS),
            ('conv|EN', 'conv|' + EN), ('conv|FR', 'conv|' + FR),
            ('conv|NARROW', 'conv|' + NARROW),
            ('CATALOG', catalog({
                '': 'Content-Type: text/plain; charset=UTF-8\n',
                'hello': 'hallo', 'street': 'Straße'}))):
        SCRIPT = '\n'.join(line.replace(key, value) if
                           line in (key,) or key[:4] == 'conv' or
                           key == 'CATALOG' else line
                           for line in SCRIPT.split('\n'))
    runner = Runner()
    netscript.generate('Locale', runner, SCRIPT)
