#!/usr/bin/env python3
"""What jinja2 3.1.6 makes of many templates, for the tests of Templates.

    python3 src/templates_goldens.py \
        > units/fpc/Templates/templates_goldens.inc
"""
import json
from importlib.metadata import version

import jinja2

DATA = {
    'name': 'core-1', 'empty': '', 'none': None, 'yes': True, 'n': 7,
    'neg': -7, 'x': 2.5, 'zero': 0, 'html': '<a href="x">Tom & \'Jerry\'</a>',
    'words': 'the quick brown fox jumps over the lazy dog',
    'uni': 'h\u00e9llo w\u00f6rld', 'nums': [3, 1, 2, 3], 'nolist': [],
    'mixed': ['b', 'A', 'c', 'a', 'B'],
    'd': {'b': 2, 'a': 1, 'C': 3},
    'vlans': [{'id': 10, 'name': 'users', 'tags': ['x', 'y']},
              {'id': 20, 'name': 'voice', 'tags': []},
              {'id': 30, 'name': 'Guest', 'tags': ['z']}],
    'interfaces': [
        {'name': 'Gi0/1', 'ip': '10.0.0.1', 'mask': 24, 'up': True,
         'site': {'city': 'Bern'}},
        {'name': 'Gi0/2', 'ip': '10.0.1.1', 'mask': 30, 'up': False,
         'site': {'city': 'aarau'}},
        {'name': 'Lo0', 'ip': '1.1.1.1', 'mask': 32, 'up': True,
         'site': {'city': 'Aarau'}}],
    'tree': [{'t': 'a', 'kids': [{'t': 'b', 'kids': []},
                                 {'t': 'c', 'kids': [{'t': 'd',
                                                      'kids': []}]}]},
             {'t': 'e', 'kids': []}],
}

FILES = {
    'base': 'A[{% block head %}base head{% endblock %}]'
            '{% block body %}base {{ n }}{% endblock %}!'
            '{% block foot scoped %}{{ title }}{% endblock %}',
    'child': '{% extends "base" %}lost{% set title = "T" %}'
             '{% block body %}child of {{ super() }}{% endblock %}',
    'grand': '{% extends "child" %}{% block body %}<{{ super() }}>'
             '{{ self.head() }}{% endblock %}',
    'inc': 'inc {{ n }} {{ local }}{% set n = 99 %}',
    'mac': '{% macro port(name, mode="access", vlan=1) -%}\n'
           'interface {{ name }}\n switchport {{ mode }} {{ vlan }}\n'
           '{%- endmacro %}{% set answer = 42 %}{% set _hidden = 1 %}',
    'usesn': '{% macro m() %}[{{ n }}]{% endmacro %}',
    'loopblock': '{% for i in nums %}{% block b scoped %}{{ i }}'
                 '{% endblock %}{% endfor %}',
    'noscope': '{% for i in nums %}{% block b %}({{ i }}){% endblock %}'
               '{% endfor %}',
    'over': '{% extends "loopblock" %}{% block b %}<{{ super() }}>'
            '{% endblock %}',
    'required': '{% block must required %}{% endblock %}',
}

# expressions, each printed alone
PRINTS = r'''
name
missing
none
yes
n + 1
n - 10
n * 2
n / 2
n // 2
neg // 2
neg % 3
n % -3
x // 1
-x % 1
2 ** 10
2 ** -1
2 ** 0.5
2 ** 3 ** 2
-2 ** 2
7.0
1e3
1_000
0x1F + 0o17 + 0b11
1.5e-7
12345678901234567.0
n + 0.1
"a" + 'b'
"a" "b"
'it\'s\ttab\x41\u00e9'
"ab" * 3
[1, 2] * 2
[1] + [2]
(1, 2) + (3,)
n ~ "-" ~ x ~ none
1 + 2 ~ 3
"%s has %d (%5.2f)" % (name, n, x)
"%s" % name
n == 7
n == 7.0
yes == 1
none == none
1 < 2 < 3
1 < 2 > 5
3 in nums
4 not in nums
"ore" in name
"b" in d
not missing
missing == missing
n and x
zero or "other"
missing or "default"
not (n and zero)
"a" if n else "b"
"a" if zero else "b"
"a" if zero
"a" if zero else "b" if zero else "c"
nums
nums[0]
nums[-1]
nums[9]
nums.0
nums[1:]
nums[:-1]
nums[::2]
nums[::-1]
nums[2:0:-1]
name[1:3]
uni[1]
uni[::-1]
(1, 2, "x")[1:]
()
(1,)
[]
{}
{"a": 1, "b": [1, 2.5, none, true]}
{"a": 1}.a
d
d.a
d["b"]
d.nothing
d.items() | list
d.keys() | list
d.values() | list
d.get("a")
d.get("z", 5)
d.get("z")
vlans[0].name
vlans[0]["tags"][1]
vlans | length
name.upper()
name.title()
name | title
"a-b c(d) [e] it's x1y" | title
"a-b c(d) [e] it's x1y".title()
"hELLO wORLD".capitalize()
"hELLO wORLD" | capitalize
"  x ".strip() ~ "|"
"xxaxx".strip("x")
"xxaxx".lstrip("x")
"xxaxx".rstrip("x")
"a,b,,c".split(",")
"a,b,,c".split(",", 1)
" a  b ".split()
"a\nb\n".splitlines()
"-".join(["a", "b"])
name.startswith("core")
name.endswith(("2", "1"))
name.replace("o", "0")
"aXbXc".replace("X", "", 1)
name.find("r")
name.find("z")
"banana".count("an")
"42".isdigit()
"-42".zfill(6)
"ab".ljust(5) ~ "|"
"ab".rjust(5, "*")
"ab".center(5, "*")
"abc".center(6, "*")
"{} and {x:>4}".format(1, x="y")
nums.index(2)
nums.count(3)
range(5) | list
range(1, 10, 3) | list
range(5, 0, -2) | list
dict(a=1, b="x")
dict(d, a=9)
missing | default("none given")
empty | default("none given")
empty | default("none given", true)
none | d("x", boolean=true)
missing.sub | default("x")
name | upper
"ABC" | lower
"  x " | trim ~ "|"
"xxaxx" | trim("x")
"ab" | center(7) ~ "|"
"abc" | center(8) ~ "|"
"a\nb\n\nc" | indent
"a\nb\n\nc" | indent(2, true)
"a\nb\n\nc" | indent(2, blank=true)
"a\nb" | indent(">>")
"a\nb\n" | indent(1) ~ "|"
words | truncate(20)
words | truncate(20, true)
words | truncate(20, end="")
words | truncate(40)
words | truncate(39, leeway=0)
"foo bar baz qux" | truncate(11)
words | wordwrap(16)
"averyveryverylongword x" | wordwrap(8)
"averyveryverylongword x" | wordwrap(8, false)
"one two\nthree four" | wordwrap(5, wrapstring="/")
words | wordcount
words | replace("the", "a")
words | replace("the", "a", 1)
"%s-%03d" | format("a", 5)
5 | string ~ 6
html | escape
html | e | e
html | forceescape
html | safe
"<b>Bold</b> &amp;  <!-- no --> text" | striptags
"a b/c?d=\u00e9&" | urlencode
{"a": "b c", "d": "1/2"} | urlencode
[("a", 1), ("b", "x y")] | urlencode
d | tojson
html | tojson
vlans[0] | tojson(indent=2)
[1.0, none, true, "\u00e9"] | tojson
"42" | int
" 42 " | int
"42.9" | int
"x" | int
"x" | int(5)
"0x1f" | int(base=16)
"1f" | int(0, 16)
"101" | int(base=2)
x | int
none | int
"3.5" | float
"x" | float
"x" | float(1.5)
7 | float
"1e3" | int
42.55 | round
42.55 | round(1)
42.55 | round(1, "floor")
42.51 | round(1, "ceil")
-42.55 | round(1, "floor")
2.5 | round
7 | round
1234 | round(-2)
1234.5 | round(-2)
7 | round(1, "ceil")
neg | abs
-2.5 | abs
0 | filesizeformat
1 | filesizeformat
999 | filesizeformat
1000 | filesizeformat
1536 | filesizeformat(true)
123456789 | filesizeformat
123456789 | filesizeformat(true)
"5000" | filesizeformat
1.5e30 | filesizeformat
nums | length
uni | length
d | count
missing | length
d | list
"abc" | list
nums | first
nums | last
nolist | first
uni | last
nums | join(", ")
mixed | join
vlans | join(", ", attribute="name")
[1, none, 2.5] | join("-")
nums | reverse | list
"abc\u00e9" | reverse
nums | sum
vlans | sum(attribute="id")
nums | sum(start=10)
vlans | sum("id", 1)
nums | max
nums | min
mixed | max
mixed | min(case_sensitive=true)
(vlans | max(attribute="id")).name
nolist | min
nums | sort
nums | sort(reverse=true)
nums | sort(true)
mixed | sort
mixed | sort(case_sensitive=true)
mixed | sort(reverse=true)
vlans | sort(attribute="name") | map(attribute="id") | list
interfaces | sort(attribute="up,name") | map(attribute="name") | list
interfaces | sort(attribute="site.city") | map(attribute="name") | join(" ")
d | dictsort
d | dictsort(true)
d | dictsort(by="value")
d | dictsort(false, "value", true)
d | items | list
missing | items | list
mixed | unique | list
mixed | unique(true) | list
vlans | map(attribute="tags.0", default="-") | list
vlans | map(attribute="name") | map("upper") | join(",")
["a", "b"] | map("replace", "a", "z") | list
nums | select("odd") | list
nums | reject("odd") | list
nums | select | list
[0, 1, "", "x"] | select | list
nums | select("gt", 1) | list
nums | select(">", 2) | list
nums | select("in", [1, 2]) | list
interfaces | selectattr("up") | map(attribute="name") | list
interfaces | rejectattr("up") | map(attribute="name") | list
interfaces | selectattr("mask", "ge", 30) | map(attribute="ip") | list
interfaces | selectattr("site.city", "equalto", "Bern") | list | length
interfaces | selectattr("nope", "defined") | list
interfaces | selectattr("nope", "undefined") | list | length
range(7) | batch(3) | list
range(7) | batch(3, "-") | list
range(7) | slice(3) | list
range(7) | slice(3, "-") | list
d | attr("a")
n is defined
missing is defined
missing is undefined
missing is not defined
none is none
n is none
7 is odd
7 is even
n is divisibleby 7
n is divisibleby(3)
n is number
x is number
x is float
n is integer
yes is integer
yes is boolean
yes is true
yes is false
zero is false
name is string
d is mapping
nums is mapping
nums is sequence
d is sequence
n is sequence
name is iterable
n is iterable
name is lower
"ABC" is upper
"1" is upper
n is eq 7
n is ne(7)
n is lt 8
n is ge 8
"a" is in "abc"
4 is in nums
none is sameas none
yes is sameas true
"upper" is filter
"nothing" is filter
"odd" is odd or true
nums is callable
n is not odd and true
n is odd and not zero
(n is odd) ~ "!"
-1 | abs
-n | abs
n + 1 | string
"a" ~ "b" | upper
[1, 2] == [1, 2]
[1, 2] == (1, 2)
{"a": 1} == dict(a=1.0)
[1, 2] < [1, 3]
"abc" < "abd"
{"a": {"b": {"c": 5}}}.a.b.c
[[1, 2], [3, 4]] | map("last") | list
[[1, 2], [3]] | map("join", "-") | list
[1, 2, 3, ] | length
"a" in ["a", "b"] and "c" not in "ab"
nums | map("string") | join("+") | upper | length
uni | upper | lower | length
"x" * 0
1, 2
'''

# whole templates
TEXTS = [
    'plain text\n',
    'two ends\n\n',
    'dos\r\nlines\r\n{{ n }}\r\n',
    'a {# comment {{ n }} #} b',
    'a {#- c -#} b',
    '{% raw %}{{ n }} {% if %}{% endraw %}!',
    'x {%- raw -%} {{ a }} {%- endraw -%} y',
    '{ { % } }} %} {',
    '{{ "}}" }}{{ "%}" }}',
    '{{ {"a": {"b": 1}}["a"] }}',
    '  {%- if n %}  yes  {%- endif -%}  \n  z',
    'a\n  {{- n -}}  \n b',
    '{% if n > 5 %}\nbig\n{% endif %}\nend',
    '  {% if n > 5 %}\n    big\n  {% endif %}\n  end\n',
    '  {%+ if n > 5 %}\n    big\n  {% endif +%}\n  end\n',
    '  {# c #}\n  x {# d #}\n{% set a = 1 %}\n\n{{ a }}\n',
    '\t{% raw %}\n  a\n  {% endraw %}\nb',
    'x  {% if n %}y{% endif %}\n {{ n }}\nz',
    '{% if zero %}a{% elif n == 7 %}b{% else %}c{% endif %}',
    '{% if missing %}a{% else %}c{% endif %}',
    '{% if zero %}a{% elif none %}b{% endif %}.',
    '{% for i in nums %}{{ i }}{% if not loop.last %},{% endif %}'
    '{% endfor %}',
    '{% for i in nolist %}x{% else %}none{% endfor %}',
    '{% for i in missing %}x{% else %}none{% endfor %}',
    '{% for v in vlans if v.tags %}{{ loop.index }}/{{ loop.length }} '
    '{{ v.name }};{% endfor %}',
    '{% for v in vlans if v.id > 99 %}x{% else %}no{% endfor %}',
    '{% for k, v in d.items() %}{{ k }}={{ v }} {% endfor %}',
    '{% for k, v in d | dictsort %}{{ k }}={{ v }} {% endfor %}',
    '{% for a, (b, c) in [(1, (2, 3))] %}{{ a }}{{ b }}{{ c }}'
    '{% endfor %}',
    '{% for k in d %}{{ k }}{% endfor %}',
    '{% for c in "h\u00e9" %}[{{ c }}]{% endfor %}',
    '{% for i in 1, 2, 3 %}{{ i }}{% endfor %}',
    '{% for i in range(3) %}{{ loop.index0 }}{{ loop.revindex }}'
    '{{ loop.revindex0 }}{{ loop.first }}{{ loop.last }}|{% endfor %}',
    '{% for i in range(5) %}{{ loop.cycle("odd", "even") }} {% endfor %}',
    '{% for i in [1, 1, 2, 2, 1] %}{% if loop.changed(i) %}{{ i }}'
    '{% endif %}{% endfor %}',
    '{% for i in nums %}{{ loop.previtem }}<{{ i }}>{{ loop.nextitem }} '
    '{% endfor %}',
    '{% for i in [1, 2] %}{% for j in [3, 4] %}{{ loop.index }}'
    '{{ i }}{{ j }} {% endfor %}{{ loop.index }};{% endfor %}',
    '{% for i in tree recursive %}{{ i.t }}{{ loop.depth }}'
    '{% if i.kids %}({{ loop(i.kids) }}){% endif %}{% endfor %}',
    '{% set a = 1 %}{% for i in nums %}{% set a = i %}{% endfor %}{{ a }}',
    '{% set a = 1 %}{% if n %}{% set a = 2 %}{% endif %}{{ a }}',
    '{% set ns = namespace(total=0, seen=[]) %}{% for i in nums %}'
    '{% set ns.total = ns.total + i %}{% set ns.new = i %}{% endfor %}'
    '{{ ns.total }} {{ ns.new }} {{ ns.old }}',
    '{% set a, b = 1, "x" %}{{ a }}{{ b }}',
    '{% set t = 1, 2 %}{{ t }}',
    '{% set b %}one {{ n }}{% endset %}{{ b }}{{ b | length }}',
    '{% set b | upper | replace("O", "0") %}one{% endset %}{{ b }}',
    '{% with a = 1, b = n %}{{ a + b }}{% endwith %}{{ a }}',
    '{% with %}{% set z = 1 %}{{ z }}{% endwith %}{{ z }}',
    '{% macro f(a, b=2, c="z") %}{{ a }}{{ b }}{{ c }}{% endmacro %}'
    '{{ f(1) }} {{ f(1, c=3) }} {{ f() }} {{ f(b=1, a=2) }} '
    '{{ f(*[7, 8]) }} {{ f(**{"a": 5}) }}',
    '{% macro f(a) %}{{ a }}{{ varargs }}{{ kwargs }}{% endmacro %}'
    '{{ f(1, 2, 3, k=4) }}',
    '{% macro f(a, b=a) %}{{ a }}{{ b }}{% endmacro %}{{ f(1) }}',
    '{% macro f() %}{{ n }}{{ later }}{% endmacro %}{% set later = 5 %}'
    '{{ f() }}',
    '{% macro fact(k) %}{{ k * (fact(k - 1) | int) if k > 1 else 1 }}'
    '{% endmacro %}{{ fact(6) }}',
    '{% macro box(t) %}<{{ t }}>{{ caller() }}</{{ t }}>{% endmacro %}'
    '{% call box("b") %}in {{ n }}{% endcall %}',
    '{% macro each(l) %}{% for i in l %}{{ caller(i, loop.index) }}'
    '{% endfor %}{% endmacro %}{% call(x, y=0) each(nums) %}{{ x }}:'
    '{{ y }} {% endcall %}',
    '{% macro f() %}{{ caller is defined }}{% endmacro %}{{ f() }}',
    '{% filter upper %}abc {{ name }}{% endfilter %}',
    '{% filter replace("a", "b") | upper %}aXa{% endfilter %}',
    '{% include "inc" %} {{ n }}',
    '{% set local = 1 %}{% include "inc" %}',
    '{% for local in [1, 2] %}{% include "inc" %};{% endfor %}',
    '{% include "inc" without context %}',
    '{% include "nope" ignore missing %}.',
    '{% include ["nope", "inc"] %}',
    '{% include ["nope", "no"] ignore missing with context %}.',
    '{% import "mac" as m %}{{ m.port("Gi1") }}\n{{ m.answer }}'
    '{{ m._hidden }}',
    '{% from "mac" import port, answer as a %}{{ port("Gi1", "trunk", '
    'vlan=5) }}{{ a }}',
    '{% from "mac" import nothing %}{{ nothing is defined }}',
    '{% import "usesn" as u %}{{ u.m() }}',
    '{% import "usesn" as u with context %}{{ u.m() }}',
    '{% extends "base" %}',
    '{% include "child" %}',
    '{% include "grand" %}',
    '{% include "over" %}',
    '{% include "loopblock" %}',
    '{% include "noscope" %}',
    '{% extends "base" %}{% block head %}{% endblock head %}'
    '{% block body %}{{ self.head() }}x{% endblock %}'
    '{% block foot %}{% set q = 2 %}{{ q }}{% endblock %}',
    '{% if yes %}{% extends "base" %}{% endif %}',
    '{% for i in interfaces %}\ninterface {{ i.name }}\n'
    '  ip address {{ i.ip }}/{{ i.mask }}\n'
    '  {% if not i.up %}\n  shutdown\n  {% endif %}\n{% endfor %}\nend\n',
    '{% for city, group in interfaces | groupby("site.city") %}'
    '{{ city }}: {{ group | map(attribute="name") | join(",") }}; '
    '{% endfor %}',
    '{% for g in interfaces | groupby("up") %}{{ g.grouper }}='
    '{{ g.list | length }} {% endfor %}',
    '{% for g in interfaces | groupby("site.city", case_sensitive=true) %}'
    '{{ g.grouper }} {% endfor %}',
    '{% for g in vlans | groupby("nope", default="?") %}{{ g.grouper }}'
    '{{ g.list | length }}{% endfor %}',
    '{{ n -}}\n\n  {{- x }}',
    '{% if n is defined and n is odd %}ok{% endif %}',
    '{{\n  n\n}}',
]

ERRORS = [
    '{{ missing.sub }}', '{{ missing + 1 }}', '{{ none.a.b }}',
    '{{ missing() }}', '{{ 1 / 0 }}', '{{ 1 + "a" }}', 
    '{{ n() }}', '{% if %}', '{% if n %}',
    '{{ n', '{% endif %}', '{% nothing %}', '{{ n n }}', '{{ }}',
    '{% for i in n %}{% endfor %}', '{% for a, b in [1] %}{% endfor %}',
    '{% for a, b in [(1, 2, 3)] %}{% endfor %}', '{{ (1 }}', '{{ 1) }}',
    '{# no end', '{% raw %}x', '{% include "nope" %}',
    '{% extends "nope" %}', '{% include "required" %}',
    '{% block a %}{% endblock %}{% block a %}{% endblock %}',
    '{{ super() }}', '{% set n.a = 1 %}', '{{ f(a=1, 2) }}',
    '{{ [1, "a"] | sort }}', '{{ n | length }}', '{% set 5 = 1 %}',
    '{{ "abc }}', '{% macro f(a=1, b) %}{% endmacro %}',
    '{% for i in [1] %}{{ loop([2]) }}{% endfor %}', '{{ "%d" % "a" }}',
    '{% call n %}{% endcall %}', '{{ nums.index(99) }}',
    '{{ n is odd is even }}', '{% from "mac" import _hidden %}',
]

# for the options of an environment
STRICT = ['{{ missing }}', '{{ missing | default(1) }}', '{{ d.nope }}',
          '{% if missing %}{% endif %}', '{{ missing is defined }}',
          '{% for i in missing %}{% endfor %}', '{{ missing == 1 }}',
          '{{ missing | upper }}', '{{ missing ~ "a" }}',
          '{{ missing or 1 }}', '{{ d.a }}', '{{ "a" if zero }}']
ESCAPE = ['{{ html }}', '{{ html | safe }}', '{{ html | e }}',
          '{{ html | upper }}', '{{ "<b>" | safe ~ html }}',
          '{{ "<b>" ~ html }}', '{{ "<b>" | safe + "<i>" }}',
          '{{ ["<", ">" | safe] | join("&") }}',
          '{{ ["<", ">"] | join("&") }}',
          '{% macro f(x) %}<p>{{ x }}</p>{% endmacro %}{{ f("<") }}',
          '{% set b %}<p>{{ html }}{% endset %}{{ b }}',
          '{% filter upper %}<p>{{ "<" }}{% endfilter %}',
          '{% include "base" %}{{ d | tojson }}', '{{ {"a": "<"} }}',
          '{{ "<x>" | safe | replace("x", "y") }}', '{{ html is escaped }}',
          '{{ (html | e) is escaped }}', '{{ html | striptags }}',
          '{{ "<%s>" | safe | format("<") }}', '{{ "<%s>" | safe % "<" }}',
          '{{ ("<x>" | safe).replace("x", "<") }}',
          '{{ "<x>" | safe | replace("x", "<") }}',
          '{{ ("<br>" | safe).join(["<", "a"]) }}', '{{ "<" | join("&") }}',
          '{{ "<a>" | safe | upper }}', '{{ ("<a>" | safe)[0] }}',
          '{{ "<%s %d>" % (html, 5) }}']


def quote(text):
    out, plain = [], ''
    for c in text:
        if c in '\r\n\t\0':
            if plain:
                out.append("'" + plain + "'")
                plain = ''
            out.append('#%d' % ord(c))
        else:
            plain += "''" if c == "'" else c
    if plain or not out:
        out.append("'" + plain + "'")
    whole = ''.join(out)
    # no line of the include file is endless
    lines, line = [], ''
    if len(whole) < 60:
        return whole
    for part in out:
        if part[0] == '#':
            line += part
            continue
        body = part[1:-1]
        while body:
            cut = min(60, len(body))
            while cut < len(body) and (len(body[:cut]) -
                                       len(body[:cut].rstrip("'"))) % 2:
                cut += 1
            if line and line[-1] == "'" or len(line) > 40:
                lines.append(line)
                line = ''
            line += "'" + body[:cut] + "'"
            body = body[cut:]
    lines.append(line)
    return ' +\n      '.join(lines)


def main():
    rows = []

    def record(option, sources, **options):
        env = jinja2.Environment(loader=jinja2.DictLoader(FILES), **options)
        for source in sources:
            try:
                want = env.from_string(source).render(DATA)
            except jinja2.TemplateNotFound:
                want = '\0notfound'
            except jinja2.UndefinedError:
                want = '\0undefined'
            except jinja2.TemplateSyntaxError:
                want = '\0syntax'
            except Exception:
                want = '\0error'
            rows.append((option, source, want))

    record(' ', ['{{ %s }}' % p for p in PRINTS.strip().split('\n')])
    record(' ', TEXTS)
    record(' ', ERRORS)
    record('t', TEXTS, trim_blocks=True)
    record('b', TEXTS, trim_blocks=True, lstrip_blocks=True)
    record('l', TEXTS[:20], lstrip_blocks=True)
    record('k', TEXTS[:4], keep_trailing_newline=True)
    record('s', STRICT, undefined=jinja2.StrictUndefined)
    record('e', ESCAPE, autoescape=True)
    print('{ jinja2 %s, written by src/templates_goldens.py }'
          % version('jinja2'))
    print('const\n  DATA =\n    %s;' % quote(json.dumps(DATA)))
    print('  FILES: array[0..%d] of array[0..1] of string = ('
          % (len(FILES) - 1))
    print(',\n'.join('    (%s,\n      %s)' % (quote(k), quote(v))
                     for k, v in FILES.items()) + ');')
    print('  CASES: array[0..%d] of TCase = (' % (len(rows) - 1))
    print(',\n'.join("    (Option: '%s'; Source: %s;\n      Want: %s)"
                     % (o, quote(s), quote(w)) for o, s, w in rows) + ');')


main()
