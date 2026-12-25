{ What Beautiful Soup 4.15.0 makes of these pages. Written by src/soupx_goldens.py. }

type
  TSoupGolden = record
    Page, Plain, Html, Html5, Raw, Pretty, Text, Strings: string;
  end;

const
  SOUP_GOLDENS: array[0..18] of TSoupGolden = (
    (Page: '<html><head><title>The Dormouse''s story</title></head>'#10'<body>' +
    #10'<p class="title"><b>The Dormouse''s story</b></p>'#10#10'<p cla' +
    'ss="story">Once upon a time there were three little sisters; and t' +
    'heir names were'#10'<a href="http://example.com/elsie" class="sist' +
    'er" id="link1">Elsie</a>,'#10'<a href="http://example.com/lacie" c' +
    'lass="sister" id="link2">Lacie</a> and'#10'<a href="http://example' +
    '.com/tillie" class="sister big" id="link3">Tillie</a>;'#10'and the' +
    'y lived at the bottom of a well.</p>'#10#10'<p class="story">...</' +
    'p>'#10;
     Plain: '<html><head><title>The Dormouse''s story</title></head>'#10'<body>' +
    #10'<p class="title"><b>The Dormouse''s story</b></p>'#10'<p class=' +
    '"story">Once upon a time there were three little sisters; and thei' +
    'r names were'#10'<a class="sister" href="http://example.com/elsie"' +
    ' id="link1">Elsie</a>,'#10'<a class="sister" href="http://example.' +
    'com/lacie" id="link2">Lacie</a> and'#10'<a class="sister big" href' +
    '="http://example.com/tillie" id="link3">Tillie</a>;'#10'and they l' +
    'ived at the bottom of a well.</p>'#10'<p class="story">...</p>'#10 +
    '</body></html>';
     Html: '<html><head><title>The Dormouse''s story</title></head>'#10'<body>' +
    #10'<p class="title"><b>The Dormouse''s story</b></p>'#10'<p class=' +
    '"story">Once upon a time there were three little sisters; and thei' +
    'r names were'#10'<a class="sister" href="http://example.com/elsie"' +
    ' id="link1">Elsie</a>,'#10'<a class="sister" href="http://example.' +
    'com/lacie" id="link2">Lacie</a> and'#10'<a class="sister big" href' +
    '="http://example.com/tillie" id="link3">Tillie</a>;'#10'and they l' +
    'ived at the bottom of a well.</p>'#10'<p class="story">...</p>'#10 +
    '</body></html>';
     Html5: '<html><head><title>The Dormouse''s story</title></head>'#10'<body>' +
    #10'<p class="title"><b>The Dormouse''s story</b></p>'#10'<p class=' +
    '"story">Once upon a time there were three little sisters; and thei' +
    'r names were'#10'<a class="sister" href="http://example.com/elsie"' +
    ' id="link1">Elsie</a>,'#10'<a class="sister" href="http://example.' +
    'com/lacie" id="link2">Lacie</a> and'#10'<a class="sister big" href' +
    '="http://example.com/tillie" id="link3">Tillie</a>;'#10'and they l' +
    'ived at the bottom of a well.</p>'#10'<p class="story">...</p>'#10 +
    '</body></html>';
     Raw: '<html><head><title>The Dormouse''s story</title></head>'#10'<body>' +
    #10'<p class="title"><b>The Dormouse''s story</b></p>'#10'<p class=' +
    '"story">Once upon a time there were three little sisters; and thei' +
    'r names were'#10'<a class="sister" href="http://example.com/elsie"' +
    ' id="link1">Elsie</a>,'#10'<a class="sister" href="http://example.' +
    'com/lacie" id="link2">Lacie</a> and'#10'<a class="sister big" href' +
    '="http://example.com/tillie" id="link3">Tillie</a>;'#10'and they l' +
    'ived at the bottom of a well.</p>'#10'<p class="story">...</p>'#10 +
    '</body></html>';
     Pretty: '<html>'#10' <head>'#10'  <title>'#10'   The Dormouse''s story'#10' ' +
    ' </title>'#10' </head>'#10' <body>'#10'  <p class="title">'#10'   ' +
    '<b>'#10'    The Dormouse''s story'#10'   </b>'#10'  </p>'#10'  <p ' +
    'class="story">'#10'   Once upon a time there were three little sis' +
    'ters; and their names were'#10'   <a class="sister" href="http://e' +
    'xample.com/elsie" id="link1">'#10'    Elsie'#10'   </a>'#10'   ,'#10 +
    '   <a class="sister" href="http://example.com/lacie" id="link2">'#10 +
    '    Lacie'#10'   </a>'#10'   and'#10'   <a class="sister big" href' +
    '="http://example.com/tillie" id="link3">'#10'    Tillie'#10'   </a' +
    '>'#10'   ;'#10'and they lived at the bottom of a well.'#10'  </p>'#10 +
    '  <p class="story">'#10'   ...'#10'  </p>'#10' </body>'#10'</html>' +
    #10;
     Text: 'The Dormouse''s story'#10#10'The Dormouse''s story'#10'Once upon a' +
    ' time there were three little sisters; and their names were'#10'El' +
    'sie,'#10'Lacie and'#10'Tillie;'#10'and they lived at the bottom of' +
    ' a well.'#10'...'#10;
     Strings: 'The Dormouse''s story|The Dormouse''s story|Once upon a time there' +
    ' were three little sisters; and their names were|Elsie|,|Lacie|and' +
    '|Tillie|;'#10'and they lived at the bottom of a well.|...'),
    (Page: '<html><body><pre> a <b>x</b>'#10'</pre><p>t<br>u<i>k</i></p><!-- c' +
    ' --></body></html>';
     Plain: '<html><body><pre> a <b>x</b>'#10'</pre><p>t<br/>u<i>k</i></p><!-- ' +
    'c --></body></html>';
     Html: '<html><body><pre> a <b>x</b>'#10'</pre><p>t<br/>u<i>k</i></p><!-- ' +
    'c --></body></html>';
     Html5: '<html><body><pre> a <b>x</b>'#10'</pre><p>t<br>u<i>k</i></p><!-- c' +
    ' --></body></html>';
     Raw: '<html><body><pre> a <b>x</b>'#10'</pre><p>t<br/>u<i>k</i></p><!-- ' +
    'c --></body></html>';
     Pretty: '<html>'#10' <body>'#10'  <pre> a <b>x</b>'#10'</pre>'#10'  <p>'#10 +
    '   t'#10'   <br/>'#10'   u'#10'   <i>'#10'    k'#10'   </i>'#10'  ' +
    '</p>'#10'  <!-- c -->'#10' </body>'#10'</html>'#10;
     Text: ' a x'#10'tuk';
     Strings: 'a|x|t|u|k'),
    (Page: '<!DOCTYPE html><!----><p class="">&foo; &#0;&#65z</p><p class="b  ' +
    'a" id=q>';
     Plain: '<!DOCTYPE html>'#10'<!-- --><p class="">&amp;foo '#239#191#189'Az<' +
    '/p><p class="b a" id="q"></p>';
     Html: '<!DOCTYPE html>'#10'<!-- --><p class="">&amp;foo '#239#191#189'Az<' +
    '/p><p class="b a" id="q"></p>';
     Html5: '<!DOCTYPE html>'#10'<!-- --><p class="">&foo '#239#191#189'Az</p><' +
    'p class="b a" id="q"></p>';
     Raw: '<!DOCTYPE html>'#10'<!-- --><p class="">&foo '#239#191#189'Az</p><' +
    'p class="b a" id="q"></p>';
     Pretty: '<!DOCTYPE html>'#10'<!-- -->'#10'<p class="">'#10' &amp;foo '#239#191 +
    #189'Az'#10'</p>'#10'<p class="b a" id="q">'#10'</p>'#10;
     Text: '&foo '#239#191#189'Az';
     Strings: '&foo '#239#191#189'Az'),
    (Page: '<p>&lt;&amp;&gt; &eacute;&notin;&notit; &copy &#128; &#x263A; &#xD' +
    '800; &#1114112; &#x; &;</p>';
     Plain: '<p>&lt;&amp;&gt; '#195#169#226#136#137'&amp;notit '#194#169' '#226 +
    #130#172' '#226#152#186' '#239#191#189' '#239#191#189' &amp;#x; &am' +
    'p;;</p>';
     Html: '<p>&lt;&amp;&gt; &eacute;&notin;&amp;notit &copy; &euro; '#226#152 +
    #186' '#239#191#189' '#239#191#189' &amp;#x; &amp;;</p>';
     Html5: '<p>&lt;&&gt; &eacute;&notin;&notit &copy; &euro; '#226#152#186' '#239 +
    #191#189' '#239#191#189' &#x; &;</p>';
     Raw: '<p><&> '#195#169#226#136#137'&notit '#194#169' '#226#130#172' '#226 +
    #152#186' '#239#191#189' '#239#191#189' &#x; &;</p>';
     Pretty: '<p>'#10' &lt;&amp;&gt; '#195#169#226#136#137'&amp;notit '#194#169' ' +
    #226#130#172' '#226#152#186' '#239#191#189' '#239#191#189' &amp;#x;' +
    ' &amp;;'#10'</p>'#10;
     Text: '<&> '#195#169#226#136#137'&notit '#194#169' '#226#130#172' '#226#152 +
    #186' '#239#191#189' '#239#191#189' &#x; &;';
     Strings: '<&> '#195#169#226#136#137'&notit '#194#169' '#226#130#172' '#226#152 +
    #186' '#239#191#189' '#239#191#189' &#x; &;'),
    (Page: '<a title=''say "hi"'' b="it''s" c=''"both" &#39;''>x</a>';
     Plain: '<a b="it''s" c="&quot;both&quot; ''" title=''say "hi"''>x</a>';
     Html: '<a b="it''s" c="&quot;both&quot; ''" title=''say "hi"''>x</a>';
     Html5: '<a b="it''s" c="&quot;both&quot; ''" title=''say "hi"''>x</a>';
     Raw: '<a b="it''s" c="&quot;both&quot; ''" title=''say "hi"''>x</a>';
     Pretty: '<a b="it''s" c="&quot;both&quot; ''" title=''say "hi"''>'#10' x'#10 +
    '</a>'#10;
     Text: 'x';
     Strings: 'x'),
    (Page: '<br/><br></br><img src=a><hr></p></div><td>loose';
     Plain: '<br/><br/><img src="a"/><hr/><td>loose</td>';
     Html: '<br/><br/><img src="a"/><hr/><td>loose</td>';
     Html5: '<br><br><img src="a"><hr><td>loose</td>';
     Raw: '<br/><br/><img src="a"/><hr/><td>loose</td>';
     Pretty: '<br/>'#10'<br/>'#10'<img src="a"/>'#10'<hr/>'#10'<td>'#10' loose'#10 +
    '</td>'#10;
     Text: 'loose';
     Strings: 'loose'),
    (Page: '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</st' +
    'yle><p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt><' +
    '/ruby>';
     Plain: '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</st' +
    'yle><p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt><' +
    '/ruby>';
     Html: '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</st' +
    'yle><p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt><' +
    '/ruby>';
     Html5: '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</st' +
    'yle><p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt><' +
    '/ruby>';
     Raw: '<script>if (a < b && c) { x("</p>"); }</script><style>a > b {}</st' +
    'yle><p>text</p><template><i>in</i> it</template><ruby>a<rt>b</rt><' +
    '/ruby>';
     Pretty: '<script>'#10' if (a < b && c) { x("</p>"); }'#10'</script>'#10'<st' +
    'yle>'#10' a > b {}'#10'</style>'#10'<p>'#10' text'#10'</p>'#10'<te' +
    'mplate>'#10' <i>'#10'  in'#10' </i>'#10' it'#10'</template>'#10'<r' +
    'uby>'#10' a'#10' <rt>'#10'  b'#10' </rt>'#10'</ruby>'#10;
     Text: 'texta';
     Strings: 'text|a'),
    (Page: '<meta charset="iso-8859-1"><meta http-equiv="Content-Type" content' +
    '="text/html; charset=latin-1"><meta content="x; charset=y">';
     Plain: '<meta charset="utf-8"/><meta content="text/html; charset=utf-8" ht' +
    'tp-equiv="Content-Type"/><meta content="x; charset=y"/>';
     Html: '<meta charset="utf-8"/><meta content="text/html; charset=utf-8" ht' +
    'tp-equiv="Content-Type"/><meta content="x; charset=y"/>';
     Html5: '<meta charset="utf-8"><meta content="text/html; charset=utf-8" htt' +
    'p-equiv="Content-Type"><meta content="x; charset=y">';
     Raw: '<meta charset="utf-8"/><meta content="text/html; charset=utf-8" ht' +
    'tp-equiv="Content-Type"/><meta content="x; charset=y"/>';
     Pretty: '<meta charset="utf-8"/>'#10'<meta content="text/html; charset=utf-' +
    '8" http-equiv="Content-Type"/>'#10'<meta content="x; charset=y"/>'#10;
     Text: '';
     Strings: ''),
    (Page: '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!ELEMENT x><p>after</p' +
    '>';
     Plain: '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!--ELEMENT x--><p>afte' +
    'r</p>';
     Html: '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!--ELEMENT x--><p>afte' +
    'r</p>';
     Html5: '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!--ELEMENT x--><p>afte' +
    'r</p>';
     Raw: '<![CDATA[some <b>data</b>]]><?php echo 1 ?><!--ELEMENT x--><p>afte' +
    'r</p>';
     Pretty: '<![CDATA[some <b>data</b>]]>'#10'<?php echo 1 ?>'#10'<!--ELEMENT x' +
    '-->'#10'<p>'#10' after'#10'</p>'#10;
     Text: 'some <b>data</b>after';
     Strings: 'some <b>data</b>|after'),
    (Page: '<input disabled value="" CHECKED type=Checkbox a=1 a=2><option sel' +
    'ected>1<option>2';
     Plain: '<input a="2" checked="" disabled="" type="Checkbox" value=""/><opt' +
    'ion selected="">1<option>2</option></option>';
     Html: '<input a="2" checked="" disabled="" type="Checkbox" value=""/><opt' +
    'ion selected="">1<option>2</option></option>';
     Html5: '<input a="2" checked disabled type="Checkbox" value><option select' +
    'ed>1<option>2</option></option>';
     Raw: '<input a="2" checked="" disabled="" type="Checkbox" value=""/><opt' +
    'ion selected="">1<option>2</option></option>';
     Pretty: '<input a="2" checked="" disabled="" type="Checkbox" value=""/>'#10 +
    '<option selected="">'#10' 1'#10' <option>'#10'  2'#10' </option>'#10 +
    '</option>'#10;
     Text: '12';
     Strings: '1|2'),
    (Page: '<div>'#10'  <p>one</p>'#10#10'  <p> </p>'#9'<textarea> '#10' </tex' +
    'tarea>'#10'</div>'#10;
     Plain: '<div>'#10'<p>one</p>'#10'<p> </p> <textarea> '#10' </textarea>'#10 +
    '</div>'#10;
     Html: '<div>'#10'<p>one</p>'#10'<p> </p> <textarea> '#10' </textarea>'#10 +
    '</div>'#10;
     Html5: '<div>'#10'<p>one</p>'#10'<p> </p> <textarea> '#10' </textarea>'#10 +
    '</div>'#10;
     Raw: '<div>'#10'<p>one</p>'#10'<p> </p> <textarea> '#10' </textarea>'#10 +
    '</div>'#10;
     Pretty: '<div>'#10' <p>'#10'  one'#10' </p>'#10' <p>'#10' </p>'#10' <textar' +
    'ea> '#10' </textarea>'#10'</div>'#10;
     Text: #10'one'#10'   '#10' '#10#10;
     Strings: 'one'),
    (Page: '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>' +
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A &amp; B </td></' +
    'tr><tr class="r alt"><td>2</td><td>C<br>D</td></tr><tr><td>3</td><' +
    'td></td></tr></tbody></table>';
     Plain: '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>' +
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A &amp; B </td></' +
    'tr><tr class="r alt"><td>2</td><td>C<br/>D</td></tr><tr><td>3</td>' +
    '<td></td></tr></tbody></table>';
     Html: '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>' +
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A &amp; B </td></' +
    'tr><tr class="r alt"><td>2</td><td>C<br/>D</td></tr><tr><td>3</td>' +
    '<td></td></tr></tbody></table>';
     Html5: '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>' +
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A & B </td></tr><' +
    'tr class="r alt"><td>2</td><td>C<br>D</td></tr><tr><td>3</td><td><' +
    '/td></tr></tbody></table>';
     Raw: '<table class="ranking-list t"><thead><tr><td>POS</td><td>TEAM</td>' +
    '</tr></thead><tbody><tr class="r"><td>1</td><td> A & B </td></tr><' +
    'tr class="r alt"><td>2</td><td>C<br/>D</td></tr><tr><td>3</td><td>' +
    '</td></tr></tbody></table>';
     Pretty: '<table class="ranking-list t">'#10' <thead>'#10'  <tr>'#10'   <td>' +
    #10'    POS'#10'   </td>'#10'   <td>'#10'    TEAM'#10'   </td>'#10' ' +
    ' </tr>'#10' </thead>'#10' <tbody>'#10'  <tr class="r">'#10'   <td>' +
    #10'    1'#10'   </td>'#10'   <td>'#10'    A &amp; B'#10'   </td>'#10 +
    '  </tr>'#10'  <tr class="r alt">'#10'   <td>'#10'    2'#10'   </td' +
    '>'#10'   <td>'#10'    C'#10'    <br/>'#10'    D'#10'   </td>'#10' ' +
    ' </tr>'#10'  <tr>'#10'   <td>'#10'    3'#10'   </td>'#10'   <td>'#10 +
    '   </td>'#10'  </tr>'#10' </tbody>'#10'</table>'#10;
     Text: 'POSTEAM1 A & B 2CD3';
     Strings: 'POS|TEAM|1|A & B|2|C|D|3'),
    (Page: '<UL Class="X y"><LI>a<li>b<LI id=C>c</UL>';
     Plain: '<ul class="X y"><li>a<li>b<li id="C">c</li></li></li></ul>';
     Html: '<ul class="X y"><li>a<li>b<li id="C">c</li></li></li></ul>';
     Html5: '<ul class="X y"><li>a<li>b<li id="C">c</li></li></li></ul>';
     Raw: '<ul class="X y"><li>a<li>b<li id="C">c</li></li></li></ul>';
     Pretty: '<ul class="X y">'#10' <li>'#10'  a'#10'  <li>'#10'   b'#10'   <li ' +
    'id="C">'#10'    c'#10'   </li>'#10'  </li>'#10' </li>'#10'</ul>'#10;
     Text: 'abc';
     Strings: 'a|b|c'),
    (Page: '<p>caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128#148' ' +
    '"q" &amp;amp; &amp;foo; &amp;#12; &amp;x</p><a href="?a=1&amp;b=2&' +
    'amp;lt;">'#195#159'</a>';
     Plain: '<p>caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128#148' ' +
    '"q" &amp;amp; &amp;foo; &amp;#12; &amp;x</p><a href="?a=1&amp;b=2&' +
    'amp;lt;">'#195#159'</a>';
     Html: '<p>caf&eacute; &le;'#204#184' &nbsp; &mdash; "q" &amp;amp; &amp;fo' +
    'o; &amp;#12; &amp;x</p><a href="?a=1&amp;b=2&amp;lt;">&szlig;</a>';
     Html5: '<p>caf&eacute; &le;'#204#184' &nbsp; &mdash; "q" &amp;amp; &amp;fo' +
    'o; &amp;#12; &x</p><a href="?a=1&b=2&amp;lt;">&szlig;</a>';
     Raw: '<p>caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128#148' ' +
    '"q" &amp; &foo; &#12; &x</p><a href="?a=1&b=2&lt;">'#195#159'</a>';
     Pretty: '<p>'#10' caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128 +
    #148' "q" &amp;amp; &amp;foo; &amp;#12; &amp;x'#10'</p>'#10'<a href' +
    '="?a=1&amp;b=2&amp;lt;">'#10' '#195#159#10'</a>'#10;
     Text: 'caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128#148' "q"' +
    ' &amp; &foo; &#12; &x'#195#159;
     Strings: 'caf'#195#169' '#226#137#164#204#184' '#194#160' '#226#128#148' "q"' +
    ' &amp; &foo; &#12; &x|'#195#159),
    (Page: '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"><' +
    '/p><p id="e"> </p><span id="f">x y</span><p id="g" lang="en-US" da' +
    'ta-x="one two">zz</p></div>';
     Plain: '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"><' +
    '/p><p id="e"> </p><span id="f">x y</span><p data-x="one two" id="g' +
    '" lang="en-US">zz</p></div>';
     Html: '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"><' +
    '/p><p id="e"> </p><span id="f">x y</span><p data-x="one two" id="g' +
    '" lang="en-US">zz</p></div>';
     Html5: '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"><' +
    '/p><p id="e"> </p><span id="f">x y</span><p data-x="one two" id="g' +
    '" lang="en-US">zz</p></div>';
     Raw: '<div id="a"><div id="b"><p id="c">x</p><!-- n --></div><p id="d"><' +
    '/p><p id="e"> </p><span id="f">x y</span><p data-x="one two" id="g' +
    '" lang="en-US">zz</p></div>';
     Pretty: '<div id="a">'#10' <div id="b">'#10'  <p id="c">'#10'   x'#10'  </p' +
    '>'#10'  <!-- n -->'#10' </div>'#10' <p id="d">'#10' </p>'#10' <p i' +
    'd="e">'#10' </p>'#10' <span id="f">'#10'  x y'#10' </span>'#10' <p' +
    ' data-x="one two" id="g" lang="en-US">'#10'  zz'#10' </p>'#10'</di' +
    'v>'#10;
     Text: 'x x yzz';
     Strings: 'x|x y|zz'),
    (Page: '<fieldset disabled><legend><input id=1></legend><input id=2></fiel' +
    'dset><select><option id=3 selected>a<option disabled id=4>b</selec' +
    't><button id=5>';
     Plain: '<fieldset disabled=""><legend><input id="1"/></legend><input id="2' +
    '"/></fieldset><select><option id="3" selected="">a<option disabled' +
    '="" id="4">b</option></option></select><button id="5"></button>';
     Html: '<fieldset disabled=""><legend><input id="1"/></legend><input id="2' +
    '"/></fieldset><select><option id="3" selected="">a<option disabled' +
    '="" id="4">b</option></option></select><button id="5"></button>';
     Html5: '<fieldset disabled><legend><input id="1"></legend><input id="2"></' +
    'fieldset><select><option id="3" selected>a<option disabled id="4">' +
    'b</option></option></select><button id="5"></button>';
     Raw: '<fieldset disabled=""><legend><input id="1"/></legend><input id="2' +
    '"/></fieldset><select><option id="3" selected="">a<option disabled' +
    '="" id="4">b</option></option></select><button id="5"></button>';
     Pretty: '<fieldset disabled="">'#10' <legend>'#10'  <input id="1"/>'#10' </' +
    'legend>'#10' <input id="2"/>'#10'</fieldset>'#10'<select>'#10' <op' +
    'tion id="3" selected="">'#10'  a'#10'  <option disabled="" id="4">' +
    #10'   b'#10'  </option>'#10' </option>'#10'</select>'#10'<button i' +
    'd="5">'#10'</button>'#10;
     Text: 'ab';
     Strings: 'a|b'),
    (Page: '';
     Plain: '';
     Html: '';
     Html5: '';
     Raw: '';
     Pretty: '';
     Text: '';
     Strings: ''),
    (Page: 'plain text';
     Plain: 'plain text';
     Html: 'plain text';
     Html5: 'plain text';
     Raw: 'plain text';
     Pretty: 'plain text'#10;
     Text: 'plain text';
     Strings: 'plain text'),
    (Page: ' '#10' ';
     Plain: #10;
     Html: #10;
     Html5: #10;
     Raw: #10;
     Pretty: '';
     Text: #10;
     Strings: ''));

  SOUP_SELECTORS: array[0..90] of string = (
    'p',
    'P',
    '*',
    '#link1',
    '.sister',
    'a.sister.big',
    'p > b',
    'body a',
    'p a, title',
    '#link1 ~ a',
    '#link1 + a',
    'a[href]',
    '[id=link2]',
    'a[href="http://example.com/elsie"]',
    'a[href^="http://"]',
    'a[href$=tillie]',
    'a[href*=".com/l"]',
    '[class~=sister]',
    '[lang|=en]',
    '[data-x~=two]',
    '[data-x~="one two"]',
    'p[class!=story]',
    'tr:nth-child(1)',
    'tr:nth-child(2n+1)',
    'td:nth-of-type(odd)',
    'td:nth-last-child(1)',
    'tr:nth-child( -n + 2 )',
    'tr:not(.r)',
    'tr:nth-child(2 of .r)',
    'tr:nth-last-child(-n+1 of .r)',
    'p:first-child',
    'p:last-child',
    'p:only-child',
    'p:first-of-type',
    'p:last-of-type',
    'p:only-of-type',
    ':root',
    ':empty',
    'p:empty',
    'div:has(> p)',
    'div:has(p#c)',
    'p:has(+ p)',
    'tr:has(~ .alt)',
    ':is(b, i, title)',
    ':is()',
    ':where(p,)',
    'a:-soup-contains("Lacie")',
    'p:-soup-contains(sisters, one)',
    'p:-soup-contains-own("...")',
    'div > div > p',
    'div p:not(:empty):not([lang])',
    'ul li',
    '.X',
    '.x',
    '[type=checkbox]',
    '[type="checkbox" s]',
    '[ID=C i]',
    'input:checked',
    ':checked',
    ':disabled',
    ':enabled',
    'a:link',
    'a:hover',
    '*|p',
    'svg|p',
    '\#x, #\43 ',
    'thead td + td',
    'td/**/,/* c */th',
    ':scope',
    ':scope > p',
    'p:nth-child(even)',
    'p:nth-child(+3n-1)',
    'p::before',
    'p >',
    '> p',
    'p,,a',
    '',
    'p:foo',
    'p:nth-child(x)',
    'p:not()',
    'a[href',
    'p)',
    'p:is(a',
    '#1',
    '.a..b',
    'a[href=http://x]',
    ':required',
    ':optional',
    'p:is',
    'div:has()',
    'div:has(p:has(a))');

  { the numbers of the tags that each selector finds on each page }
  SOUP_SELECTED: array[0..18, 0..90] of string = (
    ('4 6 10', '4 6 10', '0 1 2 3 4 5 6 7 8 9 10', '7', '7 8 9', '9', '5',
    '7 8 9', '2 7 8 9', '8 9', '8', '7 8 9', '8', '7', '7 8 9', '9', '8',
    '7 8 9', '', '', '', '4', '', '', '', '', '', '', '', '', '4', '10', '',
    '4', '10', '', '0', '', '', '', '', '4 6', '', '2 5', '', '4 6 10', '8',
    '6', '10', '', '', '', '', '', '', '', '', '', '', '', '', '7 8 9', '',
    '4 6 10', '', '', '', '', '0', '', '6', '6', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', '', '', 'error', 'error', 'error'),
    ('4', '4', '0 1 2 3 4 5 6', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '4', '', '', '', '', '', '', '', '', '', '4', '',
    '4', '4', '4', '0', '5', '', '', '', '', '', '3 6', '', '4', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '4', '', '', '',
    '', '0', '', '4', '4', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', '', '', 'error', 'error', 'error'),
    ('0 1', '0 1', '0 1', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '0 1', '', '', '', '', '', '', '', '', '0', '1', '',
    '0', '1', '', '', '1', '1', '', '', '0', '', '', '', '0 1', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '0 1', '', '', '',
    '', '0', '', '1', '1', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', '', '', 'error', 'error', 'error'),
    ('0', '0', '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '0', '', '', '', '', '', '', '', '', '0', '0', '0', '0', '0',
    '0', '0', '', '', '', '', '', '', '', '', '0', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '0', '', '', '', '', '0', '', '',
    '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('', '', '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '0', '', '', '',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', '', '', 'error',
    'error', 'error'),
    ('', '', '0 1 2 3 4', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '4', '4', '', '', '', '', '', '', '', '',
    '', '', '', '0 1 2 3', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '4', '0',
    '', '', '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('2', '2', '0 1 2 3 5 6', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '2', '', '', '', '', '', '', '', '', '', '', '',
    '2', '2', '2', '', '3', '', '', '', '', '', '', '', '2', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '2', '', '', '', '',
    '0', '', '', '', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    '', '', 'error', 'error', 'error'),
    ('', '', '0 1 2', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '0 1 2', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '0', '',
    '', '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('0', '0', '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '0', '', '', '', '', '', '', '', '', '0', '0', '0', '0', '0',
    '0', '', '', '', '', '', '', '', '', '', '0', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '0', '', '', '', '', '0', '', '',
    '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('', '', '0 1 2', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '0', '', '', '0', '0 1', '0', '1 2', '', '', '', '', '', '', '', '0',
    '', '', '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '0',
    'error', 'error', 'error'),
    ('1 2', '1 2', '0 1 2 3', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '1 2', '', '', '', '', '', '', '', '', '1', '',
    '', '1', '2', '', '0', '2 3', '2', '0', '', '1', '', '', '', '1 2', '',
    '1', '', '', '1', '', '', '', '', '', '', '', '', '', '3', '', '', '1 2',
    '', '', '', '', '0', '1 2', '2', '2', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', '', '3', 'error', 'error', 'error'),
    ('', '', '0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '2 6', '2 6 13',
    '3 7 10 14', '4 8 11 15', '2 6 9', '2 13', '9', '9', '', '', '', '', '',
    '', '0', '12 15', '', '', '', '', '6', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '4',
    '3 4 7 8 10 11 14 15', '0', '', '', '', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', '', '', 'error', 'error', 'error'),
    ('', '', '0 1 2 3', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '0', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '1 2 3',
    '0', '', '', '', '3', '', '', '', '', '', '', '', '', '3', '', '', '0',
    '', '', '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('0', '0', '0 1', '', '', '', '', '', '', '', '', '1', '', '', '', '', '',
    '', '', '', '', '0', '', '', '', '', '', '', '', '', '0', '', '', '0',
    '0', '0', '', '', '', '', '', '', '', '', '', '0', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '1', '', '0', '', '', '', '', '0', '',
    '', '', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('2 3 4 6', '2 3 4 6', '0 1 2 3 4 5 6', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '6', '6', '', '2 3 4 6', '', '', '', '', '', '',
    '', '', '2', '2 6', '2', '2 3', '2 6', '2', '0', '3 4', '3 4', '0 1',
    '0 1', '3', '', '', '', '2 3 4 6', '', '', '', '2', '2', '', '', '', '',
    '', '2', '', '', '', '', '', '', '2 3 4 6', '', '', '', '', '0', '3 4 6',
    '3', '3 6', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', '', '',
    'error', 'error', 'error'),
    ('', '', '0 1 2 3 4 5 6 7', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '2 3 7', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '5', '0 3 6', '2 4 5 7', '', '', '', '',
    '', '', '', '0', '', '', '', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', '', '2 3 4', 'error', 'error', 'error'),
    ('', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', '', '', 'error',
    'error', 'error'),
    ('', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', '', '', 'error',
    'error', 'error'),
    ('', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    'error', 'error', 'error', 'error', 'error', 'error', 'error', 'error',
    'error', 'error', 'error', 'error', 'error', 'error', '', '', 'error',
    'error', 'error'));
