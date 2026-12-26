{ Written by src/urlparse_goldens.py with CPython 3.12.13; do not edit. }

const
  { the characters that a host may not hold }
  cForbidden: array[0..18] of Integer = (
    $2047, $2048, $2049, $2100, $2101, $2105, $2106, $2A74,
    $FE13, $FE16, $FE55, $FE56, $FE5F, $FE6B, $FF03, $FF0F,
    $FF1A, $FF1F, $FF20);
  cUrlCases: array[0..3414] of string = (
    '["split", ["\u0000HTTP://[v.a]/a;p;q?/../\u0000", " Ftp\n", true],' +
    ' {"error": "IPvFuture address is invalid"}]',
    '["split", ["a.b-c+d:g;x=1/../y#f#g'#194#160'", "", true], [["a.b-c' +
    '+d", "", "g;x=1/../y", "", "f#g'#194#160'"], "a.b-c+d:g;x=1/../y#f' +
    '#g'#194#160'", [null, null, null, null]]]',
    '["split", ["\nx://:??#a?b\u0000", " Ftp\n", false], [["x", ":", ""' +
    ', "?#a?b\u0000", ""], "x://:??#a?b\u0000", [null, null, null, null' +
    ']]]',
    '["split", ["file:/a b??#f#g\u0000", "x", false], [["file", "", "/a' +
    ' b", "?#f#g\u0000", ""], "file:///a b??#f#g\u0000", [null, null, n' +
    'ull, null]]]',
    '["split", ["'#194#160'ftp:;x?x/='#195#169'", " Ftp\n", true], [["F' +
    'tp", "", "'#194#160'ftp:;x", "x/='#195#169'", ""], "Ftp:'#194#160'f' +
    'tp:;x?x/='#195#169'", [null, null, null, null]]]',
    '["split", ["\u001fx://[g::];x?#a?b\t", "", true], {"error": "Inval' +
    'id IPv6 URL"}]',
    '["split", ["\u0000file:/a b?a=1&b=2;c\u001f", " Ftp\n", true], [["' +
    'file", "", "/a b", "a=1&b=2;c\u001f", ""], "file:///a b?a=1&b=2;c\' +
    'u001f", [null, null, null, null]]]',
    '["split", ["\u001fHTTP://example.com/a;p;q?a##;", " Ftp\n", false]' +
    ', [["http", "example.com", "/a;p;q", "a##;", ""], "http://example.' +
    'com/a;p;q?a##;", [null, null, "example.com", null]]]',
    '["split", ["x:/a;p;q?/../#f#g\u0000", " Ftp\n", true], [["x", "", ' +
    '"/a;p;q", "/../", "f#g\u0000"], "x:/a;p;q?/../#f#g\u0000", [null, ' +
    'null, null, null]]]',
    '["split", [" ftp://[vz.a]a/b?a=1&b=2;c#f#g\n", "", true], {"error"' +
    ': "Invalid IPv6 URL"}]',
    '["split", ["http://x?a=1#f\u0000", "", true], [["http", "x", "", "' +
    'a=1", "f\u0000"], "http://x?a=1#f\u0000", [null, null, "x", null]]' +
    ']',
    '["split", ["'#194#160'http://a@b@c:1.?/../\t", "", true], [["", ""' +
    ', "'#194#160'http://a@b@c:1.", "/../", ""], "'#194#160'http://a@b@' +
    'c:1.?/../", [null, null, null, null]]]',
    '["split", ["'#194#160'x:/a;p;q?a=1 ", "", true], [["", "", "'#194#160 +
    'x:/a;p;q", "a=1 ", ""], "'#194#160'x:/a;p;q?a=1 ", [null, null, nu' +
    'll, null]]]',
    '["split", ["sip://x?a=1#\u0000", "", false], [["sip", "x", "", "a=' +
    '1#\u0000", ""], "sip://x?a=1#\u0000", [null, null, "x", null]]]',
    '["split", ["https:.#;\n", "x", true], [["https", "", ".", "", ";"]' +
    ', "https:.#;", [null, null, null, null]]]',
    '["split", ["ftp:../..?/../# ", "", true], [["ftp", "", "../..", "/' +
    '../", " "], "ftp:../..?/../# ", [null, null, null, null]]]',
    '["split", ["\ntel:../..?a##f\n", "http", true], [["tel", "", "../.' +
    '.", "a", "#f"], "tel:../..?a##f", [null, null, null, null]]]',
    '["split", ["itms-services://a[::1]/a b?#a?b'#194#160'", "x", true]' +
    ', {"error": "Invalid IPv6 URL"}]',
    '["split", ["mailto://h: 80.?x='#195#169'#a?b ", "x", true], [["mai' +
    'lto", "h: 80.", "", "x='#195#169'", "a?b "], "mailto://h: 80.?x='#195 +
    #169'#a?b ", [null, null, "h", {"error": "Port could not be cast to' +
    ' integer value as '' 80.''"}]]]',
    '["split", ["\u001ft\rel:/a/b?a##;", "", true], [["tel", "", "/a/b"' +
    ', "a", "#;"], "tel:/a/b?a##;", [null, null, null, null]]]',
    '["split", ["\u0000file:/a//b?/../\u0000", "", true], [["file", "",' +
    ' "/a//b", "/../\u0000", ""], "file:///a//b?/../\u0000", [null, nul' +
    'l, null, null]]]',
    '["split", ["itms-services:/a/../b?a##f#g", " Ftp\n", true], [["itm' +
    's-services", "", "/a/../b", "a", "#f#g"], "itms-services:///a/../b' +
    '?a##f#g", [null, null, null, null]]]',
    '["split", ["x://@h:/a//b#f", "http", true], [["x", "@h:", "/a//b",' +
    ' "", "f"], "x://@h:/a//b#f", ["", null, "h", null]]]',
    '["split", ["tel://a[::1]:?a=1#f#g\t", "x", true], {"error": "Inval' +
    'id IPv6 URL"}]',
    '["split", ["http://EXAMPLE.'#195#132'/a b?x='#195#169'#f#g", "", t' +
    'rue], [["http", "EXAMPLE.'#195#132'", "/a b", "x='#195#169'", "f#g' +
    '"], "http://EXAMPLE.'#195#132'/a b?x='#195#169'#f#g", [null, null,' +
    ' "example.'#195#164'", null]]]',
    '["split", ["h_t://example.com///#f'#194#160'", "", false], [["", "' +
    '", "h_t://example.com///#f'#194#160'", "", ""], "h_t://example.com' +
    '///#f'#194#160'", [null, null, null, null]]]',
    '["split", ["itms-services:/a/b?x='#195#169'#f\u001f", "http", true' +
    '], [["itms-services", "", "/a/b", "x='#195#169'", "f\u001f"], "itm' +
    's-services:///a/b?x='#195#169'#f\u001f", [null, null, null, null]]' +
    ']',
    '["split", ["https://h:65536g;x=1/../y?#;", "x", true], [["https", ' +
    '"h:65536g;x=1", "/../y", "", ";"], "https://h:65536g;x=1/../y#;", ' +
    '[null, null, "h", {"error": "Port could not be cast to integer val' +
    'ue as ''65536g;x=1''"}]]]',
    '["split", ["sip://a@b@c:1g;x=1/../y?a=1#a?b", "http", true], [["si' +
    'p", "a@b@c:1g;x=1", "/../y", "a=1", "a?b"], "sip://a@b@c:1g;x=1/..' +
    '/y?a=1#a?b", ["a@b", null, "c", {"error": "Port could not be cast ' +
    'to integer value as ''1g;x=1''"}]]]',
    '["split", ["a.b-c+d:...?/../\n", "", true], [["a.b-c+d", "", "..."' +
    ', "/../", ""], "a.b-c+d:...?/../", [null, null, null, null]]]',
    '["split", ["http::#f\t", "", true], [["http", "", ":", "", "f"], "' +
    'http::#f", [null, null, null, null]]]',
    '["split", ["\u0000tel:g;x=1/../y??\n", "http", true], [["tel", "",' +
    ' "g;x=1/../y", "?", ""], "tel:g;x=1/../y??", [null, null, null, nu' +
    'll]]]',
    '["split", ["tel://h\\x:?#a?b'#194#160'", "x", true], [["tel", "h\\' +
    'x:", "", "", "a?b'#194#160'"], "tel://h\\x:#a?b'#194#160'", [null,' +
    ' null, "h\\x", null]]]',
    '["split", [".?a##a?#b", "http", true], [["http", "", ".", "a", "#a' +
    '?#b"], "http:.?a##a?#b", [null, null, null, null]]]',
    '["split", ["\titms-services:..?#", "x", false], [["itms-services",' +
    ' "", "..", "#", ""], "itms-services:..?#", [null, null, null, null' +
    ']]]',
    '["split", ["\u001f1a::?a=1&b=2;c'#194#160'", "x", true], [["x", ""' +
    ', "1a::", "a=1&b=2;c'#194#160'", ""], "x:1a::?a=1&b=2;c'#194#160'"' +
    ', [null, null, null, null]]]',
    '["split", ["tel:/a;p;q#f\u001f", "", true], [["tel", "", "/a;p;q",' +
    ' "", "f\u001f"], "tel:/a;p;q#f\u001f", [null, null, null, null]]]',
    '["split", ["\nitms-services:/a;p;q?a#\n", " Ftp\n", true], [["itms' +
    '-services", "", "/a;p;q", "a", ""], "itms-services:///a;p;q?a", [n' +
    'ull, null, null, null]]]',
    '["split", ["\u001fitms-services://'#226#169#180'/a/b?#", "x", true' +
    '], {"error": "netloc '''#226#169#180''' contains invalid character' +
    's under NFKC normalization"}]',
    '["split", ["1a:/a;p;q??#;\u001f", "http", true], [["http", "", "1a' +
    ':/a;p;q", "?", ";\u001f"], "http:1a:/a;p;q??#;\u001f", [null, null' +
    ', null, null]]]',
    '["split", ["\u001fh_t://'#239#188#143'.com/a/../b?x='#195#169'#;'#194 +
    #160'", "", true], [["", "", "h_t://'#239#188#143'.com/a/../b", "x=' +
    #195#169'", ";'#194#160'"], "h_t://'#239#188#143'.com/a/../b?x='#195 +
    #169'#;'#194#160'", [null, null, null, null]]]',
    '["split", ["\u0000h_t://h:0x1;x?a=1&;b=2;c#\u001f", " Ftp\n", true' +
    '], [["Ftp", "", "h_t://h:0x1;x", "a=1&;b=2;c", "\u001f"], "Ftp:h_t' +
    '://h:0x1;x?a=1&;b=2;c#\u001f", [null, null, null, null]]]',
    '["split", ["mailto://b'#195#188'cher.de/..??#;'#194#160'", "", fal' +
    'se], [["mailto", "b'#195#188'cher.de", "/..", "?#;'#194#160'", ""]' +
    ', "mailto://b'#195#188'cher.de/..??#;'#194#160'", [null, null, "b'#195 +
    #188'cher.de", null]]]',
    '["split", ["\u001f1a:/a;p/b?a##a?b ", "http", true], [["http", "",' +
    ' "1a:/a;p/b", "a", "#a?b "], "http:1a:/a;p/b?a##a?b ", [null, null' +
    ', null, null]]]',
    '["split", ["http:/%7Ea#;", "http", true], [["http", "", "/%7Ea", "' +
    '", ";"], "http:///%7Ea#;", [null, null, null, null]]]',
    '["split", ["\u001fsip::??#\n", " Ftp\n", false], [["sip", "", ":",' +
    ' "?#", ""], "sip::??#", [null, null, null, null]]]',
    '["split", ["'#194#160'x://[fe80::1%Eth0]:1a/b#f", "", true], [["",' +
    ' "", "'#194#160'x://[fe80::1%Eth0]:1a/b", "", "f"], "'#194#160'x:/' +
    '/[fe80::1%Eth0]:1a/b#f", [null, null, null, null]]]',
    '["split", ["http://::1]./g??", "http", true], {"error": "Invalid I' +
    'Pv6 URL"}]',
    '["split", ["h_t://'#226#129#136'/a/../b??#a?b\t", " Ftp\n", true],' +
    ' [["Ftp", "", "h_t://'#226#129#136'/a/../b", "?", "a?b"], "Ftp:h_t' +
    '://'#226#129#136'/a/../b??#a?b", [null, null, null, null]]]',
    '["split", ["itms-services:/'#195#169'?a=1#;", "", true], [["itms-s' +
    'ervices", "", "/'#195#169'", "a=1", ";"], "itms-services:///'#195#169 +
    '?a=1#;", [null, null, null, null]]]',
    '["split", ["\n//[::1].?a=1&b=2;c", "", true], {"error": "Invalid I' +
    'Pv6 URL"}]',
    '["split", ["\u001ffile:///?a##\u001f", "", true], [["file", "", "/' +
    '", "a", "#\u001f"], "file:///?a##\u001f", [null, null, null, null]' +
    ']]',
    '["split", ["\u0000x:/a;p;q?#'#194#160'", "", true], [["x", "", "/a' +
    ';p;q", "", "'#194#160'"], "x:/a;p;q#'#194#160'", [null, null, null' +
    ', null]]]',
    '["split", [" h_t://h'#239#188#160'i..?a=1&b=2;c#f#g\n", " Ftp\n", ' +
    'false], [["Ftp", "", "h_t://h'#239#188#160'i..", "a=1&b=2;c#f#g", ' +
    '""], "Ftp:h_t://h'#239#188#160'i..?a=1&b=2;c#f#g", [null, null, nu' +
    'll, null]]]',
    '["split", ["tel:/a//b?/../#\n", "", true], [["tel", "", "/a//b", "' +
    '/../", ""], "tel:/a//b?/../", [null, null, null, null]]]',
    '["split", ["\tHTTP://h:99999999999999999999///?a=1&b=2;c#;", "", t' +
    'rue], [["http", "h:99999999999999999999", "///", "a=1&b=2;c", ";"]' +
    ', "http://h:99999999999999999999///?a=1&b=2;c#;", [null, null, "h"' +
    ', {"error": "Port out of range 0-65535"}]]]',
    '["split", [" h_t:/a/../b?a=1#a?b\n", "", true], [["", "", "h_t:/a/' +
    '../b", "a=1", "a?b"], "h_t:/a/../b?a=1#a?b", [null, null, null, nu' +
    'll]]]',
    '["split", ["'#194#160'svn+ssh:///?a#\u001f", "http", false], [["ht' +
    'tp", "", "'#194#160'svn+ssh:///", "a#\u001f", ""], "http:'#194#160 +
    'svn+ssh:///?a#\u001f", [null, null, null, null]]]',
    '["split", ["\u0000https:/a;p;q?a=1#f\n", " Ftp\n", false], [["http' +
    's", "", "/a;p;q", "a=1#f", ""], "https:///a;p;q?a=1#f", [null, nul' +
    'l, null, null]]]',
    '["split", ["\u0000h_t://b'#195#188'cher.de/a b#; ", " Ftp\n", fals' +
    'e], [["Ftp", "", "h_t://b'#195#188'cher.de/a b#; ", "", ""], "Ftp:' +
    'h_t://b'#195#188'cher.de/a b#; ", [null, null, null, null]]]',
    '["split", ["\u0000tel://a[::1]/..?a=1&b=2;c#\t", " Ftp\n", false],' +
    ' {"error": "Invalid IPv6 URL"}]',
    '["split", ["https:/a/../b# ", "", true], [["https", "", "/a/../b",' +
    ' "", " "], "https:///a/../b# ", [null, null, null, null]]]',
    '["split", ["'#194#160'tel:/a/b?a##\u0000", "", false], [["", "", "' +
    #194#160'tel:/a/b", "a##\u0000", ""], "'#194#160'tel:/a/b?a##\u0000' +
    '", [null, null, null, null]]]',
    '["split", ["\nHTTP://u@h/a b\u001f", "", true], [["http", "u@h", "' +
    '/a b\u001f", "", ""], "http://u@h/a b\u001f", ["u", null, "h", nul' +
    'l]]]',
    '["split", ["\u0000sip:/?#f#g'#194#160'", "x", true], [["sip", "", ' +
    '"/", "", "f#g'#194#160'"], "sip:/#f#g'#194#160'", [null, null, nul' +
    'l, null]]]',
    '["split", ["svn+ssh::?\u001f", "", true], [["svn+ssh", "", ":", "\' +
    'u001f", ""], "svn+ssh::?\u001f", [null, null, null, null]]]',
    '["split", [" HTTP:/a//b?a##f", "http", true], [["http", "", "/a//b' +
    '", "a", "#f"], "http:///a//b?a##f", [null, null, null, null]]]',
    '["split", ["\u0000sip:../..?x='#195#169'#f\t", "http", true], [["s' +
    'ip", "", "../..", "x='#195#169'", "f"], "sip:../..?x='#195#169'#f"' +
    ', [null, null, null, null]]]',
    '["split", ["'#194#160'h_t://[::1%]/a/b?a=1\u001f", "", true], [[""' +
    ', "", "'#194#160'h_t://[::1%]/a/b", "a=1\u001f", ""], "'#194#160'h' +
    '_t://[::1%]/a/b?a=1\u001f", [null, null, null, null]]]',
    '["split", ["g;:h?", "http", true], [["http", "", "g;:h", "", ""], ' +
    '"http:g;:h", [null, null, null, null]]]',
    '["split", ["https://[v1.Fe];x?#f#g", "http", true], {"error": "Inv' +
    'alid IPv6 URL"}]',
    '["split", ["HTTP:/..?a=1&b=2;c#;\t", " Ftp\n", false], [["http", "' +
    '", "/..", "a=1&b=2;c#;", ""], "http:///..?a=1&b=2;c#;", [null, nul' +
    'l, null, null]]]',
    '["split", ["\u0000HTTP:/a/./b/?#;\u0000", "x", true], [["http", ""' +
    ', "/a/./b/", "", ";\u0000"], "http:///a/./b/#;\u0000", [null, null' +
    ', null, null]]]',
    '["split", ["\nsip://#h: 80/a/b?a=1&b=2;c#", "", true], [["sip", ""' +
    ', "", "", "h: 80/a/b?a=1&b=2;c#"], "sip:#h: 80/a/b?a=1&b=2;c#", [n' +
    'ull, null, null, null]]]',
    '["split", ["\ntel://a@b@c:1/a/../b?a#", "", true], [["tel", "a@b@c' +
    ':1", "/a/../b", "a", ""], "tel://a@b@c:1/a/../b?a", ["a@b", null, ' +
    '"c", 1]]]',
    '["split", ["\u0000itms-services://'#226#129#136':?a=1#;\u001f", " ' +
    'Ftp\n", true], {"error": "netloc '''#226#129#136':'' contains inva' +
    'lid characters under NFKC normalization"}]',
    '["split", ["sip:/a/../b?#f\t", "x", true], [["sip", "", "/a/../b",' +
    ' "", "f"], "sip:/a/../b#f", [null, null, null, null]]]',
    '["split", ["svn+ssh:/a;p?a=1#f#g\n", "x", true], [["svn+ssh", "", ' +
    '"/a;p", "a=1", "f#g"], "svn+ssh:///a;p?a=1#f#g", [null, null, null' +
    ', null]]]',
    '["split", ["mailto://[v.a%]./g?", "", true], {"error": "Invalid IP' +
    'v6 URL"}]',
    '["split", ["'#194#160'x:??#f#g", "x", true], [["x", "", "'#194#160 +
    'x:", "?", "f#g"], "x:'#194#160'x:??#f#g", [null, null, null, null]' +
    ']]',
    '["split", ["\tx:/?x='#195#169'#\t", "", true], [["x", "", "/", "x=' +
    #195#169'", ""], "x:/?x='#195#169'", [null, null, null, null]]]',
    '["split", ["\t\ra.b-c+d:/a b#f\u001f", " Ftp\n", true], [["a.b-c+d' +
    '", "", "/a b", "", "f\u001f"], "a.b-c+d:/a b#f\u001f", [null, null' +
    ', null, null]]]',
    '["split", ["h_t:/a//b?/../#f\u0000", "", false], [["", "", "h_t:/a' +
    '//b", "/../#f\u0000", ""], "h_t:/a//b?/../#f\u0000", [null, null, ' +
    'null, null]]]',
    '["split", ["'#194#160'h_t:??#a?b ", "", true], [["", "", "'#194#160 +
    'h_t:", "?", "a?b "], "'#194#160'h_t:??#a?b ", [null, null, null, n' +
    'ull]]]',
    '["split", ["\u001ffile:/a/b?x='#195#169'#\t", " Ftp\n", true], [["' +
    'file", "", "/a/b", "x='#195#169'", ""], "file:///a/b?x='#195#169'"' +
    ', [null, null, null, null]]]',
    '["split", ["'#194#160'h_t:/..?#f\n", " Ftp\n", true], [["Ftp", "",' +
    ' "'#194#160'h_t:/..", "", "f"], "Ftp:'#194#160'h_t:/..#f", [null, ' +
    'null, null, null]]]',
    '["split", ["\nsip://h\\x/a;p;q?/../ ", "x", true], [["sip", "h\\x"' +
    ', "/a;p;q", "/../ ", ""], "sip://h\\x/a;p;q?/../ ", [null, null, "' +
    'h\\x", null]]]',
    '["split", ["tel://[::ffff:1.2.3.4];x?/../#a?b", "", false], {"erro' +
    'r": "Invalid IPv6 URL"}]',
    '["split", ["\u0000si#p:/'#195#169'\t", "", true], [["", "", "si", ' +
    '"", "p:/'#195#169'"], "si#p:/'#195#169'", [null, null, null, null]' +
    ']]',
    '["split", ["\nHTTP://;x#a?b\t", " Ftp\n", true], [["http", ";x", "' +
    '", "", "a?b"], "http://;x#a?b", [null, null, ";x", null]]]',
    '["split", ["x://h:99999999999999999999/a;p?a=1#f#g", " Ftp\n", fal' +
    'se], [["x", "h:99999999999999999999", "/a;p", "a=1#f#g", ""], "x:/' +
    '/h:99999999999999999999/a;p?a=1#f#g", [null, null, "h", {"error": ' +
    '"Port out of range 0-65535"}]]]',
    '["split", ["HTTP://EXAMPLE.'#195#132'?/../#;'#194#160'", "x", true' +
    '], [["http", "EXAMPLE.'#195#132'", "", "/../", ";'#194#160'"], "ht' +
    'tp://EXAMPLE.'#195#132'?/../#;'#194#160'", [null, null, "example.'#195 +
    #164'", null]]]',
    '["split", ["'#194#160'1a://h:'#217#161'?/../#'#194#160'", "", fals' +
    'e], [["", "", "'#194#160'1a://h:'#217#161'", "/../#'#194#160'", ""' +
    '], "'#194#160'1a://h:'#217#161'?/../#'#194#160'", [null, null, nul' +
    'l, null]]]',
    '["split", ["//@[::1/a/b?a=1&b=2;c", "http", true], {"error": "Inva' +
    'lid IPv6 URL"}]',
    '["split", [" ftp:/a;p;q?a=1#f#g\n", "", true], [["ftp", "", "/a;p;' +
    'q", "a=1", "f#g"], "ftp:///a;p;q?a=1#f#g", [null, null, null, null' +
    ']]]',
    '["split", ["svn+ssh::#f\u0000", " Ftp\n", true], [["svn+ssh", "", ' +
    '":", "", "f\u0000"], "svn+ssh::#f\u0000", [null, null, null, null]' +
    ']]',
    '["split", ["http://[::1...?a=1&b=2;c", "", true], {"error": "Inval' +
    'id IPv6 URL"}]',
    '["split", ["\u001ftel://'#239#188#143'.com/%7Ea?a##a?b\t", "", tru' +
    'e], {"error": "netloc '''#239#188#143'.com'' contains invalid char' +
    'acters under NFKC normalization"}]',
    '["split", ["a.b-c+d:...?a=1&b=2;c#f\n", "x", true], [["a.b-c+d", "' +
    '", "...", "a=1&b=2;c", "f"], "a.b-c+d:...?a=1&b=2;c#f", [null, nul' +
    'l, null, null]]]',
    '["split", ["\th_t:/a/./b/?/../#f\n", "", true], [["", "", "h_t:/a/' +
    './b/", "/../", "f"], "h_t:/a/./b/?/../#f", [null, null, null, null' +
    ']]]',
    '["split", ["h_t:g:h?a=1&b=2;c#a?b'#194#160'", "", true], [["", "",' +
    ' "h_t:g:h", "a=1&b=2;c", "a?b'#194#160'"], "h_t:g:h?a=1&b=2;c#a?b'#194 +
    #160'", [null, null, null, null]]]',
    '["split", ["'#194#160'itms-services:/'#195#169'?#;", "", true], [[' +
    '"", "", "'#194#160'itms-services:/'#195#169'", "", ";"], "'#194#160 +
    'itms-services:/'#195#169'#;", [null, null, null, null]]]',
    '["split", ["\u0000svn+ssh]://[]/?a=1&b=2;c#f", "x", true], [["x", ' +
    '"", "svn+ssh]://[]/", "a=1&b=2;c", "f"], "x:svn+ssh]://[]/?a=1&b=2' +
    ';c#f", [null, null, null, null]]]',
    '["split", ["\n//x?x='#195#169'#;\t", " Ftp\n", true], [["Ftp", "x"' +
    ', "", "x='#195#169'", ";"], "Ftp://x?x='#195#169'#;", [null, null,' +
    ' "x", null]]]',
    '["split", ["'#194#160'//[::1%]/a/b?x=?'#195#169'#a?b\t", "", false' +
    '], [["", "", "'#194#160'//[::1%]/a/b", "x=?'#195#169'#a?b", ""], "' +
    #194#160'//[::1%]/a/b?x=?'#195#169'#a?b", [null, null, null, null]]' +
    ']',
    '["split", ["svn +ssh://u@h:#f#g\u0000", "http", true], [["http", "' +
    '", "svn +ssh://u@h:", "", "f#g\u0000"], "http:svn +ssh://u@h:#f#g\' +
    'u0000", [null, null, null, null]]]',
    '["split", ["\n/[a;p;q??#;", "", true], [["", "", "/[a;p;q", "?", "' +
    ';"], "/[a;p;q??#;", [null, null, null, null]]]',
    '["split", ["'#194#160'svn+ssh:.?x='#195#169' ", "", false], [["", ' +
    '"", "'#194#160'svn+ssh:.", "x='#195#169' ", ""], "'#194#160'svn+ss' +
    'h:.?x='#195#169' ", [null, null, null, null]]]',
    '["split", ["'#194#160'a.b-c+d://'#239#188#143'.com.[?a##\u001f", "' +
    ' Ftp\n", true], [["Ftp", "", "'#194#160'a.b-c+d://'#239#188#143'.c' +
    'om.[", "a", "#\u001f"], "Ftp:'#194#160'a.b-c+d://'#239#188#143'.co' +
    'm.[?a##\u001f", [null, null, null, null]]]',
    '["split", ["itms-services:g:h?x='#195#169'#;\u001f", "", true], [[' +
    '"itms-services", "", "g:h", "x='#195#169'", ";\u001f"], "itms-serv' +
    'ices:g:h?x='#195#169'#;\u001f", [null, null, null, null]]]',
    '["split", ["tel://[::;1...?x='#195#169'\t", "x", true], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["split", ["itms-services:/a/./b/?x='#195#169'#a?b", "x", true], [' +
    '["itms-services", "", "/a/./b/", "x='#195#169'", "a?b"], "itms-ser' +
    'vices:///a/./b/?x='#195#169'#a?b", [null, null, null, null]]]',
    '["split", ["\u0000h_t://[vz.a]///??#a?b", " Ftp\n", true], [["Ftp"' +
    ', "", "h_t://[vz.a]///", "?", "a?b"], "Ftp:h_t://[vz.a]///??#a?b",' +
    ' [null, null, null, null]]]',
    '["split", ["\titms-services:g;x=1/../y?a=1&b=2;c#;'#194#160'", " F' +
    'tp\n", true], [["itms-services", "", "g;x=1/../y", "a=1&b=2;c", ";' +
    #194#160'"], "itms-services:g;x=1/../y?a=1&b=2;c#;'#194#160'", [nul' +
    'l, null, null, null]]]',
    '["split", ["\tx://[::1%].?x='#195#169'#f#g ", "", true], {"error":' +
    ' "Invalid IPv6 URL"}]',
    '["split", ["\u001ffile://h:65535;x?/../#a;?b", "http", false], [["' +
    'file", "h:65535;x", "", "/../#a;?b", ""], "file://h:65535;x?/../#a' +
    ';?b", [null, null, "h", {"error": "Port could not be cast to integ' +
    'er value as ''65535;x''"}]]]',
    '["split", [" ../..?x='#195#169'#", "x", false], [["x", "", "../.."' +
    ', "x='#195#169'#", ""], "x:../..?x='#195#169'#", [null, null, null' +
    ', null]]]',
    '["split", ["'#194#160'HTTP:/%7Ea?#f\u001f", "", true], [["", "", "' +
    #194#160'HTTP:/%7Ea", "", "f\u001f"], "'#194#160'HTTP:/%7Ea#f\u001f' +
    '", [null, null, null, null]]]',
    '["split", ["\ttel:/%7Ea?#\t", "http", false], [["tel", "", "/%7Ea"' +
    ', "#", ""], "tel:/%7Ea?#", [null, null, null, null]]]',
    '["split", ["\ta /b?/../#\n", "", true], [["", "", "a /b", "/../", ' +
    '""], "a /b?/../", [null, null, null, null]]]',
    '["split", [" sip://[v1.Fe]/a b?a##f\u0000", "http", false], [["sip' +
    '", "[v1.Fe]", "/a b", "a##f\u0000", ""], "sip://[v1.Fe]/a b?a##f\u' +
    '0000", [null, null, "v1.fe", null]]]',
    '["split", [" svn+ssh:: ", "x", true], [["svn+ssh", "", ": ", "", "' +
    '"], "svn+ssh:: ", [null, null, null, null]]]',
    '["split", ["\u001fsip:/a;p#;", "", true], [["sip", "", "/a;p", "",' +
    ' ";"], "sip:/a;p#;", [null, null, null, null]]]',
    '["split", ["tel://[1.2.3.4]/a;p/b?a=1#;\n", "http", true], {"error' +
    '": "An IPv4 address cannot be in brackets"}]',
    '["split", ["HTTP:?x='#195#169'#f\t", " Ftp\n", true], [["http", ""' +
    ', "", "x='#195#169'", "f"], "http://?x='#195#169'#f", [null, null,' +
    ' null, null]]]',
    '["split", ["\nmailto://h:'#217#161'/%7Ea?a=1 #f#g\u001f", "http", ' +
    'true], [["mailto", "h:'#217#161'", "/%7Ea", "a=1 ", "f#g\u001f"], ' +
    '"mailto://h:'#217#161'/%7Ea?a=1 #f#g\u001f", [null, null, "h", {"e' +
    'rror": "Port could not be cast to integer value as '''#217#161'''"' +
    '}]]]',
    '["split", ["\u0000ftp://[g::]./g?a=1&b=2;c#;", "http", true], {"er' +
    'ror": "Invalid IPv6 URL"}]',
    '["split", ["itms-servi%ces://h:''/'#195#169'?#", "", true], [["", ' +
    '"", "itms-servi%ces://h:''/'#195#169'", "", ""], "itms-servi%ces:/' +
    '/h:''/'#195#169'", [null, null, null, null]]]',
    '["split", ["\thttps:g:h?#\t", "x", true], [["https", "", "g:h", ""' +
    ', ""], "https:g:h", [null, null, null, null]]]',
    '["split", ["h_t:a/b?/../#a?b", "x", false], [["x", "", "h_t:a/b", ' +
    '"/../#a?b", ""], "x:h_t:a/b?/../#a?b", [null, null, null, null]]]',
    '["split", ["file://'#226#132#128'x/a/b?#f#g\n", "http", false], {"' +
    'error": "netloc '''#226#132#128'x'' contains invalid characters un' +
    'der NFKC normalization"}]',
    '["split", ["\tfile:/a;p?#a?b\n", " Ftp\n", true], [["file", "", "/' +
    'a;p", "", "a?b"], "file:///a;p#a?b", [null, null, null, null]]]',
    '["split", ["\u001fmailto://[::1];x?a=1&b=2;c#\t", "", true], {"err' +
    'or": "Invalid IPv6 URL"}]',
    '["split", ["file://h:0x1a/b?a##", " Ftp\n", true], [["file", "h:0x' +
    '1a", "/b", "a", "#"], "file://h:0x1a/b?a##", [null, null, "h", {"e' +
    'rror": "Port could not be cast to integer value as ''0x1a''"}]]]',
    '["split", ["\u001fh_t://[::1]../..?x='#195#169'#;\u001f", " Ftp\n"' +
    ', false], [["Ftp", "", "h_t://[::1]../..", "x='#195#169'#;\u001f",' +
    ' ""], "Ftp:h_t://[::1]../..?x='#195#169'#;\u001f", [null, null, nu' +
    'll, null]]]',
    '["split", ["\u001fa.b-c+d://a@b@c:1//x?a##a?b\t", " Ftp\n", true],' +
    ' [["a.b-c+d", "a@b@c:1", "//x", "a", "#a?b"], "a.b-c+d://a@b@c:1//' +
    'x?a##a?b", ["a@b", null, "c", 1]]]',
    '["split", ["'#194#160'http://h:65535/a;p/b?a=1#f#g\u001f", "x", tr' +
    'ue], [["x", "", "'#194#160'http://h:65535/a;p/b", "a=1", "f#g\u001' +
    'f"], "x:'#194#160'http://h:65535/a;p/b?a=1#f#g\u001f", [null, null' +
    ', null, null]]]',
    '["split", ["\u0000sip\r://[v.a]g:h#f#g\u0000", "http", true], {"er' +
    'ror": "Invalid IPv6 URL"}]',
    '["split", ["ftp://'#239#188#143'.com/a//b??;#a?b\t", "x", false], ' +
    '{"error": "netloc '''#239#188#143'.com'' contains invalid characte' +
    'rs under NFKC normalization"}]',
    '["split", ["\u001fsvn+ssh:./g#a[?b", "http", true], [["svn+ssh", "' +
    '", "./g", "", "a[?b"], "svn+ssh:./g#a[?b", [null, null, null, null' +
    ']]]',
    '["split", ["ftp:./g?#a?b'#194#160'", "http", true], [["ftp", "", "' +
    './g", "", "a?b'#194#160'"], "ftp:./g#a?b'#194#160'", [null, null, ' +
    'null, null]]]',
    '["split", ["/[a//b#f\t", "", true], [["", "", "/[a//b", "", "f"], ' +
    '"/[a//b#f", [null, null, null, null]]]',
    '["split", ["//[fe80::1%Eth0]:1..?a##f#g\u0000", "http", true], [["' +
    'http", "[fe80::1%Eth0]:1..", "", "a", "#f#g\u0000"], "http://[fe80' +
    '::1%Eth0]:1..?a##f#g\u0000", [null, null, "fe80::1%Eth0", {"error"' +
    ': "Port could not be cast to integer value as ''1..''"}]]]',
    '["split", ["x://'#226#132#128'x/a/../b?/../#f#g", " Ftp\n", true],' +
    ' {"error": "netloc '''#226#132#128'x'' contains invalid characters' +
    ' under NFKC normalization"}]',
    '["split", ["'#194#160'sip://'#226#169#180'/a//b?a=1#; ", "", true]' +
    ', [["", "", "'#194#160'sip://'#226#169#180'/a//b", "a=1", "; "], "' +
    #194#160'sip://'#226#169#180'/a//b?a=1#; ", [null, null, null, null' +
    ']]]',
    '["split", ["'#194#160'HTTP:/:/'#226#132#128'xa/b??#", "", true], [' +
    '["", "", "'#194#160'HTTP:/:/'#226#132#128'xa/b", "?", ""], "'#194#160 +
    'HTTP:/:/'#226#132#128'xa/b??", [null, null, null, null]]]',
    '["split", ["\u001fftp://'#226#169#180'...?a=1#a?b\t", "http", true' +
    '], {"error": "netloc '''#226#169#180'...'' contains invalid charac' +
    'ters under NFKC normalization"}]',
    '["split", ["\u001fmailto://h\\x;x?/../#'#194#160'", "x", true], [[' +
    '"mailto", "h\\x;x", "", "/../", "'#194#160'"], "mailto://h\\x;x?/.' +
    './#'#194#160'", [null, null, "h\\x;x", null]]]',
    '["split", ["\u0000x://@h:..?a##;\u001f", "", true], [["x", "@h:.."' +
    ', "", "a", "#;\u001f"], "x://@h:..?a##;\u001f", ["", null, "h", {"' +
    'error": "Port could not be cast to integer value as ''..''"}]]]',
    '["split", ["ftp://[v1.Fe]a/b#", "", true], {"error": "Invalid IPv6' +
    ' URL"}]',
    '["split", ["HTTP:?a##a?b", "http", true], [["http", "", "", "a", "' +
    '#a?b"], "http://?a##a?b", [null, null, null, null]]]',
    '["split", ["'#194#160'x:/a;p/b", "x", true], [["x", "", "'#194#160 +
    'x:/a;p/b", "", ""], "x:'#194#160'x:/a;p/b", [null, null, null, nul' +
    'l]]]',
    '["split", ["\tsvn+ssh:;x?x='#195#169'#f#g\n", "http", false], [["s' +
    'vn+ssh", "", ";x", "x='#195#169'#f#g", ""], "svn+ssh:;x?x='#195#169 +
    '#f#g", [null, null, null, null]]]',
    '["split", ["\u001fmailto:...??#f#g\t", "http", true], [["mailto", ' +
    '"", "...", "?", "f#g"], "mailto:...??#f#g", [null, null, null, nul' +
    'l]]]',
    '["split", ["\tHTTP:/?#;", " Ftp\n", true], [["http", "", "/", "", ' +
    '";"], "http:///#;", [null, null, null, null]]]',
    '["split", ["tel://h:'#217#161'g;x=1/../y?a=1#", "", true], [["tel"' +
    ', "h:'#217#161'g;x=1", "/../y", "a=1", ""], "tel://h:'#217#161'g;x' +
    '=1/../y?a=1", [null, null, "h", {"error": "Port could not be cast ' +
    'to integer value as '''#217#161'g;x=1''"}]]]',
    '["split", ["\na.b-c+d://User:pa:ss@Host.org:80./g??# ", " Ftp\n", ' +
    'true], [["a.b-c+d", "User:pa:ss@Host.org:80.", "/g", "?", " "], "a' +
    '.b-c+d://User:pa:ss@Host.org:80./g??# ", ["User", "pa:ss", "host.o' +
    'rg", {"error": "Port could not be cast to integer value as ''80.''' +
    '"}]]]',
    '["split", ["HTTP:/a/./b/?a##f#g ", "", true], [["http", "", "/a/./' +
    'b/", "a", "#f#g "], "http:///a/./b/?a##f#g ", [null, null, null, n' +
    'ull]]]',
    '["split", ["http:///?a=1&b=2;c#f#g", "", true], [["http", "", "/",' +
    ' "a=1&b=2;c", "f#g"], "http:///?a=1&b=2;c#f#g", [null, null, null,' +
    ' null]]]',
    '["split", [" 1a:/a;p;q?#f\t", "x", false], [["x", "", "1a:/a;p;q",' +
    ' "#f", ""], "x:1a:/a;p;q?#f", [null, null, null, null]]]',
    '["split", ["\nfile://::1]/..?a##f#g\u001f", "", false], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["split", ["'#194#160'svn+ssh:/#;\u001f", "", true], [["", "", "'#194 +
    #160'svn+ssh:/", "", ";\u001f"], "'#194#160'svn+ssh:/#;\u001f", [nu' +
    'll, null, null, null]]]',
    '["split", ["'#194#160'HTTP:/a;p/b?x='#195#169'#f\t", " Ftp\n", tru' +
    'e], [["Ftp", "", "'#194#160'HTTP:/a;p/b", "x='#195#169'", "f"], "F' +
    'tp:'#194#160'HTTP:/a;p/b?x='#195#169'#f", [null, null, null, null]' +
    ']]',
    '["split", ["\u001fhttps://::1]/??#f#g\t", "", true], {"error": "In' +
    'valid IPv6 URL"}]',
    '["split", ["\thttp:/a/../b?/../#f#g\u0000", "http", true], [["http' +
    '", "", "/a/../b", "/../", "f#g\u0000"], "http:///a/../b?/../#f#g\u' +
    '0000", [null, null, null, null]]]',
    '["split", ["\u0000h_t://[v.a]/a/b?a=1&b=2;c'#194#160'", "", true],' +
    ' [["", "", "h_t://[v.a]/a/b", "a=1&b=2;c'#194#160'", ""], "h_t://[' +
    'v.a]/a/b?a=1&b=2;c'#194#160'", [null, null, null, null]]]',
    '["split", ["\tHTTP:a/b?#;\n", "", true], [["http", "", "a/b", "", ' +
    '";"], "http:a/b#;", [null, null, null, null]]]',
    '["split", ["\nftp:///?a##;", "", true], [["ftp", "", "/", "a", "#;' +
    '"], "ftp:///?a##;", [null, null, null, null]]]',
    '["split", ["\tsvn+ssh:...?a=1#f\t", "", true], [["svn+ssh", "", ".' +
    '..", "a=1", "f"], "svn+ssh:...?a=1#f", [null, null, null, null]]]',
    '["split", ["\u001f1a:./g?a##f#g\t", "http", true], [["http", "", "' +
    '1a:./g", "a", "#f#g"], "http:1a:./g?a##f#g", [null, null, null, nu' +
    'll]]]',
    '["split", ["itms-services://h'#239#188#160'i/a b?/../#f#g", " Ftp\' +
    'n", true], {"error": "netloc ''h'#239#188#160'i'' contains invalid' +
    ' characters under NFKC normalization"}]',
    '["split", ["\tmailto://User:pa:ss@Host.org:80?a##a?b ", "x", true]' +
    ', [["mailto", "User:pa:ss@Host.org:80", "", "a", "#a?b "], "mailto' +
    '://User:pa:ss@Host.org:80?a##a?b ", ["User", "pa:ss", "host.org", ' +
    '80]]]',
    '["split", ["'#194#160'tel:.?a=1&b=2;c ", "http", true], [["http", ' +
    '"", "'#194#160'tel:.", "a=1&b=2;c ", ""], "http:'#194#160'tel:.?a=' +
    '1&b=2;c ", [null, null, null, null]]]',
    '["split", ["file://h: 80?a=1#f#g ", "", true], [["file", "h: 80", ' +
    '"", "a=1", "f#g "], "file://h: 80?a=1#f#g ", [null, null, "h", {"e' +
    'rror": "Port could not be cast to integer value as '' 80''"}]]]',
    '["split", ["file://[g::]./g?a##;", " Ftp\n", true], {"error": "Inv' +
    'alid IPv6 URL"}]',
    '["split", ["mailto:../..?a=1&b=2;c", "", true], [["mailto", "", ".' +
    './..", "a=1&b=2;c", ""], "mailto:../..?a=1&b=2;c", [null, null, nu' +
    'll, null]]]',
    '["split", ["\nHTTP:/a/./b/??#;", "x", false], [["http", "", "/a/./' +
    'b/", "?#;", ""], "http:///a/./b/??#;", [null, null, null, null]]]',
    '["split", ["\u0000svn+ssh:.?a=1#f'#194#160'", "", false], [["svn+s' +
    'sh", "", ".", "a=1#f'#194#160'", ""], "svn+ssh:.?a=1#f'#194#160'",' +
    ' [null, null, null, null]]]',
    '["split", ["sip://[v1.Fe]/a/../b?a##a?b", "", false], [["sip", "[v' +
    '1.Fe]", "/a/../b", "a##a?b", ""], "sip://[v1.Fe]/a/../b?a##a?b", [' +
    'null, null, "v1.fe", null]]]',
    '["split", ["file://h'#239#188#160'i//x?#", "http", true], {"error"' +
    ': "netloc ''h'#239#188#160'i'' contains invalid characters under N' +
    'FKC normalization"}]',
    '["split", ["\tfile:/'#195#169'#f", "", true], [["file", "", "/'#195 +
    #169'", "", "f"], "file:///'#195#169'#f", [null, null, null, null]]' +
    ']',
    '["split", ["\u001f//h: 80a/b?a=1#;", " Ftp\n", true], [["Ftp", "h:' +
    ' 80a", "/b", "a=1", ";"], "Ftp://h: 80a/b?a=1#;", [null, null, "h"' +
    ', {"error": "Port could not be cast to integer value as '' 80a''"}' +
    ']]]',
    '["split", ["\nfile:/a/../b?a#\u0000", "http", true], [["file", "",' +
    ' "/a/../b", "a", "\u0000"], "file:///a/../b?a#\u0000", [null, null' +
    ', null, null]]]',
    '["split", ["\ta.b-c+d://@h:./g?a##f ", " Ftp\n", false], [["a.b-c+' +
    'd", "@h:.", "/g", "a##f ", ""], "a.b-c+d://@h:./g?a##f ", ["", nul' +
    'l, "h", {"error": "Port could not be cast to integer value as ''.''' +
    '"}]]]',
    '["split", ["http://a[::1]/a b??#a?b\u0000", "x", true], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["split", ["HTTP:/a;p/b?x='#195#169'#f#g\u0000", "x", true], [["ht' +
    'tp", "", "/a;p/b", "x='#195#169'", "f#g\u0000"], "http:///a;p/b?x=' +
    #195#169'#f#g\u0000", [null, null, null, null]]]',
    '["split", [" //h:99999999999999999999/%7Ea?? ", "http", true], [["' +
    'http", "h:99999999999999999999", "/%7Ea", "? ", ""], "http://h:999' +
    '99999999999999999/%7Ea?? ", [null, null, "h", {"error": "Port out ' +
    'of range 0-65535"}]]]',
    '["split", [" a.b-c+d:a/b#f#g'#194#160'", "http", true], [["a.b-c+d' +
    '", "", "a/b", "", "f#g'#194#160'"], "a.b-c+d:a/b#f#g'#194#160'", [' +
    'null, null, null, null]]]',
    '["split", ["\ttel://h'#239#188#160'i..?a=1#\u001f", "", true], {"e' +
    'rror": "netloc ''h'#239#188#160'i..'' contains invalid characters ' +
    'under NFKC normalization"}]',
    '["split", ["'#194#160'ftp://h:99999999999999999999/a//b??#f#g\t", ' +
    '"http", true], [["http", "", "'#194#160'ftp://h:999999999999999999' +
    '99/a//b", "?", "f#g"], "http:'#194#160'ftp://h:9999999999999999999' +
    '9/a//b??#f#g", [null, null, null, null]]]',
    '["split", ["http:/a;p;q#:f#g\n", "http", false], [["http", "", "/a' +
    ';p;q#:f#g", "", ""], "http:///a;p;q#:f#g", [null, null, null, null' +
    ']]]',
    '["split", ["http://h\\x/a/./b/??#]a?b ", " Ftp\n", false], [["http' +
    '", "h\\x", "/a/./b/", "?#]a?b ", ""], "http://h\\x/a/./b/??#]a?b "' +
    ', [null, null, "h\\x", null]]]',
    '["split", ["\u001f//h'#239#188#160'ia/b??\t", " Ftp\n", true], {"e' +
    'rror": "netloc ''h'#239#188#160'ia'' contains invalid characters u' +
    'nder NFKC normalization"}]',
    '["split", ["\th_t:...?a=1&b=2;c#f#g'#194#160'", "", true], [["", "' +
    '", "h_t:...", "a=1&b=2;c", "f#g'#194#160'"], "h_t:...?a=1&b=2;c#f#' +
    'g'#194#160'", [null, null, null, null]]]',
    '["split", ["\tx:g;x=1/../y?a=1#\u0000", "", true], [["x", "", "g;x' +
    '=1/../y", "a=1", "\u0000"], "x:g;x=1/../y?a=1#\u0000", [null, null' +
    ', null, null]]]',
    '["split", ["sip://example.comg;x=1/../y?a=1&b=2;c#f\n", " Ftp\n", ' +
    'true], [["sip", "example.comg;x=1", "/../y", "a=1&b=2;c", "f"], "s' +
    'ip://example.comg;x=1/../y?a=1&b=2;c#f", [null, null, "example.com' +
    'g;x=1", null]]]',
    '["split", [" a.b-c+d:/a/../b?a=1#f#g\u0000", " Ftp\n", true], [["a' +
    '.b-c+d", "", "/a/../b", "a=1", "f#g\u0000"], "a.b-c+d:/a/../b?a=1#' +
    'f#g\u0000", [null, null, null, null]]]',
    '["split", ["x\n:/a b?#;\u0000", "http", true], [["x", "", "/a b", ' +
    '"", ";\u0000"], "x:/a b#;\u0000", [null, null, null, null]]]',
    '["split", ["h_t://EXAMPLE.'#195#132'/'#195#169'??#;", "http", true' +
    '], [["http", "", "h_t://EXAMPLE.'#195#132'/'#195#169'", "?", ";"],' +
    ' "http:h_t://EXAMPLE.'#195#132'/'#195#169'??#;", [null, null, null' +
    ', null]]]',
    '["split", ["'#194#160'ftp:/%7Ea?a##a?b'#194#160'", " Ftp\n", true]' +
    ', [["Ftp", "", "'#194#160'ftp:/%7Ea", "a", "#a?b'#194#160'"], "Ftp' +
    ':'#194#160'ftp:/%7Ea?a##a?b'#194#160'", [null, null, null, null]]]',
    '["split", ["\u00001a://h\\x..?# ", "", true], [["", "", "1a://h\\x' +
    '..", "", " "], "1a://h\\x..# ", [null, null, null, null]]]',
    '["split", ["\u0000itms-services://:p@h.?/../#f#g'#194#160'", "", t' +
    'rue], [["itms-services", ":p@h.", "", "/../", "f#g'#194#160'"], "i' +
    'tms-services://:p@h.?/../#f#g'#194#160'", ["", "p", "h.", null]]]',
    '["split", ["\u0000a/b?a=1#a?b", "", true], [["", "", "a/b", "a=1",' +
    ' "a?b"], "a/b?a=1#a?b", [null, null, null, null]]]',
    '["split", ["HTTP://[vz.a]/a/b?/../#;\u001f", "", true], {"error": ' +
    '"IPvFuture address is invalid"}]',
    '["split", [" HTTP://'#226#169#180'/a;p/b?/../#a?b", "x", true], {"' +
    'error": "netloc '''#226#169#180''' contains invalid characters und' +
    'er NFKC normalization"}]',
    '["split", ["tel:/a/./b/?x='#195#169'#;", "http", true], [["tel", "' +
    '", "/a/./b/", "x='#195#169'", ";"], "tel:/a/./b/?x='#195#169'#;", ' +
    '[null, null, null, null]]]',
    '["split", ["\u001f//h:65535./g?a=1#@f", " Ftp\n", false], [["Ftp",' +
    ' "h:65535.", "/g", "a=1#@f", ""], "Ftp://h:65535./g?a=1#@f", [null' +
    ', null, "h", {"error": "Port could not be cast to integer value as' +
    ' ''65535.''"}]]]',
    '["split", ["\nmailto://a[::1]./g?a##f#g\u0000", " Ftp\n", true], {' +
    '"error": "Invalid IPv6 URL"}]',
    '["split", ["x://[::ffff:1.2.3.4]///?a##f\u0000", "x", true], [["x"' +
    ', "[::ffff:1.2.3.4]", "///", "a", "#f\u0000"], "x://[::ffff:1.2.3.' +
    '4]///?a##f\u0000", [null, null, "::ffff:1.2.3.4", null]]]',
    '["split", ["1a://[g::]///?#\n", "x", true], [["x", "", "1a://[g::]' +
    '///", "", ""], "x:1a://[g::]///", [null, null, null, null]]]',
    '["split", ["file://u@hg:h#;\u001f", "http", false], [["file", "u@h' +
    'g:h", "#;\u001f", "", ""], "file://u@hg:h/#;\u001f", ["u", null, "' +
    'hg", {"error": "Port could not be cast to integer value as ''h''"}' +
    ']]]',
    '["split", ["file:../..?a##", "http", true], [["file", "", "../..",' +
    ' "a", "#"], "file:../..?a##", [null, null, null, null]]]',
    '["split", ["h_t:a/b?a=1&b=2;c#f\t", " Ftp\n", true], [["Ftp", "", ' +
    '"h_t:a/b", "a=1&b=2;c", "f"], "Ftp:h_t:a/b?a=1&b=2;c#f", [null, nu' +
    'll, null, null]]]',
    '["split", ["ftp://[::1a/b?a=1&b=2;c#;\t", "", true], {"error": "In' +
    'valid IPv6 URL"}]',
    '["split", ["svn+ssh://u@h..?/../#f#g\n", "http", true], [["svn+ssh' +
    '", "u@h..", "", "/../", "f#g"], "svn+ssh://u@h..?/../#f#g", ["u", ' +
    'null, "h..", null]]]',
    '["split", ["\u001ffile://a@b@c:1../..?x='#195#169'", "http", true]' +
    ', [["file", "a@b@c:1..", "/..", "x='#195#169'", ""], "file://a@b@c' +
    ':1../..?x='#195#169'", ["a@b", null, "c", {"error": "Port could no' +
    't be cast to integer value as ''1..''"}]]]',
    '["split", [" a.b-c+d://[g::]g;x=1/../y?a##;", "http", true], {"err' +
    'or": "Invalid IPv6 URL"}]',
    '["split", ["x://h:99999999999999999999.?a=1#'#194#160'", "http", t' +
    'rue], [["x", "h:99999999999999999999.", "", "a=1", "'#194#160'"], ' +
    '"x://h:99999999999999999999.?a=1#'#194#160'", [null, null, "h", {"' +
    'error": "Port could not be cast to integer value as ''999999999999' +
    '99999999.''"}]]]',
    '["split", ["\tsvn+ssh:a/b?/../#f#?g\n", " Ftp\n", false], [["svn+s' +
    'sh", "", "a/b", "/../#f#?g", ""], "svn+ssh:a/b?/../#f#?g", [null, ' +
    'null, null, null]]]',
    '["split", ["'#194#160'svn+ssh:/a;p;q?#a?b\u0000", " Ftp\n", true],' +
    ' [["Ftp", "", "'#194#160'svn+ssh:/a;p;q", "", "a?b\u0000"], "Ftp:'#194 +
    #160'svn+ssh:/a;p;q#a?b\u0000", [null, null, null, null]]]',
    '["split", ["///?x='#195#169'", "http", true], [["http", "", "/", "' +
    'x='#195#169'", ""], "http:///?x='#195#169'", [null, null, null, nu' +
    'll]]]',
    '["split", ["https:...:#f#g ", "http", true], [["https", "", "...:"' +
    ', "", "f#g "], "https:...:#f#g ", [null, null, null, null]]]',
    '["split", ["'#194#160'tel:/ /h:''?x='#195#169'#f#g ", "", true], [' +
    '["", "", "'#194#160'tel:/ /h:''", "x='#195#169'", "f#g "], "'#194#160 +
    'tel:/ /h:''?x='#195#169'#f#g ", [null, null, null, null]]]',
    '["split", ["ftp:///?#;\t", "x", true], [["ftp", "", "/", "", ";"],' +
    ' "ftp:///#;", [null, null, null, null]]]',
    '["split", ["\tsvn+ssh://[::1]...?/../#", "", true], {"error": "Inv' +
    'alid IPv6 URL"}]',
    '["split", ["\u001fftp:/'#195#169'#\t", "http", true], [["ftp", "",' +
    ' "/'#195#169'", "", ""], "ftp:///'#195#169'", [null, null, null, n' +
    'ull]]]',
    '["split", ["sip:/a//b?#a?b\n", " Ftp\n", true], [["sip", "", "/a//' +
    'b", "", "a?b"], "sip:/a//b#a?b", [null, null, null, null]]]',
    '["split", ["\tmailto://::1]g;x=1/../y?a##", "", false], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["split", ["\u001fa.b-c+d://:p@ha/b:?a##;\n", "", true], [["a.b-c+' +
    'd", ":p@ha", "/b:", "a", "#;"], "a.b-c+d://:p@ha/b:?a##;", ["", "p' +
    '", "ha", null]]]',
    '["split", ["\u001fHTTP:..?/../#f#g'#194#160'", "x", true], [["http' +
    '", "", "..", "/../", "f#g'#194#160'"], "http:..?/../#f#g'#194#160'"' +
    ', [null, null, null, null]]]',
    '["split", [" ftp:...??#; ", "http", true], [["ftp", "", "...", "?"' +
    ', "; "], "ftp:...??#; ", [null, null, null, null]]]',
    '["split", ["https://@h:/a;p/b?a=1&b=2;c ", "http", true], [["https' +
    '", "@h:", "/a;p/b", "a=1&b=2;c ", ""], "https://@h:/a;p/b?a=1&b=2;' +
    'c ", ["", null, "h", null]]]',
    '["split", ["1a://b'#195#188'cher.de///?a## ", "", false], [["", ""' +
    ', "1a://b'#195#188'cher.de///", "a## ", ""], "1a://b'#195#188'cher' +
    '.de///?a## ", [null, null, null, null]]]',
    '["split", [" ftp:./g?a=1&b=2;c#f#g\u0000", "http", true], [["ftp",' +
    ' "", "./g", "a=1&b=2;c", "f#g\u0000"], "ftp:./g?a=1&b=2;c#f#g\u000' +
    '0", [null, null, null, null]]]',
    '["split", ["\u001fh_t\t://[vz.a]./g?/../#;", "http", true], [["htt' +
    'p", "", "h_t://[vz.a]./g", "/../", ";"], "http:h_t://[vz.a]./g?/..' +
    '/#;", [null, null, null, null]]]',
    '["split", [" //h:''...?a=1&b=2;c#", "", true], [["", "h:''...", ""' +
    ', "a=1&b=2;c", ""], "//h:''...?a=1&b=2;c", [null, null, "h", {"err' +
    'or": "Port could not be cast to integer value as \"''...\""}]]]',
    '["split", [" svn+ssh:/..?#\t", "", false], [["svn+ssh", "", "/..",' +
    ' "#", ""], "svn+ssh:///..?#", [null, null, null, null]]]',
    '["split", ["1a:/a;p/b?/../", "http", true], [["http", "", "1a:/a;p' +
    '/b", "/../", ""], "http:1a:/a;p/b?/../", [null, null, null, null]]' +
    ']',
    '["split", ["\tftp:/%7Ea?#", "", true], [["ftp", "", "/%7Ea", "", "' +
    '"], "ftp:///%7Ea", [null, null, null, null]]]',
    '["split", ["'#194#160'sip:./g?/../# ", "http", true], [["http", ""' +
    ', "'#194#160'sip:./g", "/../", " "], "http:'#194#160'sip:./g?/../#' +
    ' ", [null, null, null, null]]]',
    '["split", ["\tHTTP://h:65535/%7Ea?a=1&b=2;c#", "", true], [["http"' +
    ', "h:65535", "/%7Ea", "a=1&b=2;c", ""], "http://h:65535/%7Ea?a=1&b' +
    '=2;c", [null, null, "h", 65535]]]',
    '["split", [" file:./g?a=1\t", " Ftp\n", true], [["file", "", "./g"' +
    ', "a=1", ""], "file:./g?a=1", [null, null, null, null]]]',
    '["split", ["\nfile://::1]//x?a=1&b=2;c#;", " Ftp\n", true], {"erro' +
    'r": "Invalid IPv6 URL"}]',
    '["split", ["https://'#226#169#180'/a b?a=1\u001f", "", true], {"er' +
    'ror": "netloc '''#226#169#180''' contains invalid characters under' +
    ' NFKC normalization"}]',
    '["split", ["//h:'#217#161'g;x=1/../y??#a?b", "http", true], [["htt' +
    'p", "h:'#217#161'g;x=1", "/../y", "?", "a?b"], "http://h:'#217#161 +
    'g;x=1/../y??#a?b", [null, null, "h", {"error": "Port could not be ' +
    'cast to integer value as '''#217#161'g;x=1''"}]]]',
    '["split", ["1a:/'#195#169'?a##f#g\u0000", " Ftp\n", true], [["Ftp"' +
    ', "", "1a:/'#195#169'", "a", "#f#g\u0000"], "Ftp:1a:/'#195#169'?a#' +
    '#f#g\u0000", [null, null, null, null]]]',
    '["split", ["HTTP:/#/[g::]/%7Ea?a=1#f#g\n", " Ftp\n", true], [["htt' +
    'p", "", "/", "", "/[g::]/%7Ea?a=1#f#g"], "http:///#/[g::]/%7Ea?a=1' +
    '#f#g", [null, null, null, null]]]',
    '["split", ["\thttps://u@h/%7Ea?a=1&b=2;c#f", "http", true], [["htt' +
    'ps", "u@h", "/%7Ea", "a=1&b=2;c", "f"], "https://u@h/%7Ea?a=1&b=2;' +
    'c#f", ["u", null, "h", null]]]',
    '["split", ["https:..?a##\u0000", "x", true], [["https", "", "..", ' +
    '"a", "#\u0000"], "https:..?a##\u0000", [null, null, null, null]]]',
    '["split", ["itms-servi?ces:/..?x='#195#169'#f#g", "", true], [["",' +
    ' "", "itms-servi", "ces:/..?x='#195#169'", "f#g"], "itms-servi?ces' +
    ':/..?x='#195#169'#f#g", [null, null, null, null]]]',
    '["split", ["svn+ssh://a@b@c:1/%7Ea?a=1&b=2;c", " Ftp\n", true], [[' +
    '"svn+ssh", "a@b@c:1", "/%7Ea", "a=1&b=2;c", ""], "svn+ssh://a@b@c:' +
    '1/%7Ea?a=1&b=2;c", ["a@b", null, "c", 1]]]',
    '["split", ["mailto://h:'#217#161'/a;p?a## ", "x", true], [["mailto' +
    '", "h:'#217#161'", "/a;p", "a", "# "], "mailto://h:'#217#161'/a;p?' +
    'a## ", [null, null, "h", {"error": "Port could not be cast to inte' +
    'ger value as '''#217#161'''"}]]]',
    '["split", ["/a//b?#;\n", "http", true], [["http", "", "/a//b", "",' +
    ' ";"], "http:///a//b#;", [null, null, null, null]]]',
    '["split", ["h_t:a%/b?a=1&b=2;c", "", true], [["", "", "h_t:a%/b", ' +
    '"a=1&b=2;c", ""], "h_t:a%/b?a=1&b=2;c", [null, null, null, null]]]',
    '["split", ["\u0000mailto:///?a##f#g", "", true], [["mailto", "", "' +
    '/", "a", "#f#g"], "mailto:/?a##f#g", [null, null, null, null]]]',
    '["split", [" 1a://h'#239#188#160'i/a/b?a=1&b=2;c#\u001f", "", true' +
    '], [["", "", "1a://h'#239#188#160'i/a/b", "a=1&b=2;c", "\u001f"], ' +
    '"1a://h'#239#188#160'i/a/b?a=1&b=2;c#\u001f", [null, null, null, n' +
    'ull]]]',
    '["split", ["'#194#160'x://h:-1/a;p;q??#f#g'#194#160'", "x", true],' +
    ' [["x", "", "'#194#160'x://h:-1/a;p;q", "?", "f#g'#194#160'"], "x:' +
    #194#160'x://h:-1/a;p;q??#f#g'#194#160'", [null, null, null, null]]' +
    ']',
    '["split", ["h#_t://:p@h///??", "", true], [["", "", "h", "", "_t:/' +
    '/:p@h///??"], "h#_t://:p@h///??", [null, null, null, null]]]',
    '["split", ["a.b-c+d://a@b@c:1../..?a##f'#194#160'", "x", true], [[' +
    '"a.b-c+d", "a@b@c:1..", "/..", "a", "#f'#194#160'"], "a.b-c+d://a@' +
    'b@c:1../..?a##f'#194#160'", ["a@b", null, "c", {"error": "Port cou' +
    'ld not be cast to integer value as ''1..''"}]]]',
    '["split", ["sip:/a b?x='#195#169'#f#g\u001f", "", true], [["sip", ' +
    '"", "/a b", "x='#195#169'", "f#g\u001f"], "sip:/a b?x='#195#169'#f' +
    '#g\u001f", [null, null, null, null]]]',
    '["split", ["file:/a/../b#a?b ", "", true], [["file", "", "/a/../b"' +
    ', "", "a?b "], "file:///a/../b#a?b ", [null, null, null, null]]]',
    '["split", ["\u0000http://'#226#129#136'/..?x='#195#169'\t", "", tr' +
    'ue], {"error": "netloc '''#226#129#136''' contains invalid charact' +
    'ers under NFKC normalization"}]',
    '["split", ["mailto::?a##f ", " Ftp\n", false], [["mailto", "", ":"' +
    ', "a##f ", ""], "mailto::?a##f ", [null, null, null, null]]]',
    '["split", ["//h: 80a/b??#f'#194#160'", " Ftp\n", true], [["Ftp", "' +
    'h: 80a", "/b", "?", "f'#194#160'"], "Ftp://h: 80a/b??#f'#194#160'"' +
    ', [null, null, "h", {"error": "Port could not be cast to integer v' +
    'alue as '' 80a''"}]]]',
    '["split", ["mailto://[1.2.3.4]a/b??#f", "http", true], {"error": "' +
    'Invalid IPv6 URL"}]',
    '["split", ["\nhttp://[v.a].?x='#195#169'#;'#194#160'", "http", tru' +
    'e], {"error": "Invalid IPv6 URL"}]',
    '["split", ["\u001ftel://[fe80::1%Eth0]:1/'#195#169'?x='#195#169'#f' +
    '", "", true], [["tel", "[fe80::1%Eth0]:1", "/'#195#169'", "x='#195 +
    #169'", "f"], "tel://[fe80::1%Eth0]:1/'#195#169'?x='#195#169'#f", [' +
    'null, null, "fe80::1%Eth0", 1]]]',
    '["split", ["tel:/a/./b/#", "", true], [["tel", "", "/a/./b/", "", ' +
    '""], "tel:/a/./b/", [null, null, null, null]]]',
    '["split", ["http:/a;p?a=1#f#g ", "", true], [["http", "", "/a;p", ' +
    '"a=1", "f#g "], "http:///a;p?a=1#f#g ", [null, null, null, null]]]',
    '["split", ["svn+ssh://[1.2.3.4]/a//b?", "", true], {"error": "An I' +
    'Pv4 address cannot be in brackets"}]',
    '["split", ["\u001fhttps:...??#f\u001f", "", false], [["https", "",' +
    ' "...", "?#f\u001f", ""], "https:...??#f\u001f", [null, null, null' +
    ', null]]]',
    '["split", ["a.b-c+d://[1.2.3.4];x?a##;'#194#160'", "", true], {"er' +
    'ror": "Invalid IPv6 URL"}]',
    '["split", ["\u0000svn+ssh:...?#", "x", true], [["svn+ssh", "", "..' +
    '.", "", ""], "svn+ssh:...", [null, null, null, null]]]',
    '["split", ["\nitms-servi;ces:/a;p/b#f#g\t", "", true], [["", "", "' +
    'itms-servi;ces:/a;p/b", "", "f#g"], "itms-servi;ces:/a;p/b#f#g", [' +
    'null, null, null, null]]]',
    '["split", ["itms-services:/a/./b/#", "x", true], [["itms-services"' +
    ', "", "/a/./b/", "", ""], "itms-services:///a/./b/", [null, null, ' +
    'null, null]]]',
    '["split", ["\u0000tel://@h:...??#", "", true], [["tel", "@h:...", ' +
    '"", "?", ""], "tel://@h:...??", ["", null, "h", {"error": "Port co' +
    'uld not be cast to integer value as ''...''"}]]]',
    '["split", ["\u001fx:/a/./b/?#;\t", "http", true], [["x", "", "/a/.' +
    '/b/", "", ";"], "x:/a/./b/#;", [null, null, null, null]]]',
    '["split", ["h ttps://a[::1]g:h?/../#a?b", "http", true], [["http",' +
    ' "", "h ttps://a[::1]g:h", "/../", "a?b"], "http:h ttps://a[::1]g:' +
    'h?/../#a?b", [null, null, null, null]]]',
    '["split", ["a.b-c+d:g;x=1/../y?a=1\u001f", "x", true], [["a.b-c+d"' +
    ', "", "g;x=1/../y", "a=1\u001f", ""], "a.b-c+d:g;x=1/../y?a=1\u001' +
    'f", [null, null, null, null]]]',
    '["split", [" itms-services://'#226#129#136'#f#g\u0000", " Ftp\n", ' +
    'true], {"error": "netloc '''#226#129#136''' contains invalid chara' +
    'cters under NFKC normalization"}]',
    '["split", ["mailto:a/b?x='#195#169'#f", "", true], [["mailto", "",' +
    ' "a/b", "x='#195#169'", "f"], "mailto:a/b?x='#195#169'#f", [null, ' +
    'null, null, null]]]',
    '["split", [" http:;x?x='#195#169'#;", "http", true], [["http", "",' +
    ' ";x", "x='#195#169'", ";"], "http:;x?x='#195#169'#;", [null, null' +
    ', null, null]]]',
    '["split", ["a/b?x='#195#169'#a?b", "", true], [["", "", "a/b", "x=' +
    #195#169'", "a?b"], "a/b?x='#195#169'#a?b", [null, null, null, null' +
    ']]]',
    '["split", ["svn+ssh:..#\t", "x", false], [["svn+ssh", "", "..#", "' +
    '", ""], "svn+ssh:..#", [null, null, null, null]]]',
    '["split", ["https:...??#f\u0000", "", false], [["https", "", "..."' +
    ', "?#f\u0000", ""], "https:...??#f\u0000", [null, null, null, null' +
    ']]]',
    '["split", ["ftp:;x?a=1", "x", true], [["ftp", "", ";x", "a=1", ""]' +
    ', "ftp:;x?a=1", [null, null, null, null]]]',
    '["split", [" HTTP://@h:/#f'#194#160'", " Ftp\n", true], [["http", ' +
    '"@h:", "/", "", "f'#194#160'"], "http://@h:/#f'#194#160'", ["", nu' +
    'll, "h", null]]]',
    '["split", ["'#194#160'tel://h'#239#188#160'ia/b?a#\t", "", true], ' +
    '[["", "", "'#194#160'tel://h'#239#188#160'ia/b", "a", ""], "'#194#160 +
    'tel://h'#239#188#160'ia/b?a", [null, null, null, null]]]',
    '["split", [" http:///?a=1&b=2;c#a?b'#194#160'", "", false], [["htt' +
    'p", "", "/", "a=1&b=2;c#a?b'#194#160'", ""], "http:///?a=1&b=2;c#a' +
    '?b'#194#160'", [null, null, null, null]]]',
    '["split", ["h_t://[::1\t]:8080/a;p??#f", "", false], [["", "", "h_' +
    't://[::1]:8080/a;p", "?#f", ""], "h_t://[::1]:8080/a;p??#f", [null' +
    ', null, null, null]]]',
    '["split", ["\thttp:./g#\t", "x", true], [["http", "", "./g", "", "' +
    '"], "http:./g", [null, null, null, null]]]',
    '["split", ["\ttel:/..?#f\u0000", "", true], [["tel", "", "/..", ""' +
    ', "f\u0000"], "tel:/..#f\u0000", [null, null, null, null]]]',
    '["split", [" itms-services://a@b@c:1..?a=1&b=2;c#a?b", "", true], ' +
    '[["itms-services", "a@b@c:1..", "", "a=1&b=2;c", "a?b"], "itms-ser' +
    'vices://a@b@c:1..?a=1&b=2;c#a?b", ["a@b", null, "c", {"error": "Po' +
    'rt could not be cast to integer value as ''1..''"}]]]',
    '["split", ["sip://h'#239#188#160'i?a=1#\n", "", false], {"error": ' +
    '"netloc ''h'#239#188#160'i'' contains invalid characters under NFK' +
    'C normalization"}]',
    '["split", ["1a:?a=1#&b=2;c#", "http", true], [["http", "", "1a:", ' +
    '"a=1", "&b=2;c#"], "http:1a:?a=1#&b=2;c#", [null, null, null, null' +
    ']]]',
    '["split", ["1a://[::1]:8080/a/./b/?x='#195#169'#a?b\u001f", "", tr' +
    'ue], [["", "", "1a://[::1]:8080/a/./b/", "x='#195#169'", "a?b\u001' +
    'f"], "1a://[::1]:8080/a/./b/?x='#195#169'#a?b\u001f", [null, null,' +
    ' null, null]]]',
    '["split", ["HTTP:/?a##", " Ftp\n", true], [["http", "", "/", "a", ' +
    '"#"], "http:///?a##", [null, null, null, null]]]',
    '["split", ["\nmailto://::1]g:h?/../\u001f", "", true], {"error": "' +
    'Invalid IPv6 URL"}]',
    '["split", ["\nftp:/a/b#\n", "", true], [["ftp", "", "/a/b", "", ""' +
    '], "ftp:///a/b", [null, null, null, null]]]',
    '["split", [" sip://[vz.a]g:h?a=1&b=2;c'#194#160'", "", true], {"er' +
    'ror": "Invalid IPv6 URL"}]',
    '["split", ["\nx://'#239#188#143'.com/'#195#169'?a##", "x", true], ' +
    '{"error": "netloc '''#239#188#143'.com'' contains invalid characte' +
    'rs under NFKC normalization"}]',
    '["split", ["\u001fx:/a/./b/?a=1#;\u001f", "http", true], [["x", ""' +
    ', "/a/./b/", "a=1", ";\u001f"], "x:/a/./b/?a=1#;\u001f", [null, nu' +
    'll, null, null]]]',
    '["split", ["itms-services://User:pa:ss@Host.org:80..#f ", "http", ' +
    'false], [["itms-services", "User:pa:ss@Host.org:80..", "#f ", "", ' +
    '""], "itms-services://User:pa:ss@Host.org:80../#f ", ["User", "pa:' +
    'ss", "host.org", {"error": "Port could not be cast to integer valu' +
    'e as ''80..''"}]]]',
    '["split", ["svn+ssh://h:-1g;x=1/../y?/../#f#g", " Ftp\n", true], [' +
    '["svn+ssh", "h:-1g;x=1", "/../y", "/../", "f#g"], "svn+ssh://h:-1g' +
    ';x=1/../y?/../#f#g", [null, null, "h", {"error": "Port could not b' +
    'e cast to integer value as ''-1g;x=1''"}]]]',
    '["split", [" file://[::1]x?/../", "http", true], {"error": "Invali' +
    'd IPv6 URL"}]',
    '["split", ["\u001fHTTP://'#226#129#136'/a;p/b?x='#195#169'#a?b", "' +
    '", true], {"error": "netloc '''#226#129#136''' contains invalid ch' +
    'aracters under NFKC normalization"}]',
    '["split", [" svn+:ssh://[]g;x=1/../y?x='#195#169'\u0000", "", true' +
    '], [["svn+", "", "ssh://[]g;x=1/../y", "x='#195#169'\u0000", ""], ' +
    '"svn+:ssh://[]g;x=1/../y?x='#195#169'\u0000", [null, null, null, n' +
    'ull]]]',
    '["split", ["\u0000itms-services:/a/b?a=1&b=2;c#f#g\u001f", " Ftp\n' +
    '", true], [["itms-services", "", "/a/b", "a=1&b=2;c", "f#g\u001f"]' +
    ', "itms-services:///a/b?a=1&b=2;c#f#g\u001f", [null, null, null, n' +
    'ull]]]',
    '["split", ["http:g;x=1/../y?x?='#195#169'#;\n", "http", true], [["' +
    'http", "", "g;x=1/../y", "x?='#195#169'", ";"], "http:g;x=1/../y?x' +
    '?='#195#169'#;", [null, null, null, null]]]',
    '["split", ["\n./g?/../#f#g\t", "", true], [["", "", "./g", "/../",' +
    ' "f#g"], "./g?/../#f#g", [null, null, null, null]]]',
    '["split", ["\n1a:g:h??#f\t", " Ftp\n", true], [["Ftp", "", "1a:g:h' +
    '", "?", "f"], "Ftp:1a:g:h??#f", [null, null, null, null]]]',
    '["split", ["mailto://h'#239#188#160'ig:h?/../#;", "x", false], {"e' +
    'rror": "netloc ''h'#239#188#160'ig:h'' contains invalid characters' +
    ' under NFKC normalization"}]',
    '["split", ["'#194#160'https:/a;p;q?a=1&b=2;c#f", "", true], [["", ' +
    '"", "'#194#160'https:/a;p;q", "a=1&b=2;c", "f"], "'#194#160'https:' +
    '/a;p;q?a=1&b=2;c#f", [null, null, null, null]]]',
    '["split", ["\nftp://[g::]///?/../#\n", "", false], {"error": "''g:' +
    ':'' does not appear to be an IPv4 or IPv6 address"}]',
    '["split", ["h_t:g;x=1/../y?x='#195#169'#\n", "", true], [["", "", ' +
    '"h_t:g;x=1/../y", "x='#195#169'", ""], "h_t:g;x=1/../y?x='#195#169 +
    '", [null, null, null, null]]]',
    '["split", ["\tsvn+ssh:/a/b?/../#a?b", " Ftp\n", true], [["svn+ssh"' +
    ', "", "/a/b", "/../", "a?b"], "svn+ssh:///a/b?/../#a?b", [null, nu' +
    'll, null, null]]]',
    '["split", ["1a:/a//b#;", "", true], [["", "", "1a:/a//b", "", ";"]' +
    ', "1a:/a//b#;", [null, null, null, null]]]',
    '["split", ["'#194#160'1a:/'#195#169'#f#g\u0000", " Ftp\n", true], ' +
    '[["Ftp", "", "'#194#160'1a:/'#195#169'", "", "f#g\u0000"], "Ftp:'#194 +
    #160'1a:/'#195#169'#f#g\u0000", [null, null, null, null]]]',
    '["split", [" h_t:./g?a=1#f#g\n", "http", true], [["http", "", "h_t' +
    ':./g", "a=1", "f#g"], "http:h_t:./g?a=1#f#g", [null, null, null, n' +
    'ull]]]',
    '["split", ["http:/a;p?x='#195#169'#a?b\u0000", " Ftp\n", true], [[' +
    '"http", "", "/a;p", "x='#195#169'", "a?b\u0000"], "http:///a;p?x='#195 +
    #169'#a?b\u0000", [null, null, null, null]]]',
    '["split", ["http:/a b??#;\u0000", "", true], [["http", "", "/a b",' +
    ' "?", ";\u0000"], "http:///a b??#;\u0000", [null, null, null, null' +
    ']]]',
    '["split", ["itms-services:/a/./b/??#a?b\u001f", "x", true], [["itm' +
    's-services", "", "/a/./b/", "?", "a?b\u001f"], "itms-services:///a' +
    '/./b/??#a?b\u001f", [null, null, null, null]]]',
    '["split", ["\u0000svn+ssh://a'#204#129'.b/'#195#169'?#", " Ftp\n",' +
    ' true], [["svn+ssh", "a'#204#129'.b", "/'#195#169'", "", ""], "svn' +
    '+ssh://a'#204#129'.b/'#195#169'", [null, null, "a'#204#129'.b", nu' +
    'll]]]',
    '["split", ["'#194#160'itms-services://%41.com/a;p;q?a=1#f\u0000", ' +
    '" Ftp\n", false], [["Ftp", "", "'#194#160'itms-services://%41.com/' +
    'a;p;q", "a=1#f\u0000", ""], "Ftp:'#194#160'itms-services://%41.com' +
    '/a;p;q?a=1#f\u0000", [null, null, null, null]]]',
    '["split", ["\u0000https:/a;p/b?#f#g", "x", true], [["https", "", "' +
    '/a;p/b", "", "f#g"], "https:///a;p/b#f#g", [null, null, null, null' +
    ']]]',
    '["split", [" ftp:/a;p/b?/../#; ", " Ftp\n", false], [["ftp", "", "' +
    '/a;p/b", "/../#; ", ""], "ftp:///a;p/b?/../#; ", [null, null, null' +
    ', null]]]',
    '["split", ["mailto:/a//b??#f#g'#194#160'", "", false], [["mailto",' +
    ' "", "/a//b", "?#f#g'#194#160'", ""], "mailto:/a//b??#f#g'#194#160 +
    '", [null, null, null, null]]]',
    '["split", ["\u001fHTTP://EXAMPLE.'#195#132'///?/../#f", "x", true]' +
    ', [["http", "EXAMPLE.'#195#132'", "///", "/../", "f"], "http://EXA' +
    'MPLE.'#195#132'///?/../#f", [null, null, "example.'#195#164'", nul' +
    'l]]]',
    '["split", ["sip:..#a?b", "x", true], [["sip", "", "..", "", "a?b"]' +
    ', "sip:..#a?b", [null, null, null, null]]]',
    '["split", ["\t//[::1];x?x='#195#169'#a?b", "", true], {"error": "I' +
    'nvalid IPv6 URL"}]',
    '["split", [" itms-services://[::1]:8080;x?/../#;\t", "http", true]' +
    ', [["itms-services", "[::1]:8080;x", "", "/../", ";"], "itms-servi' +
    'ces://[::1]:8080;x?/../#;", [null, null, "::1", {"error": "Port co' +
    'uld not be cast to integer value as ''8080;x''"}]]]',
    '["split", ["ftp:..?x='#195#169'#; ", " Ftp\n", true], [["ftp", "",' +
    ' "..", "x='#195#169'", "; "], "ftp:..?x='#195#169'#; ", [null, nul' +
    'l, null, null]]]',
    '["split", ["file://[::1%]../..?a##;", "", true], {"error": "Invali' +
    'd IPv6 URL"}]',
    '["split", ["tel:g:h#a?b\u001f", "http", false], [["tel", "", "g:h#' +
    'a", "b\u001f", ""], "tel:g:h#a?b\u001f", [null, null, null, null]]' +
    ']',
    '["split", ["/a;p?#a?b", " Ftp\n", false], [["Ftp", "", "/a;p", "#a' +
    '?b", ""], "Ftp:/a;p?#a?b", [null, null, null, null]]]',
    '["split", [" a.b-c+d:/a;p;q?a##f'#194#160'", "x", true], [["a.b-c+' +
    'd", "", "/a;p;q", "a", "#f'#194#160'"], "a.b-c+d:/a;p;q?a##f'#194#160 +
    '", [null, null, null, null]]]',
    '["split", ["\u0000file://h:-1..#??#'#194#160'", "x", true], [["fil' +
    'e", "h:-1..", "", "", "??#'#194#160'"], "file://h:-1..#??#'#194#160 +
    '", [null, null, "h", {"error": "Port could not be cast to integer ' +
    'value as ''-1..''"}]]]',
    '["split", ["svn+ssh:/a/b?/../#f", "", true], [["svn+ssh", "", "/a/' +
    'b", "/../", "f"], "svn+ssh:///a/b?/../#f", [null, null, null, null' +
    ']]]',
    '["split", ["itms-services://[v.a]g;x=1/../y#f", "", false], {"erro' +
    'r": "Invalid IPv6 URL"}]',
    '["split", ["HTTP:///?a=1#a?b\u0000", "", true], [["http", "", "/",' +
    ' "a=1", "a?b\u0000"], "http:///?a=1#a?b\u0000", [null, null, null,' +
    ' null]]]',
    '["split", ["\u0000sip:/??#\t", " Ftp\n", true], [["sip", "", "/", ' +
    '"?", ""], "sip:/??", [null, null, null, null]]]',
    '["split", ["a.b-c+d://[::1]x/a b?/../#a?b", "", true], {"error": "' +
    'Invalid IPv6 URL"}]',
    '["split", ["x://[1.2.3.4]/..?/../#f'#194#160'", "http", true], {"e' +
    'rror": "An IPv4 address cannot be in brackets"}]',
    '["split", ["svn+ssh:/..??#;\n", "x", true], [["svn+ssh", "", "/.."' +
    ', "?", ";"], "svn+ssh:///..??#;", [null, null, null, null]]]',
    '["split", ["'#194#160'sip://h:65536/a//b?a=1&b=2;c#", "http", fals' +
    'e], [["http", "", "'#194#160'sip://h:65536/a//b", "a=1&b=2;c#", ""' +
    '], "http:'#194#160'sip://h:65536/a//b?a=1&b=2;c#", [null, null, nu' +
    'll, null]]]',
    '["split", ["file://x?a=1#f#g\n", "x", true], [["file", "x", "", "a' +
    '=1", "f#g"], "file://x?a=1#f#g", [null, null, "x", null]]]',
    '["split", ["\u001fsip://@h:g;x=1/../y?#\t", "", true], [["sip", "@' +
    'h:g;x=1", "/../y", "", ""], "sip://@h:g;x=1/../y", ["", null, "h",' +
    ' {"error": "Port could not be cast to integer value as ''g;x=1''"}' +
    ']]]',
    '["split", ["\ttel:/..??'#194#160'", "http", true], [["tel", "", "/' +
    '..", "?'#194#160'", ""], "tel:/..??'#194#160'", [null, null, null,' +
    ' null]]]',
    '["split", ["f\nile:?a=1#; ", "", false], [["file", "", "", "a=1#; ' +
    '", ""], "file://?a=1#; ", [null, null, null, null]]]',
    '["split", ["file://h:''/'#195#169'?x='#195#169'#a?b'#194#160'", " ' +
    'Ftp\n", false], [["file", "h:''", "/'#195#169'", "x='#195#169'#a?b' +
    #194#160'", ""], "file://h:''/'#195#169'?x='#195#169'#a?b'#194#160'"' +
    ', [null, null, "h", {"error": "Port could not be cast to integer v' +
    'alue as \"''\""}]]]',
    '["split", ["x:g:h#a?b", "http", true], [["x", "", "g:h", "", "a?b"' +
    '], "x:g:h#a?b", [null, null, null, null]]]',
    '["split", ["'#194#160'ftp://h\\x/a/b?a##f#g ", "", true], [["", ""' +
    ', "'#194#160'ftp://h\\x/a/b", "a", "#f#g "], "'#194#160'ftp://h\\x' +
    '/a/b?a##f#g ", [null, null, null, null]]]',
    '["split", ["x://a@b@c:1/a;p?x='#195#169'#\u001f", "x", false], [["' +
    'x", "a@b@c:1", "/a;p", "x='#195#169'#\u001f", ""], "x://a@b@c:1/a;' +
    'p?x='#195#169'#\u001f", ["a@b", null, "c", 1]]]',
    '["split", ["\tfile://'#226#129#136'/a/b?a=1#a?b", "http", true], {' +
    '"error": "netloc '''#226#129#136''' contains invalid characters un' +
    'der NFKC normalization"}]',
    '["split", ["\nfile://'#226#169#180']:?x='#195#169'#;'#194#160'", "' +
    '", true], {"error": "Invalid IPv6 URL"}]',
    '["split", ["x://[]:?a=1&b=2;c\n", "x", false], {"error": "'''' doe' +
    's not appear to be an IPv4 or IPv6 address"}]',
    '["split", ["\nhttps://u@hg:h?a=1&b=2;c#;\t", "x", false], [["https' +
    '", "u@hg:h", "", "a=1&b=2;c#;", ""], "https://u@hg:h?a=1&b=2;c#;",' +
    ' ["u", null, "hg", {"error": "Port could not be cast to integer va' +
    'lue as ''h''"}]]]',
    '["split", ["\u001fh_t://[v1.Fe]/a//b?a=1'#194#160'", "x", true], [' +
    '["x", "", "h_t://[v1.Fe]/a//b", "a=1'#194#160'", ""], "x:h_t://[v1' +
    '.Fe]/a//b?a=1'#194#160'", [null, null, null, null]]]',
    '["split", ["\ntel:./g?x='#195#169'", "http", false], [["tel", "", ' +
    '"./g", "x='#195#169'", ""], "tel:./g?x='#195#169'", [null, null, n' +
    'ull, null]]]',
    '["split", ["\nsip:/'#195#169'?/%../#f\u001f", " Ftp\n", true], [["' +
    'sip", "", "/'#195#169'", "/%../", "f\u001f"], "sip:/'#195#169'?/%.' +
    './#f\u001f", [null, null, null, null]]]',
    '["split", ["\t1a://[::;1]/a/b?#", "x", true], [["x", "", "1a://[::' +
    ';1]/a/b", "", ""], "x:1a://[::;1]/a/b", [null, null, null, null]]]',
    '["split", ["mailto://'#226#129#136'/a;p?a##;'#194#160'", "", true]' +
    ', {"error": "netloc '''#226#129#136''' contains invalid characters' +
    ' under NFKC normalization"}]',
    '["split", ["\nftp://x?a##;", "", true], [["ftp", "x", "", "a", "#;' +
    '"], "ftp://x?a##;", [null, null, "x", null]]]',
    '["split", ["'#194#160'file:g:h?a##;", "x", true], [["x", "", "'#194 +
    #160'file:g:h", "a", "#;"], "x:'#194#160'file:g:h?a##;", [null, nul' +
    'l, null, null]]]',
    '["split", ["'#194#160'a.b-c+d://[g::]..?a#\u001f", "x", true], [["' +
    'x", "", "'#194#160'a.b-c+d://[g::]..", "a", "\u001f"], "x:'#194#160 +
    'a.b-c+d://[g::]..?a#\u001f", [null, null, null, null]]]',
    '["split", ["//[::ffff:1.2.3.4]:??#a?b", "http", true], [["http", "' +
    '[::ffff:1.2.3.4]:", "", "?", "a?b"], "http://[::ffff:1.2.3.4]:??#a' +
    '?b", [null, null, "::ffff:1.2.3.4", null]]]',
    '["split", ["\nh_t:/'#195#169'? ", "x", false], [["x", "", "h_t:/'#195 +
    #169'", " ", ""], "x:h_t:/'#195#169'? ", [null, null, null, null]]]',
    '["split", ["'#194#160'itms-services:./g?a=1", "x", false], [["x", ' +
    '"", "'#194#160'itms-services:./g", "a=1", ""], "x:'#194#160'itms-s' +
    'ervices:./g?a=1", [null, null, null, null]]]',
    '["split", ["http://[::1]x/a;p/b?a=1&b=2;c#", "", true], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["split", [" http://h:0x1/a;p\u0000/b?#;", " Ftp\n", true], [["htt' +
    'p", "h:0x1", "/a;p\u0000/b", "", ";"], "http://h:0x1/a;p\u0000/b#;' +
    '", [null, null, "h", {"error": "Port could not be cast to integer ' +
    'value as ''0x1''"}]]]',
    '["split", ["'#194#160'/a/b?a##;'#194#160'", "", true], [["", "", "' +
    #194#160'/a/b", "a", "#;'#194#160'"], "'#194#160'/a/b?a##;'#194#160 +
    '", [null, null, null, null]]]',
    '["split", ["a.b-c+d://x?x='#195#169'\n", "", true], [["a.b-c+d", "' +
    'x", "", "x='#195#169'", ""], "a.b-c+d://x?x='#195#169'", [null, nu' +
    'll, "x", null]]]',
    '["split", ["\ntel://a'#204#129'.b//x?a##f#g ", "x", true], [["tel"' +
    ', "a'#204#129'.b", "//x", "a", "#f#g "], "tel://a'#204#129'.b//x?a' +
    '##f#g ", [null, null, "a'#204#129'.b", null]]]',
    '["split", [" \u0000sip:/a;p?/../#a?b'#194#160'", "http", true], [[' +
    '"sip", "", "/a;p", "/../", "a?b'#194#160'"], "sip:/a;p?/../#a?b'#194 +
    #160'", [null, null, null, null]]]',
    '["split", ["sip:/%7Ea?x='#195#169'#;\n", "", false], [["sip", "", ' +
    '"/%7Ea", "x='#195#169'#;", ""], "sip:/%7Ea?x='#195#169'#;", [null,' +
    ' null, null, null]]]',
    '["split", ["'#194#160'ftp://u@h///?/../'#194#160'", "", true], [["' +
    '", "", "'#194#160'ftp://u@h///", "/../'#194#160'", ""], "'#194#160 +
    'ftp://u@h///?/../'#194#160'", [null, null, null, null]]]',
    '["split", [" tel://a'#204#129'.b/?x='#195#169'#;'#194#160'", "http' +
    '", true], [["tel", "a'#204#129'.b", "/", "x='#195#169'", ";'#194#160 +
    '"], "tel://a'#204#129'.b/?x='#195#169'#;'#194#160'", [null, null, ' +
    '"a'#204#129'.b", null]]]',
    '["split", ["\ta.b-c+d://[::1%]/%7Ea#a?b", "x", true], {"error": "''' +
    '::1%'' does not appear to be an IPv4 or IPv6 address"}]',
    '["split", ["\u0000x://[::ffff:1.2.3.4]/a/b??#f#g'#194#160'", "http' +
    '", true], [["x", "[::ffff:1.2.3.4]", "/a/b", "?", "f#g'#194#160'"]' +
    ', "x://[::ffff:1.2.3.4]/a/b??#f#g'#194#160'", [null, null, "::ffff' +
    ':1.2.3.4", null]]]',
    '["split", ["ftp:%...?#a?b", "x", true], [["ftp", "", "%...", "", "' +
    'a?b"], "ftp:%...#a?b", [null, null, null, null]]]',
    '["split", ["\u001fmailto://example.com/a/b?\u0000a##;", "x", true]' +
    ', [["mailto", "example.com", "/a/b", "\u0000a", "#;"], "mailto://e' +
    'xample.com/a/b?\u0000a##;", [null, null, "example.com", null]]]',
    '["split", ["\u00001a:?#", " Ftp\n", true], [["Ftp", "", "1a:", "",' +
    ' ""], "Ftp:1a:", [null, null, null, null]]]',
    '["split", ["\u001f1a://\t[vz.a]..??#\t", "", true], [["", "", "1a:' +
    '//[vz.a]..", "?", ""], "1a://[vz.a]..??", [null, null, null, null]' +
    ']]',
    '["split", ["'#194#160'itms-services://'#239#188#143'.com?x='#195#169 +
    '#;\u0000", "", true], [["", "", "'#194#160'itms-services://'#239#188 +
    #143'.com", "x='#195#169'", ";\u0000"], "'#194#160'itms-services://' +
    #239#188#143'.com?x='#195#169'#;\u0000", [null, null, null, null]]]',
    '["split", ["'#194#160'itms-services://[1.2.3.4]//x?#a?b", " Ftp\n"' +
    ', true], [["Ftp", "", "'#194#160'itms-services://[1.2.3.4]//x", ""' +
    ', "a?b"], "Ftp:'#194#160'itms-services://[1.2.3.4]//x#a?b", [null,' +
    ' null, null, null]]]',
    '["split", ["\t..?a=1&b=2;c#", "http", true], [["http", "", "..", "' +
    'a=1&b=2;c", ""], "http:..?a=1&b=2;c", [null, null, null, null]]]',
    '["split", [" ftp://User:pa:ss@Host.org:80g;x=1/../]y?a=1&b=2;c ", ' +
    '" Ftp\n", true], [["ftp", "User:pa:ss@Host.org:80g;x=1", "/../]y",' +
    ' "a=1&b=2;c ", ""], "ftp://User:pa:ss@Host.org:80g;x=1/../]y?a=1&b' +
    '=2;c ", ["User", "pa:ss", "host.org", {"error": "Port could not be' +
    ' cast to integer value as ''80g;x=1''"}]]]',
    '["split", ["\nhttp://[v.a]//x?a=1#a?b", " Ftp\n", true], {"error":' +
    ' "IPvFuture address is invalid"}]',
    '["split", ["ftp://[vz.a]../..??#;", "", true], {"error": "Invalid ' +
    'IPv6 URL"}]',
    '["split", ["\tHTTP:.?/../#f]", " Ftp\n", true], [["http", "", ".",' +
    ' "/../", "f]"], "http:.?/../#f]", [null, null, null, null]]]',
    '["split", ["'#194#160'a.b-c+d://::1].?a##f\u001f", "", true], [[""' +
    ', "", "'#194#160'a.b-c+d://::1].", "a", "#f\u001f"], "'#194#160'a.' +
    'b-c+d://::1].?a##f\u001f", [null, null, null, null]]]',
    '["split", ["\u001ffile://u@h/'#195#169'?/../#f\t", "http", true], ' +
    '[["file", "u@h", "/'#195#169'", "/../", "f"], "file://u@h/'#195#169 +
    '?/../#f", ["u", null, "h", null]]]',
    '["split", ["ftp://:p@h/a/../b?a=1&b=2;c#'#194#160'", "http", true]' +
    ', [["ftp", ":p@h", "/a/../b", "a=1&b=2;c", "'#194#160'"], "ftp://:' +
    'p@h/a/../b?a=1&b=2;c#'#194#160'", ["", "p", "h", null]]]',
    '["split", ["\n//h:'#217#161'/a;p/b?a=1&b=2;c#a?b'#194#160'", "", t' +
    'rue], [["", "h:'#217#161'", "/a;p/b", "a=1&b=2;c", "a?b'#194#160'"' +
    '], "//h:'#217#161'/a;p/b?a=1&b=2;c#a?b'#194#160'", [null, null, "h' +
    '", {"error": "Port could not be cast to integer value as '''#217#161 +
    '''"}]]]',
    '["split", ["\nfile:../..?a=1#a?b ", "", false], [["file", "", "../' +
    '..", "a=1#a?b ", ""], "file:../..?a=1#a?b ", [null, null, null, nu' +
    'll]]]',
    '["split", ["h_t:/?a=1&b=2;c#a?b", "x", false], [["x", "", "h_t:/",' +
    ' "a=1&b=2;c#a?b", ""], "x:h_t:/?a=1&b=2;c#a?b", [null, null, null,' +
    ' null]]]',
    '["split", ["\u00001a:../..#a??b\t", " Ftp\n", true], [["Ftp", "", ' +
    '"1a:../..", "", "a??b"], "Ftp:1a:../..#a??b", [null, null, null, n' +
    'ull]]]',
    '["split", ["mailto:../..?/../#f#g", "", false], [["mailto", "", ".' +
    './..", "/../#f#g", ""], "mailto:../..?/../#f#g", [null, null, null' +
    ', null]]]',
    '["split", ["\u0000HTTP:/a;p?#f\u001f", "", false], [["http", "", "' +
    '/a;p", "#f\u001f", ""], "http:///a;p?#f\u001f", [null, null, null,' +
    ' null]]]',
    '["split", ["//::1]/a;p# ", " Ftp\n", true], {"error": "Invalid IPv' +
    '6 URL"}]',
    '["split", ["http:/a;p;q?#\u0000", " Ftp\n", false], [["http", "", ' +
    '"/a;p;q", "#\u0000", ""], "http:///a;p;q?#\u0000", [null, null, nu' +
    'll, null]]]',
    '["split", [" sip:/a;p;q?a##f'#194#160'", "", true], [["sip", "", "' +
    '/a;p;q", "a", "#f'#194#160'"], "sip:/a;p;q?a##f'#194#160'", [null,' +
    ' null, null, null]]]',
    '["split", ["x:...?a##a?b", "", true], [["x", "", "...", "a", "#a?b' +
    '"], "x:...?a##a?b", [null, null, null, null]]]',
    '["split", ["file:///?a## ", " Ftp\n", true], [["file", "", "/", "a' +
    '", "# "], "file:///?a## ", [null, null, null, null]]]',
    '["split", ["\u0000itms-services:;x?a=1&b=2;c#;", "", true], [["itm' +
    's-services", "", ";x", "a=1&b=2;c", ";"], "itms-services:;x?a=1&b=' +
    '2;c#;", [null, null, null, null]]]',
    '["split", [" svn+ssh:;x?a=1#f#g\u0000", "", true], [["svn+ssh", ""' +
    ', ";x", "a=1", "f#g\u0000"], "svn+ssh:;x?a=1#f#g\u0000", [null, nu' +
    'll, null, null]]]',
    '["split", ["\tHTTP://[1.2.3.4]/..?x='#195#169'#f#g\u001f", "", tru' +
    'e], {"error": "An IPv4 address cannot be in brackets"}]',
    '["split", ["\u00001a:/%7Ea?x='#195#169'\u0000", "http", true], [["' +
    'http", "", "1a:/%7Ea", "x='#195#169'\u0000", ""], "http:1a:/%7Ea?x' +
    '='#195#169'\u0000", [null, null, null, null]]]',
    '["split", ["\u0000sip://[1.2.3.4]g;x=1/../y?/../#\n", "x", true], ' +
    '{"error": "Invalid IPv6 URL"}]',
    '["split", [" h_t:/..?a##", "", true], [["", "", "h_t:/..", "a", "#' +
    '"], "h_t:/..?a##", [null, null, null, null]]]',
    '["split", ["\u001fitms-services::?a=1&b=2;c#f#g\t", "http", true],' +
    ' [["itms-services", "", ":", "a=1&b=2;c", "f#g"], "itms-services::' +
    '?a=1&b=2;c#f#g", [null, null, null, null]]]',
    '["split", ["'#194#160'mailto:a/b?x='#195#169'#\u0000", "", false],' +
    ' [["", "", "'#194#160'mailto:a/b", "x='#195#169'#\u0000", ""], "'#194 +
    #160'mailto:a/b?x='#195#169'#\u0000", [null, null, null, null]]]',
    '["split", ["'#194#160'h_t:/a;p;q?a##a?b", "", true], [["", "", "'#194 +
    #160'h_t:/a;p;q", "a", "#a?b"], "'#194#160'h_t:/a;p;q?a##a?b", [nul' +
    'l, null, null, null]]]',
    '["split", [" svn+ssh:/:/[::1%].#\n", "", false], [["svn+ssh", "", ' +
    '"/:/[::1%].#", "", ""], "svn+ssh:///:/[::1%].#", [null, null, null' +
    ', null]]]',
    '["split", ["\u0000HTTP://h:'#217#161'./g?a=1&b=2;c#;", " Ftp\n", t' +
    'rue], [["http", "h:'#217#161'.", "/g", "a=1&b=2;c", ";"], "http://' +
    'h:'#217#161'./g?a=1&b=2;c#;", [null, null, "h", {"error": "Port co' +
    'uld not be cast to integer value as '''#217#161'.''"}]]]',
    '["split", ["'#194#160'itms-services://::1]/..?x='#195#169'#; ", "h' +
    'ttp", true], [["http", "", "'#194#160'itms-services://::1]/..", "x' +
    '='#195#169'", "; "], "http:'#194#160'itms-services://::1]/..?x='#195 +
    #169'#; ", [null, null, null, null]]]',
    '["split", ["mailto:./g?a##", "http", true], [["mailto", "", "./g",' +
    ' "a", "#"], "mailto:./g?a##", [null, null, null, null]]]',
    '["split", ["file:/a;p;q?a##a?b ", " Ftp\n", true], [["file", "", "' +
    '/a;p;q", "a", "#a?b "], "file:///a;p;q?a##a?b ", [null, null, null' +
    ', null]]]',
    '["split", ["x://[::1]/'#195#169'#;", "x", true], [["x", "[::1]", "' +
    '/'#195#169'", "", ";"], "x://[::1]/'#195#169'#;", [null, null, "::' +
    '1", null]]]',
    '["split", ["1a:/..?#a?b\u001f", "x", true], [["x", "", "1a:/..", "' +
    '", "a?b\u001f"], "x:1a:/..#a?b\u001f", [null, null, null, null]]]',
    '["parse", ["file://@h:///?#a?b\u001f", "mailto", false], [["file",' +
    ' "@h:", "///", "", "#a?b\u001f", ""], "file://@h:///?#a?b\u001f"]]',
    '["parse", ["tel://[1.2.3.4]:?a=1#f#g'#194#160'", "", false], {"err' +
    'or": "An IPv4 address cannot be in brackets"}]',
    '["parse", ["\u0000svn+ssh://h'#239#188#160'i/%7Ea?x='#195#169'#f",' +
    ' "http", false], {"error": "netloc ''h'#239#188#160'i'' contains i' +
    'nvalid characters under NFKC normalization"}]',
    '["parse", ["\u0000HTTP:/a/./b/?a=1#f#g", "", true], [["http", "", ' +
    '"/a/./b/", "", "a=1", "f#g"], "http:///a/./b/?a=1#f#g"]]',
    '["parse", ["a.b-c+d://x?a=1&b=2;c#f\t", "", true], [["a.b-c+d", "x' +
    '", "", "", "a=1&b=2;c", "f"], "a.b-c+d://x?a=1&b=2;c#f"]]',
    '["parse", ["\u0000ftp:/..?\u001f", "mailto", true], [["ftp", "", "' +
    '/..", "", "\u001f", ""], "ftp:///..?\u001f"]]',
    '["parse", ["http:/%7Ea?x='#195#169'#;\u0000", "http", true], [["ht' +
    'tp", "", "/%7Ea", "", "x='#195#169'", ";\u0000"], "http:///%7Ea?x=' +
    #195#169'#;\u0000"]]',
    '["parse", [" h_t://h:65536?a=1#f", "http", true], [["http", "", "h' +
    '_t://h:65536", "", "a=1", "f"], "http:h_t://h:65536?a=1#f"]]',
    '["parse", ["\nfile://[::1../..?/../\n", "", true], {"error": "Inva' +
    'lid IPv6 URL"}]',
    '["parse", ["tel://h:''///?a##f]", "http", true], [["tel", "h:''", ' +
    '"///", "", "a", "#f]"], "tel://h:''///?a##f]"]]',
    '["parse", ["\thttps:a/b#f", "mailto", false], [["https", "", "a/b#' +
    'f", "", "", ""], "https:a/b#f"]]',
    '["parse", ["tel://h:99999999999999999999...?x='#195#169'#f ", "mai' +
    'lto", true], [["tel", "h:99999999999999999999...", "", "", "x='#195 +
    #169'", "f "], "tel://h:99999999999999999999...?x='#195#169'#f "]]',
    '["parse", ["\nftp://'#239#188#143'.com/a;p#f#g", "", true], {"erro' +
    'r": "netloc '''#239#188#143'.com'' contains invalid characters und' +
    'er NFKC normalization"}]',
    '["parse", ["\u0000http:/a b?a##;\u0000", "", true], [["http", "", ' +
    '"/a b", "", "a", "#;\u0000"], "http:///a b?a##;\u0000"]]',
    '["parse", ["\u0000svn+ssh:%../..??", "", true], [["svn+ssh", "", "' +
    '%../..", "", "?", ""], "svn+ssh:%../..??"]]',
    '["parse", ["\na.b-c+d:/a;p;q#; ", "mailto", true], [["a.b-c+d", ""' +
    ', "/a;p;q", "", "", "; "], "a.b-c+d:/a;p;q#; "]]',
    '["parse", ["ftp:/a/./b/#; ", "mailto", true], [["ftp", "", "/a/./b' +
    '/", "", "", "; "], "ftp:///a/./b/#; "]]',
    '["parse", ["ftp://h:65536/a;p/b#;", "", true], [["ftp", "h:65536",' +
    ' "/a;p/b", "", "", ";"], "ftp://h:65536/a;p/b#;"]]',
    '["parse", [" http://u@h/a/../b?a=1&b=2;c#a?b\n", "", true], [["htt' +
    'p", "u@h", "/a/../b", "", "a=1&b=2;c", "a?b"], "http://u@h/a/../b?' +
    'a=1&b=2;c#a?b"]]',
    '["parse", [" tel://h:-1/a/b?#f#g", "", true], [["tel", "h:-1", "/a' +
    '/b", "", "", "f#g"], "tel://h:-1/a/b#f#g"]]',
    '["parse", ["ftp::?a=1&b=2;c#f#g", "http", true], [["ftp", "", ":",' +
    ' "", "a=1&b=2;c", "f#g"], "ftp::?a=1&b=2;c#f#g"]]',
    '["parse", ["https:/a b?a##\n", "", false], [["https", "", "/a b", ' +
    '"", "a##", ""], "https:///a b?a##"]]',
    '["parse", ["'#194#160'HTTP://[1.2.3.4]/a//b?\t", "mailto", true], ' +
    '[["mailto", "", "'#194#160'HTTP://[1.2.3.4]/a//b", "", "", ""], "m' +
    'ailto:'#194#160'HTTP://[1.2.3.4]/a//b"]]',
    '["parse", ["1a:/a/../b??#f#g\n", "", false], [["", "", "1a:/a/../b' +
    '", "", "?#f#g", ""], "1a:/a/../b??#f#g"]]',
    '["parse", ["\u001f1a:.#", "http", true], [["http", "", "1a:.", "",' +
    ' "", ""], "http:1a:."]]',
    '["parse", ["mailto:/?/../#f", "", true], [["mailto", "", "/", "", ' +
    '"/../", "f"], "mailto:/?/../#f"]]',
    '["parse", ["ftp://[::ffff:1.2.3.4]/'#195#169'??#;", "", true], [["' +
    'ftp", "[::ffff:1.2.3.4]", "/'#195#169'", "", "?", ";"], "ftp://[::' +
    'ffff:1.2.3.4]/'#195#169'??#;"]]',
    '["parse", ["\nHTTP://a'#204#129'.b/#f#g", "mailto", true], [["http' +
    '", "a'#204#129'.b", "/", "", "", "f#g"], "http://a'#204#129'.b/#f#' +
    'g"]]',
    '["parse", [" h_t:a/\u0000b?#f#g", "mailto", true], [["mailto", "",' +
    ' "h_t:a/\u0000b", "", "", "f#g"], "mailto:h_t:a/\u0000b#f#g"]]',
    '["parse", ["//:p@h:??#;'#194#160'", "", true], [["", ":p@h:", "", ' +
    '"", "?", ";'#194#160'"], "//:p@h:??#;'#194#160'"]]',
    '["parse", ["\thttp:;a/b?a=1\u0000", "http", false], [["http", "", ' +
    '";a/b", "", "a=1\u0000", ""], "http:;a/b?a=1\u0000"]]',
    '["parse", ["'#194#160'tel:/a;p#;'#194#160'", "mailto", false], [["' +
    'mailto", "", "'#194#160'tel:/a;p#;'#194#160'", "", "", ""], "mailt' +
    'o:'#194#160'tel:/a;p#;'#194#160'"]]',
    '["parse", ["\u001fsvn+ssh://[v1.Fe]/?#a?b", "", true], [["svn+ssh"' +
    ', "[v1.Fe]", "/", "", "", "a?b"], "svn+ssh://[v1.Fe]/#a?b"]]',
    '["parse", ["'#194#160'mailto://[vz.a]..?a##f\u001f", "", true], [[' +
    '"", "", "'#194#160'mailto://[vz.a]..", "", "a", "#f\u001f"], "'#194 +
    #160'mailto://[vz.a]..?a##f\u001f"]]',
    '["parse", ["'#194#160'a.b-c+d:///a#;p?a=1&b=2;c#f#g", "mailto", fa' +
    'lse], [["mailto", "", "'#194#160'a.b-c+d:///a#;p", "", "a=1&b=2;c#' +
    'f#g", ""], "mailto:'#194#160'a.b-c+d:///a#;p?a=1&b=2;c#f#g"]]',
    '["parse", ["a.b-c+d://h'#239#188#160'i//%x??#\u0000", "http", true' +
    '], {"error": "netloc ''h'#239#188#160'i'' contains invalid charact' +
    'ers under NFKC normalization"}]',
    '["parse", ["\u0000svn+ssh://x??#;\u0000", "mailto", true], [["svn+' +
    'ssh", "x", "", "", "?", ";\u0000"], "svn+ssh://x??#;\u0000"]]',
    '["parse", ["itms-services:a/b?a=1#f#g", "", false], [["itms-servic' +
    'es", "", "a/b", "", "a=1#f#g", ""], "itms-services:a/b?a=1#f#g"]]',
    '["parse", ["\u0000itms-services://%41.comg:h?x='#195#169'#a?b", "h' +
    'ttp", true], [["itms-services", "%41.comg:h", "", "", "x='#195#169 +
    '", "a?b"], "itms-services://%41.comg:h?x='#195#169'#a?b"]]',
    '["parse", ["itms-services://[::1]:8080/a;p;q?x='#195#169'#f'#194#160 +
    '", "http", true], [["itms-services", "[::1]:8080", "/a;p;q", "", "' +
    'x='#195#169'", "f'#194#160'"], "itms-services://[::1]:8080/a;p;q?x' +
    '='#195#169'#f'#194#160'"]]',
    '["parse", ["itms-services://User:pa:ss@Host.org:80...?x='#195#169'#' +
    'a?b", "mailto", false], [["itms-services", "User:pa:ss@Host.org:80' +
    '...", "", "", "x='#195#169'#a?b", ""], "itms-services://User:pa:ss' +
    '@Host.org:80...?x='#195#169'#a?b"]]',
    '["parse", ["\nitms-services://[::1]?/../#f#g\u0000", "mailto", tru' +
    'e], [["itms-services", "[::1]", "", "", "/../", "f#g\u0000"], "itm' +
    's-services://[::1]?/../#f#g\u0000"]]',
    '["parse", ["itms-services://[::1//x?x='#195#169'#a?b\n", "", true]' +
    ', {"error": "Invalid IPv6 URL"}]',
    '["parse", ["\u0000http://h:65535/a/b?x='#195#169'#\u001f", "http",' +
    ' true], [["http", "h:65535", "/a/b", "", "x='#195#169'", "\u001f"]' +
    ', "http://h:65535/a/b?x='#195#169'#\u001f"]]',
    '["parse", ["1a:?//::1]/a;p/b?/../#f\u0000", "mailto", true], [["ma' +
    'ilto", "", "1a:", "", "//::1]/a;p/b?/../", "f\u0000"], "mailto:1a:' +
    '?//::1]/a;p/b?/../#f\u0000"]]',
    '["parse", ["'#194#160'h_t://[@::1??#a?b\u0000", "mailto", true], [' +
    '["mailto", "", "'#194#160'h_t://[@::1", "", "?", "a?b\u0000"], "ma' +
    'ilto:'#194#160'h_t://[@::1??#a?b\u0000"]]',
    '["parse", ["\u0000mailto://a[::1]/a/./b/?#f", "mailto", true], {"e' +
    'rror": "Invalid IPv6 URL"}]',
    '["parse", ["\thttp:/..?x='#195#169'#?; ", "mailto", true], [["http' +
    '", "", "/..", "", "x='#195#169'", "?; "], "http:///..?x='#195#169'#' +
    '?; "]]',
    '["parse", ["\ttel:/a//b?a=1&b=2;c#\t", "mailto", true], [["tel", "' +
    '", "/a//b", "", "a=1&b=2;c", ""], "tel:/a//b?a=1&b=2;c"]]',
    '["parse", ["x:g:h?/../#f#g", "", true], [["x", "", "g:h", "", "/..' +
    '/", "f#g"], "x:g:h?/../#f#g"]]',
    '["parse", ["ftp:/a b?x='#195#169'#f\t", "http", true], [["ftp", ""' +
    ', "/a b", "", "x='#195#169'", "f"], "ftp:///a b?x='#195#169'#f"]]',
    '["parse", ["'#194#160'file:?a=1&b=2;c", "http", true], [["http", "' +
    '", "'#194#160'file:", "", "a=1&b=2;c", ""], "http:'#194#160'file:?' +
    'a=1&b=2;c"]]',
    '["parse", ["it\nms-services:/a;p;q?a=1#a?b", "", true], [["itms-se' +
    'rvices", "", "/a;p;q", "", "a=1", "a?b"], "itms-services:///a;p;q?' +
    'a=1#a?b"]]',
    '["parse", ["\u0000http:/?a=1&b=2;c#f\u0000", "http", true], [["htt' +
    'p", "", "/", "", "a=1&b=2;c", "f\u0000"], "http:///?a=1&b=2;c#f\u0' +
    '000"]]',
    '["parse", ["h_t://'#226#132#128'x/a/./b/??#\u001f", "mailto", true' +
    '], [["mailto", "", "h_t://'#226#132#128'x/a/./b/", "", "?", "\u001' +
    'f"], "mailto:h_t://'#226#132#128'x/a/./b/??#\u001f"]]',
    '["parse", ["ftp:/%7Ea?a##a?b\t", "http", true], [["ftp", "", "/%7E' +
    'a", "", "a", "#a?b"], "ftp:///%7Ea?a##a?b"]]',
    '["parse", ["h_t:g\r;x=1/../y?#f ", "", false], [["", "", "h_t:g;x=' +
    '1/../y", "", "#f ", ""], "h_t:g;x=1/../y?#f "]]',
    '["parse", ["ftp:/a;p;q?a##f#g'#194#160'", "http", true], [["ftp", ' +
    '"", "/a", "p;q", "a", "#f#g'#194#160'"], "ftp:///a;p;q?a##f#g'#194 +
    #160'"]]',
    '["parse", ["file://a@b@c:1..?x='#195#169'#a?b", "http", true], [["' +
    'file", "a@b@c:1..", "", "", "x='#195#169'", "a?b"], "file://a@b@c:' +
    '1..?x='#195#169'#a?b"]]',
    '["parse", ["file://.?x='#195#169'#; ", "", true], [["file", ".", "' +
    '", "", "x='#195#169'", "; "], "file://.?x='#195#169'#; "]]',
    '["parse", ["?a=1#", "", true], [["", "", "", "", "a=1", ""], "?a=1' +
    '"]]',
    '["parse", [" ftp:///??#f\u001f", "", true], [["ftp", "", "/", "", ' +
    '"?", "f\u001f"], "ftp:///??#f\u001f"]]',
    '["parse", [" svn+ssh://[fe80::1%Eth0]:1/a//b??#a?b", "", true], [[' +
    '"svn+ssh", "[fe80::1%Eth0]:1", "/a//b", "", "?", "a?b"], "svn+ssh:' +
    '//[fe80::1%Eth0]:1/a//b??#a?b"]]',
    '["parse", ["'#194#160'ftp://[g::]/a/../b?a\u0000=1&b=2;c#f#g", "ht' +
    'tp", true], [["http", "", "'#194#160'ftp://[g::]/a/../b", "", "a\u' +
    '0000=1&b=2;c", "f#g"], "http:'#194#160'ftp://[g::]/a/../b?a\u0000=' +
    '1&b=2;c#f#g"]]',
    '["parse", ["\nfile:?x='#195#169'#;\u0000", "", true], [["file", ""' +
    ', "", "", "x='#195#169'", ";\u0000"], "file://?x='#195#169'#;\u000' +
    '0"]]',
    '["parse", ["\n/a/./b/?a##a?b", "", true], [["", "", "/a/./b/", "",' +
    ' "a", "#a?b"], "/a/./b/?a##a?b"]]',
    '["parse", ["mailt#o://EXAMPLE.'#195#132'.??#f\u0000", "", false], ' +
    '[["", "", "mailt#o://EXAMPLE.'#195#132'.", "", "?#f\u0000", ""], "' +
    'mailt#o://EXAMPLE.'#195#132'.??#f\u0000"]]',
    '["parse", [" http:/'#195#169'?x='#195#169'#f", "", true], [["http"' +
    ', "", "/'#195#169'", "", "x='#195#169'", "f"], "http:///'#195#169'?' +
    'x='#195#169'#f"]]',
    '["parse", ["\u001f/a/./b/?/../#a?b\u0000", "mailto", false], [["ma' +
    'ilto", "", "/a/./b/", "", "/../#a?b\u0000", ""], "mailto:/a/./b/?/' +
    '../#a?b\u0000"]]',
    '["parse", ["mailto://a@b@c:1//x?a=1#f#g", "mailto", true], [["mail' +
    'to", "a@b@c:1", "//x", "", "a=1", "f#g"], "mailto://a@b@c:1//x?a=1' +
    '#f#g"]]',
    '["parse", [" @/'#195#169'?x='#195#169'#a?b", "", true], [["", "", ' +
    '"@/'#195#169'", "", "x='#195#169'", "a?b"], "@/'#195#169'?x='#195#169 +
    '#a?b"]]',
    '["parse", ["\u001fHTTP:/a//b?a=1&b=2;c#f#g", "mailto", true], [["h' +
    'ttp", "", "/a//b", "", "a=1&b=2;c", "f#g"], "http:///a//b?a=1&b=2;' +
    'c#f#g"]]',
    '["parse", ["tel://x?a##", "", true], [["tel", "x", "", "", "a", "#' +
    '"], "tel://x?a##"]]',
    '["parse", ["\nftp://@h:/a//b?/../#f", "mailto", true], [["ftp", "@' +
    'h:", "/a//b", "", "/../", "f"], "ftp://@h:/a//b?/../#f"]]',
    '["parse", ["a.b-c+d:./g?x='#195#169'#\u001f", "http", true], [["a.' +
    'b-c+d", "", "./g", "", "x='#195#169'", "\u001f"], "a.b-c+d:./g?x='#195 +
    #169'#\u001f"]]',
    '["parse", ["\u001fHTTP://[::1%]...?a=1]&b=2;c#f'#194#160'", "", tr' +
    'ue], {"error": "Invalid IPv6 URL"}]',
    '["parse", ["\nmailto://h'#239#188#160'i/a/../b?]a##f'#194#160'", "' +
    'http", true], {"error": "netloc ''h'#239#188#160'i'' contains inva' +
    'lid characters under NFKC normalization"}]',
    '["parse", ["\u001fHTTP:/'#195#169'?/../#f\u001f", "http", true], [' +
    '["http", "", "/'#195#169'", "", "/../", "f\u001f"], "http:///'#195 +
    #169'?/../#f\u001f"]]',
    '["parse", ["\u0000svn+ssh:/..??", "", true], [["svn+ssh", "", "/..' +
    '", "", "?", ""], "svn+ssh:///..??"]]',
    '["parse", ["\u001ftel:/a;p;q?a=1&b=2;c#;", "", false], [["tel", ""' +
    ', "/a", "p;q", "a=1&b=2;c#;", ""], "tel:/a;p;q?a=1&b=2;c#;"]]',
    '["parse", [" h_t://h\\x?#f", "mailto", true], [["mailto", "", "h_t' +
    '://h\\x", "", "", "f"], "mailto:h_t://h\\x#f"]]',
    '["parse", ["'#194#160'HT?TP::?#", "", true], [["", "", "'#194#160'H' +
    'T", "", "TP::?", ""], "'#194#160'HT?TP::?"]]',
    '["parse", ["\tsip:../..#a?b", "mailto", true], [["sip", "", "../..' +
    '", "", "", "a?b"], "sip:../..#a?b"]]',
    '["parse", ["h_t://[::1]x/%7Ea#f", "", true], [["", "", "h_t://[::1' +
    ']x/%7Ea", "", "", "f"], "h_t://[::1]x/%7Ea#f"]]',
    '["parse", ["h_t://h: 80.?a=1&b=2;c#a?b", "", true], [["", "", "h_t' +
    '://h: 80.", "", "a=1&b=2;c", "a?b"], "h_t://h: 80.?a=1&b=2;c#a?b"]' +
    ']',
    '["parse", ["\u001fftp://[h\\x...?x='#195#169'#f#g'#194#160'", "", ' +
    'true], {"error": "Invalid IPv6 URL"}]',
    '["parse", ["\tmailto://[::ffff:1.2.3.4]/a/b??", "", true], [["mail' +
    'to", "[::ffff:1.2.3.4]", "/a/b", "", "?", ""], "mailto://[::ffff:1' +
    '.2.3.4]/a/b??"]]',
    '["parse", ["file:/a;p;q?a##f#g", "mailto", true], [["file", "", "/' +
    'a;p;q", "", "a", "#f#g"], "file:///a;p;q?a##f#g"]]',
    '["parse", ["\tftp:..?a##a?b", "mailto", true], [["ftp", "", "..", ' +
    '"", "a", "#a?b"], "ftp:..?a##a?b"]]',
    '["parse", ["\u0000http://User:pa:ss@Host.org:80g:h?a=1&b=2;c#;\n",' +
    ' "http", false], [["http", "User:pa:ss@Host.org:80g:h", "", "", "a' +
    '=1&b=2;c#;", ""], "http://User:pa:ss@Host.org:80g:h?a=1&b=2;c#;"]]',
    '["parse", ["'#194#160'sip:/'#195#169'?x='#195#169'#a?b\t", "http",' +
    ' false], [["http", "", "'#194#160'sip:/'#195#169'", "", "x='#195#169 +
    '#a?b", ""], "http:'#194#160'sip:/'#195#169'?x='#195#169'#a?b"]]',
    '["parse", [" h_t://[fe80::1%Eth0]:1:", "", true], [["", "", "h_t:/' +
    '/[fe80::1%Eth0]:1:", "", "", ""], "h_t://[fe80::1%Eth0]:1:"]]',
    '["parse", ["\nsvn+ssh://[v.a]/%7Ea??#;\t", "mailto", true], {"erro' +
    'r": "IPvFuture address is invalid"}]',
    '["parse", ["\u001fHTTP:?#f#g ", "", true], [["http", "", "", "", "' +
    '", "f#g "], "http://#f#g "]]',
    '["parse", ["HTTP://h:'#217#161'/a/b?a##;", "http", true], [["http"' +
    ', "h:'#217#161'", "/a/b", "", "a", "#;"], "http://h:'#217#161'/a/b' +
    '?a##;"]]',
    '["parse", ["\u0000a.b-c+d://u@h/@a;p/b", "mailto", false], [["a.b-' +
    'c+d", "u@h", "/@a;p/b", "", "", ""], "a.b-c+d://u@h/@a;p/b"]]',
    '["parse", ["\tfile:g;x=1/../y?/../#:\u0000", "mailto", false], [["' +
    'file", "", "g;x=1/../y", "", "/../#:\u0000", ""], "file:g;x=1/../y' +
    '?/../#:\u0000"]]',
    '["parse", ["tel:///?#f#g", "http", true], [["tel", "", "/", "", ""' +
    ', "f#g"], "tel:/#f#g"]]',
    '["parse", ["x:;x?a=1#f", "mailto", true], [["x", "", ";x", "", "a=' +
    '1", "f"], "x:;x?a=1#f"]]',
    '["parse", ["svn+ssh:/a;p/b?x='#195#169'", "http", false], [["svn+s' +
    'sh", "", "/a;p/b", "", "x='#195#169'", ""], "svn+ssh:///a;p/b?x='#195 +
    #169'"]]',
    '["parse", ["\nsvn+ssh://[::ffff:1.2.3.4]/a b?/../#f#g\u001f", "", ' +
    'true], [["svn+ssh", "[::ffff:1.2.3.4]", "/a b", "", "/../", "f#g\u' +
    '001f"], "svn+ssh://[::ffff:1.2.3.4]/a b?/../#f#g\u001f"]]',
    '["parse", ["ftp://h: 80 ?/../#\u001f", "mailto", true], [["ftp", "' +
    'h: 80 ", "", "", "/../", "\u001f"], "ftp://h: 80 ?/../#\u001f"]]',
    '["parse", [" file://a'#204#129'.b??#;", "mailto", true], [["file",' +
    ' "a'#204#129'.b", "", "", "?", ";"], "file://a'#204#129'.b??#;"]]',
    '["parse", ["file://x#\u001f", "", false], [["file", "x", "#\u001f"' +
    ', "", "", ""], "file://x/#\u001f"]]',
    '["parse", ["HTTP://@h:/a;p/b?/../#f ", "mailto", false], [["http",' +
    ' "@h:", "/a;p/b", "", "/../#f ", ""], "http://@h:/a;p/b?/../#f "]]',
    '["parse", ["tel:/a/./b/?a##f#g\n", "", true], [["tel", "", "/a/./b' +
    '/", "", "a", "#f#g"], "tel:/a/./b/?a##f#g"]]',
    '["parse", ["tel://'#226#132#128'x/a;p;q??#a?b\t", "", true], {"err' +
    'or": "netloc '''#226#132#128'x'' contains invalid characters under' +
    ' NFKC normalization"}]',
    '["parse", ["sip://example.com.?/../# ", "mailto", true], [["sip", ' +
    '"example.com.", "", "", "/../", " "], "sip://example.com.?/../# "]' +
    ']',
    '["parse", ["file:/a/./b/?'#194#160'", "http", true], [["file", "",' +
    ' "/a/./b/", "", "'#194#160'", ""], "file:///a/./b/?'#194#160'"]]',
    '["parse", ["itms-services:///#f", "", true], [["itms-services", ""' +
    ', "/", "", "", "f"], "itms-services:///#f"]]',
    '["parse", ["HTTP:///?/../#f'#194#160'", "http", true], [["http", "' +
    '", "/", "", "/../", "f'#194#160'"], "http:///?/../#f'#194#160'"]]',
    '["parse", ["\u001fmailto://[1.2.3.4]/a/./]b/?a=1#f'#194#160'", "ma' +
    'ilto", true], {"error": "An IPv4 address cannot be in brackets"}]',
    '["parse", ["'#194#160'h_t://a'#204#129'.ba/b??#f\n", "", true], [[' +
    '"", "", "'#194#160'h_t://a'#204#129'.ba/b", "", "?", "f"], "'#194#160 +
    'h_t://a'#204#129'.ba/b??#f"]]',
    '["parse", ["\tHTTP://EXAMPLE.'#195#132';x?a##f#g ", "", true], [["' +
    'http", "EXAMPLE.'#195#132';x", "", "", "a", "#f#g "], "http://EXAM' +
    'PLE.'#195#132';x?a##f#g "]]',
    '["parse", ["https:/a/b?a=1#a?b", "", true], [["https", "", "/a/b",' +
    ' "", "a=1", "a?b"], "https:///a/b?a=1#a?b"]]',
    '["parse", ["\u001fsip://x??", "mailto", false], [["sip", "x", "", ' +
    '"", "?", ""], "sip://x??"]]',
    '["parse", ["file:?a=1&b=2;c\n", "", true], [["file", "", "", "", "' +
    'a=1&b=2;c", ""], "file://?a=1&b=2;c"]]',
    '["parse", ["'#194#160'h_t:/%7Ea#;", "", false], [["", "", "'#194#160 +
    'h_t:/%7Ea#", "", "", ""], "'#194#160'h_t:/%7Ea#"]]',
    '["parse", ["'#194#160'h_t:///\u0000#;\n", "http", true], [["http",' +
    ' "", "'#194#160'h_t:///\u0000", "", "", ";"], "http:'#194#160'h_t:' +
    '///\u0000#;"]]',
    '["parse", ["svn+ssh:../..? ", "http", false], [["svn+ssh", "", "..' +
    '/..", "", " ", ""], "svn+ssh:../..? "]]',
    '["parse", ["\nhttp:/a;p;q??", "", true], [["http", "", "/a", "p;q"' +
    ', "?", ""], "http:///a;p;q??"]]',
    '["parse", ["\tsvn+ssh:/a/b?a##; ", "", true], [["svn+ssh", "", "/a' +
    '/b", "", "a", "#; "], "svn+ssh:///a/b?a##; "]]',
    '["parse", ["file://[v.a]/a/../b?x='#195#169'#;\u001f", "", true], ' +
    '{"error": "IPvFuture address is invalid"}]',
    '["parse", ["\nHTTP:/a/../b?#f'#194#160'", "", false], [["http", ""' +
    ', "/a/../b", "", "#f'#194#160'", ""], "http:///a/../b?#f'#194#160'"' +
    ']]',
    '["parse", ["\u001f1a:/a/b?x='#195#169'#f", "mailto", true], [["mai' +
    'lto", "", "1a:/a/b", "", "x='#195#169'", "f"], "mailto:1a:/a/b?x='#195 +
    #169'#f"]]',
    '["parse", ["\ta.b-c+d://Us#er:pa:ss@Host.org:80/..??\u0000", "", t' +
    'rue], [["a.b-c+d", "Us", "", "", "", "er:pa:ss@Host.org:80/..??\u0' +
    '000"], "a.b-c+d://Us#er:pa:ss@Host.org:80/..??\u0000"]]',
    '["parse", ["h_t://[v1.Fe]...?#\n", "", false], [["", "", "h_t://[v' +
    '1.Fe]...", "", "#", ""], "h_t://[v1.Fe]...?#"]]',
    '["parse", ["'#194#160'h_t://example.com/a//b?x='#195#169'#a?b", "m' +
    'ailto", false], [["mailto", "", "'#194#160'h_t://example.com/a//b"' +
    ', "", "x='#195#169'#a?b", ""], "mailto:'#194#160'h_t://example.com' +
    '/a//b?x='#195#169'#a?b"]]',
    '["parse", ["h_t://[::1]/a/./b/#f#g\n", "", true], [["", "", "h_t:/' +
    '/[::1]/a/./b/", "", "", "f#g"], "h_t://[::1]/a/./b/#f#g"]]',
    '["parse", ["'#194#160'svn+ssh://'#226#169#180'/a//b# ", "http", tr' +
    'ue], [["http", "", "'#194#160'svn+ssh://'#226#169#180'/a//b", "", ' +
    '"", " "], "http:'#194#160'svn+ssh://'#226#169#180'/a//b# "]]',
    '["parse", ["svn+ssh://a'#204#129'.b#\n", "mailto", true], [["svn+s' +
    'sh", "a'#204#129'.b", "", "", "", ""], "svn+ssh://a'#204#129'.b"]]',
    '["parse", ["\nitms-services:;x??#;", "mailto", false], [["itms-ser' +
    'vices", "", ";x", "", "?#;", ""], "itms-services:;x??#;"]]',
    '["parse", ["ftp://%41.com:?#", "", true], [["ftp", "%41.com:", "",' +
    ' "", "", ""], "ftp://%41.com:"]]',
    '["parse", ["a.b-c+d://h:'';x?a=1&b=2;c#f#g", "mailto", true], [["a' +
    '.b-c+d", "h:'';x", "", "", "a=1&b=2;c", "f#g"], "a.b-c+d://h:'';x?' +
    'a=1&b=2;c#f#g"]]',
    '["parse", ["\u0000h_t://h:65535;x??#f\t", "mailto", true], [["mail' +
    'to", "", "h_t://h:65535;x", "", "?", "f"], "mailto:h_t://h:65535;x' +
    '??#f"]]',
    '["parse", ["\u0000tel:g;x=1/../y?#\n", "", false], [["tel", "", "g' +
    ';x=1/../y", "", "#", ""], "tel:g;x=1/../y?#"]]',
    '["parse", ["\u001fx://'#239#188#143'.com/a;p;q?a=1&b=2;c#f\t", "",' +
    ' false], {"error": "netloc '''#239#188#143'.com'' contains invalid' +
    ' characters under NFKC normalization"}]',
    '["parse", ["\u0000svn+ssh://h: 80/a/../b?a=1#f#g", "mailto", true]' +
    ', [["svn+ssh", "h: 80", "/a/../b", "", "a=1", "f#g"], "svn+ssh://h' +
    ': 80/a/../b?a=1#f#g"]]',
    '["parse", ["\u0000svn+ssh://[::1]:8080/a/../b'#194#160'", "mailto"' +
    ', true], [["svn+ssh", "[::1]:8080", "/a/../b'#194#160'", "", "", "' +
    '"], "svn+ssh://[::1]:8080/a/../b'#194#160'"]]',
    '["parse", ["tel://[::1]x/a/b?/../#;\n", "", true], {"error": "Inva' +
    'lid IPv6 URL"}]',
    '["parse", ["//[::1]x/a;p;q\u001f", "http", true], {"error": "Inval' +
    'id IPv6 URL"}]',
    '["parse", ["a.b-c+d:./g?a=1&b=2;c#f\t", "mailto", false], [["a.b-c' +
    '+d", "", "./g", "", "a=1&b=2;c#f", ""], "a.b-c+d:./g?a=1&b=2;c#f"]' +
    ']',
    '["parse", ["'#194#160'tel:/a/b?a=1&b=2;c#\u001f", "", true], [["",' +
    ' "", "'#194#160'tel:/a/b", "", "a=1&b=2;c", "\u001f"], "'#194#160't' +
    'el:/a/b?a=1&b=2;c#\u001f"]]',
    '["parse", ["itms-services:../..?/../#f", "mailto", true], [["itms-' +
    'services", "", "../..", "", "/../", "f"], "itms-services:../..?/..' +
    '/#f"]]',
    '["parse", ["fil:e://[::1]x/a b?#", "", true], [["fil", "", "e://[:' +
    ':1]x/a b", "", "", ""], "fil:e://[::1]x/a b"]]',
    '["parse", ["ftp://h: 80:??", "mailto", true], [["ftp", "h: 80:", "' +
    '", "", "?", ""], "ftp://h: 80:??"]]',
    '["parse", ["fil@e:/a//b?/../#a?b'#194#160'", "", true], [["", "", ' +
    '"fil@e:/a//b", "", "/../", "a?b'#194#160'"], "fil@e:/a//b?/../#a?b' +
    #194#160'"]]',
    '["parse", ["1a://x?# ", "", true], [["", "", "1a://x", "", "", " "' +
    '], "1a://x# "]]',
    '["parse", ["'#194#160'tel:/..?x='#195#169'", "", false], [["", "",' +
    ' "'#194#160'tel:/..", "", "x='#195#169'", ""], "'#194#160'tel:/..?' +
    'x='#195#169'"]]',
    '["parse", ["sip:/a/b?#f ", "http", false], [["sip", "", "/a/b", ""' +
    ', "#f ", ""], "sip:/a/b?#f "]]',
    '["parse", ["\nsvn+ssh://a@b@c:1/%7Ea#f#g", "mailto", true], [["svn' +
    '+ssh", "a@b@c:1", "/%7Ea", "", "", "f#g"], "svn+ssh://a@b@c:1/%7Ea' +
    '#f#g"]]',
    '["parse", ["http:#;\t", "", true], [["http", "", "", "", "", ";"],' +
    ' "http://#;"]]',
    '["parse", ["\n1a:a/b?#;", "", false], [["", "", "1a:a/b", "", "#;"' +
    ', ""], "1a:a/b?#;"]]',
    '["parse", ["\u0000svn+ssh:/a//b?/../ ", "mailto", true], [["svn+ss' +
    'h", "", "/a//b", "", "/../ ", ""], "svn+ssh:///a//b?/../ "]]',
    '["parse", ["itms-services:/a;p;q?a=1\n", "http", false], [["itms-s' +
    'ervices", "", "/a;p;q", "", "a=1", ""], "itms-services:///a;p;q?a=' +
    '1"]]',
    '["parse", ["1a:.?x='#195#169'\u001f", "", true], [["", "", "1a:.",' +
    ' "", "x='#195#169'\u001f", ""], "1a:.?x='#195#169'\u001f"]]',
    '["parse", ["\u0000file:;x#'#194#160'", "mailto", false], [["file",' +
    ' "", ";x#'#194#160'", "", "", ""], "file:;x#'#194#160'"]]',
    '["parse", ["\u0000svn+ssh://@h:/a//b#;\u0000", "mailto", true], [[' +
    '"svn+ssh", "@h:", "/a//b", "", "", ";\u0000"], "svn+ssh://@h:/a//b' +
    '#;\u0000"]]',
    '["parse", ["x://[vz.a]./g??#;", "", false], {"error": "Invalid IPv' +
    '6 URL"}]',
    '["parse", ["'#194#160'h_t://h'#239#188#160'i;x#f#g\t", "", true], ' +
    '[["", "", "'#194#160'h_t://h'#239#188#160'i", "x", "", "f#g"], "'#194 +
    #160'h_t://h'#239#188#160'i;x#f#g"]]',
    '["parse", ["//[::1]/a//b?a=1&b=2;c#;", "http", false], [["http", "' +
    '[::1]", "/a//b", "", "a=1&b=2;c#;", ""], "http://[::1]/a//b?a=1&b=' +
    '2;c#;"]]',
    '["parse", ["//[::1]x/a b??#f#g ", "", true], {"error": "Invalid IP' +
    'v6 URL"}]',
    '["parse", ["'#194#160'itms-services://[fe80::1%Eth0]:1///#", "http' +
    '", true], [["http", "", "'#194#160'itms-services://[fe80::1%Eth0]:' +
    '1///", "", "", ""], "http:'#194#160'itms-services://[fe80::1%Eth0]' +
    ':1///"]]',
    '["parse", ["HTTP:/a b?a=1&?b=2;c#;", "http", false], [["http", "",' +
    ' "/a b", "", "a=1&?b=2;c#;", ""], "http:///a b?a=1&?b=2;c#;"]]',
    '["parse", ["svn+ssh://[1.2.3.4]/a//b??", "mailto", true], {"error"' +
    ': "An IPv4 address cannot be in brackets"}]',
    '["parse", ["h_t:g:h?a=1&b=2;c#f\n", "", true], [["", "", "h_t:g:h"' +
    ', "", "a=1&b=2;c", "f"], "h_t:g:h?a=1&b=2;c#f"]]',
    '["parse", ["'#194#160'a.b-c+d:a/b?/../#f#g ", "mailto", true], [["' +
    'mailto", "", "'#194#160'a.b-c+d:a/b", "", "/../", "f#g "], "mailto' +
    ':'#194#160'a.b-c+d:a/b?/../#f#g "]]',
    '["parse", ["\u0000ftp:.?#", "http", true], [["ftp", "", ".", "", "' +
    '", ""], "ftp:."]]',
    '["parse", ["http://h:65535/a;p/b?a=1#a?b", "mailto", true], [["htt' +
    'p", "h:65535", "/a;p/b", "", "a=1", "a?b"], "http://h:65535/a;p/b?' +
    'a=1#a?b"]]',
    '["parse", [" tel://h:-1//x", "", true], [["tel", "h:-1", "//x", ""' +
    ', "", ""], "tel://h:-1//x"]]',
    '["parse", ["\u0000mailto://[v1.Fe]?a##a?b\n", "mailto", true], [["' +
    'mailto", "[v1.Fe]", "", "", "a", "#a?b"], "mailto://[v1.Fe]?a##a?b' +
    '"]]',
    '["parse", ["\nx://'#239#188#143'.com/a/b?#;\u0000", "", true], {"e' +
    'rror": "netloc '''#239#188#143'.com'' contains invalid characters ' +
    'under NFKC normalization"}]',
    '["parse", ["x://h:'#217#161'..#f#g\u0000\t", "", true], [["x", "h:' +
    #217#161'..", "", "", "", "f#g\u0000"], "x://h:'#217#161'..#f#g\u00' +
    '00"]]',
    '["parse", ["\u0000mailto:/a;p??", "", true], [["mailto", "", "/a;p' +
    '", "", "?", ""], "mailto:/a;p??"]]',
    '["parse", [" sip://h:-1g:h?#f", "", false], [["sip", "h:-1g:h", ""' +
    ', "", "#f", ""], "sip://h:-1g:h?#f"]]',
    '["parse", ["http:/?x='#195#169'#f#g\u0000", "http", true], [["http' +
    '", "", "/", "", "x='#195#169'", "f#g\u0000"], "http:///?x='#195#169 +
    '#f#g\u0000"]]',
    '["parse", [" HTTP:/\ta b#;\t", "mailto", true], [["http", "", "/a ' +
    'b", "", "", ";"], "http:///a b#;"]]',
    '["parse", ["'#194#160'x:;x?#'#194#160'", "", true], [["", "", "'#194 +
    #160'x:", "x", "", "'#194#160'"], "'#194#160'x:;x#'#194#160'"]]',
    '["parse", ["\u001fsvn+ssh::??\u0000", "mailto", true], [["svn+ssh"' +
    ', "", ":", "", "?\u0000", ""], "svn+ssh::??\u0000"]]',
    '["parse", [" tel:/a;p?#\u001f", "mailto", true], [["tel", "", "/a"' +
    ', "p", "", "\u001f"], "tel:/a;p#\u001f"]]',
    '["join", ["\tHTTP:.??#a?b", "\tsip:/'#195#169'?/../#", true], "\ts' +
    'ip:/'#195#169'?/../#"]',
    '["join", ["ftp:.?a=1&b=2;c#f#g", "\t1a:/a/b?#f\n", true], "ftp:1a:' +
    '/a/b#f"]',
    '["join", ["'#194#160'itms-services://[::1a/b?a##a?b", "\u0000svn+s' +
    'sh://::1];x?a##f\n", true], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u0000svn+ssh:#a?b", ".?a##f", true], "svn+ssh:///?a##f' +
    '"]',
    '["join", ["\u001fsvn+ssh:g:h%?a=1#a?b\t", "/%7Ea?a=1&b=2;c#", true' +
    '], "svn+ssh:///%7Ea?a=1&b=2;c"]',
    '["join", ["itms-services://h'#239#188#160'i/a//b?#a?b ", "h_t://h'#239 +
    #188#160'i//x?a=1&b=2;c", true], {"error": "netloc ''h'#239#188#160 +
    'i'' contains invalid characters under NFKC normalization"}]',
    '["join", ["sip://x?a=1\n", "./g?a=1&b=2;c", true], "./g?a=1&b=2;c"' +
    ']',
    '["join", ["\u0000tel://@h:?a##;", ";x?/../", true], ";x?/../"]',
    '["join", ["\n1a://u@h/..?a=1# ", "///?a##f#g", true], "/?a##f#g"]',
    '["join", ["x://'#226#169#180'/..??#f#g'#194#160'", "/a;p/b?a=1&b=2' +
    ';c", false], {"error": "netloc '''#226#169#180''' contains invalid' +
    ' characters under NFKC normalization"}]',
    '["join", ["\u001fsip:/a\t;p/b?x='#195#169'# ", "?/../#a?b", false]' +
    ', "?/../#a?b"]',
    '["join", ["\u001fx:/a;p/b?a=1&b=2;c#a?b\n", "/a;p/b?/../#f#g", tru' +
    'e], "/a;p/b?/../#f#g"]',
    '["join", ["'#194#160'https:/..?x='#195#169'#a?b", "/#f#g", true], ' +
    '"/#f#g"]',
    '["join", ["https:...?a=1&b=2;c#f\u0000", "g;x=1/../y#f", true], "h' +
    'ttps:y#f"]',
    '["join", ["a.b-c +d:/a/../b?a=1&b=2;c#;'#194#160'", "\u001fftp://h' +
    ':''?a=1&b=2;c", true], "\u001fftp://h:''?a=1&b=2;c"]',
    '["join", ["HTTP://[vz.a]:?x='#195#169'#; ", "a/b??#a?b", true], {"' +
    'error": "IPvFuture address is invalid"}]',
    '["join", ["\n//h:65536/%7Ea?/../\u0000", "/a//b?x='#195#169'", tru' +
    'e], "//h:65536/a//b?x='#195#169'"]',
    '["join", [" h_t:/..?x='#195#169'\u001f", "\u001fHTTP://:p@ha/b?a=1' +
    '\n", true], "\u001fHTTP://:p@ha/b?a=1\n"]',
    '["join", ["\nsvn+ssh://h: 8 0./g?/../#a?b ", "HTTP:/a/../b#a?b", t' +
    'rue], "HTTP:/a/../b#a?b"]',
    '["join", ["HTTP://h:'#217#161'?a##\u0000", "\t1a://[v1.Fe]/'#195#169 +
    '?a=1#;\u0000", true], "http://h:'#217#161'/1a:/[v1.Fe]/'#195#169'?' +
    'a=1#;\u0000"]',
    '["join", ["/%7Ea?x='#195#169'#a?b", "?x='#195#169'#;", false], "/%' +
    '7Ea?x='#195#169'#;"]',
    '["join", ["\u001ftel://h:''//x?a#\u0000", ";x?#", true], ";x?#"]',
    '["join", ["itms-services://x ", "/'#195#169'?a##;", true], "/'#195 +
    #169'?a##;"]',
    '["join", ["\u0000file:./g?\u001f", "\u0000HTTP://b'#195#188'cher.d' +
    'e/a b?\u001f", true], "\u0000HTTP://b'#195#188'cher.de/a b?\u001f"' +
    ']',
    '["join", ["'#194#160'mailto:/a//b?#f#g\u001f", ":#", false], "'#194 +
    #160'mailto:/a/:#"]',
    '["join", ["'#194#160'1a://h:99999999999999999999/a b??#a?b ", "/a;' +
    'p?", true], "/a;p"]',
    '["join", ["'#194#160'ftp:.?#", "/a/./b/?a=1#;", false], "/a/b/?a=1' +
    '#;"]',
    '["join", ["ft\tp://h\\x/a/b?a##f#g\n", "'#194#160';a.b-c+d:/a/b??#' +
    'f", true], "ftp://h\\x/a/'#194#160';a.b-c+d:/a/b??#f"]',
    '["join", ["https://[::1]xg;x=1/../y?#a?b\u001f", "//x#a?b", true],' +
    ' {"error": "Invalid IPv6 URL"}]',
    '["join", ["file:/a;p;q??#f#g\u0000", "ftp:/a//b#\tf#g ", true], "f' +
    'tp:/a//b#\tf#g "]',
    '["join", ["h_t:../..?a=1&b=2;c#f#g\u001f", "/a;p?/../#a?b", true],' +
    ' "/a;p?/../#a?b"]',
    '["join", ["\n/a//b??#a?b'#194#160'", "g:h?#f", false], "g:h?#f"]',
    '["join", ["\tsip://'#226#169#180'/#\n", "g;x=1/../y?/../#f#g", tru' +
    'e], {"error": "netloc '''#226#169#180''' contains invalid characte' +
    'rs under NFKC normalization"}]',
    '["join", ["'#194#160'mailto:.??#\n", "/a/../b?x='#195#169'#;", fal' +
    'se], "/b?x='#195#169'#;"]',
    '["join", ["\na.b-c+d:/'#195#169'?a=1#a?b ", "g;x=1/../y?a=1#f#g", ' +
    'true], "g;x=1/../y?a=1#f#g"]',
    '["join", ["\u001fHTTP:/a/b?/../#f\u0000", "g;x=1/../y??#f#g", fals' +
    'e], "http:///a/y??#f#g"]',
    '["join", ["x:///a;p;q?/../# ", "/a/../b?/../#f", true], "/a/../b?/' +
    '../#f"]',
    '["join", [" x:g;x=1/../y?a=1#f\u001f", "\u0000h_t:...?a##a?b\u0000' +
    '", true], "\u0000h_t:...?a##a?b\u0000"]',
    '["join", [" 1a:;x#a?b", "a/b?/../", true], "a/b?/../"]',
    '["join", [" http:///??#;\n", "g:h?#f#g", true], "g:h?#f#g"]',
    '["join", ["\nsip::?/../#a?b", "http:/a/./b/?a#", true], "http:/a/.' +
    '/b/?a#"]',
    '["join", ["itms-services:/a;p/b#f\u0000", "g:h?a=1#", true], "g:h?' +
    'a=1#"]',
    '["join", ["mail[to:/a//b?a=1&b=2;c#'#194#160'", "svn+ssh:/? ", fal' +
    'se], "svn+ssh:/? "]',
    '["join", ["\u0000itms-services:/#f", "/..?a#", true], "/..?a#"]',
    '["join", ["1a://h:65535../..#a?b\u001f", "\t//h\\x/%7Ea?a##f\t", t' +
    'rue], "//h\\x/%7Ea?a##f"]',
    '["join", ["HTTP:g:h?#;\n", " file://h:99999999999999999999/a/./b/?' +
    'a=1#", true], " file://h:99999999999999999999/a/./b/?a=1#"]',
    '["join", ["h_t:/a//b#;", "/a;p#a?b", true], "/a;p#a?b"]',
    '["join", ["http://h:-1/..# ", "/a/b?/../#f", false], "http://h:-1/' +
    'a/b?/../#f"]',
    '["join", [" ftp://a@b@c:1///??#f\u001f", ":?/../", true], "ftp://a' +
    '@b@c:1/:?/../"]',
    '["join", ["\nsvn+ssh://%41.com:?#f#g\n", ":?a=1&b=2;c#", false], "' +
    'svn+ssh://%41.com:/:?a=1&b=2;c#"]',
    '["join", ["\t//[::1]xg:h?x='#195#169'#a?b\u001f", "/a;p?a##a?b", t' +
    'rue], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u0000sip://'#226#129#136'a/b??#a?b", "...?/../#", fals' +
    'e], {"error": "netloc '''#226#129#136'a'' contains invalid charact' +
    'ers under NFKC normalization"}]',
    '["join", ["https:/a//b??\t", "./g#f", false], "https:///a/g#f"]',
    '["join", ["svn+ssh:/a//b?a=1&b=2;c", ":??", true], "svn+ssh:///a/:' +
    '??"]',
    '["join", ["mailto://[::1]x:?a=1#f", ";x?a##", true], {"error": "In' +
    'valid IPv6 URL"}]',
    '["join", ["http://h:''a/b?x='#195#169'\n", "/a b?a=1#a?b", true], ' +
    '"http://h:''a/a b?a=1#a?b"]',
    '["join", ["//[vz.a]//x?/../#a?b", "/a b?/../#f", false], {"error":' +
    ' "IPvFuture address is invalid"}]',
    '["join", ["ftp:./g?a=1#f", "\na.b-c+d:#f#g", true], "\na.b-c+d:#f#' +
    'g"]',
    '["join", ["\u0000http:.?a##", "/a//b?x='#195#169'#f", true], "http' +
    ':///a//b?x='#195#169'#f"]',
    '["join", ["//a'#204#129'.bg;x=1/../y??#f'#194#160'", "\na.b-c+d://' +
    'h:65535g;x=1/../y?a=1#;\n", true], "\na.b-c+d://h:65535g;x=1/../y?' +
    'a=1#;\n"]',
    '["join", ["HTTP:...?a=1", " ftp://x?#\u001f", true], " ftp://x?#\u' +
    '001f"]',
    '["join", ["\tfile:a/b?x='#195#169'#'#194#160'", "g:h?a##a?b", fals' +
    'e], "g:h?a##a?b"]',
    '["join", ["itms-services:?a=1&b=2;c\t", "?x='#195#169'#f", true], ' +
    '"?x='#195#169'#f"]',
    '["join", ["a.b-c+d:/?a=1#\n", "\n1a://a'#204#129'.b?a=1&b=2;c#a?b"' +
    ', true], "\n1a://a'#204#129'.b?a=1&b=2;c#a?b"]',
    '["join", ["\u001fhttps://[g::];;x?/../#a?b\u0000", "\thttps:/a/./b' +
    '/?x='#195#169'#f", false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u001fsip://x?x='#195#169#194#160'", "\u001f1a:.?a=1#",' +
    ' true], "\u001f1a:.?a=1#"]',
    '["join", ["\u0000h_t://h: 80../..?x='#195#169'#f#g\u001f", ";x?x='#195 +
    #169'#f", true], "h_t:/h: 80../;x?x='#195#169'#f"]',
    '["join", ["'#194#160'file:/a;p?a##\t", "\u001f1a://::1]/a;p/b?a#",' +
    ' true], "'#194#160'file:/1a:/::1]/a;p/b?a"]',
    '["join", ["a.b-c+d://u@h;x??#\t\u0000", "./g?/../#a?b", true], "./' +
    'g?/../#a?b"]',
    '["join", ["https::?a##f#g ", "sip:/a/b#; ", true], "sip:/a/b#; "]',
    '["join", ["http://'#226#129#136'/%7Ea?x='#195#169'#f#g", "..?a##f"' +
    ', true], {"error": "netloc '''#226#129#136''' contains invalid cha' +
    'racters under NFKC normalization"}]',
    '["join", ["h_t:g;x=1/../y?#f", "/a;p/b?#f#g", true], "/a;p/b#f#g"]',
    '["join", ["a.b-c+d://EXAMPLE.'#195#132'/a/../b??", "\u0000sip://[v' +
    '.a].#;a?b", false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["HTTP:]//h:65536/a b#f#g\u0000", "/a/b?x='#195#169'#;", ' +
    'true], "http:///a/b?x='#195#169'#;"]',
    '["join", ["x:///a/b?a=1#a?b\t", "/a/./b/?#;", true], "/a/./b/?#;"]',
    '["join", ["https:a/b?a=1&b=2;c#f", "/?a##", true], "https:///?a##"' +
    ']',
    '["join", [" a.b-c+d:/a;p?a##", "a/b?", true], "a/b?"]',
    '["join", ["'#194#160'1a://'#226#132#128'x..#;'#194#160'", ".#f", t' +
    'rue], "'#194#160'1a:/#f"]',
    '["join", ["x:...#f", "\u001fh_t://h:'#217#161'/'#195#169'??\n", tr' +
    'ue], "\u001fh_t://h:'#217#161'/'#195#169'??\n"]',
    '["join", ["HTTP://[::1]:8080/a b?#a?b\u001f", ":?a=1#", false], "h' +
    'ttp://[::1]:8080/:?a=1#"]',
    '["join", ["\u001fh_t:g:h?#;\u0000", " file:/a/../b?#]a?b'#194#160'"' +
    ', true], " file:/a/../b?#]a?b'#194#160'"]',
    '["join", ["\nmailto://a[::1].?a##f#g", "g;x=1/../y?a#", true], {"e' +
    'rror": "Invalid IPv6 URL"}]',
    '["join", ["itms-services://[v1.Fe];x??#f ", ";x?a##f", true], {"er' +
    'ror": "Invalid IPv6 URL"}]',
    '["join", ["a.b-c+d:/%7Ea?a##f", "/a//b?a=1&b=2;c#", false], "/a//b' +
    '?a=1&b=2;c#"]',
    '["join", ["\na.b-c+d://a@b@c:1/'#195#169'?a=1#;", "\u001fmailto:/a' +
    ';p?a=1#f\t", false], "\u001fmailto:/a;p?a=1#f\t"]',
    '["join", [" file://u@h/a;p/b?/../#\u001f", "/?a##a?b", true], "fil' +
    'e://u@h/?a##a?b"]',
    '["join", ["'#194#160'HTTP://x?a=1&b=2;c#a?b\u001f", " x://[::1]?a#' +
    '#f#g\u001f", true], " x://[::1]?a##f#g\u001f"]',
    '["join", ["\u0000//a[::1]?a=1&b=2;c#;", "/?x='#195#169'#f", false]' +
    ', {"error": "Invalid IPv6 URL"}]',
    '["join", [" ftp://b'#195#188'cher.de.\t?\n", ".?/../#a?b", true], ' +
    '"ftp://b'#195#188'cher.de./?/../#a?b"]',
    '["join", ["\nHTTP://::1]/a/b?x='#195#169'#;\n", "\th_t://h:'#217#161 +
    ':?a##a?b\n", false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\n//[];x?/../\n", "/a/b?#;", true], {"error": "Invalid ' +
    'IPv6 URL"}]',
    '["join", ["tel:a/b?a=1#a?b", "../..?a=1#f#g", true], "../..?a=1#f#' +
    'g"]',
    '["join", ["1a:.?/../#f\n", " a.b-c+d:/%7Ea\n", true], " a.b-c+d:/%' +
    '7Ea\n"]',
    '["join", ["\tfile:a/b?#\u0000", "\t\rftp:/%7Ea#\t", true], "\t\rft' +
    'p:/%7Ea#\t"]',
    '["join", [" file:.\u0000", ".?x='#195#169'#f", true], "file:///?x=' +
    #195#169'#f"]',
    '["join", ["ftp:...?x='#195#169'#", " http::?a=1&b=2;c#a?b", true],' +
    ' " http::?a=1&b=2;c#a?b"]',
    '["join", ["tel://h:''/..?a=1#;\u0000", "\u0000sip://'#239#188#143'.' +
    'com/%7Ea?a##f", true], {"error": "netloc '''#239#188#143'.com'' co' +
    'ntains invalid characters under NFKC normalization"}]',
    '["join", ["\u0000svn+ssh:g:h?/../#a?b ", "1a://@h:?x='#195#169'#f#' +
    'g ", true], "svn+ssh:1a:/@h:?x='#195#169'#f#g "]',
    '["join", ["\thttp:...??#\u001f", "/a b?a=1#", true], "http:///a b?' +
    'a=1"]',
    '["join", ["http:/..?\n", ":?x='#195#169'#", true], "http:///:?x='#195 +
    #169'"]',
    '["join", ["h_t://h:''/a;p?a=1&b=2;c#f#g\u001f", ".?a=1&b=2;c#f#g",' +
    ' true], "h_t:/h:''/?a=1&b=2;c#f#g"]',
    '["join", ["ftp:..#f#g\u001f", "/'#195#169'?a##;", true], "ftp:///'#195 +
    #169'?a##;"]',
    '["join", ["\nHTTP:g:h??#a?b\u0000", "/a//b?a#", true], "http:///a/' +
    '/b?a"]',
    '["join", ["\nsip:/a;p/b#f#g\t", "///?a##f", true], "///?a##f"]',
    '["join", ["\u001fHTTP://example.com/a;p?#\t", "..?", true], "http:' +
    '//example.com/"]',
    '["join", ["\u0000tel://[::1]:8080/a/../b#f ", "..??#f#g", true], "' +
    '..??#f#g"]',
    '["join", ["\u0000//'#226#129#136'/?#a?b\u001f", "/%7Ea?x='#195#169 +
    '#f#g", false], {"error": "netloc '''#226#129#136''' contains inval' +
    'id characters under NFKC normalization"}]',
    '["join", ["tel://[::ffff:1.2.3.4]/a;p/b??#f\u0000", "..?a=1#", fal' +
    'se], "..?a=1#"]',
    '["join", ["\nsip/:a/b?#a?b'#194#160'", "/a/b?/../#f#g", false], "/' +
    'a/b?/../#f#g"]',
    '["join", ["\u001fa.b-c+d://[::1/..#f#g\u001f", "/a;p;q?a#", true],' +
    ' {"error": "Invalid IPv6 URL"}]',
    '["join", ["HTTP:g:h?/../#a?b\n", ".??#f", true], "http:///??#f"]',
    '["join", ["\u0000itms-services:.??#a?b\n", ":?a=1&b=2;c#a?b", true' +
    '], ":?a=1&b=2;c#a?b"]',
    '["join", ["h_t://u@h...?a=1#f#g\u001f", "'#194#160'HTTP://a'#204#129 +
    '.b/a;p/[b#f#g\t", true], "h_t:/'#194#160'HTTP:/a'#204#129'.b/a;p/[' +
    'b#f#g"]',
    '["join", ["'#194#160'x://x?x='#195#169'", "\u0000svn+ssh:/a//b?a=1' +
    '#;", true], "\u0000svn+ssh:/a//b?a=1#;"]',
    '["join", ["ftp:/a;p/b?a=1#f#g\n", "itms-services:...\u0000?#f'#194 +
    #160'", true], "itms-services:...\u0000?#f'#194#160'"]',
    '["join", [" tel:..%.#f\u0000", "http:;x?# ", true], "http:;x?# "]',
    '["join", ["h_t://h'#239#188#160'i/%7Ea?a=1#a?b'#194#160'", "file:.' +
    '.?a=1&b=2;c#a?b", true], "file:..?a=1&b=2;c#a?b"]',
    '["join", ["http://]h:'#217#161':?a##;\u0000", ";x?a##", true], {"e' +
    'rror": "Invalid IPv6 URL"}]',
    '["join", ["\thttp:/a;p;q??#", " tel:...?/.\r./#f'#194#160'", true]' +
    ', " tel:...?/.\r./#f'#194#160'"]',
    '["join", [" HTTP:/a/../b?a=1#a?b ", " file:/'#195#169'?a=1#;", tru' +
    'e], " file:/'#195#169'?a=1#;"]',
    '["join", ["sip:/a/b#;\u0000", "..#f#g", false], "..#f#g"]',
    '["join", ["\thttp:/a//b#;\n", ".?a##a?b", false], "http:///a/?a##a' +
    '?b"]',
    '["join", ["svn+ssh://[]...??#a?b\n", ";x?/../#f", false], {"error"' +
    ': "Invalid IPv6 URL"}]',
    '["join", ["1a:/a b??#", "a/b?a##f", true], "1a:/a/b?a##f"]',
    '["join", ["\nhttps:///?a=1&b=2;c#f#g\t", "HTTP://[fe80::1%Eth0]:1.' +
    '.?x='#195#169'#f#g'#194#160'", false], "HTTP://[fe80::1%Eth0]:1..?' +
    'x='#195#169'#f#g'#194#160'"]',
    '["join", ["\u0000x://[fe80::1%Eth0]:1/a/b?a=1&b=2;c# ", "/a/../b?/' +
    '../#f#g", false], "/a/../b?/../#f#g"]',
    '["join", [" HTTP://h:'#217#161'.#f ", "\na.b-c+d://[::ffff:1.2.3.4' +
    ']/a/./b/?a#\u001f", true], "\na.b-c+d://[::ffff:1.2.3.4]/a/./b/?a#' +
    '\u001f"]',
    '["join", [" HTTP://h:-1g;x=1/../y?a=1&b=2;c'#194#160'", ".??#a?b",' +
    ' true], "http://h:-1g;x=1/??#a?b"]',
    '["join", ["sip://a'#204#129'.b;x#f#g\t", "\u001f/a/b??#'#194#160'"' +
    ', false], "\u001f/a/b??#'#194#160'"]',
    '["join", ["\nhttps:...#a?b ", "\tsip://[::1]x/?a##f#g\t", false], ' +
    '{"error": "Invalid IPv6 URL"}]',
    '["join", ["\u001fhttps:/a;p/b?? ", ":?", true], "https:///a;p/:"]',
    '["join", ["\nhttp://%41.com/a;p?? ", "\u0000t\rel:///?x='#195#169'#' +
    ' ", false], "\u0000t\rel:///?x='#195#169'# "]',
    '["join", ["tel:/a/./b/?#f#g'#194#160'", "/?a=1&b=2;c#f#g", false],' +
    ' "/?a=1&b=2;c#f#g"]',
    '["join", ["HTTP:/a/b#]", ":?a=1", true], "http:///a/:?a=1"]',
    '["join", ["https:/a;p;q??", "...?a=1", true], "https:///...?a=1"]',
    '["join", ["mailto://[]./g", "1a://x?a#", true], {"error": "Invalid' +
    ' IPv6 URL"}]',
    '["join", ["\u001f//h:65536/a;p;q??#f#g'#194#160'", "...?a##;\n", t' +
    'rue], "//h:65536/...?a##;"]',
    '["join", ["'#194#160'h_t:/'#195#169'?/../#f", "?/../#", false], "'#194 +
    #160'h_t:/'#195#169'?/../#"]',
    '["join", ["HTTP:g:h?a=1&b=2;c#f#g\u0000", "/'#195#169'?a=1#f#g", t' +
    'rue], "http:///'#195#169'?a=1#f#g"]',
    '["join", ["sip://[fe80::1%Eth0]:1///??#f#g ", "//x#f#g", false], "' +
    '//x#f#g"]',
    '["join", ["../..?a=1", "??", true], "../..??"]',
    '["join", [" HTTP://[::1]:8080/a;p/b?a=1#", "/?", true], "http://[:' +
    ':1]:8080/"]',
    '["join", ["\u001f1a:?a##f", "?/../#;", true], "1a:?/../#;"]',
    '["join", ["\u0000x://h:0x1/a/b?a#\u001f", "\u0000file://h:''/?#f",' +
    ' true], "\u0000file://h:''/?#f"]',
    '["join", ["\u001fsip://'#239#188#143'.com/a;p;q?/../#f", "g:h?x='#195 +
    #169'#;", false], {"error": "netloc '''#239#188#143'.com'' contains' +
    ' invalid characters under NFKC normalization"}]',
    '["join", ["\nx://h:65535g;x=1/../y?a=1&b=2;c#a?b ", "../..?a=1#;",' +
    ' false], "../..?a=1#;"]',
    '["join", [" mailto://h:-1#a?b", "g:h?a=1#a?b", true], "g:h?a=1#a?b' +
    '"]',
    '["join", ["\u001fsip://h:'#217#161'../..?]a##f", "'#194#160'mailto' +
    '://h:99999999999999999999///#", true], "'#194#160'mailto://h:99999' +
    '999999999999999///#"]',
    '["join", ["\ttel:.?x='#195#169'# ", "...?a##f#g", true], "...?a##f' +
    '#g"]',
    '["join", ["tel:...?a=1#a?b", "'#194#160'//b'#195#188'cher.de./g#f#' +
    'g\n", false], "'#194#160'//b'#195#188'cher.de./g#f#g\n"]',
    '["join", ["\u0000itms-services:/a/../b", "?#f", true], "?#f"]',
    '["join", ["\u001f1a://EXAMPLE.'#195#132'/%7Ea?#\n", "../..?a=1#f",' +
    ' true], "/?a=1#f"]',
    '["join", ["\u001fx:/a//b?x='#195#169'\n", "/a;p;q?", false], "/a;p' +
    ';q?"]',
    '["join", ["\nh_t://a@b@c:1/'#195#169'?a#", ".#", true], "h_t:/a@b@' +
    'c:1/"]',
    '["join", ["https:/a;p/b#f\u001f", "/??", true], "https:///??"]',
    '["join", ["'#194#160'tel:?/../#", "https:/'#195#169'?a=1#f'#194#160 +
    '", true], "https:/'#195#169'?a=1#f'#194#160'"]',
    '["join", ["'#194#160'mailto://%41.com..#a?b", "\nhttp:/\t/[::1]:80' +
    '80/a;p/b?\u0000", true], "\nhttp:/\t/[::1]:8080/a;p/b?\u0000"]',
    '["join", ["\u001fx:/..#\t", "/a/./b/?a=1", true], "/a/./b/?a=1"]',
    '["join", ["file://[::1%]../..?a##f#g", " h_t:/?a=1#f'#194#160'", t' +
    'rue], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\nmailto://x?a=1#f#g\u0000", "'#194#160'file:/a;p;q?a=1' +
    '&b=2;c#f\u0000", false], "'#194#160'file:/a;p;q?a=1&b=2;c#f\u0000"' +
    ']',
    '["join", ["\nh_t:/??#f#g\u0000", "\u0000itms-services:/a;p;q?#f#g"' +
    ', true], "\u0000itms-services:/a;p;q?#f#g"]',
    '["join", ["http:/?#", "/a;p/b?a=1#a?b", true], "http:///a;p/b?a=1#' +
    'a?b"]',
    '["join", ["\u001fHTTP://[::1g:h?a##;", "/a;p/b?a=1&b=2;c#;", true]' +
    ', {"error": "Invalid IPv6 URL"}]',
    '["join", ["'#194#160'sip://['#239#188#143'.com../..??#f\u0000", "g' +
    ';x=1/../y?a#", true], "'#194#160'sip:/['#239#188#143'.com../y?a"]',
    '["join", ["\tftp:///?a=1#a?b", "HTTP::?#;", true], "HTTP::?#;"]',
    '["join", ["'#194#160'HTTP://h:-1../..??#a?b\u001f", " file://h:''/' +
    'a;p;q?a=1&b=2;c#", true], " file://h:''/a;p;q?a=1&b=2;c#"]',
    '["join", ["1a:..?x='#195#169'#f#g\u0000", ":?a=1&b=2;c#", true], "' +
    ':?a=1&b=2;c"]',
    '["join", [" sip://h: 80/a;p?/../#; ", "/a/../b?a=1&b=2;c#a?b", tru' +
    'e], "/a/../b?a=1&b=2;c#a?b"]',
    '["join", ["\u0000h_t://'#226#129#136'a/b?/../#f#g ", " https://h:6' +
    '5536g;x=1/../y?a=1#;'#194#160'", true], " https://h:65536g;x=1/../' +
    'y?a=1#;'#194#160'"]',
    '["join", ["\ttel://::1]/a;p/b?#a?b\u001f", "/a;p;q?a#", true], {"e' +
    'rror": "Invalid IPv6 URL"}]',
    '["join", ["svn+ssh:...??#f#g\u0000", "/a;p/b?a##", true], "svn+ssh' +
    ':///a;p/b?a##"]',
    '["join", [" x:/a;p?#", "/a//b?a=1&b=2;c#", false], "/a//b?a=1&b=2;' +
    'c#"]',
    '["join", ["'#194#160'file::??#f", "///?/../#;", true], "/?/../#;"]',
    '["join", ["tel:/@'#195#169'?/../#a?b\t", " x:///??", false], " x:/' +
    '//??"]',
    '["join", ["\nhttps://h:''/a;p?a##f#g", "h_t://[::1%]/a b?#f#g\n", ' +
    'false], "https://h:''/h_t:/[::1%]/a b?#f#g"]',
    '["join", [" a.b-c+d:/a;p;q?a=1&b=2;c#\n", "/a;p/b?x='#195#169'#;",' +
    ' true], "/a;p/b?x='#195#169'#;"]',
    '["join", ["itms-services://::1]#f\t", "\nftp://User:pa:ss@Host.org' +
    ':80/a/./b/#f\u0000", false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["svn+ssh://..??\n", "/a;p/b?a##f#g", true], "svn+ssh://.' +
    './a;p/b?a##f#g"]',
    '["join", ["sip://[::ffff:1.2.3.4]/a;p?/../#f#g", "..??#f", true], ' +
    '"..??#f"]',
    '["join", [" h_t:..?a=1#", "/a;p#f#g", true], "/a;p#f#g"]',
    '["join", [" itms-services:/a/../b?x='#195#169'#f#g\u001f", "/a//b?' +
    'x='#195#169'#", true], "/a//b?x='#195#169'#"]',
    '["join", [" svn+ssh::?a=1#;", "/a/b?a=1#", true], "svn+ssh:///a/b?' +
    'a=1"]',
    '["join", ["http:... #;", "/a/b?#f", true], "http:///a/b#f"]',
    '["join", ["\nftp:/a;p;q?a##a?b", "./g?a=1&b=2;c#f#g", false], "ftp' +
    ':///g?a=1&b=2;c#f#g"]',
    '["join", ["a.b-c+d://[fe80::1%Eth0]:1./g??#", "/a b?#a?b", true], ' +
    '"/a b?#a?b"]',
    '["join", [" h_t:g:h?a=1#'#194#160'", "./g?/../#", false], "g?/../#' +
    '"]',
    '["join", ["a.b-c+d:g:h?a=1\n", "svn+ssh:../..?/../#\t", true], "sv' +
    'n+ssh:../..?/../#\t"]',
    '["join", ["\nfile:/%7Ea?a=1&b=2;c#f#g\u0000", "./g?#;", false], "f' +
    'ile:///g?#;"]',
    '["join", [" sip://[g::]/a[ b", "\nfile:?a=1#", true], {"error": "''' +
    'g::'' does not appear to be an IPv4 or IPv6 address"}]',
    '["join", [" https://'#226#132#128'x:?a##f#g", "a.b-c+d://x?a##f ",' +
    ' true], {"error": "netloc '''#226#132#128'x:'' contains invalid ch' +
    'aracters under NFKC normalization"}]',
    '["join", ["\nhttps:a/b?a##a?b\n", "/?a#", true], "https:///?a"]',
    '["join", ["'#194#160'1a:...?a=1#\t", "\u0000sip://[::1%]/a/../b?#\' +
    'u0000", true], {"error": "''::1%'' does not appear to be an IPv4 o' +
    'r IPv6 address"}]',
    '["join", ["x://h'#239#188#160'i/%7Ea?a=1#f", "/'#195#169'?a=1", tr' +
    'ue], {"error": "netloc ''h'#239#188#160'i'' contains invalid chara' +
    'cters under NFKC normalization"}]',
    '["join", ["\u001fftp:/?a=1", "ftp:../..?/../#;\u0000", true], "ftp' +
    ':///?/../#;\u0000"]',
    '["join", ["1a://h:''a/b?a##f", "1a://u@h./g?/../#'#194#160'", true' +
    '], "1a:/h:''a/1a:/u@h./g?/../#'#194#160'"]',
    '["join", ["\u001f/%7Ea?/../#a?b\t", "1a:g;x=1/../y?#f#g'#194#160'"' +
    ', true], "/y#f#g'#194#160'"]',
    '["join", ["\u001ffi[le:///?x='#195#169' ", "/?a##a?b", true], "/?a' +
    '##a?b"]',
    '["join", ["1a://[::1]..?/../#a?b", "g;x=1/../y?x='#195#169'#", tru' +
    'e], "1a:/y?x='#195#169'"]',
    '["join", ["\nHTTP:/a;p;q?x='#195#169'#\u0000", ".?/../#", true], "' +
    'http:///?/../"]',
    '["join", ["itms-services::#f\t", "\u001fx:g:h?a=1", true], "\u001f' +
    'x:g:h?a=1"]',
    '["join", ["'#194#160'HTTP://h:65535g:h??#f\u001f", "http://[v.a]:?' +
    'a=1#;\t", true], {"error": "IPvFuture address is invalid"}]',
    '["join", ["\u0000svn+ssh://'#226#169#180'g;x=1/../y?a=1#\n", ";x??' +
    '#", false], {"error": "netloc '''#226#169#180'g;x=1'' contains inv' +
    'alid characters under NFKC normalization"}]',
    '["join", ["..??#f", " tel://[1.2.3.4]/a;p/b?? ", true], {"error": ' +
    '"An IPv4 address cannot be in brackets"}]',
    '["join", ["\nftp:;x?#\u0000", "/a;p?#", true], "ftp:///a;p"]',
    '["join", ["a.b-c+d:/a b?#;'#194#160'", "/%7Ea??", true], "/%7Ea??"' +
    ']',
    '["join", ["\nsvn+ssh:/'#195#169'?a=1&b=2;c", "/a b?/../#a?b", true' +
    '], "svn+ssh:///a b?/../#a?b"]',
    '["join", ["\ntel://[vz.a]/a//b?a=1#a?b", "///?x='#195#169'", false' +
    '], {"error": "IPvFuture address is invalid"}]',
    '["join", ["'#194#160'//[1.2.3.4]/a//b#/;\u0000", "/a//b??", false]' +
    ', "/a//b??"]',
    '["join", ["h_t:g;x=1/../y#a?b", "/a//b?a=1&b=2;c#a?b", false], "/a' +
    '//b?a=1&b=2;c#a?b"]',
    '["join", ["a.b-c+d://a@b@c:1g:h#a?b", ";x?x='#195#169'#f", true], ' +
    '";x?x='#195#169'#f"]',
    '["join", ["\th_t://'#226#169#180'/a;p#??#f'#194#160'", "../..?/../' +
    '#a?b", true], "/?/../#a?b"]',
    '["join", ["\nftp://[1.2.3.4]/a;p/b?a=1#;", "\tsip://[v.a]/??#;\u00' +
    '1f", true], {"error": "An IPv4 address cannot be in brackets"}]',
    '["join", ["\u0000a.b-c+?d://:p@h../..#\t", "'#194#160'a.b-c+d://::' +
    '1]/a/../?b#a?b\n", true], "'#194#160'a.b-c+d:/::1]/?b#a?b"]',
    '["join", ["\tx:.?#'#194#160'", "http:/..#;'#194#160'", true], "htt' +
    'p:/..#;'#194#160'"]',
    '["join", ["\nx://h:99999999999999999999:?a##", "//x?a##", false], ' +
    '"//x?a##"]',
    '["join", ["\u001fHTTP://'#226#129#136'/'#195#169'#[a?b\n", "/a;p;q' +
    '?a##f#g", true], {"error": "netloc '''#226#129#136''' contains inv' +
    'alid characters under NFKC normalization"}]',
    '["join", ["\tftp:///a;p;q?#a?b", "/?x='#195#169'#a?b", false], "ft' +
    'p:///?x='#195#169'#a?b"]',
    '["join", ["\u001f1a:/a//b?x=#'#195#169'#'#194#160'", "/??#a?b", tr' +
    'ue], "/??#a?b"]',
    '["join", ["\tx://%41.c@om//x?a=1&b=2;c# ", "sip:/a b?#f#g ", true]' +
    ', "sip:/a b?#f#g "]',
    '["join", ["svn+ssh://h:'#217#161'/a;p/b??#f#g", "/?/../#", true], ' +
    '"svn+ssh://h:'#217#161'/?/../"]',
    '["join", ["'#194#160'file://[::1..#f#g'#194#160'", "/a b?a=1&b=2;c' +
    '#;", true], "/a b?a=1&b=2;c#;"]',
    '["join", ["h_t://h:''//x?/../", "/a/./b/?a=1&b=2;c", true], "/a/b/' +
    '?a=1&b=2;c"]',
    '["join", ["\u0000mailto:@/a b?a=1&b=2;c#a?b", "1a:/a;p;q#a?b'#194#160 +
    '", true], "1a:/a;p;q#a?b'#194#160'"]',
    '["join", ["'#194#160'HTTP:a/b#;", "///#;", true], "/#;"]',
    '["join", ["\u0000itms-services:/'#195#169'?#\u0000", ";x?/../#f#g"' +
    ', true], ";x?/../#f#g"]',
    '["join", ["1a:/'#195#169'?#;\u001f", "tel://h:'#217#161'../..#a?b'#194 +
    #160'", true], "tel://h:'#217#161'../..#a?b'#194#160'"]',
    '["join", ["x://:p@h//x?#f\u0000", "/a/../b?/../#;", true], "/a/../' +
    'b?/../#;"]',
    '["join", ["\tfile:///..#f", "///?a##;", true], "file:///?a##;"]',
    '["join", ["svn+ssh:/a;p?a=1#f\u001f", "mailto://%41.com///?a=1&b=2' +
    ';c", true], "mailto://%41.com///?a=1&b=2;c"]',
    '["join", ["\ttel://::1];x?a=1&b=2;c#a?b# ", ";x?a=1&b=2;c", false]' +
    ', {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u001f/a;p;q?x='#195#169'#\u0000", "./g?a#", false], "/' +
    'g?a#"]',
    '["join", ["'#194#160'file://%41.com/a;p;?x='#195#169'#;", "/a b#a?' +
    'b", false], "/a b#a?b"]',
    '["join", ["file:/%7Ea?a##f#g", "/a;p/b?a##f#g", true], "file:///a;' +
    'p/b?a##f#g"]',
    '["join", [" https://@h:.\u001f", "a/b?a=1#f#g", true], "https://@h' +
    ':.\u001f/a/b?a=1#f#g"]',
    '["join", [" x://h:''/??#f", ".?#a?b", false], ".?#a?b"]',
    '["join", ["\u001fhttps:;x?a=1#f#g'#194#160'", "\u001fitms-services' +
    '://h\\x:?/../#'#194#160'", true], "\u001fitms-services://h\\x:?/..' +
    '/#'#194#160'"]',
    '["join", ["\u001fh_t:/?x='#195#169'#f#g\t", "g:h#a?b", true], "g:h' +
    '#a?b"]',
    '["join", ["\u00001a?:/?x='#195#169'#\u001f", "g;x=1/../y?a#", true' +
    '], "y?a"]',
    '["join", ["1a:/a/b]#\n", "\u0000https:./g?a=1#f#g\u001f", true], "' +
    '\u0000https:./g?a=1#f#g\u001f"]',
    '["join", ["\ttel://a[::1]/'#195#169'?a=1#f#g", "/a;p/b?a=1#;", tru' +
    'e], {"error": "Invalid IPv6 URL"}]',
    '["join", ["'#194#160'x://[::1/a;p?/../#f", "svn+ssh ://[::1]:8080/' +
    'a b?a=1&b=2;c# ", true], "'#194#160'x:/[::1/svn+ssh :/[::1]:8080/a' +
    ' b?a=1&b=2;c# "]',
    '["join", ["\u0000sip://u@h./g??#f", "https:.?x='#195#169'# ", true' +
    '], "https:.?x='#195#169'# "]',
    '["join", ["'#194#160'1a://[::1///?x='#195#169'#", "//x?#;", true],' +
    ' "//x#;"]',
    '["join", ["a.b-c+d:///?a##f#g", "\u0000ftp://a'#204#129'.b./g??#;\' +
    'n", true], "\u0000ftp://a'#204#129'.b./g??#;\n"]',
    '["join", ["\u0000a.b-c+d://[vz.a]g\t:h??#f\u0000", "g:h?a=1#;", fa' +
    'lse], {"error": "Invalid IPv6 URL"}]',
    '["join", ["'#194#160'a.b-c+d:?x='#195#169'\u001f", "./g?#f", true]' +
    ', "g#f"]',
    '["join", ["h_t://x?/../#f#g", "..?/../#f#g", false], "/?/../#f#g"]',
    '["join", ["\u0000HTTP:/a//b?/../#\u0000", "\nhttps:/a//b?a=1#\u000' +
    '0", true], "\nhttps:/a//b?a=1#\u0000"]',
    '["join", [" HTTP://h:65536/..?a=1&b=2;c\u001f", "/a/../b?/../#f", ' +
    'true], "http://h:65536/b?/../#f"]',
    '["join", ["\t1a:/%7Ea??#f#g", "/a;p;q?a##f#g", false], "/a;p;q?a##' +
    'f#g"]',
    '["join", ["\th_t:/a//b?a##'#194#160'", "g;x=1/../y?a=1&b=2;c#", tr' +
    'ue], "h_t:/a/y?a=1&b=2;c"]',
    '["join", ["'#194#160'ftp:a/b?", "?a##", true], "'#194#160'ftp:a/b?' +
    'a##"]',
    '["join", ["sip://h:''...?/../#", "'#194#160'HTTP:/a/b?/../#a?b", t' +
    'rue], "'#194#160'HTTP:/a/b?/../#a?b"]',
    '["join", ["\u0000a.b-c+d://[1.2.3.4]///?x='#195#169'#;'#194#160'",' +
    ' " http:/'#195#169'?/../#\t", false], {"error": "An IPv4 address c' +
    'annot be in brackets"}]',
    '["join", ["a.b-c+d://h:-1/a/b?/../#", ".#", true], ".#"]',
    '["join", ["\nx://[::1]x/a/../b#f ", "\u0000tel://[]g;x=1/../y?#a?b' +
    '\t", true], {"error": "Invalid IPv6 URL"}]',
    '["join", ["mailto://u@hg;x=1/../y??#\t", ":?a=1#a?b", true], ":?a=' +
    '1#a?b"]',
    '["join", ["\u001fhttp:/a;p;q?a=1#", "a.b-c+d://[::1%]/a/b?x='#195#169 +
    '#;\t", true], {"error": "''::1%'' does not appear to be an IPv4 or' +
    ' IPv6 address"}]',
    '["join", ["https:..?/..?/#f#g\u001f", "/a/b?a=1#", false], "https:' +
    '///a/b?a=1#"]',
    '["join", ["h_t:./.??\t", "\u001fhttp://::1]g;x=1/../y?x='#195#169'#' +
    'f#g", true], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u0000http://'#226#169#180'./g?a##a?b\u001f", "1a:...?a' +
    '##f\u0000", false], {"error": "netloc '''#226#169#180'.'' contains' +
    ' invalid characters under NFKC normalization"}]',
    '["join", ["'#194#160'tel://h:-1.?a=1&b=2;c#;", "\u0000https:/a/b??' +
    '\u0000#\u0000", true], "\u0000https:/a/b??\u0000#\u0000"]',
    '["join", ["file:...?/..#/#;\n", "/a/b?/../#", true], "file:///a/b?' +
    '/../"]',
    '["join", ["mailto:./g?a##f'#194#160'", "itms-services:/a;p/b??#;\u' +
    '001f", true], "itms-services:/a;p/b??#;\u001f"]',
    '["join", ["a.b-c+d://'#226#169#180'/a;p/b?x='#195#169'#", "//x?x='#195 +
    #169'#f", true], {"error": "netloc '''#226#169#180''' contains inva' +
    'lid characters under NFKC normalization"}]',
    '["join", ["'#194#160'https://h:'#217#161'./g?a=1#a?b\t", "g;x=1/..' +
    '/y?a=1", false], "'#194#160'https:/h:'#217#161'./y?a=1"]',
    '["join", ["'#194#160'/a/b?/../#f#g\u001f", "\t]file:./g?a=1#'#194#160 +
    '", true], "'#194#160'/a/]file:./g?a=1#'#194#160'"]',
    '["join", ["'#194#160'a.b-c+d:/a;p/b?x='#195#169'#f#g\u001f", "/%7E' +
    'a??#", false], "/%7Ea??#"]',
    '["join", ["\u0000svn+ssh://[vz.a]/'#195#169'\n", "///?a=1&b=2;c#;"' +
    ', true], {"error": "IPvFuture address is invalid"}]',
    '["join", ["//[::1]/%7Ea", "'#194#160'a.b-c+d://a'#204#129'.b/a;p??' +
    '#f#g", true], "//[::1]/'#194#160'a.b-c+d:/a'#204#129'.b/a;p??#f#g"' +
    ']',
    '["join", ["\u00001a:./g?#a?b\u001f", "/'#195#169'?x='#195#169'#f",' +
    ' true], "/'#195#169'?x='#195#169'#f"]',
    '["join", ["\n1a:/a b??#a?b\u0000", "/a;p;q?a=1&b=2;c", true], "/a;' +
    'p;q?a=1&b=2;c"]',
    '["join", ["\u001fx://[]/a//b?a##\u001f", "?a=1", false], {"error":' +
    ' "'''' does not appear to be an IPv4 or IPv6 address"}]',
    '["join", ["\u001fmailto://[fe80::1%Eth0]:1./g??#f\n", "/a;p?a=1#",' +
    ' true], "/a;p?a=1#"]',
    '["join", ["HTTP://[fe80:]:1%Eth0]:1g;x=1/../y?x='#195#169'#", "1a:' +
    '/a/./b/?a#\u0000", true], {"error": "''fe80:'' does not appear to ' +
    'be an IPv4 or IPv6 address"}]',
    '["join", ["HTTP:/a b?a=1&b=2;c#;\t", "//x?a=1&b=2;c#f#g", true], "' +
    'http://x?a=1&b=2;c#f#g"]',
    '["join", ["\u001fx::?a=1#f\u001f", "..?a##f#g", true], "..?a##f#g"' +
    ']',
    '["join", ["\nftp://[::ffff:1.2.3.4]/a/./b/?x='#195#169'#;\u001f", ' +
    '"./g?a=1&b=2;c", false], "ftp://[::ffff:1.2.3.4]/a/b/g?a=1&b=2;c"]',
    '["join", ["\u001fa.b-c+d:./g#\u0000", "/%7Ea?a=1&b=2;c#;", true], ' +
    '"/%7Ea?a=1&b=2;c#;"]',
    '["join", ["'#194#160'mailto://[h:-1?#;", ".?/../", true], "'#194#160 +
    'mailto:/?/../"]',
    '["join", ["'#194#160'HTTP::?x='#195#169'#f\t", "//x?a=1&b=2;c#", t' +
    'rue], "//x?a=1&b=2;c"]',
    '["join", ["\nfile://[].?#f#g ", "/a/b?a##f", true], {"error": "Inv' +
    'alid IPv6 URL"}]',
    '["join", ["a.b-c+d:a/b#f'#194#160'", "/a;p/b?a=1#f#g", true], "/a;' +
    'p/b?a=1#f#g"]',
    '["join", ["\nfile://b'#195#188'cher.de?a##;\u0000", "g:h?a=1&b=2;c' +
    '#", true], "g:h?a=1&b=2;c#"]',
    '["join", ["\u0000http://a'#204#129'.b:#;", ".??#f", true], "http:/' +
    '/a'#204#129'.b:/??#f"]',
    '["join", ["'#194#160'HTTP://[::1]x/?#a?b ", "g:h#f", false], "g:h#' +
    'f"]',
    '["join", ["1a:/a/./b/?a=1#\t", "?/../", false], "1a:/a/./b/?/../"]',
    '["join", ["\u001f1a:g:h?a=1#;\u0000", "1a://[v.a]...?/../#f#g\t", ' +
    'true], "1a:/[v.a]...?/../#f#g"]',
    '["join", ["\ntel:/%\r7Ea?a##a?b", "g:h?", false], "g:h?"]',
    '["join", ["\u001fa.b-c+d:/a/b??#;", ";x?x='#195#169'", true], ";x?' +
    'x='#195#169'"]',
    '["join", ["\nsvn+ssh:/a b?a=1#;", ".?x='#195#169'#", true], "svn+s' +
    'sh:///?x='#195#169'"]',
    '["join", [" HTTP:..?a##\n", "/a;p?/../#a?b", true], "http:///a;p?/' +
    '../#a?b"]',
    '["join", [" 1a:.?/../#f", "HTTP:/a;p?x='#195#169'#;\u001f", true],' +
    ' "HTTP:/a;p?x='#195#169'#;\u001f"]',
    '["join", ["\ntel://h: 80g;x=1/../y??#; ", ".?/../#a?b", true], ".?' +
    '/../#a?b"]',
    '["join", ["\nitms-services:...?a=1&b=2;c#f#g\t", "/a//b??#f", fals' +
    'e], "/a//b??#f"]',
    '["join", ["\nsvn+ssh:./g?a=1&b=2;c#a?b", "https://'#239#188#143'.c' +
    'om/..?a=1#f", true], {"error": "netloc '''#239#188#143'.com'' cont' +
    'ains invalid characters under NFKC normalization"}]',
    '["join", ["/a;p;q?/../#a?b\n", ".?x='#195#169'", false], "/?x='#195 +
    #169'"]',
    '["join", ["sip:g:h?#a?b\n", "g;x=1/../y#f#g", false], "g;x=1/../y#' +
    'f#g"]',
    '["join", ["\u001fhttps:./g?a##;", "g;x=1/../y?a=1&b=2;c", true], "' +
    'https:y?a=1&b=2;c"]',
    '["join", ["a.b-c+d://[v1.Fe]/a/b?a=1&b=2;c#", "/a//b??", false], "' +
    '/a//b??"]',
    '["join", ["\u001f:a.b-c+d://h\\x..#f ", " /a;p?#a?b\n", true], "/a' +
    ';p#a?b"]',
    '["join", ["\u0000HTTP://[::ffff:1.2.3.4]/..?#;", "/a;p??#f#g", tru' +
    'e], "http://[::ffff:1.2.3.4]/a;p??#f#g"]',
    '["join", ["x://EXAMPLE.'#195#132'/'#195#169'?#\n", "\titms-service' +
    's://[v.a];x?a=1&b=2;c#", false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["\u0000h_t://h:-1///?a=1#a?b", "http://[::1]/a/../b?a=1#' +
    'f ", false], "http://[::1]/a/../b?a=1#f "]',
    '["join", ["htt?p://a[::1]/a;p;q#a?b\n", "/#;", false], "/#"]',
    '["join", ["'#194#160'file://'#226#129#136'/a/./b/?x='#195#169'#f#g' +
    '\u001f", "/a//b?#", false], "/a//b?#"]',
    '["join", ["mailto:./g?a=1#;", " tel:/'#195#169'?#;", true], " tel:' +
    '/'#195#169'?#;"]',
    '["join", ["'#194#160'//[v1.Fe]g:h?x='#195#169'#f", "?a#", true], "' +
    #194#160'//[v1.Fe]g:h?a"]',
    '["join", [" mailto:/a/../b?/../#f", "/a/../b?x='#195#169'", true],' +
    ' "/a/../b?x='#195#169'"]',
    '["join", ["'#194#160'h_t://x?#f#g", " x://[::1]x//x?/../#f\u0000",' +
    ' false], {"error": "Invalid IPv6 URL"}]',
    '["join", ["'#194#160'ftp://h:65535/%7Ea?a##f\u0000", "\nmailto:/a ' +
    'b?/../#\u001f", true], "\nmailto:/a b?/../#\u001f"]',
    '["join", ["\u0000h_t://'#226#129#136'/a/./b/?/../\u001f", ":?/../"' +
    ', true], "h_t:/'#226#129#136'/a/b/:?/../"]',
    '["join", ["'#194#160'ftp://h:65536:?x='#195#169'#?\t", "\u001f1a:/' +
    '/h: 80../..?/../#a?b'#194#160'", false], "'#194#160'ftp:/1a:/?/../' +
    '#a?b'#194#160'"]',
    '["join", ["\tx:.??#", "sip://a'#204#129'.b;x?a#\u0000", true], "si' +
    'p://a'#204#129'.b;x?a#\u0000"]',
    '["join", ["svn+ssh:/a/b?x='#195#169'#f", "/'#195#169'", true], "sv' +
    'n+ssh:///'#195#169'"]',
    '["join", ["\n//[]/a/../b?a=1&b=2;c#a?b\u0000", "/a//b??#a?b", true' +
    '], {"error": "'''' does not appear to be an IPv4 or IPv6 address"}' +
    ']',
    '["join", ["h_t://'#226#129#136'/a;p/b?#;", "a.b-c+d://h:#0x1/a/b?a' +
    '##f#g ", true], "a.b-c+d://h:#0x1/a/b?a##f#g "]',
    '["join", ["\u0000mailto:../..?x='#195#169'#a?b", "/%7Ea?/../#f#g",' +
    ' true], "/%7Ea?/../#f#g"]',
    '["join", ["a.b-c+d://'#226#132#128'x/..?a=1\t", "/a;p;q?", true], ' +
    '{"error": "netloc '''#226#132#128'x'' contains invalid characters ' +
    'under NFKC normalization"}]',
    '["join", ["1a://h'#239#188#160'i///??#\n", "\ntel://[::1...?a#", t' +
    'rue], {"error": "Invalid IPv6 URL"}]',
    '["join", ["ftp?:g;x=1/../y", "g:h?a=1&b=2;c#f#g", true], "g:h?a=1&' +
    'b=2;c#f#g"]',
    '["join", ["sip:///??#'#194#160'", "..?/../#f#g", true], "..?/../#f' +
    '#g"]',
    '["join", ["\nh_t:/%7Ea#f#g", "/a/./b/??#f", true], "/a/b/??#f"]',
    '["join", ["\nHTTP://[fe80::1%Eth0]:1 /?a=1&b=2;c", "/a/./b/?a=1#f"' +
    ', true], "http://[fe80::1%Eth0]:1 /a/b/?a=1#f"]',
    '["join", ["\th_t:/'#195#169'?#a?b", " f:tp:/a;p/b#;", true], " f:t' +
    'p:/a;p/b#;"]',
    '["join", ["http:\n;x?a=1#a?b\u001f", "\u001ftel://[g::]///?'#194#160 +
    '", false], {"error": "''g::'' does not appear to be an IPv4 or IPv' +
    '6 address"}]',
    '["join", ["tel://h:''g;x=1/../y?x='#195#169'\t", "\u001f1a://[]/a/' +
    '/b?a##a?b\t", true], "\u001f1a://[]/a//b?a##a?b\t"]',
    '["join", [" itms-services:../..?/../#f", "ftp:/a;p/b#f#g", true], ' +
    '"ftp:/a;p/b#f#g"]',
    '["join", ["\u001fhttps://b'#195#188'cher.de/a//b?a=1&b=2;c#;\u001f' +
    '", "x:/a b?/../#;", true], "x:/a b?/../#;"]',
    '["join", ["\tsip:///?x='#195#169'#f\u0000", "./g??#", true], "./g?' +
    '?#"]',
    '["join", ["\u001fhttp://h\\x:?x='#195#169'#a?b\n", "svn+;ssh:/a b?' +
    'a=1", false], "http://h\\x:/svn+;ssh:/a b?a=1"]',
    '["join", ["HTTP://[1.2.3.4]/'#195#169'??#f#g", "svn+ssh:g:h?/../ "' +
    ', true], {"error": "An IPv4 address cannot be in brackets"}]',
    '["join", ["h_t:/??#f#g'#194#160'", "///?a=1#f#g", false], "/?a=1#f' +
    '#g"]',
    '["join", ["\u001fh_t://h\\x../..?a=1&b=2;c#f#g", "/?a=1#;", true],' +
    ' "/?a=1#;"]',
    '["join", ["tel://h:'#217#161'/a b?a##f#g\u0000", "/a b#", true], "' +
    '/a b#"]',
    '["join", ["\u0000ftp://h:'#217#161'..??#f\t", "../..?/../#f#g", fa' +
    'lse], "ftp://h:'#217#161'../?/../#f#g"]',
    '["join", [" HTTP:a/b?a##\u001f", "///?a##a?b", true], "http:///?a#' +
    '#a?b"]',
    '["join", ["'#194#160'https:/a;p;q?a=1&b=2;c#a?b\u001f", "/a;p?a##"' +
    ', false], "/a;p?a##"]',
    '["join", ["a.b-c+d:/a/../b?x='#195#169'#\u001f", "tel://h'#239#188 +
    #160'i///?a=1#f\n", false], {"error": "netloc ''h'#239#188#160'i'' ' +
    'contains invalid characters under NFKC normalization"}]',
    '["join", ["/a;p?/../", "/a/../b#a?b", true], "/b#a?b"]',
    '["join", ["\u0000itms-services://u@h//x?/../#", "/a/./b/#a?b", fal' +
    'se], "/a/./b/#a?b"]',
    '["join", ["'#194#160'x://[fe80::1%Eth0]:1g:h?/../", "/a//b", true]' +
    ', "/a//b"]',
    '["join", ["\u0000tel://h\\x:?a=1&b=2;c#a?b\u001f", "\nHTTP:///a;p/' +
    'b?x='#195#169'", true], "\nHTTP:///a;p/b?x='#195#169'"]',
    '["join", ["\u0000x:/a;p/b?a=1#;", "\t/a/b?x='#195#169'#f#g\u0000",' +
    ' true], "\t/a/b?x='#195#169'#f#g\u0000"]',
    '["join", [" a.b-c+d:/a;p?/../#f\n", "..?x='#195#169'#", true], "..' +
    '?x='#195#169'#"]',
    '["join", ["tel:../..?a=1", " ftp://%41.com./g?a=1&b=2;c'#194#160'"' +
    ', false], " ftp://%41.com./g?a=1&b=2;c'#194#160'"]',
    '["join", ["\u001fitms-services:/..?x='#195#169'", "a/b?a##;", true' +
    '], "a/b?a##;"]',
    '["join", ["\t\nx:.?\t", "/a/./b/?a=1&b=2;c#a?b", false], "/a/./b/?' +
    'a=1&b=2;c#a?b"]',
    '["join", ["\u001f1a:g;x=1/../y?a=1&b=2;c#a?b\u001f", "HTTP://h:'#217 +
    #161'/a//b#; ", false], "HTTP://h:'#217#161'/a//b#; "]',
    '["join", ["tel:/'#195#169'?/../#f'#194#160'", ".?#", true], ".?#"]',
    '["join", ["\ntel:a/b?x='#195#169'#;\u0000", "/a;p/b?a=1#f", false]' +
    ', "/a;p/b?a=1#f"]',
    '["join", ["svn+ssh://h:0x1..?x='#195#169'#;", "a/b??#;", true], "s' +
    'vn+ssh://h:0x1../a/b??#;"]',
    '["join", ["\th;ttps://a[::1]/'#195#169'?'#194#160'", "\u0000https:' +
    '/?a=1#;\u0000", true], "\u0000https:/?a=1#;\u0000"]',
    '["join", ["HTTP:/a/b ", "/..?a=1#a?b", true], "http:///?a=1#a?b"]',
    '["join", ["\u001ffile:.?a=1&b=2;c#;\u001f", "mailto://[::1]/a;p;q#' +
    '", true], "mailto://[::1]/a;p;q#"]',
    '["join", ["'#194#160'mailto:/?a##", "g;x=1/../y??#a?b", false], "'#194 +
    #160'mailto:/y??#a?b"]',
    '["join", ["\t.?/../#f\u001f", "/a;p;q?a=1#a?b", false], "/a;p;q?a=' +
    '1#a?b"]',
    '["join", ["a.b-c+d://x??#a?b", "..?a##a?b", true], "..?a##a?b"]',
    '["join", ["\nmailto://x?/../#", " svn+ssh:/a/./b/?/../#f#g", true]' +
    ', " svn+ssh:/a/./b/?/../#f#g"]',
    '["join", ["sip:/%7Ea?/../#f ", "a/b?a##f#g", true], "a/b?a##f#g"]',
    '["join", ["\u001fh_t://:p@h../..?x='#195#169'#f#g\t", "/a//b?/../#' +
    ';", true], "/a//b?/../#;"]',
    '["join", ["HTTP://%41.com//x?a#", "file://h\\xg:h??\r#", true], "f' +
    'ile://h\\xg:h??\r#"]',
    '["join", ["\u0000x:/a/./b/?#f#g ", "\nsip://[::ffff:1.2.3.4]/a;p;q' +
    '?/../#f\u0000", false], "\nsip://[::ffff:1.2.3.4]/a;p;q?/../#f\u00' +
    '00"]',
    '["join", ["\nsip:./g?a=1#f#g ", "1a://[::1]:8080/%7Ea??#;", true],' +
    ' "1a://[::1]:8080/%7Ea??#;"]',
    '["join", [" mailto:../..?a=1#'#194#160'", "'#194#160'https:/a/b??#' +
    ' ", true], "'#194#160'https:/a/b??# "]',
    '["join", ["tel://[vz.a]/a/b?a=1#;", "...?/../#f", true], {"error":' +
    ' "IPvFuture address is invalid"}]',
    '["join", ["a.b-c+d:/..?a=1&b=2;c# ", "/?a=1&b=2;c#;", true], "/?a=' +
    '1&b=2;c#;"]',
    '["join", ["'#194#160'tel://h: 80/a;p;q?a=1\t", "/a;p?a=1#a?b", fal' +
    'se], "/a;p?a=1#a?b"]',
    '["join", ["\tmailto:/%7Ea?x='#195#169'#a?b", "itms-services://[vz.' +
    'a]/a;p?a=1&b=2;c#a?b\n", true], {"error": "IPvFuture address is in' +
    'valid"}]',
    '["join", ["'#194#160'sip:/'#195#169'?a=1&b=2;c", "svn+ssh:/%7Ea?/.' +
    './'#194#160'", true], "svn+ssh:/%7Ea?/../'#194#160'"]',
    '["join", ["\u001fa.b-c+d://h: 80///?#f#g\u0000", "\nsvn+ssh:/a;p?a' +
    '##f\u0000", false], "\nsvn+ssh:/a;p?a##f\u0000"]',
    '["join", ["'#194#160'h_t:a/b?x='#195#169';#f#g ", "/a/b?a##", true' +
    '], "/a/b?a##"]',
    '["join", ["svn+ssh:a/b? ", "/a;p/b?a=1", false], "svn+ssh:///a;p/b' +
    '?a=1"]',
    '["join", ["\nfile://[v.a]:?a=1&b=2;c#f#g\u001f", ".??#;", true], {' +
    '"error": "IPvFuture address is invalid"}]',
    '["join", ["\nfile://'#239#188#143'.coma//b?#", "/a/./b/?x='#195#169 +
    '#a?b", true], {"error": "netloc '''#239#188#143'.coma'' contains i' +
    'nvalid characters under NFKC normalization"}]',
    '["join", ["svn+ssh://h:'#217#161'g;x=1/../y??#a?b\n", " a.b-c+d://' +
    'h:65535\u0000g;x=1/../y?#a?b'#194#160'", true], " a.b-c+d://h:6553' +
    '5\u0000g;x=1/../y?#a?b'#194#160'"]',
    '["join", ["\nsvn+ssh://[vz.a]/%7Ea?x='#195#169'#f\n", "..?x='#195#169 +
    '#a?b", true], {"error": "IPvFuture address is invalid"}]',
    '["join", [" file://h:65536;x#f#g", "/a;p??", true], "file://h:6553' +
    '6;x/a;p??"]',
    '["join", ["\nfile:..??#\n", "g:h?#", true], "g:h?#"]',
    '["join", ["HTTP:///?/.;./#;", "/'#195#169'?/../#f#g", true], "http' +
    ':///'#195#169'?/../#f#g"]',
    '["join", ["\tsvn+ssh:/a/./b/#; ", "file://@h:g;x=1/../y?/../#f#g "' +
    ', true], "file://@h:g;x=1/../y?/../#f#g "]',
    '["join", ["x://:p@h/a;p/b?a=1#f#g\t", "/a;p;q?x='#195#169'#f#g", f' +
    'alse], "/a;p;q?x='#195#169'#f#g"]',
    '["join", ["\tfile:/a;p;q?\r?#;'#194#160'", "tel:/a//b?#f#g'#194#160 +
    '", true], "tel:/a//b?#f#g'#194#160'"]',
    '["join", ["1a://h:0x1/a/b?x='#195#169'#f\u001f", "/a;p;q?#a?b", tr' +
    'ue], "/a;p;q#a?b"]',
    '["join", ["ftp://[v1.Fe]/'#195#169'?/../#f#g\t", "./g?/../#f", tru' +
    'e], "ftp://[v1.Fe]/g?/../#f"]',
    '["join", ["itms-services:...?a=1", ".#f#g", true], ".#f#g"]',
    '["join", ["\n//[]/a//b?a=1# ", "...#;", true], {"error": "'''' doe' +
    's not appear to be an IPv4 or IPv6 address"}]',
    '["join", ["svn+ssh:../..?x='#195#169'#a?b\u001f", "h_t:?a=1#;\u000' +
    '0", true], "svn+ssh:h_t:?a=1#;\u0000"]',
    '["join", ["mailto://h'#239#188#160'i/#;", "'#194#160'mailto://h: 8' +
    '0/a b?a=1#;", false], {"error": "netloc ''h'#239#188#160'i'' conta' +
    'ins invalid characters under NFKC normalization"}]',
    '["join", ["1a://[1.2.3.4]/'#195#169'?a=1#f\u001f", "\u001fsip://%4' +
    '1.com/..?a=1&b=2;c#;", false], "\u001fsip://%41.com/..?a=1&b=2;c#;' +
    '"]',
    '["join", ["'#194#160'ftp:a/b?a=1#;", "HTTP:/a/b?a=1&b=2;c#f#g\t", ' +
    'true], "HTTP:/a/b?a=1&b=2;c#f#g\t"]',
    '["join", ["file://[::1]/a;p?/../#\na?b\n", "/a/./b/?a##;", true], ' +
    '"file://[::1]/a/b/?a##;"]',
    '["join", ["file:/a;p;q?a=1&b=2;c#f#g\u001f", "/a/b?#f#g", true], "' +
    'file:///a/b#f#g"]',
    '["join", [" http://[vz.a]/a;p/b?/../#\n", "/a;p/b?x='#195#169'#;",' +
    ' false], {"error": "IPvFuture address is invalid"}]',
    '["join", ["h_t://h\\x/a b?x='#195#169'#;\u001f", "/a;p?a=1#;", tru' +
    'e], "/a;p?a=1#;"]',
    '["join", ["\u001fhttps://a[::1]?x='#195#169'#f#g", "/a//b?a=1&b=2;' +
    'c#a?b", true], {"error": "Invalid IPv6 URL"}]',
    '["join", ["https://[1.2.3.4]/'#195#169'?a=1#f#g", " svn+ssh://b'#195 +
    #188'cher.de/a/b?#; ", true], {"error": "An IPv4 address cannot be ' +
    'in brackets"}]',
    '["join", ["\nHTTP://h:''//x ", "ftp:...??#f ", false], "ftp:...??#' +
    'f "]',
    '["join", ["h_t://[vz.a]/?a=1#;'#194#160'", "h_t:/a/../b?a=1#f#g\u0' +
    '01f", true], "h_t:/[vz.a]/h_t:/b?a=1#f#g\u001f"]',
    '["join", ["itms-services:/'#195#169'??#f\u0000", "\u001fHTTP://h:6' +
    '5535/a b?x='#195#169'#f", true], "\u001fHTTP://h:65535/a b?x='#195 +
    #169'#f"]',
    '["join", ["\u0000file:a/b??#f#g\u001f", "/?x='#195#169'#a?b", fals' +
    'e], "file:///?x='#195#169'#a?b"]',
    '["join", ["\nfile://[v1.Fe]/a b?a=1#a?b\t", "tel:...?/../#a?b ", t' +
    'rue], "tel:...?/../#a?b "]',
    '["join", [" http://h:0x1..?a##f ", "g:h?x='#195#169'#f#g", true], ' +
    '"g:h?x='#195#169'#f#g"]',
    '["join", ["file:a/b?#;", "g:h?x='#195#169'#;", true], "g:h?x='#195 +
    #169'#;"]',
    '["join", ["mailto://@h:.?/../#a?b\t", "/'#195#169'#f#g", true], "/' +
    #195#169'#f#g"]',
    '["join", ["http://EXAMPLE.'#195#132'...?x='#195#169'#\u001f", "\ts' +
    'vn+ssh:/'#195#169'?a=1[&b=2;c", true], "\tsvn+ssh:/'#195#169'?a=1[' +
    '&b=2;c"]',
    '["join", ["\nh_t://[::1///?a##f ", "\u0000https:/a/./b/??#f#g ", t' +
    'rue], "\u0000https:/a/./b/??#f#g "]',
    '["join", ["'#194#160'h_t:g:h?a=1&b=2;c#", "\tsip:..#", true], "\ts' +
    'ip:..#"]',
    '["join", [" a.b-c+d://h:''/a/./b/#f\u001f", "'#194#160'file://u@hg' +
    ':h?a##f#g", true], "'#194#160'file://u@hg:h?a##f#g"]',
    '["join", ["tel://[::1g:h??#\u001f", "../..?/../#a?b", true], {"err' +
    'or": "Invalid IPv6 URL"}]',
    '["join", ["HTTP://x?a=1#f#g'#194#160'", "http://[::1%]//x?#f#g'#194 +
    #160'", true], {"error": "''::1%'' does not appear to be an IPv4 or' +
    ' IPv6 address"}]',
    '["join", ["x://EXAMPLE.'#195#132'/a b??#f\u001f", "\tsip::?a=1# ",' +
    ' false], "\tsip::?a=1# "]',
    '["join", ["\u0000file://h: 80/a//b?a=1#", "/a//b?/../", true], "fi' +
    'le://h: 80/a//b?/../"]',
    '["join", ["\nhttps:/a b?/../#\t", "a/b?a##a?b", true], "https:///a' +
    '/b?a##a?b"]',
    '["join", ["\u0000svn+ssh://h:\u000099999999999999999999/a;p;q?/../' +
    '", "/%7Ea?a##f#g", true], "svn+ssh://h:\u000099999999999999999999/' +
    '%7Ea?a##f#g"]',
    '["join", ["..?a=1 ", "\u001fftp:/??", true], "\u001fftp:/??"]',
    '["join", ["HTTP:/a//b?/../#", "/a//b??", true], "http:///a//b??"]',
    '["join", ["\u0000file:a/b#;\u0000", "\n//a[::1]/a/../b?#f\n", true' +
    '], {"error": "Invalid IPv6 URL"}]',
    '["join", ["'#194#160'ftp://'#226#129#136'?a=1&b=2;c#f#g", "g:h?a=1' +
    '#f", true], "g:h?a=1#f"]',
    '["join", ["\u001fmailto://h: 80;x??#a?b\u001f", "/a;p?a##f", false' +
    '], "/a;p?a##f"]',
    '["defrag", ["'#194#160'a.b-c+d://[::1%]/%%7Ea?a#"], ["'#194#160'a.' +
    'b-c+d://[::1%]/%%7Ea?a", ""]]',
    '["defrag", ["\u001fx:/?%a=1# "], ["x:/?%a=1", " "]]',
    '["defrag", ["\u0000tel:/a;p;q?x='#195#169'#;"], ["tel:/a;p;q?x='#195 +
    #169'", ";"]]',
    '["defrag", ["'#194#160'//a@b@c:1:#'#194#160'"], ["'#194#160'//a@b@' +
    'c:1:", "'#194#160'"]]',
    '["defrag", ["1a://h: 80/a/./b/?a=1#f#g\u0000"], ["1a://h: 80/a/./b' +
    '/?a=1", "f#g\u0000"]]',
    '["defrag", ["\nitms-services:/a//b?a##f#g"], ["itms-services:///a/' +
    '/b?a", "#f#g"]]',
    '["defrag", ["'#194#160'ftp:/a;p/b?a##"], ["'#194#160'ftp:/a;p/b?a"' +
    ', "#"]]',
    '["defrag", ["\tfile://h:-1/'#195#169'?%/../#f'#194#160'"], ["file:' +
    '//h:-1/'#195#169'?%/../", "f'#194#160'"]]',
    '["defrag", ["\u0000mailto://[]?a##a?b "], {"error": "'''' does not' +
    ' appear to be an IPv4 or IPv6 address"}]',
    '["defrag", ["file:/'#195#169'?"], ["file:/'#195#169'?", ""]]',
    '["defrag", ["https://[::1%]a/b?x='#195#169'#\n"], {"error": "Inval' +
    'id IPv6 URL"}]',
    '["defrag", ["\u001fitms-services:/a/../b?a=1&b=2;c\u0000"], ["\u00' +
    '1fitms-services:/a/../b?a=1&b=2;c\u0000", ""]]',
    '["defrag", ["\u0000x:/a b?/../#a?b'#194#160'"], ["x:/a b?/../", "a' +
    '?b'#194#160'"]]',
    '["defrag", ["\u001f1a:;x??#f#g\u0000"], ["1a:;x??", "f#g\u0000"]]',
    '["defrag", ["x://[vz.a]/#f"], {"error": "IPvFuture address is inva' +
    'lid"}]',
    '["defrag", ["\u0000itms-services@:/"], ["\u0000itms-services@:/", ' +
    '""]]',
    '["defrag", ["\n]x://h:65536/a/b?x='#195#169'#a?b"], ["]x://h:65536' +
    '/a/b?x='#195#169'", "a?b"]]',
    '["defrag", ["tel://h\\xg:h?/../#a?b"], ["tel://h\\xg:h?/../", "a?b' +
    '"]]',
    '["defrag", ["tel:/a/b?x='#195#169'#f#g"], ["tel:/a/b?x='#195#169'"' +
    ', "f#g"]]',
    '["defrag", ["\u001fhttp:../..?x='#195#169'#f#g"], ["http:../..?x='#195 +
    #169'", "f#g"]]',
    '["defrag", ["x://a[:\r:1]/'#195#169'?a=1&b=2;c#a?b\t"], {"error": ' +
    '"Invalid IPv6 URL"}]',
    '["defrag", ["\u0000svn+ssh:/a/./b/?/../#\t"], ["svn+ssh:///a/./b/?' +
    '/../", ""]]',
    '["defrag", ["itms-services:/a;p/b?a##;'#194#160'"], ["itms-service' +
    's:///a;p/b?a", "#;'#194#160'"]]',
    '["defrag", [" ht]tps:/'#195#169'??#f\n"], ["ht]tps:/'#195#169'??",' +
    ' "f"]]',
    '["defrag", ["/a/./b/#a?b'#194#160'"], ["/a/./b/", "a?b'#194#160'"]' +
    ']',
    '["defrag", ["\nhttp://[::1%];x?/../#a?b "], {"error": "Invalid IPv' +
    '6 URL"}]',
    '["defrag", ["'#194#160'http:/a/b?/../#f\u001f"], ["'#194#160'http:' +
    '/a/b?/../", "f\u001f"]]',
    '["defrag", [" mailto://x?a=1&b=2\n;c#f#g'#194#160'"], ["mailto://x' +
    '?a=1&b=2;c", "f#g'#194#160'"]]',
    '["defrag", ["itms-services://[::ffff:1.2.3.4]/a;p/b?a=1#;\u0000"],' +
    ' ["itms-services://[::ffff:1.2.3.4]/a;p/b?a=1", ";\u0000"]]',
    '["defrag", ["\nhttp://[g::]/?a##'#194#160'"], {"error": "''g::'' d' +
    'oes not appear to be an IPv4 or IPv6 address"}]',
    '["defrag", ["file:/?/../#a?b\n"], ["file:///?/../", "a?b"]]',
    '["defrag", ["/a;p/b?a=1&b=2;c#f "], ["/a;p/b?a=1&b=2;c", "f "]]',
    '["defrag", ["'#194#160'sip://h\\x/a/./b/?a=1"], ["'#194#160'sip://' +
    'h\\x/a/./b/?a=1", ""]]',
    '["defrag", ["file://[::1]:8080...?a=1&b=2;c#'#194#160'"], ["file:/' +
    '/[::1]:8080...?a=1&b=2;c", "'#194#160'"]]',
    '["defrag", ["\th_t://[::1]/a/../b?a=1&b=2;c#f"], ["h_t://[::1]/a/.' +
    './b?a=1&b=2;c", "f"]]',
    '["defrag", [" HTTP://h:9999999999?9999999999./g?/../#f"], ["http:/' +
    '/h:9999999999?9999999999./g?/../", "f"]]',
    '["defrag", ["svn+ssh://h'#239#188#160'i..??#"], {"error": "netloc ' +
    '''h'#239#188#160'i..'' contains invalid characters under NFKC norm' +
    'alization"}]',
    '["defrag", ["\t1a:../.."], ["\t1a:../..", ""]]',
    '["defrag", ["\u0000a.b-c+d:/?a##"], ["a.b-c+d:/?a", "#"]]',
    '["defrag", ["\u001fh_t://[g::]//x?#f#g\u0000"], ["h_t://[g::]//x",' +
    ' "f#g\u0000"]]',
    '["defrag", ["mailto://h:-1/%7Ea#a?b"], ["mailto://h:-1/%7Ea", "a?b' +
    '"]]',
    '["defrag", ["'#194#160'h_t://u@h/a/./b/?a=1&b=2;c#f#g\u0000"], ["'#194 +
    #160'h_t://u@h/a/./b/?a=1&b=2;c", "f#g\u0000"]]',
    '["defrag", ["'#194#160'https://example.com..?x='#195#169'"], ["'#194 +
    #160'https://example.com..?x='#195#169'", ""]]',
    '["defrag", ["1a:/%7E\na?#f'#194#160'"], ["1a:/%7Ea", "f'#194#160'"' +
    ']]',
    '["defrag", ["'#194#160'tel:/ /'#239#188#143'.com/a;p;q#\u001f"], [' +
    '"'#194#160'tel:/ /'#239#188#143'.com/a;p;q", "\u001f"]]',
    '["defrag", ["h_t:g:h?x='#195#169'#f"], ["h_t:g:h?x='#195#169'", "f' +
    '"]]',
    '["defrag", ["file:../..?a=1&b=2;c#;"], ["file:../..?a=1&b=2;c", ";' +
    '"]]',
    '["defrag", [" //h:-1/a//b?a=1#f"], ["//h:-1/a//b?a=1", "f"]]',
    '["defrag", ["\u0000//h\\x:??#;;\u0000"], ["//h\\x:??", ";;\u0000"]' +
    ']',
    '["defrag", ["file:/a/b?a=1&b=2;c\n"], ["file:/a/b?a=1&b=2;c\n", ""' +
    ']]',
    '["defrag", ["https://[::1%]/a;p#;"], {"error": "''::1%'' does not ' +
    'appear to be an IPv4 or IPv6 address"}]',
    '["defrag", [" sip://[]/a b?x='#195#169'#a?b"], {"error": "'''' doe' +
    's not appear to be an IPv4 or IPv6 address"}]',
    '["defrag", ["\nhttps:/a;p??"], ["\nhttps:/a;p??", ""]]',
    '["defrag", ["\tHTTP:??#;\u001f"], ["http://??", ";\u001f"]]',
    '["defrag", ["https:///?/../#f"], ["https:///?/../", "f"]]',
    '["defrag", ["HTTP:g:h?a#\n"], ["http:g:h?a", ""]]',
    '["defrag", ["'#194#160'a.b-c+d://h'#239#188#160'i../..??"], ["'#194 +
    #160'a.b-c+d://h'#239#188#160'i../..??", ""]]',
    '["defrag", ["itms-services://h:65536g;x=1/../y?a=1&b=2;c#f\n"], ["' +
    'itms-services://h:65536g;x=1/../y?a=1&b=2;c", "f"]]',
    '["defrag", ["svn+ssh://a[::1]///?#;\u0000"], {"error": "Invalid IP' +
    'v6 URL"}]',
    '["defrag", ["\u0000https://h:'#217#161'..?#a?b\n"], ["https://h:'#217 +
    #161'..", "a?b"]]',
    '["unparse", ["sip", "[::1]:8080", "/a;p", "a;b", "q=1", ""], "sip:' +
    '//[::1]:8080/a;p;a;b?q=1"]',
    '["unsplit", ["sip", "[::1]:8080", "/a;p", "q=1", ""], "sip://[::1]' +
    ':8080/a;p?q=1"]',
    '["unparse", ["itms-services", "[::1]x", ":", "", "q=1", ""], "itms' +
    '-services://[::1]x/:?q=1"]',
    '["unsplit", ["itms-services", "[::1]x", ":", "q=1", ""], "itms-ser' +
    'vices://[::1]x/:?q=1"]',
    '["unparse", ["h_t", "u@h", "/a//b", "a;b", "q=1", ""], "h_t://u@h/' +
    'a//b;a;b?q=1"]',
    '["unsplit", ["h_t", "u@h", "/a//b", "q=1", ""], "h_t://u@h/a//b?q=' +
    '1"]',
    '["unparse", ["ftp", "[g::]", ":", "", "", ""], "ftp://[g::]/:"]',
    '["unsplit", ["ftp", "[g::]", ":", "", ""], "ftp://[g::]/:"]',
    '["unparse", ["", "h'#239#188#160'i", "/a/./b/", "a;b", "q=1", ""],' +
    ' "//h'#239#188#160'i/a/./b/;a;b?q=1"]',
    '["unsplit", ["", "h'#239#188#160'i", "/a/./b/", "q=1", ""], "//h'#239 +
    #188#160'i/a/./b/?q=1"]',
    '["unparse", ["HTTP", "h'#239#188#160'i", ";x", "a;b", "", "f"], "H' +
    'TTP://h'#239#188#160'i/;x;a;b#f"]',
    '["unsplit", ["HTTP", "h'#239#188#160'i", ";x", "", "f"], "HTTP://h' +
    #239#188#160'i/;x#f"]',
    '["unparse", ["tel", "%41.com", "/%7Ea", "", "", "f"], "tel://%41.c' +
    'om/%7Ea#f"]',
    '["unsplit", ["tel", "%41.com", "/%7Ea", "", "f"], "tel://%41.com/%' +
    '7Ea#f"]',
    '["unparse", ["svn+ssh", "h:65535", "/", "", "", "f"], "svn+ssh://h' +
    ':65535/#f"]',
    '["unsplit", ["svn+ssh", "h:65535", "/", "", "f"], "svn+ssh://h:655' +
    '35/#f"]',
    '["unparse", ["x", "h:0x1", "", "a;b", "", ""], "x://h:0x1/;a;b"]',
    '["unsplit", ["x", "h:0x1", "", "", ""], "x://h:0x1"]',
    '["unparse", ["tel", "h\\x", "", "p", "", ""], "tel://h\\x/;p"]',
    '["unsplit", ["tel", "h\\x", "", "", ""], "tel://h\\x"]',
    '["unparse", ["a.b-c+d", "'#226#169#180'", "g:h", "p", "", "f"], "a' +
    '.b-c+d://'#226#169#180'/g:h;p#f"]',
    '["unsplit", ["a.b-c+d", "'#226#169#180'", "g:h", "", "f"], "a.b-c+' +
    'd://'#226#169#180'/g:h#f"]',
    '["unparse", ["a.b-c+d", "[v1.Fe]", "/a/./b/", "p", "q=1", ""], "a.' +
    'b-c+d://[v1.Fe]/a/./b/;p?q=1"]',
    '["unsplit", ["a.b-c+d", "[v1.Fe]", "/a/./b/", "q=1", ""], "a.b-c+d' +
    '://[v1.Fe]/a/./b/?q=1"]',
    '["unparse", ["mailto", "h\\x", "g;x=1/../y", "", "q=1", ""], "mail' +
    'to://h\\x/g;x=1/../y?q=1"]',
    '["unsplit", ["mailto", "h\\x", "g;x=1/../y", "q=1", ""], "mailto:/' +
    '/h\\x/g;x=1/../y?q=1"]',
    '["unparse", ["http", "User:pa:ss@Host.org:80", "/", "p", "q=1", ""' +
    '], "http://User:pa:ss@Host.org:80/;p?q=1"]',
    '["unsplit", ["http", "User:pa:ss@Host.org:80", "/", "q=1", ""], "h' +
    'ttp://User:pa:ss@Host.org:80/?q=1"]',
    '["unparse", ["itms-services", "h:''", "/a;p;q", "", "q=1", ""], "i' +
    'tms-services://h:''/a;p;q?q=1"]',
    '["unsplit", ["itms-services", "h:''", "/a;p;q", "q=1", ""], "itms-' +
    'services://h:''/a;p;q?q=1"]',
    '["unparse", ["file", "b'#195#188'cher.de", "/a b", "", "", ""], "f' +
    'ile://b'#195#188'cher.de/a b"]',
    '["unsplit", ["file", "b'#195#188'cher.de", "/a b", "", ""], "file:' +
    '//b'#195#188'cher.de/a b"]',
    '["unparse", ["HTTP", "u@h", "/a//b", "p", "q=1", "f"], "HTTP://u@h' +
    '/a//b;p?q=1#f"]',
    '["unsplit", ["HTTP", "u@h", "/a//b", "q=1", "f"], "HTTP://u@h/a//b' +
    '?q=1#f"]',
    '["unparse", ["tel", "[]", "/'#195#169'", "a;b", "q=1", "f"], "tel:' +
    '//[]/'#195#169';a;b?q=1#f"]',
    '["unsplit", ["tel", "[]", "/'#195#169'", "q=1", "f"], "tel://[]/'#195 +
    #169'?q=1#f"]',
    '["unparse", ["svn+ssh", "[v1.Fe]", "", "p", "q=1", ""], "svn+ssh:/' +
    '/[v1.Fe]/;p?q=1"]',
    '["unsplit", ["svn+ssh", "[v1.Fe]", "", "q=1", ""], "svn+ssh://[v1.' +
    'Fe]?q=1"]',
    '["unparse", ["HTTP", "'#226#129#136'", "a/b", "a;b", "q=1", "f"], ' +
    '"HTTP://'#226#129#136'/a/b;a;b?q=1#f"]',
    '["unsplit", ["HTTP", "'#226#129#136'", "a/b", "q=1", "f"], "HTTP:/' +
    '/'#226#129#136'/a/b?q=1#f"]',
    '["unparse", ["https", "h: 80", "/'#195#169'", "a;b", "", "f"], "ht' +
    'tps://h: 80/'#195#169';a;b#f"]',
    '["unsplit", ["https", "h: 80", "/'#195#169'", "", "f"], "https://h' +
    ': 80/'#195#169'#f"]',
    '["unparse", ["itms-services", "'#239#188#143'.com", "/a/../b", "",' +
    ' "q=1", "f"], "itms-services://'#239#188#143'.com/a/../b?q=1#f"]',
    '["unsplit", ["itms-services", "'#239#188#143'.com", "/a/../b", "q=' +
    '1", "f"], "itms-services://'#239#188#143'.com/a/../b?q=1#f"]',
    '["unparse", ["file", "[::1", "/a;p/b", "", "q=1", "f"], "file://[:' +
    ':1/a;p/b?q=1#f"]',
    '["unsplit", ["file", "[::1", "/a;p/b", "q=1", "f"], "file://[::1/a' +
    ';p/b?q=1#f"]',
    '["unparse", ["ftp", "", "/a/b", "a;b", "", "f"], "ftp:///a/b;a;b#f' +
    '"]',
    '["unsplit", ["ftp", "", "/a/b", "", "f"], "ftp:///a/b#f"]',
    '["unparse", ["sip", "[::ffff:1.2.3.4]", "/a b", "", "q=1", ""], "s' +
    'ip://[::ffff:1.2.3.4]/a b?q=1"]',
    '["unsplit", ["sip", "[::ffff:1.2.3.4]", "/a b", "q=1", ""], "sip:/' +
    '/[::ffff:1.2.3.4]/a b?q=1"]',
    '["unparse", ["h_t", "[]", "//x", "a;b", "q=1", "f"], "h_t://[]//x;' +
    'a;b?q=1#f"]',
    '["unsplit", ["h_t", "[]", "//x", "q=1", "f"], "h_t://[]//x?q=1#f"]',
    '["unparse", ["svn+ssh", "::1]", "/..", "p", "q=1", "f"], "svn+ssh:' +
    '//::1]/..;p?q=1#f"]',
    '["unsplit", ["svn+ssh", "::1]", "/..", "q=1", "f"], "svn+ssh://::1' +
    ']/..?q=1#f"]',
    '["unparse", ["file", "[]", "", "", "", ""], "file://[]"]',
    '["unsplit", ["file", "[]", "", "", ""], "file://[]"]',
    '["unparse", ["", "::1]", "/%7Ea", "", "q=1", "f"], "//::1]/%7Ea?q=' +
    '1#f"]',
    '["unsplit", ["", "::1]", "/%7Ea", "q=1", "f"], "//::1]/%7Ea?q=1#f"' +
    ']',
    '["unparse", ["file", "a@b@c:1", ";x", "", "q=1", "f"], "file://a@b' +
    '@c:1/;x?q=1#f"]',
    '["unsplit", ["file", "a@b@c:1", ";x", "q=1", "f"], "file://a@b@c:1' +
    '/;x?q=1#f"]',
    '["unparse", ["ftp", "@h:", "/a/./b/", "p", "q=1", "f"], "ftp://@h:' +
    '/a/./b/;p?q=1#f"]',
    '["unsplit", ["ftp", "@h:", "/a/./b/", "q=1", "f"], "ftp://@h:/a/./' +
    'b/?q=1#f"]',
    '["unparse", ["itms-services", "'#226#169#180'", "/a/./b/", "p", ""' +
    ', "f"], "itms-services://'#226#169#180'/a/./b/;p#f"]',
    '["unsplit", ["itms-services", "'#226#169#180'", "/a/./b/", "", "f"' +
    '], "itms-services://'#226#169#180'/a/./b/#f"]',
    '["unparse", ["1a", "::1]", "/a/./b/", "", "q=1", "f"], "1a://::1]/' +
    'a/./b/?q=1#f"]',
    '["unsplit", ["1a", "::1]", "/a/./b/", "q=1", "f"], "1a://::1]/a/./' +
    'b/?q=1#f"]',
    '["unparse", ["mailto", "example.com", ":", "a;b", "", ""], "mailto' +
    '://example.com/:;a;b"]',
    '["unsplit", ["mailto", "example.com", ":", "", ""], "mailto://exam' +
    'ple.com/:"]',
    '["unparse", ["svn+ssh", "'#226#132#128'x", "/a/../b", "p", "", "f"' +
    '], "svn+ssh://'#226#132#128'x/a/../b;p#f"]',
    '["unsplit", ["svn+ssh", "'#226#132#128'x", "/a/../b", "", "f"], "s' +
    'vn+ssh://'#226#132#128'x/a/../b#f"]',
    '["unparse", ["x", "h:0x1", "/", "p", "", "f"], "x://h:0x1/;p#f"]',
    '["unsplit", ["x", "h:0x1", "/", "", "f"], "x://h:0x1/#f"]',
    '["unparse", ["1a", "[::1%]", "/", "p", "", ""], "1a://[::1%]/;p"]',
    '["unsplit", ["1a", "[::1%]", "/", "", ""], "1a://[::1%]/"]',
    '["unparse", ["", "'#239#188#143'.com", "g:h", "", "", ""], "//'#239 +
    #188#143'.com/g:h"]',
    '["unsplit", ["", "'#239#188#143'.com", "g:h", "", ""], "//'#239#188 +
    #143'.com/g:h"]',
    '["unparse", ["1a", "[::1]:8080", "..", "a;b", "q=1", "f"], "1a://[' +
    '::1]:8080/..;a;b?q=1#f"]',
    '["unsplit", ["1a", "[::1]:8080", "..", "q=1", "f"], "1a://[::1]:80' +
    '80/..?q=1#f"]',
    '["unparse", ["mailto", "[1.2.3.4]", "a/b", "a;b", "q=1", ""], "mai' +
    'lto://[1.2.3.4]/a/b;a;b?q=1"]',
    '["unsplit", ["mailto", "[1.2.3.4]", "a/b", "q=1", ""], "mailto://[' +
    '1.2.3.4]/a/b?q=1"]',
    '["unparse", ["HTTP", "[1.2.3.4]", "", "", "q=1", "f"], "HTTP://[1.' +
    '2.3.4]?q=1#f"]',
    '["unsplit", ["HTTP", "[1.2.3.4]", "", "q=1", "f"], "HTTP://[1.2.3.' +
    '4]?q=1#f"]',
    '["unparse", ["svn+ssh", "[::1]", ":", "a;b", "q=1", "f"], "svn+ssh' +
    '://[::1]/:;a;b?q=1#f"]',
    '["unsplit", ["svn+ssh", "[::1]", ":", "q=1", "f"], "svn+ssh://[::1' +
    ']/:?q=1#f"]',
    '["unparse", ["file", "[fe80::1%Eth0]:1", "./g", "", "q=1", ""], "f' +
    'ile://[fe80::1%Eth0]:1/./g?q=1"]',
    '["unsplit", ["file", "[fe80::1%Eth0]:1", "./g", "q=1", ""], "file:' +
    '//[fe80::1%Eth0]:1/./g?q=1"]',
    '["unparse", ["a.b-c+d", "a[::1]", "./g", "a;b", "", ""], "a.b-c+d:' +
    '//a[::1]/./g;a;b"]',
    '["unsplit", ["a.b-c+d", "a[::1]", "./g", "", ""], "a.b-c+d://a[::1' +
    ']/./g"]',
    '["unparse", ["itms-services", "[fe80::1%Eth0]:1", "/", "p", "q=1",' +
    ' "f"], "itms-services://[fe80::1%Eth0]:1/;p?q=1#f"]',
    '["unsplit", ["itms-services", "[fe80::1%Eth0]:1", "/", "q=1", "f"]' +
    ', "itms-services://[fe80::1%Eth0]:1/?q=1#f"]',
    '["unparse", ["itms-services", "h'#239#188#160'i", "/a/../b", "a;b"' +
    ', "q=1", ""], "itms-services://h'#239#188#160'i/a/../b;a;b?q=1"]',
    '["unsplit", ["itms-services", "h'#239#188#160'i", "/a/../b", "q=1"' +
    ', ""], "itms-services://h'#239#188#160'i/a/../b?q=1"]',
    '["unparse", ["HTTP", "h'#239#188#160'i", "...", "", "", "f"], "HTT' +
    'P://h'#239#188#160'i/...#f"]',
    '["unsplit", ["HTTP", "h'#239#188#160'i", "...", "", "f"], "HTTP://' +
    'h'#239#188#160'i/...#f"]',
    '["unparse", ["itms-services", "h:99999999999999999999", ";x", "a;b' +
    '", "", ""], "itms-services://h:99999999999999999999/;x;a;b"]',
    '["unsplit", ["itms-services", "h:99999999999999999999", ";x", "", ' +
    '""], "itms-services://h:99999999999999999999/;x"]',
    '["unparse", ["https", "a@b@c:1", "/a/../b", "a;b", "q=1", "f"], "h' +
    'ttps://a@b@c:1/a/../b;a;b?q=1#f"]',
    '["unsplit", ["https", "a@b@c:1", "/a/../b", "q=1", "f"], "https://' +
    'a@b@c:1/a/../b?q=1#f"]',
    '["unparse", ["tel", "[v.a]", "///", "", "q=1", "f"], "tel://[v.a]/' +
    '//?q=1#f"]',
    '["unsplit", ["tel", "[v.a]", "///", "q=1", "f"], "tel://[v.a]///?q' +
    '=1#f"]',
    '["unparse", ["h_t", "example.com", "/%7Ea", "a;b", "", "f"], "h_t:' +
    '//example.com/%7Ea;a;b#f"]',
    '["unsplit", ["h_t", "example.com", "/%7Ea", "", "f"], "h_t://examp' +
    'le.com/%7Ea#f"]',
    '["unparse", ["h_t", ":p@h", "", "a;b", "", ""], "h_t://:p@h/;a;b"]',
    '["unsplit", ["h_t", ":p@h", "", "", ""], "h_t://:p@h"]',
    '["unparse", ["", "User:pa:ss@Host.org:80", "../..", "a;b", "q=1", ' +
    '""], "//User:pa:ss@Host.org:80/../..;a;b?q=1"]',
    '["unsplit", ["", "User:pa:ss@Host.org:80", "../..", "q=1", ""], "/' +
    '/User:pa:ss@Host.org:80/../..?q=1"]',
    '["unparse", ["svn+ssh", "'#226#169#180'", "../..", "a;b", "q=1", "' +
    'f"], "svn+ssh://'#226#169#180'/../..;a;b?q=1#f"]',
    '["unsplit", ["svn+ssh", "'#226#169#180'", "../..", "q=1", "f"], "s' +
    'vn+ssh://'#226#169#180'/../..?q=1#f"]',
    '["unparse", ["http", "a[::1]", ":", "a;b", "", "f"], "http://a[::1' +
    ']/:;a;b#f"]',
    '["unsplit", ["http", "a[::1]", ":", "", "f"], "http://a[::1]/:#f"]',
    '["unparse", ["sip", "'#226#132#128'x", "/..", "", "", "f"], "sip:/' +
    '/'#226#132#128'x/..#f"]',
    '["unsplit", ["sip", "'#226#132#128'x", "/..", "", "f"], "sip://'#226 +
    #132#128'x/..#f"]',
    '["unparse", ["x", "a'#204#129'.b", "", "p", "", "f"], "x://a'#204#129 +
    '.b/;p#f"]',
    '["unsplit", ["x", "a'#204#129'.b", "", "", "f"], "x://a'#204#129'.' +
    'b#f"]',
    '["unparse", ["h_t", "example.com", "a/b", "", "q=1", ""], "h_t://e' +
    'xample.com/a/b?q=1"]',
    '["unsplit", ["h_t", "example.com", "a/b", "q=1", ""], "h_t://examp' +
    'le.com/a/b?q=1"]',
    '["unparse", ["", "[v1.Fe]", "///", "", "q=1", "f"], "//[v1.Fe]///?' +
    'q=1#f"]',
    '["unsplit", ["", "[v1.Fe]", "///", "q=1", "f"], "//[v1.Fe]///?q=1#' +
    'f"]',
    '["unparse", ["1a", "[::ffff:1.2.3.4]", "///", "p", "", ""], "1a://' +
    '[::ffff:1.2.3.4]///;p"]',
    '["unsplit", ["1a", "[::ffff:1.2.3.4]", "///", "", ""], "1a://[::ff' +
    'ff:1.2.3.4]///"]',
    '["unparse", ["1a", "h:65536", "/a;p", "a;b", "", ""], "1a://h:6553' +
    '6/a;p;a;b"]',
    '["unsplit", ["1a", "h:65536", "/a;p", "", ""], "1a://h:65536/a;p"]',
    '["unparse", ["file", ":p@h", ":", "", "q=1", ""], "file://:p@h/:?q' +
    '=1"]',
    '["unsplit", ["file", ":p@h", ":", "q=1", ""], "file://:p@h/:?q=1"]',
    '["unparse", ["tel", "'#226#129#136'", "/a b", "", "", "f"], "tel:/' +
    '/'#226#129#136'/a b#f"]',
    '["unsplit", ["tel", "'#226#129#136'", "/a b", "", "f"], "tel://'#226 +
    #129#136'/a b#f"]',
    '["unparse", ["http", "'#226#129#136'", "a/b", "", "", ""], "http:/' +
    '/'#226#129#136'/a/b"]',
    '["unsplit", ["http", "'#226#129#136'", "a/b", "", ""], "http://'#226 +
    #129#136'/a/b"]',
    '["unparse", ["mailto", "h:-1", "/'#195#169'", "a;b", "q=1", ""], "' +
    'mailto://h:-1/'#195#169';a;b?q=1"]',
    '["unsplit", ["mailto", "h:-1", "/'#195#169'", "q=1", ""], "mailto:' +
    '//h:-1/'#195#169'?q=1"]',
    '["unparse", ["tel", "%41.com", "g;x=1/../y", "a;b", "", ""], "tel:' +
    '//%41.com/g;x=1/../y;a;b"]',
    '["unsplit", ["tel", "%41.com", "g;x=1/../y", "", ""], "tel://%41.c' +
    'om/g;x=1/../y"]',
    '["unparse", ["https", "[::1]:8080", "..", "a;b", "q=1", ""], "http' +
    's://[::1]:8080/..;a;b?q=1"]',
    '["unsplit", ["https", "[::1]:8080", "..", "q=1", ""], "https://[::' +
    '1]:8080/..?q=1"]',
    '["unparse", ["1a", "'#226#132#128'x", "...", "", "q=1", ""], "1a:/' +
    '/'#226#132#128'x/...?q=1"]',
    '["unsplit", ["1a", "'#226#132#128'x", "...", "q=1", ""], "1a://'#226 +
    #132#128'x/...?q=1"]',
    '["unparse", ["https", "[v.a]", "/..", "a;b", "q=1", "f"], "https:/' +
    '/[v.a]/..;a;b?q=1#f"]',
    '["unsplit", ["https", "[v.a]", "/..", "q=1", "f"], "https://[v.a]/' +
    '..?q=1#f"]',
    '["unparse", ["x", "h:65535", "/", "p", "", "f"], "x://h:65535/;p#f' +
    '"]',
    '["unsplit", ["x", "h:65535", "/", "", "f"], "x://h:65535/#f"]',
    '["unparse", ["h_t", "h:''", "/%7Ea", "p", "q=1", ""], "h_t://h:''/' +
    '%7Ea;p?q=1"]',
    '["unsplit", ["h_t", "h:''", "/%7Ea", "q=1", ""], "h_t://h:''/%7Ea?' +
    'q=1"]',
    '["unparse", ["x", "@h:", "/a//b", "", "", "f"], "x://@h:/a//b#f"]',
    '["unsplit", ["x", "@h:", "/a//b", "", "f"], "x://@h:/a//b#f"]',
    '["unparse", ["svn+ssh", "[1.2.3.4]", "/..", "a;b", "", "f"], "svn+' +
    'ssh://[1.2.3.4]/..;a;b#f"]',
    '["unsplit", ["svn+ssh", "[1.2.3.4]", "/..", "", "f"], "svn+ssh://[' +
    '1.2.3.4]/..#f"]',
    '["unparse", ["itms-services", "b'#195#188'cher.de", ";x", "p", "",' +
    ' "f"], "itms-services://b'#195#188'cher.de/;x;p#f"]',
    '["unsplit", ["itms-services", "b'#195#188'cher.de", ";x", "", "f"]' +
    ', "itms-services://b'#195#188'cher.de/;x#f"]',
    '["unparse", ["file", "h:65535", "g;x=1/../y", "p", "", "f"], "file' +
    '://h:65535/g;x=1/../y;p#f"]',
    '["unsplit", ["file", "h:65535", "g;x=1/../y", "", "f"], "file://h:' +
    '65535/g;x=1/../y#f"]',
    '["unparse", ["x", "h:-1", ":", "p", "", "f"], "x://h:-1/:;p#f"]',
    '["unsplit", ["x", "h:-1", ":", "", "f"], "x://h:-1/:#f"]',
    '["unparse", ["http", "h:'#217#161'", "...", "", "q=1", "f"], "http' +
    '://h:'#217#161'/...?q=1#f"]',
    '["unsplit", ["http", "h:'#217#161'", "...", "q=1", "f"], "http://h' +
    ':'#217#161'/...?q=1#f"]',
    '["unparse", ["h_t", "a@b@c:1", "../..", "a;b", "", "f"], "h_t://a@' +
    'b@c:1/../..;a;b#f"]',
    '["unsplit", ["h_t", "a@b@c:1", "../..", "", "f"], "h_t://a@b@c:1/.' +
    './..#f"]',
    '["unparse", ["x", "[1.2.3.4]", "/a/./b/", "a;b", "q=1", ""], "x://' +
    '[1.2.3.4]/a/./b/;a;b?q=1"]',
    '["unsplit", ["x", "[1.2.3.4]", "/a/./b/", "q=1", ""], "x://[1.2.3.' +
    '4]/a/./b/?q=1"]',
    '["unparse", ["1a", "[]", "//x", "", "", ""], "1a://[]//x"]',
    '["unsplit", ["1a", "[]", "//x", "", ""], "1a://[]//x"]',
    '["unparse", ["x", "[v.a]", "...", "", "q=1", "f"], "x://[v.a]/...?' +
    'q=1#f"]',
    '["unsplit", ["x", "[v.a]", "...", "q=1", "f"], "x://[v.a]/...?q=1#' +
    'f"]',
    '["unparse", ["ftp", "a'#204#129'.b", "a/b", "p", "q=1", ""], "ftp:' +
    '//a'#204#129'.b/a/b;p?q=1"]',
    '["unsplit", ["ftp", "a'#204#129'.b", "a/b", "q=1", ""], "ftp://a'#204 +
    #129'.b/a/b?q=1"]',
    '["unparse", ["mailto", "h'#239#188#160'i", "/", "a;b", "", ""], "m' +
    'ailto://h'#239#188#160'i/;a;b"]',
    '["unsplit", ["mailto", "h'#239#188#160'i", "/", "", ""], "mailto:/' +
    '/h'#239#188#160'i/"]',
    '["unparse", ["a.b-c+d", "[g::]", "//x", "a;b", "", "f"], "a.b-c+d:' +
    '//[g::]//x;a;b#f"]',
    '["unsplit", ["a.b-c+d", "[g::]", "//x", "", "f"], "a.b-c+d://[g::]' +
    '//x#f"]',
    '["unparse", ["svn+ssh", "[v.a]", ".", "p", "q=1", "f"], "svn+ssh:/' +
    '/[v.a]/.;p?q=1#f"]',
    '["unsplit", ["svn+ssh", "[v.a]", ".", "q=1", "f"], "svn+ssh://[v.a' +
    ']/.?q=1#f"]',
    '["unparse", ["1a", "h:-1", "/a/./b/", "", "", "f"], "1a://h:-1/a/.' +
    '/b/#f"]',
    '["unsplit", ["1a", "h:-1", "/a/./b/", "", "f"], "1a://h:-1/a/./b/#' +
    'f"]',
    '["unparse", ["ftp", "h:99999999999999999999", "/..", "p", "q=1", "' +
    '"], "ftp://h:99999999999999999999/..;p?q=1"]',
    '["unsplit", ["ftp", "h:99999999999999999999", "/..", "q=1", ""], "' +
    'ftp://h:99999999999999999999/..?q=1"]',
    '["unparse", ["https", "EXAMPLE.'#195#132'", "//x", "a;b", "", ""],' +
    ' "https://EXAMPLE.'#195#132'//x;a;b"]',
    '["unsplit", ["https", "EXAMPLE.'#195#132'", "//x", "", ""], "https' +
    '://EXAMPLE.'#195#132'//x"]',
    '["unparse", ["ftp", "'#239#188#143'.com", "/a b", "p", "q=1", ""],' +
    ' "ftp://'#239#188#143'.com/a b;p?q=1"]',
    '["unsplit", ["ftp", "'#239#188#143'.com", "/a b", "q=1", ""], "ftp' +
    '://'#239#188#143'.com/a b?q=1"]',
    '["unparse", ["1a", "@h:", "/a;p/b", "a;b", "", "f"], "1a://@h:/a;p' +
    '/b;a;b#f"]',
    '["unsplit", ["1a", "@h:", "/a;p/b", "", "f"], "1a://@h:/a;p/b#f"]',
    '["unparse", ["HTTP", "[v.a]", "g;x=1/../y", "a;b", "", "f"], "HTTP' +
    '://[v.a]/g;x=1/../y;a;b#f"]',
    '["unsplit", ["HTTP", "[v.a]", "g;x=1/../y", "", "f"], "HTTP://[v.a' +
    ']/g;x=1/../y#f"]',
    '["unparse", ["sip", "[::1]", "g:h", "a;b", "q=1", ""], "sip://[::1' +
    ']/g:h;a;b?q=1"]',
    '["unsplit", ["sip", "[::1]", "g:h", "q=1", ""], "sip://[::1]/g:h?q' +
    '=1"]',
    '["unparse", ["file", "u@h", "//x", "", "", "f"], "file://u@h//x#f"' +
    ']',
    '["unsplit", ["file", "u@h", "//x", "", "f"], "file://u@h//x#f"]',
    '["unparse", ["file", "[::1]:8080", "/a/./b/", "", "", ""], "file:/' +
    '/[::1]:8080/a/./b/"]',
    '["unsplit", ["file", "[::1]:8080", "/a/./b/", "", ""], "file://[::' +
    '1]:8080/a/./b/"]',
    '["unparse", ["a.b-c+d", "[::1]x", "//x", "a;b", "", "f"], "a.b-c+d' +
    '://[::1]x//x;a;b#f"]',
    '["unsplit", ["a.b-c+d", "[::1]x", "//x", "", "f"], "a.b-c+d://[::1' +
    ']x//x#f"]',
    '["unparse", ["tel", "a[::1]", "/a;p/b", "a;b", "", ""], "tel://a[:' +
    ':1]/a;p/b;a;b"]',
    '["unsplit", ["tel", "a[::1]", "/a;p/b", "", ""], "tel://a[::1]/a;p' +
    '/b"]',
    '["unparse", ["a.b-c+d", "'#239#188#143'.com", "", "", "q=1", ""], ' +
    '"a.b-c+d://'#239#188#143'.com?q=1"]',
    '["unsplit", ["a.b-c+d", "'#239#188#143'.com", "", "q=1", ""], "a.b' +
    '-c+d://'#239#188#143'.com?q=1"]',
    '["unparse", ["HTTP", "EXAMPLE.'#195#132'", "/a/./b/", "a;b", "", "' +
    '"], "HTTP://EXAMPLE.'#195#132'/a/./b/;a;b"]',
    '["unsplit", ["HTTP", "EXAMPLE.'#195#132'", "/a/./b/", "", ""], "HT' +
    'TP://EXAMPLE.'#195#132'/a/./b/"]',
    '["unparse", ["h_t", "[1.2.3.4]", "g:h", "a;b", "", ""], "h_t://[1.' +
    '2.3.4]/g:h;a;b"]',
    '["unsplit", ["h_t", "[1.2.3.4]", "g:h", "", ""], "h_t://[1.2.3.4]/' +
    'g:h"]',
    '["unparse", ["file", "h: 80", "a/b", "a;b", "", "f"], "file://h: 8' +
    '0/a/b;a;b#f"]',
    '["unsplit", ["file", "h: 80", "a/b", "", "f"], "file://h: 80/a/b#f' +
    '"]',
    '["unparse", ["tel", "[::1]:8080", "./g", "", "q=1", "f"], "tel://[' +
    '::1]:8080/./g?q=1#f"]',
    '["unsplit", ["tel", "[::1]:8080", "./g", "q=1", "f"], "tel://[::1]' +
    ':8080/./g?q=1#f"]',
    '["unparse", ["sip", "@h:", "/a/b", "p", "", ""], "sip://@h:/a/b;p"' +
    ']',
    '["unsplit", ["sip", "@h:", "/a/b", "", ""], "sip://@h:/a/b"]',
    '["unparse", ["https", "[v.a]", "/a/../b", "", "q=1", "f"], "https:' +
    '//[v.a]/a/../b?q=1#f"]',
    '["unsplit", ["https", "[v.a]", "/a/../b", "q=1", "f"], "https://[v' +
    '.a]/a/../b?q=1#f"]',
    '["unparse", ["ftp", "[::1", "./g", "p", "", ""], "ftp://[::1/./g;p' +
    '"]',
    '["unsplit", ["ftp", "[::1", "./g", "", ""], "ftp://[::1/./g"]',
    '["unparse", ["h_t", "h:65536", "/a;p/b", "a;b", "q=1", ""], "h_t:/' +
    '/h:65536/a;p/b;a;b?q=1"]',
    '["unsplit", ["h_t", "h:65536", "/a;p/b", "q=1", ""], "h_t://h:6553' +
    '6/a;p/b?q=1"]',
    '["unparse", ["sip", "[1.2.3.4]", "/", "a;b", "q=1", ""], "sip://[1' +
    '.2.3.4]/;a;b?q=1"]',
    '["unsplit", ["sip", "[1.2.3.4]", "/", "q=1", ""], "sip://[1.2.3.4]' +
    '/?q=1"]',
    '["unparse", ["svn+ssh", "%41.com", "/a;p/b", "", "q=1", "f"], "svn' +
    '+ssh://%41.com/a;p/b?q=1#f"]',
    '["unsplit", ["svn+ssh", "%41.com", "/a;p/b", "q=1", "f"], "svn+ssh' +
    '://%41.com/a;p/b?q=1#f"]',
    '["unparse", ["HTTP", "EXAMPLE.'#195#132'", "/", "p", "", "f"], "HT' +
    'TP://EXAMPLE.'#195#132'/;p#f"]',
    '["unsplit", ["HTTP", "EXAMPLE.'#195#132'", "/", "", "f"], "HTTP://' +
    'EXAMPLE.'#195#132'/#f"]',
    '["unparse", ["itms-services", "[v.a]", "", "", "q=1", "f"], "itms-' +
    'services://[v.a]?q=1#f"]',
    '["unsplit", ["itms-services", "[v.a]", "", "q=1", "f"], "itms-serv' +
    'ices://[v.a]?q=1#f"]',
    '["unparse", ["sip", "[g::]", "///", "p", "q=1", ""], "sip://[g::]/' +
    '//;p?q=1"]',
    '["unsplit", ["sip", "[g::]", "///", "q=1", ""], "sip://[g::]///?q=' +
    '1"]',
    '["unparse", ["sip", "@h:", "/a b", "", "q=1", ""], "sip://@h:/a b?' +
    'q=1"]',
    '["unsplit", ["sip", "@h:", "/a b", "q=1", ""], "sip://@h:/a b?q=1"' +
    ']',
    '["unparse", ["svn+ssh", "%41.com", "..", "", "", "f"], "svn+ssh://' +
    '%41.com/..#f"]',
    '["unsplit", ["svn+ssh", "%41.com", "..", "", "f"], "svn+ssh://%41.' +
    'com/..#f"]',
    '["unparse", ["1a", "[::1]", "/a;p", "a;b", "", ""], "1a://[::1]/a;' +
    'p;a;b"]',
    '["unsplit", ["1a", "[::1]", "/a;p", "", ""], "1a://[::1]/a;p"]',
    '["unparse", ["x", "[1.2.3.4]", "///", "", "", "f"], "x://[1.2.3.4]' +
    '///#f"]',
    '["unsplit", ["x", "[1.2.3.4]", "///", "", "f"], "x://[1.2.3.4]///#' +
    'f"]',
    '["unparse", ["1a", "::1]", "/a/./b/", "a;b", "q=1", "f"], "1a://::' +
    '1]/a/./b/;a;b?q=1#f"]',
    '["unsplit", ["1a", "::1]", "/a/./b/", "q=1", "f"], "1a://::1]/a/./' +
    'b/?q=1#f"]',
    '["unparse", ["ftp", "b'#195#188'cher.de", "g;x=1/../y", "p", "", "' +
    '"], "ftp://b'#195#188'cher.de/g;x=1/../y;p"]',
    '["unsplit", ["ftp", "b'#195#188'cher.de", "g;x=1/../y", "", ""], "' +
    'ftp://b'#195#188'cher.de/g;x=1/../y"]',
    '["unparse", ["x", "h:65536", "/", "", "q=1", "f"], "x://h:65536/?q' +
    '=1#f"]',
    '["unsplit", ["x", "h:65536", "/", "q=1", "f"], "x://h:65536/?q=1#f' +
    '"]',
    '["unparse", ["x", "h:''", ";x", "", "q=1", ""], "x://h:''/;x?q=1"]',
    '["unsplit", ["x", "h:''", ";x", "q=1", ""], "x://h:''/;x?q=1"]',
    '["unparse", ["x", "h:0x1", "/a/./b/", "p", "", ""], "x://h:0x1/a/.' +
    '/b/;p"]',
    '["unsplit", ["x", "h:0x1", "/a/./b/", "", ""], "x://h:0x1/a/./b/"]',
    '["unparse", ["ftp", "[::1%]", "..", "", "q=1", "f"], "ftp://[::1%]' +
    '/..?q=1#f"]',
    '["unsplit", ["ftp", "[::1%]", "..", "q=1", "f"], "ftp://[::1%]/..?' +
    'q=1#f"]',
    '["quote_plus", ["'#226#130#172'=", ""], "%E2%82%AC%3D"]',
    '["quote_plus", ["'#226#130#172'=", "", "latin-1", "replace"], "%3F' +
    '%3D"]',
    '["quote", ["-'#226#130#172'%41/'#226#130#172'%41", "&="], "-%E2%82' +
    '%AC%2541%2F%E2%82%AC%2541"]',
    '["quote_plus", ["-'#226#130#172'%41/'#226#130#172'%41", "&=", "koi' +
    '8-r", "replace"], "-%3F%2541%2F%3F%2541"]',
    '["quote_plus", ["'#127'~", "/"], "%7F~"]',
    '["quote", ["'#127'~", "/", "koi8-r", "ignore"], "%7F~"]',
    '["quote", ["%'#226#130#172'~", "&="], "%25%E2%82%AC~"]',
    '["quote", ["%'#226#130#172'~", "&=", "utf-8", "backslashreplace"],' +
    ' "%25%E2%82%AC~"]',
    '["quote", ["%'#208#182#208#182#226#130#172'", "&="], "%25%D0%B6%D0' +
    '%B6%E2%82%AC"]',
    '["quote", ["%'#208#182#208#182#226#130#172'", "&=", "latin-1", "re' +
    'place"], "%25%3F%3F%3F"]',
    '["quote_plus", ["'#240#159#152#128'_a%C3%A90/", "'#195#169'%"], "%' +
    'F0%9F%98%80_a%C3%A90%2F"]',
    '["quote", ["'#240#159#152#128'_a%C3%A90/", "'#195#169'%", "shift_j' +
    'is", "replace"], "%3F_a%C3%A90%2F"]',
    '["quote", ["-%41%41'#127'%Z&'#127'", "&="], "-%2541%2541%7F%25Z&%7' +
    'F"]',
    '["quote_plus", ["-%41%41'#127'%Z&'#127'", "&=", "koi8-r", "ignore"' +
    '], "-%2541%2541%7F%25Z&%7F"]',
    '["quote", ["\n\\+%4%c3%FF%2B\n", "~/+ "], "%0A%5C+%254%25c3%25FF%2' +
    '52B%0A"]',
    '["quote", ["\n\\+%4%c3%FF%2B\n", "~/+ ", "utf-16-le", "backslashre' +
    'place"], "%0A%00%5C%00+%00%25%004%00%25%00c%003%00%25%00F%00F%00%2' +
    '5%002%00B%00%0A%00"]',
    '["quote_plus", ["\\\" %zz.", "~/+ "], "%5C%22+%25zz."]',
    '["quote", ["\\\" %zz.", "~/+ ", "utf-16-le", "backslashreplace"], ' +
    '"%5C%00%22%00 %00%25%00z%00z%00.%00"]',
    '["quote_plus", ["%%00%2B-& \n'#208#182'", "~/+ "], "%25%2500%252B-' +
    '%26+%0A%D0%B6"]',
    '["quote_plus", ["%%00%2B-& \n'#208#182'", "~/+ ", "cp1252", "stric' +
    't"], {"error": "''charmap'' codec can''t encode character ''\\u043' +
    '6'' in position 11: character maps to <undefined>"}]',
    '["quote", ["%80%81%c3a", ""], "%2580%2581%25c3a"]',
    '["quote_plus", ["%80%81%c3a", "", "shift_jis", "strict"], "%2580%2' +
    '581%25c3a"]',
    '["quote", ["", "~/+ "], ""]',
    '["quote", ["", "~/+ ", "koi8-r", "ignore"], ""]',
    '["quote", ["\\&%&;", "/"], "%5C%26%25%26%3B"]',
    '["quote_plus", ["\\&%&;", "/", "shift_jis", "replace"], "%5C%26%25' +
    '%26%3B"]',
    '["quote", ["'#195#169'.'#208#182'%2B% ", "&="], "%C3%A9.%D0%B6%252' +
    'B%25%20"]',
    '["quote", ["'#195#169'.'#208#182'%2B% ", "&=", "utf-16-le", "backs' +
    'lashreplace"], "%E9%00.%006%04%25%002%00B%00%25%00%20%00"]',
    '["quote", ["%C3%A9/_%00/\\ ", "/"], "%25C3%25A9/_%2500/%5C%20"]',
    '["quote", ["%C3%A9/_%00/\\ ", "/", "shift_jis", "strict"], "%25C3%' +
    '25A9/_%2500/%5C%20"]',
    '["quote", ["/&%&==%C3%A9", "'#195#169'%"], "%2F%26%%26%3D%3D%C3%A9' +
    '"]',
    '["quote_plus", ["/&%&==%C3%A9", "'#195#169'%", "latin-1", "ignore"' +
    '], "%2F%26%%26%3D%3D%C3%A9"]',
    '["quote", ["", ""], ""]',
    '["quote_plus", ["", "", "shift_jis", "strict"], ""]',
    '["quote", ["'#195#169'%E2%82", "/"], "%C3%A9%25E2%2582"]',
    '["quote_plus", ["'#195#169'%E2%82", "/", "utf-16-le", "backslashre' +
    'place"], "%E9%00%25%00E%002%00%25%008%002%00"]',
    '["quote", ["%26", "&="], "%2526"]',
    '["quote_plus", ["%26", "&=", "ascii", "strict"], "%2526"]',
    '["quote", ["", ""], ""]',
    '["quote_plus", ["", "", "utf-16-le", "replace"], ""]',
    '["quote_plus", ["/%00/\n\"", "~/+ "], "/%2500/%0A%22"]',
    '["quote", ["/%00/\n\"", "~/+ ", "latin-1", "ignore"], "/%2500/%0A%' +
    '22"]',
    '["quote", ["%80%81%zz-\"%4", "&="], "%2580%2581%25zz-%22%254"]',
    '["quote", ["%80%81%zz-\"%4", "&=", "cp1252", "replace"], "%2580%25' +
    '81%25zz-%22%254"]',
    '["quote", ["%4=", "'#195#169'%"], "%4%3D"]',
    '["quote", ["%4=", "'#195#169'%", "utf-16-le", "strict"], "%%004%00' +
    '%3D%00"]',
    '["quote_plus", ["==", "&="], "=="]',
    '["quote", ["==", "&=", "utf-16-le", "ignore"], "=%00=%00"]',
    '["quote", ["&''%2B", "'#195#169'%"], "%26%27%2B"]',
    '["quote_plus", ["&''%2B", "'#195#169'%", "utf-16-le", "replace"], ' +
    '"%26%00%27%00%%002%00B%00"]',
    '["quote_plus", ["+/", ""], "%2B%2F"]',
    '["quote", ["+/", "", "latin-1", "backslashreplace"], "%2B%2F"]',
    '["quote_plus", ["%zz", "&="], "%25zz"]',
    '["quote", ["%zz", "&=", "cp1252", "strict"], "%25zz"]',
    '["quote_plus", ["", "&="], ""]',
    '["quote", ["", "&=", "ascii", "ignore"], ""]',
    '["quote_plus", ["a\"%F0%9F%98%80/", "/"], "a%22%25F0%259F%2598%258' +
    '0/"]',
    '["quote_plus", ["a\"%F0%9F%98%80/", "/", "utf-8", "replace"], "a%2' +
    '2%25F0%259F%2598%2580/"]',
    '["quote_plus", ["%41 %E2%82=+", "'#195#169'%"], "%41+%E2%82%3D%2B"' +
    ']',
    '["quote", ["%41 %E2%82=+", "'#195#169'%", "ascii", "ignore"], "%41' +
    '%20%E2%82%3D%2B"]',
    '["quote", ["''.%26'#208#182'%\"%zz'#208#182'", ""], "%27.%2526%D0%' +
    'B6%25%22%25zz%D0%B6"]',
    '["quote", ["''.%26'#208#182'%\"%zz'#208#182'", "", "utf-16-le", "r' +
    'eplace"], "%27%00.%00%25%002%006%006%04%25%00%22%00%25%00z%00z%006' +
    '%04"]',
    '["quote_plus", [".%zz%26&", ""], ".%25zz%2526%26"]',
    '["quote", [".%zz%26&", "", "utf-8", "backslashreplace"], ".%25zz%2' +
    '526%26"]',
    '["quote", ["&+%c3~%c3/%80%81 ", "'#195#169'%"], "%26%2B%c3~%c3%2F%' +
    '80%81%20"]',
    '["quote", ["&+%c3~%c3/%80%81 ", "'#195#169'%", "latin-1", "replace' +
    '"], "%26%2B%c3~%c3%2F%80%81%20"]',
    '["quote_plus", ["", "&="], ""]',
    '["quote_plus", ["", "&=", "utf-8", "replace"], ""]',
    '["quote", ["0&", "'#195#169'%"], "0%26"]',
    '["quote", ["0&", "'#195#169'%", "latin-1", "strict"], "0%26"]',
    '["quote", ["%c3", ""], "%25c3"]',
    '["quote_plus", ["%c3", "", "koi8-r", "strict"], "%25c3"]',
    '["quote", ["''", ""], "%27"]',
    '["quote_plus", ["''", "", "koi8-r", "ignore"], "%27"]',
    '["quote_plus", ["'#226#130#172'0%00Z~", "/"], "%E2%82%AC0%2500Z~"]',
    '["quote", ["'#226#130#172'0%00Z~", "/", "utf-16-le", "strict"], "%' +
    'AC%200%00%25%000%000%00Z%00~%00"]',
    '["quote", ["''%4'#195#169'%zz%E2%82./", "'#195#169'%"], "%27%4%C3%' +
    'A9%zz%E2%82.%2F"]',
    '["quote", ["''%4'#195#169'%zz%E2%82./", "'#195#169'%", "utf-16-le"' +
    ', "replace"], "%27%00%%004%00%E9%00%%00z%00z%00%%00E%002%00%%008%0' +
    '02%00.%00%2F%00"]',
    '["quote", ["~0+%C3%A9%\\\\", "/"], "~0%2B%25C3%25A9%25%5C%5C"]',
    '["quote_plus", ["~0+%C3%A9%\\\\", "/", "shift_jis", "backslashrepl' +
    'ace"], "~0%2B%25C3%25A9%25%5C%5C"]',
    '["quote", ["\\ %\n.'#240#159#152#128'", "'#195#169'%"], "%5C%20%%0' +
    'A.%F0%9F%98%80"]',
    '["quote", ["\\ %\n.'#240#159#152#128'", "'#195#169'%", "UTF8", "st' +
    'rict"], "%5C%20%%0A.%F0%9F%98%80"]',
    '["quote", ["%zz%F0%9F%98%80'#127#240#159#152#128#127'%E2%82", "&="' +
    '], "%25zz%25F0%259F%2598%2580%7F%F0%9F%98%80%7F%25E2%2582"]',
    '["quote", ["%zz%F0%9F%98%80'#127#240#159#152#128#127'%E2%82", "&="' +
    ', "utf-8", "strict"], "%25zz%25F0%259F%2598%2580%7F%F0%9F%98%80%7F' +
    '%25E2%2582"]',
    '["quote_plus", ["%zz", "'#195#169'%"], "%zz"]',
    '["quote", ["%zz", "'#195#169'%", "ascii", "ignore"], "%zz"]',
    '["quote", ["\n%E2%82+-'';'#240#159#152#128'=", "&="], "%0A%25E2%25' +
    '82%2B-%27%3B%F0%9F%98%80="]',
    '["quote_plus", ["\n%E2%82+-'';'#240#159#152#128'=", "&=", "utf-8",' +
    ' "ignore"], "%0A%25E2%2582%2B-%27%3B%F0%9F%98%80="]',
    '["quote", ["'#226#130#172'&'#127#226#130#172' +0%FF", "~/+ "], "%E' +
    '2%82%AC%26%7F%E2%82%AC +0%25FF"]',
    '["quote_plus", ["'#226#130#172'&'#127#226#130#172' +0%FF", "~/+ ",' +
    ' "latin-1", "replace"], "%3F%26%7F%3F++0%25FF"]',
    '["quote", ["%80%81", ""], "%2580%2581"]',
    '["quote", ["%80%81", "", "shift_jis", "replace"], "%2580%2581"]',
    '["quote", ["'#195#169'", "/"], "%C3%A9"]',
    '["quote", ["'#195#169'", "/", "utf-8", "ignore"], "%C3%A9"]',
    '["quote", ["", "'#195#169'%"], ""]',
    '["quote_plus", ["", "'#195#169'%", "shift_jis", "ignore"], ""]',
    '["quote_plus", ["++\"a'#208#182'%2B%E2%82", "'#195#169'%"], "%2B%2' +
    'B%22a%D0%B6%2B%E2%82"]',
    '["quote_plus", ["++\"a'#208#182'%2B%E2%82", "'#195#169'%", "UTF8",' +
    ' "strict"], "%2B%2B%22a%D0%B6%2B%E2%82"]',
    '["quote", ["\\", "'#195#169'%"], "%5C"]',
    '["quote", ["\\", "'#195#169'%", "koi8-r", "strict"], "%5C"]',
    '["quote_plus", ["-&%zz'#195#169'''Z+%80%81", ""], "-%26%25zz%C3%A9' +
    '%27Z%2B%2580%2581"]',
    '["quote", ["-&%zz'#195#169'''Z+%80%81", "", "cp1252", "backslashre' +
    'place"], "-%26%25zz%E9%27Z%2B%2580%2581"]',
    '["quote", ["+'#240#159#152#128'%26\"~", ""], "%2B%F0%9F%98%80%2526' +
    '%22~"]',
    '["quote", ["+'#240#159#152#128'%26\"~", "", "UTF8", "strict"], "%2' +
    'B%F0%9F%98%80%2526%22~"]',
    '["quote_plus", ["'''#208#182'\"", "&="], "%27%D0%B6%22"]',
    '["quote_plus", ["'''#208#182'\"", "&=", "UTF8", "replace"], "%27%D' +
    '0%B6%22"]',
    '["quote", ["%41", "'#195#169'%"], "%41"]',
    '["quote_plus", ["%41", "'#195#169'%", "utf-16-le", "ignore"], "%%0' +
    '04%001%00"]',
    '["quote_plus", ["", "&="], ""]',
    '["quote", ["", "&=", "koi8-r", "ignore"], ""]',
    '["quote", ["", ""], ""]',
    '["quote", ["", "", "utf-8", "ignore"], ""]',
    '["quote_plus", ["", "~/+ "], ""]',
    '["quote", ["", "~/+ ", "utf-16-le", "ignore"], ""]',
    '["quote_plus", ["~Z\\/%E2%82", ""], "~Z%5C%2F%25E2%2582"]',
    '["quote_plus", ["~Z\\/%E2%82", "", "utf-16-le", "replace"], "~%00Z' +
    '%00%5C%00%2F%00%25%00E%002%00%25%008%002%00"]',
    '["quote", [" /\n%4'#195#169'", "'#195#169'%"], "%20%2F%0A%4%C3%A9"' +
    ']',
    '["quote", [" /\n%4'#195#169'", "'#195#169'%", "ascii", "replace"],' +
    ' "%20%2F%0A%4%3F"]',
    '["quote", ["'#240#159#152#128#240#159#152#128#240#159#152#128'%00'#127 +
    '%F0%9F%98%80\"", ""], "%F0%9F%98%80%F0%9F%98%80%F0%9F%98%80%2500%7' +
    'F%25F0%259F%2598%2580%22"]',
    '["quote_plus", ["'#240#159#152#128#240#159#152#128#240#159#152#128 +
    '%00'#127'%F0%9F%98%80\"", "", "cp1252", "backslashreplace"], "%5CU' +
    '0001f600%5CU0001f600%5CU0001f600%2500%7F%25F0%259F%2598%2580%22"]',
    '["quote_plus", ["%C3%A9 \n/%80%81", "&="], "%25C3%25A9+%0A%2F%2580' +
    '%2581"]',
    '["quote_plus", ["%C3%A9 \n/%80%81", "&=", "utf-16-le", "ignore"], ' +
    '"%25%00C%003%00%25%00A%009%00+%00%0A%00%2F%00%25%008%000%00%25%008' +
    '%001%00"]',
    '["quote_plus", ["\"", "~/+ "], "%22"]',
    '["quote", ["\"", "~/+ ", "shift_jis", "backslashreplace"], "%22"]',
    '["quote_plus", ["_Z%C3%A9-%C3%A9%FF", ""], "_Z%25C3%25A9-%25C3%25A' +
    '9%25FF"]',
    '["quote_plus", ["_Z%C3%A9-%C3%A9%FF", "", "shift_jis", "ignore"], ' +
    '"_Z%25C3%25A9-%25C3%25A9%25FF"]',
    '["quote", ["'#208#182'%%E2%82'#240#159#152#128'0", "&="], "%D0%B6%' +
    '25%25E2%2582%F0%9F%98%800"]',
    '["quote_plus", ["'#208#182'%%E2%82'#240#159#152#128'0", "&=", "utf' +
    '-8", "strict"], "%D0%B6%25%25E2%2582%F0%9F%98%800"]',
    '["quote", [" &\"00", "&="], "%20&%2200"]',
    '["quote", [" &\"00", "&=", "cp1252", "strict"], "%20&%2200"]',
    '["quote", ["\"%c3\\", ""], "%22%25c3%5C"]',
    '["quote_plus", ["\"%c3\\", "", "shift_jis", "backslashreplace"], "' +
    '%22%25c3%5C"]',
    '["quote_plus", ["'#127'+'#195#169'%C3%A9", "&="], "%7F%2B%C3%A9%25' +
    'C3%25A9"]',
    '["quote", ["'#127'+'#195#169'%C3%A9", "&=", "latin-1", "backslashr' +
    'eplace"], "%7F%2B%E9%25C3%25A9"]',
    '["quote_plus", ["", "&="], ""]',
    '["quote_plus", ["", "&=", "koi8-r", "strict"], ""]',
    '["quote", ["'#208#182'%80%81%E2%82''\n0", ""], "%D0%B6%2580%2581%2' +
    '5E2%2582%27%0A0"]',
    '["quote_plus", ["'#208#182'%80%81%E2%82''\n0", "", "utf-16-le", "s' +
    'trict"], "6%04%25%008%000%00%25%008%001%00%25%00E%002%00%25%008%00' +
    '2%00%27%00%0A%000%00"]',
    '["quote", ["'#226#130#172#195#169'\\'#240#159#152#128'%4\\.%00", "' +
    '"], "%E2%82%AC%C3%A9%5C%F0%9F%98%80%254%5C.%2500"]',
    '["quote", ["'#226#130#172#195#169'\\'#240#159#152#128'%4\\.%00", "' +
    '", "utf-8", "replace"], "%E2%82%AC%C3%A9%5C%F0%9F%98%80%254%5C.%25' +
    '00"]',
    '["quote", ["%zz", "/"], "%25zz"]',
    '["quote_plus", ["%zz", "/", "ascii", "replace"], "%25zz"]',
    '["quote_plus", ["=0", "/"], "%3D0"]',
    '["quote_plus", ["=0", "/", "UTF8", "replace"], "%3D0"]',
    '["quote", ["%=~%00%E2%82\\", "~/+ "], "%25%3D~%2500%25E2%2582%5C"]',
    '["quote", ["%=~%00%E2%82\\", "~/+ ", "utf-16-le", "strict"], "%25%' +
    '00%3D%00~%00%25%000%000%00%25%00E%002%00%25%008%002%00%5C%00"]',
    '["quote_plus", ["+_%26  ", ""], "%2B_%2526++"]',
    '["quote", ["+_%26  ", "", "shift_jis", "replace"], "%2B_%2526%20%2' +
    '0"]',
    '["quote", ["''\\-+a%26'#127'", "'#195#169'%"], "%27%5C-%2Ba%26%7F"' +
    ']',
    '["quote", ["''\\-+a%26'#127'", "'#195#169'%", "ascii", "backslashr' +
    'eplace"], "%27%5C-%2Ba%26%7F"]',
    '["quote", ["_", ""], "_"]',
    '["quote", ["_", "", "ascii", "strict"], "_"]',
    '["quote", ["'#226#130#172'+%40", "&="], "%E2%82%AC%2B%2540"]',
    '["quote", ["'#226#130#172'+%40", "&=", "shift_jis", "ignore"], "%2' +
    'B%2540"]',
    '["quote_plus", ["", ""], ""]',
    '["quote_plus", ["", "", "latin-1", "backslashreplace"], ""]',
    '["quote", ["%C3%A9", "~/+ "], "%25C3%25A9"]',
    '["quote_plus", ["%C3%A9", "~/+ ", "utf-16-le", "strict"], "%25%00C' +
    '%003%00%25%00A%009%00"]',
    '["quote", ["%41%2B\"'#127'.%00'#195#169'", "/"], "%2541%252B%22%7F' +
    '.%2500%C3%A9"]',
    '["quote_plus", ["%41%2B\"'#127'.%00'#195#169'", "/", "ascii", "str' +
    'ict"], {"error": "''ascii'' codec can''t encode character ''\\xe9''' +
    ' in position 12: ordinal not in range(128)"}]',
    '["quote_plus", ["", "~/+ "], ""]',
    '["quote", ["", "~/+ ", "latin-1", "strict"], ""]',
    '["quote", ["'#226#130#172'_=Z\"\\/%c3", "/"], "%E2%82%AC_%3DZ%22%5' +
    'C/%25c3"]',
    '["quote", ["'#226#130#172'_=Z\"\\/%c3", "/", "koi8-r", "strict"], ' +
    '{"error": "''charmap'' codec can''t encode character ''\\u20ac'' i' +
    'n position 0: character maps to <undefined>"}]',
    '["quote", [".%2B", "'#195#169'%"], ".%2B"]',
    '["quote", [".%2B", "'#195#169'%", "cp1252", "ignore"], ".%2B"]',
    '["quote", ["%26%", ""], "%2526%25"]',
    '["quote", ["%26%", "", "utf-8", "replace"], "%2526%25"]',
    '["quote_plus", ["-'#127'a", "~/+ "], "-%7Fa"]',
    '["quote", ["-'#127'a", "~/+ ", "cp1252", "backslashreplace"], "-%7' +
    'Fa"]',
    '["quote_plus", [" _0", "'#195#169'%"], "+_0"]',
    '["quote", [" _0", "'#195#169'%", "ascii", "backslashreplace"], "%2' +
    '0_0"]',
    '["quote", [".", ""], "."]',
    '["quote_plus", [".", "", "koi8-r", "backslashreplace"], "."]',
    '["quote", ["'#195#169'%00'#195#169'%C3%A9'#195#169'%80%81", "~/+ "' +
    '], "%C3%A9%2500%C3%A9%25C3%25A9%C3%A9%2580%2581"]',
    '["quote_plus", ["'#195#169'%00'#195#169'%C3%A9'#195#169'%80%81", "' +
    '~/+ ", "cp1252", "ignore"], "%E9%2500%E9%25C3%25A9%E9%2580%2581"]',
    '["quote_plus", ["%80%81%C3%A9&'#208#182'", "/"], "%2580%2581%25C3%' +
    '25A9%26%D0%B6"]',
    '["quote_plus", ["%80%81%C3%A9&'#208#182'", "/", "cp1252", "backsla' +
    'shreplace"], "%2580%2581%25C3%25A9%26%5Cu0436"]',
    '["quote", ["='#127'a%C3%A9_", "~/+ "], "%3D%7Fa%25C3%25A9_"]',
    '["quote", ["='#127'a%C3%A9_", "~/+ ", "UTF8", "strict"], "%3D%7Fa%' +
    '25C3%25A9_"]',
    '["quote", ["/0", ""], "%2F0"]',
    '["quote", ["/0", "", "UTF8", "ignore"], "%2F0"]',
    '["quote_plus", ["0\n%zz", "'#195#169'%"], "0%0A%zz"]',
    '["quote", ["0\n%zz", "'#195#169'%", "ascii", "backslashreplace"], ' +
    '"0%0A%zz"]',
    '["quote_plus", ["a'#226#130#172'/_", "&="], "a%E2%82%AC%2F_"]',
    '["quote_plus", ["a'#226#130#172'/_", "&=", "utf-8", "ignore"], "a%' +
    'E2%82%AC%2F_"]',
    '["quote", ["%E2%82%4%41'#127'~", "'#195#169'%"], "%E2%82%4%41%7F~"' +
    ']',
    '["quote_plus", ["%E2%82%4%41'#127'~", "'#195#169'%", "utf-8", "ign' +
    'ore"], "%E2%82%4%41%7F~"]',
    '["quote_plus", ["", "~/+ "], ""]',
    '["quote", ["", "~/+ ", "cp1252", "replace"], ""]',
    '["quote", ["%4", "&="], "%254"]',
    '["quote_plus", ["%4", "&=", "UTF8", "backslashreplace"], "%254"]',
    '["quote_plus", ["%F0%9F%98%80%c3''", "'#195#169'%"], "%F0%9F%98%80' +
    '%c3%27"]',
    '["quote", ["%F0%9F%98%80%c3''", "'#195#169'%", "cp1252", "ignore"]' +
    ', "%F0%9F%98%80%c3%27"]',
    '["quote", ["", ""], ""]',
    '["quote_plus", ["", "", "cp1252", "replace"], ""]',
    '["quote_plus", ["%80%81/", "'#195#169'%"], "%80%81%2F"]',
    '["quote", ["%80%81/", "'#195#169'%", "cp1252", "ignore"], "%80%81%' +
    '2F"]',
    '["quote_plus", ["+%F0%9F%98%80", "&="], "%2B%25F0%259F%2598%2580"]',
    '["quote_plus", ["+%F0%9F%98%80", "&=", "shift_jis", "replace"], "%' +
    '2B%25F0%259F%2598%2580"]',
    '["quote_plus", ["&", "/"], "%26"]',
    '["quote", ["&", "/", "utf-16-le", "ignore"], "%26%00"]',
    '["quote", ["/_-a%2B'#240#159#152#128'~a", "~/+ "], "/_-a%252B%F0%9' +
    'F%98%80~a"]',
    '["quote_plus", ["/_-a%2B'#240#159#152#128'~a", "~/+ ", "cp1252", "' +
    'strict"], {"error": "''charmap'' codec can''t encode character ''\' +
    '\U0001f600'' in position 7: character maps to <undefined>"}]',
    '["quote_plus", ["%F0%9F%98%80&'#240#159#152#128'=", "~/+ "], "%25F' +
    '0%259F%2598%2580%26%F0%9F%98%80%3D"]',
    '["quote", ["%F0%9F%98%80&'#240#159#152#128'=", "~/+ ", "UTF8", "ig' +
    'nore"], "%25F0%259F%2598%2580%26%F0%9F%98%80%3D"]',
    '["quote_plus", ["-&'#195#169'\\'#208#182'%%.", "/"], "-%26%C3%A9%5' +
    'C%D0%B6%25%25."]',
    '["quote_plus", ["-&'#195#169'\\'#208#182'%%.", "/", "utf-16-le", "' +
    'strict"], "-%00%26%00%E9%00%5C%006%04%25%00%25%00.%00"]',
    '["quote", ["%80%81'#226#130#172'", "&="], "%2580%2581%E2%82%AC"]',
    '["quote", ["%80%81'#226#130#172'", "&=", "cp1252", "replace"], "%2' +
    '580%2581%80"]',
    '["quote", ["_", "&="], "_"]',
    '["quote_plus", ["_", "&=", "koi8-r", "replace"], "_"]',
    '["quote_plus", [" \\", "&="], "+%5C"]',
    '["quote", [" \\", "&=", "latin-1", "backslashreplace"], "%20%5C"]',
    '["quote_plus", ["%'#127#240#159#152#128'a", "/"], "%25%7F%F0%9F%98' +
    '%80a"]',
    '["quote", ["%'#127#240#159#152#128'a", "/", "utf-16-le", "replace"' +
    '], "%25%00%7F%00%3D%D8%00%DEa%00"]',
    '["quote", ["%41", "~/+ "], "%2541"]',
    '["quote", ["%41", "~/+ ", "utf-16-le", "replace"], "%25%004%001%00' +
    '"]',
    '["quote", ["", "/"], ""]',
    '["quote_plus", ["", "/", "shift_jis", "backslashreplace"], ""]',
    '["quote_plus", ["%c3;''&%FF0%00", "/"], "%25c3%3B%27%26%25FF0%2500' +
    '"]',
    '["quote_plus", ["%c3;''&%FF0%00", "/", "UTF8", "strict"], "%25c3%3' +
    'B%27%26%25FF0%2500"]',
    '["quote_plus", ["&", "/"], "%26"]',
    '["quote", ["&", "/", "ascii", "backslashreplace"], "%26"]',
    '["quote_plus", ["Z%00_'#240#159#152#128'", ""], "Z%2500_%F0%9F%98%' +
    '80"]',
    '["quote", ["Z%00_'#240#159#152#128'", "", "latin-1", "ignore"], "Z' +
    '%2500_"]',
    '["quote", ["_Z%2B%00%zz\"&", "~/+ "], "_Z%252B%2500%25zz%22%26"]',
    '["quote", ["_Z%2B%00%zz\"&", "~/+ ", "koi8-r", "strict"], "_Z%252B' +
    '%2500%25zz%22%26"]',
    '["quote", ["\\;%00'#195#169'%2B%F0%9F%98%80%F0%9F%98%80", "'#195#169 +
    '%"], "%5C%3B%00%C3%A9%2B%F0%9F%98%80%F0%9F%98%80"]',
    '["quote_plus", ["\\;%00'#195#169'%2B%F0%9F%98%80%F0%9F%98%80", "'#195 +
    #169'%", "latin-1", "replace"], "%5C%3B%00%E9%2B%F0%9F%98%80%F0%9F%' +
    '98%80"]',
    '["quote_plus", ["\"%E2%82a", "~/+ "], "%22%25E2%2582a"]',
    '["quote_plus", ["\"%E2%82a", "~/+ ", "cp1252", "backslashreplace"]' +
    ', "%22%25E2%2582a"]',
    '["quote", ["%F0%9F%98%80%E2%82%zz\n\"Z", "&="], "%25F0%259F%2598%2' +
    '580%25E2%2582%25zz%0A%22Z"]',
    '["quote", ["%F0%9F%98%80%E2%82%zz\n\"Z", "&=", "ascii", "strict"],' +
    ' "%25F0%259F%2598%2580%25E2%2582%25zz%0A%22Z"]',
    '["quote", ["%410''", "~/+ "], "%25410%27"]',
    '["quote_plus", ["%410''", "~/+ ", "latin-1", "replace"], "%25410%2' +
    '7"]',
    '["quote_plus", ["%E2%82''~=%26'#240#159#152#128#226#130#172'", "~/' +
    '+ "], "%25E2%2582%27~%3D%2526%F0%9F%98%80%E2%82%AC"]',
    '["quote_plus", ["%E2%82''~=%26'#240#159#152#128#226#130#172'", "~/' +
    '+ ", "koi8-r", "backslashreplace"], "%25E2%2582%27~%3D%2526%5CU000' +
    '1f600%5Cu20ac"]',
    '["quote", ["'#208#182'~%zz", "'#195#169'%"], "%D0%B6~%zz"]',
    '["quote_plus", ["'#208#182'~%zz", "'#195#169'%", "koi8-r", "strict' +
    '"], "%D6~%zz"]',
    '["quote_plus", ["'#208#182'\n''", ""], "%D0%B6%0A%27"]',
    '["quote_plus", ["'#208#182'\n''", "", "ascii", "strict"], {"error"' +
    ': "''ascii'' codec can''t encode character ''\\u0436'' in position' +
    ' 0: ordinal not in range(128)"}]',
    '["quote", ["\n%F0%9F%98%80.", "~/+ "], "%0A%25F0%259F%2598%2580."]',
    '["quote_plus", ["\n%F0%9F%98%80.", "~/+ ", "latin-1", "replace"], ' +
    '"%0A%25F0%259F%2598%2580."]',
    '["quote", ["0%00%26", ""], "0%2500%2526"]',
    '["quote_plus", ["0%00%26", "", "cp1252", "backslashreplace"], "0%2' +
    '500%2526"]',
    '["quote_plus", ["%00''%00", "&="], "%2500%27%2500"]',
    '["quote_plus", ["%00''%00", "&=", "ascii", "strict"], "%2500%27%25' +
    '00"]',
    '["quote", ["~;''", "'#195#169'%"], "~%3B%27"]',
    '["quote_plus", ["~;''", "'#195#169'%", "cp1252", "strict"], "~%3B%' +
    '27"]',
    '["quote", ["'#240#159#152#128'%2B", "'#195#169'%"], "%F0%9F%98%80%' +
    '2B"]',
    '["quote_plus", ["'#240#159#152#128'%2B", "'#195#169'%", "koi8-r", ' +
    '"strict"], {"error": "''charmap'' codec can''t encode character ''' +
    '\\U0001f600'' in position 0: character maps to <undefined>"}]',
    '["quote_plus", ["%4-'#195#169'%F0%9F%98%80a", "&="], "%254-%C3%A9%' +
    '25F0%259F%2598%2580a"]',
    '["quote_plus", ["%4-'#195#169'%F0%9F%98%80a", "&=", "koi8-r", "bac' +
    'kslashreplace"], "%254-%5Cxe9%25F0%259F%2598%2580a"]',
    '["quote", [";%E2%82-%zz%\"0Z", "~/+ "], "%3B%25E2%2582-%25zz%25%22' +
    '0Z"]',
    '["quote_plus", [";%E2%82-%zz%\"0Z", "~/+ ", "utf-8", "replace"], "' +
    '%3B%25E2%2582-%25zz%25%220Z"]',
    '["quote_plus", [";'''#226#130#172'a%'#208#182'", ""], "%3B%27%E2%8' +
    '2%ACa%25%D0%B6"]',
    '["quote_plus", [";'''#226#130#172'a%'#208#182'", "", "koi8-r", "st' +
    'rict"], {"error": "''charmap'' codec can''t encode character ''\\u' +
    '20ac'' in position 2: character maps to <undefined>"}]',
    '["quote", ["&%2B'#240#159#152#128#127'%26", "&="], "&%252B%F0%9F%9' +
    '8%80%7F%2526"]',
    '["quote_plus", ["&%2B'#240#159#152#128#127'%26", "&=", "ascii", "s' +
    'trict"], {"error": "''ascii'' codec can''t encode character ''\\U0' +
    '001f600'' in position 4: ordinal not in range(128)"}]',
    '["quote", ["-%c3", "&="], "-%25c3"]',
    '["quote_plus", ["-%c3", "&=", "koi8-r", "replace"], "-%25c3"]',
    '["quote_plus", ["%41", "/"], "%2541"]',
    '["quote_plus", ["%41", "/", "ascii", "replace"], "%2541"]',
    '["quote", ["%26'#226#130#172'Z''_\n''%C3%A9", ""], "%2526%E2%82%AC' +
    'Z%27_%0A%27%25C3%25A9"]',
    '["quote", ["%26'#226#130#172'Z''_\n''%C3%A9", "", "utf-8", "backsl' +
    'ashreplace"], "%2526%E2%82%ACZ%27_%0A%27%25C3%25A9"]',
    '["quote_plus", ["a", ""], "a"]',
    '["quote", ["a", "", "latin-1", "ignore"], "a"]',
    '["quote", ["%C3%A9~+", "~/+ "], "%25C3%25A9~+"]',
    '["quote_plus", ["%C3%A9~+", "~/+ ", "ascii", "backslashreplace"], ' +
    '"%25C3%25A9~+"]',
    '["quote", ["%F0%9F%98%80=", "/"], "%25F0%259F%2598%2580%3D"]',
    '["quote_plus", ["%F0%9F%98%80=", "/", "utf-16-le", "ignore"], "%25' +
    '%00F%000%00%25%009%00F%00%25%009%008%00%25%008%000%00%3D%00"]',
    '["quote_plus", ["%26%26'#226#130#172'/&%F0%9F%98%80", "/"], "%2526' +
    '%2526%E2%82%AC/%26%25F0%259F%2598%2580"]',
    '["quote_plus", ["%26%26'#226#130#172'/&%F0%9F%98%80", "/", "latin-' +
    '1", "ignore"], "%2526%2526/%26%25F0%259F%2598%2580"]',
    '["quote_plus", [" '#226#130#172';\n%c3=%41%C3%A9", "'#195#169'%"],' +
    ' "+%E2%82%AC%3B%0A%c3%3D%41%C3%A9"]',
    '["quote_plus", [" '#226#130#172';\n%c3=%41%C3%A9", "'#195#169'%", ' +
    '"koi8-r", "backslashreplace"], "+%5Cu20ac%3B%0A%c3%3D%41%C3%A9"]',
    '["quote_plus", ["&", "&="], "&"]',
    '["quote", ["&", "&=", "utf-16-le", "ignore"], "&%00"]',
    '["quote_plus", ["'#195#169'_%zz++''", "&="], "%C3%A9_%25zz%2B%2B%2' +
    '7"]',
    '["quote", ["'#195#169'_%zz++''", "&=", "cp1252", "ignore"], "%E9_%' +
    '25zz%2B%2B%27"]',
    '["quote_plus", ["'#127#208#182'&", "/"], "%7F%D0%B6%26"]',
    '["quote_plus", ["'#127#208#182'&", "/", "ascii", "strict"], {"erro' +
    'r": "''ascii'' codec can''t encode character ''\\u0436'' in positi' +
    'on 1: ordinal not in range(128)"}]',
    '["quote_plus", [" '#127#127'\\=%2B.", "/"], "+%7F%7F%5C%3D%252B."]',
    '["quote", [" '#127#127'\\=%2B.", "/", "cp1252", "backslashreplace"' +
    '], "%20%7F%7F%5C%3D%252B."]',
    '["quote_plus", ["'#127'%C3%A9", "'#195#169'%"], "%7F%C3%A9"]',
    '["quote", ["'#127'%C3%A9", "'#195#169'%", "shift_jis", "strict"], ' +
    '"%7F%C3%A9"]',
    '["quote", ["aa;_%C3%A9%zz", "'#195#169'%"], "aa%3B_%C3%A9%zz"]',
    '["quote_plus", ["aa;_%C3%A9%zz", "'#195#169'%", "cp1252", "replace' +
    '"], "aa%3B_%C3%A9%zz"]',
    '["quote_plus", ["%zz \n-%c3%4%26''", "'#195#169'%"], "%zz+%0A-%c3%' +
    '4%26%27"]',
    '["quote_plus", ["%zz \n-%c3%4%26''", "'#195#169'%", "utf-16-le", "' +
    'strict"], "%%00z%00z%00+%00%0A%00-%00%%00c%003%00%%004%00%%002%006' +
    '%00%27%00"]',
    '["quote_plus", ["%80%81-\n%80%81\\=%C3%A9''", "/"], "%2580%2581-%0' +
    'A%2580%2581%5C%3D%25C3%25A9%27"]',
    '["quote_plus", ["%80%81-\n%80%81\\=%C3%A9''", "/", "utf-8", "ignor' +
    'e"], "%2580%2581-%0A%2580%2581%5C%3D%25C3%25A9%27"]',
    '["quote", ["%E2%82%4%F0%9F%98%80%C3%A9%F0%9F%98%80", "&="], "%25E2' +
    '%2582%254%25F0%259F%2598%2580%25C3%25A9%25F0%259F%2598%2580"]',
    '["quote", ["%E2%82%4%F0%9F%98%80%C3%A9%F0%9F%98%80", "&=", "utf-8"' +
    ', "strict"], "%25E2%2582%254%25F0%259F%2598%2580%25C3%25A9%25F0%25' +
    '9F%2598%2580"]',
    '["quote", ["/%c3''", "'#195#169'%"], "%2F%c3%27"]',
    '["quote_plus", ["/%c3''", "'#195#169'%", "ascii", "ignore"], "%2F%' +
    'c3%27"]',
    '["quote_plus", ["_%41+%C3%A9'#240#159#152#128'%C3%A9%2B%4", "'#195 +
    #169'%"], "_%41%2B%C3%A9%F0%9F%98%80%C3%A9%2B%4"]',
    '["quote", ["_%41+%C3%A9'#240#159#152#128'%C3%A9%2B%4", "'#195#169'%' +
    '", "shift_jis", "strict"], {"error": "''shift_jis'' codec can''t e' +
    'ncode character ''\\U0001f600'' in position 11: illegal multibyte ' +
    'sequence"}]',
    '["quote", ["'#240#159#152#128'''=&/", "/"], "%F0%9F%98%80%27%3D%26' +
    '/"]',
    '["quote_plus", ["'#240#159#152#128'''=&/", "/", "cp1252", "backsla' +
    'shreplace"], "%5CU0001f600%27%3D%26/"]',
    '["quote", ["~%zz%c3", "'#195#169'%"], "~%zz%c3"]',
    '["quote_plus", ["~%zz%c3", "'#195#169'%", "UTF8", "backslashreplac' +
    'e"], "~%zz%c3"]',
    '["quote_plus", ["&.0/%FF%E2%82-%26", "&="], "&.0%2F%25FF%25E2%2582' +
    '-%2526"]',
    '["quote", ["&.0/%FF%E2%82-%26", "&=", "utf-16-le", "ignore"], "&%0' +
    '0.%000%00%2F%00%25%00F%00F%00%25%00E%002%00%25%008%002%00-%00%25%0' +
    '02%006%00"]',
    '["quote", ["\"0%zz%zz='#127'/", ""], "%220%25zz%25zz%3D%7F%2F"]',
    '["quote", ["\"0%zz%zz='#127'/", "", "shift_jis", "ignore"], "%220%' +
    '25zz%25zz%3D%7F%2F"]',
    '["quote_plus", ["%F0%9F%98%80%80%81%C3%A9", "/"], "%25F0%259F%2598' +
    '%2580%2580%2581%25C3%25A9"]',
    '["quote", ["%F0%9F%98%80%80%81%C3%A9", "/", "latin-1", "strict"], ' +
    '"%25F0%259F%2598%2580%2580%2581%25C3%25A9"]',
    '["quote", ["-%2B", "'#195#169'%"], "-%2B"]',
    '["quote", ["-%2B", "'#195#169'%", "koi8-r", "backslashreplace"], "' +
    '-%2B"]',
    '["quote", ["%c3\\.-;a'#195#169'\n", ""], "%25c3%5C.-%3Ba%C3%A9%0A"' +
    ']',
    '["quote", ["%c3\\.-;a'#195#169'\n", "", "shift_jis", "ignore"], "%' +
    '25c3%5C.-%3Ba%0A"]',
    '["quote_plus", ["'#240#159#152#128'0'#208#182'%FF=&/", "~/+ "], "%' +
    'F0%9F%98%800%D0%B6%25FF%3D%26/"]',
    '["quote", ["'#240#159#152#128'0'#208#182'%FF=&/", "~/+ ", "cp1252"' +
    ', "strict"], {"error": "''charmap'' codec can''t encode character ' +
    '''\\U0001f600'' in position 0: character maps to <undefined>"}]',
    '["quote", ["%%80%81%zz~%c3", "/"], "%25%2580%2581%25zz~%25c3"]',
    '["quote_plus", ["%%80%81%zz~%c3", "/", "UTF8", "backslashreplace"]' +
    ', "%25%2580%2581%25zz~%25c3"]',
    '["quote", ["'#127'\n'#240#159#152#128'\n", "&="], "%7F%0A%F0%9F%98' +
    '%80%0A"]',
    '["quote", ["'#127'\n'#240#159#152#128'\n", "&=", "utf-16-le", "str' +
    'ict"], "%7F%00%0A%00=%D8%00%DE%0A%00"]',
    '["quote", ["; \n%%2B", "&="], "%3B%20%0A%25%252B"]',
    '["quote_plus", ["; \n%%2B", "&=", "koi8-r", "strict"], "%3B+%0A%25' +
    '%252B"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "latin-1", "replace"], ""]',
    '["unquote", [""], ""]',
    '["unquote", ["", "shift_jis", "backslashreplace"], ""]',
    '["unquote_plus", ["0.+%4%00"], "0. %4\u0000"]',
    '["unquote", ["0.+%4%00", "utf-16-le", "ignore"], "'#226#184#176#226 +
    #148#171'4"]',
    '["unquote", ["_+%2B\n%zz= %FF"], "_++\n%zz= '#239#191#189'"]',
    '["unquote", ["_+%2B\n%zz= %FF", "utf-8", "backslashreplace"], "_++' +
    '\n%zz= \\xff"]',
    '["unquote", [""], ""]',
    '["unquote", ["", "shift_jis", "ignore"], ""]',
    '["unquote_plus", ["\\%2B+\"%zz"], "\\+ \"%zz"]',
    '["unquote", ["\\%2B+\"%zz", "utf-8", "replace"], "\\++\"%zz"]',
    '["unquote", ["'#127'0Z%E2%82%c3%C3%A9%C3%A9_"], "'#127'0Z'#239#191 +
    #189#239#191#189#195#169#195#169'_"]',
    '["unquote", ["'#127'0Z%E2%82%c3%C3%A9%C3%A9_", "utf-16-le", "ignor' +
    'e"], "'#227#129#191#238#137#154#236#142#130#234#167#131#234#167#131 +
    '"]',
    '["unquote_plus", ["0'#127'+\\\\.-"], "0'#127' \\\\.-"]',
    '["unquote_plus", ["0'#127'+\\\\.-", "ascii", "strict"], "0'#127' \' +
    '\\\.-"]',
    '["unquote_plus", ["%c3%F0%9F%98%80"], "'#239#191#189#240#159#152#128 +
    '"]',
    '["unquote", ["%c3%F0%9F%98%80", "shift_jis", "strict"], {"error": ' +
    '"''shift_jis'' codec can''t decode byte 0xf0 in position 1: illega' +
    'l multibyte sequence"}]',
    '["unquote", ["%2B'#208#182'-Z-%FF%C3%A9"], "+'#208#182'-Z-'#239#191 +
    #189#195#169'"]',
    '["unquote_plus", ["%2B'#208#182'-Z-%FF%C3%A9", "shift_jis", "stric' +
    't"], {"error": "''shift_jis'' codec can''t decode byte 0xff in pos' +
    'ition 3: illegal multibyte sequence"}]',
    '["unquote", ["-"], "-"]',
    '["unquote", ["-", "latin-1", "strict"], "-"]',
    '["unquote_plus", ["\""], "\""]',
    '["unquote", ["\"", "utf-16-le", "replace"], "\""]',
    '["unquote_plus", ["''%E2%82+'#226#130#172'ZZ"], "'''#239#191#189' ' +
    #226#130#172'ZZ"]',
    '["unquote", ["''%E2%82+'#226#130#172'ZZ", "koi8-r", "replace"], "''' +
    #208#145#226#148#140'+'#226#130#172'ZZ"]',
    '["unquote_plus", ["~+'#208#182'=\n%FF/_"], "~ '#208#182'=\n'#239#191 +
    #189'/_"]',
    '["unquote_plus", ["~+'#208#182'=\n%FF/_", "koi8-r", "strict"], "~ ' +
    #208#182'=\n'#208#170'/_"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "UTF8", "strict"], ""]',
    '["unquote", ["Z_%zz%41%C3%A9\\"], "Z_%zzA'#195#169'\\"]',
    '["unquote", ["Z_%zz%41%C3%A9\\", "utf-16-le", "strict"], {"error":' +
    ' "''utf-16-le'' codec can''t decode byte 0x5c in position 8: trunc' +
    'ated data"}]',
    '["unquote_plus", ["%00%F0%9F%98%80%C3%A9%E2%82"], "\u0000'#240#159 +
    #152#128#195#169#239#191#189'"]',
    '["unquote", ["%00%F0%9F%98%80%C3%A9%E2%82", "koi8-r", "ignore"], "' +
    '\u0000'#208#159#195#183#226#137#164#226#148#128#209#134#226#149#152 +
    #208#145#226#148#140'"]',
    '["unquote", [" %FF&'#226#130#172'''"], " '#239#191#189'&'#226#130#172 +
    '''"]',
    '["unquote", [" %FF&'#226#130#172'''", "koi8-r", "replace"], " '#208 +
    #170'&'#226#130#172'''"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "latin-1", "replace"], ""]',
    '["unquote_plus", [""], ""]',
    '["unquote", ["", "koi8-r", "ignore"], ""]',
    '["unquote_plus", ["a%zz%E2%82+"], "a%zz'#239#191#189' "]',
    '["unquote", ["a%zz%E2%82+", "cp1252", "ignore"], "a%zz'#195#162#226 +
    #128#154'+"]',
    '["unquote", ["'#127#195#169'%zz%FF%C3%A9%FF%2B%C3%A9"], "'#127#195 +
    #169'%zz'#239#191#189#195#169#239#191#189'+'#195#169'"]',
    '["unquote_plus", ["'#127#195#169'%zz%FF%C3%A9%FF%2B%C3%A9", "utf-8' +
    '", "backslashreplace"], "'#127#195#169'%zz\\xff'#195#169'\\xff+'#195 +
    #169'"]',
    '["unquote", ["'#240#159#152#128'''\n%E2%82%80%81"], "'#240#159#152 +
    #128'''\n'#226#130#128#239#191#189'"]',
    '["unquote_plus", ["'#240#159#152#128'''\n%E2%82%80%81", "UTF8", "i' +
    'gnore"], "'#240#159#152#128'''\n'#226#130#128'"]',
    '["unquote", ["'#195#169'\\%zza"], "'#195#169'\\%zza"]',
    '["unquote_plus", ["'#195#169'\\%zza", "shift_jis", "backslashrepla' +
    'ce"], "'#195#169'\\%zza"]',
    '["unquote", [""], ""]',
    '["unquote", ["", "utf-16-le", "replace"], ""]',
    '["unquote", [".%F0%9F%98%80'#195#169'\\;;'#195#169'"], ".'#240#159 +
    #152#128#195#169'\\;;'#195#169'"]',
    '["unquote", [".%F0%9F%98%80'#195#169'\\;;'#195#169'", "shift_jis",' +
    ' "replace"], ".'#239#191#189#230#178#189#239#191#189#195#169'\\;;'#195 +
    #169'"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "ascii", "backslashreplace"], ""]',
    '["unquote", [""], ""]',
    '["unquote", ["", "UTF8", "replace"], ""]',
    '["unquote_plus", [""], ""]',
    '["unquote", ["", "utf-8", "backslashreplace"], ""]',
    '["unquote_plus", ["%zz%FF%%2B"], "%zz'#239#191#189'%+"]',
    '["unquote_plus", ["%zz%FF%%2B", "shift_jis", "ignore"], "%zz%+"]',
    '["unquote_plus", ["%4%E2%82%c3%41'''#240#159#152#128'%"], "%4'#239 +
    #191#189#239#191#189'A'''#240#159#152#128'%"]',
    '["unquote", ["%4%E2%82%c3%41'''#240#159#152#128'%", "ascii", "repl' +
    'ace"], "%4'#239#191#189#239#191#189#239#191#189'A'''#240#159#152#128 +
    '%"]',
    '["unquote", ["/%80%81%Z'#208#182'%26%E2%82%F0%9F%98%80"], "/'#239#191 +
    #189#239#191#189'%Z'#208#182'&'#239#191#189#240#159#152#128'"]',
    '["unquote", ["/%80%81%Z'#208#182'%26%E2%82%F0%9F%98%80", "latin-1"' +
    ', "backslashreplace"], "/'#194#128#194#129'%Z'#208#182'&'#195#162#194 +
    #130#195#176#194#159#194#152#194#128'"]',
    '["unquote", ["+=.Z%00.+"], "+=.Z\u0000.+"]',
    '["unquote_plus", ["+=.Z%00.+", "utf-8", "strict"], " =.Z\u0000. "]',
    '["unquote_plus", ["Z+\\."], "Z \\."]',
    '["unquote_plus", ["Z+\\.", "ascii", "backslashreplace"], "Z \\."]',
    '["unquote", ["0%F0%9F%98%80'#127'+%26'#127'='#195#169'"], "0'#240#159 +
    #152#128#127'+&'#127'='#195#169'"]',
    '["unquote_plus", ["0%F0%9F%98%80'#127'+%26'#127'='#195#169'", "asc' +
    'ii", "replace"], "0'#239#191#189#239#191#189#239#191#189#239#191#189 +
    #127' &'#127'='#195#169'"]',
    '["unquote", ["'#226#130#172#226#130#172'%FF%E2%82%c3&"], "'#226#130 +
    #172#226#130#172#239#191#189#239#191#189#239#191#189'&"]',
    '["unquote_plus", ["'#226#130#172#226#130#172'%FF%E2%82%c3&", "asci' +
    'i", "strict"], {"error": "''ascii'' codec can''t decode byte 0xff ' +
    'in position 0: ordinal not in range(128)"}]',
    '["unquote", ["%26/\\-Z%F0%9F%98%80"], "&/\\-Z'#240#159#152#128'"]',
    '["unquote", ["%26/\\-Z%F0%9F%98%80", "latin-1", "ignore"], "&/\\-Z' +
    #195#176#194#159#194#152#194#128'"]',
    '["unquote_plus", ["/%C3%A9\\a%80%81'''#240#159#152#128';"], "/'#195 +
    #169'\\a'#239#191#189#239#191#189''''#240#159#152#128';"]',
    '["unquote_plus", ["/%C3%A9\\a%80%81'''#240#159#152#128';", "shift_' +
    'jis", "backslashreplace"], "/'#239#190#131#239#189#169'\\a\\x80\\x' +
    '81'''#240#159#152#128';"]',
    '["unquote", ["_\n''0&"], "_\n''0&"]',
    '["unquote_plus", ["_\n''0&", "UTF8", "strict"], "_\n''0&"]',
    '["unquote_plus", ["'#208#182'\n&%c3"], "'#208#182'\n&'#239#191#189 +
    '"]',
    '["unquote_plus", ["'#208#182'\n&%c3", "koi8-r", "backslashreplace"' +
    '], "'#208#182'\n&'#209#134'"]',
    '["unquote_plus", [""], ""]',
    '["unquote_plus", ["", "UTF8", "backslashreplace"], ""]',
    '["unquote_plus", ["\\"], "\\"]',
    '["unquote", ["\\", "shift_jis", "ignore"], "\\"]',
    '["unquote", ["a+%26'#226#130#172'\"%80%81"], "a+&'#226#130#172'\"'#239 +
    #191#189#239#191#189'"]',
    '["unquote_plus", ["a+%26'#226#130#172'\"%80%81", "cp1252", "backsl' +
    'ashreplace"], "a &'#226#130#172'\"'#226#130#172'\\x81"]',
    '["unquote", ["%zz %zz-.%FF"], "%zz %zz-.'#239#191#189'"]',
    '["unquote_plus", ["%zz %zz-.%FF", "cp1252", "replace"], "%zz %zz-.' +
    #195#191'"]',
    '["unquote", ["a"], "a"]',
    '["unquote_plus", ["a", "cp1252", "strict"], "a"]',
    '["unquote", ["'#226#130#172'=%F0%9F%98%80&"], "'#226#130#172'='#240 +
    #159#152#128'&"]',
    '["unquote_plus", ["'#226#130#172'=%F0%9F%98%80&", "utf-8", "backsl' +
    'ashreplace"], "'#226#130#172'='#240#159#152#128'&"]',
    '["unquote_plus", ["'#226#130#172'%2BZ'#208#182'a"], "'#226#130#172 +
    '+Z'#208#182'a"]',
    '["unquote", ["'#226#130#172'%2BZ'#208#182'a", "koi8-r", "backslash' +
    'replace"], "'#226#130#172'+Z'#208#182'a"]',
    '["unquote_plus", ["%c3a%F0%9F%98%80'#195#169#208#182'"], "'#239#191 +
    #189'a'#240#159#152#128#195#169#208#182'"]',
    '["unquote_plus", ["%c3a%F0%9F%98%80'#195#169#208#182'", "UTF8", "r' +
    'eplace"], "'#239#191#189'a'#240#159#152#128#195#169#208#182'"]',
    '["unquote_plus", [""], ""]',
    '["unquote_plus", ["", "UTF8", "strict"], ""]',
    '["unquote", ["%FF''%26=\\\"%C3%A9"], "'#239#191#189'''&=\\\"'#195#169 +
    '"]',
    '["unquote", ["%FF''%26=\\\"%C3%A9", "utf-16-le", "backslashreplace' +
    '"], "'#226#159#191#227#180#166#226#137#156#234#167#131'"]',
    '["unquote_plus", ["'' '#195#169'%26'#240#159#152#128'%zz"], "'' '#195 +
    #169'&'#240#159#152#128'%zz"]',
    '["unquote_plus", ["'' '#195#169'%26'#240#159#152#128'%zz", "ascii"' +
    ', "backslashreplace"], "'' '#195#169'&'#240#159#152#128'%zz"]',
    '["unquote", ["%26%2B %2B0.Z;"], "&+ +0.Z;"]',
    '["unquote_plus", ["%26%2B %2B0.Z;", "ascii", "backslashreplace"], ' +
    '"&+ +0.Z;"]',
    '["unquote", ["'#127'%%FF"], "'#127'%'#239#191#189'"]',
    '["unquote_plus", ["'#127'%%FF", "latin-1", "strict"], "'#127'%'#195 +
    #191'"]',
    '["unquote", ["'#226#130#172'=%c3'#240#159#152#128'_%C3%A9+"], "'#226 +
    #130#172'='#239#191#189#240#159#152#128'_'#195#169'+"]',
    '["unquote", ["'#226#130#172'=%c3'#240#159#152#128'_%C3%A9+", "koi8' +
    '-r", "replace"], "'#226#130#172'='#209#134#240#159#152#128'_'#209#134 +
    #226#149#152'+"]',
    '["unquote_plus", ["+'#240#159#152#128'%41%4"], " '#240#159#152#128 +
    'A%4"]',
    '["unquote", ["+'#240#159#152#128'%41%4", "shift_jis", "strict"], "' +
    '+'#240#159#152#128'A%4"]',
    '["unquote", ["\".%_'#195#169#226#130#172'.&"], "\".%_'#195#169#226 +
    #130#172'.&"]',
    '["unquote_plus", ["\".%_'#195#169#226#130#172'.&", "shift_jis", "s' +
    'trict"], "\".%_'#195#169#226#130#172'.&"]',
    '["unquote_plus", ["'#226#130#172'%80%81%~'#208#182'%%c3"], "'#226#130 +
    #172#239#191#189#239#191#189'%~'#208#182'%'#239#191#189'"]',
    '["unquote", ["'#226#130#172'%80%81%~'#208#182'%%c3", "UTF8", "igno' +
    're"], "'#226#130#172'%~'#208#182'%"]',
    '["unquote", [" & &%00;"], " & &\u0000;"]',
    '["unquote", [" & &%00;", "latin-1", "ignore"], " & &\u0000;"]',
    '["unquote", ["%00%zza'#240#159#152#128#240#159#152#128'%F0%9F%98%8' +
    '0\"&"], "\u0000%zza'#240#159#152#128#240#159#152#128#240#159#152#128 +
    '\"&"]',
    '["unquote", ["%00%zza'#240#159#152#128#240#159#152#128'%F0%9F%98%8' +
    '0\"&", "shift_jis", "strict"], {"error": "''shift_jis'' codec can''' +
    't decode byte 0xf0 in position 0: illegal multibyte sequence"}]',
    '["unquote", ["'#127'%80%81%00%FF"], "'#127#239#191#189#239#191#189 +
    '\u0000'#239#191#189'"]',
    '["unquote_plus", ["'#127'%80%81%00%FF", "ascii", "replace"], "'#127 +
    #239#191#189#239#191#189'\u0000'#239#191#189'"]',
    '["unquote", [""], ""]',
    '["unquote", ["", "utf-16-le", "ignore"], ""]',
    '["unquote", ["/'#195#169'\n.%E2%82"], "/'#195#169'\n.'#239#191#189 +
    '"]',
    '["unquote", ["/'#195#169'\n.%E2%82", "shift_jis", "backslashreplac' +
    'e"], "/'#195#169'\n.'#231#171#132'"]',
    '["unquote_plus", [" %'#127'%F0%9F%98%80'#208#182'"], " %'#127#240#159 +
    #152#128#208#182'"]',
    '["unquote_plus", [" %'#127'%F0%9F%98%80'#208#182'", "UTF8", "ignor' +
    'e"], " %'#127#240#159#152#128#208#182'"]',
    '["unquote", ["\"%c3%2B"], "\"'#239#191#189'+"]',
    '["unquote", ["\"%c3%2B", "ascii", "backslashreplace"], "\"\\xc3+"]',
    '["unquote", [" %41"], " A"]',
    '["unquote_plus", [" %41", "ascii", "ignore"], " A"]',
    '["unquote_plus", ["%4"], "%4"]',
    '["unquote_plus", ["%4", "ascii", "backslashreplace"], "%4"]',
    '["unquote", ["%C3%A9%zz%41;+"], "'#195#169'%zzA;+"]',
    '["unquote", ["%C3%A9%zz%41;+", "latin-1", "ignore"], "'#195#131#194 +
    #169'%zzA;+"]',
    '["unquote", ["''%00"], "''\u0000"]',
    '["unquote_plus", ["''%00", "ascii", "ignore"], "''\u0000"]',
    '["unquote_plus", ["&%00_\n/=Z~"], "&\u0000_\n/=Z~"]',
    '["unquote_plus", ["&%00_\n/=Z~", "shift_jis", "replace"], "&\u0000' +
    '_\n/=Z~"]',
    '["unquote_plus", ["%zz.'#127#226#130#172'%F0%9F%98%80"], "%zz.'#127 +
    #226#130#172#240#159#152#128'"]',
    '["unquote", ["%zz.'#127#226#130#172'%F0%9F%98%80", "UTF8", "replac' +
    'e"], "%zz.'#127#226#130#172#240#159#152#128'"]',
    '["unquote_plus", ["a%00"], "a\u0000"]',
    '["unquote_plus", ["a%00", "utf-8", "backslashreplace"], "a\u0000"]',
    '["unquote", ["%41%C3%A9%zz '#240#159#152#128' /"], "A'#195#169'%zz' +
    ' '#240#159#152#128' /"]',
    '["unquote", ["%41%C3%A9%zz '#240#159#152#128' /", "utf-16-le", "re' +
    'place"], "'#236#141#129#226#150#169#231#169#186#239#191#189#240#159 +
    #152#128#226#188#160'"]',
    '["unquote_plus", ["\n%c3%2B a%41"], "\n'#239#191#189'+ aA"]',
    '["unquote", ["\n%c3%2B a%41", "shift_jis", "backslashreplace"], "\' +
    'n'#239#190#131'+ aA"]',
    '["unquote_plus", ["%F0%9F%98%80%00%2B\\;%80%81\n"], "'#240#159#152 +
    #128'\u0000+\\;'#239#191#189#239#191#189'\n"]',
    '["unquote_plus", ["%F0%9F%98%80%00%2B\\;%80%81\n", "shift_jis", "s' +
    'trict"], {"error": "''shift_jis'' codec can''t decode byte 0xf0 in' +
    ' position 0: illegal multibyte sequence"}]',
    '["unquote_plus", ["%=%E2%82%zz.%41"], "%='#239#191#189'%zz.A"]',
    '["unquote", ["%=%E2%82%zz.%41", "utf-8", "ignore"], "%=%zz.A"]',
    '["unquote", ["%2B=_\"%_"], "+=_\"%_"]',
    '["unquote", ["%2B=_\"%_", "utf-8", "replace"], "+=_\"%_"]',
    '["unquote_plus", ["_'#195#169'a%26+'#127'\\"], "_'#195#169'a& '#127 +
    '\\"]',
    '["unquote", ["_'#195#169'a%26+'#127'\\", "UTF8", "strict"], "_'#195 +
    #169'a&+'#127'\\"]',
    '["unquote_plus", ["\n%C3%A9\"0"], "\n'#195#169'\"0"]',
    '["unquote_plus", ["\n%C3%A9\"0", "ascii", "ignore"], "\n\"0"]',
    '["unquote_plus", ["=-%00"], "=-\u0000"]',
    '["unquote_plus", ["=-%00", "UTF8", "backslashreplace"], "=-\u0000"' +
    ']',
    '["unquote_plus", ["=%26"], "=&"]',
    '["unquote", ["=%26", "shift_jis", "backslashreplace"], "=&"]',
    '["unquote", ["%FF~0'#240#159#152#128'=&%41"], "'#239#191#189'~0'#240 +
    #159#152#128'=&A"]',
    '["unquote_plus", ["%FF~0'#240#159#152#128'=&%41", "koi8-r", "repla' +
    'ce"], "'#208#170'~0'#240#159#152#128'=&A"]',
    '["unquote", ["%00"], "\u0000"]',
    '["unquote", ["%00", "latin-1", "strict"], "\u0000"]',
    '["unquote_plus", ["%4%80%81\\%="], "%4'#239#191#189#239#191#189'\\' +
    '%="]',
    '["unquote_plus", ["%4%80%81\\%=", "ascii", "strict"], {"error": "''' +
    'ascii'' codec can''t decode byte 0x80 in position 2: ordinal not i' +
    'n range(128)"}]',
    '["unquote_plus", ["~a\n'#195#169'"], "~a\n'#195#169'"]',
    '["unquote", ["~a\n'#195#169'", "shift_jis", "ignore"], "~a\n'#195#169 +
    '"]',
    '["unquote_plus", [".%00\n''Z"], ".\u0000\n''Z"]',
    '["unquote", [".%00\n''Z", "shift_jis", "ignore"], ".\u0000\n''Z"]',
    '["unquote", ["=."], "=."]',
    '["unquote", ["=.", "koi8-r", "strict"], "=."]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "cp1252", "backslashreplace"], ""]',
    '["unquote_plus", ["&"], "&"]',
    '["unquote_plus", ["&", "koi8-r", "ignore"], "&"]',
    '["unquote_plus", [""], ""]',
    '["unquote_plus", ["", "shift_jis", "strict"], ""]',
    '["unquote", ["%C3%A9/%F0%9F%98%80"], "'#195#169'/'#240#159#152#128 +
    '"]',
    '["unquote", ["%C3%A9/%F0%9F%98%80", "UTF8", "strict"], "'#195#169'/' +
    #240#159#152#128'"]',
    '["unquote_plus", ["%41%2B'#195#169'"], "A+'#195#169'"]',
    '["unquote_plus", ["%41%2B'#195#169'", "koi8-r", "ignore"], "A+'#195 +
    #169'"]',
    '["unquote", ["'#195#169'%E2%82&=&"], "'#195#169#239#191#189'&=&"]',
    '["unquote", ["'#195#169'%E2%82&=&", "cp1252", "replace"], "'#195#169 +
    #195#162#226#128#154'&=&"]',
    '["unquote_plus", ["%41"], "A"]',
    '["unquote", ["%41", "ascii", "replace"], "A"]',
    '["unquote", ["a \\%FF_"], "a \\'#239#191#189'_"]',
    '["unquote", ["a \\%FF_", "ascii", "replace"], "a \\'#239#191#189'_' +
    '"]',
    '["unquote", [" _%%F0%9F%98%80&%26%zz%41"], " _%'#240#159#152#128'&' +
    '&%zzA"]',
    '["unquote", [" _%%F0%9F%98%80&%26%zz%41", "latin-1", "ignore"], " ' +
    '_%'#195#176#194#159#194#152#194#128'&&%zzA"]',
    '["unquote_plus", ["'#240#159#152#128'%C3%A9"], "'#240#159#152#128#195 +
    #169'"]',
    '["unquote", ["'#240#159#152#128'%C3%A9", "ascii", "ignore"], "'#240 +
    #159#152#128'"]',
    '["unquote", ["~'#226#130#172'"], "~'#226#130#172'"]',
    '["unquote", ["~'#226#130#172'", "UTF8", "replace"], "~'#226#130#172 +
    '"]',
    '["unquote_plus", ["%4"], "%4"]',
    '["unquote_plus", ["%4", "UTF8", "ignore"], "%4"]',
    '["unquote", ["\\+%E2%82"], "\\+'#239#191#189'"]',
    '["unquote_plus", ["\\+%E2%82", "UTF8", "replace"], "\\ '#239#191#189 +
    '"]',
    '["unquote_plus", ["'#240#159#152#128#208#182'%F0%9F%98%80\n0'#208#182 +
    '0''"], "'#240#159#152#128#208#182#240#159#152#128'\n0'#208#182'0''' +
    '"]',
    '["unquote", ["'#240#159#152#128#208#182'%F0%9F%98%80\n0'#208#182'0' +
    '''", "UTF8", "strict"], "'#240#159#152#128#208#182#240#159#152#128 +
    '\n0'#208#182'0''"]',
    '["unquote", ["%80%810/%F0%9F%98%80"], "'#239#191#189#239#191#189'0' +
    '/'#240#159#152#128'"]',
    '["unquote_plus", ["%80%810/%F0%9F%98%80", "UTF8", "replace"], "'#239 +
    #191#189#239#191#189'0/'#240#159#152#128'"]',
    '["unquote", ["%F0%9F%98%80_%FF.'#195#169'"], "'#240#159#152#128'_'#239 +
    #191#189'.'#195#169'"]',
    '["unquote", ["%F0%9F%98%80_%FF.'#195#169'", "koi8-r", "strict"], "' +
    #208#159#195#183#226#137#164#226#148#128'_'#208#170'.'#195#169'"]',
    '["unquote_plus", ["'#226#130#172'\n'#226#130#172#208#182'a"], "'#226 +
    #130#172'\n'#226#130#172#208#182'a"]',
    '["unquote_plus", ["'#226#130#172'\n'#226#130#172#208#182'a", "lati' +
    'n-1", "backslashreplace"], "'#226#130#172'\n'#226#130#172#208#182'a' +
    '"]',
    '["unquote", ["'#226#130#172'.%26%FF'#240#159#152#128'%26%E2%82"], ' +
    '"'#226#130#172'.&'#239#191#189#240#159#152#128'&'#239#191#189'"]',
    '["unquote_plus", ["'#226#130#172'.%26%FF'#240#159#152#128'%26%E2%8' +
    '2", "latin-1", "ignore"], "'#226#130#172'.&'#195#191#240#159#152#128 +
    '&'#195#162#194#130'"]',
    '["unquote", ["a'#127'"], "a'#127'"]',
    '["unquote", ["a'#127'", "cp1252", "replace"], "a'#127'"]',
    '["unquote", ["\n%zz'#127'-%4.%F0%9F%98%80"], "\n%zz'#127'-%4.'#240 +
    #159#152#128'"]',
    '["unquote", ["\n%zz'#127'-%4.%F0%9F%98%80", "shift_jis", "backslas' +
    'hreplace"], "\n%zz'#127'-%4.\\xf0'#230#178#189'\\x80"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "utf-16-le", "backslashreplace"], ""]',
    '["unquote", ["''%E2%82-%C3%A9"], "'''#239#191#189'-'#195#169'"]',
    '["unquote", ["''%E2%82-%C3%A9", "koi8-r", "ignore"], "'''#208#145#226 +
    #148#140'-'#209#134#226#149#152'"]',
    '["unquote", ["\n='#127'"], "\n='#127'"]',
    '["unquote", ["\n='#127'", "latin-1", "backslashreplace"], "\n='#127 +
    '"]',
    '["unquote_plus", ["0/_%zz~"], "0/_%zz~"]',
    '["unquote", ["0/_%zz~", "latin-1", "ignore"], "0/_%zz~"]',
    '["unquote", ["%FF%26/%F0%9F%98%80%26%FF'#208#182';"], "'#239#191#189 +
    '&/'#240#159#152#128'&'#239#191#189#208#182';"]',
    '["unquote", ["%FF%26/%F0%9F%98%80%26%FF'#208#182';", "cp1252", "st' +
    'rict"], "'#195#191'&/'#195#176#197#184#203#156#226#130#172'&'#195#191 +
    #208#182';"]',
    '["unquote", [";%41%C3%A9~.-=\n"], ";A'#195#169'~.-=\n"]',
    '["unquote", [";%41%C3%A9~.-=\n", "ascii", "ignore"], ";A~.-=\n"]',
    '["unquote", ["%80%81Z'#226#130#172'%F0%9F%98%80%E2%82%zz"], "'#239 +
    #191#189#239#191#189'Z'#226#130#172#240#159#152#128#239#191#189'%zz' +
    '"]',
    '["unquote", ["%80%81Z'#226#130#172'%F0%9F%98%80%E2%82%zz", "utf-8"' +
    ', "backslashreplace"], "\\x80\\x81Z'#226#130#172#240#159#152#128'\' +
    '\xe2\\x82%zz"]',
    '["unquote_plus", ["_%00-.0 ''%E2%82"], "_\u0000-.0 '''#239#191#189 +
    '"]',
    '["unquote_plus", ["_%00-.0 ''%E2%82", "shift_jis", "ignore"], "_\u' +
    '0000-.0 '''#231#171#132'"]',
    '["unquote_plus", ["'#127'~%zz0%80%81Z"], "'#127'~%zz0'#239#191#189 +
    #239#191#189'Z"]',
    '["unquote", ["'#127'~%zz0%80%81Z", "utf-16-le", "ignore"], "'#231#185 +
    #191#231#168#165#227#129#186#232#134#128'"]',
    '["unquote", ["&%&'#240#159#152#128'"], "&%&'#240#159#152#128'"]',
    '["unquote", ["&%&'#240#159#152#128'", "ascii", "replace"], "&%&'#240 +
    #159#152#128'"]',
    '["unquote", ["%FF;%FF"], "'#239#191#189';'#239#191#189'"]',
    '["unquote_plus", ["%FF;%FF", "utf-16-le", "ignore"], "'#227#175#191 +
    '"]',
    '["unquote_plus", ["'#226#130#172'%C3%A9==%'#195#169'"], "'#226#130 +
    #172#195#169'==%'#195#169'"]',
    '["unquote", ["'#226#130#172'%C3%A9==%'#195#169'", "koi8-r", "backs' +
    'lashreplace"], "'#226#130#172#209#134#226#149#152'==%'#195#169'"]',
    '["unquote", ["'#240#159#152#128#127'''%zz"], "'#240#159#152#128#127 +
    '''%zz"]',
    '["unquote", ["'#240#159#152#128#127'''%zz", "utf-8", "backslashrep' +
    'lace"], "'#240#159#152#128#127'''%zz"]',
    '["unquote", ["%zz"], "%zz"]',
    '["unquote", ["%zz", "cp1252", "backslashreplace"], "%zz"]',
    '["unquote", ["%80%81-%F0%9F%98%80"], "'#239#191#189#239#191#189'-'#240 +
    #159#152#128'"]',
    '["unquote_plus", ["%80%81-%F0%9F%98%80", "utf-16-le", "ignore"], "' +
    #232#134#128#239#128#173#233#162#159'"]',
    '["unquote", ["a%260%E2%82'#195#169'%80%81"], "a&0'#239#191#189#195 +
    #169#239#191#189#239#191#189'"]',
    '["unquote", ["a%260%E2%82'#195#169'%80%81", "latin-1", "backslashr' +
    'eplace"], "a&0'#195#162#194#130#195#169#194#128#194#129'"]',
    '["unquote", ["'#208#182'%00'#226#130#172'\"0%''%zz"], "'#208#182'\' +
    'u0000'#226#130#172'\"0%''%zz"]',
    '["unquote", ["'#208#182'%00'#226#130#172'\"0%''%zz", "koi8-r", "st' +
    'rict"], "'#208#182'\u0000'#226#130#172'\"0%''%zz"]',
    '["unquote_plus", ["'#240#159#152#128'%2B%80%81%C3%A9%4%E2%82%%F0%9' +
    'F%98%80"], "'#240#159#152#128'+'#239#191#189#239#191#189#195#169'%' +
    '4'#239#191#189'%'#240#159#152#128'"]',
    '["unquote", ["'#240#159#152#128'%2B%80%81%C3%A9%4%E2%82%%F0%9F%98%' +
    '80", "shift_jis", "ignore"], "'#240#159#152#128'+'#239#190#131#239 +
    #189#169'%4'#231#171#132'%'#230#178#189'"]',
    '["unquote_plus", ["%00%zz0%26_\"'#127'"], "\u0000%zz0&_\"'#127'"]',
    '["unquote_plus", ["%00%zz0%26_\"'#127'", "utf-8", "replace"], "\u0' +
    '000%zz0&_\"'#127'"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "UTF8", "backslashreplace"], ""]',
    '["unquote_plus", ["0%E2%82'#195#169'"], "0'#239#191#189#195#169'"]',
    '["unquote", ["0%E2%82'#195#169'", "latin-1", "ignore"], "0'#195#162 +
    #194#130#195#169'"]',
    '["unquote", [""], ""]',
    '["unquote_plus", ["", "latin-1", "strict"], ""]',
    '["unquote", ["'#195#169'\\"], "'#195#169'\\"]',
    '["unquote", ["'#195#169'\\", "UTF8", "replace"], "'#195#169'\\"]',
    '["unquote_plus", ["\"=%zz%4%c3"], "\"=%zz%4'#239#191#189'"]',
    '["unquote", ["\"=%zz%4%c3", "utf-16-le", "backslashreplace"], "'#227 +
    #180#162#231#168#165#226#149#186#236#140#180'"]',
    '["unquote", ["''%C3%A9%41 '#240#159#152#128#127'0"], "'''#195#169'A' +
    ' '#240#159#152#128#127'0"]',
    '["unquote", ["''%C3%A9%41 '#240#159#152#128#127'0", "shift_jis", "' +
    'replace"], "'''#239#190#131#239#189#169'A '#240#159#152#128#127'0"' +
    ']',
    '["unquote", ["'#240#159#152#128'."], "'#240#159#152#128'."]',
    '["unquote_plus", ["'#240#159#152#128'.", "utf-8", "replace"], "'#240 +
    #159#152#128'."]',
    '["unquote_plus", ["'#240#159#152#128'%4-"], "'#240#159#152#128'%4-' +
    '"]',
    '["unquote", ["'#240#159#152#128'%4-", "utf-16-le", "strict"], {"er' +
    'ror": "''utf-16-le'' codec can''t decode byte 0x2d in position 2: ' +
    'truncated data"}]',
    '["unquote_plus", ["'#195#169'"], "'#195#169'"]',
    '["unquote_plus", ["'#195#169'", "utf-16-le", "replace"], "'#195#169 +
    '"]',
    '["unquote_plus", ["%%26\"%80%81%80%81~Z"], "%&\"'#239#191#189#239#191 +
    #189#239#191#189#239#191#189'~Z"]',
    '["unquote", ["%%26\"%80%81%80%81~Z", "UTF8", "backslashreplace"], ' +
    '"%&\"\\x80\\x81\\x80\\x81~Z"]',
    '["unquote_plus", ["~\n%FF%F0%9F%98%80%C3%A9'#226#130#172'Z"], "~\n' +
    #239#191#189#240#159#152#128#195#169#226#130#172'Z"]',
    '["unquote", ["~\n%FF%F0%9F%98%80%C3%A9'#226#130#172'Z", "UTF8", "s' +
    'trict"], {"error": "''utf-8'' codec can''t decode byte 0xff in pos' +
    'ition 2: invalid start byte"}]',
    '["unquote_plus", ["%41%2B=-%00"], "A+=-\u0000"]',
    '["unquote", ["%41%2B=-%00", "latin-1", "strict"], "A+=-\u0000"]',
    '["unquote_plus", ["%80%81/__%41%80%81%41"], "'#239#191#189#239#191 +
    #189'/__A'#239#191#189#239#191#189'A"]',
    '["unquote_plus", ["%80%81/__%41%80%81%41", "utf-16-le", "strict"],' +
    ' {"error": "''utf-16-le'' codec can''t decode byte 0x41 in positio' +
    'n 8: truncated data"}]',
    '["unquote_plus", ["%00/.%'#195#169'"], "\u0000/.%'#195#169'"]',
    '["unquote_plus", ["%00/.%'#195#169'", "shift_jis", "backslashrepla' +
    'ce"], "\u0000/.%'#195#169'"]',
    '["unquote", ["Z%FF%FF='#226#130#172' _"], "Z'#239#191#189#239#191#189 +
    '='#226#130#172' _"]',
    '["unquote_plus", ["Z%FF%FF='#226#130#172' _", "UTF8", "strict"], {' +
    '"error": "''utf-8'' codec can''t decode byte 0xff in position 1: i' +
    'nvalid start byte"}]',
    '["unquote", ["~''%2B'#195#169'~&%E2%82"], "~''+'#195#169'~&'#239#191 +
    #189'"]',
    '["unquote_plus", ["~''%2B'#195#169'~&%E2%82", "UTF8", "ignore"], "' +
    '~''+'#195#169'~&"]',
    '["unquote", ["/"], "/"]',
    '["unquote", ["/", "latin-1", "ignore"], "/"]',
    '["unquote", [".\n"], ".\n"]',
    '["unquote", [".\n", "cp1252", "replace"], ".\n"]',
    '["unquote_plus", ["%000'#127'"], "\u00000'#127'"]',
    '["unquote_plus", ["%000'#127'", "latin-1", "strict"], "\u00000'#127 +
    '"]',
    '["unquote", ["Z=%zz%41.+%F0%9F%98%80"], "Z=%zzA.+'#240#159#152#128 +
    '"]',
    '["unquote_plus", ["Z=%zz%41.+%F0%9F%98%80", "ascii", "ignore"], "Z' +
    '=%zzA. "]',
    '["unquote", ["%80%81'#240#159#152#128'"], "'#239#191#189#239#191#189 +
    #240#159#152#128'"]',
    '["unquote", ["%80%81'#240#159#152#128'", "utf-8", "replace"], "'#239 +
    #191#189#239#191#189#240#159#152#128'"]',
    '["unquote_plus", ["'#127'.=\""], "'#127'.=\""]',
    '["unquote_plus", ["'#127'.=\"", "latin-1", "replace"], "'#127'.=\"' +
    '"]',
    '["unquote", ["%4"], "%4"]',
    '["unquote_plus", ["%4", "latin-1", "ignore"], "%4"]',
    '["unquote_plus", ["/;a%41'#127'"], "/;aA'#127'"]',
    '["unquote_plus", ["/;a%41'#127'", "latin-1", "strict"], "/;aA'#127 +
    '"]',
    '["unquote", ["%FF.'#240#159#152#128'"], "'#239#191#189'.'#240#159#152 +
    #128'"]',
    '["unquote", ["%FF.'#240#159#152#128'", "cp1252", "strict"], "'#195 +
    #191'.'#240#159#152#128'"]',
    '["unquote_plus", ["=%41/'#195#169'&"], "=A/'#195#169'&"]',
    '["unquote", ["=%41/'#195#169'&", "koi8-r", "replace"], "=A/'#195#169 +
    '&"]',
    '["unquote_plus", ["0%%80%81%+"], "0%'#239#191#189#239#191#189'% "]',
    '["unquote_plus", ["0%%80%81%+", "utf-16-le", "ignore"], "'#226#148 +
    #176#232#134#128#226#128#165'"]',
    '["unquote_plus", [";\"\n'#127#240#159#152#128'/%80%81"], ";\"\n'#127 +
    #240#159#152#128'/'#239#191#189#239#191#189'"]',
    '["unquote_plus", [";\"\n'#127#240#159#152#128'/%80%81", "cp1252", ' +
    '"ignore"], ";\"\n'#127#240#159#152#128'/'#226#130#172'"]',
    '["unquote", ["'#127'''%c3'#226#130#172'%FF~"], "'#127''''#239#191#189 +
    #226#130#172#239#191#189'~"]',
    '["unquote_plus", ["'#127'''%c3'#226#130#172'%FF~", "utf-16-le", "s' +
    'trict"], {"error": "''utf-16-le'' codec can''t decode byte 0xc3 in' +
    ' position 2: truncated data"}]',
    '["unquote_plus", ["+-"], " -"]',
    '["unquote", ["+-", "utf-16-le", "ignore"], "+-"]',
    '["unquote", ["_"], "_"]',
    '["unquote", ["_", "cp1252", "strict"], "_"]',
    '["unquote_plus", ["'';a"], "'';a"]',
    '["unquote", ["'';a", "utf-16-le", "backslashreplace"], "'';a"]',
    '["unquote", ["&Za~"], "&Za~"]',
    '["unquote_plus", ["&Za~", "utf-16-le", "replace"], "&Za~"]',
    '["unquote_plus", ["'#127'0%C3%A9%zz+'#208#182'%E2%82%41"], "'#127'0' +
    #195#169'%zz '#208#182#239#191#189'A"]',
    '["unquote", ["'#127'0%C3%A9%zz+'#208#182'%E2%82%41", "UTF8", "repl' +
    'ace"], "'#127'0'#195#169'%zz+'#208#182#239#191#189'A"]',
    '["unquote_plus", [" ._%00%26+'#226#130#172'"], " ._\u0000& '#226#130 +
    #172'"]',
    '["unquote_plus", [" ._%00%26+'#226#130#172'", "koi8-r", "ignore"],' +
    ' " ._\u0000& '#226#130#172'"]',
    '["unquote", [".%41%FF%c3%4%C3%A9"], ".A'#239#191#189#239#191#189'%' +
    '4'#195#169'"]',
    '["unquote_plus", [".%41%FF%c3%4%C3%A9", "shift_jis", "ignore"], ".' +
    'A'#239#190#131'%4'#239#190#131#239#189#169'"]',
    '["unquote_plus", ["a %41&-"], "a A&-"]',
    '["unquote", ["a %41&-", "utf-8", "ignore"], "a A&-"]',
    '["unquote_plus", [""], ""]',
    '["unquote", ["", "koi8-r", "backslashreplace"], ""]',
    '["unquote", [";="], ";="]',
    '["unquote_plus", [";=", "koi8-r", "strict"], ";="]',
    '["unquote", [""], ""]',
    '["unquote", ["", "koi8-r", "backslashreplace"], ""]',
    '["unquote", ["'#226#130#172'\"\"%41~Z"], "'#226#130#172'\"\"A~Z"]',
    '["unquote_plus", ["'#226#130#172'\"\"%41~Z", "latin-1", "replace"]' +
    ', "'#226#130#172'\"\"A~Z"]',
    '["unquote_plus", ["%4'''#240#159#152#128'&%4%F0%9F%98%80\n"], "%4''' +
    #240#159#152#128'&%4'#240#159#152#128'\n"]',
    '["unquote", ["%4'''#240#159#152#128'&%4%F0%9F%98%80\n", "koi8-r", ' +
    '"ignore"], "%4'''#240#159#152#128'&%4'#208#159#195#183#226#137#164 +
    #226#148#128'\n"]',
    '["unquote", ["+/\"-'#195#169'\n"], "+/\"-'#195#169'\n"]',
    '["unquote_plus", ["+/\"-'#195#169'\n", "cp1252", "backslashreplace' +
    '"], " /\"-'#195#169'\n"]',
    '["unquote", ["%26_+%zz=%41 %E2%82"], "&_+%zz=A '#239#191#189'"]',
    '["unquote", ["%26_+%zz=%41 %E2%82", "shift_jis", "strict"], "&_+%z' +
    'z=A '#231#171#132'"]',
    '["unquote", ["'''#226#130#172'_%c3%41'#240#159#152#128'"], "'''#226 +
    #130#172'_'#239#191#189'A'#240#159#152#128'"]',
    '["unquote", ["'''#226#130#172'_%c3%41'#240#159#152#128'", "cp1252"' +
    ', "backslashreplace"], "'''#226#130#172'_'#195#131'A'#240#159#152#128 +
    '"]',
    '["unquote_plus", ["%2B%c3%zz"], "+'#239#191#189'%zz"]',
    '["unquote_plus", ["%2B%c3%zz", "utf-8", "backslashreplace"], "+\\x' +
    'c3%zz"]',
    '["unquote_plus", ["%FF-%E2%82"], "'#239#191#189'-'#239#191#189'"]',
    '["unquote", ["%FF-%E2%82", "shift_jis", "ignore"], "-'#231#171#132 +
    '"]',
    '["unquote", ["Z''%26.~Z'#208#182'"], "Z''&.~Z'#208#182'"]',
    '["unquote_plus", ["Z''%26.~Z'#208#182'", "koi8-r", "ignore"], "Z''' +
    '&.~Z'#208#182'"]',
    '["unquote", ["='#208#182'a"], "='#208#182'a"]',
    '["unquote_plus", ["='#208#182'a", "latin-1", "replace"], "='#208#182 +
    'a"]',
    '["unquote", ["''&a'#240#159#152#128'%zz"], "''&a'#240#159#152#128'%' +
    'zz"]',
    '["unquote", ["''&a'#240#159#152#128'%zz", "cp1252", "ignore"], "''' +
    '&a'#240#159#152#128'%zz"]',
    '["unquote", ["\";%F0%9F%98%80%"], "\";'#240#159#152#128'%"]',
    '["unquote", ["\";%F0%9F%98%80%", "shift_jis", "strict"], {"error":' +
    ' "''shift_jis'' codec can''t decode byte 0xf0 in position 2: illeg' +
    'al multibyte sequence"}]',
    '["unquote_plus", [";\"%26_%4\\"], ";\"&_%4\\"]',
    '["unquote", [";\"%26_%4\\", "cp1252", "replace"], ";\"&_%4\\"]',
    '["unquote_plus", [""], ""]',
    '["unquote", ["", "ascii", "backslashreplace"], ""]',
    '["unquote_plus", [""], ""]',
    '["unquote_plus", ["", "utf-8", "backslashreplace"], ""]',
    '["unquote", ["%2B;%80%81.'#208#182'//"], "+;'#239#191#189#239#191#189 +
    '.'#208#182'//"]',
    '["unquote_plus", ["%2B;%80%81.'#208#182'//", "shift_jis", "ignore"' +
    '], "+;.'#208#182'//"]',
    '["unquote", ["\\%c3_%FF%zz''"], "\\'#239#191#189'_'#239#191#189'%z' +
    'z''"]',
    '["unquote", ["\\%c3_%FF%zz''", "UTF8", "backslashreplace"], "\\\\x' +
    'c3_\\xff%zz''"]',
    '["unquote_plus", ["%4='#208#182'"], "%4='#208#182'"]',
    '["unquote_plus", ["%4='#208#182'", "cp1252", "replace"], "%4='#208 +
    #182'"]',
    '["unquote_plus", ["+~"], " ~"]',
    '["unquote", ["+~", "utf-16-le", "replace"], "+~"]',
    '["unquote_plus", ["''%c3+%00%FF;%00&"], "'''#239#191#189' \u0000'#239 +
    #191#189';\u0000&"]',
    '["unquote", ["''%c3+%00%FF;%00&", "ascii", "replace"], "'''#239#191 +
    #189'+\u0000'#239#191#189';\u0000&"]',
    '["unquote", ["%41 Z%C3%A9"], "A Z'#195#169'"]',
    '["unquote", ["%41 Z%C3%A9", "utf-16-le", "replace"], "'#226#129#129 +
    #236#141#154#239#191#189'"]',
    '["unquote_plus", ["~Z_"], "~Z_"]',
    '["unquote", ["~Z_", "utf-16-le", "backslashreplace"], "~Z_"]',
    '["unquote", ["%2B%80%810 \\ "], "+'#239#191#189#239#191#189'0 \\ "' +
    ']',
    '["unquote_plus", ["%2B%80%810 \\ ", "UTF8", "replace"], "+'#239#191 +
    #189#239#191#189'0 \\ "]',
    '["unquote_plus", [""], ""]',
    '["unquote", ["", "shift_jis", "backslashreplace"], ""]',
    '["unquote", ["%zz''%26"], "%zz''&"]',
    '["unquote", ["%zz''%26", "ascii", "strict"], "%zz''&"]',
    '["unquote", [""], ""]',
    '["unquote", ["", "ascii", "ignore"], ""]',
    '["unquote_plus", ["\n%41%zz'#240#159#152#128'%4%FF%26"], "\nA%zz'#240 +
    #159#152#128'%4'#239#191#189'&"]',
    '["unquote_plus", ["\n%41%zz'#240#159#152#128'%4%FF%26", "UTF8", "r' +
    'eplace"], "\nA%zz'#240#159#152#128'%4'#239#191#189'&"]',
    '["unquote", ["&%C3%A9  a_.%41"], "&'#195#169'  a_.A"]',
    '["unquote", ["&%C3%A9  a_.%41", "utf-16-le", "strict"], {"error": ' +
    '"''utf-16-le'' codec can''t decode byte 0x41 in position 8: trunca' +
    'ted data"}]',
    '["unquote_plus", ["%C3%A9"], "'#195#169'"]',
    '["unquote_plus", ["%C3%A9", "shift_jis", "backslashreplace"], "'#239 +
    #190#131#239#189#169'"]',
    '["unquote", ["/"], "/"]',
    '["unquote", ["/", "utf-16-le", "ignore"], "/"]',
    '["unquote_plus", ["=-"], "=-"]',
    '["unquote", ["=-", "utf-16-le", "strict"], "=-"]',
    '["unquote", [" "], " "]',
    '["unquote_plus", [" ", "shift_jis", "ignore"], " "]',
    '["unquote", ["%c3/%80%81~~%00Z"], "'#239#191#189'/'#239#191#189#239 +
    #191#189'~~\u0000Z"]',
    '["unquote", ["%c3/%80%81~~%00Z", "ascii", "ignore"], "/~~\u0000Z"]',
    '["unquote_plus", ["a~%\\%zz~"], "a~%\\%zz~"]',
    '["unquote", ["a~%\\%zz~", "shift_jis", "strict"], "a~%\\%zz~"]',
    '["unquote", ["%0.+"], "%0.+"]',
    '["unquote_plus", ["%0.+", "ascii", "ignore"], "%0. "]',
    '["unquote", ["/%%C3%A9%80%81\n="], "/%'#195#169#239#191#189#239#191 +
    #189'\n="]',
    '["unquote", ["/%%C3%A9%80%81\n=", "utf-8", "ignore"], "/%'#195#169 +
    '\n="]',
    '["unquote", ["%41", "no-such-codec"], {"error": "unknown encoding:' +
    ' no-such-codec"}]',
    '["unquote", ["abc", "no-such-codec"], "abc"]',
    '["unquote", ["%FF", "utf-8", "no-such-handler"], {"error": "unknow' +
    'n error handler name ''no-such-handler''"}]',
    '["quote", ["a", "", "no-such-codec"], {"error": "unknown encoding:' +
    ' no-such-codec"}]',
    '["qs", ["", true, true, "koi8-r", "strict", null, "&"], []]',
    '["qsl_bytes", ["", true, true, null, "&"], []]',
    '["qs", ["'#208#182'", false, false, "koi8-r", "strict", null, "&"]' +
    ', []]',
    '["qsl_bytes", ["'#195#144#194#182'", false, false, null, "&"], []]',
    '["qsl", ["\"~'#127'\"'#127'%41%zz'#208#182'", false, true, "koi8-r' +
    '", "strict", null, "&&"], {"error": "bad query field: ''\"~\\x7f\"' +
    '\\x7f%41%zz'#208#182'''"}]',
    '["qsl_bytes", ["\"~'#127'\"'#127'%41%zz'#195#144#194#182'", false,' +
    ' true, null, "&&"], {"error": "bad query field: b''\"~\\x7f\"\\x7f' +
    '%41%zz\\xd0\\xb6''"}]',
    '["qs", ["%C3%A9~%C3%A9\\.'' %80%81", true, false, "shift_jis", "ba' +
    'ckslashreplace", 0, "&"], {"error": "Max number of fields exceeded' +
    '"}]',
    '["qsl_bytes", ["%C3%A9~%C3%A9\\.'' %80%81", true, false, 0, "&"], ' +
    '{"error": "Max number of fields exceeded"}]',
    '["qs", ["+/0%C3%A9", true, false, "UTF8", "backslashreplace", null' +
    ', "&"], [[" /0'#195#169'", [""]]]]',
    '["qsl_bytes", ["+/0%C3%A9", true, false, null, "&"], [[" /0'#195#131 +
    #194#169'", ""]]]',
    '["qs", ["-'#127'%c3;=''", false, false, "ascii", "backslashreplace' +
    '", 1, ""], {"error": "Separator must be of type string or bytes."}' +
    ']',
    '["qsl_bytes", ["-'#127'%c3;=''", false, false, 1, ""], {"error": "' +
    'Separator must be of type string or bytes."}]',
    '["qs", ["/%=", true, false, "koi8-r", "strict", 1, "&"], [["/%", [' +
    '""]]]]',
    '["qsl_bytes", ["/%=", true, false, 1, "&"], [["/%", ""]]]',
    '["qsl", ["'#127'%4&\"'' ", true, false, "cp1252", "backslashreplac' +
    'e", 2, ";"], [["'#127'%4&\"'' ", ""]]]',
    '["qsl_bytes", ["'#127'%4&\"'' ", true, false, 2, ";"], [["'#127'%4' +
    '&\"'' ", ""]]]',
    '["qs", ["%E2%82\n", false, false, "ascii", "replace", 2, "&"], []]',
    '["qsl_bytes", ["%E2%82\n", false, false, 2, "&"], []]',
    '["qsl", ["%2B'#240#159#152#128'%FF'#208#182'%41\\'#240#159#152#128 +
    '", false, false, "UTF8", "replace", 0, "&"], {"error": "Max number' +
    ' of fields exceeded"}]',
    '["qsl_bytes", ["%2B'#195#176#194#159#194#152#194#128'%FF'#195#144#194 +
    #182'%41\\'#195#176#194#159#194#152#194#128'", false, false, 0, "&"' +
    '], {"error": "Max number of fields exceeded"}]',
    '["qs", ["0%%41%F0%9F%98%80%00%26", true, true, "shift_jis", "backs' +
    'lashreplace", 2, ";"], {"error": "bad query field: ''0%%41%F0%9F%9' +
    '8%80%00%26''"}]',
    '["qsl_bytes", ["0%%41%F0%9F%98%80%00%26", true, true, 2, ";"], {"e' +
    'rror": "bad query field: b''0%%41%F0%9F%98%80%00%26''"}]',
    '["qsl", ["%000", true, true, "utf-16-le", "strict", null, "&"], {"' +
    'error": "bad query field: ''%000''"}]',
    '["qsl_bytes", ["%000", true, true, null, "&"], {"error": "bad quer' +
    'y field: b''%000''"}]',
    '["qsl", ["%C3%A9'#240#159#152#128'%=;", false, true, "shift_jis", ' +
    '"ignore", 2, "&"], [["'#239#190#131#239#189#169#240#159#152#128'%"' +
    ', ";"]]]',
    '["qsl_bytes", ["%C3%A9'#195#176#194#159#194#152#194#128'%=;", fals' +
    'e, true, 2, "&"], [["'#195#131#194#169#195#176#194#159#194#152#194 +
    #128'%", ";"]]]',
    '["qsl", ["%F0%9F%98%80\\", true, false, "shift_jis", "ignore", 1, ' +
    '"&"], [["'#230#178#189'\\", ""]]]',
    '["qsl_bytes", ["%F0%9F%98%80\\", true, false, 1, "&"], [["'#195#176 +
    #194#159#194#152#194#128'\\", ""]]]',
    '["qsl", ["-\"%E2%82'#208#182'", false, true, "cp1252", "strict", n' +
    'ull, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["-\"%E2%82'#195#144#194#182'", false, true, null, "' +
    '"], {"error": "Separator must be of type string or bytes."}]',
    '["qsl", ["''_\" '#208#182#195#169'\\", true, false, "shift_jis", "' +
    'replace", null, ";"], [["''_\" '#208#182#195#169'\\", ""]]]',
    '["qsl_bytes", ["''_\" '#195#144#194#182#195#131#194#169'\\", true,' +
    ' false, null, ";"], [["''_\" '#195#144#194#182#195#131#194#169'\\"' +
    ', ""]]]',
    '["qsl", ["a%E2%820-", true, false, "utf-16-le", "ignore", null, "&' +
    '&"], [["'#238#137#161#227#130#130'", ""]]]',
    '["qsl_bytes", ["a%E2%820-", true, false, null, "&&"], [["a'#195#162 +
    #194#130'0-", ""]]]',
    '["qs", ["%FFZ~%C3%A9;%C3%A9", true, false, "latin-1", "strict", nu' +
    'll, "&&"], [["'#195#191'Z~'#195#131#194#169';'#195#131#194#169'", ' +
    '[""]]]]',
    '["qsl_bytes", ["%FFZ~%C3%A9;%C3%A9", true, false, null, "&&"], [["' +
    #195#191'Z~'#195#131#194#169';'#195#131#194#169'", ""]]]',
    '["qsl", ["%4%E2%82\n%c3%00", false, false, "utf-8", "backslashrepl' +
    'ace", 1, "&"], []]',
    '["qsl_bytes", ["%4%E2%82\n%c3%00", false, false, 1, "&"], []]',
    '["qsl", ["'#208#182'%zz_", true, true, "cp1252", "ignore", 1, "&&"' +
    '], {"error": "bad query field: '''#208#182'%zz_''"}]',
    '["qsl_bytes", ["'#195#144#194#182'%zz_", true, true, 1, "&&"], {"e' +
    'rror": "bad query field: b''\\xd0\\xb6%zz_''"}]',
    '["qsl", ["%26%2B%FF~", true, false, "shift_jis", "replace", 1, ""]' +
    ', {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%26%2B%FF~", true, false, 1, ""], {"error": "Separ' +
    'ator must be of type string or bytes."}]',
    '["qs", ["%E2%82'#195#169'%00/%zz%c3", true, true, "utf-8", "ignore' +
    '", null, "&&"], {"error": "bad query field: ''%E2%82'#195#169'%00/' +
    '%zz%c3''"}]',
    '["qsl_bytes", ["%E2%82'#195#131#194#169'%00/%zz%c3", true, true, n' +
    'ull, "&&"], {"error": "bad query field: b''%E2%82\\xc3\\xa9%00/%zz' +
    '%c3''"}]',
    '["qs", ["\n.-/\"'#195#169'%E2%820", false, false, "utf-16-le", "st' +
    'rict", 1, "&"], []]',
    '["qsl_bytes", ["\n.-/\"'#195#131#194#169'%E2%820", false, false, 1' +
    ', "&"], []]',
    '["qsl", ["=\n~+'''#208#182'", true, false, "UTF8", "backslashrepla' +
    'ce", 1, "&"], [["", "\n~ '''#208#182'"]]]',
    '["qsl_bytes", ["=\n~+'''#195#144#194#182'", true, false, 1, "&"], ' +
    '[["", "\n~ '''#195#144#194#182'"]]]',
    '["qsl", ["Z-Z", false, false, "ascii", "strict", null, "&"], []]',
    '["qsl_bytes", ["Z-Z", false, false, null, "&"], []]',
    '["qs", ["%80%81-_%_%26%00%", true, true, "ascii", "replace", null,' +
    ' "&"], {"error": "bad query field: ''%80%81-_%_%26%00%''"}]',
    '["qsl_bytes", ["%80%81-_%_%26%00%", true, true, null, "&"], {"erro' +
    'r": "bad query field: b''%80%81-_%_%26%00%''"}]',
    '["qs", ["''%zz;=", false, false, "cp1252", "backslashreplace", 2, ' +
    '"&&"], []]',
    '["qsl_bytes", ["''%zz;=", false, false, 2, "&&"], []]',
    '["qsl", ["%zz~%F0%9F%98%80'#240#159#152#128'%41%2B%2B", false, fal' +
    'se, "latin-1", "strict", 2, "&"], []]',
    '["qsl_bytes", ["%zz~%F0%9F%98%80'#195#176#194#159#194#152#194#128'%' +
    '41%2B%2B", false, false, 2, "&"], []]',
    '["qsl", ["=", false, false, "shift_jis", "replace", null, "&"], []' +
    ']',
    '["qsl_bytes", ["=", false, false, null, "&"], []]',
    '["qsl", ["'#195#169#195#169#195#169'", false, false, "shift_jis", ' +
    '"backslashreplace", 1, ""], {"error": "Separator must be of type s' +
    'tring or bytes."}]',
    '["qsl_bytes", ["'#195#131#194#169#195#131#194#169#195#131#194#169'"' +
    ', false, false, 1, ""], {"error": "Separator must be of type strin' +
    'g or bytes."}]',
    '["qs", ["%zz", true, true, "cp1252", "ignore", null, ""], {"error"' +
    ': "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%zz", true, true, null, ""], {"error": "Separator ' +
    'must be of type string or bytes."}]',
    '["qsl", ["", false, false, "cp1252", "ignore", null, ""], {"error"' +
    ': "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["", false, false, null, ""], {"error": "Separator m' +
    'ust be of type string or bytes."}]',
    '["qs", ["_a&%zz%c30%zz", false, true, "shift_jis", "backslashrepla' +
    'ce", 0, "&&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["_a&%zz%c30%zz", false, true, 0, "&&"], {"error": "' +
    'Max number of fields exceeded"}]',
    '["qsl", ["a0%C3%A9'''#226#130#172'&%00", false, false, "utf-8", "b' +
    'ackslashreplace", null, "&&"], []]',
    '["qsl_bytes", ["a0%C3%A9'''#195#162#194#130#194#172'&%00", false, ' +
    'false, null, "&&"], []]',
    '["qs", ["%", false, false, "ascii", "strict", 0, ";"], {"error": "' +
    'Max number of fields exceeded"}]',
    '["qsl_bytes", ["%", false, false, 0, ";"], {"error": "Max number o' +
    'f fields exceeded"}]',
    '["qs", ["a%FF%C3%A9%c3%F0%9F%98%80", false, true, "latin-1", "stri' +
    'ct", 2, "&"], {"error": "bad query field: ''a%FF%C3%A9%c3%F0%9F%98' +
    '%80''"}]',
    '["qsl_bytes", ["a%FF%C3%A9%c3%F0%9F%98%80", false, true, 2, "&"], ' +
    '{"error": "bad query field: b''a%FF%C3%A9%c3%F0%9F%98%80''"}]',
    '["qs", ["&", true, false, "utf-16-le", "ignore", null, ""], {"erro' +
    'r": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["&", true, false, null, ""], {"error": "Separator m' +
    'ust be of type string or bytes."}]',
    '["qs", ["%c3~.", true, false, "utf-8", "ignore", null, "&"], [["~.' +
    '", [""]]]]',
    '["qsl_bytes", ["%c3~.", true, false, null, "&"], [["'#195#131'~.",' +
    ' ""]]]',
    '["qsl", ["%C3%A9.~", false, false, "utf-8", "replace", 0, "&"], {"' +
    'error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%C3%A9.~", false, false, 0, "&"], {"error": "Max n' +
    'umber of fields exceeded"}]',
    '["qs", ["%26", true, false, "utf-16-le", "backslashreplace", 2, ";' +
    '"], [["\\x26", [""]]]]',
    '["qsl_bytes", ["%26", true, false, 2, ";"], [["&", ""]]]',
    '["qsl", ["%2B.+ %4'#208#182'%E2%820", false, false, "UTF8", "repla' +
    'ce", 1, "&"], []]',
    '["qsl_bytes", ["%2B.+ %4'#195#144#194#182'%E2%820", false, false, ' +
    '1, "&"], []]',
    '["qs", ["~'#127' %c3", true, false, "latin-1", "ignore", null, "&"' +
    '], [["~'#127' '#195#131'", [""]]]]',
    '["qsl_bytes", ["~'#127' %c3", true, false, null, "&"], [["~'#127' ' +
    #195#131'", ""]]]',
    '["qs", ["%\"\n\\.%26%C3%A9", true, false, "utf-8", "ignore", null,' +
    ' "&"], [["%\"\n\\.&'#195#169'", [""]]]]',
    '["qsl_bytes", ["%\"\n\\.%26%C3%A9", true, false, null, "&"], [["%\' +
    '"\n\\.&'#195#131#194#169'", ""]]]',
    '["qsl", ["%C3%A9_.-%E2%82%c3", false, false, "latin-1", "backslash' +
    'replace", null, "&&"], []]',
    '["qsl_bytes", ["%C3%A9_.-%E2%82%c3", false, false, null, "&&"], []' +
    ']',
    '["qsl", ["0+%00-", false, false, "utf-16-le", "strict", 2, ""], {"' +
    'error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["0+%00-", false, false, 2, ""], {"error": "Separato' +
    'r must be of type string or bytes."}]',
    '["qsl", ["%2B\"%00\\", false, true, "UTF8", "backslashreplace", 1,' +
    ' ";"], {"error": "bad query field: ''%2B\"%00\\\\''"}]',
    '["qsl_bytes", ["%2B\"%00\\", false, true, 1, ";"], {"error": "bad ' +
    'query field: b''%2B\"%00\\\\''"}]',
    '["qsl", ["\n%E2%82'#195#169#127'%zz", true, false, "shift_jis", "s' +
    'trict", 1, "&"], [["\n'#231#171#132#195#169#127'%zz", ""]]]',
    '["qsl_bytes", ["\n%E2%82'#195#131#194#169#127'%zz", true, false, 1' +
    ', "&"], [["\n'#195#162#194#130#195#131#194#169#127'%zz", ""]]]',
    '["qsl", ["-Z%41", false, false, "UTF8", "ignore", null, ""], {"err' +
    'or": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["-Z%41", false, false, null, ""], {"error": "Separa' +
    'tor must be of type string or bytes."}]',
    '["qsl", ["'#226#130#172'a\\_%C3%A9", false, true, "latin-1", "repl' +
    'ace", 0, ""], {"error": "Separator must be of type string or bytes' +
    '."}]',
    '["qsl_bytes", ["'#195#162#194#130#194#172'a\\_%C3%A9", false, true' +
    ', 0, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl", ["\n'#195#169'", false, false, "latin-1", "replace", 2, "&' +
    '"], []]',
    '["qsl_bytes", ["\n'#195#131#194#169'", false, false, 2, "&"], []]',
    '["qsl", ["0%4='#226#130#172'%00=", true, false, "latin-1", "replac' +
    'e", 1, "&"], [["0%4", "'#226#130#172'\u0000="]]]',
    '["qsl_bytes", ["0%4='#195#162#194#130#194#172'%00=", true, false, ' +
    '1, "&"], [["0%4", "'#195#162#194#130#194#172'\u0000="]]]',
    '["qsl", ["'#208#182'Z", true, true, "koi8-r", "ignore", 0, ""], {"' +
    'error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["'#195#144#194#182'Z", true, true, 0, ""], {"error"' +
    ': "Separator must be of type string or bytes."}]',
    '["qsl", ["", true, false, "cp1252", "strict", null, ";"], []]',
    '["qsl_bytes", ["", true, false, null, ";"], []]',
    '["qs", ["'#208#182'/", true, true, "utf-16-le", "strict", null, ";' +
    '"], {"error": "bad query field: '''#208#182'/''"}]',
    '["qsl_bytes", ["'#195#144#194#182'/", true, true, null, ";"], {"er' +
    'ror": "bad query field: b''\\xd0\\xb6/''"}]',
    '["qsl", ["%zz.'#226#130#172'%2B", true, true, "UTF8", "replace", 1' +
    ', "&"], {"error": "bad query field: ''%zz.'#226#130#172'%2B''"}]',
    '["qsl_bytes", ["%zz.'#195#162#194#130#194#172'%2B", true, true, 1,' +
    ' "&"], {"error": "bad query field: b''%zz.\\xe2\\x82\\xac%2B''"}]',
    '["qs", ["", false, true, "ascii", "backslashreplace", 2, "&&"], []' +
    ']',
    '["qsl_bytes", ["", false, true, 2, "&&"], []]',
    '["qs", ["%c3%zz%FF", true, true, "koi8-r", "backslashreplace", nul' +
    'l, "&"], {"error": "bad query field: ''%c3%zz%FF''"}]',
    '["qsl_bytes", ["%c3%zz%FF", true, true, null, "&"], {"error": "bad' +
    ' query field: b''%c3%zz%FF''"}]',
    '["qsl", ["%c3", true, false, "utf-8", "replace", 0, ""], {"error":' +
    ' "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%c3", true, false, 0, ""], {"error": "Separator mu' +
    'st be of type string or bytes."}]',
    '["qs", [" %C3%A9'#127'/;%80%81", true, false, "ascii", "replace", ' +
    '1, ";"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", [" %C3%A9'#127'/;%80%81", true, false, 1, ";"], {"er' +
    'ror": "Max number of fields exceeded"}]',
    '["qsl", ["%FF%F0%9F%98%80\\%80%81a%FF%E2%82", false, false, "shift' +
    '_jis", "strict", null, ""], {"error": "Separator must be of type s' +
    'tring or bytes."}]',
    '["qsl_bytes", ["%FF%F0%9F%98%80\\%80%81a%FF%E2%82", false, false, ' +
    'null, ""], {"error": "Separator must be of type string or bytes."}' +
    ']',
    '["qsl", ["", false, false, "cp1252", "backslashreplace", null, ""]' +
    ', {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["", false, false, null, ""], {"error": "Separator m' +
    'ust be of type string or bytes."}]',
    '["qs", ["%%F0%9F%98%80/%F0%9F%98%80-", false, false, "utf-8", "rep' +
    'lace", null, "&&"], []]',
    '["qsl_bytes", ["%%F0%9F%98%80/%F0%9F%98%80-", false, false, null, ' +
    '"&&"], []]',
    '["qs", ["__%\"+", true, false, "utf-8", "strict", null, ""], {"err' +
    'or": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["__%\"+", true, false, null, ""], {"error": "Separa' +
    'tor must be of type string or bytes."}]',
    '["qsl", ["a+%26''+", true, false, "koi8-r", "backslashreplace", 2,' +
    ' "&"], [["a &'' ", ""]]]',
    '["qsl_bytes", ["a+%26''+", true, false, 2, "&"], [["a &'' ", ""]]]',
    '["qs", ["Z%c3\\", true, false, "UTF8", "backslashreplace", 1, ""],' +
    ' {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["Z%c3\\", true, false, 1, ""], {"error": "Separator' +
    ' must be of type string or bytes."}]',
    '["qs", ["''%41%'#195#169'&", true, false, "shift_jis", "strict", 1' +
    ', "&&"], [["''A%'#195#169'&", [""]]]]',
    '["qsl_bytes", ["''%41%'#195#131#194#169'&", true, false, 1, "&&"],' +
    ' [["''A%'#195#131#194#169'&", ""]]]',
    '["qs", ["", false, false, "UTF8", "ignore", 2, "&"], []]',
    '["qsl_bytes", ["", false, false, 2, "&"], []]',
    '["qs", ["_%F0%9F%98%80&'#127'%4%80%81+Z", true, false, "koi8-r", "' +
    'replace", null, ";"], [["_'#208#159#195#183#226#137#164#226#148#128 +
    '&'#127'%4'#226#148#128#226#148#130' Z", [""]]]]',
    '["qsl_bytes", ["_%F0%9F%98%80&'#127'%4%80%81+Z", true, false, null' +
    ', ";"], [["_'#195#176#194#159#194#152#194#128'&'#127'%4'#194#128#194 +
    #129' Z", ""]]]',
    '["qs", ["", false, false, "koi8-r", "backslashreplace", 2, ""], {"' +
    'error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["", false, false, 2, ""], {"error": "Separator must' +
    ' be of type string or bytes."}]',
    '["qs", ["", false, true, "utf-16-le", "backslashreplace", null, "&' +
    '&"], []]',
    '["qsl_bytes", ["", false, true, null, "&&"], []]',
    '["qs", ["%4%26\\%4'#127'\\/.", false, true, "shift_jis", "replace"' +
    ', 0, ";"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%4%26\\%4'#127'\\/.", false, true, 0, ";"], {"erro' +
    'r": "Max number of fields exceeded"}]',
    '["qs", ["''%;&\"", true, false, "UTF8", "replace", null, "&"], [["' +
    '''%;", [""]], ["\"", [""]]]]',
    '["qsl_bytes", ["''%;&\"", true, false, null, "&"], [["''%;", ""], ' +
    '["\"", ""]]]',
    '["qsl", ["%4%00&\"", true, false, "latin-1", "strict", null, "&"],' +
    ' [["%4\u0000", ""], ["\"", ""]]]',
    '["qsl_bytes", ["%4%00&\"", true, false, null, "&"], [["%4\u0000", ' +
    '""], ["\"", ""]]]',
    '["qsl", ["/%40", false, false, "latin-1", "strict", 1, ";"], []]',
    '["qsl_bytes", ["/%40", false, false, 1, ";"], []]',
    '["qs", ["a'#127'+'#127'", true, true, "cp1252", "backslashreplace"' +
    ', 0, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["a'#127'+'#127'", true, true, 0, ""], {"error": "Se' +
    'parator must be of type string or bytes."}]',
    '["qs", ["%zz", false, true, "utf-8", "strict", null, ";"], {"error' +
    '": "bad query field: ''%zz''"}]',
    '["qsl_bytes", ["%zz", false, true, null, ";"], {"error": "bad quer' +
    'y field: b''%zz''"}]',
    '["qs", ["", true, false, "utf-16-le", "replace", 2, "&"], []]',
    '["qsl_bytes", ["", true, false, 2, "&"], []]',
    '["qs", ["~Z%F0%9F%98%80'#226#130#172'%c3%FF", false, false, "utf-8' +
    '", "strict", 0, "&&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["~Z%F0%9F%98%80'#195#162#194#130#194#172'%c3%FF", f' +
    'alse, false, 0, "&&"], {"error": "Max number of fields exceeded"}]',
    '["qs", ["a%2B\\\"=\\", false, false, "UTF8", "ignore", 1, "&&"], [' +
    '["a+\\\"", ["\\"]]]]',
    '["qsl_bytes", ["a%2B\\\"=\\", false, false, 1, "&&"], [["a+\\\"", ' +
    '"\\"]]]',
    '["qs", ["-%2B", true, true, "cp1252", "ignore", 1, ""], {"error": ' +
    '"Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["-%2B", true, true, 1, ""], {"error": "Separator mu' +
    'st be of type string or bytes."}]',
    '["qs", ["", false, true, "utf-8", "ignore", 1, ""], {"error": "Sep' +
    'arator must be of type string or bytes."}]',
    '["qsl_bytes", ["", false, true, 1, ""], {"error": "Separator must ' +
    'be of type string or bytes."}]',
    '["qsl", ["_%41&", false, false, "utf-8", "replace", null, "&"], []' +
    ']',
    '["qsl_bytes", ["_%41&", false, false, null, "&"], []]',
    '["qsl", ["+%4%zzZ'#127'", false, false, "utf-16-le", "strict", 0, ' +
    '";"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["+%4%zzZ'#127'", false, false, 0, ";"], {"error": "' +
    'Max number of fields exceeded"}]',
    '["qs", ["./=%00", true, false, "UTF8", "backslashreplace", null, "' +
    '&"], [["./", ["\u0000"]]]]',
    '["qsl_bytes", ["./=%00", true, false, null, "&"], [["./", "\u0000"' +
    ']]]',
    '["qs", ["%00/Z", false, true, "koi8-r", "ignore", 1, ""], {"error"' +
    ': "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%00/Z", false, true, 1, ""], {"error": "Separator ' +
    'must be of type string or bytes."}]',
    '["qs", ["'#240#159#152#128'\\", true, true, "cp1252", "replace", 0' +
    ', "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["'#195#176#194#159#194#152#194#128'\\", true, true,' +
    ' 0, "&"], {"error": "Max number of fields exceeded"}]',
    '["qs", ["%26%E2%82%F0%9F%98%80 '#240#159#152#128'", true, false, "' +
    'ascii", "backslashreplace", null, "&"], [["&\\xe2\\x82\\xf0\\x9f\\' +
    'x98\\x80 '#240#159#152#128'", [""]]]]',
    '["qsl_bytes", ["%26%E2%82%F0%9F%98%80 '#195#176#194#159#194#152#194 +
    #128'", true, false, null, "&"], [["&'#195#162#194#130#195#176#194#159 +
    #194#152#194#128' '#195#176#194#159#194#152#194#128'", ""]]]',
    '["qs", ["~+", true, false, "utf-16-le", "strict", 0, "&&"], {"erro' +
    'r": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["~+", true, false, 0, "&&"], {"error": "Max number ' +
    'of fields exceeded"}]',
    '["qsl", ["=%c3'#240#159#152#128'%26", false, false, "cp1252", "rep' +
    'lace", 2, "&"], [["", "'#195#131#240#159#152#128'&"]]]',
    '["qsl_bytes", ["=%c3'#195#176#194#159#194#152#194#128'%26", false,' +
    ' false, 2, "&"], [["", "'#195#131#195#176#194#159#194#152#194#128'&' +
    '"]]]',
    '["qsl", ["\n", true, true, "UTF8", "ignore", null, ";"], {"error":' +
    ' "bad query field: ''\\n''"}]',
    '["qsl_bytes", ["\n", true, true, null, ";"], {"error": "bad query ' +
    'field: b''\\n''"}]',
    '["qs", ["0;'#127'%F0%9F%98%80", true, false, "UTF8", "strict", nul' +
    'l, "&"], [["0;'#127#240#159#152#128'", [""]]]]',
    '["qsl_bytes", ["0;'#127'%F0%9F%98%80", true, false, null, "&"], [[' +
    '"0;'#127#195#176#194#159#194#152#194#128'", ""]]]',
    '["qsl", ["&'#208#182'%E2%82%41%41-%80%81%C3%A9", true, false, "shi' +
    'ft_jis", "ignore", null, "&&"], [["&'#208#182#231#171#132'AA-'#239 +
    #190#131#239#189#169'", ""]]]',
    '["qsl_bytes", ["&'#195#144#194#182'%E2%82%41%41-%80%81%C3%A9", tru' +
    'e, false, null, "&&"], [["&'#195#144#194#182#195#162#194#130'AA-'#194 +
    #128#194#129#195#131#194#169'", ""]]]',
    '["qs", ["%80%81/%26''%41", false, false, "cp1252", "ignore", 1, "&' +
    '"], []]',
    '["qsl_bytes", ["%80%81/%26''%41", false, false, 1, "&"], []]',
    '["qs", [".a-;%%41", true, false, "UTF8", "replace", 2, ";"], [[".a' +
    '-", [""]], ["%A", [""]]]]',
    '["qsl_bytes", [".a-;%%41", true, false, 2, ";"], [[".a-", ""], ["%' +
    'A", ""]]]',
    '["qs", ["%4_%E2%82=+%00", true, false, "ascii", "replace", null, "' +
    ';"], [["%4_'#239#191#189#239#191#189'", [" \u0000"]]]]',
    '["qsl_bytes", ["%4_%E2%82=+%00", true, false, null, ";"], [["%4_'#195 +
    #162#194#130'", " \u0000"]]]',
    '["qsl", ["%26%C3%A9/a'#208#182'", false, false, "utf-16-le", "stri' +
    'ct", 2, "&"], []]',
    '["qsl_bytes", ["%26%C3%A9/a'#195#144#194#182'", false, false, 2, "' +
    '&"], []]',
    '["qsl", ["%F0%9F%98%80\"\\'#208#182'", true, true, "UTF8", "strict' +
    '", null, "&"], {"error": "bad query field: ''%F0%9F%98%80\"\\\\'#208 +
    #182'''"}]',
    '["qsl_bytes", ["%F0%9F%98%80\"\\'#195#144#194#182'", true, true, n' +
    'ull, "&"], {"error": "bad query field: b''%F0%9F%98%80\"\\\\\\xd0\' +
    '\xb6''"}]',
    '["qs", ["%00+", true, false, "utf-16-le", "backslashreplace", null' +
    ', "&"], [["'#226#128#128'", [""]]]]',
    '["qsl_bytes", ["%00+", true, false, null, "&"], [["\u0000 ", ""]]]',
    '["qsl", ["%C3%A9a%4Z%C3%A9''", false, true, "utf-8", "backslashrep' +
    'lace", null, "&"], {"error": "bad query field: \"%C3%A9a%4Z%C3%A9''' +
    '\""}]',
    '["qsl_bytes", ["%C3%A9a%4Z%C3%A9''", false, true, null, "&"], {"er' +
    'ror": "bad query field: b\"%C3%A9a%4Z%C3%A9''\""}]',
    '["qs", ["%C3%A9Z", true, true, "koi8-r", "ignore", 1, "&"], {"erro' +
    'r": "bad query field: ''%C3%A9Z''"}]',
    '["qsl_bytes", ["%C3%A9Z", true, true, 1, "&"], {"error": "bad quer' +
    'y field: b''%C3%A9Z''"}]',
    '["qs", ["'#226#130#172'  '#208#182'~", false, false, "utf-8", "str' +
    'ict", null, "&"], []]',
    '["qsl_bytes", ["'#195#162#194#130#194#172'  '#195#144#194#182'~", ' +
    'false, false, null, "&"], []]',
    '["qsl", ["'#240#159#152#128#226#130#172'%C3%A9", false, true, "utf' +
    '-8", "backslashreplace", null, "&"], {"error": "bad query field: ''' +
    #240#159#152#128#226#130#172'%C3%A9''"}]',
    '["qsl_bytes", ["'#195#176#194#159#194#152#194#128#195#162#194#130#194 +
    #172'%C3%A9", false, true, null, "&"], {"error": "bad query field: ' +
    'b''\\xf0\\x9f\\x98\\x80\\xe2\\x82\\xac%C3%A9''"}]',
    '["qsl", ["\"%FF%c3", false, false, "koi8-r", "ignore", 2, ""], {"e' +
    'rror": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["\"%FF%c3", false, false, 2, ""], {"error": "Separa' +
    'tor must be of type string or bytes."}]',
    '["qsl", ["%zz%00%E2%82%F0%9F%98%80a%4%00+", false, true, "latin-1"' +
    ', "strict", 2, ""], {"error": "Separator must be of type string or' +
    ' bytes."}]',
    '["qsl_bytes", ["%zz%00%E2%82%F0%9F%98%80a%4%00+", false, true, 2, ' +
    '""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl", ["-%2B%FF%FF%FF", true, true, "utf-8", "backslashreplace",' +
    ' null, "&"], {"error": "bad query field: ''-%2B%FF%FF%FF''"}]',
    '["qsl_bytes", ["-%2B%FF%FF%FF", true, true, null, "&"], {"error": ' +
    '"bad query field: b''-%2B%FF%FF%FF''"}]',
    '["qsl", ["_=\n\n%80%81'#208#182';", false, true, "ascii", "replace' +
    '", null, "&"], [["_", "\n\n'#239#191#189#239#191#189#208#182';"]]]',
    '["qsl_bytes", ["_=\n\n%80%81'#195#144#194#182';", false, true, nul' +
    'l, "&"], [["_", "\n\n'#194#128#194#129#195#144#194#182';"]]]',
    '["qsl", ["='#226#130#172'", false, false, "utf-8", "backslashrepla' +
    'ce", null, "&"], [["", "'#226#130#172'"]]]',
    '["qsl_bytes", ["='#195#162#194#130#194#172'", false, false, null, ' +
    '"&"], [["", "'#195#162#194#130#194#172'"]]]',
    '["qs", ["%FF%C3%A9&%80%81+%c3", true, true, "latin-1", "ignore", 1' +
    ', "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%FF%C3%A9&%80%81+%c3", true, true, 1, "&"], {"erro' +
    'r": "Max number of fields exceeded"}]',
    '["qsl", ["%C3%A9%80%81%4%", false, false, "cp1252", "backslashrepl' +
    'ace", 1, ";"], []]',
    '["qsl_bytes", ["%C3%A9%80%81%4%", false, false, 1, ";"], []]',
    '["qs", ["='#208#182'%80%81'#240#159#152#128#195#169'", false, fals' +
    'e, "ascii", "replace", 1, "&&"], [["", ["'#208#182#239#191#189#239 +
    #191#189#240#159#152#128#195#169'"]]]]',
    '["qsl_bytes", ["='#195#144#194#182'%80%81'#195#176#194#159#194#152 +
    #194#128#195#131#194#169'", false, false, 1, "&&"], [["", "'#195#144 +
    #194#182#194#128#194#129#195#176#194#159#194#152#194#128#195#131#194 +
    #169'"]]]',
    '["qs", ["", false, false, "UTF8", "ignore", null, ""], {"error": "' +
    'Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["", false, false, null, ""], {"error": "Separator m' +
    'ust be of type string or bytes."}]',
    '["qs", ["%zz", true, true, "ascii", "ignore", 2, ""], {"error": "S' +
    'eparator must be of type string or bytes."}]',
    '["qsl_bytes", ["%zz", true, true, 2, ""], {"error": "Separator mus' +
    't be of type string or bytes."}]',
    '["qsl", ["%00", true, false, "cp1252", "backslashreplace", 2, "&"]' +
    ', [["\u0000", ""]]]',
    '["qsl_bytes", ["%00", true, false, 2, "&"], [["\u0000", ""]]]',
    '["qs", ["%FFa", false, true, "latin-1", "strict", null, ""], {"err' +
    'or": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%FFa", false, true, null, ""], {"error": "Separato' +
    'r must be of type string or bytes."}]',
    '["qs", ["=", true, false, "cp1252", "ignore", null, "&"], [["", ["' +
    '"]]]]',
    '["qsl_bytes", ["=", true, false, null, "&"], [["", ""]]]',
    '["qs", ["'#240#159#152#128''' '#208#182'a%2B", true, true, "UTF8",' +
    ' "replace", 2, ";"], {"error": "bad query field: \"'#240#159#152#128 +
    ''' '#208#182'a%2B\""}]',
    '["qsl_bytes", ["'#195#176#194#159#194#152#194#128''' '#195#144#194 +
    #182'a%2B", true, true, 2, ";"], {"error": "bad query field: b\"\\x' +
    'f0\\x9f\\x98\\x80'' \\xd0\\xb6a%2B\""}]',
    '["qs", ["%2B'#127'%F0%9F%98%80", true, false, "UTF8", "ignore", 1,' +
    ' "&"], [["+'#127#240#159#152#128'", [""]]]]',
    '["qsl_bytes", ["%2B'#127'%F0%9F%98%80", true, false, 1, "&"], [["+' +
    #127#195#176#194#159#194#152#194#128'", ""]]]',
    '["qsl", ["", false, false, "koi8-r", "backslashreplace", null, "&"' +
    '], []]',
    '["qsl_bytes", ["", false, false, null, "&"], []]',
    '["qsl", ["", true, true, "shift_jis", "ignore", null, "&"], []]',
    '["qsl_bytes", ["", true, true, null, "&"], []]',
    '["qsl", ["'#240#159#152#128'aZ\n", false, true, "utf-16-le", "igno' +
    're", null, "&"], {"error": "bad query field: '''#240#159#152#128'a' +
    'Z\\n''"}]',
    '["qsl_bytes", ["'#195#176#194#159#194#152#194#128'aZ\n", false, tr' +
    'ue, null, "&"], {"error": "bad query field: b''\\xf0\\x9f\\x98\\x8' +
    '0aZ\\n''"}]',
    '["qs", ["%26%2B.%80%81+%00%FF", true, true, "latin-1", "ignore", n' +
    'ull, "&&"], {"error": "bad query field: ''%26%2B.%80%81+%00%FF''"}' +
    ']',
    '["qsl_bytes", ["%26%2B.%80%81+%00%FF", true, true, null, "&&"], {"' +
    'error": "bad query field: b''%26%2B.%80%81+%00%FF''"}]',
    '["qsl", ["/", true, false, "koi8-r", "strict", null, "&"], [["/", ' +
    '""]]]',
    '["qsl_bytes", ["/", true, false, null, "&"], [["/", ""]]]',
    '["qsl", ["%2B%%41\n%80%81/%E2%82 ", true, false, "shift_jis", "rep' +
    'lace", null, ";"], [["+%A\n'#239#191#189#239#191#189'/'#231#171#132 +
    ' ", ""]]]',
    '["qsl_bytes", ["%2B%%41\n%80%81/%E2%82 ", true, false, null, ";"],' +
    ' [["+%A\n'#194#128#194#129'/'#195#162#194#130' ", ""]]]',
    '["qsl", [".\\", true, true, "shift_jis", "ignore", 2, "&"], {"erro' +
    'r": "bad query field: ''.\\\\''"}]',
    '["qsl_bytes", [".\\", true, true, 2, "&"], {"error": "bad query fi' +
    'eld: b''.\\\\''"}]',
    '["qsl", ["%c3\\%'#226#130#172'+/;%E2%82", true, true, "utf-16-le",' +
    ' "strict", 0, ""], {"error": "Separator must be of type string or ' +
    'bytes."}]',
    '["qsl_bytes", ["%c3\\%'#195#162#194#130#194#172'+/;%E2%82", true, ' +
    'true, 0, ""], {"error": "Separator must be of type string or bytes' +
    '."}]',
    '["qs", ["%80%81", true, false, "utf-16-le", "replace", 0, ";"], {"' +
    'error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%80%81", true, false, 0, ";"], {"error": "Max numb' +
    'er of fields exceeded"}]',
    '["qsl", ["\n'#127'%FFZ+-", false, false, "utf-8", "ignore", null, ' +
    '"&&"], []]',
    '["qsl_bytes", ["\n'#127'%FFZ+-", false, false, null, "&&"], []]',
    '["qs", ["-'#208#182'\\%", false, true, "latin-1", "strict", null, ' +
    '";"], {"error": "bad query field: ''-'#208#182'\\\\%''"}]',
    '["qsl_bytes", ["-'#195#144#194#182'\\%", false, true, null, ";"], ' +
    '{"error": "bad query field: b''-\\xd0\\xb6\\\\%''"}]',
    '["qsl", ["%26%4%00-0", false, false, "cp1252", "strict", null, "&"' +
    '], []]',
    '["qsl_bytes", ["%26%4%00-0", false, false, null, "&"], []]',
    '["qsl", ["/'#208#182' Z", true, false, "koi8-r", "replace", 1, "&"' +
    '], [["/'#208#182' Z", ""]]]',
    '["qsl_bytes", ["/'#195#144#194#182' Z", true, false, 1, "&"], [["/' +
    #195#144#194#182' Z", ""]]]',
    '["qs", ["", true, false, "ascii", "ignore", 1, "&"], []]',
    '["qsl_bytes", ["", true, false, 1, "&"], []]',
    '["qsl", ["%80%81'#240#159#152#128'&%F0%9F%98%80'#240#159#152#128'%' +
    '%C3%A9", true, true, "UTF8", "strict", 1, ";"], {"error": "bad que' +
    'ry field: ''%80%81'#240#159#152#128'&%F0%9F%98%80'#240#159#152#128 +
    '%%C3%A9''"}]',
    '["qsl_bytes", ["%80%81'#195#176#194#159#194#152#194#128'&%F0%9F%98' +
    '%80'#195#176#194#159#194#152#194#128'%%C3%A9", true, true, 1, ";"]' +
    ', {"error": "bad query field: b''%80%81\\xf0\\x9f\\x98\\x80&%F0%9F' +
    '%98%80\\xf0\\x9f\\x98\\x80%%C3%A9''"}]',
    '["qs", ["%F0%9F%98%80.%_\n'#208#182'", false, false, "cp1252", "st' +
    'rict", null, ";"], []]',
    '["qsl_bytes", ["%F0%9F%98%80.%_\n'#195#144#194#182'", false, false' +
    ', null, ";"], []]',
    '["qs", ["%FF%4Z", true, false, "utf-8", "backslashreplace", null, ' +
    '"&"], [["\\xff%4Z", [""]]]]',
    '["qsl_bytes", ["%FF%4Z", true, false, null, "&"], [["'#195#191'%4Z' +
    '", ""]]]',
    '["qs", ["%E2%82a'#208#182'%C3%A9\\\\", false, false, "UTF8", "repl' +
    'ace", 1, ""], {"error": "Separator must be of type string or bytes' +
    '."}]',
    '["qsl_bytes", ["%E2%82a'#195#144#194#182'%C3%A9\\\\", false, false' +
    ', 1, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qs", ["%26", true, false, "shift_jis", "ignore", null, "&&"], [[' +
    '"&", [""]]]]',
    '["qsl_bytes", ["%26", true, false, null, "&&"], [["&", ""]]]',
    '["qsl", ["", true, false, "utf-16-le", "strict", 0, "&"], []]',
    '["qsl_bytes", ["", true, false, 0, "&"], []]',
    '["qsl", ["=%41'#226#130#172'+''", true, false, "UTF8", "backslashr' +
    'eplace", 2, "&"], [["", "A'#226#130#172' ''"]]]',
    '["qsl_bytes", ["=%41'#195#162#194#130#194#172'+''", true, false, 2' +
    ', "&"], [["", "A'#195#162#194#130#194#172' ''"]]]',
    '["qs", ["&-%zz", false, false, "UTF8", "replace", null, "&"], []]',
    '["qsl_bytes", ["&-%zz", false, false, null, "&"], []]',
    '["qs", [";'#208#182'Z", true, false, "cp1252", "replace", 1, "&&"]' +
    ', [[";'#208#182'Z", [""]]]]',
    '["qsl_bytes", [";'#195#144#194#182'Z", true, false, 1, "&&"], [[";' +
    #195#144#194#182'Z", ""]]]',
    '["qsl", ["%zz%41.&%26\\", false, true, "koi8-r", "strict", null, "' +
    '"], {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%zz%41.&%26\\", false, true, null, ""], {"error": ' +
    '"Separator must be of type string or bytes."}]',
    '["qs", ["%C3%A9'#127#240#159#152#128'%00%FF.+'#240#159#152#128'", ' +
    'false, true, "ascii", "backslashreplace", null, "&"], {"error": "b' +
    'ad query field: ''%C3%A9\\x7f'#240#159#152#128'%00%FF.+'#240#159#152 +
    #128'''"}]',
    '["qsl_bytes", ["%C3%A9'#127#195#176#194#159#194#152#194#128'%00%FF' +
    '.+'#195#176#194#159#194#152#194#128'", false, true, null, "&"], {"' +
    'error": "bad query field: b''%C3%A9\\x7f\\xf0\\x9f\\x98\\x80%00%FF' +
    '.+\\xf0\\x9f\\x98\\x80''"}]',
    '["qsl", ["'#195#169'", false, true, "utf-8", "backslashreplace", 0' +
    ', "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["'#195#131#194#169'", false, true, 0, "&"], {"error' +
    '": "Max number of fields exceeded"}]',
    '["qsl", ["&", false, false, "cp1252", "backslashreplace", 2, "&"],' +
    ' []]',
    '["qsl_bytes", ["&", false, false, 2, "&"], []]',
    '["qsl", ["/'#195#169'\n_&%2B\\%", true, false, "ascii", "strict", ' +
    '0, "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["/'#195#131#194#169'\n_&%2B\\%", true, false, 0, "&' +
    '"], {"error": "Max number of fields exceeded"}]',
    '["qsl", ["", false, false, "UTF8", "ignore", null, "&"], []]',
    '["qsl_bytes", ["", false, false, null, "&"], []]',
    '["qsl", ["%26%c3/", false, false, "shift_jis", "replace", null, "&' +
    '&"], []]',
    '["qsl_bytes", ["%26%c3/", false, false, null, "&&"], []]',
    '["qs", ["'#195#169'\"+", false, false, "latin-1", "backslashreplac' +
    'e", null, ";"], []]',
    '["qsl_bytes", ["'#195#131#194#169'\"+", false, false, null, ";"], ' +
    '[]]',
    '["qsl", ["%4%FFZ%41", true, false, "shift_jis", "replace", null, "' +
    '&"], [["%4'#239#191#189'ZA", ""]]]',
    '["qsl_bytes", ["%4%FFZ%41", true, false, null, "&"], [["%4'#195#191 +
    'ZA", ""]]]',
    '["qsl", ["%C3%A9Z;\"\\+\n%26", false, false, "UTF8", "strict", nul' +
    'l, "&&"], []]',
    '["qsl_bytes", ["%C3%A9Z;\"\\+\n%26", false, false, null, "&&"], []' +
    ']',
    '["qs", ["%E2%82a", false, false, "shift_jis", "strict", 1, ""], {"' +
    'error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%E2%82a", false, false, 1, ""], {"error": "Separat' +
    'or must be of type string or bytes."}]',
    '["qsl", ["a", false, true, "cp1252", "backslashreplace", null, "&"' +
    '], {"error": "bad query field: ''a''"}]',
    '["qsl_bytes", ["a", false, true, null, "&"], {"error": "bad query ' +
    'field: b''a''"}]',
    '["qs", ["%2B%00 a%%%FFa", false, false, "latin-1", "replace", null' +
    ', ";"], []]',
    '["qsl_bytes", ["%2B%00 a%%%FFa", false, false, null, ";"], []]',
    '["qsl", [";'#226#130#172'%C3%A90=", false, false, "utf-16-le", "st' +
    'rict", null, "&"], []]',
    '["qsl_bytes", [";'#195#162#194#130#194#172'%C3%A90=", false, false' +
    ', null, "&"], []]',
    '["qsl", ["%2B%E2%82", true, false, "cp1252", "replace", null, ""],' +
    ' {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%2B%E2%82", true, false, null, ""], {"error": "Sep' +
    'arator must be of type string or bytes."}]',
    '["qs", ["", true, false, "cp1252", "replace", null, ";"], []]',
    '["qsl_bytes", ["", true, false, null, ";"], []]',
    '["qs", ["%c3'#208#182'%41.", true, true, "ascii", "strict", null, ' +
    '"&"], {"error": "bad query field: ''%c3'#208#182'%41.''"}]',
    '["qsl_bytes", ["%c3'#195#144#194#182'%41.", true, true, null, "&"]' +
    ', {"error": "bad query field: b''%c3\\xd0\\xb6%41.''"}]',
    '["qs", ["%00 ''%26'#195#169'%C3%A9'#195#169#226#130#172'", false, ' +
    'false, "cp1252", "strict", 0, ""], {"error": "Separator must be of' +
    ' type string or bytes."}]',
    '["qsl_bytes", ["%00 ''%26'#195#131#194#169'%C3%A9'#195#131#194#169 +
    #195#162#194#130#194#172'", false, false, 0, ""], {"error": "Separa' +
    'tor must be of type string or bytes."}]',
    '["qs", ["\n%2B'''#195#169'", true, true, "utf-16-le", "ignore", 2,' +
    ' ";"], {"error": "bad query field: \"\\n%2B'''#195#169'\""}]',
    '["qsl_bytes", ["\n%2B'''#195#131#194#169'", true, true, 2, ";"], {' +
    '"error": "bad query field: b\"\\n%2B''\\xc3\\xa9\""}]',
    '["qsl", ["/-", false, false, "utf-16-le", "replace", 2, "&"], []]',
    '["qsl_bytes", ["/-", false, false, 2, "&"], []]',
    '["qsl", ["\" &%zz'#127'.''/", true, false, "utf-16-le", "ignore", ' +
    'null, "&"], [["\" ", ""], ["'#231#168#165#231#189#186#226#156#174'"' +
    ', ""]]]',
    '["qsl_bytes", ["\" &%zz'#127'.''/", true, false, null, "&"], [["\"' +
    ' ", ""], ["%zz'#127'.''/", ""]]]',
    '["qsl", ["%2B%zz%", true, false, "koi8-r", "backslashreplace", nul' +
    'l, "&"], [["+%zz%", ""]]]',
    '["qsl_bytes", ["%2B%zz%", true, false, null, "&"], [["+%zz%", ""]]' +
    ']',
    '["qs", ["+", false, false, "shift_jis", "replace", null, "&&"], []' +
    ']',
    '["qsl_bytes", ["+", false, false, null, "&&"], []]',
    '["qsl", ["%410'#240#159#152#128'", false, false, "shift_jis", "ign' +
    'ore", null, "&"], []]',
    '["qsl_bytes", ["%410'#195#176#194#159#194#152#194#128'", false, fa' +
    'lse, null, "&"], []]',
    '["qs", ["%41-&\\%4%", true, false, "utf-8", "ignore", null, "&&"],' +
    ' [["A-&\\%4%", [""]]]]',
    '["qsl_bytes", ["%41-&\\%4%", true, false, null, "&&"], [["A-&\\%4%' +
    '", ""]]]',
    '["qsl", ["%c3%E2%82'#226#130#172#127'", false, false, "utf-8", "re' +
    'place", 2, "&&"], []]',
    '["qsl_bytes", ["%c3%E2%82'#195#162#194#130#194#172#127'", false, f' +
    'alse, 2, "&&"], []]',
    '["qsl", ["%zz'#208#182'%410/==%zz", false, false, "latin-1", "igno' +
    're", 0, ""], {"error": "Separator must be of type string or bytes.' +
    '"}]',
    '["qsl_bytes", ["%zz'#195#144#194#182'%410/==%zz", false, false, 0,' +
    ' ""], {"error": "Separator must be of type string or bytes."}]',
    '["qs", ["/'#127';", false, false, "latin-1", "replace", null, "&"]' +
    ', []]',
    '["qsl_bytes", ["/'#127';", false, false, null, "&"], []]',
    '["qs", ["%%", true, true, "UTF8", "ignore", null, "&"], {"error": ' +
    '"bad query field: ''%%''"}]',
    '["qsl_bytes", ["%%", true, true, null, "&"], {"error": "bad query ' +
    'field: b''%%''"}]',
    '["qs", ["-%E2%82 '#240#159#152#128'%2B", false, false, "utf-8", "r' +
    'eplace", 0, "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["-%E2%82 '#195#176#194#159#194#152#194#128'%2B", fa' +
    'lse, false, 0, "&"], {"error": "Max number of fields exceeded"}]',
    '["qs", ["%'#208#182#240#159#152#128'%00%%4'#127'", false, false, "' +
    'cp1252", "backslashreplace", 2, "&"], []]',
    '["qsl_bytes", ["%'#195#144#194#182#195#176#194#159#194#152#194#128 +
    '%00%%4'#127'", false, false, 2, "&"], []]',
    '["qsl", ["\\&%FF%FF%%", false, true, "utf-16-le", "ignore", 1, "&"' +
    '], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["\\&%FF%FF%%", false, true, 1, "&"], {"error": "Max' +
    ' number of fields exceeded"}]',
    '["qs", ["%E2%82-;0%410 %c3", false, false, "ascii", "replace", 1, ' +
    '"&"], []]',
    '["qsl_bytes", ["%E2%82-;0%410 %c3", false, false, 1, "&"], []]',
    '["qsl", [";%26%C3%A9", false, true, "UTF8", "replace", null, "&"],' +
    ' {"error": "bad query field: '';%26%C3%A9''"}]',
    '["qsl_bytes", [";%26%C3%A9", false, true, null, "&"], {"error": "b' +
    'ad query field: b'';%26%C3%A9''"}]',
    '["qs", [" ", true, false, "latin-1", "strict", null, ";"], [[" ", ' +
    '[""]]]]',
    '["qsl_bytes", [" ", true, false, null, ";"], [[" ", ""]]]',
    '["qsl", ["-\\", true, false, "ascii", "ignore", null, ""], {"error' +
    '": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["-\\", true, false, null, ""], {"error": "Separator' +
    ' must be of type string or bytes."}]',
    '["qsl", ["", true, false, "utf-8", "backslashreplace", 2, "&"], []' +
    ']',
    '["qsl_bytes", ["", true, false, 2, "&"], []]',
    '["qsl", ["a\"'#195#169'%c3", false, false, "latin-1", "ignore", nu' +
    'll, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["a\"'#195#131#194#169'%c3", false, false, null, ""]' +
    ', {"error": "Separator must be of type string or bytes."}]',
    '["qs", ["'#195#169#240#159#152#128'%2B", false, true, "cp1252", "b' +
    'ackslashreplace", null, "&"], {"error": "bad query field: '''#195#169 +
    #240#159#152#128'%2B''"}]',
    '["qsl_bytes", ["'#195#131#194#169#195#176#194#159#194#152#194#128'%' +
    '2B", false, true, null, "&"], {"error": "bad query field: b''\\xc3' +
    '\\xa9\\xf0\\x9f\\x98\\x80%2B''"}]',
    '["qs", ["", false, true, "cp1252", "strict", 1, ";"], []]',
    '["qsl_bytes", ["", false, true, 1, ";"], []]',
    '["qs", ["0%41'#208#182'%26%80%81'#195#169'%F0%9F%98%80", true, fal' +
    'se, "koi8-r", "ignore", 1, ""], {"error": "Separator must be of ty' +
    'pe string or bytes."}]',
    '["qsl_bytes", ["0%41'#195#144#194#182'%26%80%81'#195#131#194#169'%' +
    'F0%9F%98%80", true, false, 1, ""], {"error": "Separator must be of' +
    ' type string or bytes."}]',
    '["qsl", ["_'#127#208#182'%00%FF%c3/", false, false, "utf-16-le", "' +
    'replace", 2, ""], {"error": "Separator must be of type string or b' +
    'ytes."}]',
    '["qsl_bytes", ["_'#127#195#144#194#182'%00%FF%c3/", false, false, ' +
    '2, ""], {"error": "Separator must be of type string or bytes."}]',
    '["qsl", ["\n", true, false, "latin-1", "backslashreplace", 1, ""],' +
    ' {"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["\n", true, false, 1, ""], {"error": "Separator mus' +
    't be of type string or bytes."}]',
    '["qs", ["'#208#182'%41'#240#159#152#128'+", true, true, "ascii", "' +
    'ignore", 0, "&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["'#195#144#194#182'%41'#195#176#194#159#194#152#194 +
    #128'+", true, true, 0, "&"], {"error": "Max number of fields excee' +
    'ded"}]',
    '["qsl", ["%2B", false, true, "ascii", "ignore", 0, "&"], {"error":' +
    ' "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%2B", false, true, 0, "&"], {"error": "Max number ' +
    'of fields exceeded"}]',
    '["qs", ["\"", true, false, "UTF8", "strict", 0, "&"], {"error": "M' +
    'ax number of fields exceeded"}]',
    '["qsl_bytes", ["\"", true, false, 0, "&"], {"error": "Max number o' +
    'f fields exceeded"}]',
    '["qsl", ["-", true, true, "utf-8", "backslashreplace", 1, ""], {"e' +
    'rror": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["-", true, true, 1, ""], {"error": "Separator must ' +
    'be of type string or bytes."}]',
    '["qsl", ["-''", true, false, "cp1252", "strict", null, "&&"], [["-' +
    '''", ""]]]',
    '["qsl_bytes", ["-''", true, false, null, "&&"], [["-''", ""]]]',
    '["qsl", ["\"%F0%9F%98%80", false, false, "koi8-r", "replace", 2, "' +
    '&&"], []]',
    '["qsl_bytes", ["\"%F0%9F%98%80", false, false, 2, "&&"], []]',
    '["qs", ["\n''\"%26%F0%9F%98%80a;''", false, false, "koi8-r", "igno' +
    're", 0, "&&"], {"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["\n''\"%26%F0%9F%98%80a;''", false, false, 0, "&&"]' +
    ', {"error": "Max number of fields exceeded"}]',
    '["qs", ["_&\n'#226#130#172'\\%80%81", false, false, "latin-1", "ig' +
    'nore", null, "&"], []]',
    '["qsl_bytes", ["_&\n'#195#162#194#130#194#172'\\%80%81", false, fa' +
    'lse, null, "&"], []]',
    '["qsl", ["\n'#226#130#172#226#130#172'\\'#208#182'=%E2%82'#127'", ' +
    'true, false, "shift_jis", "backslashreplace", null, "&"], [["\n'#226 +
    #130#172#226#130#172'\\'#208#182'", "'#231#171#132#127'"]]]',
    '["qsl_bytes", ["\n'#195#162#194#130#194#172#195#162#194#130#194#172 +
    '\\'#195#144#194#182'=%E2%82'#127'", true, false, null, "&"], [["\n' +
    #195#162#194#130#194#172#195#162#194#130#194#172'\\'#195#144#194#182 +
    '", "'#195#162#194#130#127'"]]]',
    '["qs", ["%zz", false, false, "UTF8", "backslashreplace", 0, "&"], ' +
    '{"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["%zz", false, false, 0, "&"], {"error": "Max number' +
    ' of fields exceeded"}]',
    '["qs", ["", false, false, "utf-16-le", "backslashreplace", 0, ";"]' +
    ', []]',
    '["qsl_bytes", ["", false, false, 0, ";"], []]',
    '["qsl", ["'#226#130#172'_Z/'#127'0/%26", false, false, "koi8-r", "' +
    'backslashreplace", null, ";"], []]',
    '["qsl_bytes", ["'#195#162#194#130#194#172'_Z/'#127'0/%26", false, ' +
    'false, null, ";"], []]',
    '["qs", ["~&+", true, false, "utf-8", "replace", 2, "&"], [["~", ["' +
    '"]], [" ", [""]]]]',
    '["qsl_bytes", ["~&+", true, false, 2, "&"], [["~", ""], [" ", ""]]' +
    ']',
    '["qs", ["\"_'#208#182'", true, true, "utf-16-le", "ignore", null, ' +
    '"&"], {"error": "bad query field: ''\"_'#208#182'''"}]',
    '["qsl_bytes", ["\"_'#195#144#194#182'", true, true, null, "&"], {"' +
    'error": "bad query field: b''\"_\\xd0\\xb6''"}]',
    '["qs", ["%c3", false, false, "ascii", "replace", 1, ""], {"error":' +
    ' "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["%c3", false, false, 1, ""], {"error": "Separator m' +
    'ust be of type string or bytes."}]',
    '["qsl", ["\"%zz+%c3%FF%26\".", false, false, "UTF8", "backslashrep' +
    'lace", null, "&"], []]',
    '["qsl_bytes", ["\"%zz+%c3%FF%26\".", false, false, null, "&"], []]',
    '["qsl", ["'#208#182'", true, false, "koi8-r", "ignore", null, ";"]' +
    ', [["'#208#182'", ""]]]',
    '["qsl_bytes", ["'#195#144#194#182'", true, false, null, ";"], [["'#195 +
    #144#194#182'", ""]]]',
    '["qsl", ["a=1&a=2&b=3", true, false, "koi8-r", "strict", 1, ""], {' +
    '"error": "Separator must be of type string or bytes."}]',
    '["qsl_bytes", ["a=1&a=2&b=3", true, false, 1, ""], {"error": "Sepa' +
    'rator must be of type string or bytes."}]',
    '["qsl", ["a=1;b=2", true, false, "utf-16-le", "strict", 2, "&&"], ' +
    '[["a", "1;b=2"]]]',
    '["qsl_bytes", ["a=1;b=2", true, false, 2, "&&"], [["a", "1;b=2"]]]',
    '["qs", ["&&", true, false, "koi8-r", "backslashreplace", 0, "&"], ' +
    '{"error": "Max number of fields exceeded"}]',
    '["qsl_bytes", ["&&", true, false, 0, "&"], {"error": "Max number o' +
    'f fields exceeded"}]',
    '["qsl", ["=", false, false, "utf-8", "replace", 0, "&"], {"error":' +
    ' "Max number of fields exceeded"}]',
    '["qsl_bytes", ["=", false, false, 0, "&"], {"error": "Max number o' +
    'f fields exceeded"}]',
    '["qsl", ["a==b", false, false, "shift_jis", "backslashreplace", 1,' +
    ' "&"], [["a", "=b"]]]',
    '["qsl_bytes", ["a==b", false, false, 1, "&"], [["a", "=b"]]]',
    '["urlencode", [[[[], null]], true, "/", "utf-8", "strict", "quote"' +
    '], "%5B%5D=None"]',
    '["urlencode", [[[1000000000000000000000000000000, null], [-12, 100' +
    '0000000000000000000000000000]], true, " &", "cp1252", "backslashre' +
    'place", "quote_plus"], "1000000000000000000000000000000=None&-12=1' +
    '000000000000000000000000000000"]',
    '["urlencode", [[[0, -12], [true, ["'#195#169'"]], [100000000000000' +
    '0000000000000000, "a b"]], false, " &", "shift_jis", "backslashrep' +
    'lace", "quote"], "0=-12&True=%5B%27%5Cxe9%27%5D&100000000000000000' +
    '0000000000000=a b"]',
    '["urlencode", [[], true, " &", "cp1252", "strict", "quote"], ""]',
    '["urlencode", [[[true, -12]], false, " &", "utf-16-le", "replace",' +
    ' "quote"], "T%00r%00u%00e%00=-%001%002%00"]',
    '["urlencode", [{"1e+100": {"k": 1, "l": 2}}, true, "", "UTF8", "re' +
    'place", "quote"], "1e%2B100=k&1e%2B100=l"]',
    '["urlencode", [{"": "x&y", "-12": 0}, true, "", "utf-16-le", "back' +
    'slashreplace", "quote"], "=x%00%26%00y%00&-%001%002%00=0%00"]',
    '["urlencode", [[[-12, 1.5]], false, "/", "koi8-r", "backslashrepla' +
    'ce", "quote_plus"], "-12=1.5"]',
    '["urlencode", [{"True": [], "[[1, 2]]": ["'#195#169'"], "0": "it''' +
    's"}, true, " &", "koi8-r", "strict", "quote"], {"error": "''charma' +
    'p'' codec can''t encode character ''\\xe9'' in position 0: charact' +
    'er maps to <undefined>"}]',
    '["urlencode", [[[["'#195#169'"], null], [-12, [1, "a b", null]], [' +
    '"a b", -12]], false, "/", "shift_jis", "backslashreplace", "quote"' +
    '], "%5B%27%5Cxe9%27%5D=None&-12=%5B1%2C%20%27a%20b%27%2C%20None%5D' +
    '&a%20b=-12"]',
    '["urlencode", [[["", "x&y"], ["a b", 10000000000000000000000000000' +
    '00]], false, "", "cp1252", "ignore", "quote"], "=x%26y&a%20b=10000' +
    '00000000000000000000000000"]',
    '["urlencode", [[["'#195#169#226#130#172'", [[1, 2]]]], false, "/",' +
    ' "shift_jis", "replace", "quote"], "%3F%3F=%5B%5B1%2C%202%5D%5D"]',
    '["urlencode", [[[-12, ""]], true, "", "shift_jis", "ignore", "quot' +
    'e"], "-12="]',
    '["urlencode", [{"['''#195#169''']": {"k": 1, "l": 2}, "True": "it''' +
    's", "None": 0}, false, "", "latin-1", "replace", "quote_plus"], "%' +
    '5B%27%E9%27%5D=%7B%27k%27%3A+1%2C+%27l%27%3A+2%7D&True=it%27s&None' +
    '=0"]',
    '["urlencode", [[["it''s", 0], [["'#195#169'"], null], [["'#195#169 +
    '"], -12]], true, "", "utf-8", "ignore", "quote"], "it%27s=0&%5B%27' +
    '%C3%A9%27%5D=None&%5B%27%C3%A9%27%5D=-12"]',
    '["urlencode", [[], true, "/", "UTF8", "ignore", "quote"], ""]',
    '["urlencode", [[[["'#195#169'"], null], [["'#195#169'"], "a b"], [' +
    '1e+100, 1000000000000000000000000000000]], false, " &", "UTF8", "i' +
    'gnore", "quote_plus"], "%5B%27%C3%A9%27%5D=None&%5B%27%C3%A9%27%5D' +
    '=a+b&1e%2B100=1000000000000000000000000000000"]',
    '["urlencode", [{"1.5": "'#195#169#226#130#172'", "-12": ["'#195#169 +
    '"]}, false, " &", "koi8-r", "replace", "quote"], "1.5=%3F%3F&-12=%' +
    '5B%27%3F%27%5D"]',
    '["urlencode", [{}, false, " &", "cp1252", "strict", "quote_plus"],' +
    ' ""]',
    '["urlencode", [[], false, "", "utf-16-le", "replace", "quote"], ""' +
    ']',
    '["urlencode", [[[[], [1, "a b", null]], ["a b", ["'#195#169'"]]], ' +
    'true, "", "UTF8", "ignore", "quote_plus"], "%5B%5D=1&%5B%5D=a+b&%5' +
    'B%5D=None&a+b=%C3%A9"]',
    '["urlencode", [{"it''s": 0}, false, " &", "latin-1", "ignore", "qu' +
    'ote_plus"], "it%27s=0"]',
    '["urlencode", [[["it''s", [[1, 2]]], [[], ""], [[], 1.5]], false, ' +
    '"/", "shift_jis", "backslashreplace", "quote"], "it%27s=%5B%5B1%2C' +
    '%202%5D%5D&%5B%5D=&%5B%5D=1.5"]',
    '["urlencode", [{"1e+100": 1e+100, "[[1, 2]]": 0}, true, "/", "lati' +
    'n-1", "ignore", "quote_plus"], "1e%2B100=1e%2B100&%5B%5B1%2C+2%5D%' +
    '5D=0"]',
    '["urlencode", [[[[1, "a b", null], "a b"], [1000000000000000000000' +
    '000000000, ["'#195#169'"]], ["x&y", ["'#195#169'"]]], false, " &",' +
    ' "utf-16-le", "ignore", "quote_plus"], "%5B%001%00%2C%00+%00%27%00' +
    'a%00+%00b%00%27%00%2C%00+%00N%00o%00n%00e%00%5D%00=a%00+%00b%00&1%' +
    '000%000%000%000%000%000%000%000%000%000%000%000%000%000%000%000%00' +
    '0%000%000%000%000%000%000%000%000%000%000%000%000%000%00=%5B%00%27' +
    '%00%E9%00%27%00%5D%00&x%00&%00y%00=%5B%00%27%00%E9%00%27%00%5D%00"' +
    ']',
    '["urlencode", [[[["'#195#169'"], [[1, 2]]], [{"k": 1, "l": 2}, 0],' +
    ' [1.5, 1.5]], true, " &", "UTF8", "ignore", "quote"], "%5B%27%C3%A' +
    '9%27%5D=%5B1%2C 2%5D&%7B%27k%27%3A 1%2C %27l%27%3A 2%7D=0&1.5=1.5"' +
    ']',
    '["urlencode", [[["x&y", 0], ["'#195#169#226#130#172'", [[1, 2]]]],' +
    ' true, "/", "UTF8", "ignore", "quote"], "x%26y=0&%C3%A9%E2%82%AC=%' +
    '5B1%2C%202%5D"]',
    '["urlencode", [[], true, "", "latin-1", "replace", "quote"], ""]',
    '["urlencode", [{"": 0}, false, " &", "UTF8", "replace", "quote"], ' +
    '"=0"]',
    '["urlencode", [{"True": null, "1e+100": "x&y"}, true, " &", "koi8-' +
    'r", "ignore", "quote_plus"], "True=None&1e%2B100=x&y"]',
    '["urlencode", [[], false, "", "utf-16-le", "backslashreplace", "qu' +
    'ote_plus"], ""]',
    '["urlencode", [[[[[1, 2]], 1.5], [null, true]], true, "/", "utf-16' +
    '-le", "strict", "quote"], "%5B%00%5B%001%00%2C%00%20%002%00%5D%00%' +
    '5D%00=1%00.%005%00&N%00o%00n%00e%00=T%00r%00u%00e%00"]',
    '["urlencode", [[["", -12], [[], true], [10000000000000000000000000' +
    '00000, "it''s"]], true, " &", "utf-8", "backslashreplace", "quote"' +
    '], "=-12&%5B%5D=True&1000000000000000000000000000000=it%27s"]',
    '["urlencode", [{"0": null}, false, "", "cp1252", "backslashreplace' +
    '", "quote_plus"], "0=None"]',
    '["urlencode", [[["a b", "it''s"]], true, "/", "latin-1", "strict",' +
    ' "quote_plus"], "a+b=it%27s"]',
    '["urlencode", [{"0": [], "-12": true}, false, " &", "shift_jis", "' +
    'backslashreplace", "quote"], "0=%5B%5D&-12=True"]',
    '["urlencode", [[["", {"k": 1, "l": 2}]], true, " &", "cp1252", "re' +
    'place", "quote"], "=k&=l"]',
    '["urlencode", [[[{"k": 1, "l": 2}, "it''s"]], true, "/", "UTF8", "' +
    'replace", "quote_plus"], "%7B%27k%27%3A+1%2C+%27l%27%3A+2%7D=it%27' +
    's"]',
    '["urlencode", [{"x&y": null, "1000000000000000000000000000000": "i' +
    't''s", "[1, ''a b'', None]": null}, true, " &", "latin-1", "strict' +
    '", "quote"], "x&y=None&1000000000000000000000000000000=it%27s&%5B1' +
    '%2C %27a b%27%2C None%5D=None"]',
    '["urlencode", [[[0, true]], true, "", "shift_jis", "strict", "quot' +
    'e_plus"], "0=True"]',
    '["urlencode", [[], true, "/", "UTF8", "ignore", "quote"], ""]',
    '["urlencode", [{}, true, "/", "shift_jis", "ignore", "quote_plus"]' +
    ', ""]',
    '["urlencode", [[], true, " &", "shift_jis", "backslashreplace", "q' +
    'uote_plus"], ""]',
    '["urlencode", [{}, true, " &", "ascii", "replace", "quote_plus"], ' +
    '""]',
    '["urlencode", [[], true, " &", "utf-8", "strict", "quote_plus"], "' +
    '"]',
    '["urlencode", [{"0": ["'#195#169'"]}, true, "", "shift_jis", "back' +
    'slashreplace", "quote"], "0=%5Cxe9"]',
    '["urlencode", [[[1.5, 1e+100], [1000000000000000000000000000000, t' +
    'rue], ["'#195#169#226#130#172'", ["'#195#169'"]]], false, " &", "u' +
    'tf-8", "strict", "quote"], "1.5=1e%2B100&1000000000000000000000000' +
    '000000=True&%C3%A9%E2%82%AC=%5B%27%C3%A9%27%5D"]',
    '["urlencode", [[[1.5, ["'#195#169'"]], [1e+100, "x&y"], [{"k": 1, ' +
    '"l": 2}, true]], false, "", "koi8-r", "strict", "quote_plus"], {"e' +
    'rror": "''charmap'' codec can''t encode character ''\\xe9'' in pos' +
    'ition 2: character maps to <undefined>"}]',
    '["urlencode", [[], false, "/", "cp1252", "backslashreplace", "quot' +
    'e_plus"], ""]',
    '["urlencode", [[[0, []], [[], [[1, 2]]]], false, "", "utf-8", "rep' +
    'lace", "quote_plus"], "0=%5B%5D&%5B%5D=%5B%5B1%2C+2%5D%5D"]',
    '["urlencode", [[[["'#195#169'"], [[1, 2]]]], false, "/", "UTF8", "' +
    'replace", "quote"], "%5B%27%C3%A9%27%5D=%5B%5B1%2C%202%5D%5D"]',
    '["urlencode", [[[null, ""], ["a b", ""], [-12, "'#195#169#226#130#172 +
    '"]], true, " &", "koi8-r", "strict", "quote"], {"error": "''charma' +
    'p'' codec can''t encode characters in position 0-1: character maps' +
    ' to <undefined>"}]',
    '["urlencode", [{"1e+100": {"k": 1, "l": 2}, "True": "a b"}, true, ' +
    '"/", "ascii", "ignore", "quote_plus"], "1e%2B100=k&1e%2B100=l&True' +
    '=a+b"]',
    '["urlencode", [{"['''#195#169''']": "a b"}, false, "", "cp1252", "' +
    'replace", "quote_plus"], "%5B%27%E9%27%5D=a+b"]',
    '["urlencode", [{"0": true, "-12": 1.5}, false, " &", "latin-1", "b' +
    'ackslashreplace", "quote"], "0=True&-12=1.5"]',
    '["urlencode", [{"0": 0, "[]": [1, "a b", null]}, false, "/", "asci' +
    'i", "replace", "quote"], "0=0&%5B%5D=%5B1%2C%20%27a%20b%27%2C%20No' +
    'ne%5D"]',
    '["urlencode", [[[0, 1000000000000000000000000000000], [{"k": 1, "l' +
    '": 2}, []], [[], []]], true, "/", "UTF8", "strict", "quote"], "0=1' +
    '000000000000000000000000000000"]',
    '["urlencode", [{"": -12, "None": "a b"}, false, " &", "utf-8", "ig' +
    'nore", "quote_plus"], "=-12&None=a+b"]',
    '["urlencode", [[], true, " &", "utf-16-le", "strict", "quote_plus"' +
    '], ""]',
    '["urlencode", [[["a b", "a b"], [true, "it''s"], [1.5, "a b"]], fa' +
    'lse, "", "ascii", "backslashreplace", "quote_plus"], "a+b=a+b&True' +
    '=it%27s&1.5=a+b"]',
    '["urlencode", [[], false, "", "latin-1", "ignore", "quote"], ""]',
    '["urlencode", [{}, false, "", "utf-8", "backslashreplace", "quote_' +
    'plus"], ""]',
    '["urlencode", [{"it''s": "it''s", "True": ""}, true, "/", "latin-1' +
    '", "replace", "quote"], "it%27s=it%27s&True="]',
    '["urlencode", [[[[[1, 2]], "'#195#169#226#130#172'"]], true, "", "' +
    'ascii", "ignore", "quote_plus"], "%5B%5B1%2C+2%5D%5D="]',
    '["urlencode", [{}, true, " &", "utf-16-le", "ignore", "quote_plus"' +
    '], ""]',
    '["urlencode", [[[{"k": 1, "l": 2}, 0], [["'#195#169'"], ["'#195#169 +
    '"]], [null, null]], true, "/", "ascii", "ignore", "quote_plus"], "' +
    '%7B%27k%27%3A+1%2C+%27l%27%3A+2%7D=0&%5B%27%27%5D=&None=None"]',
    '["urlencode", [{"1000000000000000000000000000000": "it''s"}, true,' +
    ' "", "koi8-r", "strict", "quote_plus"], "1000000000000000000000000' +
    '000000=it%27s"]',
    '["urlencode", [[], false, "", "cp1252", "replace", "quote_plus"], ' +
    '""]',
    '["urlencode", [{"[]": -12, "0": true}, false, "", "latin-1", "repl' +
    'ace", "quote_plus"], "%5B%5D=-12&0=True"]',
    '["urlencode", [{"1.5": -12, "['''#195#169''']": 100000000000000000' +
    '0000000000000}, false, "", "shift_jis", "replace", "quote_plus"], ' +
    '"1.5=-12&%5B%27%3F%27%5D=1000000000000000000000000000000"]',
    '["urlencode", [[[1000000000000000000000000000000, true], [null, nu' +
    'll]], true, "", "latin-1", "strict", "quote_plus"], "1000000000000' +
    '000000000000000000=True&None=None"]',
    '["urlencode", [[], true, "/", "UTF8", "backslashreplace", "quote"]' +
    ', ""]',
    '["urlencode", [{"x&y": {"k": 1, "l": 2}, "{''k'': 1, ''l'': 2}": 1' +
    '000000000000000000000000000000}, true, " &", "ascii", "replace", "' +
    'quote"], "x&y=k&x&y=l&%7B%27k%27%3A 1%2C %27l%27%3A 2%7D=100000000' +
    '0000000000000000000000"]',
    '["urlencode", [[[[1, "a b", null], {"k": 1, "l": 2}], [[[1, 2]], 1' +
    '.5]], true, " &", "ascii", "replace", "quote"], "%5B1%2C %27a b%27' +
    '%2C None%5D=k&%5B1%2C %27a b%27%2C None%5D=l&%5B%5B1%2C 2%5D%5D=1.' +
    '5"]',
    '["urlencode", [{"x&y": true, "{''k'': 1, ''l'': 2}": 0}, false, ""' +
    ', "utf-16-le", "replace", "quote"], "x%00%26%00y%00=T%00r%00u%00e%' +
    '00&%7B%00%27%00k%00%27%00%3A%00%20%001%00%2C%00%20%00%27%00l%00%27' +
    '%00%3A%00%20%002%00%7D%00=0%00"]',
    '["urlencode", [[["it''s", null]], false, "/", "UTF8", "replace", "' +
    'quote_plus"], "it%27s=None"]',
    '["urlencode", [{"1000000000000000000000000000000": 0}, false, "", ' +
    '"ascii", "strict", "quote_plus"], "1000000000000000000000000000000' +
    '=0"]',
    '["urlencode", [{"1000000000000000000000000000000": 1e+100, "": "x&' +
    'y"}, true, " &", "utf-8", "backslashreplace", "quote_plus"], "1000' +
    '000000000000000000000000000=1e%2B100&=x&y"]',
    '["urlencode", [[[1000000000000000000000000000000, "'#195#169#226#130 +
    #172'"], [1.5, ["'#195#169'"]]], false, " &", "koi8-r", "backslashr' +
    'eplace", "quote"], "1000000000000000000000000000000=%5Cxe9%5Cu20ac' +
    '&1.5=%5B%27%5Cxe9%27%5D"]',
    '["urlencode", [{}, false, "/", "ascii", "ignore", "quote_plus"], "' +
    '"]',
    '["urlencode", [{"[1, ''a b'', None]": "a b", "x&y": 10000000000000' +
    '00000000000000000, "['''#195#169''']": 100000000000000000000000000' +
    '0000}, true, "/", "ascii", "backslashreplace", "quote"], "%5B1%2C%' +
    '20%27a%20b%27%2C%20None%5D=a%20b&x%26y=100000000000000000000000000' +
    '0000&%5B%27%5Cxe9%27%5D=1000000000000000000000000000000"]',
    '["urlencode", [{"0": -12, "None": "x&y"}, true, "/", "cp1252", "re' +
    'place", "quote_plus"], "0=-12&None=x%26y"]',
    '["urlencode", [[[-12, true], ["'#195#169#226#130#172'", {"k": 1, "' +
    'l": 2}], [-12, true]], false, "", "utf-16-le", "replace", "quote_p' +
    'lus"], "-%001%002%00=T%00r%00u%00e%00&%E9%00%AC%20=%7B%00%27%00k%0' +
    '0%27%00%3A%00+%001%00%2C%00+%00%27%00l%00%27%00%3A%00+%002%00%7D%0' +
    '0&-%001%002%00=T%00r%00u%00e%00"]',
    '["urlencode", [[[[], ["'#195#169'"]], [-12, "x&y"]], true, " &", "' +
    'shift_jis", "strict", "quote_plus"], {"error": "''shift_jis'' code' +
    'c can''t encode character ''\\xe9'' in position 0: illegal multiby' +
    'te sequence"}]',
    '["urlencode", [[[[], 0]], false, " &", "utf-8", "strict", "quote"]' +
    ', "%5B%5D=0"]',
    '["urlencode", [[], false, " &", "koi8-r", "strict", "quote_plus"],' +
    ' ""]',
    '["urlencode", [{"1e+100": [1, "a b", null], "0": 1e+100}, false, "' +
    '/", "shift_jis", "replace", "quote_plus"], "1e%2B100=%5B1%2C+%27a+' +
    'b%27%2C+None%5D&0=1e%2B100"]',
    '["urlencode", [[[{"k": 1, "l": 2}, "'#195#169#226#130#172'"], [[[1' +
    ', 2]], 0], [[[1, 2]], ["'#195#169'"]]], true, "", "koi8-r", "repla' +
    'ce", "quote"], "%7B%27k%27%3A%201%2C%20%27l%27%3A%202%7D=%3F%3F&%5' +
    'B%5B1%2C%202%5D%5D=0&%5B%5B1%2C%202%5D%5D=%3F"]',
    '["urlencode", [{"[]": [], "x&y": "'#195#169#226#130#172'", "'#195#169 +
    #226#130#172'": {"k": 1, "l": 2}}, true, " &", "ascii", "replace", ' +
    '"quote"], "x&y=%3F%3F&%3F%3F=k&%3F%3F=l"]',
    '["urlencode", [{}, true, "", "cp1252", "strict", "quote_plus"], ""' +
    ']',
    '["urlencode", [{"": 1000000000000000000000000000000, "None": 1e+10' +
    '0}, false, "/", "shift_jis", "ignore", "quote"], "=100000000000000' +
    '0000000000000000&None=1e%2B100"]',
    '["urlencode", [{"": "x&y"}, false, " &", "cp1252", "ignore", "quot' +
    'e_plus"], "=x&y"]',
    '["urlencode", [[[-12, "a b"], [1000000000000000000000000000000, 1e' +
    '+100]], true, "/", "koi8-r", "strict", "quote_plus"], "-12=a+b&100' +
    '0000000000000000000000000000=1e%2B100"]',
    '["urlencode", [{"[[1, 2]]": "it''s"}, false, " &", "shift_jis", "r' +
    'eplace", "quote"], "%5B%5B1%2C 2%5D%5D=it%27s"]',
    '["urlencode", [{"1000000000000000000000000000000": 1e+100}, true, ' +
    '"/", "latin-1", "ignore", "quote_plus"], "100000000000000000000000' +
    '0000000=1e%2B100"]',
    '["urlencode", [{"x&y": 1e+100}, false, "/", "latin-1", "replace", ' +
    '"quote_plus"], "x%26y=1e%2B100"]',
    '["urlencode", [{"0": null}, false, " &", "koi8-r", "replace", "quo' +
    'te"], "0=None"]',
    '["urlencode", [[], true, " &", "cp1252", "strict", "quote_plus"], ' +
    '""]',
    '["urlencode", [[[1000000000000000000000000000000, []], [[1, "a b",' +
    ' null], -12]], true, "/", "ascii", "backslashreplace", "quote_plus' +
    '"], "%5B1%2C+%27a+b%27%2C+None%5D=-12"]',
    '["urlencode", [{"['''#195#169''']": ["'#195#169'"], "None": "it''s' +
    '"}, true, "", "UTF8", "strict", "quote"], "%5B%27%C3%A9%27%5D=%C3%' +
    'A9&None=it%27s"]',
    '["urlencode", [[[true, "x&y"], ["'#195#169#226#130#172'", 10000000' +
    '00000000000000000000000]], true, "", "utf-8", "ignore", "quote"], ' +
    '"True=x%26y&%C3%A9%E2%82%AC=1000000000000000000000000000000"]',
    '["urlencode", [[[0, 1000000000000000000000000000000], [{"k": 1, "l' +
    '": 2}, [[1, 2]]]], false, " &", "shift_jis", "ignore", "quote_plus' +
    '"], "0=1000000000000000000000000000000&%7B%27k%27%3A+1%2C+%27l%27%' +
    '3A+2%7D=%5B%5B1%2C+2%5D%5D"]',
    '["urlencode", [[[1.5, ["'#195#169'"]], ["", {"k": 1, "l": 2}]], tr' +
    'ue, "/", "ascii", "strict", "quote_plus"], {"error": "''ascii'' co' +
    'dec can''t encode character ''\\xe9'' in position 0: ordinal not i' +
    'n range(128)"}]',
    '["urlencode", [{"1.5": [], "['''#195#169''']": "it''s"}, true, " &' +
    '", "utf-16-le", "backslashreplace", "quote_plus"], "%5B%00%27%00%E' +
    '9%00%27%00%5D%00=i%00t%00%27%00s%00"]',
    '["urlencode", [[[1e+100, "x&y"], ["a b", null]], false, " &", "utf' +
    '-16-le", "ignore", "quote"], "1%00e%00%2B%001%000%000%00=x%00&%00y' +
    '%00&a%00 %00b%00=N%00o%00n%00e%00"]',
    '["urlencode", [[[[], [[1, 2]]], ["it''s", -12], [{"k": 1, "l": 2},' +
    ' ["'#195#169'"]]], false, "", "shift_jis", "ignore", "quote_plus"]' +
    ', "%5B%5D=%5B%5B1%2C+2%5D%5D&it%27s=-12&%7B%27k%27%3A+1%2C+%27l%27' +
    '%3A+2%7D=%5B%27%27%5D"]',
    '["urlencode", [[[["'#195#169'"], "a b"], [[], ["'#195#169'"]], [nu' +
    'll, 1.5]], true, " &", "utf-8", "ignore", "quote"], "%5B%27%C3%A9%' +
    '27%5D=a b&%5B%5D=%C3%A9&None=1.5"]',
    '["urlencode", [[[[[1, 2]], "it''s"], [true, 1.5], [[1, "a b", null' +
    '], "x&y"]], false, "/", "latin-1", "ignore", "quote_plus"], "%5B%5' +
    'B1%2C+2%5D%5D=it%27s&True=1.5&%5B1%2C+%27a+b%27%2C+None%5D=x%26y"]',
    '["urlencode", [{"True": "a b"}, true, "/", "utf-8", "ignore", "quo' +
    'te"], "True=a%20b"]',
    '["urlencode", [[["", "x&y"], [null, "a b"]], false, " &", "koi8-r"' +
    ', "backslashreplace", "quote_plus"], "=x&y&None=a+b"]',
    '["urlencode", [[["a b", ["'#195#169'"]]], false, "/", "cp1252", "s' +
    'trict", "quote_plus"], "a+b=%5B%27%E9%27%5D"]',
    '["urlencode", [[["a b", "x&y"], [[[1, 2]], -12]], true, " &", "UTF' +
    '8", "strict", "quote"], "a b=x&y&%5B%5B1%2C 2%5D%5D=-12"]',
    '["urlencode", [{"True": 0}, false, "/", "cp1252", "replace", "quot' +
    'e"], "True=0"]',
    '["urlencode", [[["", ["'#195#169'"]], [1e+100, 1e+100], ["'#195#169 +
    #226#130#172'", -12]], true, "/", "utf-8", "replace", "quote_plus"]' +
    ', "=%C3%A9&1e%2B100=1e%2B100&%C3%A9%E2%82%AC=-12"]',
    '["urlencode", [[[1e+100, "x&y"], [1e+100, 100000000000000000000000' +
    '0000000]], true, " &", "ascii", "strict", "quote_plus"], "1e%2B100' +
    '=x&y&1e%2B100=1000000000000000000000000000000"]',
    '["urlencode", [[["x&y", "x&y"]], true, "", "shift_jis", "strict", ' +
    '"quote_plus"], "x%26y=x%26y"]',
    '["urlencode", [{"True": "'#195#169#226#130#172'"}, false, " &", "k' +
    'oi8-r", "backslashreplace", "quote_plus"], "True=%5Cxe9%5Cu20ac"]',
    '["urlencode", [{"-12": null, "[]": [[1, 2]]}, true, "", "shift_jis' +
    '", "strict", "quote_plus"], "-12=None&%5B%5D=%5B1%2C+2%5D"]',
    '["urlencode", [{"'#195#169#226#130#172'": "", "None": true}, true,' +
    ' "/", "koi8-r", "ignore", "quote_plus"], "=&None=True"]',
    '["urlencode", [[[1.5, [[1, 2]]], ["it''s", ""]], true, "", "koi8-r' +
    '", "strict", "quote"], "1.5=%5B1%2C%202%5D&it%27s="]',
    '["urlencode", [{"{''k'': 1, ''l'': 2}": {"k": 1, "l": 2}, "x&y": 1' +
    'e+100}, true, "", "utf-16-le", "backslashreplace", "quote"], "%7B%' +
    '00%27%00k%00%27%00%3A%00%20%001%00%2C%00%20%00%27%00l%00%27%00%3A%' +
    '00%20%002%00%7D%00=k%00&%7B%00%27%00k%00%27%00%3A%00%20%001%00%2C%' +
    '00%20%00%27%00l%00%27%00%3A%00%20%002%00%7D%00=l%00&x%00%26%00y%00' +
    '=1%00e%00%2B%001%000%000%00"]',
    '["urlencode", [[[true, true], ["it''s", "'#195#169#226#130#172'"]]' +
    ', true, "/", "ascii", "ignore", "quote_plus"], "True=True&it%27s="' +
    ']',
    '["urlencode", [[[true, "it''s"], [{"k": 1, "l": 2}, "it''s"]], fal' +
    'se, "/", "UTF8", "replace", "quote"], "True=it%27s&%7B%27k%27%3A%2' +
    '01%2C%20%27l%27%3A%202%7D=it%27s"]',
    '["urlencode", [[[null, "it''s"], [1.5, ["'#195#169'"]]], true, "/"' +
    ', "cp1252", "backslashreplace", "quote_plus"], "None=it%27s&1.5=%E' +
    '9"]',
    '["urlencode", [[], true, "", "utf-16-le", "backslashreplace", "quo' +
    'te_plus"], ""]',
    '["urlencode", [[[[1, "a b", null], ""]], false, " &", "koi8-r", "r' +
    'eplace", "quote"], "%5B1%2C %27a b%27%2C None%5D="]',
    '["urlencode", [[], true, "/", "latin-1", "backslashreplace", "quot' +
    'e"], ""]',
    '["urlencode", [[["'#195#169#226#130#172'", "'#195#169#226#130#172'"' +
    ']], true, "", "latin-1", "ignore", "quote"], "%E9=%E9"]',
    '["urlencode", [[[null, null], [["'#195#169'"], true], ["x&y", ""]]' +
    ', true, "/", "shift_jis", "strict", "quote_plus"], {"error": "''sh' +
    'ift_jis'' codec can''t encode character ''\\xe9'' in position 2: i' +
    'llegal multibyte sequence"}]',
    '["urlencode", [{"1.5": {"k": 1, "l": 2}}, true, "", "koi8-r", "bac' +
    'kslashreplace", "quote"], "1.5=k&1.5=l"]',
    '["urlencode", [{"None": ["'#195#169'"]}, false, "/", "shift_jis", ' +
    '"replace", "quote_plus"], "None=%5B%27%3F%27%5D"]',
    '["urlencode", [[[["'#195#169'"], -12], [-12, "it''s"]], true, " &"' +
    ', "latin-1", "backslashreplace", "quote"], "%5B%27%E9%27%5D=-12&-1' +
    '2=it%27s"]',
    '["urlencode", [[[[[1, 2]], 1000000000000000000000000000000]], true' +
    ', "", "utf-16-le", "ignore", "quote"], "%5B%00%5B%001%00%2C%00%20%' +
    '002%00%5D%00%5D%00=1%000%000%000%000%000%000%000%000%000%000%000%0' +
    '00%000%000%000%000%000%000%000%000%000%000%000%000%000%000%000%000' +
    '%000%000%00"]',
    '["urlencode", [{"": [], "x&y": "'#195#169#226#130#172'", "1e+100":' +
    ' 1e+100}, false, " &", "cp1252", "backslashreplace", "quote"], "=%' +
    '5B%5D&x&y=%E9%80&1e%2B100=1e%2B100"]',
    '["urlencode", [[], false, "", "utf-16-le", "strict", "quote"], ""]',
    '["urlencode", [{"a b": "x&y"}, false, "", "utf-8", "backslashrepla' +
    'ce", "quote"], "a%20b=x%26y"]',
    '["urlencode", [{"[1, ''a b'', None]": true}, true, "/", "latin-1",' +
    ' "replace", "quote_plus"], "%5B1%2C+%27a+b%27%2C+None%5D=True"]',
    '["urlencode", [{"'#195#169#226#130#172'": -12, "True": {"k": 1, "l' +
    '": 2}}, true, " &", "cp1252", "backslashreplace", "quote"], "%E9%8' +
    '0=-12&True=k&True=l"]',
    '["urlencode", [{"{''k'': 1, ''l'': 2}": "", "None": 0}, true, " &"' +
    ', "cp1252", "ignore", "quote"], "%7B%27k%27%3A 1%2C %27l%27%3A 2%7' +
    'D=&None=0"]',
    '["urlencode", [[["", "x&y"]], false, "/", "utf-8", "strict", "quot' +
    'e_plus"], "=x%26y"]',
    '["urlencode", [{}, false, "/", "utf-16-le", "backslashreplace", "q' +
    'uote_plus"], ""]',
    '["urlencode", [[["x&y", "x&y"], [true, true]], false, " &", "UTF8"' +
    ', "ignore", "quote_plus"], "x&y=x&y&True=True"]',
    '["urlencode", [[[["'#195#169'"], ["'#195#169'"]]], true, "/", "koi' +
    '8-r", "backslashreplace", "quote_plus"], "%5B%27%5Cxe9%27%5D=%5Cxe' +
    '9"]',
    '["urlencode", [[[true, 0], [null, 1.5]], true, "/", "shift_jis", "' +
    'strict", "quote"], "True=0&None=1.5"]',
    '["urlencode", [[["", ["'#195#169'"]], ["a b", null]], true, "", "l' +
    'atin-1", "strict", "quote_plus"], "=%E9&a+b=None"]',
    '["urlencode", [{"0": true, "it''s": 1e+100, "{''k'': 1, ''l'': 2}"' +
    ': 1.5}, false, "/", "koi8-r", "strict", "quote_plus"], "0=True&it%' +
    '27s=1e%2B100&%7B%27k%27%3A+1%2C+%27l%27%3A+2%7D=1.5"]',
    '["urlencode", [{"x&y": "it''s", "'#195#169#226#130#172'": 10000000' +
    '00000000000000000000000}, true, " &", "shift_jis", "ignore", "quot' +
    'e"], "x&y=it%27s&=1000000000000000000000000000000"]',
    '["urlencode", [[], true, "", "utf-8", "strict", "quote"], ""]',
    '["urlencode", [[[[1, "a b", null], true]], true, "", "utf-16-le", ' +
    '"strict", "quote"], "%5B%001%00%2C%00%20%00%27%00a%00%20%00b%00%27' +
    '%00%2C%00%20%00N%00o%00n%00e%00%5D%00=T%00r%00u%00e%00"]',
    '["urlencode", [{"[]": [[1, 2]]}, false, "/", "shift_jis", "replace' +
    '", "quote_plus"], "%5B%5D=%5B%5B1%2C+2%5D%5D"]',
    '["urlencode", [[[{"k": 1, "l": 2}, []], [1000000000000000000000000' +
    '000000, true]], true, " &", "cp1252", "backslashreplace", "quote"]' +
    ', "1000000000000000000000000000000=True"]',
    '["urlencode", [[], true, "", "koi8-r", "strict", "quote_plus"], ""' +
    ']',
    '["urlencode", [{"[[1, 2]]": null}, false, " &", "utf-16-le", "back' +
    'slashreplace", "quote_plus"], "%5B%00%5B%001%00%2C%00+%002%00%5D%0' +
    '0%5D%00=N%00o%00n%00e%00"]',
    '["urlencode", [{"[]": [1, "a b", null], "['''#195#169''']": ""}, f' +
    'alse, "/", "ascii", "ignore", "quote_plus"], "%5B%5D=%5B1%2C+%27a+' +
    'b%27%2C+None%5D&%5B%27%27%5D="]',
    '["urlencode", [{"'#195#169#226#130#172'": 100000000000000000000000' +
    '0000000, "-12": ["'#195#169'"]}, false, "", "cp1252", "ignore", "q' +
    'uote"], "%E9%80=1000000000000000000000000000000&-12=%5B%27%E9%27%5' +
    'D"]',
    '["urlencode", [[["x&y", ""]], true, " &", "cp1252", "strict", "quo' +
    'te_plus"], "x&y="]',
    '["urlencode", [[[true, []]], false, " &", "cp1252", "backslashrepl' +
    'ace", "quote"], "True=%5B%5D"]',
    '["urlencode", [[[[1, "a b", null], null]], false, "", "koi8-r", "b' +
    'ackslashreplace", "quote"], "%5B1%2C%20%27a%20b%27%2C%20None%5D=No' +
    'ne"]',
    '["urlencode", [[[[[1, 2]], "a b"], [{"k": 1, "l": 2}, [[1, 2]]]], ' +
    'false, " &", "latin-1", "ignore", "quote_plus"], "%5B%5B1%2C+2%5D%' +
    '5D=a+b&%7B%27k%27%3A+1%2C+%27l%27%3A+2%7D=%5B%5B1%2C+2%5D%5D"]',
    '["urlencode", [[[1.5, [1, "a b", null]], [-12, null], ["it''s", ["' +
    #195#169'"]]], false, "/", "UTF8", "ignore", "quote_plus"], "1.5=%5' +
    'B1%2C+%27a+b%27%2C+None%5D&-12=None&it%27s=%5B%27%C3%A9%27%5D"]',
    '["urlencode", ["", false, "", "utf-8", "strict", "quote"], ""]',
    '["urlencode", ["ab", false, "", "utf-8", "strict", "quote"], {"err' +
    'or": "not a valid non-string sequence or mapping object"}]',
    '["urlencode", [5, false, "", "utf-8", "strict", "quote"], {"error"' +
    ': "not a valid non-string sequence or mapping object"}]',
    '["urlencode", [null, false, "", "utf-8", "strict", "quote"], {"err' +
    'or": "not a valid non-string sequence or mapping object"}]',
    '["urlencode", [["ab"], false, "", "utf-8", "strict", "quote"], {"e' +
    'rror": "not a valid non-string sequence or mapping object"}]',
    '["urlencode", [[1], false, "", "utf-8", "strict", "quote"], {"erro' +
    'r": "not a valid non-string sequence or mapping object"}]',
    '["unwrap", [""], ""]',
    '["unwrap", ["<URL:http://x/>"], "http://x/"]',
    '["unwrap", [" <http://x> "], "http://x"]',
    '["unwrap", ["<URL: a >"], "a"]',
    '["unwrap", ["URL:x"], "x"]',
    '["unwrap", ["'#226#128#131'x'#194#160'"], "x"]',
    '["unwrap", ["\u001cx'#194#133'"], "x"]',
    '["unwrap", ["<x"], "<x"]',
    '["unwrap", ["<"], "<"]',
    '["unwrap", ["<>"], ""]',
    '["unwrap", ["url:x"], "url:x"]',
    '["to_bytes", [""], ""]',
    '["to_bytes", ["http://x"], "http://x"]',
    '["to_bytes", ["'#195#169'"], {"error": "URL '''#195#169''' contain' +
    's non-ASCII characters"}]',
    '["to_bytes", ["it''s '#226#130#172'"], {"error": "URL \"it''s '#226 +
    #130#172'\" contains non-ASCII characters"}]',
    '["to_bytes", ["a\nb"], "a\nb"]',
    '["splittype", ["tel://%41.com/?/../#a?b\n"], ["tel", "//%41.com/?/' +
    '../#a?b\n"]]',
    '["splithost", ["tel://%41.com/?/../#a?b\n"], [null, "tel://%41.com' +
    '/?/../#a?b\n"]]',
    '["splituser", ["tel://%41.com/?/../#a?b\n"], [null, "tel://%41.com' +
    '/?/../#a?b\n"]]',
    '["splitpasswd", ["tel://%41.com/?/../#a?b\n"], ["tel", "//%41.com/' +
    '?/../#a?b\n"]]',
    '["splitport", ["tel://%41.com/?/../#a?b\n"], ["tel://%41.com/?/../' +
    '#a?b\n", null]]',
    '["splitquery", ["tel://%41.com/?/../#a?b\n"], ["tel://%41.com/?/..' +
    '/#a", "b\n"]]',
    '["splittag", ["tel://%41.com/?/../#a?b\n"], ["tel://%41.com/?/../"' +
    ', "a?b\n"]]',
    '["splitattr", ["tel://%41.com/?/../#a?b\n"], ["tel://%41.com/?/../' +
    '#a?b\n", []]]',
    '["splitvalue", ["tel://%41.com/?/../#a?b\n"], ["tel://%41.com/?/..' +
    '/#a?b\n", null]]',
    '["splitnport", ["tel://%41.com/?/../#a?b\n", 80], ["tel", null]]',
    '["splittype", [" ftp://[g::]/%7Ea?#f"], [" ftp", "//[g::]/%7Ea?#f"' +
    ']]',
    '["splithost", [" ftp://[g::]/%7Ea?#f"], [null, " ftp://[g::]/%7Ea?' +
    '#f"]]',
    '["splituser", [" ftp://[g::]/%7Ea?#f"], [null, " ftp://[g::]/%7Ea?' +
    '#f"]]',
    '["splitpasswd", [" ftp://[g::]/%7Ea?#f"], [" ftp", "//[g::]/%7Ea?#' +
    'f"]]',
    '["splitport", [" ftp://[g::]/%7Ea?#f"], [" ftp://[g::]/%7Ea?#f", n' +
    'ull]]',
    '["splitquery", [" ftp://[g::]/%7Ea?#f"], [" ftp://[g::]/%7Ea", "#f' +
    '"]]',
    '["splittag", [" ftp://[g::]/%7Ea?#f"], [" ftp://[g::]/%7Ea?", "f"]' +
    ']',
    '["splitattr", [" ftp://[g::]/%7Ea?#f"], [" ftp://[g::]/%7Ea?#f", [' +
    ']]]',
    '["splitvalue", [" ftp://[g::]/%7Ea?#f"], [" ftp://[g::]/%7Ea?#f", ' +
    'null]]',
    '["splitnport", [" ftp://[g::]/%7Ea?#f", 80], [" ftp://[g:", null]]',
    '["splittype", ["ftp:/..#\n"], ["ftp", "/..#\n"]]',
    '["splithost", ["ftp:/..#\n"], [null, "ftp:/..#\n"]]',
    '["splituser", ["ftp:/..#\n"], [null, "ftp:/..#\n"]]',
    '["splitpasswd", ["ftp:/..#\n"], ["ftp", "/..#\n"]]',
    '["splitport", ["ftp:/..#\n"], ["ftp:/..#\n", null]]',
    '["splitquery", ["ftp:/..#\n"], ["ftp:/..#\n", null]]',
    '["splittag", ["ftp:/..#\n"], ["ftp:/..", "\n"]]',
    '["splitattr", ["ftp:/..#\n"], ["ftp:/..#\n", []]]',
    '["splitvalue", ["ftp:/..#\n"], ["ftp:/..#\n", null]]',
    '["splitnport", ["ftp:/..#\n", -1], ["ftp", null]]',
    '["splittype", ["https:/??#;\u0000"], ["https", "/??#;\u0000"]]',
    '["splithost", ["https:/??#;\u0000"], [null, "https:/??#;\u0000"]]',
    '["splituser", ["https:/??#;\u0000"], [null, "https:/??#;\u0000"]]',
    '["splitpasswd", ["https:/??#;\u0000"], ["https", "/??#;\u0000"]]',
    '["splitport", ["https:/??#;\u0000"], ["https:/??#;\u0000", null]]',
    '["splitquery", ["https:/??#;\u0000"], ["https:/?", "#;\u0000"]]',
    '["splittag", ["https:/??#;\u0000"], ["https:/??", ";\u0000"]]',
    '["splitattr", ["https:/??#;\u0000"], ["https:/??#", ["\u0000"]]]',
    '["splitvalue", ["https:/??#;\u0000"], ["https:/??#;\u0000", null]]',
    '["splitnport", ["https:/??#;\u0000", -1], ["https", null]]',
    '["splittype", ["https://a[::1]./g?a##f#g"], ["https", "//a[::1]./g' +
    '?a##f#g"]]',
    '["splithost", ["https://a[::1]./g?a##f#g"], [null, "https://a[::1]' +
    './g?a##f#g"]]',
    '["splituser", ["https://a[::1]./g?a##f#g"], [null, "https://a[::1]' +
    './g?a##f#g"]]',
    '["splitpasswd", ["https://a[::1]./g?a##f#g"], ["https", "//a[::1].' +
    '/g?a##f#g"]]',
    '["splitport", ["https://a[::1]./g?a##f#g"], ["https://a[::1]./g?a#' +
    '#f#g", null]]',
    '["splitquery", ["https://a[::1]./g?a##f#g"], ["https://a[::1]./g",' +
    ' "a##f#g"]]',
    '["splittag", ["https://a[::1]./g?a##f#g"], ["https://a[::1]./g?a##' +
    'f", "g"]]',
    '["splitattr", ["https://a[::1]./g?a##f#g"], ["https://a[::1]./g?a#' +
    '#f#g", []]]',
    '["splitvalue", ["https://a[::1]./g?a##f#g"], ["https://a[::1]./g?a' +
    '##f#g", null]]',
    '["splitnport", ["https://a[::1]./g?a##f#g", 80], ["https://a[:", n' +
    'ull]]',
    '["splittype", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'f' +
    'ile", "..?\ta=1'#194#160'"]]',
    '["splithost", ["'#194#160'file:..?\ta=1'#194#160'"], [null, "'#194 +
    #160'file:..?\ta=1'#194#160'"]]',
    '["splituser", ["'#194#160'file:..?\ta=1'#194#160'"], [null, "'#194 +
    #160'file:..?\ta=1'#194#160'"]]',
    '["splitpasswd", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160 +
    'file", "..?\ta=1'#194#160'"]]',
    '["splitport", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'f' +
    'ile:..?\ta=1'#194#160'", null]]',
    '["splitquery", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'f' +
    'ile:..", "\ta=1'#194#160'"]]',
    '["splittag", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'fi' +
    'le:..?\ta=1'#194#160'", null]]',
    '["splitattr", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'f' +
    'ile:..?\ta=1'#194#160'", []]]',
    '["splitvalue", ["'#194#160'file:..?\ta=1'#194#160'"], ["'#194#160'f' +
    'ile:..?\ta", "1'#194#160'"]]',
    '["splitnport", ["'#194#160'file:..?\ta=1'#194#160'", -1], ["'#194#160 +
    'file", null]]',
    '["splittype", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x", "//h:''g' +
    ';x=1/../y??#;'#194#160'"]]',
    '["splithost", ["x://h:''g;x=1/../y??#;'#194#160'"], [null, "x://h:' +
    '''g;x=1/../y??#;'#194#160'"]]',
    '["splituser", ["x://h:''g;x=1/../y??#;'#194#160'"], [null, "x://h:' +
    '''g;x=1/../y??#;'#194#160'"]]',
    '["splitpasswd", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x", "//h:''' +
    'g;x=1/../y??#;'#194#160'"]]',
    '["splitport", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x://h:''g;x=' +
    '1/../y??#;'#194#160'", null]]',
    '["splitquery", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x://h:''g;x' +
    '=1/../y?", "#;'#194#160'"]]',
    '["splittag", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x://h:''g;x=1' +
    '/../y??", ";'#194#160'"]]',
    '["splitattr", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x://h:''g", ' +
    '["x=1/../y??#", "'#194#160'"]]]',
    '["splitvalue", ["x://h:''g;x=1/../y??#;'#194#160'"], ["x://h:''g;x' +
    '", "1/../y??#;'#194#160'"]]',
    '["splitnport", ["x://h:''g;x=1/../y??#;'#194#160'", -1], ["x://h",' +
    ' null]]',
    '["splittype", ["tel://h:'#217#161'///?#;\n"], ["tel", "//h:'#217#161 +
    '///?#;\n"]]',
    '["splithost", ["tel://h:'#217#161'///?#;\n"], [null, "tel://h:'#217 +
    #161'///?#;\n"]]',
    '["splituser", ["tel://h:'#217#161'///?#;\n"], [null, "tel://h:'#217 +
    #161'///?#;\n"]]',
    '["splitpasswd", ["tel://h:'#217#161'///?#;\n"], ["tel", "//h:'#217 +
    #161'///?#;\n"]]',
    '["splitport", ["tel://h:'#217#161'///?#;\n"], ["tel://h:'#217#161'/' +
    '//?#;\n", null]]',
    '["splitquery", ["tel://h:'#217#161'///?#;\n"], ["tel://h:'#217#161 +
    '///", "#;\n"]]',
    '["splittag", ["tel://h:'#217#161'///?#;\n"], ["tel://h:'#217#161'/' +
    '//?", ";\n"]]',
    '["splitattr", ["tel://h:'#217#161'///?#;\n"], ["tel://h:'#217#161'/' +
    '//?#", ["\n"]]]',
    '["splitvalue", ["tel://h:'#217#161'///?#;\n"], ["tel://h:'#217#161 +
    '///?#;\n", null]]',
    '["splitnport", ["tel://h:'#217#161'///?#;\n", -1], ["tel://h", nul' +
    'l]]',
    '["splittype", ["file:/a/b?/#;"], ["file", "/a/b?/#;"]]',
    '["splithost", ["file:/a/b?/#;"], [null, "file:/a/b?/#;"]]',
    '["splituser", ["file:/a/b?/#;"], [null, "file:/a/b?/#;"]]',
    '["splitpasswd", ["file:/a/b?/#;"], ["file", "/a/b?/#;"]]',
    '["splitport", ["file:/a/b?/#;"], ["file:/a/b?/#;", null]]',
    '["splitquery", ["file:/a/b?/#;"], ["file:/a/b", "/#;"]]',
    '["splittag", ["file:/a/b?/#;"], ["file:/a/b?/", ";"]]',
    '["splitattr", ["file:/a/b?/#;"], ["file:/a/b?/#", [""]]]',
    '["splitvalue", ["file:/a/b?/#;"], ["file:/a/b?/#;", null]]',
    '["splitnport", ["file:/a/b?/#;", 80], ["file", null]]',
    '["splittype", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u00' +
    '1fsvn+ssh", "//[]a/b?x='#195#169'#f#g\t"]]',
    '["splithost", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], [null,' +
    ' "\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"]]',
    '["splituser", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], [null,' +
    ' "\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"]]',
    '["splitpasswd", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u' +
    '001fsvn+ssh", "//[]a/b?x='#195#169'#f#g\t"]]',
    '["splitport", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u00' +
    '1fsvn+ssh://[]a/b?x='#195#169'#f#g\t", null]]',
    '["splitquery", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u0' +
    '01fsvn+ssh://[]a/b", "x='#195#169'#f#g\t"]]',
    '["splittag", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u001' +
    'fsvn+ssh://[]a/b?x='#195#169'#f", "g\t"]]',
    '["splitattr", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u00' +
    '1fsvn+ssh://[]a/b?x='#195#169'#f#g\t", []]]',
    '["splitvalue", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t"], ["\u0' +
    '01fsvn+ssh://[]a/b?x", "'#195#169'#f#g\t"]]',
    '["splitnport", ["\u001fsvn+ssh://[]a/b?x='#195#169'#f#g\t", -1], [' +
    '"\u001fsvn+ssh", null]]',
    '["splittype", ["\n//h: 80/a/b??#a?b"], [null, "\n//h: 80/a/b??#a?b' +
    '"]]',
    '["splithost", ["\n//h: 80/a/b??#a?b"], [null, "\n//h: 80/a/b??#a?b' +
    '"]]',
    '["splituser", ["\n//h: 80/a/b??#a?b"], [null, "\n//h: 80/a/b??#a?b' +
    '"]]',
    '["splitpasswd", ["\n//h: 80/a/b??#a?b"], ["\n//h", " 80/a/b??#a?b"' +
    ']]',
    '["splitport", ["\n//h: 80/a/b??#a?b"], ["\n//h: 80/a/b??#a?b", nul' +
    'l]]',
    '["splitquery", ["\n//h: 80/a/b??#a?b"], ["\n//h: 80/a/b??#a", "b"]' +
    ']',
    '["splittag", ["\n//h: 80/a/b??#a?b"], ["\n//h: 80/a/b??", "a?b"]]',
    '["splitattr", ["\n//h: 80/a/b??#a?b"], ["\n//h: 80/a/b??#a?b", []]' +
    ']',
    '["splitvalue", ["\n//h: 80/a/b??#a?b"], ["\n//h: 80/a/b??#a?b", nu' +
    'll]]',
    '["splitnport", ["\n//h: 80/a/b??#a?b", 80], ["\n//h", null]]',
    '["splittype", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t", "/%7Ea?a=1&b=2;' +
    'c#f#g"]]',
    '["splithost", ["h_t:/%7Ea?a=1&b=2;c#f#g"], [null, "h_t:/%7Ea?a=1&b' +
    '=2;c#f#g"]]',
    '["splituser", ["h_t:/%7Ea?a=1&b=2;c#f#g"], [null, "h_t:/%7Ea?a=1&b' +
    '=2;c#f#g"]]',
    '["splitpasswd", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t", "/%7Ea?a=1&b=' +
    '2;c#f#g"]]',
    '["splitport", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t:/%7Ea?a=1&b=2;c#f' +
    '#g", null]]',
    '["splitquery", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t:/%7Ea", "a=1&b=2' +
    ';c#f#g"]]',
    '["splittag", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t:/%7Ea?a=1&b=2;c#f"' +
    ', "g"]]',
    '["splitattr", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t:/%7Ea?a=1&b=2", [' +
    '"c#f#g"]]]',
    '["splitvalue", ["h_t:/%7Ea?a=1&b=2;c#f#g"], ["h_t:/%7Ea?a", "1&b=2' +
    ';c#f#g"]]',
    '["splitnport", ["h_t:/%7Ea?a=1&b=2;c#f#g", -1], ["h_t", null]]',
    '["splittype", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp", "//%41' +
    '.com/?a=1&b=2;c#f\u001f"]]',
    '["splithost", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], [null, "ftp://' +
    '%41.com/?a=1&b=2;c#f\u001f"]]',
    '["splituser", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], [null, "ftp://' +
    '%41.com/?a=1&b=2;c#f\u001f"]]',
    '["splitpasswd", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp", "//%' +
    '41.com/?a=1&b=2;c#f\u001f"]]',
    '["splitport", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp://%41.co' +
    'm/?a=1&b=2;c#f\u001f", null]]',
    '["splitquery", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp://%41.c' +
    'om/", "a=1&b=2;c#f\u001f"]]',
    '["splittag", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp://%41.com' +
    '/?a=1&b=2;c", "f\u001f"]]',
    '["splitattr", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp://%41.co' +
    'm/?a=1&b=2", ["c#f\u001f"]]]',
    '["splitvalue", ["ftp://%41.com/?a=1&b=2;c#f\u001f"], ["ftp://%41.c' +
    'om/?a", "1&b=2;c#f\u001f"]]',
    '["splitnport", ["ftp://%41.com/?a=1&b=2;c#f\u001f", 80], ["ftp", n' +
    'ull]]',
    '["splittype", ["https://a@b@c:1g:h??#a?b"], ["https", "//a@b@c:1g:' +
    'h??#a?b"]]',
    '["splithost", ["https://a@b@c:1g:h??#a?b"], [null, "https://a@b@c:' +
    '1g:h??#a?b"]]',
    '["splituser", ["https://a@b@c:1g:h??#a?b"], ["https://a@b", "c:1g:' +
    'h??#a?b"]]',
    '["splitpasswd", ["https://a@b@c:1g:h??#a?b"], ["https", "//a@b@c:1' +
    'g:h??#a?b"]]',
    '["splitport", ["https://a@b@c:1g:h??#a?b"], ["https://a@b@c:1g:h??' +
    '#a?b", null]]',
    '["splitquery", ["https://a@b@c:1g:h??#a?b"], ["https://a@b@c:1g:h?' +
    '?#a", "b"]]',
    '["splittag", ["https://a@b@c:1g:h??#a?b"], ["https://a@b@c:1g:h??"' +
    ', "a?b"]]',
    '["splitattr", ["https://a@b@c:1g:h??#a?b"], ["https://a@b@c:1g:h??' +
    '#a?b", []]]',
    '["splitvalue", ["https://a@b@c:1g:h??#a?b"], ["https://a@b@c:1g:h?' +
    '?#a?b", null]]',
    '["splitnport", ["https://a@b@c:1g:h??#a?b", 80], ["https://a@b@c:1' +
    'g", null]]',
    '["splittype", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh", "/a/./b/\' +
    'u001f"]]',
    '["splithost", ["\nsvn+ssh:/a/./b/\u001f"], [null, "\nsvn+ssh:/a/./' +
    'b/\u001f"]]',
    '["splituser", ["\nsvn+ssh:/a/./b/\u001f"], [null, "\nsvn+ssh:/a/./' +
    'b/\u001f"]]',
    '["splitpasswd", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh", "/a/./b' +
    '/\u001f"]]',
    '["splitport", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh:/a/./b/\u00' +
    '1f", null]]',
    '["splitquery", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh:/a/./b/\u0' +
    '01f", null]]',
    '["splittag", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh:/a/./b/\u001' +
    'f", null]]',
    '["splitattr", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh:/a/./b/\u00' +
    '1f", []]]',
    '["splitvalue", ["\nsvn+ssh:/a/./b/\u001f"], ["\nsvn+ssh:/a/./b/\u0' +
    '01f", null]]',
    '["splitnport", ["\nsvn+ssh:/a/./b/\u001f", 80], ["\nsvn+ssh", null' +
    ']]',
    '["splittype", ["\u001fx:../..'#194#160'"], ["\u001fx", "../..'#194 +
    #160'"]]',
    '["splithost", ["\u001fx:../..'#194#160'"], [null, "\u001fx:../..'#194 +
    #160'"]]',
    '["splituser", ["\u001fx:../..'#194#160'"], [null, "\u001fx:../..'#194 +
    #160'"]]',
    '["splitpasswd", ["\u001fx:../..'#194#160'"], ["\u001fx", "../..'#194 +
    #160'"]]',
    '["splitport", ["\u001fx:../..'#194#160'"], ["\u001fx:../..'#194#160 +
    '", null]]',
    '["splitquery", ["\u001fx:../..'#194#160'"], ["\u001fx:../..'#194#160 +
    '", null]]',
    '["splittag", ["\u001fx:../..'#194#160'"], ["\u001fx:../..'#194#160 +
    '", null]]',
    '["splitattr", ["\u001fx:../..'#194#160'"], ["\u001fx:../..'#194#160 +
    '", []]]',
    '["splitvalue", ["\u001fx:../..'#194#160'"], ["\u001fx:../..'#194#160 +
    '", null]]',
    '["splitnport", ["\u001fx:../..'#194#160'", 80], ["\u001fx", null]]',
    '["splittype", ["itms-services:/..?x='#195#169'\u0000"], ["itms-ser' +
    'vices", "/..?x='#195#169'\u0000"]]',
    '["splithost", ["itms-services:/..?x='#195#169'\u0000"], [null, "it' +
    'ms-services:/..?x='#195#169'\u0000"]]',
    '["splituser", ["itms-services:/..?x='#195#169'\u0000"], [null, "it' +
    'ms-services:/..?x='#195#169'\u0000"]]',
    '["splitpasswd", ["itms-services:/..?x='#195#169'\u0000"], ["itms-s' +
    'ervices", "/..?x='#195#169'\u0000"]]',
    '["splitport", ["itms-services:/..?x='#195#169'\u0000"], ["itms-ser' +
    'vices:/..?x='#195#169'\u0000", null]]',
    '["splitquery", ["itms-services:/..?x='#195#169'\u0000"], ["itms-se' +
    'rvices:/..", "x='#195#169'\u0000"]]',
    '["splittag", ["itms-services:/..?x='#195#169'\u0000"], ["itms-serv' +
    'ices:/..?x='#195#169'\u0000", null]]',
    '["splitattr", ["itms-services:/..?x='#195#169'\u0000"], ["itms-ser' +
    'vices:/..?x='#195#169'\u0000", []]]',
    '["splitvalue", ["itms-services:/..?x='#195#169'\u0000"], ["itms-se' +
    'rvices:/..?x", "'#195#169'\u0000"]]',
    '["splitnport", ["itms-services:/..?x='#195#169'\u0000", 80], ["itm' +
    's-services", null]]',
    '["splittype", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], [' +
    '"\tx", "//b'#195#188'cher.de/'#195#169'?a=1&b=2;c"]]',
    '["splithost", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], [' +
    'null, "\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"]]',
    '["splituser", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], [' +
    'null, "\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"]]',
    '["splitpasswd", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"],' +
    ' ["\tx", "//b'#195#188'cher.de/'#195#169'?a=1&b=2;c"]]',
    '["splitport", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], [' +
    '"\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c", null]]',
    '["splitquery", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], ' +
    '["\tx://b'#195#188'cher.de/'#195#169'", "a=1&b=2;c"]]',
    '["splittag", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], ["' +
    '\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c", null]]',
    '["splitattr", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], [' +
    '"\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2", ["c"]]]',
    '["splitvalue", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c"], ' +
    '["\tx://b'#195#188'cher.de/'#195#169'?a", "1&b=2;c"]]',
    '["splitnport", ["\tx://b'#195#188'cher.de/'#195#169'?a=1&b=2;c", 8' +
    '0], ["\tx", null]]',
    '["splittype", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["fil' +
    'e", "//'#226#132#128'x/a;p;q?a=1&b=2;c#f "]]',
    '["splithost", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], [null' +
    ', "file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "]]',
    '["splituser", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], [null' +
    ', "file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "]]',
    '["splitpasswd", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["f' +
    'ile", "//'#226#132#128'x/a;p;q?a=1&b=2;c#f "]]',
    '["splitport", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["fil' +
    'e://'#226#132#128'x/a;p;q?a=1&b=2;c#f ", null]]',
    '["splitquery", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["fi' +
    'le://'#226#132#128'x/a;p;q", "a=1&b=2;c#f "]]',
    '["splittag", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["file' +
    '://'#226#132#128'x/a;p;q?a=1&b=2;c", "f "]]',
    '["splitattr", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["fil' +
    'e://'#226#132#128'x/a", ["p", "q?a=1&b=2", "c#f "]]]',
    '["splitvalue", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f "], ["fi' +
    'le://'#226#132#128'x/a;p;q?a", "1&b=2;c#f "]]',
    '["splitnport", ["file://'#226#132#128'x/a;p;q?a=1&b=2;c#f ", 80], ' +
    '["file", null]]',
    '["splittype", ["//[vz.a]/a/../b#f "], [null, "//[vz.a]/a/../b#f "]' +
    ']',
    '["splithost", ["//[vz.a]/a/../b#f "], ["[vz.a]", "/a/../b#f "]]',
    '["splituser", ["//[vz.a]/a/../b#f "], [null, "//[vz.a]/a/../b#f "]' +
    ']',
    '["splitpasswd", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b#f ", nul' +
    'l]]',
    '["splitport", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b#f ", null]' +
    ']',
    '["splitquery", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b#f ", null' +
    ']]',
    '["splittag", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b", "f "]]',
    '["splitattr", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b#f ", []]]',
    '["splitvalue", ["//[vz.a]/a/../b#f "], ["//[vz.a]/a/../b#f ", null' +
    ']]',
    '["splitnport", ["//[vz.a]/a/../b#f ", -1], ["//[vz.a]/a/../b#f ", ' +
    '-1]]',
    '["splittype", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d", "/a;p/b?#' +
    'f#g\u0000"]]',
    '["splithost", ["a.b-c+d:/a;p/b?#f#g\u0000"], [null, "a.b-c+d:/a;p/' +
    'b?#f#g\u0000"]]',
    '["splituser", ["a.b-c+d:/a;p/b?#f#g\u0000"], [null, "a.b-c+d:/a;p/' +
    'b?#f#g\u0000"]]',
    '["splitpasswd", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d", "/a;p/b' +
    '?#f#g\u0000"]]',
    '["splitport", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d:/a;p/b?#f#g' +
    '\u0000", null]]',
    '["splitquery", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d:/a;p/b", "' +
    '#f#g\u0000"]]',
    '["splittag", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d:/a;p/b?#f", ' +
    '"g\u0000"]]',
    '["splitattr", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d:/a", ["p/b?' +
    '#f#g\u0000"]]]',
    '["splitvalue", ["a.b-c+d:/a;p/b?#f#g\u0000"], ["a.b-c+d:/a;p/b?#f#' +
    'g\u0000", null]]',
    '["splitnport", ["a.b-c+d:/a;p/b?#f#g\u0000", -1], ["a.b-c+d", null' +
    ']]',
    '["splittype", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001fa' +
    '.b-c+d", "/a/./b/??#a?b'#194#160'"]]',
    '["splithost", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], [null, "\' +
    'u001fa.b-c+d:/a/./b/??#a?b'#194#160'"]]',
    '["splituser", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], [null, "\' +
    'u001fa.b-c+d:/a/./b/??#a?b'#194#160'"]]',
    '["splitpasswd", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001' +
    'fa.b-c+d", "/a/./b/??#a?b'#194#160'"]]',
    '["splitport", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001fa' +
    '.b-c+d:/a/./b/??#a?b'#194#160'", null]]',
    '["splitquery", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001f' +
    'a.b-c+d:/a/./b/??#a", "b'#194#160'"]]',
    '["splittag", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001fa.' +
    'b-c+d:/a/./b/??", "a?b'#194#160'"]]',
    '["splitattr", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001fa' +
    '.b-c+d:/a/./b/??#a?b'#194#160'", []]]',
    '["splitvalue", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'"], ["\u001f' +
    'a.b-c+d:/a/./b/??#a?b'#194#160'", null]]',
    '["splitnport", ["\u001fa.b-c+d:/a/./b/??#a?b'#194#160'", 80], ["\u' +
    '001fa.b-c+d", null]]',
    '["splittype", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps", "/'#195 +
    #169'?a##;\u0000"]]',
    '["splithost", ["\nhttps:/'#195#169'?a##;\u0000"], [null, "\nhttps:' +
    '/'#195#169'?a##;\u0000"]]',
    '["splituser", ["\nhttps:/'#195#169'?a##;\u0000"], [null, "\nhttps:' +
    '/'#195#169'?a##;\u0000"]]',
    '["splitpasswd", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps", "/' +
    #195#169'?a##;\u0000"]]',
    '["splitport", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps:/'#195 +
    #169'?a##;\u0000", null]]',
    '["splitquery", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps:/'#195 +
    #169'", "a##;\u0000"]]',
    '["splittag", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps:/'#195#169 +
    '?a#", ";\u0000"]]',
    '["splitattr", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps:/'#195 +
    #169'?a##", ["\u0000"]]]',
    '["splitvalue", ["\nhttps:/'#195#169'?a##;\u0000"], ["\nhttps:/'#195 +
    #169'?a##;\u0000", null]]',
    '["splitnport", ["\nhttps:/'#195#169'?a##;\u0000", -1], ["\nhttps",' +
    ' null]]',
    '["splittype", ["\thttp://%41.com/%7Ea#f "], ["\thttp", "//%41.com/' +
    '%7Ea#f "]]',
    '["splithost", ["\thttp://%41.com/%7Ea#f "], [null, "\thttp://%41.c' +
    'om/%7Ea#f "]]',
    '["splituser", ["\thttp://%41.com/%7Ea#f "], [null, "\thttp://%41.c' +
    'om/%7Ea#f "]]',
    '["splitpasswd", ["\thttp://%41.com/%7Ea#f "], ["\thttp", "//%41.co' +
    'm/%7Ea#f "]]',
    '["splitport", ["\thttp://%41.com/%7Ea#f "], ["\thttp://%41.com/%7E' +
    'a#f ", null]]',
    '["splitquery", ["\thttp://%41.com/%7Ea#f "], ["\thttp://%41.com/%7' +
    'Ea#f ", null]]',
    '["splittag", ["\thttp://%41.com/%7Ea#f "], ["\thttp://%41.com/%7Ea' +
    '", "f "]]',
    '["splitattr", ["\thttp://%41.com/%7Ea#f "], ["\thttp://%41.com/%7E' +
    'a#f ", []]]',
    '["splitvalue", ["\thttp://%41.com/%7Ea#f "], ["\thttp://%41.com/%7' +
    'Ea#f ", null]]',
    '["splitnport", ["\thttp://%41.com/%7Ea#f ", 80], ["\thttp", null]]',
    '["splittype", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], ["' +
    '\u0000a.b-c+d", "//b'#195#188'cher.de/..??#f]\n"]]',
    '["splithost", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], [n' +
    'ull, "\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"]]',
    '["splituser", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], [n' +
    'ull, "\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"]]',
    '["splitpasswd", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], ' +
    '["\u0000a.b-c+d", "//b'#195#188'cher.de/..??#f]\n"]]',
    '["splitport", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], ["' +
    '\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n", null]]',
    '["splitquery", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], [' +
    '"\u0000a.b-c+d://b'#195#188'cher.de/..?", "#f]\n"]]',
    '["splittag", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], ["\' +
    'u0000a.b-c+d://b'#195#188'cher.de/..??", "f]\n"]]',
    '["splitattr", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], ["' +
    '\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n", []]]',
    '["splitvalue", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n"], [' +
    '"\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n", null]]',
    '["splitnport", ["\u0000a.b-c+d://b'#195#188'cher.de/..??#f]\n", 80' +
    '], ["\u0000a.b-c+d", null]]',
    '["splittype", ["\nHTTP:.??#a?b\t"], ["\nhttp", ".??#a?b\t"]]',
    '["splithost", ["\nHTTP:.??#a?b\t"], [null, "\nHTTP:.??#a?b\t"]]',
    '["splituser", ["\nHTTP:.??#a?b\t"], [null, "\nHTTP:.??#a?b\t"]]',
    '["splitpasswd", ["\nHTTP:.??#a?b\t"], ["\nHTTP", ".??#a?b\t"]]',
    '["splitport", ["\nHTTP:.??#a?b\t"], ["\nHTTP:.??#a?b\t", null]]',
    '["splitquery", ["\nHTTP:.??#a?b\t"], ["\nHTTP:.??#a", "b\t"]]',
    '["splittag", ["\nHTTP:.??#a?b\t"], ["\nHTTP:.??", "a?b\t"]]',
    '["splitattr", ["\nHTTP:.??#a?b\t"], ["\nHTTP:.??#a?b\t", []]]',
    '["splitvalue", ["\nHTTP:.??#a?b\t"], ["\nHTTP:.??#a?b\t", null]]',
    '["splitnport", ["\nHTTP:.??#a?b\t", 80], ["\nHTTP", null]]',
    '["splittype", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh"' +
    ', "//h:'#217#161'/a/./b/?/../\t"]]',
    '["splithost", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], [null, "sv' +
    'n+ssh://h:'#217#161'/a/./b/?/../\t"]]',
    '["splituser", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], [null, "sv' +
    'n+ssh://h:'#217#161'/a/./b/?/../\t"]]',
    '["splitpasswd", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ss' +
    'h", "//h:'#217#161'/a/./b/?/../\t"]]',
    '["splitport", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh:' +
    '//h:'#217#161'/a/./b/?/../\t", null]]',
    '["splitquery", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh' +
    '://h:'#217#161'/a/./b/", "/../\t"]]',
    '["splittag", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh:/' +
    '/h:'#217#161'/a/./b/?/../\t", null]]',
    '["splitattr", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh:' +
    '//h:'#217#161'/a/./b/?/../\t", []]]',
    '["splitvalue", ["svn+ssh://h:'#217#161'/a/./b/?/../\t"], ["svn+ssh' +
    '://h:'#217#161'/a/./b/?/../\t", null]]',
    '["splitnport", ["svn+ssh://h:'#217#161'/a/./b/?/../\t", 80], ["svn' +
    '+ssh://h", null]]',
    '["splittype", ["x::?a=1#f\n"], ["x", ":?a=1#f\n"]]',
    '["splithost", ["x::?a=1#f\n"], [null, "x::?a=1#f\n"]]',
    '["splituser", ["x::?a=1#f\n"], [null, "x::?a=1#f\n"]]',
    '["splitpasswd", ["x::?a=1#f\n"], ["x", ":?a=1#f\n"]]',
    '["splitport", ["x::?a=1#f\n"], ["x::?a=1#f\n", null]]',
    '["splitquery", ["x::?a=1#f\n"], ["x::", "a=1#f\n"]]',
    '["splittag", ["x::?a=1#f\n"], ["x::?a=1", "f\n"]]',
    '["splitattr", ["x::?a=1#f\n"], ["x::?a=1#f\n", []]]',
    '["splitvalue", ["x::?a=1#f\n"], ["x::?a", "1#f\n"]]',
    '["splitnport", ["x::?a=1#f\n", -1], ["x:", null]]',
    '["splittype", ["\titms-services:./g?a=1#a?b"], ["\titms-services",' +
    ' "./g?a=1#a?b"]]',
    '["splithost", ["\titms-services:./g?a=1#a?b"], [null, "\titms-serv' +
    'ices:./g?a=1#a?b"]]',
    '["splituser", ["\titms-services:./g?a=1#a?b"], [null, "\titms-serv' +
    'ices:./g?a=1#a?b"]]',
    '["splitpasswd", ["\titms-services:./g?a=1#a?b"], ["\titms-services' +
    '", "./g?a=1#a?b"]]',
    '["splitport", ["\titms-services:./g?a=1#a?b"], ["\titms-services:.' +
    '/g?a=1#a?b", null]]',
    '["splitquery", ["\titms-services:./g?a=1#a?b"], ["\titms-services:' +
    './g?a=1#a", "b"]]',
    '["splittag", ["\titms-services:./g?a=1#a?b"], ["\titms-services:./' +
    'g?a=1", "a?b"]]',
    '["splitattr", ["\titms-services:./g?a=1#a?b"], ["\titms-services:.' +
    '/g?a=1#a?b", []]]',
    '["splitvalue", ["\titms-services:./g?a=1#a?b"], ["\titms-services:' +
    './g?a", "1#a?b"]]',
    '["splitnport", ["\titms-services:./g?a=1#a?b", -1], ["\titms-servi' +
    'ces", null]]',
    '["splittype", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https", "a/b?a=' +
    '1&b=2;c#f\u0000#g"]]',
    '["splithost", ["https:a/b?a=1&b=2;c#f\u0000#g"], [null, "https:a/b' +
    '?a=1&b=2;c#f\u0000#g"]]',
    '["splituser", ["https:a/b?a=1&b=2;c#f\u0000#g"], [null, "https:a/b' +
    '?a=1&b=2;c#f\u0000#g"]]',
    '["splitpasswd", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https", "a/b?' +
    'a=1&b=2;c#f\u0000#g"]]',
    '["splitport", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https:a/b?a=1&b' +
    '=2;c#f\u0000#g", null]]',
    '["splitquery", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https:a/b", "a' +
    '=1&b=2;c#f\u0000#g"]]',
    '["splittag", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https:a/b?a=1&b=' +
    '2;c#f\u0000", "g"]]',
    '["splitattr", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https:a/b?a=1&b' +
    '=2", ["c#f\u0000#g"]]]',
    '["splitvalue", ["https:a/b?a=1&b=2;c#f\u0000#g"], ["https:a/b?a", ' +
    '"1&b=2;c#f\u0000#g"]]',
    '["splitnport", ["https:a/b?a=1&b=2;c#f\u0000#g", -1], ["https", nu' +
    'll]]',
    '["splittype", [" sip://[v1.Fe]/a;p#f"], [" sip", "//[v1.Fe]/a;p#f"' +
    ']]',
    '["splithost", [" sip://[v1.Fe]/a;p#f"], [null, " sip://[v1.Fe]/a;p' +
    '#f"]]',
    '["splituser", [" sip://[v1.Fe]/a;p#f"], [null, " sip://[v1.Fe]/a;p' +
    '#f"]]',
    '["splitpasswd", [" sip://[v1.Fe]/a;p#f"], [" sip", "//[v1.Fe]/a;p#' +
    'f"]]',
    '["splitport", [" sip://[v1.Fe]/a;p#f"], [" sip://[v1.Fe]/a;p#f", n' +
    'ull]]',
    '["splitquery", [" sip://[v1.Fe]/a;p#f"], [" sip://[v1.Fe]/a;p#f", ' +
    'null]]',
    '["splittag", [" sip://[v1.Fe]/a;p#f"], [" sip://[v1.Fe]/a;p", "f"]' +
    ']',
    '["splitattr", [" sip://[v1.Fe]/a;p#f"], [" sip://[v1.Fe]/a", ["p#f' +
    '"]]]',
    '["splitvalue", [" sip://[v1.Fe]/a;p#f"], [" sip://[v1.Fe]/a;p#f", ' +
    'null]]',
    '["splitnport", [" sip://[v1.Fe]/a;p#f", 80], [" sip", null]]',
    '["splittype", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip", ";x?a##' +
    ';"]]',
    '["splithost", ["'#194#160'sip:;x?a##;"], [null, "'#194#160'sip:;x?' +
    'a##;"]]',
    '["splituser", ["'#194#160'sip:;x?a##;"], [null, "'#194#160'sip:;x?' +
    'a##;"]]',
    '["splitpasswd", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip", ";x?a' +
    '##;"]]',
    '["splitport", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip:;x?a##;",' +
    ' null]]',
    '["splitquery", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip:;x", "a#' +
    '#;"]]',
    '["splittag", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip:;x?a#", ";' +
    '"]]',
    '["splitattr", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip:", ["x?a#' +
    '#", ""]]]',
    '["splitvalue", ["'#194#160'sip:;x?a##;"], ["'#194#160'sip:;x?a##;"' +
    ', null]]',
    '["splitnport", ["'#194#160'sip:;x?a##;", 80], ["'#194#160'sip", nu' +
    'll]]',
    '["splittype", ["\ntel:/a;p?/../#f\u0000"], ["\ntel", "/a;p?/../#f\' +
    'u0000"]]',
    '["splithost", ["\ntel:/a;p?/../#f\u0000"], [null, "\ntel:/a;p?/../' +
    '#f\u0000"]]',
    '["splituser", ["\ntel:/a;p?/../#f\u0000"], [null, "\ntel:/a;p?/../' +
    '#f\u0000"]]',
    '["splitpasswd", ["\ntel:/a;p?/../#f\u0000"], ["\ntel", "/a;p?/../#' +
    'f\u0000"]]',
    '["splitport", ["\ntel:/a;p?/../#f\u0000"], ["\ntel:/a;p?/../#f\u00' +
    '00", null]]',
    '["splitquery", ["\ntel:/a;p?/../#f\u0000"], ["\ntel:/a;p", "/../#f' +
    '\u0000"]]',
    '["splittag", ["\ntel:/a;p?/../#f\u0000"], ["\ntel:/a;p?/../", "f\u' +
    '0000"]]',
    '["splitattr", ["\ntel:/a;p?/../#f\u0000"], ["\ntel:/a", ["p?/../#f' +
    '\u0000"]]]',
    '["splitvalue", ["\ntel:/a;p?/../#f\u0000"], ["\ntel:/a;p?/../#f\u0' +
    '000", null]]',
    '["splitnport", ["\ntel:/a;p?/../#f\u0000", 80], ["\ntel", null]]',
    '["splittype", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d", "//[:' +
    ':1]xg:h?/../ "]]',
    '["splithost", ["\ta.b-c+d://[::1]xg:h?/../ "], [null, "\ta.b-c+d:/' +
    '/[::1]xg:h?/../ "]]',
    '["splituser", ["\ta.b-c+d://[::1]xg:h?/../ "], [null, "\ta.b-c+d:/' +
    '/[::1]xg:h?/../ "]]',
    '["splitpasswd", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d", "//' +
    '[::1]xg:h?/../ "]]',
    '["splitport", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d://[::1]' +
    'xg:h?/../ ", null]]',
    '["splitquery", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d://[::1' +
    ']xg:h", "/../ "]]',
    '["splittag", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d://[::1]x' +
    'g:h?/../ ", null]]',
    '["splitattr", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d://[::1]' +
    'xg:h?/../ ", []]]',
    '["splitvalue", ["\ta.b-c+d://[::1]xg:h?/../ "], ["\ta.b-c+d://[::1' +
    ']xg:h?/../ ", null]]',
    '["splitnport", ["\ta.b-c+d://[::1]xg:h?/../ ", 80], ["\ta.b-c+d://' +
    '[::1]xg", null]]',
    '["splittype", ["\u0000HTTP:./g#f"], ["\u0000http", "./g#f"]]',
    '["splithost", ["\u0000HTTP:./g#f"], [null, "\u0000HTTP:./g#f"]]',
    '["splituser", ["\u0000HTTP:./g#f"], [null, "\u0000HTTP:./g#f"]]',
    '["splitpasswd", ["\u0000HTTP:./g#f"], ["\u0000HTTP", "./g#f"]]',
    '["splitport", ["\u0000HTTP:./g#f"], ["\u0000HTTP:./g#f", null]]',
    '["splitquery", ["\u0000HTTP:./g#f"], ["\u0000HTTP:./g#f", null]]',
    '["splittag", ["\u0000HTTP:./g#f"], ["\u0000HTTP:./g", "f"]]',
    '["splitattr", ["\u0000HTTP:./g#f"], ["\u0000HTTP:./g#f", []]]',
    '["splitvalue", ["\u0000HTTP:./g#f"], ["\u0000HTTP:./g#f", null]]',
    '["splitnport", ["\u0000HTTP:./g#f", -1], ["\u0000HTTP", null]]',
    '["splittype", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http", "/a;' +
    'p/b?/../#f#g "]]',
    '["splithost", ["\u0000http:/a;p/b?/../#f#g "], [null, "\u0000http:' +
    '/a;p/b?/../#f#g "]]',
    '["splituser", ["\u0000http:/a;p/b?/../#f#g "], [null, "\u0000http:' +
    '/a;p/b?/../#f#g "]]',
    '["splitpasswd", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http", "/' +
    'a;p/b?/../#f#g "]]',
    '["splitport", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http:/a;p/b' +
    '?/../#f#g ", null]]',
    '["splitquery", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http:/a;p/' +
    'b", "/../#f#g "]]',
    '["splittag", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http:/a;p/b?' +
    '/../#f", "g "]]',
    '["splitattr", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http:/a", [' +
    '"p/b?/../#f#g "]]]',
    '["splitvalue", ["\u0000http:/a;p/b?/../#f#g "], ["\u0000http:/a;p/' +
    'b?/../#f#g ", null]]',
    '["splitnport", ["\u0000http:/a;p/b?/../#f#g ", -1], ["\u0000http",' +
    ' null]]',
    '["splittype", ["mailto://[::1]x../..?a=1#f"], ["mailto", "//[::1]x' +
    '../..?a=1#f"]]',
    '["splithost", ["mailto://[::1]x../..?a=1#f"], [null, "mailto://[::' +
    '1]x../..?a=1#f"]]',
    '["splituser", ["mailto://[::1]x../..?a=1#f"], [null, "mailto://[::' +
    '1]x../..?a=1#f"]]',
    '["splitpasswd", ["mailto://[::1]x../..?a=1#f"], ["mailto", "//[::1' +
    ']x../..?a=1#f"]]',
    '["splitport", ["mailto://[::1]x../..?a=1#f"], ["mailto://[::1]x../' +
    '..?a=1#f", null]]',
    '["splitquery", ["mailto://[::1]x../..?a=1#f"], ["mailto://[::1]x..' +
    '/..", "a=1#f"]]',
    '["splittag", ["mailto://[::1]x../..?a=1#f"], ["mailto://[::1]x../.' +
    '.?a=1", "f"]]',
    '["splitattr", ["mailto://[::1]x../..?a=1#f"], ["mailto://[::1]x../' +
    '..?a=1#f", []]]',
    '["splitvalue", ["mailto://[::1]x../..?a=1#f"], ["mailto://[::1]x..' +
    '/..?a", "1#f"]]',
    '["splitnport", ["mailto://[::1]x../..?a=1#f", -1], ["mailto://[:",' +
    ' null]]',
    '["splittype", ["\nmailto:/a//b?\u001f"], ["\nmailto", "/a//b?\u001' +
    'f"]]',
    '["splithost", ["\nmailto:/a//b?\u001f"], [null, "\nmailto:/a//b?\u' +
    '001f"]]',
    '["splituser", ["\nmailto:/a//b?\u001f"], [null, "\nmailto:/a//b?\u' +
    '001f"]]',
    '["splitpasswd", ["\nmailto:/a//b?\u001f"], ["\nmailto", "/a//b?\u0' +
    '01f"]]',
    '["splitport", ["\nmailto:/a//b?\u001f"], ["\nmailto:/a//b?\u001f",' +
    ' null]]',
    '["splitquery", ["\nmailto:/a//b?\u001f"], ["\nmailto:/a//b", "\u00' +
    '1f"]]',
    '["splittag", ["\nmailto:/a//b?\u001f"], ["\nmailto:/a//b?\u001f", ' +
    'null]]',
    '["splitattr", ["\nmailto:/a//b?\u001f"], ["\nmailto:/a//b?\u001f",' +
    ' []]]',
    '["splitvalue", ["\nmailto:/a//b?\u001f"], ["\nmailto:/a//b?\u001f"' +
    ', null]]',
    '["splitnport", ["\nmailto:/a//b?\u001f", -1], ["\nmailto", null]]',
    '["splittype", [" 1a:../..?/../#"], [" 1a", "../..?/../#"]]',
    '["splithost", [" 1a:../..?/../#"], [null, " 1a:../..?/../#"]]',
    '["splituser", [" 1a:../..?/../#"], [null, " 1a:../..?/../#"]]',
    '["splitpasswd", [" 1a:../..?/../#"], [" 1a", "../..?/../#"]]',
    '["splitport", [" 1a:../..?/../#"], [" 1a:../..?/../#", null]]',
    '["splitquery", [" 1a:../..?/../#"], [" 1a:../..", "/../#"]]',
    '["splittag", [" 1a:../..?/../#"], [" 1a:../..?/../", ""]]',
    '["splitattr", [" 1a:../..?/../#"], [" 1a:../..?/../#", []]]',
    '["splitvalue", [" 1a:../..?/../#"], [" 1a:../..?/../#", null]]',
    '["splitnport", [" 1a:../..?/../#", -1], [" 1a", null]]',
    '["splittype", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], ["' +
    #194#160'http", "//%41.coma/b?a=1#;/'#194#160'"]]',
    '["splithost", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], [n' +
    'ull, "'#194#160'http://%41.coma/b?a=1#;/'#194#160'"]]',
    '["splituser", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], [n' +
    'ull, "'#194#160'http://%41.coma/b?a=1#;/'#194#160'"]]',
    '["splitpasswd", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], ' +
    '["'#194#160'http", "//%41.coma/b?a=1#;/'#194#160'"]]',
    '["splitport", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], ["' +
    #194#160'http://%41.coma/b?a=1#;/'#194#160'", null]]',
    '["splitquery", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], [' +
    '"'#194#160'http://%41.coma/b", "a=1#;/'#194#160'"]]',
    '["splittag", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], ["'#194 +
    #160'http://%41.coma/b?a=1", ";/'#194#160'"]]',
    '["splitattr", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], ["' +
    #194#160'http://%41.coma/b?a=1#", ["/'#194#160'"]]]',
    '["splitvalue", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'"], [' +
    '"'#194#160'http://%41.coma/b?a", "1#;/'#194#160'"]]',
    '["splitnport", ["'#194#160'http://%41.coma/b?a=1#;/'#194#160'", 80' +
    '], ["'#194#160'http", null]]',
    '["splittype", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titms' +
    '-services", "...?x='#195#169'#f#g\n"]]',
    '["splithost", ["\titms-services:...?x='#195#169'#f#g\n"], [null, "' +
    '\titms-services:...?x='#195#169'#f#g\n"]]',
    '["splituser", ["\titms-services:...?x='#195#169'#f#g\n"], [null, "' +
    '\titms-services:...?x='#195#169'#f#g\n"]]',
    '["splitpasswd", ["\titms-services:...?x='#195#169'#f#g\n"], ["\tit' +
    'ms-services", "...?x='#195#169'#f#g\n"]]',
    '["splitport", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titms' +
    '-services:...?x='#195#169'#f#g\n", null]]',
    '["splitquery", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titm' +
    's-services:...", "x='#195#169'#f#g\n"]]',
    '["splittag", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titms-' +
    'services:...?x='#195#169'#f", "g\n"]]',
    '["splitattr", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titms' +
    '-services:...?x='#195#169'#f#g\n", []]]',
    '["splitvalue", ["\titms-services:...?x='#195#169'#f#g\n"], ["\titm' +
    's-services:...?x", "'#195#169'#f#g\n"]]',
    '["splitnport", ["\titms-services:...?x='#195#169'#f#g\n", -1], ["\' +
    'titms-services", null]]',
    '["splittype", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000sip' +
    '", "//'#239#188#143'.com//x#;"]]',
    '["splithost", ["\u0000sip://'#239#188#143'.com//x#;"], [null, "\u0' +
    '000sip://'#239#188#143'.com//x#;"]]',
    '["splituser", ["\u0000sip://'#239#188#143'.com//x#;"], [null, "\u0' +
    '000sip://'#239#188#143'.com//x#;"]]',
    '["splitpasswd", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000s' +
    'ip", "//'#239#188#143'.com//x#;"]]',
    '["splitport", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000sip' +
    '://'#239#188#143'.com//x#;", null]]',
    '["splitquery", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000si' +
    'p://'#239#188#143'.com//x#;", null]]',
    '["splittag", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000sip:' +
    '//'#239#188#143'.com//x", ";"]]',
    '["splitattr", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000sip' +
    '://'#239#188#143'.com//x#", [""]]]',
    '["splitvalue", ["\u0000sip://'#239#188#143'.com//x#;"], ["\u0000si' +
    'p://'#239#188#143'.com//x#;", null]]',
    '["splitnport", ["\u0000sip://'#239#188#143'.com//x#;", 80], ["\u00' +
    '00sip", null]]',
    '["splittype", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160'si' +
    'p", "..?a=1&b=2;c#a?b\t"]]',
    '["splithost", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], [null, "'#194#160 +
    'sip:..?a=1&b=2;c#a?b\t"]]',
    '["splituser", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], [null, "'#194#160 +
    'sip:..?a=1&b=2;c#a?b\t"]]',
    '["splitpasswd", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160's' +
    'ip", "..?a=1&b=2;c#a?b\t"]]',
    '["splitport", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160'si' +
    'p:..?a=1&b=2;c#a?b\t", null]]',
    '["splitquery", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160's' +
    'ip:..?a=1&b=2;c#a", "b\t"]]',
    '["splittag", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160'sip' +
    ':..?a=1&b=2;c", "a?b\t"]]',
    '["splitattr", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160'si' +
    'p:..?a=1&b=2", ["c#a?b\t"]]]',
    '["splitvalue", ["'#194#160'sip:..?a=1&b=2;c#a?b\t"], ["'#194#160's' +
    'ip:..?a", "1&b=2;c#a?b\t"]]',
    '["splitnport", ["'#194#160'sip:..?a=1&b=2;c#a?b\t", -1], ["'#194#160 +
    'sip", null]]',
    '["splittype", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http", "/a;p;q' +
    '?a##f#g"]]',
    '["splithost", ["\u0000http:/a;p;q?a##f#g"], [null, "\u0000http:/a;' +
    'p;q?a##f#g"]]',
    '["splituser", ["\u0000http:/a;p;q?a##f#g"], [null, "\u0000http:/a;' +
    'p;q?a##f#g"]]',
    '["splitpasswd", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http", "/a;p' +
    ';q?a##f#g"]]',
    '["splitport", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http:/a;p;q?a#' +
    '#f#g", null]]',
    '["splitquery", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http:/a;p;q",' +
    ' "a##f#g"]]',
    '["splittag", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http:/a;p;q?a##' +
    'f", "g"]]',
    '["splitattr", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http:/a", ["p"' +
    ', "q?a##f#g"]]]',
    '["splitvalue", ["\u0000http:/a;p;q?a##f#g"], ["\u0000http:/a;p;q?a' +
    '##f#g", null]]',
    '["splitnport", ["\u0000http:/a;p;q?a##f#g", 80], ["\u0000http", nu' +
    'll]]',
    '["splittype", [" https://h:65535/a/b#f#g"], [" https", "//h:65535/' +
    'a/b#f#g"]]',
    '["splithost", [" https://h:65535/a/b#f#g"], [null, " https://h:655' +
    '35/a/b#f#g"]]',
    '["splituser", [" https://h:65535/a/b#f#g"], [null, " https://h:655' +
    '35/a/b#f#g"]]',
    '["splitpasswd", [" https://h:65535/a/b#f#g"], [" https", "//h:6553' +
    '5/a/b#f#g"]]',
    '["splitport", [" https://h:65535/a/b#f#g"], [" https://h:65535/a/b' +
    '#f#g", null]]',
    '["splitquery", [" https://h:65535/a/b#f#g"], [" https://h:65535/a/' +
    'b#f#g", null]]',
    '["splittag", [" https://h:65535/a/b#f#g"], [" https://h:65535/a/b#' +
    'f", "g"]]',
    '["splitattr", [" https://h:65535/a/b#f#g"], [" https://h:65535/a/b' +
    '#f#g", []]]',
    '["splitvalue", [" https://h:65535/a/b#f#g"], [" https://h:65535/a/' +
    'b#f#g", null]]',
    '["splitnport", [" https://h:65535/a/b#f#g", 80], [" https://h", nu' +
    'll]]',
    '["splittype", ["h_t:/a/../b?a=1#\u0000"], ["h_t", "/a/../b?a=1#\u0' +
    '000"]]',
    '["splithost", ["h_t:/a/../b?a=1#\u0000"], [null, "h_t:/a/../b?a=1#' +
    '\u0000"]]',
    '["splituser", ["h_t:/a/../b?a=1#\u0000"], [null, "h_t:/a/../b?a=1#' +
    '\u0000"]]',
    '["splitpasswd", ["h_t:/a/../b?a=1#\u0000"], ["h_t", "/a/../b?a=1#\' +
    'u0000"]]',
    '["splitport", ["h_t:/a/../b?a=1#\u0000"], ["h_t:/a/../b?a=1#\u0000' +
    '", null]]',
    '["splitquery", ["h_t:/a/../b?a=1#\u0000"], ["h_t:/a/../b", "a=1#\u' +
    '0000"]]',
    '["splittag", ["h_t:/a/../b?a=1#\u0000"], ["h_t:/a/../b?a=1", "\u00' +
    '00"]]',
    '["splitattr", ["h_t:/a/../b?a=1#\u0000"], ["h_t:/a/../b?a=1#\u0000' +
    '", []]]',
    '["splitvalue", ["h_t:/a/../b?a=1#\u0000"], ["h_t:/a/../b?a", "1#\u' +
    '0000"]]',
    '["splitnport", ["h_t:/a/../b?a=1#\u0000", 80], ["h_t", null]]',
    '["splittype", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], ' +
    '["'#194#160'itms-services", ".?a=/1&b=2;c'#194#160'"]]',
    '["splithost", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], ' +
    '[null, "'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"]]',
    '["splituser", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], ' +
    '[null, "'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"]]',
    '["splitpasswd", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"]' +
    ', ["'#194#160'itms-services", ".?a=/1&b=2;c'#194#160'"]]',
    '["splitport", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], ' +
    '["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'", null]]',
    '["splitquery", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"],' +
    ' ["'#194#160'itms-services:.", "a=/1&b=2;c'#194#160'"]]',
    '["splittag", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], [' +
    '"'#194#160'itms-services:.?a=/1&b=2;c'#194#160'", null]]',
    '["splitattr", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"], ' +
    '["'#194#160'itms-services:.?a=/1&b=2", ["c'#194#160'"]]]',
    '["splitvalue", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'"],' +
    ' ["'#194#160'itms-services:.?a", "/1&b=2;c'#194#160'"]]',
    '["splitnport", ["'#194#160'itms-services:.?a=/1&b=2;c'#194#160'", ' +
    '80], ["'#194#160'itms-services", null]]',
    '["splittype", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file", "/a/b?' +
    'a=1&b=2;c#a?b\u001f"]]',
    '["splithost", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [null, " file:/a' +
    '/b?a=1&b=2;c#a?b\u001f"]]',
    '["splituser", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [null, " file:/a' +
    '/b?a=1&b=2;c#a?b\u001f"]]',
    '["splitpasswd", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file", "/a/' +
    'b?a=1&b=2;c#a?b\u001f"]]',
    '["splitport", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file:/a/b?a=1' +
    '&b=2;c#a?b\u001f", null]]',
    '["splitquery", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file:/a/b?a=' +
    '1&b=2;c#a", "b\u001f"]]',
    '["splittag", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file:/a/b?a=1&' +
    'b=2;c", "a?b\u001f"]]',
    '["splitattr", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file:/a/b?a=1' +
    '&b=2", ["c#a?b\u001f"]]]',
    '["splitvalue", [" file:/a/b?a=1&b=2;c#a?b\u001f"], [" file:/a/b?a"' +
    ', "1&b=2;c#a?b\u001f"]]',
    '["splitnport", [" file:/a/b?a=1&b=2;c#a?b\u001f", -1], [" file", n' +
    'ull]]',
    '["splittype", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160'h' +
    'ttp", "/ /@h:/..??#f\u001f"]]',
    '["splithost", ["'#194#160'http:/ /@h:/..??#f\u001f"], [null, "'#194 +
    #160'http:/ /@h:/..??#f\u001f"]]',
    '["splituser", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160'h' +
    'ttp:/ /", "h:/..??#f\u001f"]]',
    '["splitpasswd", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160 +
    'http", "/ /@h:/..??#f\u001f"]]',
    '["splitport", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160'h' +
    'ttp:/ /@h:/..??#f\u001f", null]]',
    '["splitquery", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160 +
    'http:/ /@h:/..?", "#f\u001f"]]',
    '["splittag", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160'h' +
    'ttp:/ /@h:/..??", "f\u001f"]]',
    '["splitattr", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160'h' +
    'ttp:/ /@h:/..??#f\u001f", []]]',
    '["splitvalue", ["'#194#160'http:/ /@h:/..??#f\u001f"], ["'#194#160 +
    'http:/ /@h:/..??#f\u001f", null]]',
    '["splitnport", ["'#194#160'http:/ /@h:/..??#f\u001f", 80], ["'#194 +
    #160'http:/ /@h", null]]',
    '["splittype", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u0' +
    '000svn+ssh", "//example.com/'#195#169'#f "]]',
    '["splithost", ["\u0000svn+ssh://example.com/'#195#169'#f "], [null' +
    ', "\u0000svn+ssh://example.com/'#195#169'#f "]]',
    '["splituser", ["\u0000svn+ssh://example.com/'#195#169'#f "], [null' +
    ', "\u0000svn+ssh://example.com/'#195#169'#f "]]',
    '["splitpasswd", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\' +
    'u0000svn+ssh", "//example.com/'#195#169'#f "]]',
    '["splitport", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u0' +
    '000svn+ssh://example.com/'#195#169'#f ", null]]',
    '["splitquery", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u' +
    '0000svn+ssh://example.com/'#195#169'#f ", null]]',
    '["splittag", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u00' +
    '00svn+ssh://example.com/'#195#169'", "f "]]',
    '["splitattr", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u0' +
    '000svn+ssh://example.com/'#195#169'#f ", []]]',
    '["splitvalue", ["\u0000svn+ssh://example.com/'#195#169'#f "], ["\u' +
    '0000svn+ssh://example.com/'#195#169'#f ", null]]',
    '["splitnport", ["\u0000svn+ssh://example.com/'#195#169'#f ", 80], ' +
    '["\u0000svn+ssh", null]]',
    '["splittype", ["x://::1]/..??#'#194#160'"], ["x", "//::1]/..??#'#194 +
    #160'"]]',
    '["splithost", ["x://::1]/..??#'#194#160'"], [null, "x://::1]/..??#' +
    #194#160'"]]',
    '["splituser", ["x://::1]/..??#'#194#160'"], [null, "x://::1]/..??#' +
    #194#160'"]]',
    '["splitpasswd", ["x://::1]/..??#'#194#160'"], ["x", "//::1]/..??#'#194 +
    #160'"]]',
    '["splitport", ["x://::1]/..??#'#194#160'"], ["x://::1]/..??#'#194#160 +
    '", null]]',
    '["splitquery", ["x://::1]/..??#'#194#160'"], ["x://::1]/..?", "#'#194 +
    #160'"]]',
    '["splittag", ["x://::1]/..??#'#194#160'"], ["x://::1]/..??", "'#194 +
    #160'"]]',
    '["splitattr", ["x://::1]/..??#'#194#160'"], ["x://::1]/..??#'#194#160 +
    '", []]]',
    '["splitvalue", ["x://::1]/..??#'#194#160'"], ["x://::1]/..??#'#194 +
    #160'", null]]',
    '["splitnport", ["x://::1]/..??#'#194#160'", -1], ["x://:", null]]',
    '["splittype", ["\tfile:.?x='#195#169'#;\n"], ["\tfile", ".?x='#195 +
    #169'#;\n"]]',
    '["splithost", ["\tfile:.?x='#195#169'#;\n"], [null, "\tfile:.?x='#195 +
    #169'#;\n"]]',
    '["splituser", ["\tfile:.?x='#195#169'#;\n"], [null, "\tfile:.?x='#195 +
    #169'#;\n"]]',
    '["splitpasswd", ["\tfile:.?x='#195#169'#;\n"], ["\tfile", ".?x='#195 +
    #169'#;\n"]]',
    '["splitport", ["\tfile:.?x='#195#169'#;\n"], ["\tfile:.?x='#195#169 +
    '#;\n", null]]',
    '["splitquery", ["\tfile:.?x='#195#169'#;\n"], ["\tfile:.", "x='#195 +
    #169'#;\n"]]',
    '["splittag", ["\tfile:.?x='#195#169'#;\n"], ["\tfile:.?x='#195#169 +
    '", ";\n"]]',
    '["splitattr", ["\tfile:.?x='#195#169'#;\n"], ["\tfile:.?x='#195#169 +
    '#", ["\n"]]]',
    '["splitvalue", ["\tfile:.?x='#195#169'#;\n"], ["\tfile:.?x", "'#195 +
    #169'#;\n"]]',
    '["splitnport", ["\tfile:.?x='#195#169'#;\n", -1], ["\tfile", null]' +
    ']',
    '["splittype", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["http", "/a' +
    ';p/b?x\r='#195#169'#f\u001f"]]',
    '["splithost", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], [null, "HTTP' +
    ':/a;p/b?x\r='#195#169'#f\u001f"]]',
    '["splituser", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], [null, "HTTP' +
    ':/a;p/b?x\r='#195#169'#f\u001f"]]',
    '["splitpasswd", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP", "' +
    '/a;p/b?x\r='#195#169'#f\u001f"]]',
    '["splitport", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP:/a;p/' +
    'b?x\r='#195#169'#f\u001f", null]]',
    '["splitquery", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP:/a;p' +
    '/b", "x\r='#195#169'#f\u001f"]]',
    '["splittag", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP:/a;p/b' +
    '?x\r='#195#169'", "f\u001f"]]',
    '["splitattr", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP:/a", ' +
    '["p/b?x\r='#195#169'#f\u001f"]]]',
    '["splitvalue", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f"], ["HTTP:/a;p' +
    '/b?x\r", "'#195#169'#f\u001f"]]',
    '["splitnport", ["HTTP:/a;p/b?x\r='#195#169'#f\u001f", 80], ["HTTP"' +
    ', null]]',
    '["splittype", [" HTTP:.?a##f "], [" http", ".?a##f "]]',
    '["splithost", [" HTTP:.?a##f "], [null, " HTTP:.?a##f "]]',
    '["splituser", [" HTTP:.?a##f "], [null, " HTTP:.?a##f "]]',
    '["splitpasswd", [" HTTP:.?a##f "], [" HTTP", ".?a##f "]]',
    '["splitport", [" HTTP:.?a##f "], [" HTTP:.?a##f ", null]]',
    '["splitquery", [" HTTP:.?a##f "], [" HTTP:.", "a##f "]]',
    '["splittag", [" HTTP:.?a##f "], [" HTTP:.?a#", "f "]]',
    '["splitattr", [" HTTP:.?a##f "], [" HTTP:.?a##f ", []]]',
    '["splitvalue", [" HTTP:.?a##f "], [" HTTP:.?a##f ", null]]',
    '["splitnport", [" HTTP:.?a##f ", 80], [" HTTP", null]]',
    '["splittype", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto", "/' +
    '/h\\x../..?? "]]',
    '["splithost", ["\u0000mailto://h\\x../..?? "], [null, "\u0000mailt' +
    'o://h\\x../..?? "]]',
    '["splituser", ["\u0000mailto://h\\x../..?? "], [null, "\u0000mailt' +
    'o://h\\x../..?? "]]',
    '["splitpasswd", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto", ' +
    '"//h\\x../..?? "]]',
    '["splitport", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto://h\' +
    '\x../..?? ", null]]',
    '["splitquery", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto://h' +
    '\\x../..?", " "]]',
    '["splittag", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto://h\\' +
    'x../..?? ", null]]',
    '["splitattr", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto://h\' +
    '\x../..?? ", []]]',
    '["splitvalue", ["\u0000mailto://h\\x../..?? "], ["\u0000mailto://h' +
    '\\x../..?? ", null]]',
    '["splitnport", ["\u0000mailto://h\\x../..?? ", -1], ["\u0000mailto' +
    '", null]]',
    '["splittype", [" file:/#f#g "], [" file", "/#f#g "]]',
    '["splithost", [" file:/#f#g "], [null, " file:/#f#g "]]',
    '["splituser", [" file:/#f#g "], [null, " file:/#f#g "]]',
    '["splitpasswd", [" file:/#f#g "], [" file", "/#f#g "]]',
    '["splitport", [" file:/#f#g "], [" file:/#f#g ", null]]',
    '["splitquery", [" file:/#f#g "], [" file:/#f#g ", null]]',
    '["splittag", [" file:/#f#g "], [" file:/#f", "g "]]',
    '["splitattr", [" file:/#f#g "], [" file:/#f#g ", []]]',
    '["splitvalue", [" file:/#f#g "], [" file:/#f#g ", null]]',
    '["splitnport", [" file:/#f#g ", -1], [" file", null]]',
    '["splittype", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'mai' +
    'lto", "//@h:../..#a?b"]]',
    '["splithost", ["'#194#160'mailto://@h:../..#a?b"], [null, "'#194#160 +
    'mailto://@h:../..#a?b"]]',
    '["splituser", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'mai' +
    'lto://", "h:../..#a?b"]]',
    '["splitpasswd", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'm' +
    'ailto", "//@h:../..#a?b"]]',
    '["splitport", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'mai' +
    'lto://@h:../..#a?b", null]]',
    '["splitquery", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'ma' +
    'ilto://@h:../..#a", "b"]]',
    '["splittag", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'mail' +
    'to://@h:../..", "a?b"]]',
    '["splitattr", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'mai' +
    'lto://@h:../..#a?b", []]]',
    '["splitvalue", ["'#194#160'mailto://@h:../..#a?b"], ["'#194#160'ma' +
    'ilto://@h:../..#a?b", null]]',
    '["splitnport", ["'#194#160'mailto://@h:../..#a?b", 80], ["'#194#160 +
    'mailto://@h", null]]',
    '["splittype", ["h_t:..?#a?b"], ["h_t", "..?#a?b"]]',
    '["splithost", ["h_t:..?#a?b"], [null, "h_t:..?#a?b"]]',
    '["splituser", ["h_t:..?#a?b"], [null, "h_t:..?#a?b"]]',
    '["splitpasswd", ["h_t:..?#a?b"], ["h_t", "..?#a?b"]]',
    '["splitport", ["h_t:..?#a?b"], ["h_t:..?#a?b", null]]',
    '["splitquery", ["h_t:..?#a?b"], ["h_t:..?#a", "b"]]',
    '["splittag", ["h_t:..?#a?b"], ["h_t:..?", "a?b"]]',
    '["splitattr", ["h_t:..?#a?b"], ["h_t:..?#a?b", []]]',
    '["splitvalue", ["h_t:..?#a?b"], ["h_t:..?#a?b", null]]',
    '["splitnport", ["h_t:..?#a?b", 80], ["h_t", null]]',
    '["splittype", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\thttp", "/' +
    '/[v1.Fe]/a//b?a=1&b=2;c#f"]]',
    '["splithost", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], [null, "\tHTT' +
    'P://[v1.Fe]/a//b?a=1&b=2;c#f"]]',
    '["splituser", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], [null, "\tHTT' +
    'P://[v1.Fe]/a//b?a=1&b=2;c#f"]]',
    '["splitpasswd", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP", ' +
    '"//[v1.Fe]/a//b?a=1&b=2;c#f"]]',
    '["splitport", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP://[v' +
    '1.Fe]/a//b?a=1&b=2;c#f", null]]',
    '["splitquery", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP://[' +
    'v1.Fe]/a//b", "a=1&b=2;c#f"]]',
    '["splittag", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP://[v1' +
    '.Fe]/a//b?a=1&b=2;c", "f"]]',
    '["splitattr", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP://[v' +
    '1.Fe]/a//b?a=1&b=2", ["c#f"]]]',
    '["splitvalue", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f"], ["\tHTTP://[' +
    'v1.Fe]/a//b?a", "1&b=2;c#f"]]',
    '["splitnport", ["\tHTTP://[v1.Fe]/a//b?a=1&b=2;c#f", 80], ["\tHTTP' +
    '", null]]',
    '["splittype", ["https:g:h?x='#195#169'#f"], ["https", "g:h?x='#195 +
    #169'#f"]]',
    '["splithost", ["https:g:h?x='#195#169'#f"], [null, "https:g:h?x='#195 +
    #169'#f"]]',
    '["splituser", ["https:g:h?x='#195#169'#f"], [null, "https:g:h?x='#195 +
    #169'#f"]]',
    '["splitpasswd", ["https:g:h?x='#195#169'#f"], ["https", "g:h?x='#195 +
    #169'#f"]]',
    '["splitport", ["https:g:h?x='#195#169'#f"], ["https:g:h?x='#195#169 +
    '#f", null]]',
    '["splitquery", ["https:g:h?x='#195#169'#f"], ["https:g:h", "x='#195 +
    #169'#f"]]',
    '["splittag", ["https:g:h?x='#195#169'#f"], ["https:g:h?x='#195#169 +
    '", "f"]]',
    '["splitattr", ["https:g:h?x='#195#169'#f"], ["https:g:h?x='#195#169 +
    '#f", []]]',
    '["splitvalue", ["https:g:h?x='#195#169'#f"], ["https:g:h?x", "'#195 +
    #169'#f"]]',
    '["splitnport", ["https:g:h?x='#195#169'#f", 80], ["https:g", null]' +
    ']',
    '["splittype", ["h:80"], ["h", "80"]]',
    '["splithost", ["h:80"], [null, "h:80"]]',
    '["splituser", ["h:80"], [null, "h:80"]]',
    '["splitpasswd", ["h:80"], ["h", "80"]]',
    '["splitport", ["h:80"], ["h", "80"]]',
    '["splitquery", ["h:80"], ["h:80", null]]',
    '["splittag", ["h:80"], ["h:80", null]]',
    '["splitattr", ["h:80"], ["h:80", []]]',
    '["splitvalue", ["h:80"], ["h:80", null]]',
    '["splitnport", ["h:80", 80], ["h", 80]]',
    '["splittype", ["h:"], ["h", ""]]',
    '["splithost", ["h:"], [null, "h:"]]',
    '["splituser", ["h:"], [null, "h:"]]',
    '["splitpasswd", ["h:"], ["h", ""]]',
    '["splitport", ["h:"], ["h", null]]',
    '["splitquery", ["h:"], ["h:", null]]',
    '["splittag", ["h:"], ["h:", null]]',
    '["splitattr", ["h:"], ["h:", []]]',
    '["splitvalue", ["h:"], ["h:", null]]',
    '["splitnport", ["h:", -1], ["h", -1]]',
    '["splittype", [":"], [null, ":"]]',
    '["splithost", [":"], [null, ":"]]',
    '["splituser", [":"], [null, ":"]]',
    '["splitpasswd", [":"], ["", ""]]',
    '["splitport", [":"], ["", null]]',
    '["splitquery", [":"], [":", null]]',
    '["splittag", [":"], [":", null]]',
    '["splitattr", [":"], [":", []]]',
    '["splitvalue", [":"], [":", null]]',
    '["splitnport", [":", 80], ["", 80]]',
    '["splittype", ["h:a"], ["h", "a"]]',
    '["splithost", ["h:a"], [null, "h:a"]]',
    '["splituser", ["h:a"], [null, "h:a"]]',
    '["splitpasswd", ["h:a"], ["h", "a"]]',
    '["splitport", ["h:a"], ["h:a", null]]',
    '["splitquery", ["h:a"], ["h:a", null]]',
    '["splittag", ["h:a"], ["h:a", null]]',
    '["splitattr", ["h:a"], ["h:a", []]]',
    '["splitvalue", ["h:a"], ["h:a", null]]',
    '["splitnport", ["h:a", 80], ["h", null]]',
    '["splittype", ["h:8 0"], ["h", "8 0"]]',
    '["splithost", ["h:8 0"], [null, "h:8 0"]]',
    '["splituser", ["h:8 0"], [null, "h:8 0"]]',
    '["splitpasswd", ["h:8 0"], ["h", "8 0"]]',
    '["splitport", ["h:8 0"], ["h:8 0", null]]',
    '["splitquery", ["h:8 0"], ["h:8 0", null]]',
    '["splittag", ["h:8 0"], ["h:8 0", null]]',
    '["splitattr", ["h:8 0"], ["h:8 0", []]]',
    '["splitvalue", ["h:8 0"], ["h:8 0", null]]',
    '["splitnport", ["h:8 0", 80], ["h", null]]',
    '["splittype", ["h:-3"], ["h", "-3"]]',
    '["splithost", ["h:-3"], [null, "h:-3"]]',
    '["splituser", ["h:-3"], [null, "h:-3"]]',
    '["splitpasswd", ["h:-3"], ["h", "-3"]]',
    '["splitport", ["h:-3"], ["h:-3", null]]',
    '["splitquery", ["h:-3"], ["h:-3", null]]',
    '["splittag", ["h:-3"], ["h:-3", null]]',
    '["splitattr", ["h:-3"], ["h:-3", []]]',
    '["splitvalue", ["h:-3"], ["h:-3", null]]',
    '["splitnport", ["h:-3", 80], ["h", null]]',
    '["splittype", ["h: 7 "], ["h", " 7 "]]',
    '["splithost", ["h: 7 "], [null, "h: 7 "]]',
    '["splituser", ["h: 7 "], [null, "h: 7 "]]',
    '["splitpasswd", ["h: 7 "], ["h", " 7 "]]',
    '["splitport", ["h: 7 "], ["h: 7 ", null]]',
    '["splitquery", ["h: 7 "], ["h: 7 ", null]]',
    '["splittag", ["h: 7 "], ["h: 7 ", null]]',
    '["splitattr", ["h: 7 "], ["h: 7 ", []]]',
    '["splitvalue", ["h: 7 "], ["h: 7 ", null]]',
    '["splitnport", ["h: 7 ", -1], ["h", null]]',
    '["splittype", ["h:1_0"], ["h", "1_0"]]',
    '["splithost", ["h:1_0"], [null, "h:1_0"]]',
    '["splituser", ["h:1_0"], [null, "h:1_0"]]',
    '["splitpasswd", ["h:1_0"], ["h", "1_0"]]',
    '["splitport", ["h:1_0"], ["h:1_0", null]]',
    '["splitquery", ["h:1_0"], ["h:1_0", null]]',
    '["splittag", ["h:1_0"], ["h:1_0", null]]',
    '["splitattr", ["h:1_0"], ["h:1_0", []]]',
    '["splitvalue", ["h:1_0"], ["h:1_0", null]]',
    '["splitnport", ["h:1_0", -1], ["h", null]]',
    '["splittype", ["h:+5"], ["h", "+5"]]',
    '["splithost", ["h:+5"], [null, "h:+5"]]',
    '["splituser", ["h:+5"], [null, "h:+5"]]',
    '["splitpasswd", ["h:+5"], ["h", "+5"]]',
    '["splitport", ["h:+5"], ["h:+5", null]]',
    '["splitquery", ["h:+5"], ["h:+5", null]]',
    '["splittag", ["h:+5"], ["h:+5", null]]',
    '["splitattr", ["h:+5"], ["h:+5", []]]',
    '["splitvalue", ["h:+5"], ["h:+5", null]]',
    '["splitnport", ["h:+5", 80], ["h", null]]',
    '["splittype", ["h:'#217#163'"], ["h", "'#217#163'"]]',
    '["splithost", ["h:'#217#163'"], [null, "h:'#217#163'"]]',
    '["splituser", ["h:'#217#163'"], [null, "h:'#217#163'"]]',
    '["splitpasswd", ["h:'#217#163'"], ["h", "'#217#163'"]]',
    '["splitport", ["h:'#217#163'"], ["h:'#217#163'", null]]',
    '["splitquery", ["h:'#217#163'"], ["h:'#217#163'", null]]',
    '["splittag", ["h:'#217#163'"], ["h:'#217#163'", null]]',
    '["splitattr", ["h:'#217#163'"], ["h:'#217#163'", []]]',
    '["splitvalue", ["h:'#217#163'"], ["h:'#217#163'", null]]',
    '["splitnport", ["h:'#217#163'", -1], ["h", null]]',
    '["splittype", ["a\n:5"], ["a\n", "5"]]',
    '["splithost", ["a\n:5"], [null, "a\n:5"]]',
    '["splituser", ["a\n:5"], [null, "a\n:5"]]',
    '["splitpasswd", ["a\n:5"], ["a\n", "5"]]',
    '["splitport", ["a\n:5"], ["a\n", "5"]]',
    '["splitquery", ["a\n:5"], ["a\n:5", null]]',
    '["splittag", ["a\n:5"], ["a\n:5", null]]',
    '["splitattr", ["a\n:5"], ["a\n:5", []]]',
    '["splitvalue", ["a\n:5"], ["a\n:5", null]]',
    '["splitnport", ["a\n:5", -1], ["a\n", 5]]',
    '["splittype", ["h:9999999999999999999999999"], ["h", "999999999999' +
    '9999999999999"]]',
    '["splithost", ["h:9999999999999999999999999"], [null, "h:999999999' +
    '9999999999999999"]]',
    '["splituser", ["h:9999999999999999999999999"], [null, "h:999999999' +
    '9999999999999999"]]',
    '["splitpasswd", ["h:9999999999999999999999999"], ["h", "9999999999' +
    '999999999999999"]]',
    '["splitport", ["h:9999999999999999999999999"], ["h", "999999999999' +
    '9999999999999"]]',
    '["splitquery", ["h:9999999999999999999999999"], ["h:99999999999999' +
    '99999999999", null]]',
    '["splittag", ["h:9999999999999999999999999"], ["h:9999999999999999' +
    '999999999", null]]',
    '["splitattr", ["h:9999999999999999999999999"], ["h:999999999999999' +
    '9999999999", []]]',
    '["splitvalue", ["h:9999999999999999999999999"], ["h:99999999999999' +
    '99999999999", null]]',
    '["splittype", ["a;b=1;c"], [null, "a;b=1;c"]]',
    '["splithost", ["a;b=1;c"], [null, "a;b=1;c"]]',
    '["splituser", ["a;b=1;c"], [null, "a;b=1;c"]]',
    '["splitpasswd", ["a;b=1;c"], ["a;b=1;c", null]]',
    '["splitport", ["a;b=1;c"], ["a;b=1;c", null]]',
    '["splitquery", ["a;b=1;c"], ["a;b=1;c", null]]',
    '["splittag", ["a;b=1;c"], ["a;b=1;c", null]]',
    '["splitattr", ["a;b=1;c"], ["a", ["b=1", "c"]]]',
    '["splitvalue", ["a;b=1;c"], ["a;b", "1;c"]]',
    '["splitnport", ["a;b=1;c", -1], ["a;b=1;c", -1]]',
    '["splittype", ["="], [null, "="]]',
    '["splithost", ["="], [null, "="]]',
    '["splituser", ["="], [null, "="]]',
    '["splitpasswd", ["="], ["=", null]]',
    '["splitport", ["="], ["=", null]]',
    '["splitquery", ["="], ["=", null]]',
    '["splittag", ["="], ["=", null]]',
    '["splitattr", ["="], ["=", []]]',
    '["splitvalue", ["="], ["", ""]]',
    '["splitnport", ["=", 80], ["=", 80]]',
    '["splittype", ["a=b=c"], [null, "a=b=c"]]',
    '["splithost", ["a=b=c"], [null, "a=b=c"]]',
    '["splituser", ["a=b=c"], [null, "a=b=c"]]',
    '["splitpasswd", ["a=b=c"], ["a=b=c", null]]',
    '["splitport", ["a=b=c"], ["a=b=c", null]]',
    '["splitquery", ["a=b=c"], ["a=b=c", null]]',
    '["splittag", ["a=b=c"], ["a=b=c", null]]',
    '["splitattr", ["a=b=c"], ["a=b=c", []]]',
    '["splitvalue", ["a=b=c"], ["a", "b=c"]]',
    '["splitnport", ["a=b=c", 80], ["a=b=c", 80]]',
    '["splittype", ["A:b"], ["a", "b"]]',
    '["splithost", ["A:b"], [null, "A:b"]]',
    '["splituser", ["A:b"], [null, "A:b"]]',
    '["splitpasswd", ["A:b"], ["A", "b"]]',
    '["splitport", ["A:b"], ["A:b", null]]',
    '["splitquery", ["A:b"], ["A:b", null]]',
    '["splittag", ["A:b"], ["A:b", null]]',
    '["splitattr", ["A:b"], ["A:b", []]]',
    '["splitvalue", ["A:b"], ["A:b", null]]',
    '["splitnport", ["A:b", -1], ["A", null]]',
    '["splittype", ["'#195#132':x"], ["'#195#164'", "x"]]',
    '["splithost", ["'#195#132':x"], [null, "'#195#132':x"]]',
    '["splituser", ["'#195#132':x"], [null, "'#195#132':x"]]',
    '["splitpasswd", ["'#195#132':x"], ["'#195#132'", "x"]]',
    '["splitport", ["'#195#132':x"], ["'#195#132':x", null]]',
    '["splitquery", ["'#195#132':x"], ["'#195#132':x", null]]',
    '["splittag", ["'#195#132':x"], ["'#195#132':x", null]]',
    '["splitattr", ["'#195#132':x"], ["'#195#132':x", []]]',
    '["splitvalue", ["'#195#132':x"], ["'#195#132':x", null]]',
    '["splitnport", ["'#195#132':x", -1], ["'#195#132'", null]]',
    '["splittype", ["u:p\nq@h"], ["u", "p\nq@h"]]',
    '["splithost", ["u:p\nq@h"], [null, "u:p\nq@h"]]',
    '["splituser", ["u:p\nq@h"], ["u:p\nq", "h"]]',
    '["splitpasswd", ["u:p\nq@h"], ["u", "p\nq@h"]]',
    '["splitport", ["u:p\nq@h"], ["u:p\nq@h", null]]',
    '["splitquery", ["u:p\nq@h"], ["u:p\nq@h", null]]',
    '["splittag", ["u:p\nq@h"], ["u:p\nq@h", null]]',
    '["splitattr", ["u:p\nq@h"], ["u:p\nq@h", []]]',
    '["splitvalue", ["u:p\nq@h"], ["u:p\nq@h", null]]',
    '["splitnport", ["u:p\nq@h", -1], ["u", null]]');
