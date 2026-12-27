{ Written by src/string_format_goldens.py with CPython 3.12.13; do not edit. }

const
  cFormatNames = '{"a": 42, "b": [1, "two"], "c": {"k": "v", "0": "zero", "!}": "e",' +
    ' "}": "brace"}, "d": 1180591620717411303424, "e": "caf\u00e9"}';
  cFormatCases: array[0..4443] of string = (
    '[0, "0__.0g", "!ValueError: Invalid format specifier ''0__.0g'' fo' +
    'r object of type ''int''"]',
    '[0, "1F", "0.000000"]',
    '[0, "20f", "            0.000000"]',
    '[0, "{< 12,_.0G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[0, "_=#,,.0d", "!ValueError: Invalid format specifier ''_=#,,.0d''' +
    ' for object of type ''int''"]',
    '[0, "==1.17s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''int''"]',
    '[0, "-X", "0"]',
    '[0, ">z,,f", "!ValueError: Invalid format specifier ''>z,,f'' for ' +
    'object of type ''int''"]',
    '[0, "-", "0"]',
    '[0, "{< 012b", " 0{{{{{{{{{{"]',
    '[0, "_=1b", "0"]',
    '[0, "20.1e", "             0.0e+00"]',
    '[0, "20,.b", "!ValueError: Format specifier missing precision"]',
    '[0, "\u4e2d^b", "0"]',
    '[0, "#0g", "0.00000"]',
    '[0, "12_,c", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "z>012o", "zzzzzzzzzzz0"]',
    '[0, "+012", "+00000000000"]',
    '[0, "=''", "!ValueError: Unknown format code '''''' for object of ' +
    'type ''int''"]',
    '[0, "20__n", "!ValueError: Invalid format specifier ''20__n'' for ' +
    'object of type ''int''"]',
    '[0, "0>+#.25b", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[0, "G", "0"]',
    '[0, "20,_c", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "<+0.17X", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[0, ".0", "!ValueError: Precision not allowed in integer format sp' +
    'ecifier"]',
    '[0, "", "0"]',
    '[0, "1.3f", "0.000"]',
    '[0, "5_F", "0.000000"]',
    '[0, "b", "0"]',
    '[0, "-01b", "0"]',
    '[0, "<-b", "0"]',
    '[0, ",_.0s", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "12,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[0, "{<,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "#.25f", "0.0000000000000000000000000"]',
    '[0, "#_,n", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "r", "!ValueError: Unknown format code ''r'' for object of typ' +
    'e ''int''"]',
    '[0, "_=o", "0"]',
    '[0, "= 20.3f", "               0.000"]',
    '[0, ">012", "000000000000"]',
    '[0, "1__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[0, "{<5n", "0{{{{"]',
    '[0, "_=#_o", "0o0"]',
    '[0, "==1s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[0, "==", "0"]',
    '[0, "<+#5x", "+0x0 "]',
    '[0, "=#5n", "    0"]',
    '[0, "-z.3n", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[0, "#20d", "                   0"]',
    '[0, ">,,c", "!ValueError: Invalid format specifier ''>,,c'' for ob' +
    'ject of type ''int''"]',
    '[0, "z", "!ValueError: Negative zero coercion (z) not allowed in i' +
    'nteger format specifier"]',
    '[0, "20__e", "!ValueError: Invalid format specifier ''20__e'' for ' +
    'object of type ''int''"]',
    '[0, "20.0", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[0, "*<z020X", "!ValueError: Negative zero coercion (z) not allowe' +
    'd in integer format specifier"]',
    '[0, "<+20", "+0                  "]',
    '[0, "==20,G", "===================0"]',
    '[0, "_", "0"]',
    '[0, " 0.3G", " 0"]',
    '[0, ".3n", "!ValueError: Precision not allowed in integer format s' +
    'pecifier"]',
    '[0, "==#020.1", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[0, "01s", "!ValueError: Unknown format code ''s'' for object of t' +
    'ype ''int''"]',
    '[0, " 0,.25n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[0, "{<12%", "0.000000%{{{"]',
    '[0, "#,g", "0.00000"]',
    '[0, ">-#1", "0"]',
    '[0, "#,_.17o", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0, "05%", "0.000000%"]',
    '[0, "+1G", "+0"]',
    '[0, "==z5s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''int''"]',
    '[0, "#01.0o", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[0, "z> #e", " 0.000000e+00"]',
    '[0, "5,.1e", "0.0e+00"]',
    '[0, ",_s", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "n", "0"]',
    '[0, " z", "!ValueError: Negative zero coercion (z) not allowed in ' +
    'integer format specifier"]',
    '[0, "0>-#01,f", "0.000000"]',
    '[0, "z>#012.0d", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[0, "0>-0f", "0.000000"]',
    '[0, "+#12,_G", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0, "=ze", "0.000000e+00"]',
    '[0, "#5.1b", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[0, "1.1dd", "!ValueError: Invalid format specifier ''1.1dd'' for ' +
    'object of type ''int''"]',
    '[0, "{<+20.17o", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[0, "x", "0"]',
    '[0, ".1g", "0"]',
    '[0, "_=01,.0f", "0"]',
    '[0, "*<20.3E", "0.000E+00***********"]',
    '[0, "1.25", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[0, "+F", "+0.000000"]',
    '[0, "-z12d", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[0, "-.17f", "0.00000000000000000"]',
    '[0, "*<z", "!ValueError: Negative zero coercion (z) not allowed in' +
    ' integer format specifier"]',
    '[0, "020.3g", "00000000000000000000"]',
    '[0, "z#__.G", "!ValueError: Invalid format specifier ''z#__.G'' fo' +
    'r object of type ''int''"]',
    '[0, "_=z020,,%", "!ValueError: Invalid format specifier ''_=z020,,' +
    '%'' for object of type ''int''"]',
    '[0, " #.25", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[0, "+05.17b", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[0, "<-0,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[0, "_=-5c", "!ValueError: Sign not allowed with integer format sp' +
    'ecifier ''c''"]',
    '[0, "#0b", "0b0"]',
    '[0, ",_n", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "z.d", "!ValueError: Format specifier missing precision"]',
    '[0, ".3", "!ValueError: Precision not allowed in integer format sp' +
    'ecifier"]',
    '[0, "=n", "0"]',
    '[0, "*<#F", "0.000000"]',
    '[0, "d", "0"]',
    '[0, "#0", "0"]',
    '[0, "s", "!ValueError: Unknown format code ''s'' for object of typ' +
    'e ''int''"]',
    '[0, "{<#1G", "0.00000"]',
    '[0, "*<,,.1g", "!ValueError: Invalid format specifier ''*<,,.1g'' ' +
    'for object of type ''int''"]',
    '[0, ">12.", "!ValueError: Format specifier missing precision"]',
    '[0, ",.f", "!ValueError: Format specifier missing precision"]',
    '[0, "#1%", "0.000000%"]',
    '[0, "zg", "0"]',
    '[0, "{<0.1o", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[0, "{<5X", "0{{{{"]',
    '[0, "1F", "0.000000"]',
    '[0, "0> z_.17F", " 0.00000000000000000"]',
    '[0, "^#0b", "0b0"]',
    '[0, "==0_b", "0"]',
    '[0, " .0s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[0, "zF", "0.000000"]',
    '[0, "s", "!ValueError: Unknown format code ''s'' for object of typ' +
    'e ''int''"]',
    '[0, "0e", "0.000000e+00"]',
    '[0, "z012d", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[0, "z#o", "!ValueError: Negative zero coercion (z) not allowed in' +
    ' integer format specifier"]',
    '[0, "+0,_.F", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0, "#020o", "0o000000000000000000"]',
    '[0, "{<#", "0"]',
    '[0, "d", "0"]',
    '[1, ">-z#.0%", "100.%"]',
    '[1, "-e", "1.000000e+00"]',
    '[1, "<#012", "100000000000"]',
    '[1, "z1,s", "!ValueError: Cannot specify '','' with ''s''."]',
    '[1, "0.0g", "1"]',
    '[1, "#F", "1.000000"]',
    '[1, "5_X", "    1"]',
    '[1, ">z.c", "!ValueError: Format specifier missing precision"]',
    '[1, "_=-zX", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[1, ">0,b", "!ValueError: Cannot specify '','' with ''b''."]',
    '[1, "+b", "+1"]',
    '[1, "G", "1"]',
    '[1, "+#0.1G", "+1."]',
    '[1, "20E", "        1.000000E+00"]',
    '[1, "z>05,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "0> ,", " 1"]',
    '[1, ">+z1e", "+1.000000e+00"]',
    '[1, "+d", "+1"]',
    '[1, "20,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "==-5s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''int''"]',
    '[1, "#,_.1X", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "_=e", "1.000000e+00"]',
    '[1, "==z", "!ValueError: Negative zero coercion (z) not allowed in' +
    ' integer format specifier"]',
    '[1, "#", "1"]',
    '[1, "e", "1.000000e+00"]',
    '[1, "1.3x", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[1, "^1x", "1"]',
    '[1, ".1n", "!ValueError: Precision not allowed in integer format s' +
    'pecifier"]',
    '[1, "#0", "1"]',
    '[1, " %", " 100.000000%"]',
    '[1, "+0.o", "!ValueError: Format specifier missing precision"]',
    '[1, "+.3o", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[1, "b", "1"]',
    '[1, "_=#0", "1"]',
    '[1, " 5n", "    1"]',
    '[1, "#q9", "!ValueError: Invalid format specifier ''#q9'' for obje' +
    'ct of type ''int''"]',
    '[1, "^0.d", "!ValueError: Format specifier missing precision"]',
    '[1, "e", "1.000000e+00"]',
    '[1, "#5.1x", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[1, "0,_G", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, " _c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[1, "20.E", "!ValueError: Format specifier missing precision"]',
    '[1, "F", "1.000000"]',
    '[1, "#01.17f", "1.00000000000000000"]',
    '[1, "z1E", "1.000000E+00"]',
    '[1, "20,_.25", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[1, "0>#_.%", "!ValueError: Format specifier missing precision"]',
    '[1, " z#_g", " 1.00000"]',
    '[1, "==12_,.25o", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1, "{<-0.3e", "1.000e+00"]',
    '[1, "-01.0b", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[1, " E", " 1.000000E+00"]',
    '[1, "== 05", " ===1"]',
    '[1, "1x", "1"]',
    '[1, "20,.1X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[1, "1.25s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''int''"]',
    '[1, "0>z#.0G", "1."]',
    '[1, "zc", "!ValueError: Negative zero coercion (z) not allowed in ' +
    'integer format specifier"]',
    '[1, " #0,,.3F", "!ValueError: Invalid format specifier '' #0,,.3F''' +
    ' for object of type ''int''"]',
    '[1, "{< 05,,e", "!ValueError: Invalid format specifier ''{< 05,,e''' +
    ' for object of type ''int''"]',
    '[1, "-g", "1"]',
    '[1, "#n", "1"]',
    '[1, "+01G", "+1"]',
    '[1, "z>+5X", "zzz+1"]',
    '[1, "5.0x", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[1, "_,d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "*<05.25F", "1.0000000000000000000000000"]',
    '[1, "z>z__x", "!ValueError: Invalid format specifier ''z>z__x'' fo' +
    'r object of type ''int''"]',
    '[1, "-0,,.25g", "!ValueError: Invalid format specifier ''-0,,.25g''' +
    ' for object of type ''int''"]',
    '[1, " 12r", "!ValueError: Unknown format code ''r'' for object of ' +
    'type ''int''"]',
    '[1, "5o", "    1"]',
    '[1, "z#1,,.17g", "!ValueError: Invalid format specifier ''z#1,,.17' +
    'g'' for object of type ''int''"]',
    '[1, "01.3E", "1.000E+00"]',
    '[1, "= e", " 1.000000e+00"]',
    '[1, "01o", "1"]',
    '[1, "*<z,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[1, "f", "1.000000"]',
    '[1, "\u4e2d^+#E", "+1.000000E+00"]',
    '[1, "12E", "1.000000E+00"]',
    '[1, "+#", "+1"]',
    '[1, "_= 012_o", " __________1"]',
    '[1, "#0", "1"]',
    '[1, "z>#b", "0b1"]',
    '[1, ".25e", "1.0000000000000000000000000e+00"]',
    '[1, "*<#020%", "100.000000%*********"]',
    '[1, "s", "!ValueError: Unknown format code ''s'' for object of typ' +
    'e ''int''"]',
    '[1, "#s", "!ValueError: Unknown format code ''s'' for object of ty' +
    'pe ''int''"]',
    '[1, "== X", " 1"]',
    '[1, "d", "1"]',
    '[1, "*<.3%", "100.000%"]',
    '[1, "<+5", "+1   "]',
    '[1, ".s", "!ValueError: Format specifier missing precision"]',
    '[1, "^20b", "         1          "]',
    '[1, "z#5.g", "!ValueError: Format specifier missing precision"]',
    '[1, "{<020e", "1.000000e+00{{{{{{{{"]',
    '[1, "05dd", "!ValueError: Invalid format specifier ''05dd'' for ob' +
    'ject of type ''int''"]',
    '[1, "0>-020,,E", "!ValueError: Invalid format specifier ''0>-020,,' +
    'E'' for object of type ''int''"]',
    '[1, "_=,_.G", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "==01,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "+12%", "+100.000000%"]',
    '[1, "0.17E", "1.00000000000000000E+00"]',
    '[1, "z01%", "100.000000%"]',
    '[1, "+z,_b", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "0>5,_c", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1, "z#012.17dd", "!ValueError: Invalid format specifier ''z#012.1' +
    '7dd'' for object of type ''int''"]',
    '[1, "1.0s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[1, "=+.17n", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[1, "0.1F", "1.0"]',
    '[1, "#5g", "1.00000"]',
    '[1, "n", "1"]',
    '[1, "<-__.0", "!ValueError: Invalid format specifier ''<-__.0'' fo' +
    'r object of type ''int''"]',
    '[1, "*<c", "\u0001"]',
    '[1, "z12.17F", "1.00000000000000000"]',
    '[1, "<z#20.1", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[1, "0>+,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[1, "0,,.0c", "!ValueError: Invalid format specifier ''0,,.0c'' fo' +
    'r object of type ''int''"]',
    '[1, "<20c", "\u0001                   "]',
    '[1, ".25o", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[1, "z>012b", "zzzzzzzzzzz1"]',
    '[1, "\u4e2d^-#0s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''int''"]',
    '[1, "%", "100.000000%"]',
    '[1, "\u4e2d^012f", "\u4e2d\u4e2d1.000000\u4e2d\u4e2d"]',
    '[1, "*<z#n", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[1, "#020_,e", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[1, ">+5", "   +1"]',
    '[1, "-0.0e", "1e+00"]',
    '[1, "-1,G", "1"]',
    '[1, ">#.1x", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[1, ">#0,.25x", "!ValueError: Cannot specify '','' with ''x''."]',
    '[1, "-z012E", "1.000000E+00"]',
    '[-1, "1n", "-1"]',
    '[-1, "12_%", "-100.000000%"]',
    '[-1, "-z020.17%", "-100.00000000000000000%"]',
    '[-1, "-0n", "-1"]',
    '[-1, "12,_g", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-1, " z__e", "!ValueError: Invalid format specifier '' z__e'' for' +
    ' object of type ''int''"]',
    '[-1, "#0.g", "!ValueError: Format specifier missing precision"]',
    '[-1, "#0.3", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[-1, "==5g", "-===1"]',
    '[-1, " z#020.", "!ValueError: Format specifier missing precision"]',
    '[-1, "z#5.3x", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-1, "12F", "   -1.000000"]',
    '[-1, "{<0,,%", "!ValueError: Invalid format specifier ''{<0,,%'' f' +
    'or object of type ''int''"]',
    '[-1, "\u4e2d^#20o", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4' +
    'e2d-0o1\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d"]',
    '[-1, "^", "-1"]',
    '[-1, "z5.25X", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-1, "#012x", "-0x000000001"]',
    '[-1, ">20_f", "           -1.000000"]',
    '[-1, "z>_,b", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-1, "20\u00e9", "!ValueError: Unknown format code ''\\xe9'' for o' +
    'bject of type ''int''"]',
    '[-1, " 5o", "   -1"]',
    '[-1, "_g", "-1"]',
    '[-1, "=-5", "-   1"]',
    '[-1, "+#0q9", "!ValueError: Invalid format specifier ''+#0q9'' for' +
    ' object of type ''int''"]',
    '[-1, "+01dd", "!ValueError: Invalid format specifier ''+01dd'' for' +
    ' object of type ''int''"]',
    '[-1, "+05_,.3X", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1, "-z.25n", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-1, "<+12_,%", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-1, "^01o", "-1"]',
    '[-1, "0>-020o", "000000000000000000-1"]',
    '[-1, "{<0,,.3d", "!ValueError: Invalid format specifier ''{<0,,.3d' +
    ''' for object of type ''int''"]',
    '[-1, "{<1.17d", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-1, "-z#12dd", "!ValueError: Invalid format specifier ''-z#12dd''' +
    ' for object of type ''int''"]',
    '[-1, "0>z#1_", "!ValueError: Negative zero coercion (z) not allowe' +
    'd in integer format specifier"]',
    '[-1, "#0__.x", "!ValueError: Invalid format specifier ''#0__.x'' f' +
    'or object of type ''int''"]',
    '[-1, "z#5.25e", "-1.0000000000000000000000000e+00"]',
    '[-1, " g", "-1"]',
    '[-1, "=-#1,,b", "!ValueError: Invalid format specifier ''=-#1,,b''' +
    ' for object of type ''int''"]',
    '[-1, "12E", "-1.000000E+00"]',
    '[-1, " zF", "-1.000000"]',
    '[-1, ">o", "-1"]',
    '[-1, "1.o", "!ValueError: Format specifier missing precision"]',
    '[-1, "{<1.17G", "-1"]',
    '[-1, "-,.25X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-1, "20,_X", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-1, "5G", "   -1"]',
    '[-1, "z%", "-100.000000%"]',
    '[-1, "#e", "-1.000000e+00"]',
    '[-1, " 12''", "!ValueError: Unknown format code '''''' for object ' +
    'of type ''int''"]',
    '[-1, "0>12_.17", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[-1, "<+f", "-1.000000"]',
    '[-1, "^+12,.1f", "    -1.0    "]',
    '[-1, "\u4e2d^z#20", "!ValueError: Negative zero coercion (z) not a' +
    'llowed in integer format specifier"]',
    '[-1, "#%", "-100.000000%"]',
    '[-1, "0", "-1"]',
    '[-1, "<-.17", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[-1, ",_F", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-1, "{<.d", "!ValueError: Format specifier missing precision"]',
    '[-1, "1.17{", "!ValueError: Unknown format code ''{'' for object o' +
    'f type ''int''"]',
    '[-1, "_=012dd", "!ValueError: Invalid format specifier ''_=012dd''' +
    ' for object of type ''int''"]',
    '[-1, "^-12,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[-1, "z>#X", "-0X1"]',
    '[-1, "{<z.n", "!ValueError: Format specifier missing precision"]',
    '[-1, "d", "-1"]',
    '[-1, " c", "!ValueError: Sign not allowed with integer format spec' +
    'ifier ''c''"]',
    '[-1, "z20c", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[-1, "+12.0d", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-1, "=01.17o", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-1, "#20,G", "            -1.00000"]',
    '[-1, "\u4e2d^_,x", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-1, "*<20.0F", "-1******************"]',
    '[-1, "12s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[-1, "+5f", "-1.000000"]',
    '[-1, "#x", "-0x1"]',
    '[-1, "^_.1E", "-1.0E+00"]',
    '[-1, ">-c", "!ValueError: Sign not allowed with integer format spe' +
    'cifier ''c''"]',
    '[-1, "<1,,b", "!ValueError: Invalid format specifier ''<1,,b'' for' +
    ' object of type ''int''"]',
    '[-1, ",q9", "!ValueError: Invalid format specifier '',q9'' for obj' +
    'ect of type ''int''"]',
    '[-1, "zE", "-1.000000E+00"]',
    '[-1, "z.1n", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[-1, "-#020e", "-00000001.000000e+00"]',
    '[-1, "20.e", "!ValueError: Format specifier missing precision"]',
    '[-1, "020c", "!OverflowError: %c arg not in range(0x110000)"]',
    '[-1, "=+01,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[-1, "20n", "                  -1"]',
    '[-1, "", "-1"]',
    '[-1, "*<#,_.17G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1, "20.g", "!ValueError: Format specifier missing precision"]',
    '[-1, "05o", "-0001"]',
    '[-1, "\u4e2d^z.x", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-1, "c", "!OverflowError: %c arg not in range(0x110000)"]',
    '[-1, ">1,,.25e", "!ValueError: Invalid format specifier ''>1,,.25e' +
    ''' for object of type ''int''"]',
    '[-1, "020F", "-000000000001.000000"]',
    '[-1, "05.0c", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[-1, "-12", "          -1"]',
    '[-1, " g", "-1"]',
    '[-1, "^1.25G", "-1"]',
    '[-1, "-\u00e9", "!ValueError: Unknown format code ''\\xe9'' for ob' +
    'ject of type ''int''"]',
    '[-1, "z0c", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[-1, "z.n", "!ValueError: Format specifier missing precision"]',
    '[-1, "20,,E", "!ValueError: Invalid format specifier ''20,,E'' for' +
    ' object of type ''int''"]',
    '[-1, " 0f", "-1.000000"]',
    '[-1, "", "-1"]',
    '[-1, "1E", "-1.000000E+00"]',
    '[-1, "0.3G", "-1"]',
    '[-1, "01f", "-1.000000"]',
    '[-1, "z>+#.3b", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-1, " 0x", "-1"]',
    '[-1, "<F", "-1.000000"]',
    '[-1, "20,,b", "!ValueError: Invalid format specifier ''20,,b'' for' +
    ' object of type ''int''"]',
    '[-1, "-0_,d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-1, " 0E", "-1.000000E+00"]',
    '[-1, "F", "-1.000000"]',
    '[-1, ".25x", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[-1, "#X", "-0X1"]',
    '[-1, "*<#5.1X", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-1, " 12G", "          -1"]',
    '[-1, "z12F", "   -1.000000"]',
    '[-1, "z20", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[-1, "^+0e", "-1.000000e+00"]',
    '[-1, "z.0", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[-1, "\u4e2d^01__s", "!ValueError: Invalid format specifier ''\u4e' +
    '2d^01__s'' for object of type ''int''"]',
    '[-1, "z#12c", "!ValueError: Negative zero coercion (z) not allowed' +
    ' in integer format specifier"]',
    '[-1, "c", "!OverflowError: %c arg not in range(0x110000)"]',
    '[-1, ".0X", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[-1, "\u4e2d^ 0,.1G", "-1"]',
    '[-1, "^z#12,_F", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1, "z>#o", "-0o1"]',
    '[-1, "-01.17b", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-1, "12_,", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "12,", "           7"]',
    '[7, "+#0G", "+7.00000"]',
    '[7, "*<#012.E", "!ValueError: Format specifier missing precision"]',
    '[7, "12%", " 700.000000%"]',
    '[7, "5E", "7.000000E+00"]',
    '[7, "==+z05f", "+7.000000"]',
    '[7, "_=+020__X", "!ValueError: Invalid format specifier ''_=+020__' +
    'X'' for object of type ''int''"]',
    '[7, ".1c", "!ValueError: Precision not allowed in integer format s' +
    'pecifier"]',
    '[7, "z01%", "700.000000%"]',
    '[7, "{<12.1", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[7, "#05,_.q9", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[7, ",_b", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "\u4e2d^#12.3", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[7, "", "7"]',
    '[7, "0>12.3E", "0007.000E+00"]',
    '[7, ".G", "!ValueError: Format specifier missing precision"]',
    '[7, "z1,d", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[7, "b", "111"]',
    '[7, "0.", "!ValueError: Format specifier missing precision"]',
    '[7, "{<1", "7"]',
    '[7, "5c", "    \u0007"]',
    '[7, "^ 1,,e", "!ValueError: Invalid format specifier ''^ 1,,e'' fo' +
    'r object of type ''int''"]',
    '[7, "020__.25s", "!ValueError: Invalid format specifier ''020__.25' +
    's'' for object of type ''int''"]',
    '[7, "_,E", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "E", "7.000000E+00"]',
    '[7, "z#0n", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[7, "5.1", "!ValueError: Precision not allowed in integer format s' +
    'pecifier"]',
    '[7, " z.1c", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[7, "+z1F", "+7.000000"]',
    '[7, ".d", "!ValueError: Format specifier missing precision"]',
    '[7, "+X", "+7"]',
    '[7, "+#1.25n", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, " 20.0f", "                   7"]',
    '[7, "#0F", "7.000000"]',
    '[7, "<#20.1o", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, "__.1e", "!ValueError: Invalid format specifier ''__.1e'' for ' +
    'object of type ''int''"]',
    '[7, "^.1e", "7.0e+00"]',
    '[7, ">c", "\u0007"]',
    '[7, "5.3E", "7.000E+00"]',
    '[7, " #0_d", " 7"]',
    '[7, "-G", "7"]',
    '[7, "f", "7.000000"]',
    '[7, "0>1", "7"]',
    '[7, "o", "7"]',
    '[7, "05.1E", "7.0E+00"]',
    '[7, "s", "!ValueError: Unknown format code ''s'' for object of typ' +
    'e ''int''"]',
    '[7, "20.1x", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[7, "1G", "7"]',
    '[7, "+1G", "+7"]',
    '[7, " 1o", " 7"]',
    '[7, "z>-12_.X", "!ValueError: Format specifier missing precision"]',
    '[7, "==.1g", "7"]',
    '[7, "*<f", "7.000000"]',
    '[7, "%", "700.000000%"]',
    '[7, " 012.17c", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[7, ">E", "7.000000E+00"]',
    '[7, "==+z#.1f", "+7.0"]',
    '[7, "0.17o", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[7, "0F", "7.000000"]',
    '[7, "^0G", "7"]',
    '[7, "20.1f", "                 7.0"]',
    '[7, ".17%", "700.00000000000000000%"]',
    '[7, "#5x", "  0x7"]',
    '[7, "{<1x", "7"]',
    '[7, "#1r", "!ValueError: Unknown format code ''r'' for object of t' +
    'ype ''int''"]',
    '[7, "z01,", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[7, "z>b", "111"]',
    '[7, "01,_.17d", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[7, "^ z05.1", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, ".n", "!ValueError: Format specifier missing precision"]',
    '[7, "==0g", "7"]',
    '[7, "-20,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "12.s", "!ValueError: Format specifier missing precision"]',
    '[7, "z12F", "    7.000000"]',
    '[7, "12.0", "!ValueError: Precision not allowed in integer format ' +
    'specifier"]',
    '[7, "z>020.1E", "zzzzzzzzzzzzz7.0E+00"]',
    '[7, "=1_,E", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "^z5b", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[7, "z#20,,f", "!ValueError: Invalid format specifier ''z#20,,f'' ' +
    'for object of type ''int''"]',
    '[7, "0", "7"]',
    '[7, "{<z01", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[7, "#x", "0x7"]',
    '[7, "0>+#1x", "+0x7"]',
    '[7, "^+", "+7"]',
    '[7, "\u4e2d^-20%", "\u4e2d\u4e2d\u4e2d\u4e2d700.000000%\u4e2d\u4e2' +
    'd\u4e2d\u4e2d\u4e2d"]',
    '[7, "*< 1.25g", " 7"]',
    '[7, "z>1G", "7"]',
    '[7, "z>0.25o", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, "{< z01", "!ValueError: Negative zero coercion (z) not allowed' +
    ' in integer format specifier"]',
    '[7, "z#5,_.25x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[7, "z>+1.25F", "+7.0000000000000000000000000"]',
    '[7, "1,F", "7.000000"]',
    '[7, "1.17X", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[7, "{<0.3F", "7.000"]',
    '[7, "-01n", "7"]',
    '[7, "0g", "7"]',
    '[7, "-#20x", "                 0x7"]',
    '[7, "20_,", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, ",E", "7.000000E+00"]',
    '[7, "z>5.3e", "7.000e+00"]',
    '[7, "\u4e2d^020o", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e' +
    '2d\u4e2d7\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4' +
    'e2d"]',
    '[7, "==0F", "7.000000"]',
    '[7, "*<E", "7.000000E+00"]',
    '[7, "= 0.25X", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, "-0,_E", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[7, "*<#5F", "7.000000"]',
    '[7, "{< 1.17o", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[7, "+#12__b", "!ValueError: Invalid format specifier ''+#12__b'' ' +
    'for object of type ''int''"]',
    '[7, "^", "7"]',
    '[7, "*<+5F", "+7.000000"]',
    '[7, ">c", "\u0007"]',
    '[7, " #,.1b", "!ValueError: Cannot specify '','' with ''b''."]',
    '[7, " z#,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[7, "= 5.0o", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[7, "+1,,.0d", "!ValueError: Invalid format specifier ''+1,,.0d'' ' +
    'for object of type ''int''"]',
    '[7, "#0o", "0o7"]',
    '[7, " #020b", " 0b00000000000000111"]',
    '[7, "+1%", "+700.000000%"]',
    '[7, "z>5.17X", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[7, ">0X", "7"]',
    '[7, "+#012", "+00000000007"]',
    '[7, "==#0_c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[7, "5%", "700.000000%"]',
    '[7, "{<0x", "7"]',
    '[7, "12s", "!ValueError: Unknown format code ''s'' for object of t' +
    'ype ''int''"]',
    '[7, "<g", "7"]',
    '[7, "dd", "!ValueError: Invalid format specifier ''dd'' for object' +
    ' of type ''int''"]',
    '[7, "z>#X", "0X7"]',
    '[7, "{< #5.X", "!ValueError: Format specifier missing precision"]',
    '[7, "1_.0s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[-65, "1__b", "!ValueError: Invalid format specifier ''1__b'' for ' +
    'object of type ''int''"]',
    '[-65, "0> .3g", "-65"]',
    '[-65, "-1F", "-65.000000"]',
    '[-65, "<#0,_", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[-65, ".0E", "-6E+01"]',
    '[-65, "{<s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''int''"]',
    '[-65, "^020G", "00000000-65000000000"]',
    '[-65, "\u4e2d^#0X", "-0X41"]',
    '[-65, " 012\t", "!ValueError: Unknown format code ''\\x9'' for obj' +
    'ect of type ''int''"]',
    '[-65, "0> 0.25%", "-6500.0000000000000000000000000%"]',
    '[-65, "z.d", "!ValueError: Format specifier missing precision"]',
    '[-65, "=0,_x", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[-65, "012s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''int''"]',
    '[-65, "\u4e2d^.0G", "-6E+01"]',
    '[-65, "z>__.3r", "!ValueError: Invalid format specifier ''z>__.3r''' +
    ' for object of type ''int''"]',
    '[-65, "==-20_,g", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-65, "-s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[-65, "#F", "-65.000000"]',
    '[-65, "+5c", "!ValueError: Sign not allowed with integer format sp' +
    'ecifier ''c''"]',
    '[-65, "0>05", "00-65"]',
    '[-65, "< #.17", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "+12.3f", "     -65.000"]',
    '[-65, "#5", "  -65"]',
    '[-65, " 012.17f", "-65.00000000000000000"]',
    '[-65, "__.%", "!ValueError: Invalid format specifier ''__.%'' for ' +
    'object of type ''int''"]',
    '[-65, "+#12", "         -65"]',
    '[-65, "#20''", "!ValueError: Unknown format code '''''' for object' +
    ' of type ''int''"]',
    '[-65, "#", "-65"]',
    '[-65, "0>20__x", "!ValueError: Invalid format specifier ''0>20__x''' +
    ' for object of type ''int''"]',
    '[-65, "#12s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''int''"]',
    '[-65, "_=#_,.25d", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-65, "+20", "                 -65"]',
    '[-65, " 20n", "                 -65"]',
    '[-65, ">-020.0\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''int''"]',
    '[-65, "0>020.", "!ValueError: Format specifier missing precision"]',
    '[-65, "12.3", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[-65, "_=05.25X", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[-65, "0.0X", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[-65, "_=d", "-65"]',
    '[-65, " n", "-65"]',
    '[-65, "= X", "-41"]',
    '[-65, "+.1", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[-65, "*<+20__.", "!ValueError: Invalid format specifier ''*<+20__' +
    '.'' for object of type ''int''"]',
    '[-65, "%", "-6500.000000%"]',
    '[-65, "-20", "                 -65"]',
    '[-65, ",_g", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-65, "12.3X", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-65, "020.3X", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "0", "-65"]',
    '[-65, "^z01_.", "!ValueError: Format specifier missing precision"]',
    '[-65, "-,_.25X", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-65, ">#5n", "  -65"]',
    '[-65, "5.%", "!ValueError: Format specifier missing precision"]',
    '[-65, "20f", "          -65.000000"]',
    '[-65, "0", "-65"]',
    '[-65, "==#20.17X", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[-65, ">#0G", "-65.0000"]',
    '[-65, ",.25e", "-6.5000000000000000000000000e+01"]',
    '[-65, "^", "-65"]',
    '[-65, "020x", "-0000000000000000041"]',
    '[-65, "z12.0", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[-65, "z,%", "-6,500.000000%"]',
    '[-65, " x", "-41"]',
    '[-65, "-z1s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''int''"]',
    '[-65, "0>e", "-6.500000e+01"]',
    '[-65, " z20", "!ValueError: Negative zero coercion (z) not allowed' +
    ' in integer format specifier"]',
    '[-65, "g", "-65"]',
    '[-65, "+0_F", "-65.000000"]',
    '[-65, "^x", "-41"]',
    '[-65, "_.25s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[-65, "5", "  -65"]',
    '[-65, "#,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[-65, "0>", "-65"]',
    '[-65, "-#5d", "  -65"]',
    '[-65, "0.3x", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[-65, "=__{", "!ValueError: Invalid format specifier ''=__{'' for ' +
    'object of type ''int''"]',
    '[-65, "20s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''int''"]',
    '[-65, "0>-1c", "!ValueError: Sign not allowed with integer format ' +
    'specifier ''c''"]',
    '[-65, "_,.1s", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[-65, "*<x", "-41"]',
    '[-65, "1_.1g", "-6e+01"]',
    '[-65, "+#G", "-65.0000"]',
    '[-65, "\u4e2d^05G", "\u4e2d-65\u4e2d"]',
    '[-65, "z012", "!ValueError: Negative zero coercion (z) not allowed' +
    ' in integer format specifier"]',
    '[-65, "*<#1", "-65"]',
    '[-65, "{<+12e", "-6.500000e+01"]',
    '[-65, "=-x", "-41"]',
    '[-65, "{<-.25F", "-65.0000000000000000000000000"]',
    '[-65, "zX", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[-65, "020__o", "!ValueError: Invalid format specifier ''020__o'' ' +
    'for object of type ''int''"]',
    '[-65, "_", "-65"]',
    '[-65, "z#0f", "-65.000000"]',
    '[-65, "z5E", "-6.500000E+01"]',
    '[-65, "<-01F", "-65.000000"]',
    '[-65, "==1.1X", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "5,,.3s", "!ValueError: Invalid format specifier ''5,,.3s'' ' +
    'for object of type ''int''"]',
    '[-65, "_=#.25", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "", "-65"]',
    '[-65, "f", "-65.000000"]',
    '[-65, "1_o", "-101"]',
    '[-65, "#G", "-65.0000"]',
    '[-65, "\u4e2d^,.25o", "!ValueError: Cannot specify '','' with ''o''' +
    '."]',
    '[-65, "z>z.G", "!ValueError: Format specifier missing precision"]',
    '[-65, "-__b", "!ValueError: Invalid format specifier ''-__b'' for ' +
    'object of type ''int''"]',
    '[-65, "12.25o", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "z.x", "!ValueError: Format specifier missing precision"]',
    '[-65, "d", "-65"]',
    '[-65, "*<-.o", "!ValueError: Format specifier missing precision"]',
    '[-65, "_= #12_,.3n", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-65, "#20", "                 -65"]',
    '[-65, "12e", "-6.500000e+01"]',
    '[-65, "+X", "-41"]',
    '[-65, "_=12g", "-_________65"]',
    '[-65, "020.0c", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[-65, "0,_o", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-65, "0>0__.0b", "!ValueError: Invalid format specifier ''0>0__.0' +
    'b'' for object of type ''int''"]',
    '[-65, "-0n", "-65"]',
    '[-65, "e", "-6.500000e+01"]',
    '[-65, "\u4e2d^-#5d", "\u4e2d-65\u4e2d"]',
    '[-65, "1F", "-65.000000"]',
    '[-65, "z>05,_c", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-65, "<5,_X", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[-65, "1d", "-65"]',
    '[-65, "\u4e2d^#12o", "\u4e2d\u4e2d\u4e2d-0o101\u4e2d\u4e2d\u4e2d"]',
    '[-65, "+020c", "!ValueError: Sign not allowed with integer format ' +
    'specifier ''c''"]',
    '[-65, "0>0.0q9", "!ValueError: Invalid format specifier ''0>0.0q9''' +
    ' for object of type ''int''"]',
    '[-65, "+z12.17o", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[-65, "<n", "-65"]',
    '[-65, "e", "-6.500000e+01"]',
    '[-65, "01o", "-101"]',
    '[255, "12", "         255"]',
    '[255, ".r", "!ValueError: Format specifier missing precision"]',
    '[255, "+.0g", "+3e+02"]',
    '[255, "\u4e2d^ 0E", " 2.550000E+02"]',
    '[255, "#5.3b", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "\u4e2d^.1G", "3E+02"]',
    '[255, "zs", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''int''"]',
    '[255, "zd", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[255, "\u4e2d^1s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''int''"]',
    '[255, "z5,,X", "!ValueError: Invalid format specifier ''z5,,X'' fo' +
    'r object of type ''int''"]',
    '[255, "-z#20\t", "!ValueError: Unknown format code ''\\x9'' for ob' +
    'ject of type ''int''"]',
    '[255, "", "255"]',
    '[255, "^#12__.1c", "!ValueError: Invalid format specifier ''^#12__' +
    '.1c'' for object of type ''int''"]',
    '[255, "_=1g", "255"]',
    '[255, "0>12g", "000000000255"]',
    '[255, " 12__x", "!ValueError: Invalid format specifier '' 12__x'' ' +
    'for object of type ''int''"]',
    '[255, "<zE", "2.550000E+02"]',
    '[255, "-#F", "255.000000"]',
    '[255, "5.25e", "2.5500000000000000000000000e+02"]',
    '[255, "X", "FF"]',
    '[255, "==G", "255"]',
    '[255, "_=+020.0", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[255, " #g", " 255.000"]',
    '[255, ">c", "\u00ff"]',
    '[255, "{<#5", "255{{"]',
    '[255, "0> 12n", "00000000 255"]',
    '[255, "+z,,d", "!ValueError: Invalid format specifier ''+z,,d'' fo' +
    'r object of type ''int''"]',
    '[255, "=20.17G", "                 255"]',
    '[255, "+#1g", "+255.000"]',
    '[255, "<e", "2.550000e+02"]',
    '[255, ">c", "\u00ff"]',
    '[255, "+20x", "                 +ff"]',
    '[255, "_= .3", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "12c", "           \u00ff"]',
    '[255, "_=20g", "_________________255"]',
    '[255, "", "255"]',
    '[255, "#5.25x", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[255, "", "255"]',
    '[255, "z>1,.25E", "2.5500000000000000000000000E+02"]',
    '[255, "0,\u00e9", "!ValueError: Cannot specify '','' with ''\\xe9''' +
    '."]',
    '[255, "^ 5%", " 25500.000000%"]',
    '[255, "+", "+255"]',
    '[255, "-_,b", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[255, "20,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[255, "\u4e2d^+b", "+11111111"]',
    '[255, " 5,F", " 255.000000"]',
    '[255, "0e", "2.550000e+02"]',
    '[255, "-.1f", "255.0"]',
    '[255, "\u4e2d^o", "377"]',
    '[255, "^ z_f", " 255.000000"]',
    '[255, "#20", "                 255"]',
    '[255, "5,,x", "!ValueError: Invalid format specifier ''5,,x'' for ' +
    'object of type ''int''"]',
    '[255, ".3c", "!ValueError: Precision not allowed in integer format' +
    ' specifier"]',
    '[255, "{<f", "255.000000"]',
    '[255, "0>20.17X", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[255, "-0.0o", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "G", "255"]',
    '[255, "G", "255"]',
    '[255, "*<-20E", "2.550000E+02********"]',
    '[255, "\u4e2d^z5.3b", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[255, "\u4e2d^0.", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[255, "-0d", "255"]',
    '[255, "#05E", "2.550000E+02"]',
    '[255, "x", "ff"]',
    '[255, "+#20.0", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[255, "n", "255"]',
    '[255, "z#0f", "255.000000"]',
    '[255, "b", "11111111"]',
    '[255, "<z1.0", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "*<c", "\u00ff"]',
    '[255, "z01,_n", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[255, "020_,e", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[255, "+12,_e", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[255, "z_,c", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[255, "#f", "255.000000"]',
    '[255, ">#.25r", "!ValueError: Unknown format code ''r'' for object' +
    ' of type ''int''"]',
    '[255, "0.0F", "255"]',
    '[255, "12_\u00e9", "!ValueError: Cannot specify ''_'' with ''\\xe9' +
    '''."]',
    '[255, "#20,b", "!ValueError: Cannot specify '','' with ''b''."]',
    '[255, "^#E", "2.550000E+02"]',
    '[255, "-5.X", "!ValueError: Format specifier missing precision"]',
    '[255, "1.25b", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "\u4e2d^", "255"]',
    '[255, "0>c", "\u00ff"]',
    '[255, "1g", "255"]',
    '[255, " 0_b", " 1111_1111"]',
    '[255, "==e", "2.550000e+02"]',
    '[255, "z", "!ValueError: Negative zero coercion (z) not allowed in' +
    ' integer format specifier"]',
    '[255, "020_,\t", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[255, "-#12n", "         255"]',
    '[255, "+#.0\u00e9", "!ValueError: Unknown format code ''\\xe9'' fo' +
    'r object of type ''int''"]',
    '[255, "*<#.17E", "2.55000000000000000E+02"]',
    '[255, "20.1n", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "=5%", "25500.000000%"]',
    '[255, "z.1%", "25500.0%"]',
    '[255, "01,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[255, "<12", "255         "]',
    '[255, "{<,_n", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[255, "012f", "00255.000000"]',
    '[255, "1%", "25500.000000%"]',
    '[255, "12", "         255"]',
    '[255, ",n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[255, "#1.1E", "2.6E+02"]',
    '[255, "{<-#1.0G", "3.E+02"]',
    '[255, "5,.1E", "2.6E+02"]',
    '[255, "1g", "255"]',
    '[255, "==b", "11111111"]',
    '[255, "<05F", "255.000000"]',
    '[255, "1,c", "!ValueError: Cannot specify '','' with ''c''."]',
    '[255, "5.17", "!ValueError: Precision not allowed in integer forma' +
    't specifier"]',
    '[255, "12__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[255, "\u4e2d^ ", " 255"]',
    '[255, "=20.3%", "          25500.000%"]',
    '[255, "z1G", "255"]',
    '[255, "z>5E", "2.550000E+02"]',
    '[255, "-05x", "000ff"]',
    '[255, "0>0c", "\u00ff"]',
    '[255, "z>+#0__n", "!ValueError: Invalid format specifier ''z>+#0__' +
    'n'' for object of type ''int''"]',
    '[255, "z05G", "00255"]',
    '[255, "20.25", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "#.25n", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "z>#12", "zzzzzzzzz255"]',
    '[255, "20.3E", "           2.550E+02"]',
    '[255, "0>-.0", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[255, "5.0g", "3e+02"]',
    '[255, "012b", "000011111111"]',
    '[255, "+#5.f", "!ValueError: Format specifier missing precision"]',
    '[255, "020,_c", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[255, "5b", "11111111"]',
    '[255, "{<#1F", "255.000000"]',
    '[1234567, " f", " 1234567.000000"]',
    '[1234567, "*<", "1234567"]',
    '[1234567, "-G", "1.23457E+06"]',
    '[1234567, "#20c", "!ValueError: Alternate form (#) not allowed wit' +
    'h integer format specifier ''c''"]',
    '[1234567, "q9", "!ValueError: Invalid format specifier ''q9'' for ' +
    'object of type ''int''"]',
    '[1234567, "{<5n", "1234567"]',
    '[1234567, "==_,d", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1234567, "^ 0.0", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1234567, "0>+5", "+1234567"]',
    '[1234567, "z>0F", "1234567.000000"]',
    '[1234567, "+1,,%", "!ValueError: Invalid format specifier ''+1,,%''' +
    ' for object of type ''int''"]',
    '[1234567, "z>1G", "1.23457E+06"]',
    '[1234567, "12b", "100101101011010000111"]',
    '[1234567, "z>.0%", "123456700%"]',
    '[1234567, "#5%", "123456700.000000%"]',
    '[1234567, "+g", "+1.23457e+06"]',
    '[1234567, "==,_c", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1234567, "z#12.25n", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[1234567, "#0,,.", "!ValueError: Invalid format specifier ''#0,,.''' +
    ' for object of type ''int''"]',
    '[1234567, "12_,d", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1234567, "#20.25X", "!ValueError: Precision not allowed in intege' +
    'r format specifier"]',
    '[1234567, "0>#0r", "!ValueError: Unknown format code ''r'' for obj' +
    'ect of type ''int''"]',
    '[1234567, "<#s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''int''"]',
    '[1234567, "z>+20.3G", "zzzzzzzzzzz+1.23E+06"]',
    '[1234567, "*<1d", "1234567"]',
    '[1234567, "_g", "1.23457e+06"]',
    '[1234567, ",_.s", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, "^.3%", "123456700.000%"]',
    '[1234567, "-z.g", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1234567, "0r", "!ValueError: Unknown format code ''r'' for object' +
    ' of type ''int''"]',
    '[1234567, ">#1x", "0x12d687"]',
    '[1234567, "==0_,c", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1234567, "\u4e2d^z#_", "!ValueError: Negative zero coercion (z) n' +
    'ot allowed in integer format specifier"]',
    '[1234567, "5_,n", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, " 0o", " 4553207"]',
    '[1234567, "*< #12.", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[1234567, "_=0n", "1234567"]',
    '[1234567, "1_,n", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, "", "1234567"]',
    '[1234567, ",,s", "!ValueError: Invalid format specifier '',,s'' fo' +
    'r object of type ''int''"]',
    '[1234567, "<-5o", "4553207"]',
    '[1234567, " ,_.1n", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1234567, "z0_,", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, ".17", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[1234567, "==.1", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[1234567, "__.s", "!ValueError: Invalid format specifier ''__.s'' ' +
    'for object of type ''int''"]',
    '[1234567, "12.0n", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1234567, "{<e", "1.234567e+06"]',
    '[1234567, "==01_f", "1_234_567.000000"]',
    '[1234567, "#x", "0x12d687"]',
    '[1234567, ">+#5g", "+1.23457e+06"]',
    '[1234567, "1.3s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''int''"]',
    '[1234567, "o", "4553207"]',
    '[1234567, "5,,g", "!ValueError: Invalid format specifier ''5,,g'' ' +
    'for object of type ''int''"]',
    '[1234567, "\u4e2d^12d", "\u4e2d\u4e2d1234567\u4e2d\u4e2d\u4e2d"]',
    '[1234567, "+_.0X", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1234567, "0.n", "!ValueError: Format specifier missing precision"' +
    ']',
    '[1234567, "x", "12d687"]',
    '[1234567, "\t", "!ValueError: Unknown format code ''\\x9'' for obj' +
    'ect of type ''int''"]',
    '[1234567, "0", "1234567"]',
    '[1234567, "z>-0x", "12d687"]',
    '[1234567, "0>zE", "1.234567E+06"]',
    '[1234567, "< z5_s", "!ValueError: Cannot specify ''_'' with ''s''.' +
    '"]',
    '[1234567, "*<#0.25o", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[1234567, "#020s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''int''"]',
    '[1234567, "*<-020,s", "!ValueError: Cannot specify '','' with ''s''' +
    '."]',
    '[1234567, "_=+5.F", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[1234567, " ,g", " 1.23457e+06"]',
    '[1234567, "=+20%", "+  123456700.000000%"]',
    '[1234567, "020n", "00000000000001234567"]',
    '[1234567, "g", "1.23457e+06"]',
    '[1234567, "<#05c", "!ValueError: Alternate form (#) not allowed wi' +
    'th integer format specifier ''c''"]',
    '[1234567, "_=1,_.0F", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[1234567, "-E", "1.234567E+06"]',
    '[1234567, "> z1%", " 123456700.000000%"]',
    '[1234567, ".3%", "123456700.000%"]',
    '[1234567, "=,,n", "!ValueError: Invalid format specifier ''=,,n'' ' +
    'for object of type ''int''"]',
    '[1234567, "\u4e2d^1.0n", "!ValueError: Precision not allowed in in' +
    'teger format specifier"]',
    '[1234567, "{<.X", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1234567, "20n", "             1234567"]',
    '[1234567, "^,_c", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, "_=-#012.1x", "!ValueError: Precision not allowed in int' +
    'eger format specifier"]',
    '[1234567, "12F", "1234567.000000"]',
    '[1234567, "0x", "12d687"]',
    '[1234567, "_=1x", "12d687"]',
    '[1234567, " 0e", " 1.234567e+06"]',
    '[1234567, "20,,G", "!ValueError: Invalid format specifier ''20,,G''' +
    ' for object of type ''int''"]',
    '[1234567, "+20.0''", "!ValueError: Unknown format code '''''' for ' +
    'object of type ''int''"]',
    '[1234567, ".n", "!ValueError: Format specifier missing precision"]',
    '[1234567, " 020", " 0000000000001234567"]',
    '[1234567, "", "1234567"]',
    '[1234567, "-20o", "             4553207"]',
    '[1234567, "=5%", "123456700.000000%"]',
    '[1234567, "*<.0%", "123456700%"]',
    '[1234567, "0.17n", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1234567, "{", "!ValueError: Unknown format code ''{'' for object ' +
    'of type ''int''"]',
    '[1234567, "-0", "1234567"]',
    '[1234567, "-z12E", "1.234567E+06"]',
    '[1234567, "==0e", "1.234567e+06"]',
    '[1234567, "==5b", "100101101011010000111"]',
    '[1234567, "<%", "123456700.000000%"]',
    '[1234567, "^1.1", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[1234567, "{<5G", "1.23457E+06"]',
    '[1234567, "_=012_,E", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[1234567, "+1%", "+123456700.000000%"]',
    '[1234567, "#,,.17b", "!ValueError: Invalid format specifier ''#,,.' +
    '17b'' for object of type ''int''"]',
    '[1234567, "\u4e2d^5.f", "!ValueError: Format specifier missing pre' +
    'cision"]',
    '[1234567, "*<#1__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '[1234567, "z> %", " 123456700.000000%"]',
    '[1234567, "12G", " 1.23457E+06"]',
    '[1234567, "z,_", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1234567, "z#20,_.25", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[1234567, "_=5.E", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[1234567, "20.25d", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[1234567, "01%", "123456700.000000%"]',
    '[1234567, "==.3d", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1234567, "+#b", "+0b100101101011010000111"]',
    '[1234567, ">#,,e", "!ValueError: Invalid format specifier ''>#,,e''' +
    ' for object of type ''int''"]',
    '[1234567, "z>n", "1234567"]',
    '[1234567, "#g", "1.23457e+06"]',
    '[1234567, " ,_.3b", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1234567, "#20.17", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[1234567, "12__E", "!ValueError: Invalid format specifier ''12__E''' +
    ' for object of type ''int''"]',
    '[1234567, "o", "4553207"]',
    '[1234567, "#12f", "1234567.000000"]',
    '[1234567, "\u4e2d^ z.17X", "!ValueError: Precision not allowed in ' +
    'integer format specifier"]',
    '[1234567, "^#{", "!ValueError: Unknown format code ''{'' for objec' +
    't of type ''int''"]',
    '[1234567, "#5c", "!ValueError: Alternate form (#) not allowed with' +
    ' integer format specifier ''c''"]',
    '[1234567, " z12X", "!ValueError: Negative zero coercion (z) not al' +
    'lowed in integer format specifier"]',
    '[1234567, "_,.0F", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-987654321, "{<z5.25", "!ValueError: Precision not allowed in int' +
    'eger format specifier"]',
    '[-987654321, ".0", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[-987654321, "z>12", "zz-987654321"]',
    '[-987654321, " q9", "!ValueError: Invalid format specifier '' q9''' +
    ' for object of type ''int''"]',
    '[-987654321, ",", "-987,654,321"]',
    '[-987654321, "_=g", "-9.87654e+08"]',
    '[-987654321, ",,.17c", "!ValueError: Invalid format specifier '',,' +
    '.17c'' for object of type ''int''"]',
    '[-987654321, "#0b", "-0b111010110111100110100010110001"]',
    '[-987654321, "<g", "-9.87654e+08"]',
    '[-987654321, "+z01E", "-9.876543E+08"]',
    '[-987654321, "#0,,.25", "!ValueError: Invalid format specifier ''#' +
    '0,,.25'' for object of type ''int''"]',
    '[-987654321, "<12n", "-987654321  "]',
    '[-987654321, "e", "-9.876543e+08"]',
    '[-987654321, "=z1_,.F", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-987654321, "X", "-3ADE68B1"]',
    '[-987654321, "F", "-987654321.000000"]',
    '[-987654321, "-zn", "!ValueError: Negative zero coercion (z) not a' +
    'llowed in integer format specifier"]',
    '[-987654321, "#05,_f", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-987654321, "b", "-111010110111100110100010110001"]',
    '[-987654321, " 0_,o", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-987654321, "-#.0X", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[-987654321, "20.25f", "-987654321.0000000000000000000000000"]',
    '[-987654321, ".17f", "-987654321.00000000000000000"]',
    '[-987654321, "z>-0.25b", "!ValueError: Precision not allowed in in' +
    'teger format specifier"]',
    '[-987654321, "{<,,.", "!ValueError: Invalid format specifier ''{<,' +
    ',.'' for object of type ''int''"]',
    '[-987654321, "20.c", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[-987654321, "0_\t", "!ValueError: Cannot specify ''_'' with ''\\x' +
    '9''."]',
    '[-987654321, "z>1s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''int''"]',
    '[-987654321, "n", "-987654321"]',
    '[-987654321, "5,e", "-9.876543e+08"]',
    '[-987654321, "*<-%", "-98765432100.000000%"]',
    '[-987654321, "^ #_G", "-9.87654E+08"]',
    '[-987654321, "\u4e2d^z12,n", "!ValueError: Cannot specify '','' wi' +
    'th ''n''."]',
    '[-987654321, "{<__.", "!ValueError: Invalid format specifier ''{<_' +
    '_.'' for object of type ''int''"]',
    '[-987654321, "> #5,_", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-987654321, "12F", "-987654321.000000"]',
    '[-987654321, "=1X", "-3ADE68B1"]',
    '[-987654321, " 20", "          -987654321"]',
    '[-987654321, "\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''int''"]',
    '[-987654321, "+#.0X", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[-987654321, "_=1n", "-987654321"]',
    '[-987654321, "<0o", "-7267464261"]',
    '[-987654321, ">__c", "!ValueError: Invalid format specifier ''>__c' +
    ''' for object of type ''int''"]',
    '[-987654321, "_=#5.17x", "!ValueError: Precision not allowed in in' +
    'teger format specifier"]',
    '[-987654321, "{<+z#.n", "!ValueError: Format specifier missing pre' +
    'cision"]',
    '[-987654321, "-1.0e", "-1e+09"]',
    '[-987654321, "5.1n", "!ValueError: Precision not allowed in intege' +
    'r format specifier"]',
    '[-987654321, "^__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '[-987654321, "_=-zX", "!ValueError: Negative zero coercion (z) not' +
    ' allowed in integer format specifier"]',
    '[-987654321, ".17%", "-98765432100.00000000000000000%"]',
    '[-987654321, "1d", "-987654321"]',
    '[-987654321, "0f", "-987654321.000000"]',
    '[-987654321, "n", "-987654321"]',
    '[-987654321, "#0E", "-9.876543E+08"]',
    '[-987654321, "==c", "!OverflowError: %c arg not in range(0x110000)' +
    '"]',
    '[-987654321, "020G", "-000000009.87654E+08"]',
    '[-987654321, "0F", "-987654321.000000"]',
    '[-987654321, "o", "-7267464261"]',
    '[-987654321, "==+20.17q9", "!ValueError: Invalid format specifier ' +
    '''==+20.17q9'' for object of type ''int''"]',
    '[-987654321, "=1.1d", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[-987654321, "__x", "!ValueError: Invalid format specifier ''__x''' +
    ' for object of type ''int''"]',
    '[-987654321, "==012x", "-===3ade68b1"]',
    '[-987654321, "*< o", "-7267464261"]',
    '[-987654321, "z020.3c", "!ValueError: Precision not allowed in int' +
    'eger format specifier"]',
    '[-987654321, "12c", "!OverflowError: %c arg not in range(0x110000)' +
    '"]',
    '[-987654321, "12F", "-987654321.000000"]',
    '[-987654321, "*<_,g", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-987654321, "{<#g", "-9.87654e+08"]',
    '[-987654321, "*<,_", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-987654321, "_=0g", "-9.87654e+08"]',
    '[-987654321, "12d", "  -987654321"]',
    '[-987654321, "_E", "-9.876543E+08"]',
    '[-987654321, ",X", "!ValueError: Cannot specify '','' with ''X''."' +
    ']',
    '[-987654321, "-#01.1c", "!ValueError: Precision not allowed in int' +
    'eger format specifier"]',
    '[-987654321, "z5d", "!ValueError: Negative zero coercion (z) not a' +
    'llowed in integer format specifier"]',
    '[-987654321, ".3n", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[-987654321, ">f", "-987654321.000000"]',
    '[-987654321, "+12b", "-111010110111100110100010110001"]',
    '[-987654321, "#0c", "!ValueError: Alternate form (#) not allowed w' +
    'ith integer format specifier ''c''"]',
    '[-987654321, "^5b", "-111010110111100110100010110001"]',
    '[-987654321, "-.0X", "!ValueError: Precision not allowed in intege' +
    'r format specifier"]',
    '[-987654321, "c", "!OverflowError: %c arg not in range(0x110000)"]',
    '[-987654321, "#.3s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''int''"]',
    '[-987654321, "_=-12_n", "!ValueError: Cannot specify ''_'' with ''' +
    'n''."]',
    '[-987654321, "#e", "-9.876543e+08"]',
    '[-987654321, "#01", "-987654321"]',
    '[-987654321, "#12x", " -0x3ade68b1"]',
    '[-987654321, "0,_", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-987654321, "==+1__b", "!ValueError: Invalid format specifier ''=' +
    '=+1__b'' for object of type ''int''"]',
    '[-987654321, "z_,.17X", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-987654321, "<+#s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''int''"]',
    '[-987654321, "<012.G", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[-987654321, "#0E", "-9.876543E+08"]',
    '[-987654321, "0G", "-9.87654E+08"]',
    '[-987654321, "5E", "-9.876543E+08"]',
    '[-987654321, "d", "-987654321"]',
    '[-987654321, " ,,.1", "!ValueError: Invalid format specifier '' ,,' +
    '.1'' for object of type ''int''"]',
    '[-987654321, ">d", "-987654321"]',
    '[-987654321, "+e", "-9.876543e+08"]',
    '[-987654321, "0>-01.17s", "!ValueError: Unknown format code ''s'' ' +
    'for object of type ''int''"]',
    '[-987654321, " z#", "!ValueError: Negative zero coercion (z) not a' +
    'llowed in integer format specifier"]',
    '[-987654321, "5b", "-111010110111100110100010110001"]',
    '[-987654321, "-5{", "!ValueError: Unknown format code ''{'' for ob' +
    'ject of type ''int''"]',
    '[-987654321, "+#,.1e", "-9.9e+08"]',
    '[-987654321, "0>-5,%", "-98,765,432,100.000000%"]',
    '[-987654321, ",", "-987,654,321"]',
    '[-987654321, "+z0.3F", "-987654321.000"]',
    '[-987654321, "01g", "-9.87654e+08"]',
    '[-987654321, ".3s", "!ValueError: Unknown format code ''s'' for ob' +
    'ject of type ''int''"]',
    '[-987654321, "*<12_,q9", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[-987654321, "1o", "-7267464261"]',
    '[-987654321, "", "-987654321"]',
    '[-987654321, "-20d", "          -987654321"]',
    '[-987654321, "5G", "-9.87654E+08"]',
    '[-987654321, "n", "-987654321"]',
    '[-987654321, "0", "-987654321"]',
    '[-987654321, "==z5.0b", "!ValueError: Precision not allowed in int' +
    'eger format specifier"]',
    '[-987654321, "==z5.1", "!ValueError: Precision not allowed in inte' +
    'ger format specifier"]',
    '[-987654321, "#,", "-987,654,321"]',
    '[-987654321, "z", "!ValueError: Negative zero coercion (z) not all' +
    'owed in integer format specifier"]',
    '[-987654321, "==012,,X", "!ValueError: Invalid format specifier ''' +
    '==012,,X'' for object of type ''int''"]',
    '[-987654321, "-0G", "-9.87654E+08"]',
    '[-987654321, ".{", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-987654321, "z>#X", "-0X3ADE68B1"]',
    '[-987654321, "1g", "-9.87654e+08"]',
    '[-987654321, " 5__f", "!ValueError: Invalid format specifier '' 5_' +
    '_f'' for object of type ''int''"]',
    '[-987654321, "x", "-3ade68b1"]',
    '[-987654321, "E", "-9.876543E+08"]',
    '[-987654321, "#0,_", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-987654321, "_,.d", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[10000000000000000000000000, ".17", "!ValueError: Precision not al' +
    'lowed in integer format specifier"]',
    '[10000000000000000000000000, "\u4e2d^-0.E", "!ValueError: Format s' +
    'pecifier missing precision"]',
    '[10000000000000000000000000, "\u4e2d^#012F", "10000000000000000905' +
    '969664.000000"]',
    '[10000000000000000000000000, "20.1E", "             1.0E+25"]',
    '[10000000000000000000000000, "z0__.0n", "!ValueError: Invalid form' +
    'at specifier ''z0__.0n'' for object of type ''int''"]',
    '[10000000000000000000000000, ">+01x", "+84595161401484a000000"]',
    '[10000000000000000000000000, "-20%", "1000000000000000150726508544' +
    '.000000%"]',
    '[10000000000000000000000000, "c", "!OverflowError: Python int too ' +
    'large to convert to C long"]',
    '[10000000000000000000000000, "<05s", "!ValueError: Unknown format ' +
    'code ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, ">,.25", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[10000000000000000000000000, "+#5.%", "!ValueError: Format specifi' +
    'er missing precision"]',
    '[10000000000000000000000000, "1s", "!ValueError: Unknown format co' +
    'de ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, "+1{", "!ValueError: Unknown format c' +
    'ode ''{'' for object of type ''int''"]',
    '[10000000000000000000000000, "d", "10000000000000000000000000"]',
    '[10000000000000000000000000, "{<-#x", "0x84595161401484a000000"]',
    '[10000000000000000000000000, "12.25{", "!ValueError: Unknown forma' +
    't code ''{'' for object of type ''int''"]',
    '[10000000000000000000000000, "0>+z020.17n", "!ValueError: Precisio' +
    'n not allowed in integer format specifier"]',
    '[10000000000000000000000000, "#", "10000000000000000000000000"]',
    '[10000000000000000000000000, "+g", "+1e+25"]',
    '[10000000000000000000000000, "*<,,E", "!ValueError: Invalid format' +
    ' specifier ''*<,,E'' for object of type ''int''"]',
    '[10000000000000000000000000, "_=-z0_.3F", "10_000_000_000_000_000_' +
    '905_969_664.000"]',
    '[10000000000000000000000000, "#12_", "10_000_000_000_000_000_000_0' +
    '00_000"]',
    '[10000000000000000000000000, "z5,_x", "!ValueError: Cannot specify' +
    ' both '','' and ''_''."]',
    '[10000000000000000000000000, "{< ,f", " 10,000,000,000,000,000,905' +
    ',969,664.000000"]',
    '[10000000000000000000000000, " 12F", " 10000000000000000905969664.' +
    '000000"]',
    '[10000000000000000000000000, "\u4e2d^d", "100000000000000000000000' +
    '00"]',
    '[10000000000000000000000000, "z0.17n", "!ValueError: Precision not' +
    ' allowed in integer format specifier"]',
    '[10000000000000000000000000, "=z012n", "!ValueError: Negative zero' +
    ' coercion (z) not allowed in integer format specifier"]',
    '[10000000000000000000000000, "{< #5X", " 0X84595161401484A000000"]',
    '[10000000000000000000000000, "0>z,_e", "!ValueError: Cannot specif' +
    'y both '','' and ''_''."]',
    '[10000000000000000000000000, "{<5", "10000000000000000000000000"]',
    '[10000000000000000000000000, "#12.25f", "1000000000000000090596966' +
    '4.0000000000000000000000000"]',
    '[10000000000000000000000000, "^-#5", "10000000000000000000000000"]',
    '[10000000000000000000000000, "^5.3o", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[10000000000000000000000000, "0.17c", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[10000000000000000000000000, "=#x", "0x84595161401484a000000"]',
    '[10000000000000000000000000, "*<#01", "10000000000000000000000000"' +
    ']',
    '[10000000000000000000000000, "\u4e2d^5.1d", "!ValueError: Precisio' +
    'n not allowed in integer format specifier"]',
    '[10000000000000000000000000, "1g", "1e+25"]',
    '[10000000000000000000000000, ">.1", "!ValueError: Precision not al' +
    'lowed in integer format specifier"]',
    '[10000000000000000000000000, "=05x", "84595161401484a000000"]',
    '[10000000000000000000000000, "+", "+10000000000000000000000000"]',
    '[10000000000000000000000000, "==%", "1000000000000000150726508544.' +
    '000000%"]',
    '[10000000000000000000000000, "s", "!ValueError: Unknown format cod' +
    'e ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, "*<", "10000000000000000000000000"]',
    '[10000000000000000000000000, "-1e", "1.000000e+25"]',
    '[10000000000000000000000000, "12''", "!ValueError: Unknown format ' +
    'code '''''' for object of type ''int''"]',
    '[10000000000000000000000000, ">5.0o", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[10000000000000000000000000, " 20r", "!ValueError: Unknown format ' +
    'code ''r'' for object of type ''int''"]',
    '[10000000000000000000000000, "^#5.1b", "!ValueError: Precision not' +
    ' allowed in integer format specifier"]',
    '[10000000000000000000000000, "c", "!OverflowError: Python int too ' +
    'large to convert to C long"]',
    '[10000000000000000000000000, "0%", "1000000000000000150726508544.0' +
    '00000%"]',
    '[10000000000000000000000000, "05.17g", "1.0000000000000001e+25"]',
    '[10000000000000000000000000, "z0", "!ValueError: Negative zero coe' +
    'rcion (z) not allowed in integer format specifier"]',
    '[10000000000000000000000000, ">-o", "4105452130240024411200000000"' +
    ']',
    '[10000000000000000000000000, "> #b", " 0b1000010001011001010100010' +
    '11000010100000000010100100001001010000000000000000000000000"]',
    '[10000000000000000000000000, "12F", "10000000000000000905969664.00' +
    '0000"]',
    '[10000000000000000000000000, " #020\u00e9", "!ValueError: Unknown ' +
    'format code ''\\xe9'' for object of type ''int''"]',
    '[10000000000000000000000000, " 1,,.3b", "!ValueError: Invalid form' +
    'at specifier '' 1,,.3b'' for object of type ''int''"]',
    '[10000000000000000000000000, "#5", "10000000000000000000000000"]',
    '[10000000000000000000000000, "+#.1q9", "!ValueError: Invalid forma' +
    't specifier ''+#.1q9'' for object of type ''int''"]',
    '[10000000000000000000000000, "e", "1.000000e+25"]',
    '[10000000000000000000000000, "_=20__.0n", "!ValueError: Invalid fo' +
    'rmat specifier ''_=20__.0n'' for object of type ''int''"]',
    '[10000000000000000000000000, "_=20", "10000000000000000000000000"]',
    '[10000000000000000000000000, "#20s", "!ValueError: Unknown format ' +
    'code ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, "\u4e2d^+0f", "+100000000000000009059' +
    '69664.000000"]',
    '[10000000000000000000000000, "\u4e2d^1X", "84595161401484A000000"]',
    '[10000000000000000000000000, "#12%", "1000000000000000150726508544' +
    '.000000%"]',
    '[10000000000000000000000000, "=12b", "1000010001011001010100010110' +
    '00010100000000010100100001001010000000000000000000000000"]',
    '[10000000000000000000000000, "\u4e2d^X", "84595161401484A000000"]',
    '[10000000000000000000000000, "=b", "100001000101100101010001011000' +
    '010100000000010100100001001010000000000000000000000000"]',
    '[10000000000000000000000000, " #5.17%", " 100000000000000015072650' +
    '8544.00000000000000000%"]',
    '[10000000000000000000000000, "<z#20s", "!ValueError: Unknown forma' +
    't code ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, "_g", "1e+25"]',
    '[10000000000000000000000000, "\u4e2d^05e", "1.000000e+25"]',
    '[10000000000000000000000000, "0__X", "!ValueError: Invalid format ' +
    'specifier ''0__X'' for object of type ''int''"]',
    '[10000000000000000000000000, "20,,.0%", "!ValueError: Invalid form' +
    'at specifier ''20,,.0%'' for object of type ''int''"]',
    '[10000000000000000000000000, "==f", "10000000000000000905969664.00' +
    '0000"]',
    '[10000000000000000000000000, "#0", "10000000000000000000000000"]',
    '[10000000000000000000000000, "0F", "10000000000000000905969664.000' +
    '000"]',
    '[10000000000000000000000000, "^5G", "1E+25"]',
    '[10000000000000000000000000, "+", "+10000000000000000000000000"]',
    '[10000000000000000000000000, "^1__.0x", "!ValueError: Invalid form' +
    'at specifier ''^1__.0x'' for object of type ''int''"]',
    '[10000000000000000000000000, "*<#1.25d", "!ValueError: Precision n' +
    'ot allowed in integer format specifier"]',
    '[10000000000000000000000000, "<", "10000000000000000000000000"]',
    '[10000000000000000000000000, "F", "10000000000000000905969664.0000' +
    '00"]',
    '[10000000000000000000000000, "<-#12,,o", "!ValueError: Invalid for' +
    'mat specifier ''<-#12,,o'' for object of type ''int''"]',
    '[10000000000000000000000000, "#0s", "!ValueError: Unknown format c' +
    'ode ''s'' for object of type ''int''"]',
    '[10000000000000000000000000, ">020__.f", "!ValueError: Invalid for' +
    'mat specifier ''>020__.f'' for object of type ''int''"]',
    '[10000000000000000000000000, "-#12_,s", "!ValueError: Cannot speci' +
    'fy both '','' and ''_''."]',
    '[10000000000000000000000000, ".c", "!ValueError: Format specifier ' +
    'missing precision"]',
    '[10000000000000000000000000, "^_,b", "!ValueError: Cannot specify ' +
    'both '','' and ''_''."]',
    '[10000000000000000000000000, "> 20_.17F", " 10_000_000_000_000_000' +
    '_905_969_664.00000000000000000"]',
    '[10000000000000000000000000, " 05__.g", "!ValueError: Invalid form' +
    'at specifier '' 05__.g'' for object of type ''int''"]',
    '[10000000000000000000000000, "E", "1.000000E+25"]',
    '[10000000000000000000000000, "#0_.17s", "!ValueError: Cannot speci' +
    'fy ''_'' with ''s''."]',
    '[10000000000000000000000000, "0>0x", "84595161401484a000000"]',
    '[10000000000000000000000000, "0>20X", "84595161401484A000000"]',
    '[10000000000000000000000000, "e", "1.000000e+25"]',
    '[10000000000000000000000000, "0.25f", "10000000000000000905969664.' +
    '0000000000000000000000000"]',
    '[10000000000000000000000000, "_=-01_,.1c", "!ValueError: Cannot sp' +
    'ecify both '','' and ''_''."]',
    '[10000000000000000000000000, "z05o", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[10000000000000000000000000, "z20x", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[10000000000000000000000000, "1.b", "!ValueError: Format specifier' +
    ' missing precision"]',
    '[10000000000000000000000000, "E", "1.000000E+25"]',
    '[10000000000000000000000000, "z>n", "10000000000000000000000000"]',
    '[10000000000000000000000000, "{<-#12.0F", "10000000000000000905969' +
    '664."]',
    '[10000000000000000000000000, "#20b", "0b10000100010110010101000101' +
    '1000010100000000010100100001001010000000000000000000000000"]',
    '[10000000000000000000000000, "+0__f", "!ValueError: Invalid format' +
    ' specifier ''+0__f'' for object of type ''int''"]',
    '[10000000000000000000000000, ".o", "!ValueError: Format specifier ' +
    'missing precision"]',
    '[10000000000000000000000000, "*<o", "4105452130240024411200000000"' +
    ']',
    '[10000000000000000000000000, "12.25f", "10000000000000000905969664' +
    '.0000000000000000000000000"]',
    '[10000000000000000000000000, "020X", "84595161401484A000000"]',
    '[10000000000000000000000000, "==,,f", "!ValueError: Invalid format' +
    ' specifier ''==,,f'' for object of type ''int''"]',
    '[10000000000000000000000000, " 05%", " 100000000000000015072650854' +
    '4.000000%"]',
    '[10000000000000000000000000, "=#G", "1.00000E+25"]',
    '[10000000000000000000000000, "z>020,_.0b", "!ValueError: Cannot sp' +
    'ecify both '','' and ''_''."]',
    '[10000000000000000000000000, "z>-1,", "10,000,000,000,000,000,000,' +
    '000,000"]',
    '[10000000000000000000000000, "z>-012.1d", "!ValueError: Precision ' +
    'not allowed in integer format specifier"]',
    '[10000000000000000000000000, "o", "4105452130240024411200000000"]',
    '[10000000000000000000000000, "#0.1X", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[10000000000000000000000000, "\u4e2d^+1F", "+100000000000000009059' +
    '69664.000000"]',
    '[10000000000000000000000000, "=#20,,G", "!ValueError: Invalid form' +
    'at specifier ''=#20,,G'' for object of type ''int''"]',
    '[10000000000000000000000000, "^#5_,F", "!ValueError: Cannot specif' +
    'y both '','' and ''_''."]',
    '[10000000000000000000000000, "_=12n", "10000000000000000000000000"' +
    ']',
    '[10000000000000000000000000, ">+#12.1%", "+10000000000000001507265' +
    '08544.0%"]',
    '[10000000000000000000000000, "0_.%", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[10000000000000000000000000, "0x", "84595161401484a000000"]',
    '[10000000000000000000000000, "5_,G", "!ValueError: Cannot specify ' +
    'both '','' and ''_''."]',
    '[10000000000000000000000000, "20.25d", "!ValueError: Precision not' +
    ' allowed in integer format specifier"]',
    '[-1208925819614629174706176, "\u4e2d^#c", "!ValueError: Alternate ' +
    'form (#) not allowed with integer format specifier ''c''"]',
    '[-1208925819614629174706176, "s", "!ValueError: Unknown format cod' +
    'e ''s'' for object of type ''int''"]',
    '[-1208925819614629174706176, "#f", "-1208925819614629174706176.000' +
    '000"]',
    '[-1208925819614629174706176, "=-_E", "-1.208926E+24"]',
    '[-1208925819614629174706176, "z_,.25X", "!ValueError: Cannot speci' +
    'fy both '','' and ''_''."]',
    '[-1208925819614629174706176, "#020G", "-000000001.20893E+24"]',
    '[-1208925819614629174706176, " 0__.3%", "!ValueError: Invalid form' +
    'at specifier '' 0__.3%'' for object of type ''int''"]',
    '[-1208925819614629174706176, "=12n", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "+b", "-10000000000000000000000000000' +
    '0000000000000000000000000000000000000000000000000000"]',
    '[-1208925819614629174706176, "20.b", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "_=.b", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "012", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, ">#12", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "\u4e2d^20,_.1o", "!ValueError: Canno' +
    't specify both '','' and ''_''."]',
    '[-1208925819614629174706176, "*<#12.17o", "!ValueError: Precision ' +
    'not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "-z20.25g", "-12089258196146291747061' +
    '76"]',
    '[-1208925819614629174706176, "#%", "-120892581961462917470617600.0' +
    '00000%"]',
    '[-1208925819614629174706176, "_=#5g", "-1.20893e+24"]',
    '[-1208925819614629174706176, "", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, ">#0_.25x", "!ValueError: Precision n' +
    'ot allowed in integer format specifier"]',
    '[-1208925819614629174706176, " 1d", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "*<12.n", "!ValueError: Format specif' +
    'ier missing precision"]',
    '[-1208925819614629174706176, "0>.0G", "-1E+24"]',
    '[-1208925819614629174706176, ",o", "!ValueError: Cannot specify ''' +
    ','' with ''o''."]',
    '[-1208925819614629174706176, "\u4e2d^#1.1s", "!ValueError: Unknown' +
    ' format code ''s'' for object of type ''int''"]',
    '[-1208925819614629174706176, "<020,,G", "!ValueError: Invalid form' +
    'at specifier ''<020,,G'' for object of type ''int''"]',
    '[-1208925819614629174706176, "z>5f", "-1208925819614629174706176.0' +
    '00000"]',
    '[-1208925819614629174706176, "1", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, ",,b", "!ValueError: Invalid format s' +
    'pecifier '',,b'' for object of type ''int''"]',
    '[-1208925819614629174706176, "#0X", "-0X100000000000000000000"]',
    '[-1208925819614629174706176, ".3e", "-1.209e+24"]',
    '[-1208925819614629174706176, "{<z012.3d", "!ValueError: Precision ' +
    'not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "z1g", "-1.20893e+24"]',
    '[-1208925819614629174706176, " F", "-1208925819614629174706176.000' +
    '000"]',
    '[-1208925819614629174706176, "^.1x", "!ValueError: Precision not a' +
    'llowed in integer format specifier"]',
    '[-1208925819614629174706176, "{<+,_.17", "!ValueError: Cannot spec' +
    'ify both '','' and ''_''."]',
    '[-1208925819614629174706176, "+", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "\u4e2d^0", "-12089258196146291747061' +
    '76"]',
    '[-1208925819614629174706176, "__.17G", "!ValueError: Invalid forma' +
    't specifier ''__.17G'' for object of type ''int''"]',
    '[-1208925819614629174706176, "#12b", "-0b1000000000000000000000000' +
    '00000000000000000000000000000000000000000000000000000000"]',
    '[-1208925819614629174706176, "#b", "-0b100000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000"]',
    '[-1208925819614629174706176, "-5__e", "!ValueError: Invalid format' +
    ' specifier ''-5__e'' for object of type ''int''"]',
    '[-1208925819614629174706176, "", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, " .1n", "!ValueError: Precision not a' +
    'llowed in integer format specifier"]',
    '[-1208925819614629174706176, " 12.", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "*<012d", "-1208925819614629174706176' +
    '"]',
    '[-1208925819614629174706176, "12.G", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "*<#12", "-1208925819614629174706176"' +
    ']',
    '[-1208925819614629174706176, "=5d", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "+z_", "!ValueError: Negative zero co' +
    'ercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, " 0,_E", "!ValueError: Cannot specify' +
    ' both '','' and ''_''."]',
    '[-1208925819614629174706176, "{<020c", "!OverflowError: Python int' +
    ' too large to convert to C long"]',
    '[-1208925819614629174706176, "05.0F", "-1208925819614629174706176"' +
    ']',
    '[-1208925819614629174706176, "<020_b", "-1_0000_0000_0000_0000_000' +
    '0_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000' +
    '_0000_0000"]',
    '[-1208925819614629174706176, " #,g", "-1.20893e+24"]',
    '[-1208925819614629174706176, "", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "_=x", "-100000000000000000000"]',
    '[-1208925819614629174706176, "*<-z_,.17r", "!ValueError: Cannot sp' +
    'ecify both '','' and ''_''."]',
    '[-1208925819614629174706176, " z0,X", "!ValueError: Cannot specify' +
    ' '','' with ''X''."]',
    '[-1208925819614629174706176, "{<12,,.1X", "!ValueError: Invalid fo' +
    'rmat specifier ''{<12,,.1X'' for object of type ''int''"]',
    '[-1208925819614629174706176, "#.3n", "!ValueError: Precision not a' +
    'llowed in integer format specifier"]',
    '[-1208925819614629174706176, "=020c", "!OverflowError: Python int ' +
    'too large to convert to C long"]',
    '[-1208925819614629174706176, "==1.25g", "-120892581961462917470617' +
    '6"]',
    '[-1208925819614629174706176, "#E", "-1.208926E+24"]',
    '[-1208925819614629174706176, "z> 12__X", "!ValueError: Invalid for' +
    'mat specifier ''z> 12__X'' for object of type ''int''"]',
    '[-1208925819614629174706176, " #5b", "-0b1000000000000000000000000' +
    '00000000000000000000000000000000000000000000000000000000"]',
    '[-1208925819614629174706176, "-05.0X", "!ValueError: Precision not' +
    ' allowed in integer format specifier"]',
    '[-1208925819614629174706176, " z05%", "-12089258196146291747061760' +
    '0.000000%"]',
    '[-1208925819614629174706176, "<", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "#5__.0s", "!ValueError: Invalid form' +
    'at specifier ''#5__.0s'' for object of type ''int''"]',
    '[-1208925819614629174706176, "z020", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "<0", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "\u4e2d^12,,.17o", "!ValueError: Inva' +
    'lid format specifier ''\u4e2d^12,,.17o'' for object of type ''int''' +
    '"]',
    '[-1208925819614629174706176, "0>ze", "-1.208926e+24"]',
    '[-1208925819614629174706176, "0>-d", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "=e", "-1.208926e+24"]',
    '[-1208925819614629174706176, "_=.0s", "!ValueError: Unknown format' +
    ' code ''s'' for object of type ''int''"]',
    '[-1208925819614629174706176, "z012.0d", "!ValueError: Precision no' +
    't allowed in integer format specifier"]',
    '[-1208925819614629174706176, "z>#g", "-1.20893e+24"]',
    '[-1208925819614629174706176, "_=-z.1b", "!ValueError: Precision no' +
    't allowed in integer format specifier"]',
    '[-1208925819614629174706176, "==-#12x", "-0x100000000000000000000"' +
    ']',
    '[-1208925819614629174706176, "*<x", "-100000000000000000000"]',
    '[-1208925819614629174706176, "20.25E", "-1.20892581961462917470617' +
    '60E+24"]',
    '[-1208925819614629174706176, "{<.c", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "01b", "-1000000000000000000000000000' +
    '00000000000000000000000000000000000000000000000000000"]',
    '[-1208925819614629174706176, "{<#.0o", "!ValueError: Precision not' +
    ' allowed in integer format specifier"]',
    '[-1208925819614629174706176, "5_,F", "!ValueError: Cannot specify ' +
    'both '','' and ''_''."]',
    '[-1208925819614629174706176, "-1,_x", "!ValueError: Cannot specify' +
    ' both '','' and ''_''."]',
    '[-1208925819614629174706176, "z#0X", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "z12c", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "-z_.0", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[-1208925819614629174706176, "-%", "-120892581961462917470617600.0' +
    '00000%"]',
    '[-1208925819614629174706176, "z>,n", "!ValueError: Cannot specify ' +
    ''','' with ''n''."]',
    '[-1208925819614629174706176, "{<020,_.3f", "!ValueError: Cannot sp' +
    'ecify both '','' and ''_''."]',
    '[-1208925819614629174706176, "\u4e2d^0.17X", "!ValueError: Precisi' +
    'on not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "*<-20_,X", "!ValueError: Cannot spec' +
    'ify both '','' and ''_''."]',
    '[-1208925819614629174706176, "''", "!ValueError: Unknown format co' +
    'de '''''' for object of type ''int''"]',
    '[-1208925819614629174706176, ",_E", "!ValueError: Cannot specify b' +
    'oth '','' and ''_''."]',
    '[-1208925819614629174706176, "20.1e", "            -1.2e+24"]',
    '[-1208925819614629174706176, "==-20", "-1208925819614629174706176"' +
    ']',
    '[-1208925819614629174706176, "^-5e", "-1.208926e+24"]',
    '[-1208925819614629174706176, "e", "-1.208926e+24"]',
    '[-1208925819614629174706176, " z#01c", "!ValueError: Negative zero' +
    ' coercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "20X", "-100000000000000000000"]',
    '[-1208925819614629174706176, "", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "d", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "\u4e2d^012f", "-12089258196146291747' +
    '06176.000000"]',
    '[-1208925819614629174706176, "=5.0X", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[-1208925819614629174706176, "0,,x", "!ValueError: Invalid format ' +
    'specifier ''0,,x'' for object of type ''int''"]',
    '[-1208925819614629174706176, "#5.b", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "__.b", "!ValueError: Invalid format ' +
    'specifier ''__.b'' for object of type ''int''"]',
    '[-1208925819614629174706176, ">#01.e", "!ValueError: Format specif' +
    'ier missing precision"]',
    '[-1208925819614629174706176, "*< 0.0''", "!ValueError: Unknown for' +
    'mat code '''''' for object of type ''int''"]',
    '[-1208925819614629174706176, "5.3c", "!ValueError: Precision not a' +
    'llowed in integer format specifier"]',
    '[-1208925819614629174706176, "0.25n", "!ValueError: Precision not ' +
    'allowed in integer format specifier"]',
    '[-1208925819614629174706176, "#0.E", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, "\u4e2d^z#5.G", "!ValueError: Format ' +
    'specifier missing precision"]',
    '[-1208925819614629174706176, "\u4e2d^n", "-12089258196146291747061' +
    '76"]',
    '[-1208925819614629174706176, " 05.3F", "-1208925819614629174706176' +
    '.000"]',
    '[-1208925819614629174706176, "0>_,%", "!ValueError: Cannot specify' +
    ' both '','' and ''_''."]',
    '[-1208925819614629174706176, "-z#X", "!ValueError: Negative zero c' +
    'oercion (z) not allowed in integer format specifier"]',
    '[-1208925819614629174706176, "<-5,,.0E", "!ValueError: Invalid for' +
    'mat specifier ''<-5,,.0E'' for object of type ''int''"]',
    '[-1208925819614629174706176, "1d", "-1208925819614629174706176"]',
    '[-1208925819614629174706176, "*<1_,e", "!ValueError: Cannot specif' +
    'y both '','' and ''_''."]',
    '[-1208925819614629174706176, "0>-020c", "!ValueError: Sign not all' +
    'owed with integer format specifier ''c''"]',
    '[-1208925819614629174706176, "12.%", "!ValueError: Format specifie' +
    'r missing precision"]',
    '[-1208925819614629174706176, " #0.1E", "-1.2E+24"]',
    '[-1208925819614629174706176, "E", "-1.208926E+24"]',
    '[-1208925819614629174706176, "-#.0F", "-1208925819614629174706176.' +
    '"]',
    '[-1208925819614629174706176, "+20b", "-100000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000"]',
    '[0.0, "1c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[0.0, "+,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.0, "#0f", "0.000000"]',
    '[0.0, "z>+1g", "+0"]',
    '[0.0, "{<.17o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[0.0, "f", "0.000000"]',
    '[0.0, "5\t", "!ValueError: Unknown format code ''\\x9'' for object' +
    ' of type ''float''"]',
    '[0.0, "0.\u00e9", "!ValueError: Format specifier missing precision' +
    '"]',
    '[0.0, "z>5.3g", "zzzz0"]',
    '[0.0, "_=+z20G", "+__________________0"]',
    '[0.0, "0,.3g", "0"]',
    '[0.0, "n", "0"]',
    '[0.0, "-%", "0.000000%"]',
    '[0.0, "5.3s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[0.0, "01", "0.0"]',
    '[0.0, "=-,,.0%", "!ValueError: Invalid format specifier ''=-,,.0%''' +
    ' for object of type ''float''"]',
    '[0.0, "z,_e", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.0, "01.25", "0.0"]',
    '[0.0, "#1,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.0, "#5x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[0.0, "1n", "0"]',
    '[0.0, "^e", "0.000000e+00"]',
    '[0.0, "{<#0G", "0.00000"]',
    '[0.0, "z5,e", "0.000000e+00"]',
    '[0.0, "==1", "0.0"]',
    '[0.0, "*<e", "0.000000e+00"]',
    '[0.0, ",,f", "!ValueError: Invalid format specifier '',,f'' for ob' +
    'ject of type ''float''"]',
    '[0.0, " zX", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[0.0, " 05d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[0.0, "20_,", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.0, "\u4e2d^+s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''float''"]',
    '[0.0, "+b", "!ValueError: Unknown format code ''b'' for object of ' +
    'type ''float''"]',
    '[0.0, " #020.1e", " 0000000000000.0e+00"]',
    '[0.0, "1.0s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[0.0, "__dd", "!ValueError: Invalid format specifier ''__dd'' for ' +
    'object of type ''float''"]',
    '[0.0, "0>e", "0.000000e+00"]',
    '[0.0, "0n", "0"]',
    '[0.0, "05.0b", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[0.0, "z>-#0.25", "0.000000000000000000000000"]',
    '[0.0, "*<,,G", "!ValueError: Invalid format specifier ''*<,,G'' fo' +
    'r object of type ''float''"]',
    '[0.0, "*<1.1dd", "!ValueError: Invalid format specifier ''*<1.1dd''' +
    ' for object of type ''float''"]',
    '[0.0, ">#0.17", "0.0000000000000000"]',
    '[0.0, "-20.x", "!ValueError: Format specifier missing precision"]',
    '[0.0, "^+0", "+0.0"]',
    '[0.0, "5.0G", "    0"]',
    '[0.0, "^5", " 0.0 "]',
    '[0.0, "{<+1c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''float''"]',
    '[0.0, " z#0q9", "!ValueError: Invalid format specifier '' z#0q9'' ' +
    'for object of type ''float''"]',
    '[0.0, "\u4e2d^#5,o", "!ValueError: Cannot specify '','' with ''o''' +
    '."]',
    '[0.0, "+,,s", "!ValueError: Invalid format specifier ''+,,s'' for ' +
    'object of type ''float''"]',
    '[0.0, " c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[0.0, "\u4e2d^__s", "!ValueError: Invalid format specifier ''\u4e2' +
    'd^__s'' for object of type ''float''"]',
    '[0.0, "1e", "0.000000e+00"]',
    '[0.0, "z12g", "           0"]',
    '[0.0, "^+c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[0.0, "{<z20_.0e", "0e+00{{{{{{{{{{{{{{{"]',
    '[0.0, "z>20G", "zzzzzzzzzzzzzzzzzzz0"]',
    '[0.0, "+%", "+0.000000%"]',
    '[0.0, "==+F", "+0.000000"]',
    '[0.0, "+z5F", "+0.000000"]',
    '[0.0, "_,", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.0, "#.e", "!ValueError: Format specifier missing precision"]',
    '[0.0, "0> 1x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[0.0, "020__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[0.0, "{<g", "0"]',
    '[0.0, "z_.17c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[0.0, "12,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[0.0, "*<0,x", "!ValueError: Cannot specify '','' with ''x''."]',
    '[0.0, "*<f", "0.000000"]',
    '[0.0, "= #01c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[0.0, "-#1.25f", "0.0000000000000000000000000"]',
    '[0.0, "+12,.0", "      +0e+00"]',
    '[0.0, "-.0b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.0, ">z12f", "    0.000000"]',
    '[0.0, "20,_c", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0.0, "+", "+0.0"]',
    '[0.0, " 1.1X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[0.0, "#E", "0.000000E+00"]',
    '[0.0, "05x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[0.0, "z> 1.3x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[0.0, "x", "!ValueError: Unknown format code ''x'' for object of t' +
    'ype ''float''"]',
    '[0.0, "0.0s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[0.0, "^-d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[0.0, "\u4e2d^-12g", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d0\u4e2d\u4e2d\' +
    'u4e2d\u4e2d\u4e2d\u4e2d"]',
    '[0.0, " 0", " 0.0"]',
    '[0.0, "{<20F", "0.000000{{{{{{{{{{{{"]',
    '[0.0, "{<+020b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[0.0, "==+z#0_,X", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[0.0, "#020G", "00000000000000.00000"]',
    '[0.0, "12r", "!ValueError: Unknown format code ''r'' for object of' +
    ' type ''float''"]',
    '[0.0, ">+#20.0d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[0.0, "01,_q9", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[0.0, "*<5d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[0.0, "<01.3f", "0.000"]',
    '[0.0, ".17f", "0.00000000000000000"]',
    '[0.0, "*<+#5s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[0.0, "_=#n", "0.00000"]',
    '[0.0, "#5,", "  0.0"]',
    '[0.0, "^z0.0b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[0.0, "^020s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[0.0, "01s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[0.0, "#1g", "0.00000"]',
    '[0.0, "01", "0.0"]',
    '[0.0, "#0,_.f", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[0.0, "01_.3", "0.0"]',
    '[0.0, "o", "!ValueError: Unknown format code ''o'' for object of t' +
    'ype ''float''"]',
    '[0.0, " 1X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[0.0, ",_.q9", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0.0, ".1", "0e+00"]',
    '[0.0, "s", "!ValueError: Unknown format code ''s'' for object of t' +
    'ype ''float''"]',
    '[0.0, " 1.17''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''float''"]',
    '[0.0, "*<#12__s", "!ValueError: Invalid format specifier ''*<#12__' +
    's'' for object of type ''float''"]',
    '[0.0, "20__.1c", "!ValueError: Invalid format specifier ''20__.1c''' +
    ' for object of type ''float''"]',
    '[0.0, "d", "!ValueError: Unknown format code ''d'' for object of t' +
    'ype ''float''"]',
    '[0.0, "01n", "0"]',
    '[0.0, " 20e", "        0.000000e+00"]',
    '[0.0, "20s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[0.0, "<+#G", "+0.00000"]',
    '[0.0, "_=-5", "__0.0"]',
    '[0.0, "-s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''float''"]',
    '[0.0, "z>_G", "0"]',
    '[0.0, "_=s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[0.0, "z#5_e", "0.000000e+00"]',
    '[0.0, ">0b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[0.0, "_=.17", "0.0"]',
    '[0.0, "z01o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''float''"]',
    '[0.0, " 0.1r", "!ValueError: Unknown format code ''r'' for object ' +
    'of type ''float''"]',
    '[0.0, "#__g", "!ValueError: Invalid format specifier ''#__g'' for ' +
    'object of type ''float''"]',
    '[0.0, "{<", "0.0"]',
    '[0.0, "#5g", "0.00000"]',
    '[-0.0, "+05n", "-0000"]',
    '[-0.0, "_=x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[-0.0, "#20_", "                -0.0"]',
    '[-0.0, ".25F", "-0.0000000000000000000000000"]',
    '[-0.0, "12b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-0.0, "", "-0.0"]',
    '[-0.0, " e", "-0.000000e+00"]',
    '[-0.0, "0.3g", "-0"]',
    '[-0.0, "== ", "-0.0"]',
    '[-0.0, " 05_c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[-0.0, "0> #12__c", "!ValueError: Invalid format specifier ''0> #1' +
    '2__c'' for object of type ''float''"]',
    '[-0.0, "*<0d", "!ValueError: Unknown format code ''d'' for object ' +
    'of type ''float''"]',
    '[-0.0, "==g", "-0"]',
    '[-0.0, "12,g", "          -0"]',
    '[-0.0, ">#.0", "-0.e+00"]',
    '[-0.0, "_=-z1o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[-0.0, "-0_,d", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-0.0, "+z#0,G", "+0.00000"]',
    '[-0.0, "z>+", "-0.0"]',
    '[-0.0, "= ", "-0.0"]',
    '[-0.0, ",_d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[-0.0, "= 0f", "-0.000000"]',
    '[-0.0, " 12", "        -0.0"]',
    '[-0.0, "#c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[-0.0, "\u4e2d^020e", "\u4e2d\u4e2d\u4e2d-0.000000e+00\u4e2d\u4e2d' +
    '\u4e2d\u4e2d"]',
    '[-0.0, "-020b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.0, "\u4e2d^#0.X", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[-0.0, "#s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[-0.0, "*< F", "-0.000000"]',
    '[-0.0, "5__f", "!ValueError: Invalid format specifier ''5__f'' for' +
    ' object of type ''float''"]',
    '[-0.0, "#12__.s", "!ValueError: Invalid format specifier ''#12__.s' +
    ''' for object of type ''float''"]',
    '[-0.0, "#.0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-0.0, "==s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[-0.0, " #01n", "-0.00000"]',
    '[-0.0, "^z5.0g", "  0  "]',
    '[-0.0, " c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[-0.0, "+n", "-0"]',
    '[-0.0, "1.3X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[-0.0, "5.25F", "-0.0000000000000000000000000"]',
    '[-0.0, "\u4e2d^__o", "!ValueError: Invalid format specifier ''\u4e' +
    '2d^__o'' for object of type ''float''"]',
    '[-0.0, "-0,,.1d", "!ValueError: Invalid format specifier ''-0,,.1d' +
    ''' for object of type ''float''"]',
    '[-0.0, "05,.3E", "-0.000E+00"]',
    '[-0.0, " z0_.3o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-0.0, "e", "-0.000000e+00"]',
    '[-0.0, "+20", "                -0.0"]',
    '[-0.0, "05.25d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-0.0, "==0x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[-0.0, "-z12dd", "!ValueError: Invalid format specifier ''-z12dd''' +
    ' for object of type ''float''"]',
    '[-0.0, ">+5", " -0.0"]',
    '[-0.0, ".17s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-0.0, "+.1s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-0.0, "-1.1", "-0e+00"]',
    '[-0.0, "", "-0.0"]',
    '[-0.0, "f", "-0.000000"]',
    '[-0.0, "+d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[-0.0, "0>5%", "-0.000000%"]',
    '[-0.0, ">#1.17n", "-0.0000000000000000"]',
    '[-0.0, "<12F", "-0.000000   "]',
    '[-0.0, "012%", "-000.000000%"]',
    '[-0.0, "01", "-0.0"]',
    '[-0.0, "c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[-0.0, ".25q9", "!ValueError: Invalid format specifier ''.25q9'' f' +
    'or object of type ''float''"]',
    '[-0.0, ">+,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-0.0, "01.1c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.0, "^ z1.0", " 0e+00"]',
    '[-0.0, "#5d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[-0.0, "-012E", "-0.000000E+00"]',
    '[-0.0, "^-1c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''float''"]',
    '[-0.0, "_=z1b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.0, "-12", "        -0.0"]',
    '[-0.0, "-1,F", "-0.000000"]',
    '[-0.0, "#G", "-0.00000"]',
    '[-0.0, "^+z12g", "     +0     "]',
    '[-0.0, "z>zs", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-0.0, "1.f", "!ValueError: Format specifier missing precision"]',
    '[-0.0, "20.0n", "                  -0"]',
    '[-0.0, "0X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[-0.0, "d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''float''"]',
    '[-0.0, "\u4e2d^ 0_s", "!ValueError: Cannot specify ''_'' with ''s''' +
    '."]',
    '[-0.0, "<-01b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.0, "-12,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[-0.0, "^5b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-0.0, "+#5%", "-0.000000%"]',
    '[-0.0, "=#12.0o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-0.0, "5.3e", "-0.000e+00"]',
    '[-0.0, "__g", "!ValueError: Invalid format specifier ''__g'' for o' +
    'bject of type ''float''"]',
    '[-0.0, "== .0s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[-0.0, "+5_,n", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-0.0, "12c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[-0.0, "12.0", "      -0e+00"]',
    '[-0.0, "z>012G", "zzzzzzzzzz-0"]',
    '[-0.0, "0>#o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-0.0, "^E", "-0.000000E+00"]',
    '[-0.0, "X", "!ValueError: Unknown format code ''X'' for object of ' +
    'type ''float''"]',
    '[-0.0, "0.17o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[-0.0, "0c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[-0.0, "1,,n", "!ValueError: Invalid format specifier ''1,,n'' for' +
    ' object of type ''float''"]',
    '[-0.0, "01%", "-0.000000%"]',
    '[-0.0, ".0n", "-0"]',
    '[-0.0, "=12.25X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-0.0, "20E", "       -0.000000E+00"]',
    '[-0.0, " z,,.3F", "!ValueError: Invalid format specifier '' z,,.3F' +
    ''' for object of type ''float''"]',
    '[-0.0, "\t", "!ValueError: Unknown format code ''\\x9'' for object' +
    ' of type ''float''"]',
    '[-0.0, "-#1__b", "!ValueError: Invalid format specifier ''-#1__b''' +
    ' for object of type ''float''"]',
    '[-0.0, "=%", "-0.000000%"]',
    '[-0.0, "-z12n", "           0"]',
    '[-0.0, "-5f", "-0.000000"]',
    '[-0.0, "1g", "-0"]',
    '[-0.0, "*<0,,o", "!ValueError: Invalid format specifier ''*<0,,o''' +
    ' for object of type ''float''"]',
    '[-0.0, "z,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-0.0, ">1n", "-0"]',
    '[-0.0, "*<20f", "-0.000000***********"]',
    '[-0.0, "1.3", "-0.0"]',
    '[-0.0, "-d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[-0.0, "-X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[-0.0, "^z#.o", "!ValueError: Format specifier missing precision"]',
    '[-0.0, "0.17c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.0, "5n", "   -0"]',
    '[-0.0, "{<z5_,%", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.0, "12x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[-0.0, "#0.0o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[-0.0, "1s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[-0.0, "+c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[-0.0, "+020,g", "-000,000,000,000,000"]',
    '[-0.0, "#.25X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[-0.0, "-#.3n", "-0.00"]',
    '[-0.0, "\u4e2d^5,.c", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[-0.0, "+20.25e", "-0.0000000000000000000000000e+00"]',
    '[-0.0, "X", "!ValueError: Unknown format code ''X'' for object of ' +
    'type ''float''"]',
    '[-0.0, "_%", "-0.000000%"]',
    '[1.5, "z12s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[1.5, "#20_,F", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[1.5, "-#12.3s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[1.5, "0e", "1.500000e+00"]',
    '[1.5, ">020", "000000000000000001.5"]',
    '[1.5, "5f", "1.500000"]',
    '[1.5, "20.0F", "                   2"]',
    '[1.5, "5.0f", "    2"]',
    '[1.5, "z>+.25E", "+1.5000000000000000000000000E+00"]',
    '[1.5, "-1o", "!ValueError: Unknown format code ''o'' for object of' +
    ' type ''float''"]',
    '[1.5, "<20,_F", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[1.5, "z>ze", "1.500000e+00"]',
    '[1.5, "z,_.3", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[1.5, "c", "!ValueError: Unknown format code ''c'' for object of t' +
    'ype ''float''"]',
    '[1.5, "_=_F", "1.500000"]',
    '[1.5, "0\t", "!ValueError: Unknown format code ''\\x9'' for object' +
    ' of type ''float''"]',
    '[1.5, "_=.3X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[1.5, "1.x", "!ValueError: Format specifier missing precision"]',
    '[1.5, "+20c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[1.5, "^+0,E", "+1.500000E+00"]',
    '[1.5, "{<f", "1.500000"]',
    '[1.5, "=c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[1.5, " #20.25d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[1.5, "_=.3n", "1.5"]',
    '[1.5, "0.3e", "1.500e+00"]',
    '[1.5, "z>-#", "1.5"]',
    '[1.5, "1''", "!ValueError: Unknown format code '''''' for object o' +
    'f type ''float''"]',
    '[1.5, "0>-.25G", "1.5"]',
    '[1.5, "-01g", "1.5"]',
    '[1.5, "z12n", "         1.5"]',
    '[1.5, "z#e", "1.500000e+00"]',
    '[1.5, " #1.G", "!ValueError: Format specifier missing precision"]',
    '[1.5, ".3f", "1.500"]',
    '[1.5, "01g", "1.5"]',
    '[1.5, "#020_,x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1.5, "z20g", "                 1.5"]',
    '[1.5, "#1.s", "!ValueError: Format specifier missing precision"]',
    '[1.5, "5g", "  1.5"]',
    '[1.5, ">#", "1.5"]',
    '[1.5, "05.17f", "1.50000000000000000"]',
    '[1.5, "0>12e", "1.500000e+00"]',
    '[1.5, "1", "1.5"]',
    '[1.5, ".3e", "1.500e+00"]',
    '[1.5, "<+1.%", "!ValueError: Format specifier missing precision"]',
    '[1.5, "__.3X", "!ValueError: Invalid format specifier ''__.3X'' fo' +
    'r object of type ''float''"]',
    '[1.5, " #020e", " 00000001.500000e+00"]',
    '[1.5, "X", "!ValueError: Unknown format code ''X'' for object of t' +
    'ype ''float''"]',
    '[1.5, ">.3g", "1.5"]',
    '[1.5, "*<#5n", "1.50000"]',
    '[1.5, "^+n", "+1.5"]',
    '[1.5, ".1%", "150.0%"]',
    '[1.5, "^1,,b", "!ValueError: Invalid format specifier ''^1,,b'' fo' +
    'r object of type ''float''"]',
    '[1.5, "z020b", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[1.5, "#.17o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[1.5, "01.25%", "150.0000000000000000000000000%"]',
    '[1.5, "+_,f", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1.5, "^ 20x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[1.5, "#1.3e", "1.500e+00"]',
    '[1.5, "012.E", "!ValueError: Format specifier missing precision"]',
    '[1.5, "1,,.25o", "!ValueError: Invalid format specifier ''1,,.25o''' +
    ' for object of type ''float''"]',
    '[1.5, "05F", "1.500000"]',
    '[1.5, " #0e", " 1.500000e+00"]',
    '[1.5, "0.25E", "1.5000000000000000000000000E+00"]',
    '[1.5, "%", "150.000000%"]',
    '[1.5, "+20s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[1.5, "*<z,", "1.5"]',
    '[1.5, "z>+#1e", "+1.500000e+00"]',
    '[1.5, "-#0", "1.5"]',
    '[1.5, "==#G", "1.50000"]',
    '[1.5, ",.f", "!ValueError: Format specifier missing precision"]',
    '[1.5, "0>1__d", "!ValueError: Invalid format specifier ''0>1__d'' ' +
    'for object of type ''float''"]',
    '[1.5, ",o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[1.5, "1n", "1.5"]',
    '[1.5, "+0.0b", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[1.5, "5", "  1.5"]',
    '[1.5, " 0X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[1.5, ",,g", "!ValueError: Invalid format specifier '',,g'' for ob' +
    'ject of type ''float''"]',
    '[1.5, "^", "1.5"]',
    '[1.5, "*<", "1.5"]',
    '[1.5, "#12.17", "1.5000000000000000"]',
    '[1.5, "zc", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[1.5, "==12b", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[1.5, "<+,\t", "!ValueError: Cannot specify '','' with ''\\x9''."]',
    '[1.5, "0.0%", "150%"]',
    '[1.5, "\u4e2d^5", "\u4e2d1.5\u4e2d"]',
    '[1.5, "z5_,X", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[1.5, "5%", "150.000000%"]',
    '[1.5, "^b", "!ValueError: Unknown format code ''b'' for object of ' +
    'type ''float''"]',
    '[1.5, "F", "1.500000"]',
    '[1.5, "#5,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[1.5, "<1.25b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[1.5, "+#020,.17F", "+1.50000000000000000"]',
    '[1.5, " 01F", " 1.500000"]',
    '[1.5, "0>x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[1.5, "==0.17e", "1.50000000000000000e+00"]',
    '[1.5, "-G", "1.5"]',
    '[1.5, "+#5,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[1.5, "_=-01%", "150.000000%"]',
    '[1.5, ",,F", "!ValueError: Invalid format specifier '',,F'' for ob' +
    'ject of type ''float''"]',
    '[1.5, "-20", "                 1.5"]',
    '[1.5, "+05e", "+1.500000e+00"]',
    '[1.5, "+n", "+1.5"]',
    '[1.5, "<z20f", "1.500000            "]',
    '[1.5, "20.25s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[1.5, "==+z012,_G", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1.5, "< #0.17X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[1.5, "#_,G", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1.5, "^ 012.25d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[1.5, "+#5b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[1.5, "z05.3n", "001.5"]',
    '[1.5, " 012__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[1.5, "z>+z12n", "zzzzzzzz+1.5"]',
    '[1.5, ",_d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[1.5, "= 20G", "                 1.5"]',
    '[1.5, "+z05e", "+1.500000e+00"]',
    '[1.5, ">-#.0n", "2."]',
    '[1.5, "-#0g", "1.50000"]',
    '[1.5, "{<-1,,G", "!ValueError: Invalid format specifier ''{<-1,,G''' +
    ' for object of type ''float''"]',
    '[1.5, "o", "!ValueError: Unknown format code ''o'' for object of t' +
    'ype ''float''"]',
    '[1.5, ".25{", "!ValueError: Unknown format code ''{'' for object o' +
    'f type ''float''"]',
    '[1.5, "+z,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[1.5, "<-.s", "!ValueError: Format specifier missing precision"]',
    '[1.5, "", "1.5"]',
    '[1.5, "E", "1.500000E+00"]',
    '[1.5, "^1.0F", "2"]',
    '[1.5, "", "1.5"]',
    '[1.5, ">n", "1.5"]',
    '[1.5, "#5__f", "!ValueError: Invalid format specifier ''#5__f'' fo' +
    'r object of type ''float''"]',
    '[1.5, "c", "!ValueError: Unknown format code ''c'' for object of t' +
    'ype ''float''"]',
    '[1.5, "z>__g", "!ValueError: Invalid format specifier ''z>__g'' fo' +
    'r object of type ''float''"]',
    '[-2.5, "<12.x", "!ValueError: Format specifier missing precision"]',
    '[-2.5, "+z05.%", "!ValueError: Format specifier missing precision"' +
    ']',
    '[-2.5, "+5x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[-2.5, "+z", "-2.5"]',
    '[-2.5, "<12,_G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-2.5, "-5c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[-2.5, "#01.0g", "-2."]',
    '[-2.5, "-1b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-2.5, "*<.3", "-2.5"]',
    '[-2.5, "-5o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''float''"]',
    '[-2.5, "\u4e2d^#.", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[-2.5, "==+05.25''", "!ValueError: Unknown format code '''''' for ' +
    'object of type ''float''"]',
    '[-2.5, "\u4e2d^,", "-2.5"]',
    '[-2.5, "=+\t", "!ValueError: Unknown format code ''\\x9'' for obje' +
    'ct of type ''float''"]',
    '[-2.5, "==-z12s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[-2.5, "+12F", "   -2.500000"]',
    '[-2.5, "z20%", "        -250.000000%"]',
    '[-2.5, "+b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[-2.5, "z1_,d", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-2.5, "_=z_.3c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[-2.5, " e", "-2.500000e+00"]',
    '[-2.5, ".17E", "-2.50000000000000000E+00"]',
    '[-2.5, " 12n", "        -2.5"]',
    '[-2.5, "0>012G", "00000000-2.5"]',
    '[-2.5, "^0,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-2.5, "> 5x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[-2.5, "#20_g", "            -2.50000"]',
    '[-2.5, "z020", "-00000000000000002.5"]',
    '[-2.5, " .", "!ValueError: Format specifier missing precision"]',
    '[-2.5, " .25G", "-2.5"]',
    '[-2.5, "#%", "-250.000000%"]',
    '[-2.5, "12b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-2.5, "01_,g", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-2.5, "<+_g", "-2.5"]',
    '[-2.5, "*<+#x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[-2.5, "0e", "-2.500000e+00"]',
    '[-2.5, "o", "!ValueError: Unknown format code ''o'' for object of ' +
    'type ''float''"]',
    '[-2.5, "b", "!ValueError: Unknown format code ''b'' for object of ' +
    'type ''float''"]',
    '[-2.5, "n", "-2.5"]',
    '[-2.5, ">1n", "-2.5"]',
    '[-2.5, " b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[-2.5, "^-0G", "-2.5"]',
    '[-2.5, ">#.1c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-2.5, "_=1.25", "-2.5"]',
    '[-2.5, "==#.17G", "-2.5000000000000000"]',
    '[-2.5, " 12q9", "!ValueError: Invalid format specifier '' 12q9'' f' +
    'or object of type ''float''"]',
    '[-2.5, ">012f", "000-2.500000"]',
    '[-2.5, ">0_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[-2.5, "\u4e2d^ .0c", "!ValueError: Unknown format code ''c'' for ' +
    'object of type ''float''"]',
    '[-2.5, "F", "-2.500000"]',
    '[-2.5, "0>20.0G", "000000000000000000-2"]',
    '[-2.5, " 1_.f", "!ValueError: Format specifier missing precision"]',
    '[-2.5, "020.3b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[-2.5, "1d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[-2.5, "0c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''float''"]',
    '[-2.5, "-0G", "-2.5"]',
    '[-2.5, "", "-2.5"]',
    '[-2.5, "+#1.d", "!ValueError: Format specifier missing precision"]',
    '[-2.5, " 1.1s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-2.5, " 0d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[-2.5, "^ _.0G", "-2"]',
    '[-2.5, "#5", " -2.5"]',
    '[-2.5, "#X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[-2.5, "_=", "-2.5"]',
    '[-2.5, "+20n", "                -2.5"]',
    '[-2.5, "+x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[-2.5, ",.", "!ValueError: Format specifier missing precision"]',
    '[-2.5, ">#__.3d", "!ValueError: Invalid format specifier ''>#__.3d' +
    ''' for object of type ''float''"]',
    '[-2.5, "1_G", "-2.5"]',
    '[-2.5, "z20r", "!ValueError: Unknown format code ''r'' for object ' +
    'of type ''float''"]',
    '[-2.5, "1X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''float''"]',
    '[-2.5, "+", "-2.5"]',
    '[-2.5, " #n", "-2.50000"]',
    '[-2.5, ".25%", "-250.0000000000000000000000000%"]',
    '[-2.5, "20,_s", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-2.5, "d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''float''"]',
    '[-2.5, "g", "-2.5"]',
    '[-2.5, "==z#0f", "-2.500000"]',
    '[-2.5, "0,,E", "!ValueError: Invalid format specifier ''0,,E'' for' +
    ' object of type ''float''"]',
    '[-2.5, "==#_,E", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-2.5, "_=-0d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[-2.5, "20n", "                -2.5"]',
    '[-2.5, "12c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[-2.5, "\u4e2d^05,.17G", "-2.5\u4e2d"]',
    '[-2.5, "012dd", "!ValueError: Invalid format specifier ''012dd'' f' +
    'or object of type ''float''"]',
    '[-2.5, "z20_,d", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-2.5, " ", "-2.5"]',
    '[-2.5, "*<c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[-2.5, ">z#01n", "-2.50000"]',
    '[-2.5, "> \t", "!ValueError: Unknown format code ''\\x9'' for obje' +
    'ct of type ''float''"]',
    '[-2.5, "\u4e2d^.0\u00e9", "!ValueError: Unknown format code ''\\xe' +
    '9'' for object of type ''float''"]',
    '[-2.5, "d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''float''"]',
    '[-2.5, "+5c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[-2.5, "__F", "!ValueError: Invalid format specifier ''__F'' for o' +
    'bject of type ''float''"]',
    '[-2.5, "0E", "-2.500000E+00"]',
    '[-2.5, " %", "-250.000000%"]',
    '[-2.5, "=20.25", "-                2.5"]',
    '[-2.5, "", "-2.5"]',
    '[-2.5, "z__.3x", "!ValueError: Invalid format specifier ''z__.3x''' +
    ' for object of type ''float''"]',
    '[-2.5, "g", "-2.5"]',
    '[-2.5, "*<#_", "-2.5"]',
    '[-2.5, "12.17n", "        -2.5"]',
    '[-2.5, ".25n", "-2.5"]',
    '[-2.5, "z1", "-2.5"]',
    '[-2.5, "G", "-2.5"]',
    '[-2.5, "<20.25X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-2.5, "n", "-2.5"]',
    '[-2.5, "#0,_n", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-2.5, ",e", "-2.500000e+00"]',
    '[-2.5, "12", "        -2.5"]',
    '[-2.5, "^1X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[-2.5, "#1.0''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''float''"]',
    '[-2.5, "z>#g", "-2.50000"]',
    '[-2.5, "0>0.1", "-2e+00"]',
    '[-2.5, "c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''float''"]',
    '[-2.5, "0%", "-250.000000%"]',
    '[-2.5, "1%", "-250.000000%"]',
    '[-2.5, "=.0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-2.5, "-.3e", "-2.500e+00"]',
    '[-2.5, "*<b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-2.5, "#E", "-2.500000E+00"]',
    '[-2.5, "5G", " -2.5"]',
    '[-2.5, "<+#20.25{", "!ValueError: Unknown format code ''{'' for ob' +
    'ject of type ''float''"]',
    '[-2.5, "0.", "!ValueError: Format specifier missing precision"]',
    '[-2.5, "=b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[-2.5, "#12", "        -2.5"]',
    '[-2.5, "__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[-2.5, "<z012", "-2.500000000"]',
    '[-2.5, "#,_.0q9", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-2.5, "-d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[0.1, "z20.25e", "1.0000000000000000555111512e-01"]',
    '[0.1, "0,d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[0.1, "5,_d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.1, "1.0b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.1, " 20,_E", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[0.1, ".17c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[0.1, "\u4e2d^#0.n", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[0.1, "#__e", "!ValueError: Invalid format specifier ''#__e'' for ' +
    'object of type ''float''"]',
    '[0.1, "-1G", "0.1"]',
    '[0.1, "z20s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[0.1, "z>5d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[0.1, "-#,_", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.1, "*<020_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[0.1, "-,x", "!ValueError: Cannot specify '','' with ''x''."]',
    '[0.1, "+0b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[0.1, "==#X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[0.1, "12e", "1.000000e-01"]',
    '[0.1, "=#x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[0.1, "\u4e2d^-5,d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[0.1, "20b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''float''"]',
    '[0.1, ">0", "0.1"]',
    '[0.1, "z>-#12.3F", "zzzzzzz0.100"]',
    '[0.1, "^-.0x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[0.1, "020", "000000000000000000.1"]',
    '[0.1, "z12f", "    0.100000"]',
    '[0.1, "{<z#,,.%", "!ValueError: Invalid format specifier ''{<z#,,.' +
    '%'' for object of type ''float''"]',
    '[0.1, "+#1_,", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0.1, "z20b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.1, "==12_", "=========0.1"]',
    '[0.1, "12d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''float''"]',
    '[0.1, "*<", "0.1"]',
    '[0.1, "012,,G", "!ValueError: Invalid format specifier ''012,,G'' ' +
    'for object of type ''float''"]',
    '[0.1, "\u4e2d^ 020.25dd", "!ValueError: Invalid format specifier ''' +
    '\u4e2d^ 020.25dd'' for object of type ''float''"]',
    '[0.1, "c", "!ValueError: Unknown format code ''c'' for object of t' +
    'ype ''float''"]',
    '[0.1, "01%", "10.000000%"]',
    '[0.1, "+#1.1%", "+10.0%"]',
    '[0.1, "zn", "0.1"]',
    '[0.1, "20n", "                 0.1"]',
    '[0.1, "0>z#,.E", "!ValueError: Format specifier missing precision"' +
    ']',
    '[0.1, "0>-12.17E", "1.00000000000000006E-01"]',
    '[0.1, "*< #1c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[0.1, "=z20.0", "                 0.1"]',
    '[0.1, "=", "0.1"]',
    '[0.1, "-01b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.1, "", "0.1"]',
    '[0.1, "==-12E", "1.000000E-01"]',
    '[0.1, "0x", "!ValueError: Unknown format code ''x'' for object of ' +
    'type ''float''"]',
    '[0.1, "-12%", "  10.000000%"]',
    '[0.1, "e", "1.000000e-01"]',
    '[0.1, "0s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''float''"]',
    '[0.1, "<5s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[0.1, "0>__.3G", "!ValueError: Invalid format specifier ''0>__.3G''' +
    ' for object of type ''float''"]',
    '[0.1, "0>#1.1s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[0.1, "==#20,_.G", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[0.1, "z>#0_,.1", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[0.1, "z>012x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[0.1, "{<g", "0.1"]',
    '[0.1, "#012,c", "!ValueError: Cannot specify '','' with ''c''."]',
    '[0.1, "20", "                 0.1"]',
    '[0.1, " 0", " 0.1"]',
    '[0.1, "-z12X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[0.1, "20s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''float''"]',
    '[0.1, "z>.0G", "0.1"]',
    '[0.1, "020b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.1, "#12x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[0.1, "020G", "000000000000000000.1"]',
    '[0.1, "-#g", "0.100000"]',
    '[0.1, "0>1n", "0.1"]',
    '[0.1, "20G", "                 0.1"]',
    '[0.1, "12.s", "!ValueError: Format specifier missing precision"]',
    '[0.1, "#20x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[0.1, "_=-z0,,X", "!ValueError: Invalid format specifier ''_=-z0,,' +
    'X'' for object of type ''float''"]',
    '[0.1, ">.0", "0.1"]',
    '[0.1, "F", "0.100000"]',
    '[0.1, ">20b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[0.1, "#1.25E", "1.0000000000000000555111512E-01"]',
    '[0.1, "12.0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[0.1, "z5_", "  0.1"]',
    '[0.1, ".25X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[0.1, ",,.17F", "!ValueError: Invalid format specifier '',,.17F'' ' +
    'for object of type ''float''"]',
    '[0.1, "=#,_%", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[0.1, "1.25G", "0.1000000000000000055511151"]',
    '[0.1, "#20.17g", " 0.10000000000000001"]',
    '[0.1, "=z1o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''float''"]',
    '[0.1, "< 0\u00e9", "!ValueError: Unknown format code ''\\xe9'' for' +
    ' object of type ''float''"]',
    '[0.1, "0d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''float''"]',
    '[0.1, "+f", "+0.100000"]',
    '[0.1, "", "0.1"]',
    '[0.1, "0e", "1.000000e-01"]',
    '[0.1, "*<#_o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[0.1, " z.25g", " 0.1000000000000000055511151"]',
    '[0.1, "#0.1%", "10.0%"]',
    '[0.1, "20_o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''float''"]',
    '[0.1, "5F", "0.100000"]',
    '[0.1, "", "0.1"]',
    '[0.1, "c", "!ValueError: Unknown format code ''c'' for object of t' +
    'ype ''float''"]',
    '[0.1, "G", "0.1"]',
    '[0.1, "+n", "+0.1"]',
    '[0.1, ">20,,c", "!ValueError: Invalid format specifier ''>20,,c'' ' +
    'for object of type ''float''"]',
    '[0.1, "1.25o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[0.1, ">1F", "0.100000"]',
    '[0.1, "=-#5__d", "!ValueError: Invalid format specifier ''=-#5__d''' +
    ' for object of type ''float''"]',
    '[0.1, "20,,.17s", "!ValueError: Invalid format specifier ''20,,.17' +
    's'' for object of type ''float''"]',
    '[0.1, ",_b", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[0.1, "+5x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''float''"]',
    '[0.1, " #0c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''float''"]',
    '[0.1, "12.17G", "0.10000000000000001"]',
    '[0.1, "#5G", "0.100000"]',
    '[0.1, "0.1X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[0.1, "0> 5.f", "!ValueError: Format specifier missing precision"]',
    '[0.1, "==#1.17x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[0.1, "z>f", "0.100000"]',
    '[0.1, "{<0.25F", "0.1000000000000000055511151"]',
    '[0.1, "-.25o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[0.1, "0>5.1f", "000.1"]',
    '[0.1, "#05X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[0.1, "#G", "0.100000"]',
    '[0.1, "%", "10.000000%"]',
    '[0.1, "0>0,.1o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[0.1, "5G", "  0.1"]',
    '[0.1, "*< #.c", "!ValueError: Format specifier missing precision"]',
    '[0.1, "x", "!ValueError: Unknown format code ''x'' for object of t' +
    'ype ''float''"]',
    '[0.1, "*<012d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[0.1, "*<#12''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''float''"]',
    '[0.1, "#0,,d", "!ValueError: Invalid format specifier ''#0,,d'' fo' +
    'r object of type ''float''"]',
    '[0.1, "z0__\u00e9", "!ValueError: Invalid format specifier ''z0__\' +
    'u00e9'' for object of type ''float''"]',
    '[0.1, " ", " 0.1"]',
    '[0.1, "z>1X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[0.1, " z0x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[0.1, "+0o", "!ValueError: Unknown format code ''o'' for object of' +
    ' type ''float''"]',
    '[-0.001, "_=_G", "-0.001"]',
    '[-0.001, "-20,,F", "!ValueError: Invalid format specifier ''-20,,F' +
    ''' for object of type ''float''"]',
    '[-0.001, "+0s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-0.001, "{<-.3d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "05d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[-0.001, "=#5,_c", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.001, "f", "-0.001000"]',
    '[-0.001, " 0.17b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "z0.1E", "-1.0E-03"]',
    '[-0.001, "z> 05X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "\u4e2d^0dd", "!ValueError: Invalid format specifier ''\u' +
    '4e2d^0dd'' for object of type ''float''"]',
    '[-0.001, "0>.0x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, "20,,o", "!ValueError: Invalid format specifier ''20,,o''' +
    ' for object of type ''float''"]',
    '[-0.001, " 12,G", "      -0.001"]',
    '[-0.001, "+012d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, "b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-0.001, "zb", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[-0.001, ">20.3s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "0g", "-0.001"]',
    '[-0.001, "s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[-0.001, "012g", "-0000000.001"]',
    '[-0.001, "#s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-0.001, "05.25X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "#12G", " -0.00100000"]',
    '[-0.001, "^#.0G", "-0.001"]',
    '[-0.001, "_=-20.0s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''float''"]',
    '[-0.001, "<-020.1dd", "!ValueError: Invalid format specifier ''<-0' +
    '20.1dd'' for object of type ''float''"]',
    '[-0.001, "s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[-0.001, "=-.1X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, "<o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-0.001, "^05n", "-0.001"]',
    '[-0.001, "20.%", "!ValueError: Format specifier missing precision"' +
    ']',
    '[-0.001, "020.1x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[-0.001, "\u4e2d^z5", "-0.001"]',
    '[-0.001, "_=-#.1x", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[-0.001, " _.1o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, " zG", "-0.001"]',
    '[-0.001, "{<0f", "-0.001000"]',
    '[-0.001, "<#12,_.", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.001, ">x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[-0.001, "12d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[-0.001, "==-5,.1d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[-0.001, "^12\t", "!ValueError: Unknown format code ''\\x9'' for o' +
    'bject of type ''float''"]',
    '[-0.001, "+e", "-1.000000e-03"]',
    '[-0.001, "#12_", "      -0.001"]',
    '[-0.001, "<20.25E", "-1.0000000000000000208166817E-03"]',
    '[-0.001, "20F", "           -0.001000"]',
    '[-0.001, "z>12E", "-1.000000E-03"]',
    '[-0.001, "==0f", "-0.001000"]',
    '[-0.001, "0>1.1n", "-0.001"]',
    '[-0.001, "x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''float''"]',
    '[-0.001, "<-20", "-0.001              "]',
    '[-0.001, "^ _,.E", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.001, "d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[-0.001, "#_,.3b", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.001, "\u4e2d^+e", "-1.000000e-03"]',
    '[-0.001, ".3''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''float''"]',
    '[-0.001, "-20E", "       -1.000000E-03"]',
    '[-0.001, "20g", "              -0.001"]',
    '[-0.001, "-s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-0.001, "X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[-0.001, "d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[-0.001, "=#_,", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.001, "#12_,", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.001, " #12.f", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-0.001, " z#20_,.1X", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-0.001, " #f", "-0.001000"]',
    '[-0.001, "z>,_%", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.001, "12o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[-0.001, "X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[-0.001, "_=z.n", "!ValueError: Format specifier missing precision' +
    '"]',
    '[-0.001, "+d", "!ValueError: Unknown format code ''d'' for object ' +
    'of type ''float''"]',
    '[-0.001, "z>5", "-0.001"]',
    '[-0.001, "z0e", "-1.000000e-03"]',
    '[-0.001, "+#,.25b", "!ValueError: Cannot specify '','' with ''b''.' +
    '"]',
    '[-0.001, " #01_,.25g", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-0.001, "1__.c", "!ValueError: Invalid format specifier ''1__.c''' +
    ' for object of type ''float''"]',
    '[-0.001, "#20d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-0.001, "1,_.3G", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.001, "#01.3e", "-1.000e-03"]',
    '[-0.001, "=012", "-0000000.001"]',
    '[-0.001, "#0n", "-0.00100000"]',
    '[-0.001, "\u4e2d^0_,.3", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[-0.001, ",,.3n", "!ValueError: Invalid format specifier '',,.3n''' +
    ' for object of type ''float''"]',
    '[-0.001, "#01d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-0.001, " 0%", "-0.100000%"]',
    '[-0.001, "^+5b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[-0.001, "<20,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[-0.001, "#1%", "-0.100000%"]',
    '[-0.001, "=#b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.001, " ", "-0.001"]',
    '[-0.001, "<1c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.001, "#F", "-0.001000"]',
    '[-0.001, "_= b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[-0.001, "*<-#5_,.17n", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-0.001, "", "-0.001"]',
    '[-0.001, "{<+z020.E", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[-0.001, "r", "!ValueError: Unknown format code ''r'' for object o' +
    'f type ''float''"]',
    '[-0.001, "_=z0.3c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[-0.001, "0_,.17%", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.001, "", "-0.001"]',
    '[-0.001, "<#0x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[-0.001, "-20E", "       -1.000000E-03"]',
    '[-0.001, "+#0.25E", "-1.0000000000000000208166817E-03"]',
    '[-0.001, "_=-.17f", "-0.00100000000000000"]',
    '[-0.001, "^-#.3F", "-0.001"]',
    '[-0.001, "-#g", "-0.00100000"]',
    '[-0.001, "g", "-0.001"]',
    '[-0.001, "+20o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[-0.001, "\u4e2d^-1E", "-1.000000E-03"]',
    '[-0.001, "#20_.17x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[-0.001, "F", "-0.001000"]',
    '[-0.001, "<d", "!ValueError: Unknown format code ''d'' for object ' +
    'of type ''float''"]',
    '[-0.001, " c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''float''"]',
    '[-0.001, "#12,", "      -0.001"]',
    '[-0.001, "+#c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.001, "-5c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.001, "<-.0g", "-0.001"]',
    '[-0.001, "-0c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.001, "^ .0s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, " ", "-0.001"]',
    '[-0.001, "+#12d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[-0.001, ",,F", "!ValueError: Invalid format specifier '',,F'' for' +
    ' object of type ''float''"]',
    '[-0.001, " 1c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.001, "==.1", "-0.001"]',
    '[-0.001, "1.dd", "!ValueError: Format specifier missing precision"' +
    ']',
    '[-0.001, ">", "-0.001"]',
    '[-0.001, "-n", "-0.001"]',
    '[-0.001, "5,g", "-0.001"]',
    '[-0.001, " #5,_o", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1234567.891, "E", "1.234568E+06"]',
    '[1234567.891, "=12.1G", "       1E+06"]',
    '[1234567.891, "=#5.3e", "1.235e+06"]',
    '[1234567.891, "+1g", "+1.23457e+06"]',
    '[1234567.891, "=e", "1.234568e+06"]',
    '[1234567.891, "#,_.17E", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[1234567.891, "", "1234567.891"]',
    '[1234567.891, "#c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "#01x", "!ValueError: Unknown format code ''x'' for ' +
    'object of type ''float''"]',
    '[1234567.891, "0n", "1.23457e+06"]',
    '[1234567.891, "z>#12.17", "1234567.8910000001"]',
    '[1234567.891, "01,n", "!ValueError: Cannot specify '','' with ''n''' +
    '."]',
    '[1234567.891, "<s", "!ValueError: Unknown format code ''s'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "==01.17e", "1.23456789100000006e+06"]',
    '[1234567.891, "05.25e", "1.2345678910000000614672899e+06"]',
    '[1234567.891, "0>0_,dd", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[1234567.891, "z.s", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[1234567.891, "__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '[1234567.891, ".3''", "!ValueError: Unknown format code '''''' for' +
    ' object of type ''float''"]',
    '[1234567.891, "=+#5e", "+1.234568e+06"]',
    '[1234567.891, ">012F", "1234567.891000"]',
    '[1234567.891, "020.17F", "1234567.89100000006146729"]',
    '[1234567.891, "z5_,.x", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[1234567.891, "^0_.17", "1_234_567.8910000001"]',
    '[1234567.891, "z#dd", "!ValueError: Invalid format specifier ''z#d' +
    'd'' for object of type ''float''"]',
    '[1234567.891, "-s", "!ValueError: Unknown format code ''s'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, ">-", "1234567.891"]',
    '[1234567.891, ">12", " 1234567.891"]',
    '[1234567.891, "*<05.d", "!ValueError: Format specifier missing pre' +
    'cision"]',
    '[1234567.891, "z> 012%", " 123456789.100000%"]',
    '[1234567.891, ">5.1E", "1.2E+06"]',
    '[1234567.891, "o", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''float''"]',
    '[1234567.891, ".0%", "123456789%"]',
    '[1234567.891, "_=1n", "1.23457e+06"]',
    '[1234567.891, "==%", "123456789.100000%"]',
    '[1234567.891, "1E", "1.234568E+06"]',
    '[1234567.891, "-12,s", "!ValueError: Cannot specify '','' with ''s' +
    '''."]',
    '[1234567.891, "G", "1.23457E+06"]',
    '[1234567.891, "g", "1.23457e+06"]',
    '[1234567.891, "5X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "05,.f", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[1234567.891, "z,,E", "!ValueError: Invalid format specifier ''z,,' +
    'E'' for object of type ''float''"]',
    '[1234567.891, "=5_n", "!ValueError: Cannot specify ''_'' with ''n''' +
    '."]',
    '[1234567.891, "0>z#5_s", "!ValueError: Cannot specify ''_'' with ''' +
    's''."]',
    '[1234567.891, "^12s", "!ValueError: Unknown format code ''s'' for ' +
    'object of type ''float''"]',
    '[1234567.891, "*<01n", "1.23457e+06"]',
    '[1234567.891, "0>012r", "!ValueError: Unknown format code ''r'' fo' +
    'r object of type ''float''"]',
    '[1234567.891, ">20x", "!ValueError: Unknown format code ''x'' for ' +
    'object of type ''float''"]',
    '[1234567.891, "^-e", "1.234568e+06"]',
    '[1234567.891, "5_d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[1234567.891, "0>0o", "!ValueError: Unknown format code ''o'' for ' +
    'object of type ''float''"]',
    '[1234567.891, "05__", "!ValueError: Cannot specify ''_'' with ''_''' +
    '."]',
    '[1234567.891, "q9", "!ValueError: Invalid format specifier ''q9'' ' +
    'for object of type ''float''"]',
    '[1234567.891, "==%", "123456789.100000%"]',
    '[1234567.891, "12,.17", "1,234,567.8910000001"]',
    '[1234567.891, " #1X", "!ValueError: Unknown format code ''X'' for ' +
    'object of type ''float''"]',
    '[1234567.891, "+20.25d", "!ValueError: Unknown format code ''d'' f' +
    'or object of type ''float''"]',
    '[1234567.891, "= F", " 1234567.891000"]',
    '[1234567.891, "0> 0s", "!ValueError: Unknown format code ''s'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "0>1.E", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[1234567.891, "012.%", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[1234567.891, "*<.X", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[1234567.891, ".1F", "1234567.9"]',
    '[1234567.891, "-#,_o", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[1234567.891, "+#x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[1234567.891, "%", "123456789.100000%"]',
    '[1234567.891, "+o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "20,_x", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[1234567.891, " z,,e", "!ValueError: Invalid format specifier '' z' +
    ',,e'' for object of type ''float''"]',
    '[1234567.891, "z0.25X", "!ValueError: Unknown format code ''X'' fo' +
    'r object of type ''float''"]',
    '[1234567.891, "d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[1234567.891, "#.25X", "!ValueError: Unknown format code ''X'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "zx", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "-#20", "         1234567.891"]',
    '[1234567.891, "=-5g", "1.23457e+06"]',
    '[1234567.891, "5d", "!ValueError: Unknown format code ''d'' for ob' +
    'ject of type ''float''"]',
    '[1234567.891, "+05_.1X", "!ValueError: Unknown format code ''X'' f' +
    'or object of type ''float''"]',
    '[1234567.891, "z.0", "1e+06"]',
    '[1234567.891, ".1o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[1234567.891, "0>,,x", "!ValueError: Invalid format specifier ''0>' +
    ',,x'' for object of type ''float''"]',
    '[1234567.891, "05E", "1.234568E+06"]',
    '[1234567.891, "5E", "1.234568E+06"]',
    '[1234567.891, "#G", "1.23457E+06"]',
    '[1234567.891, "_= 5,,.17%", "!ValueError: Invalid format specifier' +
    ' ''_= 5,,.17%'' for object of type ''float''"]',
    '[1234567.891, "^zg", "1.23457e+06"]',
    '[1234567.891, " 0,,.25G", "!ValueError: Invalid format specifier ''' +
    ' 0,,.25G'' for object of type ''float''"]',
    '[1234567.891, "^_%", "123_456_789.100000%"]',
    '[1234567.891, "<0E", "1.234568E+06"]',
    '[1234567.891, "+5", "+1234567.891"]',
    '[1234567.891, ">#.3o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "-", "1234567.891"]',
    '[1234567.891, "*<z__.3d", "!ValueError: Invalid format specifier ''' +
    '*<z__.3d'' for object of type ''float''"]',
    '[1234567.891, "=.17", "1234567.8910000001"]',
    '[1234567.891, "+#5.", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[1234567.891, "#12f", "1234567.891000"]',
    '[1234567.891, "_=12o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "==-#5c", "!ValueError: Unknown format code ''c'' fo' +
    'r object of type ''float''"]',
    '[1234567.891, " ,,F", "!ValueError: Invalid format specifier '' ,,' +
    'F'' for object of type ''float''"]',
    '[1234567.891, "#5,.", "!ValueError: Format specifier missing preci' +
    'sion"]',
    '[1234567.891, "__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '[1234567.891, "20,.0X", "!ValueError: Cannot specify '','' with ''' +
    'X''."]',
    '[1234567.891, "#12E", "1.234568E+06"]',
    '[1234567.891, "0_,%", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[1234567.891, "020E", "000000001.234568E+06"]',
    '[1234567.891, "*<+z#20e", "+1.234568e+06*******"]',
    '[1234567.891, "12.1G", "       1E+06"]',
    '[1234567.891, "=05_,.17x", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '[1234567.891, "1E", "1.234568E+06"]',
    '[1234567.891, "5E", "1.234568E+06"]',
    '[1234567.891, ">z012%", "123456789.100000%"]',
    '[1234567.891, "d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[1234567.891, "20.1E", "             1.2E+06"]',
    '[1234567.891, "z020g", "0000000001.23457e+06"]',
    '[1234567.891, "_.25o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "E", "1.234568E+06"]',
    '[1234567.891, "_E", "1.234568E+06"]',
    '[1234567.891, " 01,,x", "!ValueError: Invalid format specifier '' ' +
    '01,,x'' for object of type ''float''"]',
    '[1234567.891, "01G", "1.23457E+06"]',
    '[1234567.891, "12__f", "!ValueError: Invalid format specifier ''12' +
    '__f'' for object of type ''float''"]',
    '[1234567.891, "z20,,", "!ValueError: Cannot specify '','' with '',' +
    '''."]',
    '[1234567.891, ">+o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[1234567.891, "20.1b", "!ValueError: Unknown format code ''b'' for' +
    ' object of type ''float''"]',
    '[1234567.891, "+5,_d", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[1234567.891, "*<05", "1234567.891"]',
    '[1234567.891, "z20n", "         1.23457e+06"]',
    '[1234567.891, "\u4e2d^b", "!ValueError: Unknown format code ''b'' ' +
    'for object of type ''float''"]',
    '[1234567.891, "#0.25", "1234567.891000000061467290"]',
    '[1234567.891, "^0o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[1234567.891, "z#1g", "1.23457e+06"]',
    '[1234567.891, ">+20.0g", "              +1e+06"]',
    '[-1e+22, "_=0.0n", "-1e+22"]',
    '[-1e+22, "20%", "-999999999999999983222784.000000%"]',
    '[-1e+22, "5,F", "-10,000,000,000,000,000,000,000.000000"]',
    '[-1e+22, "+12X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "#.0d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "{<+#020_", "-1.e+22{{{{{{{{{{{{{"]',
    '[-1e+22, "*<#05_,.1F", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-1e+22, "z> 0s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "^f", "-10000000000000000000000.000000"]',
    '[-1e+22, "=5E", "-1.000000E+22"]',
    '[-1e+22, "20_.0c", "!ValueError: Cannot specify ''_'' with ''c''."' +
    ']',
    '[-1e+22, "+,_x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1e+22, "0.3d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "#5", "-1.e+22"]',
    '[-1e+22, "20", "              -1e+22"]',
    '[-1e+22, ".0", "-1e+22"]',
    '[-1e+22, " ,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[-1e+22, "12_,.0f", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-1e+22, "", "-1e+22"]',
    '[-1e+22, " 0__o", "!ValueError: Invalid format specifier '' 0__o''' +
    ' for object of type ''float''"]',
    '[-1e+22, "z>c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "\u4e2d^_o", "!ValueError: Unknown format code ''o'' for ' +
    'object of type ''float''"]',
    '[-1e+22, "1s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-1e+22, "\u4e2d^z5%", "-999999999999999983222784.000000%"]',
    '[-1e+22, "12.c", "!ValueError: Format specifier missing precision"' +
    ']',
    '[-1e+22, "0e", "-1.000000e+22"]',
    '[-1e+22, "<#X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "0>#_,.0o", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-1e+22, "z>#5o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "+", "-1e+22"]',
    '[-1e+22, "020.25x", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[-1e+22, "-20.17f", "-10000000000000000000000.00000000000000000"]',
    '[-1e+22, " 01__c", "!ValueError: Invalid format specifier '' 01__c' +
    ''' for object of type ''float''"]',
    '[-1e+22, "1,,b", "!ValueError: Invalid format specifier ''1,,b'' f' +
    'or object of type ''float''"]',
    '[-1e+22, "*<z12G", "-1E+22******"]',
    '[-1e+22, "012,,.25", "!ValueError: Invalid format specifier ''012,' +
    ',.25'' for object of type ''float''"]',
    '[-1e+22, ">#20.E", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-1e+22, "#020f", "-10000000000000000000000.000000"]',
    '[-1e+22, ",_o", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[-1e+22, "{<0.0", "-1e+22"]',
    '[-1e+22, "5dd", "!ValueError: Invalid format specifier ''5dd'' for' +
    ' object of type ''float''"]',
    '[-1e+22, "_=#b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "=20.e", "!ValueError: Format specifier missing precision' +
    '"]',
    '[-1e+22, "^%", "-999999999999999983222784.000000%"]',
    '[-1e+22, ">+20X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "{<%", "-999999999999999983222784.000000%"]',
    '[-1e+22, "5o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-1e+22, "_=''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "20.25c", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[-1e+22, "1.3X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "-0s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "=#05X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "-20g", "              -1e+22"]',
    '[-1e+22, "z.3d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''float''"]',
    '[-1e+22, "-z1.0E", "-1E+22"]',
    '[-1e+22, " #_,.1", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-1e+22, "0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-1e+22, ",X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-1e+22, "20.", "!ValueError: Format specifier missing precision"]',
    '[-1e+22, "=#0,,o", "!ValueError: Invalid format specifier ''=#0,,o' +
    ''' for object of type ''float''"]',
    '[-1e+22, "{<20.25g", "-10000000000000000000000"]',
    '[-1e+22, "*<z#0e", "-1.000000e+22"]',
    '[-1e+22, " 20d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "20X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "#20X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "5.1X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[-1e+22, "5_,G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1e+22, "020.17{", "!ValueError: Unknown format code ''{'' for ob' +
    'ject of type ''float''"]',
    '[-1e+22, "{<c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "20s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "^0_,o", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-1e+22, "0,s", "!ValueError: Cannot specify '','' with ''s''."]',
    '[-1e+22, "==-z.E", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-1e+22, "e", "-1.000000e+22"]',
    '[-1e+22, "{<12", "-1e+22{{{{{{"]',
    '[-1e+22, "g", "-1e+22"]',
    '[-1e+22, "s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''float''"]',
    '[-1e+22, "=#012", "-000001.e+22"]',
    '[-1e+22, "*< 12e", "-1.000000e+22"]',
    '[-1e+22, " 20n", "              -1e+22"]',
    '[-1e+22, "05x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[-1e+22, "+20d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "-", "-1e+22"]',
    '[-1e+22, "{<-", "-1e+22"]',
    '[-1e+22, " o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[-1e+22, "+12b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[-1e+22, "01%", "-999999999999999983222784.000000%"]',
    '[-1e+22, ">#0__.17f", "!ValueError: Invalid format specifier ''>#0' +
    '__.17f'' for object of type ''float''"]',
    '[-1e+22, "=z.c", "!ValueError: Format specifier missing precision"' +
    ']',
    '[-1e+22, ">#12x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "5_,\u00e9", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-1e+22, " 1e", "-1.000000e+22"]',
    '[-1e+22, "z>12__b", "!ValueError: Invalid format specifier ''z>12_' +
    '_b'' for object of type ''float''"]',
    '[-1e+22, "^#0.0x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[-1e+22, "12n", "      -1e+22"]',
    '[-1e+22, " #G", "-1.00000E+22"]',
    '[-1e+22, "*<0,", "-1e+22"]',
    '[-1e+22, ">5,c", "!ValueError: Cannot specify '','' with ''c''."]',
    '[-1e+22, "", "-1e+22"]',
    '[-1e+22, "\u4e2d^-.X", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[-1e+22, "z012n", "-0000001e+22"]',
    '[-1e+22, "<E", "-1.000000E+22"]',
    '[-1e+22, "^012", "000-1e+22000"]',
    '[-1e+22, "12E", "-1.000000E+22"]',
    '[-1e+22, "\u4e2d^,_s", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-1e+22, "+12.25o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''float''"]',
    '[-1e+22, "1s", "!ValueError: Unknown format code ''s'' for object ' +
    'of type ''float''"]',
    '[-1e+22, "{<20.3f", "-10000000000000000000000.000"]',
    '[-1e+22, "-5__.17d", "!ValueError: Invalid format specifier ''-5__' +
    '.17d'' for object of type ''float''"]',
    '[-1e+22, "-.25g", "-10000000000000000000000"]',
    '[-1e+22, "-01,n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[-1e+22, "0>#12.17g", "-1.0000000000000000e+22"]',
    '[-1e+22, "<-", "-1e+22"]',
    '[-1e+22, "0,,x", "!ValueError: Invalid format specifier ''0,,x'' f' +
    'or object of type ''float''"]',
    '[-1e+22, "+G", "-1E+22"]',
    '[-1e+22, "0> ", "-1e+22"]',
    '[-1e+22, "1", "-1e+22"]',
    '[-1e+22, "-.25", "-10000000000000000000000.0"]',
    '[-1e+22, "5", "-1e+22"]',
    '[-1e+22, " __b", "!ValueError: Invalid format specifier '' __b'' f' +
    'or object of type ''float''"]',
    '[-1e+22, "^,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[-1e+22, ">0%", "-999999999999999983222784.000000%"]',
    '[-1e+22, "+%", "-999999999999999983222784.000000%"]',
    '[-1e+22, "0E", "-1.000000E+22"]',
    '[-1e+22, "5dd", "!ValueError: Invalid format specifier ''5dd'' for' +
    ' object of type ''float''"]',
    '[-1e+22, "==#01.3n", "-1.00e+22"]',
    '[-1e+22, "{<.3c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[-1e+22, "0.3b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "\u4e2d^.G", "!ValueError: Format specifier missing prec' +
    'ision"]',
    '[1.7e-09, ">+0x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "z> 01X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[1.7e-09, "0c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, ",.25e", "1.6999999999999999197630677e-09"]',
    '[1.7e-09, "<,.0n", "!ValueError: Cannot specify '','' with ''n''."' +
    ']',
    '[1.7e-09, "^#12.d", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[1.7e-09, "-#,{", "!ValueError: Cannot specify '','' with ''{''."]',
    '[1.7e-09, "+z#12,.25G", "+1.699999999999999919763068E-09"]',
    '[1.7e-09, "#0_b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, ".1b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, ".", "!ValueError: Format specifier missing precision"]',
    '[1.7e-09, "*<0.25E", "1.6999999999999999197630677E-09"]',
    '[1.7e-09, "\u4e2d^#,,b", "!ValueError: Invalid format specifier ''' +
    '\u4e2d^#,,b'' for object of type ''float''"]',
    '[1.7e-09, "zg", "1.7e-09"]',
    '[1.7e-09, "\u4e2d^-,,E", "!ValueError: Invalid format specifier ''' +
    '\u4e2d^-,,E'' for object of type ''float''"]',
    '[1.7e-09, "#0g", "1.70000e-09"]',
    '[1.7e-09, "-0d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "^z05", "1.7e-09"]',
    '[1.7e-09, ".3g", "1.7e-09"]',
    '[1.7e-09, "12,_b", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1.7e-09, " 5d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "-,,o", "!ValueError: Invalid format specifier ''-,,o'' ' +
    'for object of type ''float''"]',
    '[1.7e-09, "<z0.s", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[1.7e-09, "20o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[1.7e-09, ".1f", "0.0"]',
    '[1.7e-09, "f", "0.000000"]',
    '[1.7e-09, "\u4e2d^0o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[1.7e-09, "z> #0", " 1.7e-09"]',
    '[1.7e-09, " s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "0>#1G", "1.70000E-09"]',
    '[1.7e-09, "0,_.s", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1.7e-09, "z0c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "+#20_.25%", "+0.0000001699999999999999870%"]',
    '[1.7e-09, "d", "!ValueError: Unknown format code ''d'' for object ' +
    'of type ''float''"]',
    '[1.7e-09, "z>b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "+5,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[1.7e-09, "#12d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "\u4e2d^0x", "!ValueError: Unknown format code ''x'' for' +
    ' object of type ''float''"]',
    '[1.7e-09, "_=5.0o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''float''"]',
    '[1.7e-09, "==20,.17E", "1.69999999999999992E-09"]',
    '[1.7e-09, "n", "1.7e-09"]',
    '[1.7e-09, "012.17", "1.6999999999999999e-09"]',
    '[1.7e-09, "==20F", "============0.000000"]',
    '[1.7e-09, "==5n", "1.7e-09"]',
    '[1.7e-09, "*<5.17q9", "!ValueError: Invalid format specifier ''*<5' +
    '.17q9'' for object of type ''float''"]',
    '[1.7e-09, " #5n", " 1.70000e-09"]',
    '[1.7e-09, ".3s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "#1c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "*<20f", "0.000000************"]',
    '[1.7e-09, "z1.1%", "0.0%"]',
    '[1.7e-09, ">.c", "!ValueError: Format specifier missing precision"' +
    ']',
    '[1.7e-09, "{<1E", "1.700000E-09"]',
    '[1.7e-09, "= 12.0s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''float''"]',
    '[1.7e-09, "-z#_,", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[1.7e-09, "0b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "==-020s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''float''"]',
    '[1.7e-09, "-z.3d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[1.7e-09, "^20G", "      1.7E-09       "]',
    '[1.7e-09, "0__s", "!ValueError: Invalid format specifier ''0__s'' ' +
    'for object of type ''float''"]',
    '[1.7e-09, "-0.3%", "0.000%"]',
    '[1.7e-09, "20.o", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1.7e-09, "#.3b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "#20.25o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[1.7e-09, "{<+12", "+1.7e-09{{{{"]',
    '[1.7e-09, "{<-b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "05G", "1.7E-09"]',
    '[1.7e-09, "==.d", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1.7e-09, "1x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "<0_,.25", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1.7e-09, "<,,e", "!ValueError: Invalid format specifier ''<,,e'' ' +
    'for object of type ''float''"]',
    '[1.7e-09, "#,,E", "!ValueError: Invalid format specifier ''#,,E'' ' +
    'for object of type ''float''"]',
    '[1.7e-09, "01E", "1.700000E-09"]',
    '[1.7e-09, "e", "1.700000e-09"]',
    '[1.7e-09, "<+X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "20__g", "!ValueError: Invalid format specifier ''20__g''' +
    ' for object of type ''float''"]',
    '[1.7e-09, "E", "1.700000E-09"]',
    '[1.7e-09, "5X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "^#20.17", "1.6999999999999999e-09"]',
    '[1.7e-09, "_=+g", "+1.7e-09"]',
    '[1.7e-09, "_,.0", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1.7e-09, "-,_.25", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1.7e-09, "<zd", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "0>0,,n", "!ValueError: Invalid format specifier ''0>0,,' +
    'n'' for object of type ''float''"]',
    '[1.7e-09, "#0x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "z>1s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "#", "1.7e-09"]',
    '[1.7e-09, "20__s", "!ValueError: Invalid format specifier ''20__s''' +
    ' for object of type ''float''"]',
    '[1.7e-09, "20.b", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1.7e-09, "^+n", "+1.7e-09"]',
    '[1.7e-09, "^g", "1.7e-09"]',
    '[1.7e-09, "==01", "1.7e-09"]',
    '[1.7e-09, "_=5_.%", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[1.7e-09, "<1.c", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1.7e-09, ">g", "1.7e-09"]',
    '[1.7e-09, "= s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, "012.1c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[1.7e-09, "_=0_,.3s", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[1.7e-09, "\u4e2d^g", "1.7e-09"]',
    '[1.7e-09, "#0_.25%", "0.0000001699999999999999870%"]',
    '[1.7e-09, "0", "1.7e-09"]',
    '[1.7e-09, "#20.0", "              2.e-09"]',
    '[1.7e-09, " ,_.25n", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1.7e-09, "<x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, " 0.25s", "!ValueError: Unknown format code ''s'' for ob' +
    'ject of type ''float''"]',
    '[1.7e-09, "+o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "z>1.25", "1.699999999999999919763068e-09"]',
    '[1.7e-09, "0.17g", "1.6999999999999999e-09"]',
    '[1.7e-09, "%", "0.000000%"]',
    '[1.7e-09, "=20s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "==0__.25", "!ValueError: Invalid format specifier ''==0' +
    '__.25'' for object of type ''float''"]',
    '[1.7e-09, "{<-#,.1", "2.e-09"]',
    '[1.7e-09, "=#c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[1.7e-09, " 12%", "   0.000000%"]',
    '[1.7e-09, "-f", "0.000000"]',
    '[1.7e-09, "z>-#.3b", "!ValueError: Unknown format code ''b'' for o' +
    'bject of type ''float''"]',
    '[1.7e-09, "-#5%", "0.000000%"]',
    '[1.7e-09, "#1.3f", "0.000"]',
    '[1.7e-09, "+0E", "+1.700000E-09"]',
    '[1.7e-09, " 5.25n", " 1.699999999999999919763068e-09"]',
    '[1.7e-09, "==#,_F", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1.7e-09, "\u4e2d^12.25", "1.699999999999999919763068e-09"]',
    '[1.7e-09, "#_E", "1.700000E-09"]',
    '[1.7e-09, "+#", "+1.7e-09"]',
    '[1.7e-09, "_X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[1.7e-09, "> 5o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[1.7e-09, "0>+0", "+1.7e-09"]',
    '[1.7e-09, "{<020.25", "1.699999999999999919763068e-09"]',
    '[1.7e-09, "z0n", "1.7e-09"]',
    '[1e+300, "0X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[1e+300, "01,c", "!ValueError: Cannot specify '','' with ''c''."]',
    '[1e+300, "> 1_,.3E", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1e+300, "-20.1F", "1000000000000000052504760255204420248704468581' +
    '108159154915854115511802457988908195786371375080447864043704443832' +
    '883878176942523235360430575644792184786706982848387200926575803737' +
    '830233794788090059368953234970799945081119038967640880074652742780' +
    '142494579258788820056842838115669472196386865459400540160.0"]',
    '[1e+300, "-g", "1e+300"]',
    '[1e+300, "+__.3x", "!ValueError: Invalid format specifier ''+__.3x' +
    ''' for object of type ''float''"]',
    '[1e+300, "=-z20,_.25e", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[1e+300, "*<-n", "1e+300"]',
    '[1e+300, "#20.3o", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''float''"]',
    '[1e+300, " ", " 1e+300"]',
    '[1e+300, ".3", "1e+300"]',
    '[1e+300, "5.17G", "1.0000000000000001E+300"]',
    '[1e+300, ".25o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[1e+300, "12,,o", "!ValueError: Invalid format specifier ''12,,o''' +
    ' for object of type ''float''"]',
    '[1e+300, "1.3", "1e+300"]',
    '[1e+300, "#E", "1.000000E+300"]',
    '[1e+300, "20c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[1e+300, "z>20x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, " e", " 1.000000e+300"]',
    '[1e+300, "==.25\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''float''"]',
    '[1e+300, ".17o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[1e+300, ".3\u00e9", "!ValueError: Unknown format code ''\\xe9'' f' +
    'or object of type ''float''"]',
    '[1e+300, "020.1s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''float''"]',
    '[1e+300, "0__.0x", "!ValueError: Invalid format specifier ''0__.0x' +
    ''' for object of type ''float''"]',
    '[1e+300, "0.17", "1.0000000000000001e+300"]',
    '[1e+300, "=+z0X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "5__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[1e+300, "d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[1e+300, "=o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[1e+300, "{<#1o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "0>#01", "1.e+300"]',
    '[1e+300, "20b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[1e+300, "X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''float''"]',
    '[1e+300, "0,,E", "!ValueError: Invalid format specifier ''0,,E'' f' +
    'or object of type ''float''"]',
    '[1e+300, "+.17G", "+1.0000000000000001E+300"]',
    '[1e+300, "1X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[1e+300, "1E", "1.000000E+300"]',
    '[1e+300, "012%", "100000000000000007629703079084894925347346855150' +
    '656811701601734206211380288125794484142188964691784076639747577138' +
    '548761372210387844799938291815611350519830750167649856488981626536' +
    '368095414607314235151058373458986890825155659063617715863205282622' +
    '390509284183439858617103083735673849899204570498157510656.000000%"' +
    ']',
    '[1e+300, "f", "100000000000000005250476025520442024870446858110815' +
    '915491585411551180245798890819578637137508044786404370444383288387' +
    '817694252323536043057564479218478670698284838720092657580373783023' +
    '379478809005936895323497079994508111903896764088007465274278014249' +
    '4579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "z>+12n", "zzzzz+1e+300"]',
    '[1e+300, "<-#1,s", "!ValueError: Cannot specify '','' with ''s''."' +
    ']',
    '[1e+300, "012.0X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[1e+300, "z#12X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "05_.25d", "!ValueError: Unknown format code ''d'' for ob' +
    'ject of type ''float''"]',
    '[1e+300, "#1f", "1000000000000000052504760255204420248704468581108' +
    '159154915854115511802457988908195786371375080447864043704443832883' +
    '878176942523235360430575644792184786706982848387200926575803737830' +
    '233794788090059368953234970799945081119038967640880074652742780142' +
    '494579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "==z0x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "n", "1e+300"]',
    '[1e+300, "#0__f", "!ValueError: Invalid format specifier ''#0__f''' +
    ' for object of type ''float''"]',
    '[1e+300, "05.0b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, " #1", " 1.e+300"]',
    '[1e+300, "z#X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[1e+300, "*<z20c", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[1e+300, "#1,f", "1,000,000,000,000,000,052,504,760,255,204,420,24' +
    '8,704,468,581,108,159,154,915,854,115,511,802,457,988,908,195,786,' +
    '371,375,080,447,864,043,704,443,832,883,878,176,942,523,235,360,43' +
    '0,575,644,792,184,786,706,982,848,387,200,926,575,803,737,830,233,' +
    '794,788,090,059,368,953,234,970,799,945,081,119,038,967,640,880,07' +
    '4,652,742,780,142,494,579,258,788,820,056,842,838,115,669,472,196,' +
    '386,865,459,400,540,160.000000"]',
    '[1e+300, "20__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[1e+300, " g", " 1e+300"]',
    '[1e+300, "f", "100000000000000005250476025520442024870446858110815' +
    '915491585411551180245798890819578637137508044786404370444383288387' +
    '817694252323536043057564479218478670698284838720092657580373783023' +
    '379478809005936895323497079994508111903896764088007465274278014249' +
    '4579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "+12%", "+10000000000000000762970307908489492534734685515' +
    '065681170160173420621138028812579448414218896469178407663974757713' +
    '854876137221038784479993829181561135051983075016764985648898162653' +
    '636809541460731423515105837345898689082515565906361771586320528262' +
    '2390509284183439858617103083735673849899204570498157510656.000000%' +
    '"]',
    '[1e+300, "1.25X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "12E", "1.000000E+300"]',
    '[1e+300, "20X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[1e+300, "-1.0", "1e+300"]',
    '[1e+300, "12E", "1.000000E+300"]',
    '[1e+300, "_,n", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[1e+300, "-0.3c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''float''"]',
    '[1e+300, " 020g", " 00000000000001e+300"]',
    '[1e+300, "G", "1E+300"]',
    '[1e+300, "+#,_x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1e+300, "5.17e", "1.00000000000000005e+300"]',
    '[1e+300, "E", "1.000000E+300"]',
    '[1e+300, "+#X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[1e+300, "05.3o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "z#12n", "1.00000e+300"]',
    '[1e+300, "\u4e2d^12%", "100000000000000007629703079084894925347346' +
    '855150656811701601734206211380288125794484142188964691784076639747' +
    '577138548761372210387844799938291815611350519830750167649856488981' +
    '626536368095414607314235151058373458986890825155659063617715863205' +
    '282622390509284183439858617103083735673849899204570498157510656.00' +
    '0000%"]',
    '[1e+300, "z12.1E", "    1.0E+300"]',
    '[1e+300, "20_,o", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1e+300, "*<+12.1", "+1e+300*****"]',
    '[1e+300, "1,E", "1.000000E+300"]',
    '[1e+300, "-#_,x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[1e+300, "5.s", "!ValueError: Format specifier missing precision"]',
    '[1e+300, "<#1.1g", "1.e+300"]',
    '[1e+300, "\u4e2d^+#g", "+1.00000e+300"]',
    '[1e+300, "*<__g", "!ValueError: Invalid format specifier ''*<__g''' +
    ' for object of type ''float''"]',
    '[1e+300, "1.o", "!ValueError: Format specifier missing precision"]',
    '[1e+300, "", "1e+300"]',
    '[1e+300, "=1,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[1e+300, "_=#", "1.e+300"]',
    '[1e+300, "20c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[1e+300, "1.x", "!ValueError: Format specifier missing precision"]',
    '[1e+300, "\u4e2d^-__.25%", "!ValueError: Invalid format specifier ' +
    '''\u4e2d^-__.25%'' for object of type ''float''"]',
    '[1e+300, "_=+", "+1e+300"]',
    '[1e+300, "F", "100000000000000005250476025520442024870446858110815' +
    '915491585411551180245798890819578637137508044786404370444383288387' +
    '817694252323536043057564479218478670698284838720092657580373783023' +
    '379478809005936895323497079994508111903896764088007465274278014249' +
    '4579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "g", "1e+300"]',
    '[1e+300, "#01G", "1.00000E+300"]',
    '[1e+300, ".", "!ValueError: Format specifier missing precision"]',
    '[1e+300, "{<%", "1000000000000000076297030790848949253473468551506' +
    '568117016017342062113802881257944841421889646917840766397475771385' +
    '487613722103878447999382918156113505198307501676498564889816265363' +
    '680954146073142351510583734589868908251556590636177158632052826223' +
    '90509284183439858617103083735673849899204570498157510656.000000%"]',
    '[1e+300, "z>01e", "1.000000e+300"]',
    '[1e+300, "z>1F", "100000000000000005250476025520442024870446858110' +
    '815915491585411551180245798890819578637137508044786404370444383288' +
    '387817694252323536043057564479218478670698284838720092657580373783' +
    '023379478809005936895323497079994508111903896764088007465274278014' +
    '2494579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "z20_,.3b", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1e+300, "%", "100000000000000007629703079084894925347346855150656' +
    '811701601734206211380288125794484142188964691784076639747577138548' +
    '761372210387844799938291815611350519830750167649856488981626536368' +
    '095414607314235151058373458986890825155659063617715863205282622390' +
    '509284183439858617103083735673849899204570498157510656.000000%"]',
    '[1e+300, "+G", "+1E+300"]',
    '[1e+300, "z>#1.0o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''float''"]',
    '[1e+300, "<20__e", "!ValueError: Invalid format specifier ''<20__e' +
    ''' for object of type ''float''"]',
    '[1e+300, "+#q9", "!ValueError: Invalid format specifier ''+#q9'' f' +
    'or object of type ''float''"]',
    '[1e+300, "12g", "      1e+300"]',
    '[1e+300, "-5.1d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "0.17d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "z>z0", "1e+300"]',
    '[1e+300, "\u4e2d^#F", "1000000000000000052504760255204420248704468' +
    '581108159154915854115511802457988908195786371375080447864043704443' +
    '832883878176942523235360430575644792184786706982848387200926575803' +
    '737830233794788090059368953234970799945081119038967640880074652742' +
    '780142494579258788820056842838115669472196386865459400540160.00000' +
    '0"]',
    '[1e+300, "012b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[1e+300, "#0.3c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "^ 5__o", "!ValueError: Invalid format specifier ''^ 5__o' +
    ''' for object of type ''float''"]',
    '[1e+300, "{<5__.1F", "!ValueError: Invalid format specifier ''{<5_' +
    '_.1F'' for object of type ''float''"]',
    '[1e+300, "{<z05%", "1000000000000000076297030790848949253473468551' +
    '506568117016017342062113802881257944841421889646917840766397475771' +
    '385487613722103878447999382918156113505198307501676498564889816265' +
    '363680954146073142351510583734589868908251556590636177158632052826' +
    '22390509284183439858617103083735673849899204570498157510656.000000' +
    '%"]',
    '[1e+300, "==0n", "1e+300"]',
    '[1e+300, "*<#.F", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1e+300, "0>20.1n", "000000000000001e+300"]',
    '[1e+300, "==12c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[1e+300, "012.X", "!ValueError: Format specifier missing precision' +
    '"]',
    '[1e+300, "==z01e", "1.000000e+300"]',
    '[1e+300, "F", "100000000000000005250476025520442024870446858110815' +
    '915491585411551180245798890819578637137508044786404370444383288387' +
    '817694252323536043057564479218478670698284838720092657580373783023' +
    '379478809005936895323497079994508111903896764088007465274278014249' +
    '4579258788820056842838115669472196386865459400540160.000000"]',
    '[1e+300, "d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''float''"]',
    '[1e+300, "#020dd", "!ValueError: Invalid format specifier ''#020dd' +
    ''' for object of type ''float''"]',
    '[1e+300, "-#_x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[1e+300, "=#012,_b", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[1e+300, "_.1F", "1_000_000_000_000_000_052_504_760_255_204_420_24' +
    '8_704_468_581_108_159_154_915_854_115_511_802_457_988_908_195_786_' +
    '371_375_080_447_864_043_704_443_832_883_878_176_942_523_235_360_43' +
    '0_575_644_792_184_786_706_982_848_387_200_926_575_803_737_830_233_' +
    '794_788_090_059_368_953_234_970_799_945_081_119_038_967_640_880_07' +
    '4_652_742_780_142_494_579_258_788_820_056_842_838_115_669_472_196_' +
    '386_865_459_400_540_160.0"]',
    '[1e+300, "1x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''float''"]',
    '[1e+300, "z> z0,,g", "!ValueError: Invalid format specifier ''z> z' +
    '0,,g'' for object of type ''float''"]',
    '[1e+300, "==.", "!ValueError: Format specifier missing precision"]',
    '[1e+300, "-b", "!ValueError: Unknown format code ''b'' for object ' +
    'of type ''float''"]',
    '[-0.0004, "#20,,d", "!ValueError: Invalid format specifier ''#20,,' +
    'd'' for object of type ''float''"]',
    '[-0.0004, "12f", "   -0.000400"]',
    '[-0.0004, "*<+#1G", "-0.000400000"]',
    '[-0.0004, "#20,c", "!ValueError: Cannot specify '','' with ''c''."' +
    ']',
    '[-0.0004, "z", "-0.0004"]',
    '[-0.0004, "0.0", "-0.0004"]',
    '[-0.0004, "z__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[-0.0004, "c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''float''"]',
    '[-0.0004, "=5s", "!ValueError: Unknown format code ''s'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "1F", "-0.000400"]',
    '[-0.0004, ">zG", "-0.0004"]',
    '[-0.0004, "-.17c", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, "#1f", "-0.000400"]',
    '[-0.0004, "z> zo", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, "#5g", "-0.000400000"]',
    '[-0.0004, "+5.1f", " -0.0"]',
    '[-0.0004, "5b", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "_=X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[-0.0004, ",_c", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.0004, "01,,f", "!ValueError: Invalid format specifier ''01,,f''' +
    ' for object of type ''float''"]',
    '[-0.0004, "^#f", "-0.000400"]',
    '[-0.0004, "0.1F", "-0.0"]',
    '[-0.0004, "z>-,,", "!ValueError: Cannot specify '','' with '',''."' +
    ']',
    '[-0.0004, "+0.3x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, " #_,%", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.0004, "=012E", "-4.000000E-04"]',
    '[-0.0004, ",,.1G", "!ValueError: Invalid format specifier '',,.1G''' +
    ' for object of type ''float''"]',
    '[-0.0004, "\u4e2d^ #0.0f", "-0."]',
    '[-0.0004, "0.3\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''float''"]',
    '[-0.0004, "0c", "!ValueError: Unknown format code ''c'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "_=12X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, ">.3E", "-4.000E-04"]',
    '[-0.0004, "20.%", "!ValueError: Format specifier missing precision' +
    '"]',
    '[-0.0004, "#f", "-0.000400"]',
    '[-0.0004, "5,_.3e", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.0004, " 1c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "20.3", "             -0.0004"]',
    '[-0.0004, "\u4e2d^0_,", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-0.0004, ".0e", "-4e-04"]',
    '[-0.0004, "<+12s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, "^1", "-0.0004"]',
    '[-0.0004, "05f", "-0.000400"]',
    '[-0.0004, "5%", "-0.040000%"]',
    '[-0.0004, "z>12,,b", "!ValueError: Invalid format specifier ''z>12' +
    ',,b'' for object of type ''float''"]',
    '[-0.0004, "E", "-4.000000E-04"]',
    '[-0.0004, "-5.25x", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[-0.0004, "+z1F", "-0.000400"]',
    '[-0.0004, "#0.17%", "-0.04000000000000000%"]',
    '[-0.0004, ">-x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "=-5G", "-0.0004"]',
    '[-0.0004, "z5_,.25c", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-0.0004, "= z20_,o", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-0.0004, "1", "-0.0004"]',
    '[-0.0004, "-_", "-0.0004"]',
    '[-0.0004, "^1o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "{< n", "-0.0004"]',
    '[-0.0004, "z>__.1", "!ValueError: Invalid format specifier ''z>__.' +
    '1'' for object of type ''float''"]',
    '[-0.0004, "z#1.17x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[-0.0004, "z.0", "-0.0004"]',
    '[-0.0004, "< 0''", "!ValueError: Unknown format code '''''' for ob' +
    'ject of type ''float''"]',
    '[-0.0004, "=20.3%", "-             0.040%"]',
    '[-0.0004, "zb", "!ValueError: Unknown format code ''b'' for object' +
    ' of type ''float''"]',
    '[-0.0004, " .1f", "-0.0"]',
    '[-0.0004, "+d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "#5,,x", "!ValueError: Invalid format specifier ''#5,,x''' +
    ' for object of type ''float''"]',
    '[-0.0004, "\u4e2d^#,e", "-4.000000e-04"]',
    '[-0.0004, "\u4e2d^z_,n", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[-0.0004, "_=-020.0d", "!ValueError: Unknown format code ''d'' for' +
    ' object of type ''float''"]',
    '[-0.0004, "=z05X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[-0.0004, "z#020,_", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.0004, "==20", "-=============0.0004"]',
    '[-0.0004, "\u4e2d^-5,G", "-0.0004"]',
    '[-0.0004, "#01.17x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[-0.0004, "\u4e2d^1.3b", "!ValueError: Unknown format code ''b'' f' +
    'or object of type ''float''"]',
    '[-0.0004, "zg", "-0.0004"]',
    '[-0.0004, "< z20.3e", "-4.000e-04          "]',
    '[-0.0004, "_\t", "!ValueError: Cannot specify ''_'' with ''\\x9''.' +
    '"]',
    '[-0.0004, "==#,,x", "!ValueError: Invalid format specifier ''==#,,' +
    'x'' for object of type ''float''"]',
    '[-0.0004, "0>e", "-4.000000e-04"]',
    '[-0.0004, "_=z0", "-0.0004"]',
    '[-0.0004, "-#,,o", "!ValueError: Invalid format specifier ''-#,,o''' +
    ' for object of type ''float''"]',
    '[-0.0004, "_=zd", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[-0.0004, "20.1f", "                -0.0"]',
    '[-0.0004, "1", "-0.0004"]',
    '[-0.0004, "20__.25n", "!ValueError: Invalid format specifier ''20_' +
    '_.25n'' for object of type ''float''"]',
    '[-0.0004, "-5g", "-0.0004"]',
    '[-0.0004, "#.0%", "-0.%"]',
    '[-0.0004, "==#1,,.1s", "!ValueError: Invalid format specifier ''==' +
    '#1,,.1s'' for object of type ''float''"]',
    '[-0.0004, "<X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "{<.17\u00e9", "!ValueError: Unknown format code ''\\xe9' +
    ''' for object of type ''float''"]',
    '[-0.0004, "5\t", "!ValueError: Unknown format code ''\\x9'' for ob' +
    'ject of type ''float''"]',
    '[-0.0004, "*<x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "12", "     -0.0004"]',
    '[-0.0004, "==0,_s", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.0004, "+12s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[-0.0004, "z1e", "-4.000000e-04"]',
    '[-0.0004, "-05,,", "!ValueError: Cannot specify '','' with '',''."' +
    ']',
    '[-0.0004, " 12f", "   -0.000400"]',
    '[-0.0004, "0x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "12%", "  -0.040000%"]',
    '[-0.0004, "ze", "-4.000000e-04"]',
    '[-0.0004, "z,_.25n", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-0.0004, "-z20,_.q9", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[-0.0004, "+12b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[-0.0004, "020E", "-00000004.000000E-04"]',
    '[-0.0004, "==12q9", "!ValueError: Invalid format specifier ''==12q' +
    '9'' for object of type ''float''"]',
    '[-0.0004, "_=1o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-0.0004, "+#0c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[-0.0004, "z>12f", "zzz-0.000400"]',
    '[-0.0004, "*<-12n", "-0.0004*****"]',
    '[-0.0004, "-#12", "     -0.0004"]',
    '[-0.0004, " 20,X", "!ValueError: Cannot specify '','' with ''X''."' +
    ']',
    '[-0.0004, "", "-0.0004"]',
    '[-0.0004, "_=G", "-0.0004"]',
    '[-0.0004, "^5_,s", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-0.0004, "=-012.17o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[-0.0004, ",,.25", "!ValueError: Invalid format specifier '',,.25''' +
    ' for object of type ''float''"]',
    '[-0.0004, "==z5e", "-4.000000e-04"]',
    '[-0.0004, " 0{", "!ValueError: Unknown format code ''{'' for objec' +
    't of type ''float''"]',
    '[-0.0004, "z1e", "-4.000000e-04"]',
    '[-0.0004, "#0", "-0.0004"]',
    '[-0.0004, "-s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "1.25g", "-0.0004000000000000000191686944"]',
    '[-0.0004, "==12E", "-4.000000E-04"]',
    '[-0.0004, "+,_f", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[-0.0004, "#01.25e", "-4.0000000000000001916869441e-04"]',
    '[-0.0004, "05.1E", "-4.0E-04"]',
    '[-0.0004, "5s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''float''"]',
    '[-0.0004, "12.3f", "      -0.000"]',
    '[-0.0004, "z0.25X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "#,,.e", "!ValueError: Invalid format specifier ''#,,.e''' +
    ' for object of type ''float''"]',
    '[0.99999, "+#G", "+0.999990"]',
    '[0.99999, "=1o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[0.99999, ".3G", "1"]',
    '[0.99999, "g", "0.99999"]',
    '[0.99999, "", "0.99999"]',
    '[0.99999, "{<#1", "0.99999"]',
    '[0.99999, "n", "0.99999"]',
    '[0.99999, " 12x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[0.99999, "d", "!ValueError: Unknown format code ''d'' for object ' +
    'of type ''float''"]',
    '[0.99999, "12f", "    0.999990"]',
    '[0.99999, "12,,f", "!ValueError: Invalid format specifier ''12,,f''' +
    ' for object of type ''float''"]',
    '[0.99999, "z#d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[0.99999, "#01E", "9.999900E-01"]',
    '[0.99999, " .25X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "+20G", "            +0.99999"]',
    '[0.99999, "z_,.3", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[0.99999, "#", "0.99999"]',
    '[0.99999, "=1.25x", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "0>#0n", "0.999990"]',
    '[0.99999, "+z1%", "+99.999000%"]',
    '[0.99999, "0>c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[0.99999, "1d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[0.99999, ",,g", "!ValueError: Invalid format specifier '',,g'' fo' +
    'r object of type ''float''"]',
    '[0.99999, ".g", "!ValueError: Format specifier missing precision"]',
    '[0.99999, "==12f", "====0.999990"]',
    '[0.99999, "_=1d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[0.99999, "*<+1__r", "!ValueError: Invalid format specifier ''*<+1' +
    '__r'' for object of type ''float''"]',
    '[0.99999, "^,.25F", "0.9999900000000000455102622"]',
    '[0.99999, "{<#g", "0.999990"]',
    '[0.99999, " z020,_.17f", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '[0.99999, "<-.25G", "0.9999900000000000455102622"]',
    '[0.99999, "==1.3%", "99.999%"]',
    '[0.99999, "F", "0.999990"]',
    '[0.99999, "+", "+0.99999"]',
    '[0.99999, "-0G", "0.99999"]',
    '[0.99999, ">12''", "!ValueError: Unknown format code '''''' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "-z_E", "9.999900E-01"]',
    '[0.99999, "_=+0X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "0E", "9.999900E-01"]',
    '[0.99999, "#1o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[0.99999, "*<1f", "0.999990"]',
    '[0.99999, "", "0.99999"]',
    '[0.99999, "\u4e2d^1__.25g", "!ValueError: Invalid format specifier' +
    ' ''\u4e2d^1__.25g'' for object of type ''float''"]',
    '[0.99999, "==5.0", "1e+00"]',
    '[0.99999, ">+d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''float''"]',
    '[0.99999, "<5,", "0.99999"]',
    '[0.99999, "<-#__s", "!ValueError: Invalid format specifier ''<-#__' +
    's'' for object of type ''float''"]',
    '[0.99999, "zd", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[0.99999, "1d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''float''"]',
    '[0.99999, "*<-1_,X", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "#n", "0.999990"]',
    '[0.99999, "^ 20.0d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[0.99999, "_=-12_,%", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[0.99999, "=12.25", "0.9999900000000000455102622"]',
    '[0.99999, "z>-0", "0.99999"]',
    '[0.99999, "0f", "0.999990"]',
    '[0.99999, "-z", "0.99999"]',
    '[0.99999, "o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''float''"]',
    '[0.99999, " _.0c", "!ValueError: Cannot specify ''_'' with ''c''."' +
    ']',
    '[0.99999, ">z.17b", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "==z#_b", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "-,,.3F", "!ValueError: Invalid format specifier ''-,,.3' +
    'F'' for object of type ''float''"]',
    '[0.99999, ">-__.1s", "!ValueError: Invalid format specifier ''>-__' +
    '.1s'' for object of type ''float''"]',
    '[0.99999, "#5.3f", "1.000"]',
    '[0.99999, "5o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[0.99999, "0>,e", "9.999900e-01"]',
    '[0.99999, "0>z_,E", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "5,.25d", "!ValueError: Unknown format code ''d'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "12_c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '[0.99999, "#.n", "!ValueError: Format specifier missing precision"' +
    ']',
    '[0.99999, ".3c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[0.99999, "20.0d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''float''"]',
    '[0.99999, "-012_.1F", "00_000_001.0"]',
    '[0.99999, "+z12,_x", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "-5", "0.99999"]',
    '[0.99999, "_=012.17G", "0.99999000000000005"]',
    '[0.99999, "#1,,G", "!ValueError: Invalid format specifier ''#1,,G''' +
    ' for object of type ''float''"]',
    '[0.99999, ">", "0.99999"]',
    '[0.99999, "<20.17g", "0.99999000000000005 "]',
    '[0.99999, "12__X", "!ValueError: Invalid format specifier ''12__X''' +
    ' for object of type ''float''"]',
    '[0.99999, "_=b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[0.99999, "{<12d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "-1F", "0.999990"]',
    '[0.99999, "z5c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[0.99999, "^", "0.99999"]',
    '[0.99999, "+12.17g", "+0.99999000000000005"]',
    '[0.99999, "-e", "9.999900e-01"]',
    '[0.99999, ">.1G", "1"]',
    '[0.99999, "0>-5.0o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[0.99999, "-.0o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[0.99999, "==o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''float''"]',
    '[0.99999, "", "0.99999"]',
    '[0.99999, "#5.0c", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "1.17g", "0.99999000000000005"]',
    '[0.99999, "#X", "!ValueError: Unknown format code ''X'' for object' +
    ' of type ''float''"]',
    '[0.99999, "1_E", "9.999900E-01"]',
    '[0.99999, "", "0.99999"]',
    '[0.99999, " 01__.17e", "!ValueError: Invalid format specifier '' 0' +
    '1__.17e'' for object of type ''float''"]',
    '[0.99999, "05.17E", "9.99990000000000046E-01"]',
    '[0.99999, "+,n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[0.99999, "> c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[0.99999, "#20o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[0.99999, "12\t", "!ValueError: Unknown format code ''\\x9'' for o' +
    'bject of type ''float''"]',
    '[0.99999, "\u4e2d^-o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''float''"]',
    '[0.99999, "z012.17", "0.99999000000000005"]',
    '[0.99999, "#0,_.17", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "z012o", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "\u4e2d^zF", "0.999990"]',
    '[0.99999, "012", "000000.99999"]',
    '[0.99999, "0>01x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "20.1", "               1e+00"]',
    '[0.99999, ">05_,e", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "\u4e2d^20", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d0.9999' +
    '9\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d"]',
    '[0.99999, "5_G", "0.99999"]',
    '[0.99999, "G", "0.99999"]',
    '[0.99999, "=#f", "0.999990"]',
    '[0.99999, "=+5_,g", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[0.99999, "<-c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[0.99999, "{<z1f", "0.999990"]',
    '[0.99999, "*<", "0.99999"]',
    '[0.99999, ">z_,E", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[0.99999, "+z.0g", "+1"]',
    '[0.99999, "-012_\t", "!ValueError: Cannot specify ''_'' with ''\\x' +
    '9''."]',
    '[0.99999, "*<05_.F", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[0.99999, "<z020c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[0.99999, "z>.3x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[0.99999, "0o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''float''"]',
    '[0.99999, "0\t", "!ValueError: Unknown format code ''\\x9'' for ob' +
    'ject of type ''float''"]',
    '[Infinity, "0>z020,x", "!ValueError: Cannot specify '','' with ''x' +
    '''."]',
    '[Infinity, "z#1.3E", "INF"]',
    '[Infinity, "==b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[Infinity, "{<+20x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "+5__%", "!ValueError: Invalid format specifier ''+5__%' +
    ''' for object of type ''float''"]',
    '[Infinity, "{<20_s", "!ValueError: Cannot specify ''_'' with ''s''' +
    '."]',
    '[Infinity, "{<#0{", "!ValueError: Unknown format code ''{'' for ob' +
    'ject of type ''float''"]',
    '[Infinity, "z''", "!ValueError: Unknown format code '''''' for obj' +
    'ect of type ''float''"]',
    '[Infinity, "", "inf"]',
    '[Infinity, "{<+#0c", "!ValueError: Unknown format code ''c'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "G", "INF"]',
    '[Infinity, "F", "INF"]',
    '[Infinity, "^.1", "inf"]',
    '[Infinity, "#0.3g", "inf"]',
    '[Infinity, "==20__x", "!ValueError: Invalid format specifier ''==2' +
    '0__x'' for object of type ''float''"]',
    '[Infinity, "#20__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '[Infinity, "z>E", "INF"]',
    '[Infinity, "==-05o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "20q9", "!ValueError: Invalid format specifier ''20q9''' +
    ' for object of type ''float''"]',
    '[Infinity, "_=#", "inf"]',
    '[Infinity, "+0.3g", "+inf"]',
    '[Infinity, "^z0_,.3F", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[Infinity, " z12E", "         INF"]',
    '[Infinity, ".1d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''float''"]',
    '[Infinity, "G", "INF"]',
    '[Infinity, "z0__d", "!ValueError: Invalid format specifier ''z0__d' +
    ''' for object of type ''float''"]',
    '[Infinity, "1G", "INF"]',
    '[Infinity, "1.0b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''float''"]',
    '[Infinity, "^020E", "00000000INF000000000"]',
    '[Infinity, " .25", " inf"]',
    '[Infinity, "z#05.1", "00inf"]',
    '[Infinity, "_=zc", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[Infinity, "_=12", "_________inf"]',
    '[Infinity, "= .1G", " INF"]',
    '[Infinity, "0__.25X", "!ValueError: Invalid format specifier ''0__' +
    '.25X'' for object of type ''float''"]',
    '[Infinity, "#1n", "inf"]',
    '[Infinity, "12g", "         inf"]',
    '[Infinity, "z#01_F", "INF"]',
    '[Infinity, "z1b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[Infinity, "#01E", "INF"]',
    '[Infinity, "#12F", "         INF"]',
    '[Infinity, "\u4e2d^#5d", "!ValueError: Unknown format code ''d'' f' +
    'or object of type ''float''"]',
    '[Infinity, "{<_.1d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "0.3", "inf"]',
    '[Infinity, "+z0%", "+inf%"]',
    '[Infinity, "12f", "         inf"]',
    '[Infinity, "5f", "  inf"]',
    '[Infinity, "\u4e2d^ 1,_b", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '[Infinity, "-z20,", "                 inf"]',
    '[Infinity, ",,e", "!ValueError: Invalid format specifier '',,e'' f' +
    'or object of type ''float''"]',
    '[Infinity, "#.0E", "INF"]',
    '[Infinity, "*<+#05o", "!ValueError: Unknown format code ''o'' for ' +
    'object of type ''float''"]',
    '[Infinity, "-z1c", "!ValueError: Unknown format code ''c'' for obj' +
    'ect of type ''float''"]',
    '[Infinity, "5", "  inf"]',
    '[Infinity, "_=5,_E", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[Infinity, "5_,b", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[Infinity, "\u4e2d^#20.25", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\' +
    'u4e2d\u4e2dinf\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e' +
    '2d"]',
    '[Infinity, "<z", "inf"]',
    '[Infinity, "=12", "         inf"]',
    '[Infinity, "+z#g", "+inf"]',
    '[Infinity, "+05", "+0inf"]',
    '[Infinity, "0>.3c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[Infinity, "_=1.3d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "=_,b", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[Infinity, "+#1", "+inf"]',
    '[Infinity, "^f", "inf"]',
    '[Infinity, "=z.0", "inf"]',
    '[Infinity, ".25F", "INF"]',
    '[Infinity, "<20,.1s", "!ValueError: Cannot specify '','' with ''s''' +
    '."]',
    '[Infinity, "020,o", "!ValueError: Cannot specify '','' with ''o''.' +
    '"]',
    '[Infinity, ".17n", "inf"]',
    '[Infinity, "==20e", "=================inf"]',
    '[Infinity, "\u4e2d^20,,.25c", "!ValueError: Invalid format specifi' +
    'er ''\u4e2d^20,,.25c'' for object of type ''float''"]',
    '[Infinity, ",n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[Infinity, "-x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''float''"]',
    '[Infinity, "z.0G", "INF"]',
    '[Infinity, "== #_,n", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[Infinity, ".", "!ValueError: Format specifier missing precision"]',
    '[Infinity, "1_,G", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[Infinity, ">5.0", "  inf"]',
    '[Infinity, "*<+12", "+inf********"]',
    '[Infinity, "==-20o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "5b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[Infinity, "20.17", "                 inf"]',
    '[Infinity, "<05F", "INF00"]',
    '[Infinity, "\u4e2d^ 20e", "\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4' +
    'e2d\u4e2d inf\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d\u4e2d"]',
    '[Infinity, "*<01%", "inf%"]',
    '[Infinity, "_=c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''float''"]',
    '[Infinity, "020,.0g", "00000000000000000inf"]',
    '[Infinity, "5c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[Infinity, "5G", "  INF"]',
    '[Infinity, "5_,", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[Infinity, "12.0s", "!ValueError: Unknown format code ''s'' for ob' +
    'ject of type ''float''"]',
    '[Infinity, "-5,,b", "!ValueError: Invalid format specifier ''-5,,b' +
    ''' for object of type ''float''"]',
    '[Infinity, "+#012,_X", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[Infinity, "=+0,,c", "!ValueError: Invalid format specifier ''=+0,' +
    ',c'' for object of type ''float''"]',
    '[Infinity, "+X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''float''"]',
    '[Infinity, "05_%", "0inf%"]',
    '[Infinity, "#0.3c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[Infinity, "<5n", "inf  "]',
    '[Infinity, "==-", "inf"]',
    '[Infinity, ".17E", "INF"]',
    '[Infinity, "+,_.17b", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[Infinity, "f", "inf"]',
    '[Infinity, "^20.25", "        inf         "]',
    '[Infinity, ">+z0f", "+inf"]',
    '[Infinity, "{<020F", "INF{{{{{{{{{{{{{{{{{"]',
    '[Infinity, "20", "                 inf"]',
    '[Infinity, "0G", "INF"]',
    '[Infinity, "<#012.1x", "!ValueError: Unknown format code ''x'' for' +
    ' object of type ''float''"]',
    '[Infinity, "#b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[Infinity, "\u4e2d^1G", "INF"]',
    '[Infinity, "z>-z#5,,.3", "!ValueError: Invalid format specifier ''' +
    'z>-z#5,,.3'' for object of type ''float''"]',
    '[Infinity, "*<#.1{", "!ValueError: Unknown format code ''{'' for o' +
    'bject of type ''float''"]',
    '[Infinity, "_=0,f", "inf"]',
    '[Infinity, "-5x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''float''"]',
    '[Infinity, "5b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''float''"]',
    '[Infinity, "", "inf"]',
    '[Infinity, "0>F", "INF"]',
    '[Infinity, "==012,,d", "!ValueError: Invalid format specifier ''==' +
    '012,,d'' for object of type ''float''"]',
    '[Infinity, ",_.17X", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[Infinity, "+z0,_f", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[Infinity, "#1", "inf"]',
    '[Infinity, "0>.0F", "INF"]',
    '[Infinity, "5c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''float''"]',
    '[Infinity, "_=20", "_________________inf"]',
    '[Infinity, "z>#", "inf"]',
    '[Infinity, "z0,.17", "inf"]',
    '[Infinity, "12.1", "         inf"]',
    '[Infinity, ">+z#0,_", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-Infinity, "#b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[-Infinity, "#5,,%", "!ValueError: Invalid format specifier ''#5,,' +
    '%'' for object of type ''float''"]',
    '[-Infinity, "0s", "!ValueError: Unknown format code ''s'' for obje' +
    'ct of type ''float''"]',
    '[-Infinity, "#__.X", "!ValueError: Invalid format specifier ''#__.' +
    'X'' for object of type ''float''"]',
    '[-Infinity, "*<.1X", "!ValueError: Unknown format code ''X'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "{<#12_", "-inf{{{{{{{{"]',
    '[-Infinity, " .25F", "-INF"]',
    '[-Infinity, "<.25F", "-INF"]',
    '[-Infinity, ".1dd", "!ValueError: Invalid format specifier ''.1dd''' +
    ' for object of type ''float''"]',
    '[-Infinity, "{< f", "-inf"]',
    '[-Infinity, "_=z12,_o", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-Infinity, "0>1", "-inf"]',
    '[-Infinity, "12G", "        -INF"]',
    '[-Infinity, "=-12%", "-       inf%"]',
    '[-Infinity, "\u4e2d^#.o", "!ValueError: Format specifier missing p' +
    'recision"]',
    '[-Infinity, "-020,,X", "!ValueError: Invalid format specifier ''-0' +
    '20,,X'' for object of type ''float''"]',
    '[-Infinity, "12X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "5.3c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "+#5x", "!ValueError: Unknown format code ''x'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "-z20n", "                -inf"]',
    '[-Infinity, "-012x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "+,_%", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-Infinity, "5o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''float''"]',
    '[-Infinity, "-z020.0X", "!ValueError: Unknown format code ''X'' fo' +
    'r object of type ''float''"]',
    '[-Infinity, "0>#0.17F", "-INF"]',
    '[-Infinity, "-z1X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "z>+.25x", "!ValueError: Unknown format code ''x'' for' +
    ' object of type ''float''"]',
    '[-Infinity, "0f", "-inf"]',
    '[-Infinity, "e", "-inf"]',
    '[-Infinity, "+#20__d", "!ValueError: Invalid format specifier ''+#' +
    '20__d'' for object of type ''float''"]',
    '[-Infinity, "E", "-INF"]',
    '[-Infinity, "#12G", "        -INF"]',
    '[-Infinity, "+01_o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "z>20,", "zzzzzzzzzzzzzzzz-inf"]',
    '[-Infinity, "\u4e2d^1g", "-inf"]',
    '[-Infinity, "{<z20e", "-inf{{{{{{{{{{{{{{{{"]',
    '[-Infinity, ",n", "!ValueError: Cannot specify '','' with ''n''."]',
    '[-Infinity, "+020,.3s", "!ValueError: Cannot specify '','' with ''' +
    's''."]',
    '[-Infinity, "^b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''float''"]',
    '[-Infinity, "> 1.3", "-inf"]',
    '[-Infinity, "{", "!ValueError: Unknown format code ''{'' for objec' +
    't of type ''float''"]',
    '[-Infinity, "+1d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "<.3X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "-z020.3", "-0000000000000000inf"]',
    '[-Infinity, "12,_f", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-Infinity, "#1_,dd", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-Infinity, "0>#1g", "-inf"]',
    '[-Infinity, " E", "-INF"]',
    '[-Infinity, "05\t", "!ValueError: Unknown format code ''\\x9'' for' +
    ' object of type ''float''"]',
    '[-Infinity, "\u4e2d^#s", "!ValueError: Unknown format code ''s'' f' +
    'or object of type ''float''"]',
    '[-Infinity, "012_c", "!ValueError: Cannot specify ''_'' with ''c''' +
    '."]',
    '[-Infinity, "20", "                -inf"]',
    '[-Infinity, "*<20c", "!ValueError: Unknown format code ''c'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "5F", " -INF"]',
    '[-Infinity, "#012__.17g", "!ValueError: Invalid format specifier ''' +
    '#012__.17g'' for object of type ''float''"]',
    '[-Infinity, "012,_g", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-Infinity, "*< #12e", "-inf********"]',
    '[-Infinity, "-.3", "-inf"]',
    '[-Infinity, ">20.17%", "               -inf%"]',
    '[-Infinity, "12x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "0e", "-inf"]',
    '[-Infinity, "", "-inf"]',
    '[-Infinity, "1.3F", "-INF"]',
    '[-Infinity, "12.3F", "        -INF"]',
    '[-Infinity, "= ,,g", "!ValueError: Invalid format specifier ''= ,,' +
    'g'' for object of type ''float''"]',
    '[-Infinity, "==12_X", "!ValueError: Unknown format code ''X'' for ' +
    'object of type ''float''"]',
    '[-Infinity, "^+z1.3%", "-inf%"]',
    '[-Infinity, "*<zb", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "==z20c", "!ValueError: Unknown format code ''c'' for ' +
    'object of type ''float''"]',
    '[-Infinity, "0>#1__f", "!ValueError: Invalid format specifier ''0>' +
    '#1__f'' for object of type ''float''"]',
    '[-Infinity, "1", "-inf"]',
    '[-Infinity, "==n", "-inf"]',
    '[-Infinity, "z>1F", "-INF"]',
    '[-Infinity, "-z.3x", "!ValueError: Unknown format code ''x'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "1X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''float''"]',
    '[-Infinity, "<%", "-inf%"]',
    '[-Infinity, "-12_,G", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '[-Infinity, "=0s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "+.X", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-Infinity, "*<1.3e", "-inf"]',
    '[-Infinity, "F", "-INF"]',
    '[-Infinity, "{<20", "-inf{{{{{{{{{{{{{{{{"]',
    '[-Infinity, "_=5_,.1g", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '[-Infinity, " 1%", "-inf%"]',
    '[-Infinity, " z0b", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "#20__G", "!ValueError: Invalid format specifier ''#20' +
    '__G'' for object of type ''float''"]',
    '[-Infinity, " 20X", "!ValueError: Unknown format code ''X'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, ">-0_.", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[-Infinity, ".17f", "-inf"]',
    '[-Infinity, "=+,.0o", "!ValueError: Cannot specify '','' with ''o''' +
    '."]',
    '[-Infinity, "_=#", "-inf"]',
    '[-Infinity, "==n", "-inf"]',
    '[-Infinity, "==+,,", "!ValueError: Cannot specify '','' with '',''' +
    '."]',
    '[-Infinity, "<#.1e", "-inf"]',
    '[-Infinity, "g", "-inf"]',
    '[-Infinity, "_,.1", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-Infinity, "20b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "==.17n", "-inf"]',
    '[-Infinity, "^#0f", "-inf"]',
    '[-Infinity, "5_", " -inf"]',
    '[-Infinity, "==zg", "-inf"]',
    '[-Infinity, "\u4e2d^ 5.3", "-inf\u4e2d"]',
    '[-Infinity, "1.17s", "!ValueError: Unknown format code ''s'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "z>0c", "!ValueError: Unknown format code ''c'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "^12", "    -inf    "]',
    '[-Infinity, ",_x", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[-Infinity, "*<12X", "!ValueError: Unknown format code ''X'' for o' +
    'bject of type ''float''"]',
    '[-Infinity, "+.b", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '[-Infinity, "#0b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "{<12%", "-inf%{{{{{{{"]',
    '[-Infinity, "", "-inf"]',
    '[-Infinity, "_=#12%", "-_______inf%"]',
    '[-Infinity, "20_,E", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[-Infinity, "<5n", "-inf "]',
    '[-Infinity, "z12b", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''float''"]',
    '[-Infinity, "12g", "        -inf"]',
    '[-Infinity, "z> .1s", "!ValueError: Unknown format code ''s'' for ' +
    'object of type ''float''"]',
    '[-Infinity, "-12.E", "!ValueError: Format specifier missing precis' +
    'ion"]',
    '[-Infinity, ">", "-inf"]',
    '[-Infinity, "-5.F", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[-Infinity, "12x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''float''"]',
    '[-Infinity, "-12F", "        -INF"]',
    '[-Infinity, "*<z#,o", "!ValueError: Cannot specify '','' with ''o''' +
    '."]',
    '[-Infinity, "*<5", "-inf*"]',
    '[-Infinity, "E", "-INF"]',
    '[-Infinity, "+0", "-inf"]',
    '[-Infinity, ".0", "-inf"]',
    '[-Infinity, "==", "-inf"]',
    '[-Infinity, "<5.25b", "!ValueError: Unknown format code ''b'' for ' +
    'object of type ''float''"]',
    '[-Infinity, "-z#20f", "                -inf"]',
    '[true, "5__%", "!ValueError: Invalid format specifier ''5__%'' for' +
    ' object of type ''bool''"]',
    '[true, "z>z12,,x", "!ValueError: Invalid format specifier ''z>z12,' +
    ',x'' for object of type ''bool''"]',
    '[true, "#0,F", "1.000000"]',
    '[true, "%", "100.000000%"]',
    '[true, "{<0", "1"]',
    '[true, "+#5X", " +0X1"]',
    '[true, " F", " 1.000000"]',
    '[true, "#,_F", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[true, "+#1,,e", "!ValueError: Invalid format specifier ''+#1,,e''' +
    ' for object of type ''bool''"]',
    '[true, " #g", " 1.00000"]',
    '[true, " s", "!ValueError: Unknown format code ''s'' for object of' +
    ' type ''bool''"]',
    '[true, "<+#d", "+1"]',
    '[true, "0b", "1"]',
    '[true, ">E", "1.000000E+00"]',
    '[true, "12e", "1.000000e+00"]',
    '[true, "< z#5_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[true, "0>020E", "000000001.000000E+00"]',
    '[true, "#20.3e", "           1.000e+00"]',
    '[true, " #,.1F", " 1.0"]',
    '[true, "z1", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[true, "20dd", "!ValueError: Invalid format specifier ''20dd'' for' +
    ' object of type ''bool''"]',
    '[true, "z>_,o", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[true, "-020_,E", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[true, "e", "1.000000e+00"]',
    '[true, "0>#5_.1f", "001.0"]',
    '[true, "01o", "1"]',
    '[true, "020.d", "!ValueError: Format specifier missing precision"]',
    '[true, "==F", "1.000000"]',
    '[true, "{<05X", "1{{{{"]',
    '[true, "+#s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''bool''"]',
    '[true, " 0,''", "!ValueError: Cannot specify '','' with ''''''."]',
    '[true, "0__.", "!ValueError: Invalid format specifier ''0__.'' for' +
    ' object of type ''bool''"]',
    '[true, "0>12__b", "!ValueError: Invalid format specifier ''0>12__b' +
    ''' for object of type ''bool''"]',
    '[true, "_,g", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[true, " _.25G", " 1"]',
    '[true, "0> 20.d", "!ValueError: Format specifier missing precision' +
    '"]',
    '[true, "z.g", "!ValueError: Format specifier missing precision"]',
    '[true, " z0f", " 1.000000"]',
    '[true, "^12e", "1.000000e+00"]',
    '[true, "-#F", "1.000000"]',
    '[true, "", "True"]',
    '[true, "-0e", "1.000000e+00"]',
    '[true, "0>%", "100.000000%"]',
    '[true, " zg", " 1"]',
    '[true, ".17G", "1"]',
    '[true, "05.1E", "1.0E+00"]',
    '[true, "z>012G", "zzzzzzzzzzz1"]',
    '[true, "-12.3x", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[true, "_=5x", "____1"]',
    '[true, "0e", "1.000000e+00"]',
    '[true, "z.25%", "100.0000000000000000000000000%"]',
    '[true, "_,d", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[true, "#020X", "0X000000000000000001"]',
    '[true, "012_,.G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[true, " .0E", " 1E+00"]',
    '[true, "<5,,.0X", "!ValueError: Invalid format specifier ''<5,,.0X' +
    ''' for object of type ''bool''"]',
    '[true, "0>20G", "00000000000000000001"]',
    '[true, "z>#1F", "1.000000"]',
    '[true, ",c", "!ValueError: Cannot specify '','' with ''c''."]',
    '[true, "0>#0G", "1.00000"]',
    '[true, "0>g", "1"]',
    '[true, "==0", "1"]',
    '[true, "_=+z12.25", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[true, "\u4e2d^.c", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[true, "\u4e2d^1G", "1"]',
    '[true, "\t", "!ValueError: Unknown format code ''\\x9'' for object' +
    ' of type ''bool''"]',
    '[true, "s", "!ValueError: Unknown format code ''s'' for object of ' +
    'type ''bool''"]',
    '[true, "=20__q9", "!ValueError: Invalid format specifier ''=20__q9' +
    ''' for object of type ''bool''"]',
    '[true, "^#0x", "0x1"]',
    '[true, " 1s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''bool''"]',
    '[true, " dd", "!ValueError: Invalid format specifier '' dd'' for o' +
    'bject of type ''bool''"]',
    '[true, "_=#0%", "100.000000%"]',
    '[true, "_.3G", "1"]',
    '[true, "#0d", "1"]',
    '[true, "\u4e2d^.d", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[true, "z>-5X", "zzzz1"]',
    '[true, "==#d", "1"]',
    '[true, "0b", "1"]',
    '[true, "+1d", "+1"]',
    '[true, ">20", "                   1"]',
    '[true, "12.25n", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[true, "\u4e2d^,.3d", "!ValueError: Precision not allowed in integ' +
    'er format specifier"]',
    '[true, "#5s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''bool''"]',
    '[true, "\u4e2d^,e", "1.000000e+00"]',
    '[true, "+#12s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''bool''"]',
    '[true, "#20,_e", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[true, "#20_.1%", "              100.0%"]',
    '[true, "#,_f", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[true, "_,F", "!ValueError: Cannot specify both '','' and ''_''."]',
    '[true, "z", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n integer format specifier"]',
    '[true, " 12.25o", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[true, "__b", "!ValueError: Invalid format specifier ''__b'' for o' +
    'bject of type ''bool''"]',
    '[true, "z>01.25s", "!ValueError: Unknown format code ''s'' for obj' +
    'ect of type ''bool''"]',
    '[true, "z020s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''bool''"]',
    '[true, "5,_o", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '[true, "_=-#.1X", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[true, "0> _,G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[true, "> 12F", "    1.000000"]',
    '[true, "_=5r", "!ValueError: Unknown format code ''r'' for object ' +
    'of type ''bool''"]',
    '[true, "+F", "+1.000000"]',
    '[true, "020.s", "!ValueError: Format specifier missing precision"]',
    '[true, "-1s", "!ValueError: Unknown format code ''s'' for object o' +
    'f type ''bool''"]',
    '[true, " z.o", "!ValueError: Format specifier missing precision"]',
    '[true, "-0c", "!ValueError: Sign not allowed with integer format s' +
    'pecifier ''c''"]',
    '[true, "20x", "                   1"]',
    '[true, "0_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[true, "0X", "1"]',
    '[true, "=5e", "1.000000e+00"]',
    '[true, "012f", "00001.000000"]',
    '[true, "-5%", "100.000000%"]',
    '[true, "{<.%", "!ValueError: Format specifier missing precision"]',
    '[true, "X", "1"]',
    '[true, "=,,x", "!ValueError: Invalid format specifier ''=,,x'' for' +
    ' object of type ''bool''"]',
    '[true, "X", "1"]',
    '[true, "z>.1e", "1.0e+00"]',
    '[true, "f", "1.000000"]',
    '[true, "==b", "1"]',
    '[true, "^1.17f", "1.00000000000000000"]',
    '[true, ">5,,.f", "!ValueError: Invalid format specifier ''>5,,.f''' +
    ' for object of type ''bool''"]',
    '[true, "0g", "1"]',
    '[true, "==+#01\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''bool''"]',
    '[true, ">01.0x", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[true, ".0E", "1E+00"]',
    '[true, "+z1.1X", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[true, "z_.n", "!ValueError: Format specifier missing precision"]',
    '[true, "*<.0", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[true, "z#0_.%", "!ValueError: Format specifier missing precision"' +
    ']',
    '[true, "-#c", "!ValueError: Sign not allowed with integer format s' +
    'pecifier ''c''"]',
    '[true, "#05E", "1.000000E+00"]',
    '[true, "{<#20b", "0b1{{{{{{{{{{{{{{{{{"]',
    '[false, "z>#1_,c", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[false, "=-1_E", "0.000000E+00"]',
    '[false, "=.3e", "0.000e+00"]',
    '[false, "12b", "           0"]',
    '[false, "z>__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '[false, "0_x", "0"]',
    '[false, "12,", "           0"]',
    '[false, " #", " 0"]',
    '[false, "012b", "000000000000"]',
    '[false, "#", "0"]',
    '[false, ">#E", "0.000000E+00"]',
    '[false, "#1_e", "0.000000e+00"]',
    '[false, "#,,.17o", "!ValueError: Invalid format specifier ''#,,.17' +
    'o'' for object of type ''bool''"]',
    '[false, "#5,.0", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "*<__b", "!ValueError: Invalid format specifier ''*<__b'' ' +
    'for object of type ''bool''"]',
    '[false, "1.x", "!ValueError: Format specifier missing precision"]',
    '[false, "{<z,_G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[false, "-1_.3s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[false, "#12.17o", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[false, " .25g", " 0"]',
    '[false, "{<#f", "0.000000"]',
    '[false, "z>-12,X", "!ValueError: Cannot specify '','' with ''X''."' +
    ']',
    '[false, "#5\u00e9", "!ValueError: Unknown format code ''\\xe9'' fo' +
    'r object of type ''bool''"]',
    '[false, "0c", "\u0000"]',
    '[false, "-#n", "0"]',
    '[false, "z> %", " 0.000000%"]',
    '[false, "#G", "0.00000"]',
    '[false, "=05F", "0.000000"]',
    '[false, "020.3X", "!ValueError: Precision not allowed in integer f' +
    'ormat specifier"]',
    '[false, "12G", "           0"]',
    '[false, "1.3", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[false, "#.d", "!ValueError: Format specifier missing precision"]',
    '[false, "#1,s", "!ValueError: Cannot specify '','' with ''s''."]',
    '[false, "z#.1o", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, " 0.", "!ValueError: Format specifier missing precision"]',
    '[false, "<+0", "+0"]',
    '[false, "== #n", " 0"]',
    '[false, "0_.1d", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "5b", "    0"]',
    '[false, " 0d", " 0"]',
    '[false, "+0f", "+0.000000"]',
    '[false, "12.3", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[false, "01.3o", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "<z5.25o", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[false, "#.n", "!ValueError: Format specifier missing precision"]',
    '[false, "*< 0,,.3E", "!ValueError: Invalid format specifier ''*< 0' +
    ',,.3E'' for object of type ''bool''"]',
    '[false, "=.3b", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[false, "_=1.1", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "=#G", "0.00000"]',
    '[false, "=12s", "!ValueError: Unknown format code ''s'' for object' +
    ' of type ''bool''"]',
    '[false, "20_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '[false, "z", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in integer format specifier"]',
    '[false, "z20_,''", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[false, "{< ,E", " 0.000000E+00"]',
    '[false, "+5.1", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[false, "0%", "0.000000%"]',
    '[false, ">-#12.0E", "      0.E+00"]',
    '[false, "{<20%", "0.000000%{{{{{{{{{{{"]',
    '[false, "^.25x", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "5,,\u00e9", "!ValueError: Invalid format specifier ''5,,\' +
    'u00e9'' for object of type ''bool''"]',
    '[false, "^c", "\u0000"]',
    '[false, "n", "0"]',
    '[false, "==#5", "====0"]',
    '[false, ",,c", "!ValueError: Invalid format specifier '',,c'' for ' +
    'object of type ''bool''"]',
    '[false, "\u4e2d^12__s", "!ValueError: Invalid format specifier ''\' +
    'u4e2d^12__s'' for object of type ''bool''"]',
    '[false, "12X", "           0"]',
    '[false, "=z0g", "0"]',
    '[false, "12.3c", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, " z#20_.g", "!ValueError: Format specifier missing precisi' +
    'on"]',
    '[false, "20_G", "                   0"]',
    '[false, "#,,.25F", "!ValueError: Invalid format specifier ''#,,.25' +
    'F'' for object of type ''bool''"]',
    '[false, "z>+#20e", "zzzzzzz+0.000000e+00"]',
    '[false, " #", " 0"]',
    '[false, "*<#5", "0****"]',
    '[false, "12,dd", "!ValueError: Invalid format specifier ''12,dd'' ' +
    'for object of type ''bool''"]',
    '[false, "{<.f", "!ValueError: Format specifier missing precision"]',
    '[false, "z01e", "0.000000e+00"]',
    '[false, "#0.17g", "0.0000000000000000"]',
    '[false, "_=+20X", "+__________________0"]',
    '[false, ".17f", "0.00000000000000000"]',
    '[false, "^+012,_.17G", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '[false, "-12e", "0.000000e+00"]',
    '[false, "d", "0"]',
    '[false, "#20,o", "!ValueError: Cannot specify '','' with ''o''."]',
    '[false, "020.f", "!ValueError: Format specifier missing precision"' +
    ']',
    '[false, "{<+e", "+0.000000e+00"]',
    '[false, "0_,X", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[false, "^-1.17n", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[false, "z>.3", "!ValueError: Precision not allowed in integer for' +
    'mat specifier"]',
    '[false, "-1n", "0"]',
    '[false, ">5.3d", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "{<.3''", "!ValueError: Unknown format code '''''' for obj' +
    'ect of type ''bool''"]',
    '[false, "> #,_b", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[false, "<z,,o", "!ValueError: Invalid format specifier ''<z,,o'' ' +
    'for object of type ''bool''"]',
    '[false, "5x", "    0"]',
    '[false, "*<0.1F", "0.0"]',
    '[false, "^ 05_,.0e", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '[false, "#X", "0X0"]',
    '[false, "z>,_q9", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[false, "01,X", "!ValueError: Cannot specify '','' with ''X''."]',
    '[false, "1f", "0.000000"]',
    '[false, "z>#_X", "0X0"]',
    '[false, "1_,o", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '[false, "5,,", "!ValueError: Cannot specify '','' with '',''."]',
    '[false, "*<20f", "0.000000************"]',
    '[false, "-1X", "0"]',
    '[false, "0>+5E", "+0.000000E+00"]',
    '[false, "+#12_,f", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '[false, "+x", "+0"]',
    '[false, " _o", " 0"]',
    '[false, "== __X", "!ValueError: Invalid format specifier ''== __X''' +
    ' for object of type ''bool''"]',
    '[false, "0>.3c", "!ValueError: Precision not allowed in integer fo' +
    'rmat specifier"]',
    '[false, "1c", "\u0000"]',
    '[false, ".3F", "0.000"]',
    '[false, "0>1.n", "!ValueError: Format specifier missing precision"' +
    ']',
    '[false, "5x", "    0"]',
    '[false, "z20E", "        0.000000E+00"]',
    '[false, "#05f", "0.000000"]',
    '[false, "=12''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''bool''"]',
    '[false, ".3E", "0.000E+00"]',
    '[false, "==0e", "0.000000e+00"]',
    '[false, "^-5,_", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '[false, "#20", "                   0"]',
    '[false, ".17", "!ValueError: Precision not allowed in integer form' +
    'at specifier"]',
    '[false, "\u4e2d^-#20__", "!ValueError: Cannot specify ''_'' with ''' +
    '_''."]',
    '[false, "c", "\u0000"]',
    '[false, "#5__d", "!ValueError: Invalid format specifier ''#5__d'' ' +
    'for object of type ''bool''"]',
    '[false, "^-#5.17X", "!ValueError: Precision not allowed in integer' +
    ' format specifier"]',
    '[false, "-b", "0"]',
    '[false, "#5,", "    0"]',
    '["", "12_.17", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '["", "0>1,.17", "!ValueError: Cannot specify '','' with ''s''."]',
    '["", "\u4e2d^", ""]',
    '["", "012.17G", "!ValueError: Unknown format code ''G'' for object' +
    ' of type ''str''"]',
    '["", "z#05.17o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''str''"]',
    '["", "z#0,,X", "!ValueError: Invalid format specifier ''z#0,,X'' f' +
    'or object of type ''str''"]',
    '["", "e", "!ValueError: Unknown format code ''e'' for object of ty' +
    'pe ''str''"]',
    '["", "^0,_.3G", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '["", "#20G", "!ValueError: Unknown format code ''G'' for object of' +
    ' type ''str''"]',
    '["", "0>+5G", "!ValueError: Unknown format code ''G'' for object o' +
    'f type ''str''"]',
    '["", "\u4e2d^20\u00e9", "!ValueError: Unknown format code ''\\xe9''' +
    ' for object of type ''str''"]',
    '["", "01c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["", "==-", "!ValueError: Sign not allowed in string format specif' +
    'ier"]',
    '["", "_=#_,x", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["", "0>+z,_.1x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["", "#.0o", "!ValueError: Unknown format code ''o'' for object of' +
    ' type ''str''"]',
    '["", "0>0,_\u00e9", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["", "G", "!ValueError: Unknown format code ''G'' for object of ty' +
    'pe ''str''"]',
    '["", "^20,,o", "!ValueError: Invalid format specifier ''^20,,o'' f' +
    'or object of type ''str''"]',
    '["", "-12_g", "!ValueError: Unknown format code ''g'' for object o' +
    'f type ''str''"]',
    '["", "0%", "!ValueError: Unknown format code ''%'' for object of t' +
    'ype ''str''"]',
    '["", "020_,E", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["", "=z20c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''str''"]',
    '["", "b", "!ValueError: Unknown format code ''b'' for object of ty' +
    'pe ''str''"]',
    '["", "*<#.1", "!ValueError: Alternate form (#) not allowed in stri' +
    'ng format specifier"]',
    '["", "0,e", "!ValueError: Unknown format code ''e'' for object of ' +
    'type ''str''"]',
    '["", "5.1n", "!ValueError: Unknown format code ''n'' for object of' +
    ' type ''str''"]',
    '["", "\u4e2d^#12f", "!ValueError: Unknown format code ''f'' for ob' +
    'ject of type ''str''"]',
    '["", "1E", "!ValueError: Unknown format code ''E'' for object of t' +
    'ype ''str''"]',
    '["", "#12,b", "!ValueError: Cannot specify '','' with ''b''."]',
    '["", " __%", "!ValueError: Invalid format specifier '' __%'' for o' +
    'bject of type ''str''"]',
    '["", "#0n", "!ValueError: Unknown format code ''n'' for object of ' +
    'type ''str''"]',
    '["", "_= 5", "!ValueError: Space not allowed in string format spec' +
    'ifier"]',
    '["", "0>5.1o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''str''"]',
    '["", "n", "!ValueError: Unknown format code ''n'' for object of ty' +
    'pe ''str''"]',
    '["", "*<e", "!ValueError: Unknown format code ''e'' for object of ' +
    'type ''str''"]',
    '["", "zc", "!ValueError: Unknown format code ''c'' for object of t' +
    'ype ''str''"]',
    '["", "#5o", "!ValueError: Unknown format code ''o'' for object of ' +
    'type ''str''"]',
    '["", "#0", "!ValueError: Alternate form (#) not allowed in string ' +
    'format specifier"]',
    '["", "_=.3E", "!ValueError: Unknown format code ''E'' for object o' +
    'f type ''str''"]',
    '["", "\u4e2d^ z5_e", "!ValueError: Unknown format code ''e'' for o' +
    'bject of type ''str''"]',
    '["", "{<+#020dd", "!ValueError: Invalid format specifier ''{<+#020' +
    'dd'' for object of type ''str''"]',
    '["", "*<s", ""]',
    '["", " .1s", "!ValueError: Space not allowed in string format spec' +
    'ifier"]',
    '["", "0__.1''", "!ValueError: Invalid format specifier ''0__.1''''' +
    ' for object of type ''str''"]',
    '["", "20,F", "!ValueError: Unknown format code ''F'' for object of' +
    ' type ''str''"]',
    '["", " 0_,f", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "#20.x", "!ValueError: Format specifier missing precision"]',
    '["", "==1.r", "!ValueError: Format specifier missing precision"]',
    '["", ".3c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["", "^12q9", "!ValueError: Invalid format specifier ''^12q9'' for' +
    ' object of type ''str''"]',
    '["", "#0__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '["", ">-.E", "!ValueError: Format specifier missing precision"]',
    '["", ">.3{", "!ValueError: Unknown format code ''{'' for object of' +
    ' type ''str''"]',
    '["", "{<.0d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''str''"]',
    '["", "z>-#5.25%", "!ValueError: Unknown format code ''%'' for obje' +
    'ct of type ''str''"]',
    '["", "", ""]',
    '["", "= #.0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''str''"]',
    '["", "20_F", "!ValueError: Unknown format code ''F'' for object of' +
    ' type ''str''"]',
    '["", "20_,s", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "20_c", "!ValueError: Cannot specify ''_'' with ''c''."]',
    '["", ".0d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''str''"]',
    '["", "^#.1d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''str''"]',
    '["", "==#_.F", "!ValueError: Format specifier missing precision"]',
    '["", "0E", "!ValueError: Unknown format code ''E'' for object of t' +
    'ype ''str''"]',
    '["", "12", "            "]',
    '["", "0X", "!ValueError: Unknown format code ''X'' for object of t' +
    'ype ''str''"]',
    '["", "*<1.17G", "!ValueError: Unknown format code ''G'' for object' +
    ' of type ''str''"]',
    '["", "+#012.F", "!ValueError: Format specifier missing precision"]',
    '["", "z1.", "!ValueError: Format specifier missing precision"]',
    '["", "#d", "!ValueError: Unknown format code ''d'' for object of t' +
    'ype ''str''"]',
    '["", "#.17x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''str''"]',
    '["", "20G", "!ValueError: Unknown format code ''G'' for object of ' +
    'type ''str''"]',
    '["", "\u4e2d^01.3g", "!ValueError: Unknown format code ''g'' for o' +
    'bject of type ''str''"]',
    '["", ",,g", "!ValueError: Invalid format specifier '',,g'' for obj' +
    'ect of type ''str''"]',
    '["", "+#0.3G", "!ValueError: Unknown format code ''G'' for object ' +
    'of type ''str''"]',
    '["", "#5g", "!ValueError: Unknown format code ''g'' for object of ' +
    'type ''str''"]',
    '["", "0", ""]',
    '["", "5_.25g", "!ValueError: Unknown format code ''g'' for object ' +
    'of type ''str''"]',
    '["", ">0", ""]',
    '["", "z#0%", "!ValueError: Unknown format code ''%'' for object of' +
    ' type ''str''"]',
    '["", " #.25e", "!ValueError: Unknown format code ''e'' for object ' +
    'of type ''str''"]',
    '["", "*<05.0G", "!ValueError: Unknown format code ''G'' for object' +
    ' of type ''str''"]',
    '["", "{<12d", "!ValueError: Unknown format code ''d'' for object o' +
    'f type ''str''"]',
    '["", "0>#1G", "!ValueError: Unknown format code ''G'' for object o' +
    'f type ''str''"]',
    '["", "20.3X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''str''"]',
    '["", " f", "!ValueError: Unknown format code ''f'' for object of t' +
    'ype ''str''"]',
    '["", "z5g", "!ValueError: Unknown format code ''g'' for object of ' +
    'type ''str''"]',
    '["", "==.25%", "!ValueError: Unknown format code ''%'' for object ' +
    'of type ''str''"]',
    '["", "_=05,x", "!ValueError: Cannot specify '','' with ''x''."]',
    '["", "b", "!ValueError: Unknown format code ''b'' for object of ty' +
    'pe ''str''"]',
    '["", "#01n", "!ValueError: Unknown format code ''n'' for object of' +
    ' type ''str''"]',
    '["", ">,''", "!ValueError: Cannot specify '','' with ''''''."]',
    '["", ">020", "00000000000000000000"]',
    '["", " #1b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''str''"]',
    '["", "<0%", "!ValueError: Unknown format code ''%'' for object of ' +
    'type ''str''"]',
    '["", "01_,n", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "-12_x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''str''"]',
    '["", "F", "!ValueError: Unknown format code ''F'' for object of ty' +
    'pe ''str''"]',
    '["", "+z#d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''str''"]',
    '["", "12x", "!ValueError: Unknown format code ''x'' for object of ' +
    'type ''str''"]',
    '["", "1_", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '["", "0>f", "!ValueError: Unknown format code ''f'' for object of ' +
    'type ''str''"]',
    '["", "d", "!ValueError: Unknown format code ''d'' for object of ty' +
    'pe ''str''"]',
    '["", " #0,_%", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["", "z1c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["", "-20.25f", "!ValueError: Unknown format code ''f'' for object' +
    ' of type ''str''"]',
    '["", " z5.0f", "!ValueError: Unknown format code ''f'' for object ' +
    'of type ''str''"]',
    '["", " 1__F", "!ValueError: Invalid format specifier '' 1__F'' for' +
    ' object of type ''str''"]',
    '["", "_,c", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "0>#5.25e", "!ValueError: Unknown format code ''e'' for objec' +
    't of type ''str''"]',
    '["", "#12", "!ValueError: Alternate form (#) not allowed in string' +
    ' format specifier"]',
    '["", "#n", "!ValueError: Unknown format code ''n'' for object of t' +
    'ype ''str''"]',
    '["", " G", "!ValueError: Unknown format code ''G'' for object of t' +
    'ype ''str''"]',
    '["", "=E", "!ValueError: Unknown format code ''E'' for object of t' +
    'ype ''str''"]',
    '["", "#5x", "!ValueError: Unknown format code ''x'' for object of ' +
    'type ''str''"]',
    '["", "*<0.1", ""]',
    '["", "+z.25s", "!ValueError: Sign not allowed in string format spe' +
    'cifier"]',
    '["", "-20", "!ValueError: Sign not allowed in string format specif' +
    'ier"]',
    '["", "-20o", "!ValueError: Unknown format code ''o'' for object of' +
    ' type ''str''"]',
    '["", "", ""]',
    '["", ",_.0o", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "==__f", "!ValueError: Invalid format specifier ''==__f'' for' +
    ' object of type ''str''"]',
    '["", "1_,F", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["", "1.17f", "!ValueError: Unknown format code ''f'' for object o' +
    'f type ''str''"]',
    '["", "020.17dd", "!ValueError: Invalid format specifier ''020.17dd' +
    ''' for object of type ''str''"]',
    '["", "12n", "!ValueError: Unknown format code ''n'' for object of ' +
    'type ''str''"]',
    '["", ".17E", "!ValueError: Unknown format code ''E'' for object of' +
    ' type ''str''"]',
    '["", "^-1,f", "!ValueError: Unknown format code ''f'' for object o' +
    'f type ''str''"]',
    '["", "20d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''str''"]',
    '["a", "==12c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''str''"]',
    '["a", "0e", "!ValueError: Unknown format code ''e'' for object of ' +
    'type ''str''"]',
    '["a", "1c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["a", "<#12,_", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '["a", "+12c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''str''"]',
    '["a", "^ #.25X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''str''"]',
    '["a", "12s", "a           "]',
    '["a", "z1b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''str''"]',
    '["a", "-12n", "!ValueError: Unknown format code ''n'' for object o' +
    'f type ''str''"]',
    '["a", " 0%", "!ValueError: Unknown format code ''%'' for object of' +
    ' type ''str''"]',
    '["a", "==+5g", "!ValueError: Unknown format code ''g'' for object ' +
    'of type ''str''"]',
    '["a", "#__.17n", "!ValueError: Invalid format specifier ''#__.17n''' +
    ' for object of type ''str''"]',
    '["a", " 0.0o", "!ValueError: Unknown format code ''o'' for object ' +
    'of type ''str''"]',
    '["a", "+g", "!ValueError: Unknown format code ''g'' for object of ' +
    'type ''str''"]',
    '["a", "#20c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''str''"]',
    '["a", "12__dd", "!ValueError: Invalid format specifier ''12__dd'' ' +
    'for object of type ''str''"]',
    '["a", "20_,o", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["a", "X", "!ValueError: Unknown format code ''X'' for object of t' +
    'ype ''str''"]',
    '["a", "-.25s", "!ValueError: Sign not allowed in string format spe' +
    'cifier"]',
    '["a", ">#01x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''str''"]',
    '["a", "^1.1s", "a"]',
    '["a", ".1g", "!ValueError: Unknown format code ''g'' for object of' +
    ' type ''str''"]',
    '["a", "0>,,o", "!ValueError: Invalid format specifier ''0>,,o'' fo' +
    'r object of type ''str''"]',
    '["a", " dd", "!ValueError: Invalid format specifier '' dd'' for ob' +
    'ject of type ''str''"]',
    '["a", "-5d", "!ValueError: Unknown format code ''d'' for object of' +
    ' type ''str''"]',
    '["a", "__", "!ValueError: Cannot specify ''_'' with ''_''."]',
    '["a", " .3F", "!ValueError: Unknown format code ''F'' for object o' +
    'f type ''str''"]',
    '["a", " 20,", "!ValueError: Cannot specify '','' with ''s''."]',
    '["a", "+,_F", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["a", "_= #1g", "!ValueError: Unknown format code ''g'' for object' +
    ' of type ''str''"]',
    '["a", "+d", "!ValueError: Unknown format code ''d'' for object of ' +
    'type ''str''"]',
    '["a", "z>z5E", "!ValueError: Unknown format code ''E'' for object ' +
    'of type ''str''"]',
    '["a", "==#.17E", "!ValueError: Unknown format code ''E'' for objec' +
    't of type ''str''"]',
    '["a", "1", "a"]',
    '["a", "5,F", "!ValueError: Unknown format code ''F'' for object of' +
    ' type ''str''"]',
    '["a", "_=5__%", "!ValueError: Invalid format specifier ''_=5__%'' ' +
    'for object of type ''str''"]',
    '["a", "#c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["a", "+#05.17g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["a", "020", "a0000000000000000000"]',
    '["a", "12.1", "a           "]',
    '["a", ">#5,.1n", "!ValueError: Cannot specify '','' with ''n''."]',
    '["a", "20", "a                   "]',
    '["a", "+20o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''str''"]',
    '["a", " 20g", "!ValueError: Unknown format code ''g'' for object o' +
    'f type ''str''"]',
    '["a", "^1.0e", "!ValueError: Unknown format code ''e'' for object ' +
    'of type ''str''"]',
    '["a", "+#1b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''str''"]',
    '["a", "_=-#", "!ValueError: Sign not allowed in string format spec' +
    'ifier"]',
    '["a", "1X", "!ValueError: Unknown format code ''X'' for object of ' +
    'type ''str''"]',
    '["a", "<+0%", "!ValueError: Unknown format code ''%'' for object o' +
    'f type ''str''"]',
    '["a", "0>012E", "!ValueError: Unknown format code ''E'' for object' +
    ' of type ''str''"]',
    '["a", "==-.3", "!ValueError: Sign not allowed in string format spe' +
    'cifier"]',
    '["a", "_=b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''str''"]',
    '["a", "12,_e", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["a", "z>.0s", ""]',
    '["a", ",_X", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["a", "#05c", "!ValueError: Unknown format code ''c'' for object o' +
    'f type ''str''"]',
    '["a", "012,,.17", "!ValueError: Invalid format specifier ''012,,.1' +
    '7'' for object of type ''str''"]',
    '["a", "\u4e2d^z0F", "!ValueError: Unknown format code ''F'' for ob' +
    'ject of type ''str''"]',
    '["a", "< 0x", "!ValueError: Unknown format code ''x'' for object o' +
    'f type ''str''"]',
    '["a", ".17f", "!ValueError: Unknown format code ''f'' for object o' +
    'f type ''str''"]',
    '["a", "0.3%", "!ValueError: Unknown format code ''%'' for object o' +
    'f type ''str''"]',
    '["a", "0>5.0E", "!ValueError: Unknown format code ''E'' for object' +
    ' of type ''str''"]',
    '["a", "z> #0F", "!ValueError: Unknown format code ''F'' for object' +
    ' of type ''str''"]',
    '["a", "{<-20", "!ValueError: Sign not allowed in string format spe' +
    'cifier"]',
    '["a", "*<z#.0e", "!ValueError: Unknown format code ''e'' for objec' +
    't of type ''str''"]',
    '["a", "5", "a    "]',
    '["a", "+#020_,o", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["a", "01X", "!ValueError: Unknown format code ''X'' for object of' +
    ' type ''str''"]',
    '["a", "==20", "!ValueError: ''='' alignment not allowed in string ' +
    'format specifier"]',
    '["a", "z0", "!ValueError: Negative zero coercion (z) not allowed i' +
    'n string format specifier"]',
    '["a", "\u4e2d^0__%", "!ValueError: Invalid format specifier ''\u4e' +
    '2d^0__%'' for object of type ''str''"]',
    '["a", "==+12.1G", "!ValueError: Unknown format code ''G'' for obje' +
    'ct of type ''str''"]',
    '["a", "0>5n", "!ValueError: Unknown format code ''n'' for object o' +
    'f type ''str''"]',
    '["a", "\u4e2d^n", "!ValueError: Unknown format code ''n'' for obje' +
    'ct of type ''str''"]',
    '["a", "zc", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["a", "+1x", "!ValueError: Unknown format code ''x'' for object of' +
    ' type ''str''"]',
    '["a", "01,", "!ValueError: Cannot specify '','' with ''s''."]',
    '["a", "<z0f", "!ValueError: Unknown format code ''f'' for object o' +
    'f type ''str''"]',
    '["a", "20n", "!ValueError: Unknown format code ''n'' for object of' +
    ' type ''str''"]',
    '["a", " 012", "!ValueError: Space not allowed in string format spe' +
    'cifier"]',
    '["a", "+12,,.x", "!ValueError: Invalid format specifier ''+12,,.x''' +
    ' for object of type ''str''"]',
    '["a", "20.", "!ValueError: Format specifier missing precision"]',
    '["a", ",_.1o", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["a", "0__F", "!ValueError: Invalid format specifier ''0__F'' for ' +
    'object of type ''str''"]',
    '["a", "12,_d", "!ValueError: Cannot specify both '','' and ''_''."' +
    ']',
    '["a", "\u4e2d^z12c", "!ValueError: Unknown format code ''c'' for o' +
    'bject of type ''str''"]',
    '["a", "=5c", "!ValueError: Unknown format code ''c'' for object of' +
    ' type ''str''"]',
    '["a", "012_.f", "!ValueError: Format specifier missing precision"]',
    '["a", "z,_.25b", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["a", "5c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["a", "5,.17%", "!ValueError: Unknown format code ''%'' for object' +
    ' of type ''str''"]',
    '["a", " ", "!ValueError: Space not allowed in string format specif' +
    'ier"]',
    '["a", "12b", "!ValueError: Unknown format code ''b'' for object of' +
    ' type ''str''"]',
    '["a", "_=1F", "!ValueError: Unknown format code ''F'' for object o' +
    'f type ''str''"]',
    '["a", ">+,n", "!ValueError: Cannot specify '','' with ''n''."]',
    '["a", "z__%", "!ValueError: Invalid format specifier ''z__%'' for ' +
    'object of type ''str''"]',
    '["a", "05__.25%", "!ValueError: Invalid format specifier ''05__.25' +
    '%'' for object of type ''str''"]',
    '["a", " #5.25n", "!ValueError: Unknown format code ''n'' for objec' +
    't of type ''str''"]',
    '["a", "b", "!ValueError: Unknown format code ''b'' for object of t' +
    'ype ''str''"]',
    '["a", "z20", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in string format specifier"]',
    '["a", "==1o", "!ValueError: Unknown format code ''o'' for object o' +
    'f type ''str''"]',
    '["a", "#020F", "!ValueError: Unknown format code ''F'' for object ' +
    'of type ''str''"]',
    '["a", " 05b", "!ValueError: Unknown format code ''b'' for object o' +
    'f type ''str''"]',
    '["a", "-20_,q9", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["a", "+#G", "!ValueError: Unknown format code ''G'' for object of' +
    ' type ''str''"]',
    '["a", "-#0,_g", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '["a", "z>.0e", "!ValueError: Unknown format code ''e'' for object ' +
    'of type ''str''"]',
    '["a", "#020X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''str''"]',
    '["a", "#.3F", "!ValueError: Unknown format code ''F'' for object o' +
    'f type ''str''"]',
    '["a", "0__.17", "!ValueError: Invalid format specifier ''0__.17'' ' +
    'for object of type ''str''"]',
    '["a", "^z12,_.17{", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["a", "=12X", "!ValueError: Unknown format code ''X'' for object o' +
    'f type ''str''"]',
    '["a", "\u4e2d^.17E", "!ValueError: Unknown format code ''E'' for o' +
    'bject of type ''str''"]',
    '["a", "-#12_,.17G", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["a", "\u4e2d^z#05,E", "!ValueError: Unknown format code ''E'' for' +
    ' object of type ''str''"]',
    '["a", " 0s", "!ValueError: Space not allowed in string format spec' +
    'ifier"]',
    '["a", ",_.25n", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '["a", "0> #s", "!ValueError: Space not allowed in string format sp' +
    'ecifier"]',
    '["a", "+z1s", "!ValueError: Sign not allowed in string format spec' +
    'ifier"]',
    '["a", "z#s", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in string format specifier"]',
    '["a", "_=+z5", "!ValueError: Sign not allowed in string format spe' +
    'cifier"]',
    '["a", "x", "!ValueError: Unknown format code ''x'' for object of t' +
    'ype ''str''"]',
    '["a", "-,_s", "!ValueError: Cannot specify both '','' and ''_''."]',
    '["a", "20", "a                   "]',
    '["a", "z12e", "!ValueError: Unknown format code ''e'' for object o' +
    'f type ''str''"]',
    '["a", "5c", "!ValueError: Unknown format code ''c'' for object of ' +
    'type ''str''"]',
    '["a", "<-20,_n", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["a", "#_s", "!ValueError: Cannot specify ''_'' with ''s''."]',
    '["a", "*<0e", "!ValueError: Unknown format code ''e'' for object o' +
    'f type ''str''"]',
    '["a", "z>20", "zzzzzzzzzzzzzzzzzzza"]',
    '["hello", "z>020F", "!ValueError: Unknown format code ''F'' for ob' +
    'ject of type ''str''"]',
    '["hello", "<_X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''str''"]',
    '["hello", "*<012o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''str''"]',
    '["hello", "5.25", "hello"]',
    '["hello", "<x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''str''"]',
    '["hello", "\u4e2d^ ,d", "!ValueError: Unknown format code ''d'' fo' +
    'r object of type ''str''"]',
    '["hello", "c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''str''"]',
    '["hello", "{<e", "!ValueError: Unknown format code ''e'' for objec' +
    't of type ''str''"]',
    '["hello", "20b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''str''"]',
    '["hello", " 5b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''str''"]',
    '["hello", " .17s", "!ValueError: Space not allowed in string forma' +
    't specifier"]',
    '["hello", "z,_.0c", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["hello", " 012s", "!ValueError: Space not allowed in string forma' +
    't specifier"]',
    '["hello", "012E", "!ValueError: Unknown format code ''E'' for obje' +
    'ct of type ''str''"]',
    '["hello", "020.0''", "!ValueError: Unknown format code '''''' for ' +
    'object of type ''str''"]',
    '["hello", "#12g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["hello", "0>#,n", "!ValueError: Cannot specify '','' with ''n''."' +
    ']',
    '["hello", "*<,,E", "!ValueError: Invalid format specifier ''*<,,E''' +
    ' for object of type ''str''"]',
    '["hello", "== #1G", "!ValueError: Unknown format code ''G'' for ob' +
    'ject of type ''str''"]',
    '["hello", "20.3x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''str''"]',
    '["hello", "f", "!ValueError: Unknown format code ''f'' for object ' +
    'of type ''str''"]',
    '["hello", "x", "!ValueError: Unknown format code ''x'' for object ' +
    'of type ''str''"]',
    '["hello", "^0dd", "!ValueError: Invalid format specifier ''^0dd'' ' +
    'for object of type ''str''"]',
    '["hello", "0o", "!ValueError: Unknown format code ''o'' for object' +
    ' of type ''str''"]',
    '["hello", "==+#,_.1o", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '["hello", "q9", "!ValueError: Invalid format specifier ''q9'' for ' +
    'object of type ''str''"]',
    '["hello", "==5.3n", "!ValueError: Unknown format code ''n'' for ob' +
    'ject of type ''str''"]',
    '["hello", "=x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''str''"]',
    '["hello", "==01,_E", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["hello", ".f", "!ValueError: Format specifier missing precision"]',
    '["hello", "*<+12o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''str''"]',
    '["hello", "", "hello"]',
    '["hello", "z>z0__.17%", "!ValueError: Invalid format specifier ''z' +
    '>z0__.17%'' for object of type ''str''"]',
    '["hello", "*< c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''str''"]',
    '["hello", "+05,_.3E", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["hello", "<.17b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''str''"]',
    '["hello", "0>12.0F", "!ValueError: Unknown format code ''F'' for o' +
    'bject of type ''str''"]',
    '["hello", "== #20s", "!ValueError: Space not allowed in string for' +
    'mat specifier"]',
    '["hello", "__x", "!ValueError: Invalid format specifier ''__x'' fo' +
    'r object of type ''str''"]',
    '["hello", "=12.d", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '["hello", "1s", "hello"]',
    '["hello", "5", "hello"]',
    '["hello", "zx", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''str''"]',
    '["hello", "#.25G", "!ValueError: Unknown format code ''G'' for obj' +
    'ect of type ''str''"]',
    '["hello", "==z_,o", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["hello", "zG", "!ValueError: Unknown format code ''G'' for object' +
    ' of type ''str''"]',
    '["hello", ">12n", "!ValueError: Unknown format code ''n'' for obje' +
    'ct of type ''str''"]',
    '["hello", "5e", "!ValueError: Unknown format code ''e'' for object' +
    ' of type ''str''"]',
    '["hello", "#x", "!ValueError: Unknown format code ''x'' for object' +
    ' of type ''str''"]',
    '["hello", "{<-1.3F", "!ValueError: Unknown format code ''F'' for o' +
    'bject of type ''str''"]',
    '["hello", "+#20,_.0e", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '["hello", " 5,,b", "!ValueError: Invalid format specifier '' 5,,b''' +
    ' for object of type ''str''"]',
    '["hello", ">5,_.1b", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["hello", "", "hello"]',
    '["hello", "1.0%", "!ValueError: Unknown format code ''%'' for obje' +
    'ct of type ''str''"]',
    '["hello", "{< z#020r", "!ValueError: Unknown format code ''r'' for' +
    ' object of type ''str''"]',
    '["hello", "12_X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''str''"]',
    '["hello", "g", "!ValueError: Unknown format code ''g'' for object ' +
    'of type ''str''"]',
    '["hello", "+01g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["hello", "c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''str''"]',
    '["hello", "z,_dd", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["hello", "+z#b", "!ValueError: Unknown format code ''b'' for obje' +
    'ct of type ''str''"]',
    '["hello", "_=+_.3c", "!ValueError: Cannot specify ''_'' with ''c''' +
    '."]',
    '["hello", "20E", "!ValueError: Unknown format code ''E'' for objec' +
    't of type ''str''"]',
    '["hello", "#0", "!ValueError: Alternate form (#) not allowed in st' +
    'ring format specifier"]',
    '["hello", "+%", "!ValueError: Unknown format code ''%'' for object' +
    ' of type ''str''"]',
    '["hello", "==05X", "!ValueError: Unknown format code ''X'' for obj' +
    'ect of type ''str''"]',
    '["hello", "#5,_X", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["hello", "05.0d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''str''"]',
    '["hello", "=n", "!ValueError: Unknown format code ''n'' for object' +
    ' of type ''str''"]',
    '["hello", "0>5e", "!ValueError: Unknown format code ''e'' for obje' +
    'ct of type ''str''"]',
    '["hello", "^ 5d", "!ValueError: Unknown format code ''d'' for obje' +
    'ct of type ''str''"]',
    '["hello", "5.3", "hel  "]',
    '["hello", "> .o", "!ValueError: Format specifier missing precision' +
    '"]',
    '["hello", "\u4e2d^g", "!ValueError: Unknown format code ''g'' for ' +
    'object of type ''str''"]',
    '["hello", ">12_,.1b", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["hello", "<012.3%", "!ValueError: Unknown format code ''%'' for o' +
    'bject of type ''str''"]',
    '["hello", "020.e", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '["hello", ">z5c", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''str''"]',
    '["hello", ">12", "       hello"]',
    '["hello", "+05", "!ValueError: Sign not allowed in string format s' +
    'pecifier"]',
    '["hello", ".3", "hel"]',
    '["hello", "+#,_F", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["hello", ">+,.25E", "!ValueError: Unknown format code ''E'' for o' +
    'bject of type ''str''"]',
    '["hello", "5d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''str''"]',
    '["hello", "0''", "!ValueError: Unknown format code '''''' for obje' +
    'ct of type ''str''"]',
    '["hello", "z1c", "!ValueError: Unknown format code ''c'' for objec' +
    't of type ''str''"]',
    '["hello", ".17e", "!ValueError: Unknown format code ''e'' for obje' +
    'ct of type ''str''"]',
    '["hello", "==01", "!ValueError: ''='' alignment not allowed in str' +
    'ing format specifier"]',
    '["hello", "z>1F", "!ValueError: Unknown format code ''F'' for obje' +
    'ct of type ''str''"]',
    '["hello", "z__e", "!ValueError: Invalid format specifier ''z__e'' ' +
    'for object of type ''str''"]',
    '["hello", "^-#g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["hello", "12_X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''str''"]',
    '["hello", " 0.0E", "!ValueError: Unknown format code ''E'' for obj' +
    'ect of type ''str''"]',
    '["hello", "_=#,.0g", "!ValueError: Unknown format code ''g'' for o' +
    'bject of type ''str''"]',
    '["hello", "_= #0o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''str''"]',
    '["hello", ",_", "!ValueError: Cannot specify both '','' and ''_''.' +
    '"]',
    '["hello", "-1E", "!ValueError: Unknown format code ''E'' for objec' +
    't of type ''str''"]',
    '["hello", "e", "!ValueError: Unknown format code ''e'' for object ' +
    'of type ''str''"]',
    '["hello", "12{", "!ValueError: Unknown format code ''{'' for objec' +
    't of type ''str''"]',
    '["hello", "<20,s", "!ValueError: Cannot specify '','' with ''s''."' +
    ']',
    '["hello", "0__G", "!ValueError: Invalid format specifier ''0__G'' ' +
    'for object of type ''str''"]',
    '["hello", "z20.3F", "!ValueError: Unknown format code ''F'' for ob' +
    'ject of type ''str''"]',
    '["hello", "_=0e", "!ValueError: Unknown format code ''e'' for obje' +
    'ct of type ''str''"]',
    '["hello", "{<zc", "!ValueError: Unknown format code ''c'' for obje' +
    'ct of type ''str''"]',
    '["hello", "_=+0o", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''str''"]',
    '["hello", "0.3E", "!ValueError: Unknown format code ''E'' for obje' +
    'ct of type ''str''"]',
    '["hello", "^5n", "!ValueError: Unknown format code ''n'' for objec' +
    't of type ''str''"]',
    '["hello", "z5.3x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''str''"]',
    '["hello", "z12g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["hello", "{<+020''", "!ValueError: Unknown format code '''''' for' +
    ' object of type ''str''"]',
    '["hello", "0>b", "!ValueError: Unknown format code ''b'' for objec' +
    't of type ''str''"]',
    '["hello", "-G", "!ValueError: Unknown format code ''G'' for object' +
    ' of type ''str''"]',
    '["hello", "_=.17%", "!ValueError: Unknown format code ''%'' for ob' +
    'ject of type ''str''"]',
    '["hello", "", "hello"]',
    '["hello", ">.25f", "!ValueError: Unknown format code ''f'' for obj' +
    'ect of type ''str''"]',
    '["hello", "", "hello"]',
    '["hello", "%", "!ValueError: Unknown format code ''%'' for object ' +
    'of type ''str''"]',
    '["hello", "12X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''str''"]',
    '["hello", "1.3X", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''str''"]',
    '["hello", "-z12G", "!ValueError: Unknown format code ''G'' for obj' +
    'ect of type ''str''"]',
    '["hello", "=01__E", "!ValueError: Invalid format specifier ''=01__' +
    'E'' for object of type ''str''"]',
    '["hello", ">-5,,E", "!ValueError: Invalid format specifier ''>-5,,' +
    'E'' for object of type ''str''"]',
    '["hello", "\u4e2d^#1.25", "!ValueError: Alternate form (#) not all' +
    'owed in string format specifier"]',
    '["hello", "*<#,,.17f", "!ValueError: Invalid format specifier ''*<' +
    '#,,.17f'' for object of type ''str''"]',
    '["hello", "-0", "!ValueError: Sign not allowed in string format sp' +
    'ecifier"]',
    '["hello", "^05_,.25n", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '["hello", "+#20b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''str''"]',
    '["hello", "*<-0_,c", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["hello", "020", "hello000000000000000"]',
    '["\u00e9\u4e2d", "_,x", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '["\u00e9\u4e2d", "+020e", "!ValueError: Unknown format code ''e'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "_=z20_,\t", "!ValueError: Cannot specify both ''' +
    ','' and ''_''."]',
    '["\u00e9\u4e2d", ",_.25s", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '["\u00e9\u4e2d", "z> 020d", "!ValueError: Unknown format code ''d''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "0__c", "!ValueError: Invalid format specifier ''' +
    '0__c'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "20E", "!ValueError: Unknown format code ''E'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "12", "\u00e9\u4e2d          "]',
    '["\u00e9\u4e2d", "o", "!ValueError: Unknown format code ''o'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "0>z012,_.1F", "!ValueError: Cannot specify both ' +
    ''','' and ''_''."]',
    '["\u00e9\u4e2d", "#E", "!ValueError: Unknown format code ''E'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "^0,.3f", "!ValueError: Unknown format code ''f''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", ".0o", "!ValueError: Unknown format code ''o'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "b", "!ValueError: Unknown format code ''b'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "0>z#1E", "!ValueError: Unknown format code ''E''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "012o", "!ValueError: Unknown format code ''o'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "0>+.0r", "!ValueError: Unknown format code ''r''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "z", "!ValueError: Negative zero coercion (z) not' +
    ' allowed in string format specifier"]',
    '["\u00e9\u4e2d", "*<+20.G", "!ValueError: Format specifier missing' +
    ' precision"]',
    '["\u00e9\u4e2d", "20%", "!ValueError: Unknown format code ''%'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "\u4e2d^1.17X", "!ValueError: Unknown format code' +
    ' ''X'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "+o", "!ValueError: Unknown format code ''o'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "^", "\u00e9\u4e2d"]',
    '["\u00e9\u4e2d", "_=5_,F", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '["\u00e9\u4e2d", "*<#5o", "!ValueError: Unknown format code ''o'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "#20,s", "!ValueError: Cannot specify '','' with ' +
    '''s''."]',
    '["\u00e9\u4e2d", ">#.3E", "!ValueError: Unknown format code ''E'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "+z_,d", "!ValueError: Cannot specify both '','' ' +
    'and ''_''."]',
    '["\u00e9\u4e2d", "20", "\u00e9\u4e2d                  "]',
    '["\u00e9\u4e2d", "{< 01,,.0G", "!ValueError: Invalid format specif' +
    'ier ''{< 01,,.0G'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "z0c", "!ValueError: Unknown format code ''c'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", " z#020", "!ValueError: Space not allowed in stri' +
    'ng format specifier"]',
    '["\u00e9\u4e2d", "", "\u00e9\u4e2d"]',
    '["\u00e9\u4e2d", "_= 012n", "!ValueError: Unknown format code ''n''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "0.1", "\u00e9"]',
    '["\u00e9\u4e2d", "#20", "!ValueError: Alternate form (#) not allow' +
    'ed in string format specifier"]',
    '["\u00e9\u4e2d", "+.1d", "!ValueError: Unknown format code ''d'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "*< #1s", "!ValueError: Space not allowed in stri' +
    'ng format specifier"]',
    '["\u00e9\u4e2d", "_=-g", "!ValueError: Unknown format code ''g'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "z>,_%", "!ValueError: Cannot specify both '','' ' +
    'and ''_''."]',
    '["\u00e9\u4e2d", "-0_,.17d", "!ValueError: Cannot specify both '',' +
    ''' and ''_''."]',
    '["\u00e9\u4e2d", "20,,%", "!ValueError: Invalid format specifier ''' +
    '20,,%'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "0,_E", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '["\u00e9\u4e2d", ">E", "!ValueError: Unknown format code ''E'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "_=-z#5f", "!ValueError: Unknown format code ''f''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "<+z.0f", "!ValueError: Unknown format code ''f''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "_=z#12%", "!ValueError: Unknown format code ''%''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "f", "!ValueError: Unknown format code ''f'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "<z1G", "!ValueError: Unknown format code ''G'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "20__c", "!ValueError: Invalid format specifier ''' +
    '20__c'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "c", "!ValueError: Unknown format code ''c'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "==#0X", "!ValueError: Unknown format code ''X'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "^0,,d", "!ValueError: Invalid format specifier ''' +
    '^0,,d'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "<020s", "\u00e9\u4e2d000000000000000000"]',
    '["\u00e9\u4e2d", "#20%", "!ValueError: Unknown format code ''%'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "z,_x", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '["\u00e9\u4e2d", "20d", "!ValueError: Unknown format code ''d'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "^-0X", "!ValueError: Unknown format code ''X'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "g", "!ValueError: Unknown format code ''g'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", " 0c", "!ValueError: Unknown format code ''c'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "{<#12g", "!ValueError: Unknown format code ''g''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "G", "!ValueError: Unknown format code ''G'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", ".17", "\u00e9\u4e2d"]',
    '["\u00e9\u4e2d", "z", "!ValueError: Negative zero coercion (z) not' +
    ' allowed in string format specifier"]',
    '["\u00e9\u4e2d", "+1,,e", "!ValueError: Invalid format specifier ''' +
    '+1,,e'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "{<0''", "!ValueError: Unknown format code ''''''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "z#.f", "!ValueError: Format specifier missing pr' +
    'ecision"]',
    '["\u00e9\u4e2d", "\u4e2d^z.17b", "!ValueError: Unknown format code' +
    ' ''b'' for object of type ''str''"]',
    '["\u00e9\u4e2d", ">-20o", "!ValueError: Unknown format code ''o'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "{<_x", "!ValueError: Unknown format code ''x'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "12x", "!ValueError: Unknown format code ''x'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "+20b", "!ValueError: Unknown format code ''b'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "G", "!ValueError: Unknown format code ''G'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "*<-%", "!ValueError: Unknown format code ''%'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "#20__%", "!ValueError: Invalid format specifier ' +
    '''#20__%'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "x", "!ValueError: Unknown format code ''x'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "*<12,,", "!ValueError: Cannot specify '','' with' +
    ' '',''."]',
    '["\u00e9\u4e2d", "-0.17%", "!ValueError: Unknown format code ''%''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "#20g", "!ValueError: Unknown format code ''g'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "20c", "!ValueError: Unknown format code ''c'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "_=z12b", "!ValueError: Unknown format code ''b''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "20,s", "!ValueError: Cannot specify '','' with ''' +
    's''."]',
    '["\u00e9\u4e2d", "_f", "!ValueError: Unknown format code ''f'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "#0__X", "!ValueError: Invalid format specifier ''' +
    '#0__X'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "==X", "!ValueError: Unknown format code ''X'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "n", "!ValueError: Unknown format code ''n'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "12n", "!ValueError: Unknown format code ''n'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "<12.e", "!ValueError: Format specifier missing p' +
    'recision"]',
    '["\u00e9\u4e2d", "#e", "!ValueError: Unknown format code ''e'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "_,o", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '["\u00e9\u4e2d", ">z#_,s", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '["\u00e9\u4e2d", "z> 20F", "!ValueError: Unknown format code ''F''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "-12e", "!ValueError: Unknown format code ''e'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "12.3c", "!ValueError: Unknown format code ''c'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", " 05__G", "!ValueError: Invalid format specifier ' +
    ''' 05__G'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "f", "!ValueError: Unknown format code ''f'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "zF", "!ValueError: Unknown format code ''F'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "*<+20.25x", "!ValueError: Unknown format code ''' +
    'x'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "{<5.G", "!ValueError: Format specifier missing p' +
    'recision"]',
    '["\u00e9\u4e2d", "\u4e2d^#12c", "!ValueError: Unknown format code ' +
    '''c'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "\u4e2d^-_\t", "!ValueError: Cannot specify ''_''' +
    ' with ''\\x9''."]',
    '["\u00e9\u4e2d", "0x", "!ValueError: Unknown format code ''x'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "-#,f", "!ValueError: Unknown format code ''f'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "z#20d", "!ValueError: Unknown format code ''d'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "-#012b", "!ValueError: Unknown format code ''b''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "0.17c", "!ValueError: Unknown format code ''c'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "20f", "!ValueError: Unknown format code ''f'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "==", "!ValueError: ''='' alignment not allowed i' +
    'n string format specifier"]',
    '["\u00e9\u4e2d", "1.17d", "!ValueError: Unknown format code ''d'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "_=z#12.3d", "!ValueError: Unknown format code ''' +
    'd'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "-12%", "!ValueError: Unknown format code ''%'' f' +
    'or object of type ''str''"]',
    '["\u00e9\u4e2d", "==G", "!ValueError: Unknown format code ''G'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "-#12_,X", "!ValueError: Cannot specify both '',''' +
    ' and ''_''."]',
    '["\u00e9\u4e2d", "=12", "!ValueError: ''='' alignment not allowed ' +
    'in string format specifier"]',
    '["\u00e9\u4e2d", ",f", "!ValueError: Unknown format code ''f'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", " f", "!ValueError: Unknown format code ''f'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "0>12.1d", "!ValueError: Unknown format code ''d''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", ",_", "!ValueError: Cannot specify both '','' and' +
    ' ''_''."]',
    '["\u00e9\u4e2d", "^+12n", "!ValueError: Unknown format code ''n'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", ">,E", "!ValueError: Unknown format code ''E'' fo' +
    'r object of type ''str''"]',
    '["\u00e9\u4e2d", "20,,x", "!ValueError: Invalid format specifier ''' +
    '20,,x'' for object of type ''str''"]',
    '["\u00e9\u4e2d", "1%", "!ValueError: Unknown format code ''%'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "z1", "!ValueError: Negative zero coercion (z) no' +
    't allowed in string format specifier"]',
    '["\u00e9\u4e2d", "#.17e", "!ValueError: Unknown format code ''e'' ' +
    'for object of type ''str''"]',
    '["\u00e9\u4e2d", "0n", "!ValueError: Unknown format code ''n'' for' +
    ' object of type ''str''"]',
    '["\u00e9\u4e2d", "-,_d", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '["\u00e9\u4e2d", "x", "!ValueError: Unknown format code ''x'' for ' +
    'object of type ''str''"]',
    '["\u00e9\u4e2d", "^-.17%", "!ValueError: Unknown format code ''%''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", "_=z#05g", "!ValueError: Unknown format code ''g''' +
    ' for object of type ''str''"]',
    '["\u00e9\u4e2d", " 12", "!ValueError: Space not allowed in string ' +
    'format specifier"]',
    '["it''s", "==z0g", "!ValueError: Unknown format code ''g'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "z>20", "zzzzzzzzzzzzzzzzit''s"]',
    '["it''s", " 012d", "!ValueError: Unknown format code ''d'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "#0E", "!ValueError: Unknown format code ''E'' for objec' +
    't of type ''str''"]',
    '["it''s", "0>,_.25f", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["it''s", "z>5.1", "zzzzi"]',
    '["it''s", "01", "it''s"]',
    '["it''s", "\u4e2d^+,_%", "!ValueError: Cannot specify both '','' a' +
    'nd ''_''."]',
    '["it''s", "12F", "!ValueError: Unknown format code ''F'' for objec' +
    't of type ''str''"]',
    '["it''s", "\u4e2d^-z#05d", "!ValueError: Unknown format code ''d''' +
    ' for object of type ''str''"]',
    '["it''s", "012.", "!ValueError: Format specifier missing precision' +
    '"]',
    '["it''s", "0>+o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''str''"]',
    '["it''s", " 20x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "12f", "!ValueError: Unknown format code ''f'' for objec' +
    't of type ''str''"]',
    '["it''s", "+020", "!ValueError: Sign not allowed in string format ' +
    'specifier"]',
    '["it''s", " 5.d", "!ValueError: Format specifier missing precision' +
    '"]',
    '["it''s", ".17n", "!ValueError: Unknown format code ''n'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "\u4e2d^,F", "!ValueError: Unknown format code ''F'' for' +
    ' object of type ''str''"]',
    '["it''s", " z#12F", "!ValueError: Unknown format code ''F'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "#n", "!ValueError: Unknown format code ''n'' for object' +
    ' of type ''str''"]',
    '["it''s", "5,e", "!ValueError: Unknown format code ''e'' for objec' +
    't of type ''str''"]',
    '["it''s", "-,_n", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "*<zX", "!ValueError: Unknown format code ''X'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "z>#020d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''str''"]',
    '["it''s", "z>z5,_f", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["it''s", "5,,.17o", "!ValueError: Invalid format specifier ''5,,.' +
    '17o'' for object of type ''str''"]',
    '["it''s", "^#.1", "!ValueError: Alternate form (#) not allowed in ' +
    'string format specifier"]',
    '["it''s", "{<12__.17g", "!ValueError: Invalid format specifier ''{' +
    '<12__.17g'' for object of type ''str''"]',
    '["it''s", "0>5.g", "!ValueError: Format specifier missing precisio' +
    'n"]',
    '["it''s", "-01o", "!ValueError: Unknown format code ''o'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "z> .17", "!ValueError: Space not allowed in string form' +
    'at specifier"]',
    '["it''s", "#01''", "!ValueError: Unknown format code '''''' for ob' +
    'ject of type ''str''"]',
    '["it''s", "0>12", "00000000it''s"]',
    '["it''s", "-1X", "!ValueError: Unknown format code ''X'' for objec' +
    't of type ''str''"]',
    '["it''s", "==#1,{", "!ValueError: Cannot specify '','' with ''{''.' +
    '"]',
    '["it''s", "5.0%", "!ValueError: Unknown format code ''%'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "#5n", "!ValueError: Unknown format code ''n'' for objec' +
    't of type ''str''"]',
    '["it''s", "0E", "!ValueError: Unknown format code ''E'' for object' +
    ' of type ''str''"]',
    '["it''s", "0>12__", "!ValueError: Cannot specify ''_'' with ''_''.' +
    '"]',
    '["it''s", ".g", "!ValueError: Format specifier missing precision"]',
    '["it''s", "\u4e2d^0.0G", "!ValueError: Unknown format code ''G'' f' +
    'or object of type ''str''"]',
    '["it''s", " #,_.17d", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["it''s", "{<z012o", "!ValueError: Unknown format code ''o'' for o' +
    'bject of type ''str''"]',
    '["it''s", "05x", "!ValueError: Unknown format code ''x'' for objec' +
    't of type ''str''"]',
    '["it''s", ">-20x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "\u4e2d^0d", "!ValueError: Unknown format code ''d'' for' +
    ' object of type ''str''"]',
    '["it''s", "{< 12f", "!ValueError: Unknown format code ''f'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "5,_d", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "==+#0,,x", "!ValueError: Invalid format specifier ''==+' +
    '#0,,x'' for object of type ''str''"]',
    '["it''s", "-,d", "!ValueError: Unknown format code ''d'' for objec' +
    't of type ''str''"]',
    '["it''s", "0>", "it''s"]',
    '["it''s", "{<+g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "0>z__", "!ValueError: Cannot specify ''_'' with ''_''."' +
    ']',
    '["it''s", "_=-.0G", "!ValueError: Unknown format code ''G'' for ob' +
    'ject of type ''str''"]',
    '["it''s", ">,_x", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "#1,.25d", "!ValueError: Unknown format code ''d'' for o' +
    'bject of type ''str''"]',
    '["it''s", "{<12.17e", "!ValueError: Unknown format code ''e'' for ' +
    'object of type ''str''"]',
    '["it''s", "+#,_.25c", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["it''s", "^5.25", "it''s "]',
    '["it''s", "0>-%", "!ValueError: Unknown format code ''%'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "_,s", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "0,,", "!ValueError: Cannot specify '','' with '',''."]',
    '["it''s", "_=+5_b", "!ValueError: Unknown format code ''b'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "+dd", "!ValueError: Invalid format specifier ''+dd'' fo' +
    'r object of type ''str''"]',
    '["it''s", "==1%", "!ValueError: Unknown format code ''%'' for obje' +
    'ct of type ''str''"]',
    '["it''s", " 01,_x", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["it''s", "5E", "!ValueError: Unknown format code ''E'' for object' +
    ' of type ''str''"]',
    '["it''s", "-z0x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "E", "!ValueError: Unknown format code ''E'' for object ' +
    'of type ''str''"]',
    '["it''s", "1.17G", "!ValueError: Unknown format code ''G'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "==.0G", "!ValueError: Unknown format code ''G'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "=+z#1o", "!ValueError: Unknown format code ''o'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "z.F", "!ValueError: Format specifier missing precision"' +
    ']',
    '["it''s", "+z5g", "!ValueError: Unknown format code ''g'' for obje' +
    'ct of type ''str''"]',
    '["it''s", " z12G", "!ValueError: Unknown format code ''G'' for obj' +
    'ect of type ''str''"]',
    '["it''s", ".0s", ""]',
    '["it''s", "z>12.17", "zzzzzzzzit''s"]',
    '["it''s", ".E", "!ValueError: Format specifier missing precision"]',
    '["it''s", "+z01,_.F", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["it''s", "1_e", "!ValueError: Unknown format code ''e'' for objec' +
    't of type ''str''"]',
    '["it''s", ".3G", "!ValueError: Unknown format code ''G'' for objec' +
    't of type ''str''"]',
    '["it''s", "==.0", "!ValueError: ''='' alignment not allowed in str' +
    'ing format specifier"]',
    '["it''s", "z>12b", "!ValueError: Unknown format code ''b'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "\u4e2d^z.17E", "!ValueError: Unknown format code ''E'' ' +
    'for object of type ''str''"]',
    '["it''s", "12_,s", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["it''s", "z1,_o", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["it''s", ">12x", "!ValueError: Unknown format code ''x'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "5d", "!ValueError: Unknown format code ''d'' for object' +
    ' of type ''str''"]',
    '["it''s", "\u4e2d^0.17\u00e9", "!ValueError: Unknown format code ''' +
    '\\xe9'' for object of type ''str''"]',
    '["it''s", "+f", "!ValueError: Unknown format code ''f'' for object' +
    ' of type ''str''"]',
    '["it''s", "=1o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''str''"]',
    '["it''s", ",_e", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "-5.17", "!ValueError: Sign not allowed in string format' +
    ' specifier"]',
    '["it''s", "#__d", "!ValueError: Invalid format specifier ''#__d'' ' +
    'for object of type ''str''"]',
    '["it''s", "F", "!ValueError: Unknown format code ''F'' for object ' +
    'of type ''str''"]',
    '["it''s", ">F", "!ValueError: Unknown format code ''F'' for object' +
    ' of type ''str''"]',
    '["it''s", "0,_G", "!ValueError: Cannot specify both '','' and ''_''' +
    '."]',
    '["it''s", "X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''str''"]',
    '["it''s", "z>#20%", "!ValueError: Unknown format code ''%'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "c", "!ValueError: Unknown format code ''c'' for object ' +
    'of type ''str''"]',
    '["it''s", "^#1,", "!ValueError: Cannot specify '','' with ''s''."]',
    '["it''s", "\u4e2d^,_e", "!ValueError: Cannot specify both '','' an' +
    'd ''_''."]',
    '["it''s", "_=12.1b", "!ValueError: Unknown format code ''b'' for o' +
    'bject of type ''str''"]',
    '["it''s", " #_,.1b", "!ValueError: Cannot specify both '','' and ''' +
    '_''."]',
    '["it''s", "-0o", "!ValueError: Unknown format code ''o'' for objec' +
    't of type ''str''"]',
    '["it''s", "20F", "!ValueError: Unknown format code ''F'' for objec' +
    't of type ''str''"]',
    '["it''s", "#dd", "!ValueError: Invalid format specifier ''#dd'' fo' +
    'r object of type ''str''"]',
    '["it''s", "==+", "!ValueError: Sign not allowed in string format s' +
    'pecifier"]',
    '["it''s", " #1", "!ValueError: Space not allowed in string format ' +
    'specifier"]',
    '["it''s", "0>z20", "!ValueError: Negative zero coercion (z) not al' +
    'lowed in string format specifier"]',
    '["it''s", "X", "!ValueError: Unknown format code ''X'' for object ' +
    'of type ''str''"]',
    '["it''s", "+20,.1", "!ValueError: Cannot specify '','' with ''s''.' +
    '"]',
    '["it''s", "ze", "!ValueError: Unknown format code ''e'' for object' +
    ' of type ''str''"]',
    '["it''s", " z,,n", "!ValueError: Invalid format specifier '' z,,n''' +
    ' for object of type ''str''"]',
    '["it''s", ">#s", "!ValueError: Alternate form (#) not allowed in s' +
    'tring format specifier"]',
    '["it''s", "", "it''s"]',
    '["it''s", "_= 1o", "!ValueError: Unknown format code ''o'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "05", "it''s0"]',
    '["it''s", "20_,X", "!ValueError: Cannot specify both '','' and ''_' +
    '''."]',
    '["it''s", ">5__.3G", "!ValueError: Invalid format specifier ''>5__' +
    '.3G'' for object of type ''str''"]',
    '["it''s", "== z20f", "!ValueError: Unknown format code ''f'' for o' +
    'bject of type ''str''"]',
    '["it''s", "z20.17", "!ValueError: Negative zero coercion (z) not a' +
    'llowed in string format specifier"]',
    '["it''s", "+20,,.0", "!ValueError: Invalid format specifier ''+20,' +
    ',.0'' for object of type ''str''"]',
    '["it''s", "F", "!ValueError: Unknown format code ''F'' for object ' +
    'of type ''str''"]',
    '["it''s", "12g", "!ValueError: Unknown format code ''g'' for objec' +
    't of type ''str''"]',
    '["it''s", "{<z.3d", "!ValueError: Unknown format code ''d'' for ob' +
    'ject of type ''str''"]',
    '["it''s", "01.0x", "!ValueError: Unknown format code ''x'' for obj' +
    'ect of type ''str''"]',
    '["it''s", "#0,_.17o", "!ValueError: Cannot specify both '','' and ' +
    '''_''."]',
    '["it''s", "z20f", "!ValueError: Unknown format code ''f'' for obje' +
    'ct of type ''str''"]',
    '["it''s", "-5.1n", "!ValueError: Unknown format code ''n'' for obj' +
    'ect of type ''str''"]',
    '[null, "*< ,.3", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "z,_f", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "z>01o", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, " 0n", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "*<20.3g", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, "n", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "= 0,_.3s", "!TypeError: unsupported format string passed t' +
    'o NoneType.__format__"]',
    '[null, "<+#020__", "!TypeError: unsupported format string passed t' +
    'o NoneType.__format__"]',
    '[null, "+1_,f", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "< z5c", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "+5,,F", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "{<.1G", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "=20,E", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "#20,,.F", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, "<,_E", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, ".0", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "^d", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "-", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "-12_,.0e", "!TypeError: unsupported format string passed t' +
    'o NoneType.__format__"]',
    '[null, "z#x", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "=05s", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "<z012", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "==z12.25", "!TypeError: unsupported format string passed t' +
    'o NoneType.__format__"]',
    '[null, "^20.25f", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, ">__X", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#5_%", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "_F", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, " ", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "\u4e2d^+12n", "!TypeError: unsupported format string passe' +
    'd to NoneType.__format__"]',
    '[null, "z020q9", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "#d", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "z>z5", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, ".0", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "012X", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "z1_,.1F", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, "1", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "-#b", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "0.1g", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "z12.1E", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, ".17G", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#.1", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "+z0_", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#1,x", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "0>12.3c", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, "", "None"]',
    '[null, "#05.17", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "^g", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "+#E", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "0>+0X", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "z>+z020\t", "!TypeError: unsupported format string passed ' +
    'to NoneType.__format__"]',
    '[null, " ", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "^__.3c", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "+12f", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "05f", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "{<+0", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "==ze", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#01,,.25F", "!TypeError: unsupported format string passed ' +
    'to NoneType.__format__"]',
    '[null, "\u4e2d^12_,d", "!TypeError: unsupported format string pass' +
    'ed to NoneType.__format__"]',
    '[null, "=5,,s", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "{< #1,,.3%", "!TypeError: unsupported format string passed' +
    ' to NoneType.__format__"]',
    '[null, "-,.1", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#0%", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "+12", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "*<0f", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "0>0g", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, " 01.0s", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "*< 20n", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "=5X", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, ".0", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "012_,f", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "{<.X", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "=05.0x", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, ">z020.g", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, " #0X", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "0>+F", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "^05%", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "^5n", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "*<#01.17%", "!TypeError: unsupported format string passed ' +
    'to NoneType.__format__"]',
    '[null, "#5e", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "+#020%", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "012n", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "-05.1b", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "1", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "-020.25G", "!TypeError: unsupported format string passed t' +
    'o NoneType.__format__"]',
    '[null, "==o", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "z> 0f", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "_f", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "*<012n", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "z01n", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, " 12e", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "#0.17s", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, ">z20", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "+0.1G", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "-12q9", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "{<z020%", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, "+01,,d", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "_=-#s", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "z#01.25''", "!TypeError: unsupported format string passed ' +
    'to NoneType.__format__"]',
    '[null, "=#5", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "-.25b", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "#1,,.0", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "#.0", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "=G", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, ">z12.1e", "!TypeError: unsupported format string passed to' +
    ' NoneType.__format__"]',
    '[null, " 0d", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "{<zf", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, " 5.\t", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "-#1f", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "20.0o", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "z>+#n", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "z>-0b", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "z>#f", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "o", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "b", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, " 5.25c", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "=#,,F", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "\u4e2d^1s", "!TypeError: unsupported format string passed ' +
    'to NoneType.__format__"]',
    '[null, ">_n", "!TypeError: unsupported format string passed to Non' +
    'eType.__format__"]',
    '[null, "%", "!TypeError: unsupported format string passed to NoneT' +
    'ype.__format__"]',
    '[null, "\u4e2d^-12_,g", "!TypeError: unsupported format string pas' +
    'sed to NoneType.__format__"]',
    '[null, "_=z{", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "z.25n", "!TypeError: unsupported format string passed to N' +
    'oneType.__format__"]',
    '[null, "<n", "!TypeError: unsupported format string passed to None' +
    'Type.__format__"]',
    '[null, "z>1c", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "*<05", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "=12.1g", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "#5.25s", "!TypeError: unsupported format string passed to ' +
    'NoneType.__format__"]',
    '[null, "z>0X", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, ".25o", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[null, "=12F", "!TypeError: unsupported format string passed to No' +
    'neType.__format__"]',
    '[[1], "0,E", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], ",,", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "5%", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "20.17E", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "z12.0d", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "^#f", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "+1f", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "+#.25X", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "-05f", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "{<0F", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "0>1E", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "{<", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], " #f", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], " #20.0F", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "_=0dd", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "0X", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "+.0s", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "020c", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "+z5o", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "*<zX", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "#20e", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "-", "!TypeError: unsupported format string passed to list._' +
    '_format__"]',
    '[[1], "0>5", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "z#01,,X", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "#.G", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "*<.", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "-z#1,_s", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "#12", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "__n", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "_=1g", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "z>5F", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], ".0b", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "5_,", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "\u4e2d^#20F", "!TypeError: unsupported format string passed' +
    ' to list.__format__"]',
    '[[1], "#12.3o", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "z> 1o", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], " z#05x", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "-20,_E", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "X", "!TypeError: unsupported format string passed to list._' +
    '_format__"]',
    '[[1], " 020\t", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "0>z#0f", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "020_E", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "+dd", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "+z20,,%", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "-z12", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "z20f", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "12g", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "020b", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "z>-020.3e", "!TypeError: unsupported format string passed t' +
    'o list.__format__"]',
    '[[1], "5g", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "+20F", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "0.1c", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "0>1.1", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "\u4e2d^1_,d", "!TypeError: unsupported format string passed' +
    ' to list.__format__"]',
    '[[1], "{<+z5e", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "05__F", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "\u4e2d^ 20x", "!TypeError: unsupported format string passed' +
    ' to list.__format__"]',
    '[[1], "==-12b", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "\u4e2d^-20f", "!TypeError: unsupported format string passed' +
    ' to list.__format__"]',
    '[[1], "=+1.X", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "_=", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], ">z12__c", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "_=o", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "+,_d", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "^#.3g", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], ".3", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "{<e", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], " 5_,F", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "+#0n", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "#20.3b", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "_=z01e", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "^1,,F", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "^+5.0x", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "012f", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "==z20b", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "#01.25c", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "\u4e2d^__", "!TypeError: unsupported format string passed t' +
    'o list.__format__"]',
    '[[1], "z1,_x", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "^5X", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "012__.0", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "012.1F", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], ",,", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "<+z#12,,.e", "!TypeError: unsupported format string passed ' +
    'to list.__format__"]',
    '[[1], ",E", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "0__.3%", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], ">-#1e", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "\u4e2d^+1X", "!TypeError: unsupported format string passed ' +
    'to list.__format__"]',
    '[[1], "+12F", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "12.", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "#s", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], " 12.17G", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "=-1.25F", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "{<-0e", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "#20.25c", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "{< #20.25%", "!TypeError: unsupported format string passed ' +
    'to list.__format__"]',
    '[[1], "s", "!TypeError: unsupported format string passed to list._' +
    '_format__"]',
    '[[1], "+.0e", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "_.", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "20,c", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "20c", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "{<#20", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "5,n", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], " 5", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "=#X", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "zs", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "-5.17b", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "\u4e2d^0.0F", "!TypeError: unsupported format string passed' +
    ' to list.__format__"]',
    '[[1], "==#12", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "z#0o", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "_,X", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "z", "!TypeError: unsupported format string passed to list._' +
    '_format__"]',
    '[[1], " 12,_c", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "_= 12__o", "!TypeError: unsupported format string passed to' +
    ' list.__format__"]',
    '[[1], " #12,_c", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[[1], "12E", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "#5_g", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "+z,_d", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "0", "!TypeError: unsupported format string passed to list._' +
    '_format__"]',
    '[[1], "> 05f", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], "z5", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "\u4e2d^20", "!TypeError: unsupported format string passed t' +
    'o list.__format__"]',
    '[[1], "_= 5c", "!TypeError: unsupported format string passed to li' +
    'st.__format__"]',
    '[[1], " 20,,s", "!TypeError: unsupported format string passed to l' +
    'ist.__format__"]',
    '[[1], "5_", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], "z1n", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], " F", "!TypeError: unsupported format string passed to list.' +
    '__format__"]',
    '[[1], ".25E", "!TypeError: unsupported format string passed to lis' +
    't.__format__"]',
    '[[1], "^0F", "!TypeError: unsupported format string passed to list' +
    '.__format__"]',
    '[[1], "", "[1]"]',
    '[[1], "==z5__s", "!TypeError: unsupported format string passed to ' +
    'list.__format__"]',
    '[{"a": 1}, "<0F", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "z>_,F", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "\u4e2d^12c", "!TypeError: unsupported format string pa' +
    'ssed to dict.__format__"]',
    '[{"a": 1}, "5x", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "_G", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "<20.0\u00e9", "!TypeError: unsupported format string p' +
    'assed to dict.__format__"]',
    '[{"a": 1}, " 20n", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "*<-#,,X", "!TypeError: unsupported format string passe' +
    'd to dict.__format__"]',
    '[{"a": 1}, " d", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "_=-1F", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "+.e", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "5f", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, ">+20,_.3b", "!TypeError: unsupported format string pas' +
    'sed to dict.__format__"]',
    '[{"a": 1}, " ,_.1", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "01f", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "^012,\t", "!TypeError: unsupported format string passe' +
    'd to dict.__format__"]',
    '[{"a": 1}, "z>#1,_", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "{<f", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "_=+z1c", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "z#012", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "z12b", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "-1_o", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "c", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "-", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "05.1s", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "=_,", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "1.0", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "==5.0s", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "_=,_\t", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "-#20,_.17G", "!TypeError: unsupported format string pa' +
    'ssed to dict.__format__"]',
    '[{"a": 1}, "-e", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "_,g", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "1s", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, " 12%", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, ".s", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "-z0.0\u00e9", "!TypeError: unsupported format string p' +
    'assed to dict.__format__"]',
    '[{"a": 1}, "_,n", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "01r", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "+#01X", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "z#5.17", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "1d", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "*<#,_", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "{<5G", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "x", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, ",", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "0", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "<#0_,n", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "5o", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "#.17X", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "+0", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "<z#0f", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "+z#f", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "-#1G", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "^12", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, " .0%", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, " z12", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "01E", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "#1s", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "20.17E", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "E", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "#", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, ">-z1G", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, " 5f", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "_=#01X", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "20e", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "f", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "*<5x", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "zd", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "\u4e2d^+0.3b", "!TypeError: unsupported format string ' +
    'passed to dict.__format__"]',
    '[{"a": 1}, "-z1f", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "z>o", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "d", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "\u4e2d^020_.", "!TypeError: unsupported format string ' +
    'passed to dict.__format__"]',
    '[{"a": 1}, ">+20n", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "z>s", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "20g", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "#x", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "^,,s", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "*<z#b", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "z>-,f", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "{<#1s", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "-01_x", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, ">+12b", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "-z#5\u00e9", "!TypeError: unsupported format string pa' +
    'ssed to dict.__format__"]',
    '[{"a": 1}, "\u4e2d^#_.17d", "!TypeError: unsupported format string' +
    ' passed to dict.__format__"]',
    '[{"a": 1}, "12%", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "\u4e2d^_,o", "!TypeError: unsupported format string pa' +
    'ssed to dict.__format__"]',
    '[{"a": 1}, "=zn", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "_,.17d", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "z>012.17%", "!TypeError: unsupported format string pas' +
    'sed to dict.__format__"]',
    '[{"a": 1}, "+z20d", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "0>-z#c", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "^G", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "z>01.G", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "01G", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "==+05x", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "#0,.17", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "^-5.b", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "*<12e", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "*< 0.17c", "!TypeError: unsupported format string pass' +
    'ed to dict.__format__"]',
    '[{"a": 1}, " 05_X", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "_,c", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, ".1%", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "z012.s", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "-20", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "c", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "<#q9", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "z20x", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "#X", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "*<1.25F", "!TypeError: unsupported format string passe' +
    'd to dict.__format__"]',
    '[{"a": 1}, "#o", "!TypeError: unsupported format string passed to ' +
    'dict.__format__"]',
    '[{"a": 1}, "_=#.0b", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "^ .25x", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, " 5n", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "-1.17G", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "01%", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "z5b", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "1", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "0>#20.1c", "!TypeError: unsupported format string pass' +
    'ed to dict.__format__"]',
    '[{"a": 1}, "-z0.''", "!TypeError: unsupported format string passed' +
    ' to dict.__format__"]',
    '[{"a": 1}, "#05g", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "b", "!TypeError: unsupported format string passed to d' +
    'ict.__format__"]',
    '[{"a": 1}, "z0%", "!TypeError: unsupported format string passed to' +
    ' dict.__format__"]',
    '[{"a": 1}, "<0.1b", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "-012_,.n", "!TypeError: unsupported format string pass' +
    'ed to dict.__format__"]',
    '[{"a": 1}, "", "{''a'': 1}"]',
    '[{"a": 1}, ">12.%", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[{"a": 1}, "_=z#20G", "!TypeError: unsupported format string passe' +
    'd to dict.__format__"]',
    '[{"a": 1}, "020g", "!TypeError: unsupported format string passed t' +
    'o dict.__format__"]',
    '[{"a": 1}, "0>+0E", "!TypeError: unsupported format string passed ' +
    'to dict.__format__"]',
    '[5, "99999999999999999999", "!ValueError: Too many decimal digits ' +
    'in format string"]',
    '[5, ".99999999999999999999", "!ValueError: Too many decimal digits' +
    ' in format string"]',
    '[5, "9999999999999999999d", "!ValueError: Too many decimal digits ' +
    'in format string"]',
    '[5, ".0", "!ValueError: Precision not allowed in integer format sp' +
    'ecifier"]',
    '[5, "05", "00005"]',
    '[5, "=05", "00005"]',
    '[5, "z.1", "!ValueError: Precision not allowed in integer format s' +
    'pecifier"]',
    '[5, ".2147483648", "!ValueError: Precision not allowed in integer ' +
    'format specifier"]',
    '[1.5, "99999999999999999999", "!ValueError: Too many decimal digit' +
    's in format string"]',
    '[1.5, ".99999999999999999999", "!ValueError: Too many decimal digi' +
    'ts in format string"]',
    '[1.5, "9999999999999999999d", "!ValueError: Too many decimal digit' +
    's in format string"]',
    '[1.5, ".0", "2e+00"]',
    '[1.5, "05", "001.5"]',
    '[1.5, "=05", "001.5"]',
    '[1.5, "z.1", "2e+00"]',
    '[1.5, ".2147483648", "!ValueError: precision too big"]',
    '["x", "99999999999999999999", "!ValueError: Too many decimal digit' +
    's in format string"]',
    '["x", ".99999999999999999999", "!ValueError: Too many decimal digi' +
    'ts in format string"]',
    '["x", "9999999999999999999d", "!ValueError: Too many decimal digit' +
    's in format string"]',
    '["x", ".0", ""]',
    '["x", "05", "x0000"]',
    '["x", "=05", "!ValueError: ''='' alignment not allowed in string f' +
    'ormat specifier"]',
    '["x", "z.1", "!ValueError: Negative zero coercion (z) not allowed ' +
    'in string format specifier"]',
    '["x", ".2147483648", "x"]');
  cFormatTexts: array[0..52] of string = (
    '["{}", "5"]',
    '["{0}{1}", "5x"]',
    '["{a}", "42"]',
    '["{a.real}", "42"]',
    '["{a.x}", "!AttributeError: ''int'' object has no attribute ''x''"' +
    ']',
    '["{b[0]}", "1"]',
    '["{b[9]}", "!IndexError: list index out of range"]',
    '["{b[k]}", "!TypeError: list indices must be integers or slices, n' +
    'ot str"]',
    '["{c[k]}", "v"]',
    '["{c[0]}", "!KeyError: 0"]',
    '["{a[0]}", "!TypeError: ''int'' object is not subscriptable"]',
    '["{b[0", "!ValueError: expected ''}'' before end of string"]',
    '["{b[0}", "!ValueError: expected ''}'' before end of string"]',
    '["{b[]}", "!ValueError: Empty attribute in format string"]',
    '["{b[0]x}", "!ValueError: Only ''.'' or ''['' may follow '']'' in ' +
    'format field specifier"]',
    '["{b[0].}", "!ValueError: Empty attribute in format string"]',
    '["{a.}", "!ValueError: Empty attribute in format string"]',
    '["{a!r}", "42"]',
    '["{a!x}", "!ValueError: Unknown conversion specifier x"]',
    '["{a!}", "!ValueError: unmatched ''{'' in format spec"]',
    '["{a!r", "!ValueError: unmatched ''{'' in format spec"]',
    '["{a!rx}", "!ValueError: expected '':'' after conversion specifier' +
    '"]',
    '["{a:", "!ValueError: unmatched ''{'' in format spec"]',
    '["{a:{0}}", "   42"]',
    '["{a:{0:{1}}}", "!ValueError: Max string recursion exceeded"]',
    '["{a:>{0}}", "   42"]',
    '["{{}}", "{}"]',
    '["{", "!ValueError: Single ''{'' encountered in format string"]',
    '["}", "!ValueError: Single ''}'' encountered in format string"]',
    '["{a}}", "!ValueError: Single ''}'' encountered in format string"]',
    '["{{a}", "!ValueError: Single ''}'' encountered in format string"]',
    '["{a{b}}", "!ValueError: unexpected ''{'' in field name"]',
    '["x{0}y{a}z", "x5y42z"]',
    '["{}{0}", "!ValueError: cannot switch from manual field specificat' +
    'ion to automatic field numbering"]',
    '["{0}{}", "!ValueError: cannot switch from manual field specificat' +
    'ion to automatic field numbering"]',
    '["{b[!]}", "!TypeError: list indices must be integers or slices, n' +
    'ot str"]',
    '["{b[:]}", "!TypeError: list indices must be integers or slices, n' +
    'ot str"]',
    '["{c[!}]}", "e"]',
    '["{c[}]:>9}", "    brace"]',
    '["{e!a:>12}", "   ''caf\\xe9''"]',
    '["{e!s}", "caf\u00e9"]',
    '["{9}", "!IndexError: tuple index out of range"]',
    '["{nope}", "!KeyError: ''nope''"]',
    '["{d}", "1180591620717411303424"]',
    '["{d.numerator}", "1180591620717411303424"]',
    '["{d.imag}", "0"]',
    '["{:{}}", "5"]',
    '["{:{}{}}", "!IndexError: tuple index out of range"]',
    '["{b[-1]}", "!TypeError: list indices must be integers or slices, ' +
    'not str"]',
    '["{b[00]}", "1"]',
    '["{a:}}", "!ValueError: Single ''}'' encountered in format string"' +
    ']',
    '["{c[k][0]}", "v"]',
    '["{b[[]}", "!TypeError: list indices must be integers or slices, n' +
    'ot str"]');
