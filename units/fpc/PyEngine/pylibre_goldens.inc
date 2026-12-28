{ Made by src/pylib_goldens.py from src/pylib_cases/re.py: do not
  edit. }

const
  cCases: array[0..27] of record
    Code, Prints: string;
  end = (
    (Code: 'import re';
    Prints: ''),
    (Code: 'def e(f):'#10'    try: return f()'#10 +
      '    except re.error as x: return ''error: '' + str(x)'#10 +
      '    except Exception as x: return type(x).__name__ + '': ''' +
      ' + str(x)';
    Prints: ''),
    (Code: 'print(re.findall(r"\d+", "a1b22"), re.findall(r"(\w)(\d)?"' +
      ', "a1b"), re.findall("(b)|a", "ab"))';
    Prints: '[''1'', ''22''] [(''a'', ''1''), (''b'', '''')] ['''', ''b' +
      ''']'#10),
    (Code: 'm = re.search(r"(?P<y>\d{4})-(?P<m>\d\d)(x)?", "on 2024-05' +
      ', '#195#169'")';
    Prints: ''),
    (Code: 'print(m, m.group(), m.group(1), m.group("m"), m.group(1, "' +
      'm", 3), m[0], m["y"], m[3])';
    Prints: '<re.Match object; span=(3, 10), match=''2024-05''> 2024-05' +
      ' 2024 05 (''2024'', ''05'', None) 2024-05 2024 None'#10),
    (Code: 'print(m.groups(), m.groups("-"), m.start(), m.end("y"), m.' +
      'span(3), m.lastindex, m.lastgroup, m.pos, m.endpos)';
    Prints: '(''2024'', ''05'', None) (''2024'', ''05'', ''-'') 3 7 (-1' +
      ', -1) 2 m 0 13'#10),
    (Code: 'print(sorted(m.groupdict().items()), sorted(m.groupdict(0)' +
      '.items(), key=str), m.regs, m.string, m.expand(r"\2/\g<y>"' +
      '))';
    Prints: '[(''m'', ''05''), (''y'', ''2024'')] [(''m'', ''05''), (''' +
      'y'', ''2024'')] ((3, 10), (3, 7), (8, 10), (-1, -1)) on 20' +
      '24-05, '#195#169' 05/2024'#10),
    (Code: 'print(bool(m), m.re.pattern, m.re.groups, sorted(m.re.grou' +
      'pindex.items()), int(m.re.flags))';
    Prints: 'True (?P<y>\d{4})-(?P<m>\d\d)(x)? 3 [(''m'', 2), (''y'', 1' +
      ')] 32'#10),
    (Code: 'print(re.match("b", "ab"), re.fullmatch("a.", "ab").span()' +
      ', re.search("'#195#169'", "a'#195#169'").span())';
    Prints: 'None (0, 2) (1, 2)'#10),
    (Code: 'p = re.compile("[a-z]+", re.I | re.M)';
    Prints: ''),
    (Code: 'print(p, re.compile(b"a"), re.compile("x", re.A), p == re.' +
      'compile("[a-z]+", re.M | re.I), p == re.compile("x"), p !=' +
      ' 3)';
    Prints: 're.compile(''[a-z]+'', re.IGNORECASE|re.MULTILINE) re.comp' +
      'ile(b''a'') re.compile(''x'', re.ASCII) True False True'#10),
    (Code: 'print(p.match("1ab", 1), p.match("1ab", 1, 2), p.search("A' +
      'BC", 1, -1), p.findall("ab cd", 1, 4), re.compile(p) is p)';
    Prints: '<re.Match object; span=(1, 3), match=''ab''> <re.Match obj' +
      'ect; span=(1, 2), match=''a''> None [''b'', ''c''] True'#10),
    (Code: 'print([x.span() for x in p.finditer("ab cd")], [x.span() f' +
      'or x in re.finditer("x*", "axb")])';
    Prints: '[(0, 2), (3, 5)] [(0, 0), (1, 2), (2, 2), (3, 3)]'#10),
    (Code: 'print(re.sub("x*", "-", "abxd"), re.sub(r"(\w)(\w)", r"\2\' +
      '1", "abcd", 1), re.subn("b", "<\\g<0>>", "abcb"), re.sub("' +
      'a", "b", "aaa", count=2))';
    Prints: '-a-b--d- bacd (''a<b>c<b>'', 2) bba'#10),
    (Code: 'print(re.sub("['#195#169'a]", lambda m: "'#195#169 +
      '" + m.group(), "x'#195#169 +
      'yaz"), re.subn("x*", lambda m: "-", "abxd"), re.sub(".", l' +
      'ambda m: "", "abc", 2))';
    Prints: 'x'#195#169#195#169'y'#195#169'az (''-a-b--d-'', 5) c'#10),
    (Code: 'print(re.split(",", "a,b,c"), re.split("(,)", "a,b,c", max' +
      'split=1), re.split("(x)|,", "a,'#195#169 +
      'xc"), re.split("x*", "axbc"), re.split(",", "a,b", -1))';
    Prints: '[''a'', ''b'', ''c''] [''a'', '','', ''b,c''] [''a'', None' +
      ', '''#195#169 +
      ''', ''x'', ''c''] ['''', ''a'', '''', ''b'', ''c'', ''''] ' +
      '[''a,b'']'#10),
    (Code: 'print(re.findall(b"\\w", b"a\xe9b"), re.sub(b"a", b"b", b"' +
      'cat"), re.split(b",", b"a,b"), re.search(b"b", bytearray(b' +
      '"ab")).group())';
    Prints: '[b''a'', b''b''] b''cbt'' [b''a'', b''b''] b''b'''#10),
    (Code: 'print(re.escape("a.b*c"), re.escape(b"a+"), re.sub("a", "\' +
      '\n", "bab"))';
    Prints: 'a\.b\*c b''a\\+'' b'#10'b'#10),
    (Code: 's = p.scanner("ab cd"); print(s.match(), s.match(), s.patt' +
      'ern is p)';
    Prints: '<re.Match object; span=(0, 2), match=''ab''> None True'#10),
    (Code: 's = p.scanner("ab cd"); print(s.search(), s.search(), s.se' +
      'arch())';
    Prints: '<re.Match object; span=(0, 2), match=''ab''> <re.Match obj' +
      'ect; span=(3, 5), match=''cd''> None'#10),
    (Code: 'print(e(lambda: re.compile("(a")), ''|'', e(lambda: re.com' +
      'pile("a\n(b")), ''|'', e(lambda: re.compile("*")), ''|'', ' +
      'e(lambda: re.sub("a", "\\1", "a")))';
    Prints: 'error: missing ), unterminated subpattern at position 0 | ' +
      'error: missing ), unterminated subpattern at position 2 (l' +
      'ine 2, column 1) | error: nothing to repeat at position 0 ' +
      '| error: invalid group reference 1 at position 1'#10),
    (Code: 'print(e(lambda: m.group(9)), ''|'', e(lambda: m["q"]), ''|' +
      ''', e(lambda: re.sub("(a)", "\\g<q>", "a")), ''|'', e(lamb' +
      'da: re.match("a", b"a")), ''|'', e(lambda: re.match(b"a", ' +
      '"a")))';
    Prints: 'IndexError: no such group | IndexError: no such group | In' +
      'dexError: unknown group name ''q'' | TypeError: cannot use' +
      ' a string pattern on a bytes-like object | TypeError: cann' +
      'ot use a bytes pattern on a string-like object'#10),
    (Code: 'print(e(lambda: re.match("a", 5)), ''|'', e(lambda: re.com' +
      'pile(5)), ''|'', e(lambda: re.compile(p, re.I)), ''|'', e(' +
      'lambda: re.sub("a", lambda m: 1/0 if m else 0, "a")).split' +
      '('':'')[0])';
    Prints: 'TypeError: expected string or bytes-like object, got ''int' +
      ''' | TypeError: first argument must be string or compiled ' +
      'pattern | ValueError: cannot process flags argument with a' +
      ' compiled pattern | ZeroDivisionError'#10),
    (Code: 'try: re.compile("ab(c")'#10 +
      'except re.error as x: print(x.msg, x.pattern, x.pos, x.lin' +
      'eno, x.colno, isinstance(x, Exception))';
    Prints: 'missing ), unterminated subpattern ab(c 2 1 3 True'#10),
    (Code: 'print({p: 1}[re.compile("[a-z]+", re.M | re.I)], hash(p) =' +
      '= hash(re.compile("[a-z]+", re.M | re.I)))';
    Prints: '1 True'#10),
    (Code: 'kept = []; re.sub("(.)", lambda m: kept.append(m), "ab"); ' +
      'print([k.group(1) for k in kept], re.sub("b", "", "abc"))';
    Prints: '[''a'', ''b''] ac'#10),
    (Code: 'print(type(m).__name__, type(p).__name__, isinstance(m, re' +
      '.Match), isinstance(p, re.Pattern), callable(p))';
    Prints: 'Match Pattern True True False'#10),
    (Code: 'print(re.search(r"(?<=a)b(?!c)", "abc abd"), re.match(r"(?' +
      'i:A)b", "ab"), re.findall(r"^\w+$", "a\nbc", re.M), re.mat' +
      'ch(r"(?x) a  b # c", "ab"))';
    Prints: '<re.Match object; span=(5, 6), match=''b''> <re.Match obje' +
      'ct; span=(0, 2), match=''ab''> [''a'', ''bc''] <re.Match o' +
      'bject; span=(0, 2), match=''ab''>'#10));
