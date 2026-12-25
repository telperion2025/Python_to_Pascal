"""What Beautiful Soup 4 makes of a number of pages, for test_SoupX.pas.

Writes units/extras/SoupX/soupx_goldens.inc (markup, text and selections
of each page) and units/extras/SoupX/soupx_entities.inc (the entities of
HTML 4). Recorded with beautifulsoup4 4.15.0, soupsieve 4.1.6 and the
"html.parser" builder.

Usage: python3.12 src/soupx_goldens.py   (needs beautifulsoup4)
"""

import warnings
from html.entities import codepoint2name
from pathlib import Path

from bs4 import BeautifulSoup
from soupsieve import SelectorSyntaxError

from pascal_literals import pas

HERE = Path(__file__).resolve().parent.parent / 'units' / 'extras' / 'SoupX'

DORMOUSE = """<html><head><title>The Dormouse's story</title></head>
<body>
<p class="title"><b>The Dormouse's story</b></p>

<p class="story">Once upon a time there were three little sisters; and their names were
<a href="http://example.com/elsie" class="sister" id="link1">Elsie</a>,
<a href="http://example.com/lacie" class="sister" id="link2">Lacie</a> and
<a href="http://example.com/tillie" class="sister big" id="link3">Tillie</a>;
and they lived at the bottom of a well.</p>

<p class="story">...</p>
"""

PAGES = [
    DORMOUSE,
    '<html><body><pre> a <b>x</b>\n</pre><p>t<br>u<i>k</i></p>'
    '<!-- c --></body></html>',
    '<!DOCTYPE html><!----><p class="">&foo; &#0;&#65z</p>'
    '<p class="b  a" id=q>',
    '<p>&lt;&amp;&gt; &eacute;&notin;&notit; &copy &#128; &#x263A; '
    '&#xD800; &#1114112; &#x; &;</p>',
    '<a title=\'say "hi"\' b="it\'s" c=\'"both" &#39;\'>x</a>',
    '<br/><br></br><img src=a><hr></p></div><td>loose',
    '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</style>'
    '<p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt></ruby>',
    '<meta charset="iso-8859-1"><meta http-equiv="Content-Type" '
    'content="text/html; charset=latin-1"><meta content="x; charset=y">',
    '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!ELEMENT x><p>after</p>',
    '<input disabled value="" CHECKED type=Checkbox a=1 a=2>'
    '<option selected>1<option>2',
    '<div>\n  <p>one</p>\n\n  <p> </p>\t<textarea> \n </textarea>\n</div>\n',
    '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>'
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A &amp; B </td></tr>'
    '<tr class="r alt"><td>2</td><td>C<br>D</td></tr><tr><td>3</td>'
    '<td></td></tr></tbody></table>',
    '<UL Class="X y"><LI>a<li>b<LI id=C>c</UL>',
    '<p>caf\u00e9 \u2264\u0338 \u00a0 \u2014 "q" &amp;amp; &amp;foo; '
    '&amp;#12; &amp;x</p><a href="?a=1&amp;b=2&amp;lt;">\u00df</a>',
    '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"></p>'
    '<p id="e"> </p><span id="f">x y</span><p id="g" lang="en-US" '
    'data-x="one two">zz</p></div>',
    '<fieldset disabled><legend><input id=1></legend><input id=2></fieldset>'
    '<select><option id=3 selected>a<option disabled id=4>b</select><button id=5>',
    '',
    'plain text',
    ' \n ',
]

SELECTORS = [
    'p', 'P', '*', '#link1', '.sister', 'a.sister.big', 'p > b', 'body a',
    'p a, title', '#link1 ~ a', '#link1 + a', 'a[href]', '[id=link2]',
    'a[href="http://example.com/elsie"]', 'a[href^="http://"]',
    'a[href$=tillie]', 'a[href*=".com/l"]', '[class~=sister]',
    '[lang|=en]', '[data-x~=two]', '[data-x~="one two"]', 'p[class!=story]',
    'tr:nth-child(1)', 'tr:nth-child(2n+1)', 'td:nth-of-type(odd)',
    'td:nth-last-child(1)', 'tr:nth-child( -n + 2 )', 'tr:not(.r)',
    'tr:nth-child(2 of .r)', 'tr:nth-last-child(-n+1 of .r)', 'p:first-child',
    'p:last-child', 'p:only-child', 'p:first-of-type', 'p:last-of-type',
    'p:only-of-type', ':root', ':empty', 'p:empty', 'div:has(> p)',
    'div:has(p#c)', 'p:has(+ p)', 'tr:has(~ .alt)', ':is(b, i, title)',
    ':is()', ':where(p,)', 'a:-soup-contains("Lacie")',
    'p:-soup-contains(sisters, one)', 'p:-soup-contains-own("...")',
    'div > div > p', 'div p:not(:empty):not([lang])', 'ul li', '.X', '.x',
    '[type=checkbox]', '[type="checkbox" s]', '[ID=C i]', 'input:checked',
    ':checked', ':disabled', ':enabled', 'a:link', 'a:hover', '*|p',
    'svg|p', '\\#x, #\\43 ', 'thead td + td', 'td/**/,/* c */th', ':scope',
    ':scope > p', 'p:nth-child(even)', 'p:nth-child(+3n-1)',
    'p::before', 'p >', '> p', 'p,,a', '', 'p:foo', 'p:nth-child(x)',
    'p:not()', 'a[href', 'p)', 'p:is(a', '#1', '.a..b', 'a[href=http://x]',
    ':required', ':optional', 'p:is', 'div:has()', 'div:has(p:has(a))',
]


def wrap(items):
    lines, cur = [], '   '
    for i, item in enumerate(items):
        piece = ' ' + item + (',' if i < len(items) - 1 else ');')
        if len(cur) + len(piece) > 78:
            lines.append(cur)
            cur = '   '
        cur += piece
    return '\n'.join(lines + [cur])


def entities():
    items = sorted(codepoint2name.items())
    last = len(items) - 1
    numbers = wrap([str(cp) for cp, _ in items])
    names = wrap([f"'{name}'" for _, name in items])
    return ('{ The entities of HTML 4 (html.entities.codepoint2name): their '
            'names are\n  used before those of HTML 5. Written by '
            'src/soupx_goldens.py. }\n\nconst\n'
            f'  HTML4_CPS: array[0..{last}] of Integer = (\n{numbers}\n\n'
            f'  HTML4_NAMES: array[0..{last}] of string = (\n{names}\n')


def number_of(soup):
    """The tags of a page have the numbers 0, 1, 2... in their order."""
    return {id(tag): i for i, tag in enumerate(soup.find_all(True))}


def select(page, selector):
    soup = BeautifulSoup(page, 'html.parser')
    numbers = number_of(soup)
    try:
        return ' '.join(str(numbers[id(t)]) for t in soup.select(selector))
    except (SelectorSyntaxError, NotImplementedError):
        return 'error'


def main():
    warnings.simplefilter('ignore')
    out = ['{ What Beautiful Soup 4.15.0 makes of these pages. Written by '
           'src/soupx_goldens.py. }', '', 'type',
           '  TSoupGolden = record',
           '    Page, Plain, Html, Html5, Raw, Pretty, Text, Strings: '
           'string;', '  end;', '', 'const',
           f'  SOUP_GOLDENS: array[0..{len(PAGES) - 1}] of TSoupGolden = (']
    rows = []
    for page in PAGES:
        soup = BeautifulSoup(page, 'html.parser')
        fields = {
            'Page': page, 'Plain': soup.decode(),
            'Html': soup.decode(formatter='html'),
            'Html5': soup.decode(formatter='html5'),
            'Raw': soup.decode(formatter=None),
            'Pretty': soup.prettify(), 'Text': soup.get_text(),
            'Strings': '|'.join(soup.stripped_strings)}
        rows.append('    (' + ';\n     '.join(
            f'{name}: {pas(value)}' for name, value in fields.items()) + ')')
    out += [',\n'.join(rows) + ');', '']
    last = len(SELECTORS) - 1
    out += [f'  SOUP_SELECTORS: array[0..{last}] of string = (',
            ',\n'.join('    ' + pas(s) for s in SELECTORS) + ');', '',
            '  { the numbers of the tags that each selector finds on each '
            'page }',
            f'  SOUP_SELECTED: array[0..{len(PAGES) - 1}, 0..{last}] of '
            'string = (']
    out.append(',\n'.join(
        '    (' + wrap([pas(select(page, s)) for s in SELECTORS])[4:-2] + ')'
        for page in PAGES) + ');')
    (HERE / 'soupx_goldens.inc').write_text('\n'.join(out) + '\n')
    (HERE / 'soupx_entities.inc').write_text(entities())


if __name__ == '__main__':
    main()
