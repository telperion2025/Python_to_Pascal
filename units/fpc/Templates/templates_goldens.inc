{ jinja2 3.1.6, written by src/templates_goldens.py }
const
  DATA =
    '{"name": "core-1", "empty": "", "none": null, "yes": true, "' +
      'n": 7, "neg": -7, "x": 2.5, "zero": 0, "html": "<a href=\"x\' +
      '">Tom & ''Jerry''</a>", "words": "the quick brown fox jumps ' +
      'over the lazy dog", "uni": "h\u00e9llo w\u00f6rld", "nums": ' +
      '[3, 1, 2, 3], "nolist": [], "mixed": ["b", "A", "c", "a", "B' +
      '"], "d": {"b": 2, "a": 1, "C": 3}, "vlans": [{"id": 10, "nam' +
      'e": "users", "tags": ["x", "y"]}, {"id": 20, "name": "voice"' +
      ', "tags": []}, {"id": 30, "name": "Guest", "tags": ["z"]}], ' +
      '"interfaces": [{"name": "Gi0/1", "ip": "10.0.0.1", "mask": 2' +
      '4, "up": true, "site": {"city": "Bern"}}, {"name": "Gi0/2", ' +
      '"ip": "10.0.1.1", "mask": 30, "up": false, "site": {"city": ' +
      '"aarau"}}, {"name": "Lo0", "ip": "1.1.1.1", "mask": 32, "up"' +
      ': true, "site": {"city": "Aarau"}}], "tree": [{"t": "a", "ki' +
      'ds": [{"t": "b", "kids": []}, {"t": "c", "kids": [{"t": "d",' +
      ' "kids": []}]}]}, {"t": "e", "kids": []}]}';
  FILES: array[0..9] of array[0..1] of string = (
    ('base',
      'A[{% block head %}base head{% endblock %}]{% block body %}ba' +
      'se {{ n }}{% endblock %}!{% block foot scoped %}{{ title }}{' +
      '% endblock %}'),
    ('child',
      '{% extends "base" %}lost{% set title = "T" %}{% block body %' +
      '}child of {{ super() }}{% endblock %}'),
    ('grand',
      '{% extends "child" %}{% block body %}<{{ super() }}>{{ self.' +
      'head() }}{% endblock %}'),
    ('inc',
      'inc {{ n }} {{ local }}{% set n = 99 %}'),
    ('mac',
      '{% macro port(name, mode="access", vlan=1) -%}'#10 +
      'interface {{ name }}'#10' switchport {{ mode }} {{ vlan }}'#10 +
      '{%- endmacro %}{% set answer = 42 %}{% set _hidden = 1 %}'),
    ('usesn',
      '{% macro m() %}[{{ n }}]{% endmacro %}'),
    ('loopblock',
      '{% for i in nums %}{% block b scoped %}{{ i }}{% endblock %}' +
      '{% endfor %}'),
    ('noscope',
      '{% for i in nums %}{% block b %}({{ i }}){% endblock %}{% en' +
      'dfor %}'),
    ('over',
      '{% extends "loopblock" %}{% block b %}<{{ super() }}>{% endb' +
      'lock %}'),
    ('required',
      '{% block must required %}{% endblock %}'));
  CASES: array[0..689] of TCase = (
    (Option: ' '; Source: '{{ name }}';
      Want: 'core-1'),
    (Option: ' '; Source: '{{ missing }}';
      Want: ''),
    (Option: ' '; Source: '{{ none }}';
      Want: 'None'),
    (Option: ' '; Source: '{{ yes }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n + 1 }}';
      Want: '8'),
    (Option: ' '; Source: '{{ n - 10 }}';
      Want: '-3'),
    (Option: ' '; Source: '{{ n * 2 }}';
      Want: '14'),
    (Option: ' '; Source: '{{ n / 2 }}';
      Want: '3.5'),
    (Option: ' '; Source: '{{ n // 2 }}';
      Want: '3'),
    (Option: ' '; Source: '{{ neg // 2 }}';
      Want: '-4'),
    (Option: ' '; Source: '{{ neg % 3 }}';
      Want: '2'),
    (Option: ' '; Source: '{{ n % -3 }}';
      Want: '-2'),
    (Option: ' '; Source: '{{ x // 1 }}';
      Want: '2.0'),
    (Option: ' '; Source: '{{ -x % 1 }}';
      Want: '0.5'),
    (Option: ' '; Source: '{{ 2 ** 10 }}';
      Want: '1024'),
    (Option: ' '; Source: '{{ 2 ** -1 }}';
      Want: '0.5'),
    (Option: ' '; Source: '{{ 2 ** 0.5 }}';
      Want: '1.4142135623730951'),
    (Option: ' '; Source: '{{ 2 ** 3 ** 2 }}';
      Want: '64'),
    (Option: ' '; Source: '{{ -2 ** 2 }}';
      Want: '4'),
    (Option: ' '; Source: '{{ 7.0 }}';
      Want: '7.0'),
    (Option: ' '; Source: '{{ 1e3 }}';
      Want: '1000.0'),
    (Option: ' '; Source: '{{ 1_000 }}';
      Want: '1000'),
    (Option: ' '; Source: '{{ 0x1F + 0o17 + 0b11 }}';
      Want: '49'),
    (Option: ' '; Source: '{{ 1.5e-7 }}';
      Want: '1.5e-07'),
    (Option: ' '; Source: '{{ 12345678901234567.0 }}';
      Want: '1.2345678901234568e+16'),
    (Option: ' '; Source: '{{ n + 0.1 }}';
      Want: '7.1'),
    (Option: ' '; Source: '{{ "a" + ''b'' }}';
      Want: 'ab'),
    (Option: ' '; Source: '{{ "a" "b" }}';
      Want: 'ab'),
    (Option: ' '; Source: '{{ ''it\''s\ttab\x41\u00e9'' }}';
      Want: 'it''s'#9'tabAé'),
    (Option: ' '; Source: '{{ "ab" * 3 }}';
      Want: 'ababab'),
    (Option: ' '; Source: '{{ [1, 2] * 2 }}';
      Want: '[1, 2, 1, 2]'),
    (Option: ' '; Source: '{{ [1] + [2] }}';
      Want: '[1, 2]'),
    (Option: ' '; Source: '{{ (1, 2) + (3,) }}';
      Want: '(1, 2, 3)'),
    (Option: ' '; Source: '{{ n ~ "-" ~ x ~ none }}';
      Want: '7-2.5None'),
    (Option: ' '; Source: '{{ 1 + 2 ~ 3 }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ "%s has %d (%5.2f)" % (name, n, x) }}';
      Want: 'core-1 has 7 ( 2.50)'),
    (Option: ' '; Source: '{{ "%s" % name }}';
      Want: 'core-1'),
    (Option: ' '; Source: '{{ n == 7 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n == 7.0 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ yes == 1 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ none == none }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ 1 < 2 < 3 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ 1 < 2 > 5 }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ 3 in nums }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ 4 not in nums }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "ore" in name }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "b" in d }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ not missing }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ missing == missing }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n and x }}';
      Want: '2.5'),
    (Option: ' '; Source: '{{ zero or "other" }}';
      Want: 'other'),
    (Option: ' '; Source: '{{ missing or "default" }}';
      Want: 'default'),
    (Option: ' '; Source: '{{ not (n and zero) }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "a" if n else "b" }}';
      Want: 'a'),
    (Option: ' '; Source: '{{ "a" if zero else "b" }}';
      Want: 'b'),
    (Option: ' '; Source: '{{ "a" if zero }}';
      Want: ''),
    (Option: ' '; Source: '{{ "a" if zero else "b" if zero else "c" }}';
      Want: 'c'),
    (Option: ' '; Source: '{{ nums }}';
      Want: '[3, 1, 2, 3]'),
    (Option: ' '; Source: '{{ nums[0] }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nums[-1] }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nums[9] }}';
      Want: ''),
    (Option: ' '; Source: '{{ nums.0 }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nums[1:] }}';
      Want: '[1, 2, 3]'),
    (Option: ' '; Source: '{{ nums[:-1] }}';
      Want: '[3, 1, 2]'),
    (Option: ' '; Source: '{{ nums[::2] }}';
      Want: '[3, 2]'),
    (Option: ' '; Source: '{{ nums[::-1] }}';
      Want: '[3, 2, 1, 3]'),
    (Option: ' '; Source: '{{ nums[2:0:-1] }}';
      Want: '[2, 1]'),
    (Option: ' '; Source: '{{ name[1:3] }}';
      Want: 'or'),
    (Option: ' '; Source: '{{ uni[1] }}';
      Want: 'é'),
    (Option: ' '; Source: '{{ uni[::-1] }}';
      Want: 'dlröw olléh'),
    (Option: ' '; Source: '{{ (1, 2, "x")[1:] }}';
      Want: '(2, ''x'')'),
    (Option: ' '; Source: '{{ () }}';
      Want: '()'),
    (Option: ' '; Source: '{{ (1,) }}';
      Want: '(1,)'),
    (Option: ' '; Source: '{{ [] }}';
      Want: '[]'),
    (Option: ' '; Source: '{{ {} }}';
      Want: '{}'),
    (Option: ' '; Source: '{{ {"a": 1, "b": [1, 2.5, none, true]} }}';
      Want: '{''a'': 1, ''b'': [1, 2.5, None, True]}'),
    (Option: ' '; Source: '{{ {"a": 1}.a }}';
      Want: '1'),
    (Option: ' '; Source: '{{ d }}';
      Want: '{''b'': 2, ''a'': 1, ''C'': 3}'),
    (Option: ' '; Source: '{{ d.a }}';
      Want: '1'),
    (Option: ' '; Source: '{{ d["b"] }}';
      Want: '2'),
    (Option: ' '; Source: '{{ d.nothing }}';
      Want: ''),
    (Option: ' '; Source: '{{ d.items() | list }}';
      Want: '[(''b'', 2), (''a'', 1), (''C'', 3)]'),
    (Option: ' '; Source: '{{ d.keys() | list }}';
      Want: '[''b'', ''a'', ''C'']'),
    (Option: ' '; Source: '{{ d.values() | list }}';
      Want: '[2, 1, 3]'),
    (Option: ' '; Source: '{{ d.get("a") }}';
      Want: '1'),
    (Option: ' '; Source: '{{ d.get("z", 5) }}';
      Want: '5'),
    (Option: ' '; Source: '{{ d.get("z") }}';
      Want: 'None'),
    (Option: ' '; Source: '{{ vlans[0].name }}';
      Want: 'users'),
    (Option: ' '; Source: '{{ vlans[0]["tags"][1] }}';
      Want: 'y'),
    (Option: ' '; Source: '{{ vlans | length }}';
      Want: '3'),
    (Option: ' '; Source: '{{ name.upper() }}';
      Want: 'CORE-1'),
    (Option: ' '; Source: '{{ name.title() }}';
      Want: 'Core-1'),
    (Option: ' '; Source: '{{ name | title }}';
      Want: 'Core-1'),
    (Option: ' '; Source: '{{ "a-b c(d) [e] it''s x1y" | title }}';
      Want: 'A-B C(D) [E] It''s X1y'),
    (Option: ' '; Source: '{{ "a-b c(d) [e] it''s x1y".title() }}';
      Want: 'A-B C(D) [E] It''S X1Y'),
    (Option: ' '; Source: '{{ "hELLO wORLD".capitalize() }}';
      Want: 'Hello world'),
    (Option: ' '; Source: '{{ "hELLO wORLD" | capitalize }}';
      Want: 'Hello world'),
    (Option: ' '; Source: '{{ "  x ".strip() ~ "|" }}';
      Want: 'x|'),
    (Option: ' '; Source: '{{ "xxaxx".strip("x") }}';
      Want: 'a'),
    (Option: ' '; Source: '{{ "xxaxx".lstrip("x") }}';
      Want: 'axx'),
    (Option: ' '; Source: '{{ "xxaxx".rstrip("x") }}';
      Want: 'xxa'),
    (Option: ' '; Source: '{{ "a,b,,c".split(",") }}';
      Want: '[''a'', ''b'', '''', ''c'']'),
    (Option: ' '; Source: '{{ "a,b,,c".split(",", 1) }}';
      Want: '[''a'', ''b,,c'']'),
    (Option: ' '; Source: '{{ " a  b ".split() }}';
      Want: '[''a'', ''b'']'),
    (Option: ' '; Source: '{{ "a\nb\n".splitlines() }}';
      Want: '[''a'', ''b'']'),
    (Option: ' '; Source: '{{ "-".join(["a", "b"]) }}';
      Want: 'a-b'),
    (Option: ' '; Source: '{{ name.startswith("core") }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ name.endswith(("2", "1")) }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ name.replace("o", "0") }}';
      Want: 'c0re-1'),
    (Option: ' '; Source: '{{ "aXbXc".replace("X", "", 1) }}';
      Want: 'abXc'),
    (Option: ' '; Source: '{{ name.find("r") }}';
      Want: '2'),
    (Option: ' '; Source: '{{ name.find("z") }}';
      Want: '-1'),
    (Option: ' '; Source: '{{ "banana".count("an") }}';
      Want: '2'),
    (Option: ' '; Source: '{{ "42".isdigit() }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "-42".zfill(6) }}';
      Want: '-00042'),
    (Option: ' '; Source: '{{ "ab".ljust(5) ~ "|" }}';
      Want: 'ab   |'),
    (Option: ' '; Source: '{{ "ab".rjust(5, "*") }}';
      Want: '***ab'),
    (Option: ' '; Source: '{{ "ab".center(5, "*") }}';
      Want: '**ab*'),
    (Option: ' '; Source: '{{ "abc".center(6, "*") }}';
      Want: '*abc**'),
    (Option: ' '; Source: '{{ "{} and {x:>4}".format(1, x="y") }}';
      Want: '1 and    y'),
    (Option: ' '; Source: '{{ nums.index(2) }}';
      Want: '2'),
    (Option: ' '; Source: '{{ nums.count(3) }}';
      Want: '2'),
    (Option: ' '; Source: '{{ range(5) | list }}';
      Want: '[0, 1, 2, 3, 4]'),
    (Option: ' '; Source: '{{ range(1, 10, 3) | list }}';
      Want: '[1, 4, 7]'),
    (Option: ' '; Source: '{{ range(5, 0, -2) | list }}';
      Want: '[5, 3, 1]'),
    (Option: ' '; Source: '{{ dict(a=1, b="x") }}';
      Want: '{''a'': 1, ''b'': ''x''}'),
    (Option: ' '; Source: '{{ dict(d, a=9) }}';
      Want: '{''b'': 2, ''a'': 9, ''C'': 3}'),
    (Option: ' '; Source: '{{ missing | default("none given") }}';
      Want: 'none given'),
    (Option: ' '; Source: '{{ empty | default("none given") }}';
      Want: ''),
    (Option: ' '; Source: '{{ empty | default("none given", true) }}';
      Want: 'none given'),
    (Option: ' '; Source: '{{ none | d("x", boolean=true) }}';
      Want: 'x'),
    (Option: ' '; Source: '{{ missing.sub | default("x") }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{{ name | upper }}';
      Want: 'CORE-1'),
    (Option: ' '; Source: '{{ "ABC" | lower }}';
      Want: 'abc'),
    (Option: ' '; Source: '{{ "  x " | trim ~ "|" }}';
      Want: 'x|'),
    (Option: ' '; Source: '{{ "xxaxx" | trim("x") }}';
      Want: 'a'),
    (Option: ' '; Source: '{{ "ab" | center(7) ~ "|" }}';
      Want: '   ab  |'),
    (Option: ' '; Source: '{{ "abc" | center(8) ~ "|" }}';
      Want: '  abc   |'),
    (Option: ' '; Source: '{{ "a\nb\n\nc" | indent }}';
      Want: 'a'#10'    b'#10#10'    c'),
    (Option: ' '; Source: '{{ "a\nb\n\nc" | indent(2, true) }}';
      Want: '  a'#10'  b'#10#10'  c'),
    (Option: ' '; Source: '{{ "a\nb\n\nc" | indent(2, blank=true) }}';
      Want: 'a'#10'  b'#10'  '#10'  c'),
    (Option: ' '; Source: '{{ "a\nb" | indent(">>") }}';
      Want: 'a'#10'>>b'),
    (Option: ' '; Source: '{{ "a\nb\n" | indent(1) ~ "|" }}';
      Want: 'a'#10' b'#10'|'),
    (Option: ' '; Source: '{{ words | truncate(20) }}';
      Want: 'the quick brown...'),
    (Option: ' '; Source: '{{ words | truncate(20, true) }}';
      Want: 'the quick brown f...'),
    (Option: ' '; Source: '{{ words | truncate(20, end="") }}';
      Want: 'the quick brown fox'),
    (Option: ' '; Source: '{{ words | truncate(40) }}';
      Want: 'the quick brown fox jumps over the lazy dog'),
    (Option: ' '; Source: '{{ words | truncate(39, leeway=0) }}';
      Want: 'the quick brown fox jumps over the...'),
    (Option: ' '; Source: '{{ "foo bar baz qux" | truncate(11) }}';
      Want: 'foo bar baz qux'),
    (Option: ' '; Source: '{{ words | wordwrap(16) }}';
      Want: 'the quick brown'#10'fox jumps over'#10'the lazy dog'),
    (Option: ' '; Source: '{{ "averyveryverylongword x" | wordwrap(8) }}';
      Want: 'averyver'#10'yverylon'#10'gword x'),
    (Option: ' '; Source: '{{ "averyveryverylongword x" | wordwrap(8, false) }}';
      Want: 'averyveryverylongword'#10'x'),
    (Option: ' '; Source: '{{ "one two\nthree four" | wordwrap(5, wrapstring="/") }}';
      Want: 'one/two/three/four'),
    (Option: ' '; Source: '{{ words | wordcount }}';
      Want: '9'),
    (Option: ' '; Source: '{{ words | replace("the", "a") }}';
      Want: 'a quick brown fox jumps over a lazy dog'),
    (Option: ' '; Source: '{{ words | replace("the", "a", 1) }}';
      Want: 'a quick brown fox jumps over the lazy dog'),
    (Option: ' '; Source: '{{ "%s-%03d" | format("a", 5) }}';
      Want: 'a-005'),
    (Option: ' '; Source: '{{ 5 | string ~ 6 }}';
      Want: '56'),
    (Option: ' '; Source: '{{ html | escape }}';
      Want: '&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt' +
      ';'),
    (Option: ' '; Source: '{{ html | e | e }}';
      Want: '&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt' +
      ';'),
    (Option: ' '; Source: '{{ html | forceescape }}';
      Want: '&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt' +
      ';'),
    (Option: ' '; Source: '{{ html | safe }}';
      Want: '<a href="x">Tom & ''Jerry''</a>'),
    (Option: ' '; Source: '{{ "<b>Bold</b> &amp;  <!-- no --> text" | striptags }}';
      Want: 'Bold & text'),
    (Option: ' '; Source: '{{ "a b/c?d=\u00e9&" | urlencode }}';
      Want: 'a%20b/c%3Fd%3D%C3%A9%26'),
    (Option: ' '; Source: '{{ {"a": "b c", "d": "1/2"} | urlencode }}';
      Want: 'a=b+c&d=1%2F2'),
    (Option: ' '; Source: '{{ [("a", 1), ("b", "x y")] | urlencode }}';
      Want: 'a=1&b=x+y'),
    (Option: ' '; Source: '{{ d | tojson }}';
      Want: '{"C": 3, "a": 1, "b": 2}'),
    (Option: ' '; Source: '{{ html | tojson }}';
      Want: '"\u003ca href=\"x\"\u003eTom \u0026 \u0027Jerry\u0027\u003c/' +
      'a\u003e"'),
    (Option: ' '; Source: '{{ vlans[0] | tojson(indent=2) }}';
      Want: '{'#10'  "id": 10,'#10'  "name": "users",'#10 +
      '  "tags": ['#10'    "x",'#10'    "y"'#10 +
      '  ]'#10'}'),
    (Option: ' '; Source: '{{ [1.0, none, true, "\u00e9"] | tojson }}';
      Want: '[1.0, null, true, "\u00e9"]'),
    (Option: ' '; Source: '{{ "42" | int }}';
      Want: '42'),
    (Option: ' '; Source: '{{ " 42 " | int }}';
      Want: '42'),
    (Option: ' '; Source: '{{ "42.9" | int }}';
      Want: '42'),
    (Option: ' '; Source: '{{ "x" | int }}';
      Want: '0'),
    (Option: ' '; Source: '{{ "x" | int(5) }}';
      Want: '5'),
    (Option: ' '; Source: '{{ "0x1f" | int(base=16) }}';
      Want: '31'),
    (Option: ' '; Source: '{{ "1f" | int(0, 16) }}';
      Want: '31'),
    (Option: ' '; Source: '{{ "101" | int(base=2) }}';
      Want: '5'),
    (Option: ' '; Source: '{{ x | int }}';
      Want: '2'),
    (Option: ' '; Source: '{{ none | int }}';
      Want: '0'),
    (Option: ' '; Source: '{{ "3.5" | float }}';
      Want: '3.5'),
    (Option: ' '; Source: '{{ "x" | float }}';
      Want: '0.0'),
    (Option: ' '; Source: '{{ "x" | float(1.5) }}';
      Want: '1.5'),
    (Option: ' '; Source: '{{ 7 | float }}';
      Want: '7.0'),
    (Option: ' '; Source: '{{ "1e3" | int }}';
      Want: '1000'),
    (Option: ' '; Source: '{{ 42.55 | round }}';
      Want: '43.0'),
    (Option: ' '; Source: '{{ 42.55 | round(1) }}';
      Want: '42.5'),
    (Option: ' '; Source: '{{ 42.55 | round(1, "floor") }}';
      Want: '42.5'),
    (Option: ' '; Source: '{{ 42.51 | round(1, "ceil") }}';
      Want: '42.6'),
    (Option: ' '; Source: '{{ -42.55 | round(1, "floor") }}';
      Want: '-42.6'),
    (Option: ' '; Source: '{{ 2.5 | round }}';
      Want: '2.0'),
    (Option: ' '; Source: '{{ 7 | round }}';
      Want: '7'),
    (Option: ' '; Source: '{{ 1234 | round(-2) }}';
      Want: '1200'),
    (Option: ' '; Source: '{{ 1234.5 | round(-2) }}';
      Want: '1200.0'),
    (Option: ' '; Source: '{{ 7 | round(1, "ceil") }}';
      Want: '7.0'),
    (Option: ' '; Source: '{{ neg | abs }}';
      Want: '7'),
    (Option: ' '; Source: '{{ -2.5 | abs }}';
      Want: '2.5'),
    (Option: ' '; Source: '{{ 0 | filesizeformat }}';
      Want: '0 Bytes'),
    (Option: ' '; Source: '{{ 1 | filesizeformat }}';
      Want: '1 Byte'),
    (Option: ' '; Source: '{{ 999 | filesizeformat }}';
      Want: '999 Bytes'),
    (Option: ' '; Source: '{{ 1000 | filesizeformat }}';
      Want: '1.0 kB'),
    (Option: ' '; Source: '{{ 1536 | filesizeformat(true) }}';
      Want: '1.5 KiB'),
    (Option: ' '; Source: '{{ 123456789 | filesizeformat }}';
      Want: '123.5 MB'),
    (Option: ' '; Source: '{{ 123456789 | filesizeformat(true) }}';
      Want: '117.7 MiB'),
    (Option: ' '; Source: '{{ "5000" | filesizeformat }}';
      Want: '5.0 kB'),
    (Option: ' '; Source: '{{ 1.5e30 | filesizeformat }}';
      Want: '1500000.0 YB'),
    (Option: ' '; Source: '{{ nums | length }}';
      Want: '4'),
    (Option: ' '; Source: '{{ uni | length }}';
      Want: '11'),
    (Option: ' '; Source: '{{ d | count }}';
      Want: '3'),
    (Option: ' '; Source: '{{ missing | length }}';
      Want: '0'),
    (Option: ' '; Source: '{{ d | list }}';
      Want: '[''b'', ''a'', ''C'']'),
    (Option: ' '; Source: '{{ "abc" | list }}';
      Want: '[''a'', ''b'', ''c'']'),
    (Option: ' '; Source: '{{ nums | first }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nums | last }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nolist | first }}';
      Want: ''),
    (Option: ' '; Source: '{{ uni | last }}';
      Want: 'd'),
    (Option: ' '; Source: '{{ nums | join(", ") }}';
      Want: '3, 1, 2, 3'),
    (Option: ' '; Source: '{{ mixed | join }}';
      Want: 'bAcaB'),
    (Option: ' '; Source: '{{ vlans | join(", ", attribute="name") }}';
      Want: 'users, voice, Guest'),
    (Option: ' '; Source: '{{ [1, none, 2.5] | join("-") }}';
      Want: '1-None-2.5'),
    (Option: ' '; Source: '{{ nums | reverse | list }}';
      Want: '[3, 2, 1, 3]'),
    (Option: ' '; Source: '{{ "abc\u00e9" | reverse }}';
      Want: 'écba'),
    (Option: ' '; Source: '{{ nums | sum }}';
      Want: '9'),
    (Option: ' '; Source: '{{ vlans | sum(attribute="id") }}';
      Want: '60'),
    (Option: ' '; Source: '{{ nums | sum(start=10) }}';
      Want: '19'),
    (Option: ' '; Source: '{{ vlans | sum("id", 1) }}';
      Want: '61'),
    (Option: ' '; Source: '{{ nums | max }}';
      Want: '3'),
    (Option: ' '; Source: '{{ nums | min }}';
      Want: '1'),
    (Option: ' '; Source: '{{ mixed | max }}';
      Want: 'c'),
    (Option: ' '; Source: '{{ mixed | min(case_sensitive=true) }}';
      Want: 'A'),
    (Option: ' '; Source: '{{ (vlans | max(attribute="id")).name }}';
      Want: 'Guest'),
    (Option: ' '; Source: '{{ nolist | min }}';
      Want: ''),
    (Option: ' '; Source: '{{ nums | sort }}';
      Want: '[1, 2, 3, 3]'),
    (Option: ' '; Source: '{{ nums | sort(reverse=true) }}';
      Want: '[3, 3, 2, 1]'),
    (Option: ' '; Source: '{{ nums | sort(true) }}';
      Want: '[3, 3, 2, 1]'),
    (Option: ' '; Source: '{{ mixed | sort }}';
      Want: '[''A'', ''a'', ''b'', ''B'', ''c'']'),
    (Option: ' '; Source: '{{ mixed | sort(case_sensitive=true) }}';
      Want: '[''A'', ''B'', ''a'', ''b'', ''c'']'),
    (Option: ' '; Source: '{{ mixed | sort(reverse=true) }}';
      Want: '[''c'', ''b'', ''B'', ''A'', ''a'']'),
    (Option: ' '; Source: '{{ vlans | sort(attribute="name") | map(attribute="id") | li' +
      'st }}';
      Want: '[30, 10, 20]'),
    (Option: ' '; Source: '{{ interfaces | sort(attribute="up,name") | map(attribute="n' +
      'ame") | list }}';
      Want: '[''Gi0/2'', ''Gi0/1'', ''Lo0'']'),
    (Option: ' '; Source: '{{ interfaces | sort(attribute="site.city") | map(attribute=' +
      '"name") | join(" ") }}';
      Want: 'Gi0/2 Lo0 Gi0/1'),
    (Option: ' '; Source: '{{ d | dictsort }}';
      Want: '[(''a'', 1), (''b'', 2), (''C'', 3)]'),
    (Option: ' '; Source: '{{ d | dictsort(true) }}';
      Want: '[(''C'', 3), (''a'', 1), (''b'', 2)]'),
    (Option: ' '; Source: '{{ d | dictsort(by="value") }}';
      Want: '[(''a'', 1), (''b'', 2), (''C'', 3)]'),
    (Option: ' '; Source: '{{ d | dictsort(false, "value", true) }}';
      Want: '[(''C'', 3), (''b'', 2), (''a'', 1)]'),
    (Option: ' '; Source: '{{ d | items | list }}';
      Want: '[(''b'', 2), (''a'', 1), (''C'', 3)]'),
    (Option: ' '; Source: '{{ missing | items | list }}';
      Want: '[]'),
    (Option: ' '; Source: '{{ mixed | unique | list }}';
      Want: '[''b'', ''A'', ''c'']'),
    (Option: ' '; Source: '{{ mixed | unique(true) | list }}';
      Want: '[''b'', ''A'', ''c'', ''a'', ''B'']'),
    (Option: ' '; Source: '{{ vlans | map(attribute="tags.0", default="-") | list }}';
      Want: '[''x'', ''-'', ''z'']'),
    (Option: ' '; Source: '{{ vlans | map(attribute="name") | map("upper") | join(",") ' +
      '}}';
      Want: 'USERS,VOICE,GUEST'),
    (Option: ' '; Source: '{{ ["a", "b"] | map("replace", "a", "z") | list }}';
      Want: '[''z'', ''b'']'),
    (Option: ' '; Source: '{{ nums | select("odd") | list }}';
      Want: '[3, 1, 3]'),
    (Option: ' '; Source: '{{ nums | reject("odd") | list }}';
      Want: '[2]'),
    (Option: ' '; Source: '{{ nums | select | list }}';
      Want: '[3, 1, 2, 3]'),
    (Option: ' '; Source: '{{ [0, 1, "", "x"] | select | list }}';
      Want: '[1, ''x'']'),
    (Option: ' '; Source: '{{ nums | select("gt", 1) | list }}';
      Want: '[3, 2, 3]'),
    (Option: ' '; Source: '{{ nums | select(">", 2) | list }}';
      Want: '[3, 3]'),
    (Option: ' '; Source: '{{ nums | select("in", [1, 2]) | list }}';
      Want: '[1, 2]'),
    (Option: ' '; Source: '{{ interfaces | selectattr("up") | map(attribute="name") | l' +
      'ist }}';
      Want: '[''Gi0/1'', ''Lo0'']'),
    (Option: ' '; Source: '{{ interfaces | rejectattr("up") | map(attribute="name") | l' +
      'ist }}';
      Want: '[''Gi0/2'']'),
    (Option: ' '; Source: '{{ interfaces | selectattr("mask", "ge", 30) | map(attribute' +
      '="ip") | list }}';
      Want: '[''10.0.1.1'', ''1.1.1.1'']'),
    (Option: ' '; Source: '{{ interfaces | selectattr("site.city", "equalto", "Bern") |' +
      ' list | length }}';
      Want: '1'),
    (Option: ' '; Source: '{{ interfaces | selectattr("nope", "defined") | list }}';
      Want: '[]'),
    (Option: ' '; Source: '{{ interfaces | selectattr("nope", "undefined") | list | len' +
      'gth }}';
      Want: '3'),
    (Option: ' '; Source: '{{ range(7) | batch(3) | list }}';
      Want: '[[0, 1, 2], [3, 4, 5], [6]]'),
    (Option: ' '; Source: '{{ range(7) | batch(3, "-") | list }}';
      Want: '[[0, 1, 2], [3, 4, 5], [6, ''-'', ''-'']]'),
    (Option: ' '; Source: '{{ range(7) | slice(3) | list }}';
      Want: '[[0, 1, 2], [3, 4], [5, 6]]'),
    (Option: ' '; Source: '{{ range(7) | slice(3, "-") | list }}';
      Want: '[[0, 1, 2], [3, 4, ''-''], [5, 6, ''-'']]'),
    (Option: ' '; Source: '{{ d | attr("a") }}';
      Want: ''),
    (Option: ' '; Source: '{{ n is defined }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ missing is defined }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ missing is undefined }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ missing is not defined }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ none is none }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is none }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ 7 is odd }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ 7 is even }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is divisibleby 7 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is divisibleby(3) }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is number }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ x is number }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ x is float }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is integer }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ yes is integer }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ yes is boolean }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ yes is true }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ yes is false }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ zero is false }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ name is string }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ d is mapping }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ nums is mapping }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ nums is sequence }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ d is sequence }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is sequence }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ name is iterable }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is iterable }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ name is lower }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "ABC" is upper }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "1" is upper }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is eq 7 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is ne(7) }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is lt 8 }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ n is ge 8 }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ "a" is in "abc" }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ 4 is in nums }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ none is sameas none }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ yes is sameas true }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "upper" is filter }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "nothing" is filter }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ "odd" is odd or true }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ nums is callable }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is not odd and true }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ n is odd and not zero }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ (n is odd) ~ "!" }}';
      Want: 'True!'),
    (Option: ' '; Source: '{{ -1 | abs }}';
      Want: '1'),
    (Option: ' '; Source: '{{ -n | abs }}';
      Want: '7'),
    (Option: ' '; Source: '{{ n + 1 | string }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ "a" ~ "b" | upper }}';
      Want: 'aB'),
    (Option: ' '; Source: '{{ [1, 2] == [1, 2] }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ [1, 2] == (1, 2) }}';
      Want: 'False'),
    (Option: ' '; Source: '{{ {"a": 1} == dict(a=1.0) }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ [1, 2] < [1, 3] }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ "abc" < "abd" }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ {"a": {"b": {"c": 5}}}.a.b.c }}';
      Want: '5'),
    (Option: ' '; Source: '{{ [[1, 2], [3, 4]] | map("last") | list }}';
      Want: '[2, 4]'),
    (Option: ' '; Source: '{{ [[1, 2], [3]] | map("join", "-") | list }}';
      Want: '[''1-2'', ''3'']'),
    (Option: ' '; Source: '{{ [1, 2, 3, ] | length }}';
      Want: '3'),
    (Option: ' '; Source: '{{ "a" in ["a", "b"] and "c" not in "ab" }}';
      Want: 'True'),
    (Option: ' '; Source: '{{ nums | map("string") | join("+") | upper | length }}';
      Want: '7'),
    (Option: ' '; Source: '{{ uni | upper | lower | length }}';
      Want: '11'),
    (Option: ' '; Source: '{{ "x" * 0 }}';
      Want: ''),
    (Option: ' '; Source: '{{ 1, 2 }}';
      Want: '(1, 2)'),
    (Option: ' '; Source: 'plain text'#10;
      Want: 'plain text'),
    (Option: ' '; Source: 'two ends'#10#10;
      Want: 'two ends'#10),
    (Option: ' '; Source: 'dos'#13#10'lines'#13#10'{{ n }}'#13#10;
      Want: 'dos'#10'lines'#10'7'),
    (Option: ' '; Source: 'a {# comment {{ n }} #} b';
      Want: 'a  b'),
    (Option: ' '; Source: 'a {#- c -#} b';
      Want: 'ab'),
    (Option: ' '; Source: '{% raw %}{{ n }} {% if %}{% endraw %}!';
      Want: '{{ n }} {% if %}!'),
    (Option: ' '; Source: 'x {%- raw -%} {{ a }} {%- endraw -%} y';
      Want: 'x{{ a }}y'),
    (Option: ' '; Source: '{ { % } }} %} {';
      Want: '{ { % } }} %} {'),
    (Option: ' '; Source: '{{ "}}" }}{{ "%}" }}';
      Want: '}}%}'),
    (Option: ' '; Source: '{{ {"a": {"b": 1}}["a"] }}';
      Want: '{''b'': 1}'),
    (Option: ' '; Source: '  {%- if n %}  yes  {%- endif -%}  '#10'  z';
      Want: '  yesz'),
    (Option: ' '; Source: 'a'#10'  {{- n -}}  '#10' b';
      Want: 'a7b'),
    (Option: ' '; Source: '{% if n > 5 %}'#10'big'#10'{% endif %}'#10'end';
      Want: #10'big'#10#10'end'),
    (Option: ' '; Source: '  {% if n > 5 %}'#10'    big'#10'  {% endif %}'#10 +
      '  end'#10;
      Want: '  '#10'    big'#10'  '#10'  end'),
    (Option: ' '; Source: '  {%+ if n > 5 %}'#10'    big'#10'  {% endif +%}'#10 +
      '  end'#10;
      Want: '  '#10'    big'#10'  '#10'  end'),
    (Option: ' '; Source: '  {# c #}'#10'  x {# d #}'#10'{% set a = 1 %}'#10#10 +
      '{{ a }}'#10;
      Want: '  '#10'  x '#10#10#10'1'),
    (Option: ' '; Source: #9'{% raw %}'#10'  a'#10'  {% endraw %}'#10'b';
      Want: #9#10'  a'#10'  '#10'b'),
    (Option: ' '; Source: 'x  {% if n %}y{% endif %}'#10' {{ n }}'#10'z';
      Want: 'x  y'#10' 7'#10'z'),
    (Option: ' '; Source: '{% if zero %}a{% elif n == 7 %}b{% else %}c{% endif %}';
      Want: 'b'),
    (Option: ' '; Source: '{% if missing %}a{% else %}c{% endif %}';
      Want: 'c'),
    (Option: ' '; Source: '{% if zero %}a{% elif none %}b{% endif %}.';
      Want: '.'),
    (Option: ' '; Source: '{% for i in nums %}{{ i }}{% if not loop.last %},{% endif %}' +
      '{% endfor %}';
      Want: '3,1,2,3'),
    (Option: ' '; Source: '{% for i in nolist %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: ' '; Source: '{% for i in missing %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: ' '; Source: '{% for v in vlans if v.tags %}{{ loop.index }}/{{ loop.lengt' +
      'h }} {{ v.name }};{% endfor %}';
      Want: '1/2 users;2/2 Guest;'),
    (Option: ' '; Source: '{% for v in vlans if v.id > 99 %}x{% else %}no{% endfor %}';
      Want: 'no'),
    (Option: ' '; Source: '{% for k, v in d.items() %}{{ k }}={{ v }} {% endfor %}';
      Want: 'b=2 a=1 C=3 '),
    (Option: ' '; Source: '{% for k, v in d | dictsort %}{{ k }}={{ v }} {% endfor %}';
      Want: 'a=1 b=2 C=3 '),
    (Option: ' '; Source: '{% for a, (b, c) in [(1, (2, 3))] %}{{ a }}{{ b }}{{ c }}{% ' +
      'endfor %}';
      Want: '123'),
    (Option: ' '; Source: '{% for k in d %}{{ k }}{% endfor %}';
      Want: 'baC'),
    (Option: ' '; Source: '{% for c in "hé" %}[{{ c }}]{% endfor %}';
      Want: '[h][é]'),
    (Option: ' '; Source: '{% for i in 1, 2, 3 %}{{ i }}{% endfor %}';
      Want: '123'),
    (Option: ' '; Source: '{% for i in range(3) %}{{ loop.index0 }}{{ loop.revindex }}{' +
      '{ loop.revindex0 }}{{ loop.first }}{{ loop.last }}|{% endfor' +
      ' %}';
      Want: '032TrueFalse|121FalseFalse|210FalseTrue|'),
    (Option: ' '; Source: '{% for i in range(5) %}{{ loop.cycle("odd", "even") }} {% en' +
      'dfor %}';
      Want: 'odd even odd even odd '),
    (Option: ' '; Source: '{% for i in [1, 1, 2, 2, 1] %}{% if loop.changed(i) %}{{ i }' +
      '}{% endif %}{% endfor %}';
      Want: '121'),
    (Option: ' '; Source: '{% for i in nums %}{{ loop.previtem }}<{{ i }}>{{ loop.nexti' +
      'tem }} {% endfor %}';
      Want: '<3>1 3<1>2 1<2>3 2<3> '),
    (Option: ' '; Source: '{% for i in [1, 2] %}{% for j in [3, 4] %}{{ loop.index }}{{' +
      ' i }}{{ j }} {% endfor %}{{ loop.index }};{% endfor %}';
      Want: '113 214 1;123 224 2;'),
    (Option: ' '; Source: '{% for i in tree recursive %}{{ i.t }}{{ loop.depth }}{% if ' +
      'i.kids %}({{ loop(i.kids) }}){% endif %}{% endfor %}';
      Want: 'a1(b2c2(d3))e1'),
    (Option: ' '; Source: '{% set a = 1 %}{% for i in nums %}{% set a = i %}{% endfor %' +
      '}{{ a }}';
      Want: '1'),
    (Option: ' '; Source: '{% set a = 1 %}{% if n %}{% set a = 2 %}{% endif %}{{ a }}';
      Want: '2'),
    (Option: ' '; Source: '{% set ns = namespace(total=0, seen=[]) %}{% for i in nums %' +
      '}{% set ns.total = ns.total + i %}{% set ns.new = i %}{% end' +
      'for %}{{ ns.total }} {{ ns.new }} {{ ns.old }}';
      Want: '9 3 '),
    (Option: ' '; Source: '{% set a, b = 1, "x" %}{{ a }}{{ b }}';
      Want: '1x'),
    (Option: ' '; Source: '{% set t = 1, 2 %}{{ t }}';
      Want: '(1, 2)'),
    (Option: ' '; Source: '{% set b %}one {{ n }}{% endset %}{{ b }}{{ b | length }}';
      Want: 'one 75'),
    (Option: ' '; Source: '{% set b | upper | replace("O", "0") %}one{% endset %}{{ b }' +
      '}';
      Want: '0NE'),
    (Option: ' '; Source: '{% with a = 1, b = n %}{{ a + b }}{% endwith %}{{ a }}';
      Want: '8'),
    (Option: ' '; Source: '{% with %}{% set z = 1 %}{{ z }}{% endwith %}{{ z }}';
      Want: '1'),
    (Option: ' '; Source: '{% macro f(a, b=2, c="z") %}{{ a }}{{ b }}{{ c }}{% endmacro' +
      ' %}{{ f(1) }} {{ f(1, c=3) }} {{ f() }} {{ f(b=1, a=2) }} {{' +
      ' f(*[7, 8]) }} {{ f(**{"a": 5}) }}';
      Want: '12z 123 2z 21z 78z 52z'),
    (Option: ' '; Source: '{% macro f(a) %}{{ a }}{{ varargs }}{{ kwargs }}{% endmacro ' +
      '%}{{ f(1, 2, 3, k=4) }}';
      Want: '1(2, 3){''k'': 4}'),
    (Option: ' '; Source: '{% macro f(a, b=a) %}{{ a }}{{ b }}{% endmacro %}{{ f(1) }}';
      Want: '11'),
    (Option: ' '; Source: '{% macro f() %}{{ n }}{{ later }}{% endmacro %}{% set later ' +
      '= 5 %}{{ f() }}';
      Want: '75'),
    (Option: ' '; Source: '{% macro fact(k) %}{{ k * (fact(k - 1) | int) if k > 1 else ' +
      '1 }}{% endmacro %}{{ fact(6) }}';
      Want: '720'),
    (Option: ' '; Source: '{% macro box(t) %}<{{ t }}>{{ caller() }}</{{ t }}>{% endmac' +
      'ro %}{% call box("b") %}in {{ n }}{% endcall %}';
      Want: '<b>in 7</b>'),
    (Option: ' '; Source: '{% macro each(l) %}{% for i in l %}{{ caller(i, loop.index) ' +
      '}}{% endfor %}{% endmacro %}{% call(x, y=0) each(nums) %}{{ ' +
      'x }}:{{ y }} {% endcall %}';
      Want: '3:1 1:2 2:3 3:4 '),
    (Option: ' '; Source: '{% macro f() %}{{ caller is defined }}{% endmacro %}{{ f() }' +
      '}';
      Want: 'False'),
    (Option: ' '; Source: '{% filter upper %}abc {{ name }}{% endfilter %}';
      Want: 'ABC CORE-1'),
    (Option: ' '; Source: '{% filter replace("a", "b") | upper %}aXa{% endfilter %}';
      Want: 'BXB'),
    (Option: ' '; Source: '{% include "inc" %} {{ n }}';
      Want: 'inc 7  7'),
    (Option: ' '; Source: '{% set local = 1 %}{% include "inc" %}';
      Want: 'inc 7 1'),
    (Option: ' '; Source: '{% for local in [1, 2] %}{% include "inc" %};{% endfor %}';
      Want: 'inc 7 1;inc 7 2;'),
    (Option: ' '; Source: '{% include "inc" without context %}';
      Want: 'inc  '),
    (Option: ' '; Source: '{% include "nope" ignore missing %}.';
      Want: '.'),
    (Option: ' '; Source: '{% include ["nope", "inc"] %}';
      Want: 'inc 7 '),
    (Option: ' '; Source: '{% include ["nope", "no"] ignore missing with context %}.';
      Want: '.'),
    (Option: ' '; Source: '{% import "mac" as m %}{{ m.port("Gi1") }}'#10 +
      '{{ m.answer }}{{ m._hidden }}';
      Want: 'interface Gi1'#10' switchport access 1'#10'42'),
    (Option: ' '; Source: '{% from "mac" import port, answer as a %}{{ port("Gi1", "tru' +
      'nk", vlan=5) }}{{ a }}';
      Want: 'interface Gi1'#10' switchport trunk 542'),
    (Option: ' '; Source: '{% from "mac" import nothing %}{{ nothing is defined }}';
      Want: 'False'),
    (Option: ' '; Source: '{% import "usesn" as u %}{{ u.m() }}';
      Want: '[]'),
    (Option: ' '; Source: '{% import "usesn" as u with context %}{{ u.m() }}';
      Want: '[7]'),
    (Option: ' '; Source: '{% extends "base" %}';
      Want: 'A[base head]base 7!'),
    (Option: ' '; Source: '{% include "child" %}';
      Want: 'A[base head]child of base 7!T'),
    (Option: ' '; Source: '{% include "grand" %}';
      Want: 'A[base head]<child of base 7>base head!T'),
    (Option: ' '; Source: '{% include "over" %}';
      Want: '<3><1><2><3>'),
    (Option: ' '; Source: '{% include "loopblock" %}';
      Want: '3123'),
    (Option: ' '; Source: '{% include "noscope" %}';
      Want: '()()()()'),
    (Option: ' '; Source: '{% extends "base" %}{% block head %}{% endblock head %}{% bl' +
      'ock body %}{{ self.head() }}x{% endblock %}{% block foot %}{' +
      '% set q = 2 %}{{ q }}{% endblock %}';
      Want: 'A[]x!2'),
    (Option: ' '; Source: '{% if yes %}{% extends "base" %}{% endif %}';
      Want: 'A[base head]base 7!'),
    (Option: ' '; Source: '{% for i in interfaces %}'#10'interface {{ i.name }}'#10 +
      '  ip address {{ i.ip }}/{{ i.mask }}'#10 +
      '  {% if not i.up %}'#10'  shutdown'#10'  {% endif %}'#10 +
      '{% endfor %}'#10'end'#10;
      Want: #10'interface Gi0/1'#10'  ip address 10.0.0.1/24'#10 +
      '  '#10#10'interface Gi0/2'#10'  ip address 10.0.1.1/30'#10 +
      '  '#10'  shutdown'#10'  '#10#10'interface Lo0'#10 +
      '  ip address 1.1.1.1/32'#10'  '#10#10'end'),
    (Option: ' '; Source: '{% for city, group in interfaces | groupby("site.city") %}{{' +
      ' city }}: {{ group | map(attribute="name") | join(",") }}; {' +
      '% endfor %}';
      Want: 'aarau: Gi0/2,Lo0; Bern: Gi0/1; '),
    (Option: ' '; Source: '{% for g in interfaces | groupby("up") %}{{ g.grouper }}={{ ' +
      'g.list | length }} {% endfor %}';
      Want: 'False=1 True=2 '),
    (Option: ' '; Source: '{% for g in interfaces | groupby("site.city", case_sensitive' +
      '=true) %}{{ g.grouper }} {% endfor %}';
      Want: 'Aarau Bern aarau '),
    (Option: ' '; Source: '{% for g in vlans | groupby("nope", default="?") %}{{ g.grou' +
      'per }}{{ g.list | length }}{% endfor %}';
      Want: '?3'),
    (Option: ' '; Source: '{{ n -}}'#10#10'  {{- x }}';
      Want: '72.5'),
    (Option: ' '; Source: '{% if n is defined and n is odd %}ok{% endif %}';
      Want: 'ok'),
    (Option: ' '; Source: '{{'#10'  n'#10'}}';
      Want: '7'),
    (Option: ' '; Source: '{{ missing.sub }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{{ missing + 1 }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{{ none.a.b }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{{ missing() }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{{ 1 / 0 }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ 1 + "a" }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ n() }}';
      Want: #0'error'),
    (Option: ' '; Source: '{% if %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% if n %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ n';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% endif %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% nothing %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ n n }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% for i in n %}{% endfor %}';
      Want: #0'error'),
    (Option: ' '; Source: '{% for a, b in [1] %}{% endfor %}';
      Want: #0'error'),
    (Option: ' '; Source: '{% for a, b in [(1, 2, 3)] %}{% endfor %}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ (1 }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ 1) }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{# no end';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% raw %}x';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% include "nope" %}';
      Want: #0'notfound'),
    (Option: ' '; Source: '{% extends "nope" %}';
      Want: #0'notfound'),
    (Option: ' '; Source: '{% include "required" %}';
      Want: #0'error'),
    (Option: ' '; Source: '{% block a %}{% endblock %}{% block a %}{% endblock %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ super() }}';
      Want: #0'undefined'),
    (Option: ' '; Source: '{% set n.a = 1 %}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ f(a=1, 2) }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ [1, "a"] | sort }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ n | length }}';
      Want: #0'error'),
    (Option: ' '; Source: '{% set 5 = 1 %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ "abc }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% macro f(a=1, b) %}{% endmacro %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% for i in [1] %}{{ loop([2]) }}{% endfor %}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ "%d" % "a" }}';
      Want: #0'error'),
    (Option: ' '; Source: '{% call n %}{% endcall %}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{{ nums.index(99) }}';
      Want: #0'error'),
    (Option: ' '; Source: '{{ n is odd is even }}';
      Want: #0'syntax'),
    (Option: ' '; Source: '{% from "mac" import _hidden %}';
      Want: #0'syntax'),
    (Option: 't'; Source: 'plain text'#10;
      Want: 'plain text'),
    (Option: 't'; Source: 'two ends'#10#10;
      Want: 'two ends'#10),
    (Option: 't'; Source: 'dos'#13#10'lines'#13#10'{{ n }}'#13#10;
      Want: 'dos'#10'lines'#10'7'),
    (Option: 't'; Source: 'a {# comment {{ n }} #} b';
      Want: 'a  b'),
    (Option: 't'; Source: 'a {#- c -#} b';
      Want: 'ab'),
    (Option: 't'; Source: '{% raw %}{{ n }} {% if %}{% endraw %}!';
      Want: '{{ n }} {% if %}!'),
    (Option: 't'; Source: 'x {%- raw -%} {{ a }} {%- endraw -%} y';
      Want: 'x{{ a }}y'),
    (Option: 't'; Source: '{ { % } }} %} {';
      Want: '{ { % } }} %} {'),
    (Option: 't'; Source: '{{ "}}" }}{{ "%}" }}';
      Want: '}}%}'),
    (Option: 't'; Source: '{{ {"a": {"b": 1}}["a"] }}';
      Want: '{''b'': 1}'),
    (Option: 't'; Source: '  {%- if n %}  yes  {%- endif -%}  '#10'  z';
      Want: '  yesz'),
    (Option: 't'; Source: 'a'#10'  {{- n -}}  '#10' b';
      Want: 'a7b'),
    (Option: 't'; Source: '{% if n > 5 %}'#10'big'#10'{% endif %}'#10'end';
      Want: 'big'#10'end'),
    (Option: 't'; Source: '  {% if n > 5 %}'#10'    big'#10'  {% endif %}'#10 +
      '  end'#10;
      Want: '      big'#10'    end'),
    (Option: 't'; Source: '  {%+ if n > 5 %}'#10'    big'#10'  {% endif +%}'#10 +
      '  end'#10;
      Want: '      big'#10'  '#10'  end'),
    (Option: 't'; Source: '  {# c #}'#10'  x {# d #}'#10'{% set a = 1 %}'#10#10 +
      '{{ a }}'#10;
      Want: '    x '#10'1'),
    (Option: 't'; Source: #9'{% raw %}'#10'  a'#10'  {% endraw %}'#10'b';
      Want: #9#10'  a'#10'  b'),
    (Option: 't'; Source: 'x  {% if n %}y{% endif %}'#10' {{ n }}'#10'z';
      Want: 'x  y 7'#10'z'),
    (Option: 't'; Source: '{% if zero %}a{% elif n == 7 %}b{% else %}c{% endif %}';
      Want: 'b'),
    (Option: 't'; Source: '{% if missing %}a{% else %}c{% endif %}';
      Want: 'c'),
    (Option: 't'; Source: '{% if zero %}a{% elif none %}b{% endif %}.';
      Want: '.'),
    (Option: 't'; Source: '{% for i in nums %}{{ i }}{% if not loop.last %},{% endif %}' +
      '{% endfor %}';
      Want: '3,1,2,3'),
    (Option: 't'; Source: '{% for i in nolist %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: 't'; Source: '{% for i in missing %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: 't'; Source: '{% for v in vlans if v.tags %}{{ loop.index }}/{{ loop.lengt' +
      'h }} {{ v.name }};{% endfor %}';
      Want: '1/2 users;2/2 Guest;'),
    (Option: 't'; Source: '{% for v in vlans if v.id > 99 %}x{% else %}no{% endfor %}';
      Want: 'no'),
    (Option: 't'; Source: '{% for k, v in d.items() %}{{ k }}={{ v }} {% endfor %}';
      Want: 'b=2 a=1 C=3 '),
    (Option: 't'; Source: '{% for k, v in d | dictsort %}{{ k }}={{ v }} {% endfor %}';
      Want: 'a=1 b=2 C=3 '),
    (Option: 't'; Source: '{% for a, (b, c) in [(1, (2, 3))] %}{{ a }}{{ b }}{{ c }}{% ' +
      'endfor %}';
      Want: '123'),
    (Option: 't'; Source: '{% for k in d %}{{ k }}{% endfor %}';
      Want: 'baC'),
    (Option: 't'; Source: '{% for c in "hé" %}[{{ c }}]{% endfor %}';
      Want: '[h][é]'),
    (Option: 't'; Source: '{% for i in 1, 2, 3 %}{{ i }}{% endfor %}';
      Want: '123'),
    (Option: 't'; Source: '{% for i in range(3) %}{{ loop.index0 }}{{ loop.revindex }}{' +
      '{ loop.revindex0 }}{{ loop.first }}{{ loop.last }}|{% endfor' +
      ' %}';
      Want: '032TrueFalse|121FalseFalse|210FalseTrue|'),
    (Option: 't'; Source: '{% for i in range(5) %}{{ loop.cycle("odd", "even") }} {% en' +
      'dfor %}';
      Want: 'odd even odd even odd '),
    (Option: 't'; Source: '{% for i in [1, 1, 2, 2, 1] %}{% if loop.changed(i) %}{{ i }' +
      '}{% endif %}{% endfor %}';
      Want: '121'),
    (Option: 't'; Source: '{% for i in nums %}{{ loop.previtem }}<{{ i }}>{{ loop.nexti' +
      'tem }} {% endfor %}';
      Want: '<3>1 3<1>2 1<2>3 2<3> '),
    (Option: 't'; Source: '{% for i in [1, 2] %}{% for j in [3, 4] %}{{ loop.index }}{{' +
      ' i }}{{ j }} {% endfor %}{{ loop.index }};{% endfor %}';
      Want: '113 214 1;123 224 2;'),
    (Option: 't'; Source: '{% for i in tree recursive %}{{ i.t }}{{ loop.depth }}{% if ' +
      'i.kids %}({{ loop(i.kids) }}){% endif %}{% endfor %}';
      Want: 'a1(b2c2(d3))e1'),
    (Option: 't'; Source: '{% set a = 1 %}{% for i in nums %}{% set a = i %}{% endfor %' +
      '}{{ a }}';
      Want: '1'),
    (Option: 't'; Source: '{% set a = 1 %}{% if n %}{% set a = 2 %}{% endif %}{{ a }}';
      Want: '2'),
    (Option: 't'; Source: '{% set ns = namespace(total=0, seen=[]) %}{% for i in nums %' +
      '}{% set ns.total = ns.total + i %}{% set ns.new = i %}{% end' +
      'for %}{{ ns.total }} {{ ns.new }} {{ ns.old }}';
      Want: '9 3 '),
    (Option: 't'; Source: '{% set a, b = 1, "x" %}{{ a }}{{ b }}';
      Want: '1x'),
    (Option: 't'; Source: '{% set t = 1, 2 %}{{ t }}';
      Want: '(1, 2)'),
    (Option: 't'; Source: '{% set b %}one {{ n }}{% endset %}{{ b }}{{ b | length }}';
      Want: 'one 75'),
    (Option: 't'; Source: '{% set b | upper | replace("O", "0") %}one{% endset %}{{ b }' +
      '}';
      Want: '0NE'),
    (Option: 't'; Source: '{% with a = 1, b = n %}{{ a + b }}{% endwith %}{{ a }}';
      Want: '8'),
    (Option: 't'; Source: '{% with %}{% set z = 1 %}{{ z }}{% endwith %}{{ z }}';
      Want: '1'),
    (Option: 't'; Source: '{% macro f(a, b=2, c="z") %}{{ a }}{{ b }}{{ c }}{% endmacro' +
      ' %}{{ f(1) }} {{ f(1, c=3) }} {{ f() }} {{ f(b=1, a=2) }} {{' +
      ' f(*[7, 8]) }} {{ f(**{"a": 5}) }}';
      Want: '12z 123 2z 21z 78z 52z'),
    (Option: 't'; Source: '{% macro f(a) %}{{ a }}{{ varargs }}{{ kwargs }}{% endmacro ' +
      '%}{{ f(1, 2, 3, k=4) }}';
      Want: '1(2, 3){''k'': 4}'),
    (Option: 't'; Source: '{% macro f(a, b=a) %}{{ a }}{{ b }}{% endmacro %}{{ f(1) }}';
      Want: '11'),
    (Option: 't'; Source: '{% macro f() %}{{ n }}{{ later }}{% endmacro %}{% set later ' +
      '= 5 %}{{ f() }}';
      Want: '75'),
    (Option: 't'; Source: '{% macro fact(k) %}{{ k * (fact(k - 1) | int) if k > 1 else ' +
      '1 }}{% endmacro %}{{ fact(6) }}';
      Want: '720'),
    (Option: 't'; Source: '{% macro box(t) %}<{{ t }}>{{ caller() }}</{{ t }}>{% endmac' +
      'ro %}{% call box("b") %}in {{ n }}{% endcall %}';
      Want: '<b>in 7</b>'),
    (Option: 't'; Source: '{% macro each(l) %}{% for i in l %}{{ caller(i, loop.index) ' +
      '}}{% endfor %}{% endmacro %}{% call(x, y=0) each(nums) %}{{ ' +
      'x }}:{{ y }} {% endcall %}';
      Want: '3:1 1:2 2:3 3:4 '),
    (Option: 't'; Source: '{% macro f() %}{{ caller is defined }}{% endmacro %}{{ f() }' +
      '}';
      Want: 'False'),
    (Option: 't'; Source: '{% filter upper %}abc {{ name }}{% endfilter %}';
      Want: 'ABC CORE-1'),
    (Option: 't'; Source: '{% filter replace("a", "b") | upper %}aXa{% endfilter %}';
      Want: 'BXB'),
    (Option: 't'; Source: '{% include "inc" %} {{ n }}';
      Want: 'inc 7  7'),
    (Option: 't'; Source: '{% set local = 1 %}{% include "inc" %}';
      Want: 'inc 7 1'),
    (Option: 't'; Source: '{% for local in [1, 2] %}{% include "inc" %};{% endfor %}';
      Want: 'inc 7 1;inc 7 2;'),
    (Option: 't'; Source: '{% include "inc" without context %}';
      Want: 'inc  '),
    (Option: 't'; Source: '{% include "nope" ignore missing %}.';
      Want: '.'),
    (Option: 't'; Source: '{% include ["nope", "inc"] %}';
      Want: 'inc 7 '),
    (Option: 't'; Source: '{% include ["nope", "no"] ignore missing with context %}.';
      Want: '.'),
    (Option: 't'; Source: '{% import "mac" as m %}{{ m.port("Gi1") }}'#10 +
      '{{ m.answer }}{{ m._hidden }}';
      Want: 'interface Gi1'#10' switchport access 1'#10'42'),
    (Option: 't'; Source: '{% from "mac" import port, answer as a %}{{ port("Gi1", "tru' +
      'nk", vlan=5) }}{{ a }}';
      Want: 'interface Gi1'#10' switchport trunk 542'),
    (Option: 't'; Source: '{% from "mac" import nothing %}{{ nothing is defined }}';
      Want: 'False'),
    (Option: 't'; Source: '{% import "usesn" as u %}{{ u.m() }}';
      Want: '[]'),
    (Option: 't'; Source: '{% import "usesn" as u with context %}{{ u.m() }}';
      Want: '[7]'),
    (Option: 't'; Source: '{% extends "base" %}';
      Want: 'A[base head]base 7!'),
    (Option: 't'; Source: '{% include "child" %}';
      Want: 'A[base head]child of base 7!T'),
    (Option: 't'; Source: '{% include "grand" %}';
      Want: 'A[base head]<child of base 7>base head!T'),
    (Option: 't'; Source: '{% include "over" %}';
      Want: '<3><1><2><3>'),
    (Option: 't'; Source: '{% include "loopblock" %}';
      Want: '3123'),
    (Option: 't'; Source: '{% include "noscope" %}';
      Want: '()()()()'),
    (Option: 't'; Source: '{% extends "base" %}{% block head %}{% endblock head %}{% bl' +
      'ock body %}{{ self.head() }}x{% endblock %}{% block foot %}{' +
      '% set q = 2 %}{{ q }}{% endblock %}';
      Want: 'A[]x!2'),
    (Option: 't'; Source: '{% if yes %}{% extends "base" %}{% endif %}';
      Want: 'A[base head]base 7!'),
    (Option: 't'; Source: '{% for i in interfaces %}'#10'interface {{ i.name }}'#10 +
      '  ip address {{ i.ip }}/{{ i.mask }}'#10 +
      '  {% if not i.up %}'#10'  shutdown'#10'  {% endif %}'#10 +
      '{% endfor %}'#10'end'#10;
      Want: 'interface Gi0/1'#10'  ip address 10.0.0.1/24'#10 +
      '  interface Gi0/2'#10'  ip address 10.0.1.1/30'#10 +
      '    shutdown'#10'  interface Lo0'#10'  ip address 1.1.1.1/32'#10 +
      '  end'),
    (Option: 't'; Source: '{% for city, group in interfaces | groupby("site.city") %}{{' +
      ' city }}: {{ group | map(attribute="name") | join(",") }}; {' +
      '% endfor %}';
      Want: 'aarau: Gi0/2,Lo0; Bern: Gi0/1; '),
    (Option: 't'; Source: '{% for g in interfaces | groupby("up") %}{{ g.grouper }}={{ ' +
      'g.list | length }} {% endfor %}';
      Want: 'False=1 True=2 '),
    (Option: 't'; Source: '{% for g in interfaces | groupby("site.city", case_sensitive' +
      '=true) %}{{ g.grouper }} {% endfor %}';
      Want: 'Aarau Bern aarau '),
    (Option: 't'; Source: '{% for g in vlans | groupby("nope", default="?") %}{{ g.grou' +
      'per }}{{ g.list | length }}{% endfor %}';
      Want: '?3'),
    (Option: 't'; Source: '{{ n -}}'#10#10'  {{- x }}';
      Want: '72.5'),
    (Option: 't'; Source: '{% if n is defined and n is odd %}ok{% endif %}';
      Want: 'ok'),
    (Option: 't'; Source: '{{'#10'  n'#10'}}';
      Want: '7'),
    (Option: 'b'; Source: 'plain text'#10;
      Want: 'plain text'),
    (Option: 'b'; Source: 'two ends'#10#10;
      Want: 'two ends'#10),
    (Option: 'b'; Source: 'dos'#13#10'lines'#13#10'{{ n }}'#13#10;
      Want: 'dos'#10'lines'#10'7'),
    (Option: 'b'; Source: 'a {# comment {{ n }} #} b';
      Want: 'a  b'),
    (Option: 'b'; Source: 'a {#- c -#} b';
      Want: 'ab'),
    (Option: 'b'; Source: '{% raw %}{{ n }} {% if %}{% endraw %}!';
      Want: '{{ n }} {% if %}!'),
    (Option: 'b'; Source: 'x {%- raw -%} {{ a }} {%- endraw -%} y';
      Want: 'x{{ a }}y'),
    (Option: 'b'; Source: '{ { % } }} %} {';
      Want: '{ { % } }} %} {'),
    (Option: 'b'; Source: '{{ "}}" }}{{ "%}" }}';
      Want: '}}%}'),
    (Option: 'b'; Source: '{{ {"a": {"b": 1}}["a"] }}';
      Want: '{''b'': 1}'),
    (Option: 'b'; Source: '  {%- if n %}  yes  {%- endif -%}  '#10'  z';
      Want: '  yesz'),
    (Option: 'b'; Source: 'a'#10'  {{- n -}}  '#10' b';
      Want: 'a7b'),
    (Option: 'b'; Source: '{% if n > 5 %}'#10'big'#10'{% endif %}'#10'end';
      Want: 'big'#10'end'),
    (Option: 'b'; Source: '  {% if n > 5 %}'#10'    big'#10'  {% endif %}'#10 +
      '  end'#10;
      Want: '    big'#10'  end'),
    (Option: 'b'; Source: '  {%+ if n > 5 %}'#10'    big'#10'  {% endif +%}'#10 +
      '  end'#10;
      Want: '      big'#10#10'  end'),
    (Option: 'b'; Source: '  {# c #}'#10'  x {# d #}'#10'{% set a = 1 %}'#10#10 +
      '{{ a }}'#10;
      Want: '  x '#10'1'),
    (Option: 'b'; Source: #9'{% raw %}'#10'  a'#10'  {% endraw %}'#10'b';
      Want: #10'  a'#10'b'),
    (Option: 'b'; Source: 'x  {% if n %}y{% endif %}'#10' {{ n }}'#10'z';
      Want: 'x  y 7'#10'z'),
    (Option: 'b'; Source: '{% if zero %}a{% elif n == 7 %}b{% else %}c{% endif %}';
      Want: 'b'),
    (Option: 'b'; Source: '{% if missing %}a{% else %}c{% endif %}';
      Want: 'c'),
    (Option: 'b'; Source: '{% if zero %}a{% elif none %}b{% endif %}.';
      Want: '.'),
    (Option: 'b'; Source: '{% for i in nums %}{{ i }}{% if not loop.last %},{% endif %}' +
      '{% endfor %}';
      Want: '3,1,2,3'),
    (Option: 'b'; Source: '{% for i in nolist %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: 'b'; Source: '{% for i in missing %}x{% else %}none{% endfor %}';
      Want: 'none'),
    (Option: 'b'; Source: '{% for v in vlans if v.tags %}{{ loop.index }}/{{ loop.lengt' +
      'h }} {{ v.name }};{% endfor %}';
      Want: '1/2 users;2/2 Guest;'),
    (Option: 'b'; Source: '{% for v in vlans if v.id > 99 %}x{% else %}no{% endfor %}';
      Want: 'no'),
    (Option: 'b'; Source: '{% for k, v in d.items() %}{{ k }}={{ v }} {% endfor %}';
      Want: 'b=2 a=1 C=3 '),
    (Option: 'b'; Source: '{% for k, v in d | dictsort %}{{ k }}={{ v }} {% endfor %}';
      Want: 'a=1 b=2 C=3 '),
    (Option: 'b'; Source: '{% for a, (b, c) in [(1, (2, 3))] %}{{ a }}{{ b }}{{ c }}{% ' +
      'endfor %}';
      Want: '123'),
    (Option: 'b'; Source: '{% for k in d %}{{ k }}{% endfor %}';
      Want: 'baC'),
    (Option: 'b'; Source: '{% for c in "hé" %}[{{ c }}]{% endfor %}';
      Want: '[h][é]'),
    (Option: 'b'; Source: '{% for i in 1, 2, 3 %}{{ i }}{% endfor %}';
      Want: '123'),
    (Option: 'b'; Source: '{% for i in range(3) %}{{ loop.index0 }}{{ loop.revindex }}{' +
      '{ loop.revindex0 }}{{ loop.first }}{{ loop.last }}|{% endfor' +
      ' %}';
      Want: '032TrueFalse|121FalseFalse|210FalseTrue|'),
    (Option: 'b'; Source: '{% for i in range(5) %}{{ loop.cycle("odd", "even") }} {% en' +
      'dfor %}';
      Want: 'odd even odd even odd '),
    (Option: 'b'; Source: '{% for i in [1, 1, 2, 2, 1] %}{% if loop.changed(i) %}{{ i }' +
      '}{% endif %}{% endfor %}';
      Want: '121'),
    (Option: 'b'; Source: '{% for i in nums %}{{ loop.previtem }}<{{ i }}>{{ loop.nexti' +
      'tem }} {% endfor %}';
      Want: '<3>1 3<1>2 1<2>3 2<3> '),
    (Option: 'b'; Source: '{% for i in [1, 2] %}{% for j in [3, 4] %}{{ loop.index }}{{' +
      ' i }}{{ j }} {% endfor %}{{ loop.index }};{% endfor %}';
      Want: '113 214 1;123 224 2;'),
    (Option: 'b'; Source: '{% for i in tree recursive %}{{ i.t }}{{ loop.depth }}{% if ' +
      'i.kids %}({{ loop(i.kids) }}){% endif %}{% endfor %}';
      Want: 'a1(b2c2(d3))e1'),
    (Option: 'b'; Source: '{% set a = 1 %}{% for i in nums %}{% set a = i %}{% endfor %' +
      '}{{ a }}';
      Want: '1'),
    (Option: 'b'; Source: '{% set a = 1 %}{% if n %}{% set a = 2 %}{% endif %}{{ a }}';
      Want: '2'),
    (Option: 'b'; Source: '{% set ns = namespace(total=0, seen=[]) %}{% for i in nums %' +
      '}{% set ns.total = ns.total + i %}{% set ns.new = i %}{% end' +
      'for %}{{ ns.total }} {{ ns.new }} {{ ns.old }}';
      Want: '9 3 '),
    (Option: 'b'; Source: '{% set a, b = 1, "x" %}{{ a }}{{ b }}';
      Want: '1x'),
    (Option: 'b'; Source: '{% set t = 1, 2 %}{{ t }}';
      Want: '(1, 2)'),
    (Option: 'b'; Source: '{% set b %}one {{ n }}{% endset %}{{ b }}{{ b | length }}';
      Want: 'one 75'),
    (Option: 'b'; Source: '{% set b | upper | replace("O", "0") %}one{% endset %}{{ b }' +
      '}';
      Want: '0NE'),
    (Option: 'b'; Source: '{% with a = 1, b = n %}{{ a + b }}{% endwith %}{{ a }}';
      Want: '8'),
    (Option: 'b'; Source: '{% with %}{% set z = 1 %}{{ z }}{% endwith %}{{ z }}';
      Want: '1'),
    (Option: 'b'; Source: '{% macro f(a, b=2, c="z") %}{{ a }}{{ b }}{{ c }}{% endmacro' +
      ' %}{{ f(1) }} {{ f(1, c=3) }} {{ f() }} {{ f(b=1, a=2) }} {{' +
      ' f(*[7, 8]) }} {{ f(**{"a": 5}) }}';
      Want: '12z 123 2z 21z 78z 52z'),
    (Option: 'b'; Source: '{% macro f(a) %}{{ a }}{{ varargs }}{{ kwargs }}{% endmacro ' +
      '%}{{ f(1, 2, 3, k=4) }}';
      Want: '1(2, 3){''k'': 4}'),
    (Option: 'b'; Source: '{% macro f(a, b=a) %}{{ a }}{{ b }}{% endmacro %}{{ f(1) }}';
      Want: '11'),
    (Option: 'b'; Source: '{% macro f() %}{{ n }}{{ later }}{% endmacro %}{% set later ' +
      '= 5 %}{{ f() }}';
      Want: '75'),
    (Option: 'b'; Source: '{% macro fact(k) %}{{ k * (fact(k - 1) | int) if k > 1 else ' +
      '1 }}{% endmacro %}{{ fact(6) }}';
      Want: '720'),
    (Option: 'b'; Source: '{% macro box(t) %}<{{ t }}>{{ caller() }}</{{ t }}>{% endmac' +
      'ro %}{% call box("b") %}in {{ n }}{% endcall %}';
      Want: '<b>in 7</b>'),
    (Option: 'b'; Source: '{% macro each(l) %}{% for i in l %}{{ caller(i, loop.index) ' +
      '}}{% endfor %}{% endmacro %}{% call(x, y=0) each(nums) %}{{ ' +
      'x }}:{{ y }} {% endcall %}';
      Want: '3:1 1:2 2:3 3:4 '),
    (Option: 'b'; Source: '{% macro f() %}{{ caller is defined }}{% endmacro %}{{ f() }' +
      '}';
      Want: 'False'),
    (Option: 'b'; Source: '{% filter upper %}abc {{ name }}{% endfilter %}';
      Want: 'ABC CORE-1'),
    (Option: 'b'; Source: '{% filter replace("a", "b") | upper %}aXa{% endfilter %}';
      Want: 'BXB'),
    (Option: 'b'; Source: '{% include "inc" %} {{ n }}';
      Want: 'inc 7  7'),
    (Option: 'b'; Source: '{% set local = 1 %}{% include "inc" %}';
      Want: 'inc 7 1'),
    (Option: 'b'; Source: '{% for local in [1, 2] %}{% include "inc" %};{% endfor %}';
      Want: 'inc 7 1;inc 7 2;'),
    (Option: 'b'; Source: '{% include "inc" without context %}';
      Want: 'inc  '),
    (Option: 'b'; Source: '{% include "nope" ignore missing %}.';
      Want: '.'),
    (Option: 'b'; Source: '{% include ["nope", "inc"] %}';
      Want: 'inc 7 '),
    (Option: 'b'; Source: '{% include ["nope", "no"] ignore missing with context %}.';
      Want: '.'),
    (Option: 'b'; Source: '{% import "mac" as m %}{{ m.port("Gi1") }}'#10 +
      '{{ m.answer }}{{ m._hidden }}';
      Want: 'interface Gi1'#10' switchport access 1'#10'42'),
    (Option: 'b'; Source: '{% from "mac" import port, answer as a %}{{ port("Gi1", "tru' +
      'nk", vlan=5) }}{{ a }}';
      Want: 'interface Gi1'#10' switchport trunk 542'),
    (Option: 'b'; Source: '{% from "mac" import nothing %}{{ nothing is defined }}';
      Want: 'False'),
    (Option: 'b'; Source: '{% import "usesn" as u %}{{ u.m() }}';
      Want: '[]'),
    (Option: 'b'; Source: '{% import "usesn" as u with context %}{{ u.m() }}';
      Want: '[7]'),
    (Option: 'b'; Source: '{% extends "base" %}';
      Want: 'A[base head]base 7!'),
    (Option: 'b'; Source: '{% include "child" %}';
      Want: 'A[base head]child of base 7!T'),
    (Option: 'b'; Source: '{% include "grand" %}';
      Want: 'A[base head]<child of base 7>base head!T'),
    (Option: 'b'; Source: '{% include "over" %}';
      Want: '<3><1><2><3>'),
    (Option: 'b'; Source: '{% include "loopblock" %}';
      Want: '3123'),
    (Option: 'b'; Source: '{% include "noscope" %}';
      Want: '()()()()'),
    (Option: 'b'; Source: '{% extends "base" %}{% block head %}{% endblock head %}{% bl' +
      'ock body %}{{ self.head() }}x{% endblock %}{% block foot %}{' +
      '% set q = 2 %}{{ q }}{% endblock %}';
      Want: 'A[]x!2'),
    (Option: 'b'; Source: '{% if yes %}{% extends "base" %}{% endif %}';
      Want: 'A[base head]base 7!'),
    (Option: 'b'; Source: '{% for i in interfaces %}'#10'interface {{ i.name }}'#10 +
      '  ip address {{ i.ip }}/{{ i.mask }}'#10 +
      '  {% if not i.up %}'#10'  shutdown'#10'  {% endif %}'#10 +
      '{% endfor %}'#10'end'#10;
      Want: 'interface Gi0/1'#10'  ip address 10.0.0.1/24'#10 +
      'interface Gi0/2'#10'  ip address 10.0.1.1/30'#10 +
      '  shutdown'#10'interface Lo0'#10'  ip address 1.1.1.1/32'#10 +
      'end'),
    (Option: 'b'; Source: '{% for city, group in interfaces | groupby("site.city") %}{{' +
      ' city }}: {{ group | map(attribute="name") | join(",") }}; {' +
      '% endfor %}';
      Want: 'aarau: Gi0/2,Lo0; Bern: Gi0/1; '),
    (Option: 'b'; Source: '{% for g in interfaces | groupby("up") %}{{ g.grouper }}={{ ' +
      'g.list | length }} {% endfor %}';
      Want: 'False=1 True=2 '),
    (Option: 'b'; Source: '{% for g in interfaces | groupby("site.city", case_sensitive' +
      '=true) %}{{ g.grouper }} {% endfor %}';
      Want: 'Aarau Bern aarau '),
    (Option: 'b'; Source: '{% for g in vlans | groupby("nope", default="?") %}{{ g.grou' +
      'per }}{{ g.list | length }}{% endfor %}';
      Want: '?3'),
    (Option: 'b'; Source: '{{ n -}}'#10#10'  {{- x }}';
      Want: '72.5'),
    (Option: 'b'; Source: '{% if n is defined and n is odd %}ok{% endif %}';
      Want: 'ok'),
    (Option: 'b'; Source: '{{'#10'  n'#10'}}';
      Want: '7'),
    (Option: 'l'; Source: 'plain text'#10;
      Want: 'plain text'),
    (Option: 'l'; Source: 'two ends'#10#10;
      Want: 'two ends'#10),
    (Option: 'l'; Source: 'dos'#13#10'lines'#13#10'{{ n }}'#13#10;
      Want: 'dos'#10'lines'#10'7'),
    (Option: 'l'; Source: 'a {# comment {{ n }} #} b';
      Want: 'a  b'),
    (Option: 'l'; Source: 'a {#- c -#} b';
      Want: 'ab'),
    (Option: 'l'; Source: '{% raw %}{{ n }} {% if %}{% endraw %}!';
      Want: '{{ n }} {% if %}!'),
    (Option: 'l'; Source: 'x {%- raw -%} {{ a }} {%- endraw -%} y';
      Want: 'x{{ a }}y'),
    (Option: 'l'; Source: '{ { % } }} %} {';
      Want: '{ { % } }} %} {'),
    (Option: 'l'; Source: '{{ "}}" }}{{ "%}" }}';
      Want: '}}%}'),
    (Option: 'l'; Source: '{{ {"a": {"b": 1}}["a"] }}';
      Want: '{''b'': 1}'),
    (Option: 'l'; Source: '  {%- if n %}  yes  {%- endif -%}  '#10'  z';
      Want: '  yesz'),
    (Option: 'l'; Source: 'a'#10'  {{- n -}}  '#10' b';
      Want: 'a7b'),
    (Option: 'l'; Source: '{% if n > 5 %}'#10'big'#10'{% endif %}'#10'end';
      Want: #10'big'#10#10'end'),
    (Option: 'l'; Source: '  {% if n > 5 %}'#10'    big'#10'  {% endif %}'#10 +
      '  end'#10;
      Want: #10'    big'#10#10'  end'),
    (Option: 'l'; Source: '  {%+ if n > 5 %}'#10'    big'#10'  {% endif +%}'#10 +
      '  end'#10;
      Want: '  '#10'    big'#10#10'  end'),
    (Option: 'l'; Source: '  {# c #}'#10'  x {# d #}'#10'{% set a = 1 %}'#10#10 +
      '{{ a }}'#10;
      Want: #10'  x '#10#10#10'1'),
    (Option: 'l'; Source: #9'{% raw %}'#10'  a'#10'  {% endraw %}'#10'b';
      Want: #10'  a'#10#10'b'),
    (Option: 'l'; Source: 'x  {% if n %}y{% endif %}'#10' {{ n }}'#10'z';
      Want: 'x  y'#10' 7'#10'z'),
    (Option: 'l'; Source: '{% if zero %}a{% elif n == 7 %}b{% else %}c{% endif %}';
      Want: 'b'),
    (Option: 'l'; Source: '{% if missing %}a{% else %}c{% endif %}';
      Want: 'c'),
    (Option: 'k'; Source: 'plain text'#10;
      Want: 'plain text'#10),
    (Option: 'k'; Source: 'two ends'#10#10;
      Want: 'two ends'#10#10),
    (Option: 'k'; Source: 'dos'#13#10'lines'#13#10'{{ n }}'#13#10;
      Want: 'dos'#10'lines'#10'7'#10),
    (Option: 'k'; Source: 'a {# comment {{ n }} #} b';
      Want: 'a  b'),
    (Option: 's'; Source: '{{ missing }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing | default(1) }}';
      Want: '1'),
    (Option: 's'; Source: '{{ d.nope }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{% if missing %}{% endif %}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing is defined }}';
      Want: 'False'),
    (Option: 's'; Source: '{% for i in missing %}{% endfor %}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing == 1 }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing | upper }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing ~ "a" }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ missing or 1 }}';
      Want: #0'undefined'),
    (Option: 's'; Source: '{{ d.a }}';
      Want: '1'),
    (Option: 's'; Source: '{{ "a" if zero }}';
      Want: ''),
    (Option: 'e'; Source: '{{ html }}';
      Want: '&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt' +
      ';'),
    (Option: 'e'; Source: '{{ html | safe }}';
      Want: '<a href="x">Tom & ''Jerry''</a>'),
    (Option: 'e'; Source: '{{ html | e }}';
      Want: '&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt' +
      ';'),
    (Option: 'e'; Source: '{{ html | upper }}';
      Want: '&lt;A HREF=&#34;X&#34;&gt;TOM &amp; &#39;JERRY&#39;&lt;/A&gt' +
      ';'),
    (Option: 'e'; Source: '{{ "<b>" | safe ~ html }}';
      Want: '<b>&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a' +
      '&gt;'),
    (Option: 'e'; Source: '{{ "<b>" ~ html }}';
      Want: '&lt;b&gt;&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;' +
      '&lt;/a&gt;'),
    (Option: 'e'; Source: '{{ "<b>" | safe + "<i>" }}';
      Want: '<b>&lt;i&gt;'),
    (Option: 'e'; Source: '{{ ["<", ">" | safe] | join("&") }}';
      Want: '&lt;&amp;>'),
    (Option: 'e'; Source: '{{ ["<", ">"] | join("&") }}';
      Want: '&lt;&amp;&gt;'),
    (Option: 'e'; Source: '{% macro f(x) %}<p>{{ x }}</p>{% endmacro %}{{ f("<") }}';
      Want: '<p>&lt;</p>'),
    (Option: 'e'; Source: '{% set b %}<p>{{ html }}{% endset %}{{ b }}';
      Want: '<p>&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a' +
      '&gt;'),
    (Option: 'e'; Source: '{% filter upper %}<p>{{ "<" }}{% endfilter %}';
      Want: '<P>&LT;'),
    (Option: 'e'; Source: '{% include "base" %}{{ d | tojson }}';
      Want: 'A[base head]base 7!{"C": 3, "a": 1, "b": 2}'),
    (Option: 'e'; Source: '{{ {"a": "<"} }}';
      Want: '{&#39;a&#39;: &#39;&lt;&#39;}'),
    (Option: 'e'; Source: '{{ "<x>" | safe | replace("x", "y") }}';
      Want: '<y>'),
    (Option: 'e'; Source: '{{ html is escaped }}';
      Want: 'False'),
    (Option: 'e'; Source: '{{ (html | e) is escaped }}';
      Want: 'True'),
    (Option: 'e'; Source: '{{ html | striptags }}';
      Want: 'Tom &amp; &#39;Jerry&#39;'),
    (Option: 'e'; Source: '{{ "<%s>" | safe | format("<") }}';
      Want: '<&lt;>'),
    (Option: 'e'; Source: '{{ "<%s>" | safe % "<" }}';
      Want: '<&lt;>'),
    (Option: 'e'; Source: '{{ ("<x>" | safe).replace("x", "<") }}';
      Want: '<&lt;>'),
    (Option: 'e'; Source: '{{ "<x>" | safe | replace("x", "<") }}';
      Want: '<&lt;>'),
    (Option: 'e'; Source: '{{ ("<br>" | safe).join(["<", "a"]) }}';
      Want: '&lt;<br>a'),
    (Option: 'e'; Source: '{{ "<" | join("&") }}';
      Want: '&lt;'),
    (Option: 'e'; Source: '{{ "<a>" | safe | upper }}';
      Want: '<A>'),
    (Option: 'e'; Source: '{{ ("<a>" | safe)[0] }}';
      Want: '<'),
    (Option: 'e'; Source: '{{ "<%s %d>" % (html, 5) }}';
      Want: '&lt;&lt;a href=&#34;x&#34;&gt;Tom &amp; &#39;Jerry&#39;&lt;/' +
      'a&gt; 5&gt;'));
