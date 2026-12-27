{ Made by src/reportlab_layout_goldens.py from reportlab 5.2.0. }

type
  TGoldStory = record
    Name, Spec, Sum: string;
  end;

const
  { bytes of a PNG file }
  STORY_PNG =
    '89504e470d0a1a0a0000000d49484452000000040000000308020000003b963991' +
    '0000001449444154789c63646064628601161e1e1eec1c000bf500a60b38bd2100' +
    '00000049454e44ae426082';

  STORIES: array[0..353] of TGoldStory = (
    (Name: 'empty'; Spec:
    'doc|300|300|72,72,72,72|0';
    Sum: 'f60f002ee7b17ea416031c6b52278ae0'),
    (Name: 'plain'; Spec:
    'doc|300|300|72,72,72,72|1'#10'p|||Hello world'#10'p|alignment=just' +
    'ify||is and hy'#194#173'phen'#194#173'ation over is paragraph spli' +
    'tting Typography document in reportlab Quick dog. paragraph na'#195 +
    #175've lazy is document paper Typography fox internationalisation ' +
    '&amp; words and caf'#195#169' no'#194#160'break in &lt;tag&gt; jum' +
    'ps 3.14 an reportlab splitting '#226#130#172'5 Typography '#226#130 +
    #172'5 it reportlab brown fox lines 3.14 &lt;tag&gt; fox 3.14 to 3.' +
    '14 lines the caf'#195#169' table of splitting document dog. lazy p' +
    'age jumps &amp; document caf'#195#169' words letters lazy of page ' +
    'internationalisation lines in un'#194#173'be'#194#173'liev'#194#173 +
    'able the internationalisation in page reportlab lazy splitting it ' +
    'lazy';
    Sum: '148e379360ea119c06c02cb9916e18dd'),
    (Name: 'mark0'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||a<b>c';
    Sum: 'error: ValueError'),
    (Name: 'mark1'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<font colour=''red''>x</font>';
    Sum: 'error: ValueError'),
    (Name: 'mark2'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<font size=''x''>a</font>';
    Sum: 'error: ValueError'),
    (Name: 'mark3'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<b>a</i>';
    Sum: 'error: ValueError'),
    (Name: 'mark4'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<seq template=''%(a+)s.%(b)s''/>';
    Sum: '85e2bb500d8e0eeb432f76eaffd5eee3'),
    (Name: 'mark5'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||a<br>b';
    Sum: 'error: ValueError'),
    (Name: 'mark6'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<unknown>a</unknown> b';
    Sum: '8ac7e357cb24fa59ddad988851e1047e'),
    (Name: 'mark7'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||a & b < c';
    Sum: '156323e2e12d872bf7d575e31149393f'),
    (Name: 'mark8'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<super rise=''x''>a</super>';
    Sum: 'error: ValueError'),
    (Name: 'mark9'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<a name=''''/>';
    Sum: 'error: ValueError'),
    (Name: 'mark10'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<img/>';
    Sum: 'error: ValueError'),
    (Name: 'mark11'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||x<u kind=''wavy''>y</u>';
    Sum: 'error: KeyError'),
    (Name: 'mark12'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||';
    Sum: '959b802fc5757ead270868e997790d0b'),
    (Name: 'mark13'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<para>a</para> b';
    Sum: 'error: IndexError'),
    (Name: 'mark14'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<greek>'#226#130#172'</greek>';
    Sum: 'error: KeyError'),
    (Name: 'mark15'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<unichar name=''nothing at all''' +
    '/>';
    Sum: 'error: ValueError'),
    (Name: 'mark16'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<seqreset id=''a'' base=''4''/><' +
    'seq id=''a''/><seqformat id=''a'' value=''I''/><seq id=''a''/><seq' +
    ' id=''a'' inc=''no''/>';
    Sum: 'e345d5e5c689c656fc7e7066f66c1df9'),
    (Name: 'mark17'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<br/>';
    Sum: '959b802fc5757ead270868e997790d0b'),
    (Name: 'mark18'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||a<br/><br/>b ';
    Sum: 'b88ad3e1ad05622e3ecfddc2cafd14b9'),
    (Name: 'mark19'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|||<seqdefault id=''q''/><seq/><seq' +
    'chain order=''q r''/><seq id=''r''/><seq id=''r''/><seq id=''q''/>' +
    '<seq id=''r''/>';
    Sum: '38e2f4f6809db3f04abac5fbe5e0a7cc'),
    (Name: 'para0'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;fontName=Helvetica;autoLeading=max;allowWidows=0;allowOrphan' +
    's=1;spaceShrinkage=0||words words and lazy internationalisation un' +
    #194#173'be'#194#173'liev'#194#173'able na'#195#175've the a Quick ' +
    'justification, document un'#194#173'be'#194#173'liev'#194#173'able' +
    ' un'#194#173'be'#194#173'liev'#194#173'able jumps paragraph &amp; ' +
    'jumps '#226#130#172'5 brown un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble Quick paragraph fox table Quick in un'#194#173'be'#194#173'lie' +
    'v'#194#173'able internationalisation xxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx jumps'#10'p|fontSize=10;leading=12' +
    '.0;alignment=right;fontName=Times-Roman;leftIndent=10;spaceAfter=9' +
    ';autoLeading=max;bulletIndent=0;bulletAnchor=numeric;leftIndent=20' +
    '|'#226#128#162'|page'#10'p|fontSize=8;leading=9.6;alignment=justif' +
    'y;leftIndent=10;rightIndent=10;autoLeading=max;borderColor=red;bor' +
    'derWidth=1.5;underlineColor=blue;strikeColor=red||<i>document '#226 +
    #130#172'5 '#226#130#172'5 &lt;tag&gt;</i> <super>page an table par' +
    'agraph</super> <b>paper paper of words</b> hy'#194#173'phen'#194#173 +
    'ation 3.14 3.14 <b><a href="pdf:other.pdf" color="#336699">interna' +
    'tionalisation hy'#194#173'phen'#194#173'ation brown un'#194#173'be' +
    #194#173'liev'#194#173'able justification, letters an</a> to</b> <s' +
    'trike>Quick brown in</strike> paragraph brown letters it an dog. t' +
    'o na'#195#175've brown letters is dog.table 3.14 page table of 3.1' +
    '4 justification, un'#194#173'be'#194#173'liev'#194#173'able<unicha' +
    'r code="0x20ac"/> <nobr>table to</nobr> 3.14 3.14 of paper <link h' +
    'ref="#here" underline="1" ucolor="navy">document a internationalis' +
    'ation letters the</link> <i>no'#194#160'break un'#194#173'be'#194#173 +
    'liev'#194#173'able document</i> <font face="Courier">na'#195#175'v' +
    'e na'#195#175've '#226#130#172'5</font>'#10'p|fontSize=10;leading=' +
    '12.0;alignment=left;firstLineIndent=-8;spaceShrinkage=0;bulletInde' +
    'nt=0;bulletAnchor=start;leftIndent=20|'#226#128#162'|page lines of' +
    ' page un'#194#173'be'#194#173'liev'#194#173'able in table <link hr' +
    'ef="#here" underline="1" ucolor="rgb(10,200,30)">lines splitting l' +
    'ines</link> &amp; it <link href="#here" underline="1" ucolor="navy' +
    '">'#226#130#172'5 reportlab paragraph an no'#194#160'break is</lin' +
    'k><font face="Helvetica-Bold">&lt;tag&gt; letters na'#195#175've t' +
    'able un'#194#173'be'#194#173'liev'#194#173'able</font> <font color' +
    '="#336699" size="14"><font face="Helvetica-Bold">paper over paper ' +
    'splitting hy'#194#173'phen'#194#173'ation</font> &lt;tag&gt;</font' +
    '>dog. un'#194#173'be'#194#173'liev'#194#173'able an of<seq/> ';
    Sum: '397f3d6d17ff168e43cafc2fb39959f1'),
    (Name: 'para1'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=8;leading=9.6;alignment=r' +
    'ight;firstLineIndent=12;borderColor=blue;borderWidth=1.5||letters ' +
    'Typography and &amp;'#10'p|fontSize=8;leading=9.6;alignment=center' +
    ';fontName=Courier;rightIndent=15;spaceAfter=6;allowWidows=0;underl' +
    'ineOffset=-0.3*L||<nobr>brown is words no'#194#160'break jumps &am' +
    'p; fox splitting</nobr>'#10'p|fontSize=10;leading=12.0;alignment=j' +
    'ustify;leftIndent=25;spaceBefore=12;splitLongWords=0;spaceShrinkag' +
    'e=0;underlineOffset=-0.3*L||a jumps WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWW of over paragraph to of letters &lt;tag&gt; fox lines reportla' +
    'b'#10'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;leftInden' +
    't=25;firstLineIndent=-8;borderPadding=2 5;linkUnderline=1||'#226#130 +
    #172'5 an lines table page in justification, brown<seq/><link href=' +
    '"#here" underline="1" ucolor="red">caf'#195#169' un'#194#173'be'#194 +
    #173'liev'#194#173'able reportlab internationalisation to</link> an' +
    'd in jumps page a <sub rise="3" size="70%"><strong><em>lazy table ' +
    'paper paragraph over page</em></strong> splitting</sub> <u>jumps T' +
    'ypography table un'#194#173'be'#194#173'liev'#194#173'able lazy Qu' +
    'ick</u> <i>and words document paper lazy is</i> <font color="blue"' +
    ' size="-2">and Quick lazy dog. and fox</font>Quick and un'#194#173 +
    'be'#194#173'liev'#194#173'able to<img src="pygold.png" width="20" ' +
    'height="15" valign="sub"/> <u><strike>no'#194#160'break</strike> i' +
    't</u> jumps Quick is <b>words Typography dog. and</b> <u color="#3' +
    '36699" width="0.1*F" offset="-0.2*f" kind="double" gap="1">of the ' +
    'un'#194#173'be'#194#173'liev'#194#173'able lines and table</u> ';
    Sum: '2a69265cab7818bc65c307550a0d9236'),
    (Name: 'para2'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=right;leftIndent=10;firstLineIndent=12;spaceAfter=9;textTransform' +
    '=uppercase;underlineOffset=-0.3*L;linkUnderline=1;bulletIndent=0;b' +
    'ulletAnchor=numeric;leftIndent=20|-|reportlab an it document'#10'p' +
    '|fontSize=10;leading=12.0;alignment=right;leftIndent=10;allowWidow' +
    's=0;allowOrphans=1||to na'#195#175've caf'#195#169' splitting lett' +
    'ers no'#194#160'break Quick is splitting words<i>hy'#194#173'phen'#194 +
    #173'ation words</i> an reportlab un'#194#173'be'#194#173'liev'#194 +
    #173'able &amp; brown brown lazy &amp; a<seq/> &lt;tag&gt; paper ju' +
    'mps page page paper na'#195#175've is Typography un'#194#173'be'#194 +
    #173'liev'#194#173'able 3.14 '#10'p|fontSize=15;leading=18.0;alignm' +
    'ent=center;spaceBefore=12;backColor=navy;endDots= .;splitLongWords' +
    '=0;spaceShrinkage=0;bulletIndent=0;bulletAnchor=numeric;leftIndent' +
    '=20|12.5|<font color="navy" size="7">document paragraph lines in l' +
    'etters over brown</font> <i>un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble letters paper page fox un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble no'#194#160'break reportlab</i> <super>paper splitting dog. le' +
    'tters and Quick &amp; lines</super> <u color="red" width="0.1*F" o' +
    'ffset="-0.2*f" kind="double" gap="1">it</u> paragraph splitting 3.' +
    '14 is and Quick words justification,<unichar name="greek small let' +
    'ter alpha"/> <b>paper is Typography</b> the page fox '#226#130#172 +
    '5 in letters dog.an '#226#130#172'5 reportlab a<unichar name="gree' +
    'k small letter alpha"/> <a href="#here" color="rgb(10,200,30)"><fo' +
    'nt face="Helvetica-Bold">reportlab fox words lazy and fox reportla' +
    'b of</font> Quick</a><super>jumps table</super> an &lt;tag&gt;un'#194 +
    #173'be'#194#173'liev'#194#173'able na'#195#175've over fox un'#194 +
    #173'be'#194#173'liev'#194#173'able'#10'p|fontSize=10;leading=12.0;' +
    'firstLineIndent=12;autoLeading=off;backColor=green;justifyLastLine' +
    '=3;justifyBreaks=1;linkUnderline=1||hy'#194#173'phen'#194#173'atio' +
    'n and to xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxx an';
    Sum: '43371c405eeea8ce3de4792a297c3935'),
    (Name: 'para3'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify;autoLeading=off;textColor=rgb(10,200,30);borderColor=red;' +
    'borderWidth=1;borderRadius=3;splitLongWords=0;justifyLastLine=3;sp' +
    'aceShrinkage=0.1;linkUnderline=1||page jumps and justification, li' +
    'nes jumps <u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1">paragraph an</u><i><strong><em>fox lazy</em>' +
    '</strong> &lt;tag&gt;</i> <sub rise="3" size="70%">'#226#130#172'5' +
    ' &amp; Quick table</sub> '#10'p|fontSize=10;leading=12.0;leftInden' +
    't=10;spaceAfter=9;textColor=#336699;borderColor=red;borderWidth=1;' +
    'borderRadius=3;underlineColor=#336699;strikeColor=red||WWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWW a justification, document document'#10'p|fo' +
    'ntSize=15;leading=18.0;spaceAfter=9||hy'#194#173'phen'#194#173'ati' +
    'on <b><b>hy'#194#173'phen'#194#173'ation internationalisation repo' +
    'rtlab un'#194#173'be'#194#173'liev'#194#173'able internationalisat' +
    'ion the</b> page</b>'#10'p|fontSize=12;leading=14.399999999999999;' +
    'leftIndent=25;firstLineIndent=-8;spaceBefore=5;spaceAfter=6;autoLe' +
    'ading=off||justification, &amp; page brown hy'#194#173'phen'#194#173 +
    'ation jumps no'#194#160'break lazy '#226#130#172'5 page justificat' +
    'ion, page and page internationalisation lazy in dog. lines Typogra' +
    'phy document Typography an fox to a reportlab Typography no'#194#160 +
    'break over un'#194#173'be'#194#173'liev'#194#173'able Typography l' +
    'ines is and and over '#226#130#172'5 of table it it page the repor' +
    'tlab &lt;tag&gt; justification, the of page in 3.14 hy'#194#173'ph' +
    'en'#194#173'ation the is internationalisation hy'#194#173'phen'#194 +
    #173'ation un'#194#173'be'#194#173'liev'#194#173'able caf'#195#169' ' +
    'internationalisation';
    Sum: '7909b19fea9094498d658c591807c44e'),
    (Name: 'para4'; Spec:
    'doc|220|500|40,40,30,30|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=center;spaceAfter=6;borderColor=red;borderWidth=1;b' +
    'orderRadius=3;borderPadding=3||to of hy'#194#173'phen'#194#173'ati' +
    'on words the na'#195#175've caf'#195#169'<img src="pygold.png" wid' +
    'th="10%" height="50%"/>fox letters &amp; the caf'#195#169' &amp; i' +
    't '#10'p|fontSize=8;leading=9.6;alignment=right;fontName=Helvetica' +
    ';spaceAfter=9;splitLongWords=0||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxx Quick'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=justify;spaceAfter=9;textColor=#336699;justifyLastLine=3||' +
    'of lines a splitting abcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghij dog. caf'#195#169' o' +
    'ver Typography paragraph table a splitting and table &amp; na'#195 +
    #175've table words &lt;tag&gt; Quick reportlab justification, repo' +
    'rtlab no'#194#160'break '#226#130#172'5 reportlab caf'#195#169' ju' +
    'mps document Quick'#10'p|fontSize=10;leading=12.0;spaceShrinkage=0' +
    '||<b>paragraph lazy letters dog. justification,</b> <link href="#h' +
    'ere" underline="1" ucolor="navy">over lazy hy'#194#173'phen'#194#173 +
    'ation no'#194#160'break</link> <strike>3.14 dog.</strike> brown an' +
    'd internationalisation table splitting<b>a internationalisation ca' +
    'f'#195#169' &amp;</b> <i>&amp; jumps to '#226#130#172'5 table fox<' +
    '/i><nobr><font face="Courier">Typography</font> brown</nobr> hy'#194 +
    #173'phen'#194#173'ation Typography in brown and page ';
    Sum: '378b73538a16baf18c1fee2c4adacbd9'),
    (Name: 'para5'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=15;leading=18.0;fontName=' +
    'Courier;spaceBefore=12;autoLeading=min;borderColor=red;borderWidth' +
    '=1;borderRadius=3||'#226#130#172'5 table table document 3.14 is '#10 +
    'p|fontSize=8;leading=9.6;alignment=center||in splitting over un'#194 +
    #173'be'#194#173'liev'#194#173'able 3.14 '#226#130#172'5 in splitti' +
    'ng table is is 3.14 inis fox a the and &amp; no'#194#160'break int' +
    'ernationalisation hy'#194#173'phen'#194#173'ation table caf'#195#169 +
    ' is<super>table internationalisation 3.14 over</super> un'#194#173 +
    'be'#194#173'liev'#194#173'able of'#10'p|fontSize=10;leading=12.0;a' +
    'lignment=right;textColor=green;justifyBreaks=1||<font face="Symbol' +
    '"><b>an and Typography a</b> to</font>no'#194#160'breakpaper brown' +
    ' an Typography paper <font face="Helvetica-Bold">'#226#130#172'5</' +
    'font> un'#194#173'be'#194#173'liev'#194#173'able fox page brown br' +
    'own to '#10'p|fontSize=12;leading=14.399999999999999;alignment=rig' +
    'ht;leftIndent=25;allowWidows=0;justifyLastLine=3||<a href="#here" ' +
    'color="red">no'#194#160'break words letters</a>';
    Sum: '3d4acfffbb72765200d6f6f568f85609'),
    (Name: 'para6'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;leftIndent=10;rightIndent=10;spaceBefore=12;borderColor=r' +
    'ed;borderWidth=1;borderRadius=3;splitLongWords=0||&amp; no'#194#160 +
    'break paper xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxx of letters na'#195#175've page paper no'#194#160'break word' +
    's document justification,'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;fontName=Helvetica-Bold;rightIndent=15;spaceBefore=5;autoLea' +
    'ding=off;underlineWidth=2||of'#10'p|fontSize=15;leading=18.0;align' +
    'ment=right;spaceAfter=9;textColor=red;borderColor=red;borderWidth=' +
    '1;borderRadius=3;spaceShrinkage=0;strikeWidth=1;strikeOffset=2;str' +
    'ikeGap=2||words'#10'p|fontSize=15;leading=18.0;alignment=left;spac' +
    'eAfter=6;borderPadding=1 2 3 4;underlineWidth=0.05*F;strikeWidth=1' +
    ';strikeOffset=2;strikeGap=2||splitting Quick in paragraph no'#194#160 +
    'break &lt;tag&gt; '#226#130#172'5 to is toun'#194#173'be'#194#173'l' +
    'iev'#194#173'able fox brown Quick over<img src="pygold.png" width=' +
    '"10%" height="50%"/>over <b>brown</b> <u>&amp; in</u> &amp; no'#194 +
    #160'break na'#195#175've of to of splitting no'#194#160'break fox ' +
    '&lt;tag&gt; Quick no'#194#160'break no'#194#160'break<onDraw name=' +
    '"dot" label="ab"/> &amp; &amp; letters internationalisation is Qui' +
    'ck<a name="here"/>page jumps andletters jumps over to page Quick 3' +
    '.14 the<a name="here"/> <strong><em>lazy it lines document table i' +
    'nternationalisation</em></strong> <i>splitting</i> to&alpha;&nbsp;' +
    '&#65;&#x42;&nosuch; lazy caf'#195#169' letters Quick<seq id="x"/>';
    Sum: '2f031c5d5e4329a22fe9d61fd7ea50fe'),
    (Name: 'para7'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;firstLineIndent=12;spaceBefore=12;borderColor=red;borderW' +
    'idth=1;borderRadius=3||<a href="#here" color="blue">and</a>over ov' +
    'er paper paper and is splitting paragraphdocument<img src="pygold.' +
    'png" width="20" height="15" valign="bottom"/><u color="green" widt' +
    'h="0.1*F" offset="-0.2*f" kind="double" gap="1">'#226#130#172'5 pa' +
    'ragraph fox a un'#194#173'be'#194#173'liev'#194#173'able</u>'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=right;leftIndent' +
    '=10;autoLeading=max;bulletIndent=4;bulletAnchor=end;leftIndent=20|' +
    #226#128#162'|and splitting over is thesplitting fox words '#226#130 +
    #172'5 is Quickjustification, internationalisation reportlab report' +
    'lab paragraph it is reportlab of hy'#194#173'phen'#194#173'ation T' +
    'ypography justification,letters it an jumps document jumps no'#194 +
    #160'break &amp; it '#10'p|fontSize=10;leading=12.0;alignment=justi' +
    'fy;borderColor=#336699;borderWidth=1.5;borderColor=red;borderWidth' +
    '=1;borderRadius=3;allowWidows=0;strikeWidth=1;strikeOffset=2;strik' +
    'eGap=2;bulletIndent=4;bulletAnchor=start;leftIndent=20|12.5|'#226#130 +
    #172'5 '#226#130#172'5 an dog. dog. &amp;<br/> '#10'p|fontSize=10;l' +
    'eading=12.0;alignment=left;firstLineIndent=-8;borderColor=red;bord' +
    'erWidth=1;borderRadius=3;allowOrphans=1;splitLongWords=0||<para al' +
    'ign="right" fg="blue" size="9" lindent="+5">Quick reportlab jumps ' +
    'an</para>';
    Sum: '8f0e41922ad447c801683c5ea5715431'),
    (Name: 'para8'; Spec:
    'doc|300|300|20,30,10,25|1'#10'p|fontSize=15;leading=18.0;alignment' +
    '=center;fontName=Courier;leftIndent=10;firstLineIndent=-8;justifyB' +
    'reaks=1;spaceShrinkage=0;bulletIndent=4;bulletAnchor=numeric;leftI' +
    'ndent=20|'#226#128#162'|in is &amp; is letters Typography document' +
    ' caf'#195#169'<font face="Symbol"><span backColor="navy">words in ' +
    '&amp; na'#195#175've to internationalisation over table</span> Typ' +
    'ography</font> &lt;tag&gt; brown an &lt;tag&gt; splitting lines hy' +
    #194#173'phen'#194#173'ation dog. it<unichar code="0x20ac"/> Typogr' +
    'aphy<a name="here"/>Quick document paper and na'#195#175've<unicha' +
    'r code="0x20ac"/> <i>an Typography paragraph page</i> fox words pa' +
    'ragraph a lines a <font color="#336699" size="7"><font color="gree' +
    'n" size="14">na'#195#175've lazy</font> fox</font> table internati' +
    'onalisation it in in splitting dog. dog.3.14 &amp; in a justificat' +
    'ion, an in isun'#194#173'be'#194#173'liev'#194#173'able un'#194#173 +
    'be'#194#173'liev'#194#173'able caf'#195#169' &lt;tag&gt; na'#195#175 +
    've internationalisation<br/> '#10'p|fontSize=10;leading=12.0;align' +
    'ment=justify;rightIndent=15;borderColor=navy;borderWidth=1.5;allow' +
    'Widows=0;bulletIndent=0;bulletAnchor=middle;leftIndent=20|-|fox sp' +
    'litting paragraph '#226#130#172'5 paragraph na'#195#175've &amp; T' +
    'ypography reportlab dog. page a'#10'p|fontSize=10;leading=12.0;ali' +
    'gnment=left;textColor=navy;borderPadding=3;endDots=.;spaceShrinkag' +
    'e=0.1||<para align="right" fg="blue" size="9" lindent="+5"><a href' +
    '="mailto:a@example.com" color="navy">letters paper</a> <link href=' +
    '"#here" underline="1" ucolor="green">and na'#195#175've jumps and ' +
    'letters an</link> <strike>'#226#130#172'5 a</strike> '#226#130#172 +
    '5 and paragraph internationalisation of brown </para>'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=right;autoLeading=off;textColor=#3366' +
    '99;allowOrphans=1||<strong><em>no'#194#160'break and Typography '#226 +
    #130#172'5 jumps internationalisation dog. in</em></strong>justific' +
    'ation, an caf'#195#169' and brown ';
    Sum: 'b904eb408561751ff00e99ab79157d3a'),
    (Name: 'para9'; Spec:
    'doc|300|300|40,40,30,30|1'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;fontName=Helvetica-Bold;rightIndent=15;spaceBefore=5;bord' +
    'erColor=red;borderWidth=1.5;borderColor=red;borderWidth=1;borderRa' +
    'dius=3;allowWidows=0;bulletIndent=4;bulletAnchor=middle;leftIndent' +
    '=20|-|it Typography is to paper words na'#195#175've is jumps just' +
    'ification, dog. letters'#10'p|fontSize=10;leading=12.0;fontName=He' +
    'lvetica;spaceBefore=5;allowOrphans=1;textTransform=uppercase;under' +
    'lineWidth=2||in Typography lines Quick na'#195#175've letters 3.14' +
    ' reportlab &lt;tag&gt; brown caf'#195#169' abcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'j no'#194#160'break to &lt;tag&gt; table caf'#195#169' jumps no'#194 +
    #160'break table document an paper table Quick justification, and b' +
    'rown is fox in'#10'p|fontSize=12;leading=14.399999999999999;spaceA' +
    'fter=9;borderColor=#336699;borderWidth=1.5;underlineOffset=-1||<a ' +
    'href="https://example.com/a" color="rgb(10,200,30)">internationali' +
    'sation paper</a> '#10'p|fontSize=8;leading=9.6;rightIndent=15;unde' +
    'rlineWidth=2||table na'#195#175've &amp; '#226#130#172'5 table &am' +
    'p; ';
    Sum: 'd3dc58511de5843e69b06ba7d494c630'),
    (Name: 'para10'; Spec:
    'doc|300|300|40,40,30,30|1'#10'p|fontSize=10;leading=12.0;fontName=' +
    'Helvetica;spaceBefore=12;spaceAfter=6;textColor=navy;borderColor=r' +
    'ed;borderWidth=1;borderRadius=3;borderPadding=1 2 3 4||&lt;tag&gt;' +
    ' to page an'#10'p|fontSize=12;leading=14.399999999999999;alignment' +
    '=justify;spaceBefore=12;textColor=navy;borderPadding=2 5;allowWido' +
    'ws=0;textTransform=capitalize;justifyLastLine=3||'#226#130#172'5 i' +
    'nternationalisation to &lt;tag&gt; un'#194#173'be'#194#173'liev'#194 +
    #173'able 3.14 &amp; un'#194#173'be'#194#173'liev'#194#173'able to ' +
    'internationalisation and over'#10'p|fontSize=10;leading=12.0;textT' +
    'ransform=capitalize||na'#195#175've and it over lines is to dog. &' +
    'lt;tag&gt; page letters is'#10'p|fontSize=10;leading=12.0;alignmen' +
    't=justify;fontName=Courier;spaceBefore=5;textColor=rgb(10,200,30);' +
    'borderColor=red;borderWidth=1.5||'#226#130#172'5 of Typography &am' +
    'p; paragraph internationalisation a in ';
    Sum: '094d5be05c3ea823ff9a871fbf0c9cd5'),
    (Name: 'para11'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;spaceBefo' +
    're=12;autoLeading=off;backColor=red;allowOrphans=1;justifyBreaks=1' +
    ';spaceShrinkage=0||<b><b>dog. un'#194#173'be'#194#173'liev'#194#173 +
    'able caf'#195#169' of page na'#195#175've &amp;</b> words</b> '#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=left;leftIndent' +
    '=25;spaceAfter=9;strikeWidth=1;strikeOffset=2;strikeGap=2||<strike' +
    '>internationalisation document un'#194#173'be'#194#173'liev'#194#173 +
    'able lazy internationalisation and reportlab</strike> '#10'p|fontS' +
    'ize=12;leading=14.399999999999999;textColor=navy;allowWidows=0;all' +
    'owOrphans=1;splitLongWords=0;underlineColor=red;strikeColor=red;li' +
    'nkUnderline=1||<bullet color="red" indent="3">a<b>b</b></bullet>Ty' +
    'pography '#226#130#172'5 table paper abcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'p' +
    '|fontSize=12;leading=14.399999999999999;spaceBefore=5;spaceAfter=6' +
    '||document na'#195#175've is a na'#195#175've paper an letters spl' +
    'itting letters paper document';
    Sum: 'b7858163406824ed62bc2460c0bee2d5'),
    (Name: 'para12'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Times-Roman;autoLeading=min;bulletIndent=4;bulletAnc' +
    'hor=start;leftIndent=20|12.5|<u color="rgb(10,200,30)" width="0.1*' +
    'F" offset="-0.2*f" kind="double" gap="1">paragraph over</u> <b>an ' +
    'splitting &lt;tag&gt; dog.</b> <super>no'#194#160'break internatio' +
    'nalisation hy'#194#173'phen'#194#173'ation table &lt;tag&gt; lines' +
    '</super><span backColor="green"><strike>letters caf'#195#169' lett' +
    'ers</strike> hy'#194#173'phen'#194#173'ation</span>caf'#195#169' i' +
    's document page is &lt;tag&gt; na'#195#175've over reportlab fox t' +
    'able fox <font face="times">and table &amp; Quick jumps</font> '#10 +
    'p|fontSize=15;leading=18.0;rightIndent=15;spaceBefore=5;spaceAfter' +
    '=9;borderColor=red;borderWidth=1;borderRadius=3||justification, wo' +
    'rdsan &lt;tag&gt; &amp; '#226#130#172'5 brown<br/> '#10'p|fontSize' +
    '=10;leading=12.0;alignment=right;spaceBefore=5;spaceAfter=9;backCo' +
    'lor=red;allowWidows=0;underlineColor=rgb(10,200,30);strikeColor=re' +
    'd||no'#194#160'break &lt;tag&gt; WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    ' words lazy'#10'p|fontSize=15;leading=18.0;alignment=center;rightI' +
    'ndent=10;textColor=#336699;allowOrphans=1;splitLongWords=0||jumps ' +
    'lazy splitting hy'#194#173'phen'#194#173'ation paragraph ';
    Sum: '41bc50e38aef7f3211625de174818372'),
    (Name: 'para13'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=center;allowOrphans=1;justifyLastLine=3;underlineWi' +
    'dth=2||<a href="https://example.com/a" color="#336699">page caf'#195 +
    #169' reportlab hy'#194#173'phen'#194#173'ation &lt;tag&gt;</a> <b>' +
    '3.14 a 3.14 is and over</b> <i>caf'#195#169'</i> '#10'p|fontSize=1' +
    '0;leading=12.0;alignment=right;fontName=Courier;rightIndent=10;spa' +
    'ceShrinkage=0;underlineWidth=0.05*F;underlineOffset=-1||<bullet co' +
    'lor="red" indent="3">a<b>b</b></bullet><font color="#336699" size=' +
    '"+3">is in an words na'#195#175've</font> '#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=justify;fontName=Helvetica;leftIndent=10;autoLea' +
    'ding=max;borderPadding=2 5;allowWidows=0;allowOrphans=1;underlineW' +
    'idth=2;underlineColor=#336699;strikeColor=red||Quick dog. '#226#130 +
    #172'5 letters of &lt;tag&gt; hy'#194#173'phen'#194#173'ation caf'#195 +
    #169' of &lt;tag&gt; Quick document'#10'p|fontSize=10;leading=12.0;' +
    'leftIndent=25;spaceBefore=12;splitLongWords=0||it';
    Sum: 'ed0280e7b84f902ce9cc0d387e124184'),
    (Name: 'para14'; Spec:
    'doc|400|250|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=center||<super><font face="times">is letters Quick the paper &lt;' +
    'tag&gt; brown</font> internationalisation</super> <link href="#her' +
    'e" underline="1" ucolor="blue"><sub rise="3" size="70%">'#226#130#172 +
    '5 '#226#130#172'5 fox lazy</sub> and</link> of the'#10'p|fontSize=' +
    '10;leading=12.0;alignment=center;spaceBefore=5;allowWidows=0||<i>d' +
    'ocument justification, a reportlab</i>'#10'p|fontSize=10;leading=1' +
    '2.0;alignment=left;fontName=Courier;leftIndent=10;rightIndent=10;b' +
    'orderColor=blue;borderWidth=1.5;linkUnderline=1||hy'#194#173'phen'#194 +
    #173'ation page Quick Quick 3.14 un'#194#173'be'#194#173'liev'#194#173 +
    'able to of paper <u>no'#194#160'break '#226#130#172'5 brown</u><fo' +
    'nt color="#336699" size="7">dog. paragraph fox caf'#195#169' docum' +
    'ent lines caf'#195#169'</font> <nobr><b>'#226#130#172'5 is letters' +
    ' document words an and reportlab</b> dog.</nobr><super>and jumps &' +
    'lt;tag&gt;</super> in paper<a name="here"/> Typography Quick &lt;t' +
    'ag&gt; splitting hy'#194#173'phen'#194#173'ation reportlabletters ' +
    '&amp; dog. wordsdocument lazy &amp; lines 3.14 page document dog. ' +
    'Quick justification, paper no'#194#160'break na'#195#175've intern' +
    'ationalisation dog. page<seq/> <link href="#here" underline="1" uc' +
    'olor="rgb(10,200,30)">reportlab letters hy'#194#173'phen'#194#173'a' +
    'tion paragraph it Typography to reportlab</link>'#10'p|fontSize=15' +
    ';leading=18.0;alignment=right;leftIndent=10;firstLineIndent=-8;spa' +
    'ceBefore=12;autoLeading=max;textColor=blue;borderColor=navy;border' +
    'Width=1.5;borderPadding=1 2 3 4;justifyBreaks=1;bulletIndent=4;bul' +
    'letAnchor=start;leftIndent=20|12.5|caf'#195#169' caf'#195#169' spl' +
    'itting lazy the dog. a the <u color="#336699" width="0.1*F" offset' +
    '="-0.2*f" kind="double" gap="1">justification,</u> of Typography d' +
    'ocument in';
    Sum: '1e322e21534da12673d472009d78a76a'),
    (Name: 'para15'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;fontName=Helvetica-Bold;autoLeading=max;borderPadding=1 2' +
    ' 3 4||an Typography dog. fox internationalisation 3.14<unichar cod' +
    'e="0x20ac"/> paper internationalisation reportlab table <a href="p' +
    'df:other.pdf" color="blue">table &lt;tag&gt; and no'#194#160'break' +
    ' Typography lines over</a> <i>lines Typography</i> un'#194#173'be'#194 +
    #173'liev'#194#173'able is<img src="pygold.png" width="20" height="' +
    '15" valign="text-top"/> no'#194#160'break Quick paper paper table ' +
    '3.14 over page 3.14 the '#226#130#172'5 it <u color="blue" width="' +
    '0.1*F" offset="-0.2*f" kind="double" gap="1"><link href="#here" un' +
    'derline="1" ucolor="blue">the of lines the</link> over</u> '#226#130 +
    #172'5 Typography &amp; &lt;tag&gt; caf'#195#169' reportlab and caf' +
    #195#169'<link href="#here" underline="1" ucolor="rgb(10,200,30)">n' +
    'a'#195#175've fox and 3.14</link> dog. table lazy and fox 3.14 spl' +
    'itting jumps caf'#195#169' '#226#130#172'5 internationalisation it' +
    '<seq id="x"/>'#10'p|fontSize=10;leading=12.0;alignment=left;fontNa' +
    'me=Times-Roman;spaceBefore=12;backColor=navy||3.14 an jumps it fox' +
    ' reportlab<greek>abc</greek> '#10'p|fontSize=8;leading=9.6;alignme' +
    'nt=center;splitLongWords=0||<nobr><a href="pdf:other.pdf" color="r' +
    'gb(10,200,30)">splitting paragraph</a> paragraph</nobr> <strong><e' +
    'm>paragraph document '#226#130#172'5 words</em></strong> letters p' +
    'aper na'#195#175've 3.14 un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e a&alpha;&nbsp;&#65;&#x42;&nosuch;justification, hy'#194#173'phen' +
    #194#173'ation overparagraph caf'#195#169' a the is <u>document dog' +
    '. caf'#195#169' a jumps un'#194#173'be'#194#173'liev'#194#173'able' +
    ' caf'#195#169'</u> it Typography page a '#10'p|fontSize=15;leading' +
    '=18.0;alignment=center;leftIndent=10;spaceBefore=5;autoLeading=max' +
    ';allowOrphans=1;justifyLastLine=3||a document ';
    Sum: 'ea77c3a276bcfd29b04cc3588c3a9b86'),
    (Name: 'para16'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=8;leading=9.6;alignment=j' +
    'ustify;rightIndent=15;spaceBefore=12;textColor=red;borderPadding=1' +
    ' 2 3 4;allowOrphans=1;justifyLastLine=3;linkUnderline=1||and fox T' +
    'ypography an the an un'#194#173'be'#194#173'liev'#194#173'able pap' +
    'er an &amp; dog. Typography lazy &amp; no'#194#160'break lines na'#195 +
    #175've fox fox Typography over lines no'#194#160'break no'#194#160 +
    'break brown &lt;tag&gt; Typography na'#195#175've letters a of &lt' +
    ';tag&gt; un'#194#173'be'#194#173'liev'#194#173'able paper no'#194#160 +
    'break na'#195#175've &lt;tag&gt; splitting an paper no'#194#160'br' +
    'eak splitting Quick internationalisation lazy reportlab dog. inter' +
    'nationalisation Typography of and splitting caf'#195#169' internat' +
    'ionalisation a internationalisation over to paragraph justificatio' +
    'n,'#10'p|fontSize=10;leading=12.0;fontName=Helvetica;autoLeading=m' +
    'in;endDots=.;justifyBreaks=1||dog.'#10'p|fontSize=10;leading=12.0;' +
    'alignment=left;rightIndent=10;spaceBefore=5;borderColor=red;border' +
    'Width=1;borderRadius=3;endDots= .||<strike><font face="Helvetica-B' +
    'old">paper words &lt;tag&gt; document a an</font> dog.</strike> '#10 +
    'p|fontSize=8;leading=9.6;alignment=justify;autoLeading=min||<para ' +
    'align="right" fg="blue" size="9" lindent="+5">it &amp; paper lazy ' +
    'brown the document page'#226#130#172'5 it paper<img src="pygold.pn' +
    'g"/> page is '#226#130#172'5 hy'#194#173'phen'#194#173'ation an it' +
    'document reportlab and splitting caf'#195#169' reportlab table an ' +
    'document internationalisation 3.14 splitting &lt;tag&gt; </para>';
    Sum: 'ea0658a88747fbda2c0fe60dce162b2c'),
    (Name: 'para17'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;leftInden' +
    't=25;backColor=red;allowOrphans=1;bulletIndent=4;bulletAnchor=end;' +
    'leftIndent=20|-|jumps it xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxx &lt;tag&gt; caf'#195#169' paragraph a caf'#195 +
    #169' table paragraph lines '#226#130#172'5 fox dog. caf'#195#169' ' +
    '&amp; in the the an justification, &amp; page an to na'#195#175've' +
    ' words to 3.14 words paper hy'#194#173'phen'#194#173'ation &lt;tag' +
    '&gt; brown lines an the of na'#195#175've it in it &amp; '#226#130 +
    #172'5 reportlab brown '#226#130#172'5 dog. and Quick words jumps p' +
    'aper letters brown 3.14 reportlab page hy'#194#173'phen'#194#173'a' +
    'tion the document'#10'p|fontSize=10;leading=12.0;rightIndent=15;ba' +
    'ckColor=blue;spaceShrinkage=0||Quick to a splitting<seq/> splittin' +
    'g it Quick to document un'#194#173'be'#194#173'liev'#194#173'able ' +
    'the it<unichar code="0x20ac"/><u><sub rise="3" size="70%">caf'#195 +
    #169' un'#194#173'be'#194#173'liev'#194#173'able</sub> over</u> par' +
    'agraph &amp;<img src="pygold.png" width="20" height="15" valign="s' +
    'ub"/> <b>'#226#130#172'5 to fox dog. lazy &amp; jumps</b><nobr><fo' +
    'nt color="blue" size="0.2in">and &lt;tag&gt; brown '#226#130#172'5' +
    ' reportlab caf'#195#169'</font> page</nobr>brown words splitting d' +
    'ocument '#226#130#172'5 reportlab internationalisation paper no'#194 +
    #160'break and caf'#195#169'<img src="pygold.png" width="10%" heigh' +
    't="50%"/> brown Typography foxwords Quick paper 3.14 splitting and' +
    ' paragraph paragraph letters paper words an Quick splitting table ' +
    'splitting splitting'#10'p|fontSize=10;leading=12.0;fontName=Courie' +
    'r;spaceBefore=12;spaceAfter=6;autoLeading=max;borderColor=navy;bor' +
    'derWidth=1.5;splitLongWords=0;underlineColor=navy;strikeColor=red|' +
    '|an'#10'p|fontSize=12;leading=14.399999999999999;alignment=justify' +
    ';spaceBefore=12;autoLeading=min;backColor=navy;textTransform=lower' +
    'case;justifyBreaks=1||<strong><em>Quick no'#194#160'break un'#194#173 +
    'be'#194#173'liev'#194#173'able no'#194#160'break is</em></strong> ' +
    '<link href="#here" underline="1" ucolor="#336699">words reportlab<' +
    '/link> <font color="rgb(10,200,30)" size="0.2in">Typography the ju' +
    'mps an caf'#195#169' no'#194#160'break words lazy</font><super>tab' +
    'le na'#195#175've no'#194#160'break is a table</super> <i>document' +
    ' a lines paragraph</i><a href="mailto:a@example.com" color="red"><' +
    'super>caf'#195#169' caf'#195#169' in paragraph in</super> letters<' +
    '/a>na'#195#175've hy'#194#173'phen'#194#173'ation of in no'#194#160 +
    'break of dog. over dog. na'#195#175've &lt;tag&gt; brown a an <fon' +
    't face="times">lines fox Quick a letters</font> and page page inte' +
    'rnationalisation Typography page internationalisation it<i>splitti' +
    'ng</i> words justification, and caf'#195#169' reportlab fox<img sr' +
    'c="pygold.png" width="20" height="15" valign="3"/>';
    Sum: '9342a9fdc8c6b6605043fd91c253a7c7'),
    (Name: 'para18'; Spec:
    'doc|300|300|40,40,30,30|1'#10'p|fontSize=8;leading=9.6;firstLineIn' +
    'dent=-8;bulletIndent=0;bulletAnchor=start;leftIndent=20|'#226#128#162 +
    '|Typography WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=10;le' +
    'ading=12.0;alignment=justify;borderPadding=3;allowWidows=0;allowOr' +
    'phans=1;endDots= .;underlineWidth=2;bulletIndent=4;bulletAnchor=en' +
    'd;leftIndent=20|-|the in page page splitting paper reportlab lette' +
    'rs letters of page letters'#10'p|fontSize=15;leading=18.0;spaceAft' +
    'er=6;borderColor=rgb(10,200,30);borderWidth=1.5;justifyLastLine=3|' +
    '|a brown and abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghij na'#195#175've'#10'p|fontSiz' +
    'e=10;leading=12.0;borderColor=rgb(10,200,30);borderWidth=1.5;allow' +
    'Orphans=1;endDots=.||lazy '#226#130#172'5 paragraph xxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx brown';
    Sum: 'b3aae700349c0db6cd9972ffa23464d8'),
    (Name: 'para19'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;leftIndent=25;spaceAfter=9;borderColor=green;borderWidth=1.5;' +
    'borderColor=red;borderWidth=1;borderRadius=3;spaceShrinkage=0.1||<' +
    'nobr><u color="green" width="0.1*F" offset="-0.2*f" kind="double" ' +
    'gap="1">paragraph is internationalisation internationalisation spl' +
    'itting</u> reportlab</nobr>'#10'p|fontSize=15;leading=18.0;alignme' +
    'nt=center;fontName=Courier||table the Quick table Quick is in 3.14' +
    ' internationalisation caf'#195#169' an un'#194#173'be'#194#173'lie' +
    'v'#194#173'able'#10'p|fontSize=8;leading=9.6;alignment=justify;rig' +
    'htIndent=15;autoLeading=max;borderColor=red;borderWidth=1;borderRa' +
    'dius=3;spaceShrinkage=0.1;underlineWidth=0.05*F;strikeWidth=1;stri' +
    'keOffset=2;strikeGap=2||&amp; &lt;tag&gt; fox caf'#195#169#10'p|fo' +
    'ntSize=15;leading=18.0;alignment=center;fontName=Times-Roman;space' +
    'Before=12;borderColor=red;borderWidth=1.5||<para align="right" fg=' +
    '"blue" size="9" lindent="+5"><u color="#336699" width="0.1*F" offs' +
    'et="-0.2*f" kind="double" gap="1"><super>un'#194#173'be'#194#173'l' +
    'iev'#194#173'able 3.14 3.14</super> words</u> </para>';
    Sum: 'b3e42f4b8cf652c706ee5f171ee27989'),
    (Name: 'para20'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;firstLine' +
    'Indent=12;autoLeading=off;allowOrphans=1;spaceShrinkage=0;underlin' +
    'eColor=blue;strikeColor=red||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW tab' +
    'le'#10'p|fontSize=15;leading=18.0;firstLineIndent=-8;spaceBefore=5' +
    '||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx is'#10 +
    'p|fontSize=10;leading=12.0;borderColor=#336699;borderWidth=1.5;all' +
    'owWidows=0;bulletIndent=4;bulletAnchor=end;leftIndent=20|12.5|<u>j' +
    'umps</u> the no'#194#160'break document paragraph and an '#10'p|fo' +
    'ntSize=15;leading=18.0;alignment=left;leftIndent=10;linkUnderline=' +
    '1;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|splitting page t' +
    'able Typography paragraph brown words splitting to 3.14 3.14 paper';
    Sum: '534f876737d4cbaa6fe5c48201860754'),
    (Name: 'para21'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Times-Roman;autoLeading=min;textColor=navy;borderPad' +
    'ding=1 2 3 4||<u>and a internationalisation na'#195#175've</u> '#10 +
    'p|fontSize=10;leading=12.0;spaceAfter=6;splitLongWords=0||<nobr><a' +
    ' href="https://example.com/a" color="green">no'#194#160'break</a> ' +
    '&amp;</nobr> '#10'p|fontSize=8;leading=9.6;alignment=center;fontNa' +
    'me=Times-Roman;textColor=green;borderColor=red;borderWidth=1;borde' +
    'rRadius=3||lines justification, justification, over a the fox para' +
    'graph paragraph un'#194#173'be'#194#173'liev'#194#173'able &lt;tag' +
    '&gt; brown &amp; table jumps to document is in to document of na'#195 +
    #175've caf'#195#169' in WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW na'#195#175 +
    've it splitting reportlab Quick'#10'p|fontSize=10;leading=12.0;fon' +
    'tName=Helvetica-Bold;spaceShrinkage=0||the splitting Typography 3.' +
    '14 is page an fox na'#195#175've<b>a over</b> <font color="#336699' +
    '" size="7"><strong><em>of paper reportlab lines of &amp;</em></str' +
    'ong> jumps</font> '#226#130#172'5 words justification, Typography ' +
    '&lt;tag&gt; lines table fox document '#226#130#172'5 3.14 to is<se' +
    'q id="x"/>';
    Sum: '69b93e7b94504178f1947bbc28254ed2'),
    (Name: 'para22'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;spaceBefore=5;autoLeading=max;splitLongWord' +
    's=0;underlineWidth=0.05*F;underlineColor=red;strikeColor=red||<bul' +
    'let color="red" indent="3">a<b>b</b></bullet>document to lazy to f' +
    'ox words words hy'#194#173'phen'#194#173'ation splitting justifica' +
    'tion, xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    ' jumps in &amp; na'#195#175've a no'#194#160'break over an &lt;tag' +
    '&gt; na'#195#175've Quick of is a it internationalisation no'#194#160 +
    'break the in na'#195#175've'#10'p|fontSize=12;leading=14.399999999' +
    '999999;fontName=Helvetica-Bold;leftIndent=10;autoLeading=off;textC' +
    'olor=blue;borderColor=#336699;borderWidth=1.5||WWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWW '#226#130#172'5 paragraph of is'#10'p|fontSize=8;le' +
    'ading=9.6;alignment=right;spaceBefore=5;spaceAfter=6;borderColor=r' +
    'ed;borderWidth=1;borderRadius=3||a '#226#130#172'5 document caf'#195 +
    #169#10'p|fontSize=12;leading=14.399999999999999;alignment=justify;' +
    'spaceBefore=12;strikeWidth=1;strikeOffset=2;strikeGap=2||to paragr' +
    'aph caf'#195#169' a page un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e page reportlab in it over and';
    Sum: '7e290e6f9a1127c15815ee1648da27fb'),
    (Name: 'para23'; Spec:
    'doc|220|500|40,40,30,30|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Helvetica-Bold;autoLeading=min;borderPadding=2 5;bul' +
    'letIndent=0;bulletAnchor=start;leftIndent=20|-|of'#10'p|fontSize=8' +
    ';leading=9.6;alignment=center;fontName=Times-Roman;rightIndent=15;' +
    'firstLineIndent=12;spaceBefore=5;allowOrphans=1||<span backColor="' +
    'rgb(10,200,30)">hy'#194#173'phen'#194#173'ation of jumps it '#226#130 +
    #172'5</span> '#10'p|fontSize=15;leading=18.0;alignment=justify;bul' +
    'letIndent=0;bulletAnchor=numeric;leftIndent=20|-|na'#195#175've no' +
    #194#160'break brown Quick and an is brown a the letters brown'#10'p' +
    '|fontSize=10;leading=12.0;alignment=left;fontName=Helvetica-Bold;r' +
    'ightIndent=10;autoLeading=max;allowWidows=0;allowOrphans=1||an Qui' +
    'ck brown<unichar name="greek small letter alpha"/> ';
    Sum: 'f104562edf7304113073f122d11613ca'),
    (Name: 'para24'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=right;fontName=Helvetica;spaceBefore=5;textColor=bl' +
    'ue;borderColor=red;borderWidth=1.5;borderPadding=3||table<greek>ab' +
    'c</greek><u>&amp;</u><i>Typography dog. hy'#194#173'phen'#194#173'a' +
    'tion splitting no'#194#160'break splitting</i>'#10'p|fontSize=10;l' +
    'eading=12.0;alignment=center;fontName=Times-Roman;textColor=rgb(10' +
    ',200,30)||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxx paragraph'#10'p|fontSize=8;leading=9.6;alignment=center;leftI' +
    'ndent=10;spaceAfter=9;autoLeading=max;endDots=.;underlineOffset=-1' +
    '||abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghij is letters lazy fox'#10'p|fontSize=15;l' +
    'eading=18.0;alignment=center;fontName=Helvetica-Bold;leftIndent=10' +
    ';spaceBefore=12;spaceAfter=9;borderColor=red;borderWidth=1;borderR' +
    'adius=3;endDots=.;justifyLastLine=3||and table an to letters &amp;' +
    ' splitting ';
    Sum: 'f85d18a3c2779310954c0cc316a7725c'),
    (Name: 'para25'; Spec:
    'doc|400|250|20,30,10,25|1'#10'p|fontSize=8;leading=9.6;fontName=Ti' +
    'mes-Roman;leftIndent=10;spaceBefore=12;spaceAfter=6;textColor=#336' +
    '699||jumps justification, Typography paragraph &amp; &amp; xxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx and hy'#194#173 +
    'phen'#194#173'ation paragraph Quick no'#194#160'break in'#10'p|fon' +
    'tSize=8;leading=9.6;alignment=center;fontName=Courier;leftIndent=1' +
    '0;rightIndent=15;autoLeading=min;textColor=navy;linkUnderline=1;bu' +
    'lletIndent=0;bulletAnchor=numeric;leftIndent=20|'#226#128#162'|&lt' +
    ';tag&gt; splitting jumps justification, <font color="navy" size="0' +
    '.2in">dog. internationalisation splitting</font> <strong><em>it an' +
    'd and reportlab hy'#194#173'phen'#194#173'ation na'#195#175've hy'#194 +
    #173'phen'#194#173'ation document</em></strong> '#10'p|fontSize=10;' +
    'leading=12.0;fontName=Helvetica-Bold;rightIndent=10;spaceBefore=5;' +
    'allowWidows=0;justifyLastLine=3||&lt;tag&gt; splitting jumps &lt;t' +
    'ag&gt; page it document lazy and &lt;tag&gt; table paragraph the c' +
    'af'#195#169' the table justification, lines<font color="green" siz' +
    'e="0.2in">Typography &amp; hy'#194#173'phen'#194#173'ation the dog' +
    '. document words</font> <b>is page Quick</b> <sub rise="3" size="7' +
    '0%"><font color="red" size="7">in page paper a table</font> '#226#130 +
    #172'5</sub> '#10'p|fontSize=12;leading=14.399999999999999;alignmen' +
    't=justify;fontName=Helvetica-Bold;firstLineIndent=12;textColor=nav' +
    'y;spaceShrinkage=0||is paragraph of WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWW &lt;tag&gt;';
    Sum: '31d53ca98179c16574ac72ad46ce6619'),
    (Name: 'para26'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=center;borderColor=#336699;borderWidth=1.5;justifyB' +
    'reaks=1||<para align="right" fg="blue" size="9" lindent="+5">split' +
    'ting '#226#130#172'5 of paper in a reportlab table paragraph it an' +
    'd words</para>'#10'p|fontSize=10;leading=12.0;alignment=left;autoL' +
    'eading=min;allowWidows=0;linkUnderline=1;bulletIndent=4;bulletAnch' +
    'or=numeric;leftIndent=20|'#226#128#162'|an letters the words inter' +
    'nationalisation Quick<img src="pygold.png" width="10%" height="50%' +
    '"/> <b>no'#194#160'break brown justification, table is splitting l' +
    'azy</b> '#10'p|fontSize=8;leading=9.6;alignment=left;rightIndent=1' +
    '0;bulletIndent=0;bulletAnchor=end;leftIndent=20|12.5|an splitting ' +
    'in no'#194#160'break'#10'p|fontSize=8;leading=9.6;fontName=Courier' +
    ';leftIndent=10;firstLineIndent=-8||Quick splitting dog. un'#194#173 +
    'be'#194#173'liev'#194#173'able '#226#130#172'5 letters fox paragra' +
    'ph document Typography &lt;tag&gt; no'#194#160'break fox page 3.14' +
    ' reportlab hy'#194#173'phen'#194#173'ation abcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'j table document lazy splitting hy'#194#173'phen'#194#173'ation Qu' +
    'ick in justification, caf'#195#169' jumps over &lt;tag&gt; paper';
    Sum: '25a4c69fd7216f9b2fe771d488e3e700'),
    (Name: 'para27'; Spec:
    'doc|220|500|72,72,72,72|1'#10'p|fontSize=8;leading=9.6;leftIndent=' +
    '10;firstLineIndent=12;spaceAfter=9;borderColor=red;borderWidth=1;b' +
    'orderRadius=3;underlineWidth=2||fox the brown a internationalisati' +
    'on &lt;tag&gt; dog.<a name="here"/> brown document<img src="pygold' +
    '.png"/> to internationalisation &lt;tag&gt; it justification, spli' +
    'tting page reportlab lazy is na'#195#175've hy'#194#173'phen'#194#173 +
    'ation dog. table <span backColor="blue">of internationalisation</s' +
    'pan><i>the &amp;</i> <font face="Symbol">fox table paragraph Quick' +
    ' document the</font> no'#194#160'break lazy jumps lines document i' +
    't over '#226#130#172'5 lines letters &amp; &amp; hy'#194#173'phen'#194 +
    #173'ation the the and splitting it <a href="mailto:a@example.com" ' +
    'color="navy">jumps lines is of jumps</a> reportlab page over &amp;' +
    ' paper words in Typography '#10'p|fontSize=15;leading=18.0;alignme' +
    'nt=justify;leftIndent=25;spaceAfter=9;justifyLastLine=3||is Typogr' +
    'aphy to letters internationalisation 3.14 &lt;tag&gt; &lt;tag&gt; ' +
    'it document the na'#195#175've un'#194#173'be'#194#173'liev'#194#173 +
    'able an '#226#130#172'5 dog. paper dog. lines letters lines and pa' +
    'per splitting lazy is and caf'#195#169' 3.14 3.14 an hy'#194#173'p' +
    'hen'#194#173'ation justification, 3.14 lines is fox splitting just' +
    'ification, '#226#130#172'5 na'#195#175've fox fox reportlab it jus' +
    'tification, an an dog. no'#194#160'break a &amp; fox paper an line' +
    's '#226#130#172'5 hy'#194#173'phen'#194#173'ation Quick &amp;'#10'p' +
    '|fontSize=12;leading=14.399999999999999;autoLeading=off;allowOrpha' +
    'ns=1;bulletIndent=4;bulletAnchor=start;leftIndent=20|12.5|lazy doc' +
    'ument abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghij of of'#10'p|fontSize=12;leading=14.' +
    '399999999999999;alignment=justify;rightIndent=10;firstLineIndent=1' +
    '2;borderPadding=3||paper dog. document paragraph paper reportlab i' +
    't table '#226#130#172'5 Typography fox it';
    Sum: '700e48ce7958044685fe5657a591d312'),
    (Name: 'para28'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;rightInde' +
    'nt=15||Quick internationalisation in reportlab '#10'p|fontSize=15;' +
    'leading=18.0;fontName=Helvetica-Bold;spaceBefore=12;spaceAfter=6;e' +
    'ndDots= .||<link href="#here" underline="1" ucolor="green">a the</' +
    'link> jumps dog. na'#195#175've dog. '#10'p|fontSize=10;leading=12' +
    '.0;alignment=justify;fontName=Helvetica;textColor=blue;borderColor' +
    '=red;borderWidth=1.5||internationalisation an of justification, do' +
    'cument the letters justification, <u>letters table an brown page</' +
    'u> na'#195#175've dog. is paragraph <i>jumps paper &lt;tag&gt;</i>' +
    'an it '#226#130#172'5 hy'#194#173'phen'#194#173'ation&alpha;&nbsp;' +
    '&#65;&#x42;&nosuch;<font face="Courier">brown &amp; dog. caf'#195#169 +
    ' &amp; hy'#194#173'phen'#194#173'ation 3.14</font> '#10'p|fontSize' +
    '=10;leading=12.0;alignment=left;fontName=Times-Roman;spaceBefore=5' +
    ';borderColor=red;borderWidth=1.5;borderColor=red;borderWidth=1;bor' +
    'derRadius=3||is paragraph and table dog. is Typography document sp' +
    'litting Typography in paragraph';
    Sum: '7a152bd74ff4e15fec59212bd62ed92f'),
    (Name: 'para29'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;rightIndent=15;firstLineIndent=-8;autoLeading=max;textColor=n' +
    'avy||<bullet color="red" indent="3">a<b>b</b></bullet>internationa' +
    'lisation the &lt;tag&gt; it lazy dog. and '#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=justify;splitLongWords=0;justifyLastLine=3;under' +
    'lineColor=green;strikeColor=red||<u color="red" width="0.1*F" offs' +
    'et="-0.2*f" kind="double" gap="1"><u color="#336699" width="0.1*F"' +
    ' offset="-0.2*f" kind="double" gap="1">the lazy dog. '#226#130#172 +
    '5 na'#195#175've</u> brown</u> <span backColor="blue">paragraph 3.' +
    '14 Quick</span> a internationalisation Typography document '#226#130 +
    #172'5 un'#194#173'be'#194#173'liev'#194#173'able is document '#226 +
    #130#172'5 internationalisation &lt;tag&gt;<onDraw name="dot" label' +
    '="ab"/> fox jumps<unichar code="0x20ac"/> '#226#130#172'5 lazy fox' +
    ' lines<u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind' +
    '="double" gap="1">page internationalisation reportlab na'#195#175'v' +
    'e to internationalisation over</u> an no'#194#160'break Quick lazy' +
    ' table splitting a &lt;tag&gt; lazy un'#194#173'be'#194#173'liev'#194 +
    #173'able document <strike>un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le a is and '#226#130#172'5 no'#194#160'break na'#195#175've</stri' +
    'ke> 3.14 letters Quickparagraph <b>paper words reportlab a interna' +
    'tionalisation paper</b> '#10'p|fontSize=10;leading=12.0;alignment=' +
    'left;spaceAfter=6;autoLeading=off;textColor=#336699;borderColor=re' +
    'd;borderWidth=1;borderRadius=3;allowOrphans=1||Typography over lin' +
    'es document document un'#194#173'be'#194#173'liev'#194#173'able do' +
    'g. justification, caf'#195#169' &amp; words an over Typography of ' +
    'internationalisation '#226#130#172'5 dog. brown no'#194#160'break ' +
    'of splitting paper &lt;tag&gt; lines of '#226#130#172'5 un'#194#173 +
    'be'#194#173'liev'#194#173'able page na'#195#175've brown to a an c' +
    'af'#195#169' brown internationalisation document over '#226#130#172 +
    '5 &amp; &lt;tag&gt; is of is of of dog. fox paper page 3.14 words ' +
    'the an document '#226#130#172'5 letters words table'#10'p|fontSize' +
    '=8;leading=9.6;alignment=justify;rightIndent=15;autoLeading=off||<' +
    'bullet color="red" indent="3">a<b>b</b></bullet>document hy'#194#173 +
    'phen'#194#173'ation dog. 3.14 &amp; document it jumps fox letters ' +
    'paper in of reportlab in lazy Typography to no'#194#160'break lett' +
    'ers dog. to '#226#130#172'5 WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW hy'#194 +
    #173'phen'#194#173'ation paragraph paper to 3.14 caf'#195#169' is';
    Sum: 'deabf6dfccbe770d19cd520011e27efe'),
    (Name: 'para30'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;leftIndent=10;splitLongWords=0;spaceShrinkage=0.1||<font ' +
    'color="red" size="7">and an '#226#130#172'5 page table to letters<' +
    '/font> words fox Quick no'#194#160'break Quick table <b>Typography' +
    ' hy'#194#173'phen'#194#173'ation of '#226#130#172'5 3.14 the</b> <' +
    'link href="#here" underline="1" ucolor="rgb(10,200,30)">splitting ' +
    'words paragraph '#226#130#172'5</link> <u>fox and &lt;tag&gt;</u>w' +
    'ords lines<a name="here"/> brown lines '#10'p|fontSize=10;leading=' +
    '12.0;fontName=Helvetica;rightIndent=15;firstLineIndent=12;spaceAft' +
    'er=9;textColor=red||&lt;tag&gt; in to in splitting &lt;tag&gt; wor' +
    'ds paragraph an and reportlab lazy'#10'p|fontSize=8;leading=9.6;al' +
    'ignment=right;fontName=Helvetica-Bold;spaceAfter=6;autoLeading=off' +
    ';borderColor=red;borderWidth=1;borderRadius=3;borderPadding=2 5;al' +
    'lowWidows=0||<a href="#here" color="red">jumps in table an of</a> ' +
    #10'p|fontSize=15;leading=18.0;alignment=justify;fontName=Helvetica' +
    '-Bold;underlineWidth=0.05*F||and';
    Sum: '264ce9f00829dc54867f92efe88c9bd7'),
    (Name: 'para31'; Spec:
    'doc|300|300|20,30,10,25|1'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify;spaceAfter=9;justifyBreaks=1||<u>reportlab lazy fox lines' +
    ' 3.14 Quick is brown</u> '#10'p|fontSize=15;leading=18.0;spaceBefo' +
    're=12||hy'#194#173'phen'#194#173'ation &amp; brown paragraph a &am' +
    'p; jumps the is &amp; dog. of justification, to in page Typography' +
    ' document Typography the &amp; lines lazy paragraph paper fox dog.' +
    ' lines page of is it and paragraph words paper fox words paragraph' +
    ' table of no'#194#160'break brown dog. un'#194#173'be'#194#173'lie' +
    'v'#194#173'able splitting the '#226#130#172'5 letters '#226#130#172 +
    '5 &amp; words dog. table splitting internationalisation &amp; line' +
    's in no'#194#160'break'#10'p|fontSize=8;leading=9.6;alignment=righ' +
    't;rightIndent=15;autoLeading=max;borderPadding=1 2 3 4;allowWidows' +
    '=0;allowOrphans=1||document'#10'p|fontSize=15;leading=18.0;alignme' +
    'nt=right;leftIndent=10;allowWidows=0;splitLongWords=0;justifyBreak' +
    's=1;linkUnderline=1||of '#226#130#172'5 <strong><em>Typography</em' +
    '></strong> <i>Typography &amp;</i> an an dog. splitting lazy the o' +
    'f <font color="rgb(10,200,30)" size="0.2in">to Quick letters it a ' +
    'justification, internationalisation internationalisation</font> ju' +
    'stification, lazy dog. dog. splitting justification, letters and d' +
    'ocument na'#195#175've words Typography justification,<seq/><b>bro' +
    'wn</b> an Typography splitting paper brown paragraph<u color="navy' +
    '" width="0.1*F" offset="-0.2*f" kind="double" gap="1">justificatio' +
    'n, the un'#194#173'be'#194#173'liev'#194#173'able</u> internationa' +
    'lisation no'#194#160'break paragraph reportlab Typography caf'#195 +
    #169' to internationalisation letters Typography na'#195#175've rep' +
    'ortlab jumps a lines<strike>na'#195#175've</strike><strong><em>is ' +
    'over and document</em></strong> ';
    Sum: 'c0b04099f7b44a3531e3bfad91d0c8d1'),
    (Name: 'para32'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;spaceAfte' +
    'r=6;borderColor=green;borderWidth=1.5;splitLongWords=0;underlineWi' +
    'dth=2||an lazy the paragraph of &lt;tag&gt; Quick a lazy lazy line' +
    's brown 3.14 <span backColor="rgb(10,200,30)">in Quick</span>in th' +
    'e &lt;tag&gt; is Typography<unichar name="greek small letter alpha' +
    '"/> <i><a href="#here" color="navy">lazy and justification, '#226#130 +
    #172'5 Typography of a to</a> na'#195#175've</i> <b>of</b><font fac' +
    'e="Courier"><b>a</b> reportlab</font><i>letters document it over</' +
    'i> <link href="#here" underline="1" ucolor="blue">no'#194#160'brea' +
    'k reportlab</link> &lt;tag&gt; internationalisation words and un'#194 +
    #173'be'#194#173'liev'#194#173'able caf'#195#169' the brown un'#194 +
    #173'be'#194#173'liev'#194#173'able Typography to &lt;tag&gt; split' +
    'ting <strike>a na'#195#175've paper un'#194#173'be'#194#173'liev'#194 +
    #173'able letters</strike> un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le to 3.14 un'#194#173'be'#194#173'liev'#194#173'able internationa' +
    'lisation lines over it lines reportlab'#10'p|fontSize=8;leading=9.' +
    '6;alignment=justify;fontName=Courier;leftIndent=25;backColor=navy;' +
    'justifyBreaks=1;linkUnderline=1||justification, '#226#130#172'5 of' +
    '<sub rise="3" size="70%">a an page dog. words document '#226#130#172 +
    '5</sub>words document na'#195#175've lines of jumps words words in' +
    ' it jumps splitting words a splitting justification,<u>the paragra' +
    'ph over to internationalisation caf'#195#169' internationalisation' +
    '</u>'#10'p|fontSize=15;leading=18.0;fontName=Courier;textColor=blu' +
    'e||<i>table brown</i> '#10'p|fontSize=8;leading=9.6;fontName=Helve' +
    'tica-Bold;textColor=rgb(10,200,30);allowOrphans=1;underlineOffset=' +
    '-1||<bullet color="red" indent="3">a<b>b</b></bullet>lazy reportla' +
    'b letters 3.14';
    Sum: 'b4ef74c26df7b76948a54a6a4ee917d8'),
    (Name: 'para33'; Spec:
    'doc|300|300|20,30,10,25|1'#10'p|fontSize=8;leading=9.6;textColor=n' +
    'avy||<bullet color="red" indent="3">a<b>b</b></bullet>xxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx paper paper jumps' +
    ' paper paragraph is reportlab document no'#194#160'break is brown ' +
    'is reportlab 3.14 paragraph jumps Typography splitting lines an do' +
    'g. splitting lazy hy'#194#173'phen'#194#173'ation of &amp; dog. la' +
    'zy to reportlab'#10'p|fontSize=12;leading=14.399999999999999;fontN' +
    'ame=Courier;leftIndent=25;rightIndent=15;justifyLastLine=3||&lt;ta' +
    'g&gt; the hy'#194#173'phen'#194#173'ation paragraph caf'#195#169' ' +
    'table document no'#194#160'break over in dog. is letters caf'#195#169 +
    ' internationalisation letters letters un'#194#173'be'#194#173'liev' +
    #194#173'able paragraph caf'#195#169' caf'#195#169' over page repor' +
    'tlab hy'#194#173'phen'#194#173'ation the internationalisation docu' +
    'ment over internationalisation justification, it dog. is letters &' +
    'lt;tag&gt; the '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173 +
    'able in letters brown page of Typography no'#194#160'break Typogra' +
    'phy a paper reportlab brown and the in over and over page internat' +
    'ionalisation paper abcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghij'#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;alignment=left;fontName=Courier;firstLineIn' +
    'dent=-8;spaceBefore=12;spaceAfter=6;autoLeading=min;textColor=#336' +
    '699;textTransform=uppercase;justifyBreaks=1||Typography lines spli' +
    'tting a &lt;tag&gt; table &lt;tag&gt; letters and xxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx splitting splitting i' +
    't'#10'p|fontSize=12;leading=14.399999999999999;alignment=center;fo' +
    'ntName=Times-Roman;spaceBefore=12;allowWidows=0||words a '#226#130 +
    #172'5 words no'#194#160'break &lt;tag&gt; to an and 3.14 in the no' +
    #194#160'break to Quick 3.14 letters reportlab reportlab justificat' +
    'ion, page dog. is paragraph caf'#195#169' document lines hy'#194#173 +
    'phen'#194#173'ation fox over brown Typography internationalisation' +
    ' caf'#195#169' over dog. and to page un'#194#173'be'#194#173'liev'#194 +
    #173'able 3.14 justification, to to &lt;tag&gt; 3.14 paragraph &amp' +
    '; '#226#130#172'5 the lazy paragraph lazy letters lazy no'#194#160 +
    'break table a in 3.14';
    Sum: '946d8f2ff36277bec1451725182d44c3'),
    (Name: 'para34'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;fontName=' +
    'Courier;borderColor=red;borderWidth=1;borderRadius=3;justifyBreaks' +
    '=1||a<br/><u><font color="navy" size="-2">words internationalisati' +
    'on jumps document hy'#194#173'phen'#194#173'ation</font> justifica' +
    'tion,</u>'#10'p|fontSize=15;leading=18.0;rightIndent=10;spaceAfter' +
    '=6;backColor=red;borderColor=red;borderWidth=1.5;endDots=.;underli' +
    'neWidth=0.05*F||<para align="right" fg="blue" size="9" lindent="+5' +
    '">it brown hy'#194#173'phen'#194#173'ation lines &lt;tag&gt; and p' +
    'aragraph na'#195#175've jumps<a href="mailto:a@example.com" color=' +
    '"blue">internationalisation is brown no'#194#160'break document</a' +
    '>internationalisation no'#194#160'break splitting reportlab report' +
    'lab lines is hy'#194#173'phen'#194#173'ation<font face="Symbol">ju' +
    'mps document of fox it document paper</font> <nobr><link href="#he' +
    're" underline="1" ucolor="blue">justification, it 3.14 it Typograp' +
    'hy</link> caf'#195#169'</nobr> page &lt;tag&gt; reportlab a lazydo' +
    'cument words '#226#130#172'5 paper <i>jumps</i> <font color="blue"' +
    ' size="-2">over brown &lt;tag&gt; 3.14 over '#226#130#172'5</font>' +
    ' <super>table jumps paper in</super> <strike>brown jumps of</strik' +
    'e> <strike><font color="green" size="7">caf'#195#169' brown hy'#194 +
    #173'phen'#194#173'ation to document</font> table</strike> </para>'#10 +
    'p|fontSize=10;leading=12.0;allowWidows=0;allowOrphans=1;bulletInde' +
    'nt=4;bulletAnchor=numeric;leftIndent=20|-|na'#195#175've in '#226#130 +
    #172'5 letters document paragraph Quick splitting 3.14 brown page j' +
    'umps the the over na'#195#175've and words in fox na'#195#175've a' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghij un'#194#173'be'#194#173'liev'#194#173'able' +
    ' is justification, reportlab '#226#130#172'5 brown lines is caf'#195 +
    #169#10'p|fontSize=8;leading=9.6;alignment=left;rightIndent=15;auto' +
    'Leading=max;linkUnderline=1;bulletIndent=4;bulletAnchor=middle;lef' +
    'tIndent=20|'#226#128#162'|of jumps over a Quick in 3.14 splitting ' +
    'no'#194#160'break a dog. &lt;tag&gt; jumps document un'#194#173'be' +
    #194#173'liev'#194#173'able an no'#194#160'break lazy lazy Typograp' +
    'hy an fox hy'#194#173'phen'#194#173'ation &lt;tag&gt; &amp; no'#194 +
    #160'break table Typography over &lt;tag&gt; of words un'#194#173'b' +
    'e'#194#173'liev'#194#173'able brown document fox na'#195#175've pa' +
    'per &lt;tag&gt; Quick hy'#194#173'phen'#194#173'ation in &lt;tag&g' +
    't; is table '#226#130#172'5 to splitting words it to 3.14 na'#195#175 +
    've it &amp; brown 3.14 paragraph no'#194#160'break &lt;tag&gt;';
    Sum: 'eb62ef33c7f78c8951d7cf37a660e576'),
    (Name: 'para35'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=8;leading=9.6;firstLineIn' +
    'dent=12;autoLeading=min;allowWidows=0||caf'#195#169' Typography '#10 +
    'p|fontSize=8;leading=9.6;alignment=center;rightIndent=10;autoLeadi' +
    'ng=off;borderColor=green;borderWidth=1.5;underlineOffset=-1;linkUn' +
    'derline=1||words WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW paragraph brown' +
    ' fox of over Typography paper internationalisation caf'#195#169' n' +
    'o'#194#160'break brown'#10'p|fontSize=15;leading=18.0;spaceAfter=6' +
    ';allowWidows=0;justifyBreaks=1;spaceShrinkage=0||caf'#195#169' '#226 +
    #130#172'5 caf'#195#169' table table brown &amp; to table <i><nobr>' +
    'fox &lt;tag&gt; brown</nobr> caf'#195#169'</i>'#10'p|fontSize=10;l' +
    'eading=12.0;fontName=Helvetica;firstLineIndent=-8;spaceBefore=12;u' +
    'nderlineOffset=-1||<b>3.14 reportlab '#226#130#172'5</b> Quick<img' +
    ' src="pygold.png" width="10%" height="50%"/> brown &lt;tag&gt; pag' +
    'e reportlab and na'#195#175've fox <b>3.14 Quick Typography 3.14</' +
    'b><u color="green" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">lazy na'#195#175've lines</u> is dog. page a Typography a &lt' +
    ';tag&gt; caf'#195#169' <sub rise="3" size="70%"><a href="#here" co' +
    'lor="red">words</a> it</sub>and hy'#194#173'phen'#194#173'ation le' +
    'tters splitting no'#194#160'break &amp; internationalisation &amp;' +
    '<img src="pygold.png" width="20" height="15" valign="bottom"/> ';
    Sum: 'ee5c8944241334447cd38e2e0678001e'),
    (Name: 'para36'; Spec:
    'doc|400|250|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;fontName=' +
    'Times-Roman||and jumps document the '#226#130#172'5 an 3.14 and hy' +
    #194#173'phen'#194#173'ation words Typography<unichar code="0x20ac"' +
    '/> un'#194#173'be'#194#173'liev'#194#173'able over letters'#10'p|f' +
    'ontSize=8;leading=9.6;fontName=Helvetica-Bold;leftIndent=25;rightI' +
    'ndent=10;allowOrphans=1;endDots=.;underlineOffset=-0.3*L;underline' +
    'Color=navy;strikeColor=red||<para align="right" fg="blue" size="9"' +
    ' lindent="+5">a na'#195#175've lazy letters is reportlab brown a n' +
    'a'#195#175've lines caf'#195#169' justification, dog. it hy'#194#173 +
    'phen'#194#173'ation fox words un'#194#173'be'#194#173'liev'#194#173 +
    'able is'#226#130#172'5a letters hy'#194#173'phen'#194#173'ationQui' +
    'ck page page jumps jumps to<a name="here"/> Typography page in jum' +
    'ps letters the</para>'#10'p|fontSize=15;leading=18.0;spaceAfter=6;' +
    'underlineColor=blue;strikeColor=red||an table fox page letters in ' +
    'document dog. document justification, &lt;tag&gt; a over justifica' +
    'tion, &amp; paper na'#195#175've internationalisation &amp; '#226#130 +
    #172'5 '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173'able t' +
    'o a to to 3.14 it a in'#10'p|fontSize=10;leading=12.0;rightIndent=' +
    '10;firstLineIndent=-8;borderPadding=3;spaceShrinkage=0;underlineCo' +
    'lor=red;strikeColor=red||to fox un'#194#173'be'#194#173'liev'#194#173 +
    'able and WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW in splitting reportlab ' +
    'table in over Quick a a Typography the an &lt;tag&gt; reportlab Ty' +
    'pography fox in Typography page document un'#194#173'be'#194#173'l' +
    'iev'#194#173'able Quick internationalisation words fox paper it an' +
    'd the it dog. over lazy lines splitting &amp; &lt;tag&gt; dog. in ' +
    'lazy reportlab jumps na'#195#175've 3.14 na'#195#175've 3.14 na'#195 +
    #175've lazy jumps letters no'#194#160'break justification, paper T' +
    'ypography &amp; in';
    Sum: '4b23ab219fe66d87d421180a79faef15'),
    (Name: 'para37'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;firstLineIndent=12;spaceBefore=12;textColor' +
    '=green;textTransform=lowercase;justifyLastLine=3||document lines l' +
    'ines lazy'#10'p|fontSize=15;leading=18.0;alignment=center;leftInde' +
    'nt=25;firstLineIndent=-8;autoLeading=off;borderColor=green;borderW' +
    'idth=1.5;underlineColor=red;strikeColor=red||<para align="right" f' +
    'g="blue" size="9" lindent="+5">splitting lazy and and document rep' +
    'ortlab paper document </para>'#10'p|fontSize=8;leading=9.6;fontNam' +
    'e=Courier;autoLeading=max;linkUnderline=1||Quick document fox hy'#194 +
    #173'phen'#194#173'ation page <span backColor="rgb(10,200,30)"><sup' +
    'er>no'#194#160'break document in is of &amp;</super> paragraph</sp' +
    'an> of pageis na'#195#175've 3.14 lines <u>over Quick</u> reportla' +
    'b a un'#194#173'be'#194#173'liev'#194#173'able reportlab jumps Qui' +
    'ck no'#194#160'break words paper paragraph 3.14 &lt;tag&gt; brown ' +
    'jumps &amp; '#10'p|fontSize=12;leading=14.399999999999999;rightInd' +
    'ent=15;firstLineIndent=-8;borderColor=red;borderWidth=1;borderRadi' +
    'us=3||&amp; brown justification, no'#194#160'break';
    Sum: '0b2df53168431eb9686d6e10d428848c'),
    (Name: 'para38'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=15;leading=18.0;rightInde' +
    'nt=10||<u color="red" width="0.1*F" offset="-0.2*f" kind="double" ' +
    'gap="1">paper un'#194#173'be'#194#173'liev'#194#173'able is words ' +
    'document '#226#130#172'5</u>'#10'p|fontSize=12;leading=14.39999999' +
    '9999999;alignment=justify;leftIndent=10;spaceBefore=5;borderColor=' +
    'green;borderWidth=1.5;endDots=.;underlineWidth=2;strikeWidth=1;str' +
    'ikeOffset=2;strikeGap=2||an lines<img src="pygold.png" width="20" ' +
    'height="15" valign="bottom"/> <nobr>paragraph un'#194#173'be'#194#173 +
    'liev'#194#173'able jumps</nobr>'#10'p|fontSize=15;leading=18.0;ali' +
    'gnment=justify;firstLineIndent=-8;spaceBefore=5;autoLeading=max;st' +
    'rikeWidth=1;strikeOffset=2;strikeGap=2||<u>page</u><nobr>lazy para' +
    'graph justification,</nobr> letters table caf'#195#169' hy'#194#173 +
    'phen'#194#173'ation in page and a fox an<seq id="x"/>no'#194#160'b' +
    'reak reportlab splitting lazy over fox &lt;tag&gt; a splitting lin' +
    'es letters words letters &lt;tag&gt; of reportlab '#10'p|fontSize=' +
    '10;leading=12.0;alignment=right;textColor=navy;borderColor=green;b' +
    'orderWidth=1.5;bulletIndent=0;bulletAnchor=middle;leftIndent=20|-|' +
    '<a href="document:here" color="red">a a words paragraph &amp; inte' +
    'rnationalisation</a>brown in 3.14 un'#194#173'be'#194#173'liev'#194 +
    #173'able page &amp; no'#194#160'break splitting caf'#195#169' word' +
    's<seq id="x"/> splitting<img src="pygold.png"/>in the<unichar code' +
    '="0x20ac"/> internationalisation &amp; jumps and lines justificati' +
    'on, is &amp;<a name="here"/> jumps and Quick justification, Typogr' +
    'aphy fox na'#195#175've an<font face="times">3.14</font><strong><e' +
    'm>&amp; of lazy an jumps 3.14</em></strong> <b>is jumps a a page t' +
    'he jumps</b>paper the it an jumps paragraph<i><i>no'#194#160'break' +
    ' internationalisation is words</i> brown</i>it justification, Typo' +
    'graphy 3.14 &lt;tag&gt; and table ';
    Sum: '26588a644eaae684d527165416d2b9e6'),
    (Name: 'para39'; Spec:
    'doc|400|250|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;backColor' +
    '=red;borderColor=red;borderWidth=1;borderRadius=3||the paragraph a' +
    'nd an lines is jumps Quick<br/> <link href="#here" underline="1" u' +
    'color="green">na'#195#175've na'#195#175've paragraph un'#194#173'b' +
    'e'#194#173'liev'#194#173'able it no'#194#160'break dog. caf'#195#169 +
    '</link><font color="#336699" size="-2">over '#226#130#172'5 to</fo' +
    'nt> lazy jumps page caf'#195#169' Typography caf'#195#169' letters' +
    ' lazy words reportlab hy'#194#173'phen'#194#173'ation'#10'p|fontSi' +
    'ze=15;leading=18.0;alignment=right||<i>lines</i>'#226#130#172'5 it' +
    ' document na'#195#175've table over '#10'p|fontSize=15;leading=18.' +
    '0;alignment=right;fontName=Times-Roman;spaceBefore=5;spaceAfter=9;' +
    'underlineOffset=-1||paragraph '#10'p|fontSize=8;leading=9.6;alignm' +
    'ent=right;rightIndent=15;autoLeading=max;spaceShrinkage=0.1||parag' +
    'raph over hy'#194#173'phen'#194#173'ation page paragraph '#226#130 +
    #172'5 letters<br/> <b>lazy page over</b> of<u color="navy" width="' +
    '0.1*F" offset="-0.2*f" kind="double" gap="1"><i>document lazy pape' +
    'r is</i> justification,</u> <b><nobr>over jumps '#226#130#172'5 wo' +
    'rds</nobr> no'#194#160'break</b>paragraph page justification, of p' +
    'aper an over jumps of justification, brown &amp; page to paper an ' +
    'is it &amp; words splitting paper<greek>abc</greek><link href="#he' +
    're" underline="1" ucolor="green">Quick over brown &lt;tag&gt; brow' +
    'n brown</link><link href="#here" underline="1" ucolor="green">Typo' +
    'graphy page na'#195#175've in caf'#195#169' reportlab</link> <b>in' +
    'ternationalisation a words letters over paragraph</b> hy'#194#173'p' +
    'hen'#194#173'ation is words ';
    Sum: 'a7ddb4289a77a7d9970ecec3bcf4bf50'),
    (Name: 'para40'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=right;fontName=Helvetica;spaceAfter=9||<bullet color="red" indent' +
    '="3">a<b>b</b></bullet>in over to fox in lines a paragraph lines &' +
    'lt;tag&gt; to an 3.14 document '#226#130#172'5 to hy'#194#173'phen' +
    #194#173'ation dog. is table brown words lines dog. page dog. split' +
    'ting Typography justification, of'#10'p|fontSize=10;leading=12.0;f' +
    'irstLineIndent=12;textColor=blue;backColor=rgb(10,200,30)||<a href' +
    '="#here" color="rgb(10,200,30)">na'#195#175've lines brown of brow' +
    'n of na'#195#175've</a>'#10'p|fontSize=10;leading=12.0;spaceBefore' +
    '=5;justifyLastLine=3;underlineOffset=-0.3*L;underlineColor=blue;st' +
    'rikeColor=red||na'#195#175've justification, paragraph na'#195#175 +
    've lines fox dog. &lt;tag&gt;<unichar code="0x20ac"/> splitting it' +
    ' justification, it to internationalisation jumps no'#194#160'break' +
    '<u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind="doub' +
    'le" gap="1">table a over na'#195#175've hy'#194#173'phen'#194#173'a' +
    'tion &lt;tag&gt; un'#194#173'be'#194#173'liev'#194#173'able jumps<' +
    '/u> <i>in Typography in Quick the page reportlab internationalisat' +
    'ion</i> no'#194#160'break a a an na'#195#175've over an the paragr' +
    'aph reportlab&alpha;&nbsp;&#65;&#x42;&nosuch; to an page Typograph' +
    'y table lazy and caf'#195#169' of words dog. document paragraph 3.' +
    '14 it page&amp; no'#194#160'break is reportlab and over<a name="he' +
    're"/> '#10'p|fontSize=12;leading=14.399999999999999;alignment=left' +
    ';fontName=Helvetica;autoLeading=max||<font color="blue" size="0.2i' +
    'n">&amp; un'#194#173'be'#194#173'liev'#194#173'able brown reportla' +
    'b un'#194#173'be'#194#173'liev'#194#173'able jumps caf'#195#169'</' +
    'font>caf'#195#169' the paper &lt;tag&gt; na'#195#175've is interna' +
    'tionalisation<seq/> ';
    Sum: '34ba21b8c162c24bf1f3293bf78bac57'),
    (Name: 'para41'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;firstLineIndent=-8;backColor=navy;borderPadding=1 2 3 4;u' +
    'nderlineOffset=-1||<para align="right" fg="blue" size="9" lindent=' +
    '"+5">dog. paragraph words and <super>&lt;tag&gt;</super> <b>of '#226 +
    #130#172'5 internationalisation table &amp;</b> hy'#194#173'phen'#194 +
    #173'ation an splitting dog. un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble &amp; in dog. over over justification, &amp; table jumps jumps' +
    ' and paragraph paper<font face="Courier">of hy'#194#173'phen'#194#173 +
    'ation hy'#194#173'phen'#194#173'ation brown a paragraph &amp; and<' +
    '/font> </para>'#10'p|fontSize=10;leading=12.0;alignment=justify;fo' +
    'ntName=Times-Roman;allowOrphans=1||dog. lazy Quick document un'#194 +
    #173'be'#194#173'liev'#194#173'able and un'#194#173'be'#194#173'lie' +
    'v'#194#173'able reportlab a 3.14 table an reportlab paper jumps ju' +
    'mps is Quick table &lt;tag&gt; table reportlab is and &lt;tag&gt; ' +
    'caf'#195#169' 3.14 to paper na'#195#175've in un'#194#173'be'#194#173 +
    'liev'#194#173'able paper lazy words jumps lazy and na'#195#175've ' +
    'in document Typography in lazy caf'#195#169' reportlab lines paper' +
    ' internationalisation letters fox an and paragraph &amp; in over &' +
    'lt;tag&gt; no'#194#160'break hy'#194#173'phen'#194#173'ation'#10'p' +
    '|fontSize=10;leading=12.0;alignment=center;leftIndent=25;rightInde' +
    'nt=15;firstLineIndent=12||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW brown'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify;spaceAfter=6;textColo' +
    'r=red;allowWidows=0||splitting internationalisation 3.14 a';
    Sum: '2ee1ae3bd025aa9fc2f69f7605f9b5ac'),
    (Name: 'para42'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=right;fontName=Courier;spaceBefore=5||<bullet color' +
    '="red" indent="3">a<b>b</b></bullet>lines Typography document is a' +
    'n internationalisation words splitting brown document no'#194#160'b' +
    'reak dog. WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=8;leadi' +
    'ng=9.6;alignment=center;spaceShrinkage=0.1;underlineWidth=0.05*F||' +
    'a lines '#226#130#172'5 paper un'#194#173'be'#194#173'liev'#194#173 +
    'able na'#195#175've reportlab is justification, in page table lett' +
    'ers brown is justification, Quick it 3.14 paragraph document brown' +
    ' over &amp; an page hy'#194#173'phen'#194#173'ation brown fox lazy' +
    #10'p|fontSize=12;leading=14.399999999999999;alignment=center;fontN' +
    'ame=Courier;spaceBefore=12;backColor=green||<para align="right" fg' +
    '="blue" size="9" lindent="+5">paragraph &lt;tag&gt; in the words '#226 +
    #130#172'5 brown<a name="here"/> Typography a 3.14 over paper of<im' +
    'g src="pygold.png" width="20" height="15" valign="text-top"/>words' +
    ' dog.<seq id="x"/> paper words page table caf'#195#169' lazy dog. ' +
    'page fox<img src="pygold.png"/> letters page is splitting it un'#194 +
    #173'be'#194#173'liev'#194#173'able &amp;lines &amp; table fox <u c' +
    'olor="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1"' +
    '><font face="Symbol">brown paragraph dog.</font> &lt;tag&gt;</u> <' +
    'strong><em>justification, letters justification, an brown</em></st' +
    'rong> a jumps Quick jumps to over fox &lt;tag&gt; jumps an paper r' +
    'eportlab the<u color="navy" width="0.1*F" offset="-0.2*f" kind="do' +
    'uble" gap="1">brown splitting lazy an &lt;tag&gt; reportlab</u> </' +
    'para>'#10'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;textC' +
    'olor=red;borderColor=red;borderWidth=1;borderRadius=3||&lt;tag&gt;' +
    ' page paragraphwords caf'#195#169' lazy is no'#194#160'break<img s' +
    'rc="pygold.png"/> <font face="Symbol">page table</font> internatio' +
    'nalisation paper lines the justification,<img src="pygold.png" wid' +
    'th="20" height="15" valign="bottom"/> it hy'#194#173'phen'#194#173 +
    'ation caf'#195#169' Typography <span backColor="navy"><nobr>an Qui' +
    'ck is words lines table and</nobr> lines</span><u color="green" wi' +
    'dth="0.1*F" offset="-0.2*f" kind="double" gap="1"><i>international' +
    'isation letters a '#226#130#172'5</i> letters</u> ';
    Sum: '47afc229fc61ea53d5513cc693ba7fdf'),
    (Name: 'para43'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;fontName=Times-Roman;autoLeading=max;textColor=blue;bulletIn' +
    'dent=4;bulletAnchor=start;leftIndent=20|12.5|'#226#130#172'5 na'#195 +
    #175've dog. splitting caf'#195#169' a paragraph hy'#194#173'phen'#194 +
    #173'ation un'#194#173'be'#194#173'liev'#194#173'able an &lt;tag&gt' +
    '; caf'#195#169' un'#194#173'be'#194#173'liev'#194#173'able '#226#130 +
    #172'5 na'#195#175've hy'#194#173'phen'#194#173'ation a jumps &amp;' +
    ' brown Typography dog. &lt;tag&gt; '#226#130#172'5 Typography of &' +
    'amp; reportlab &amp; hy'#194#173'phen'#194#173'ation fox paragraph' +
    ' dog. splitting is dog. internationalisation and an '#226#130#172'5' +
    ' un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194#173 +
    'ation lines to words in splitting un'#194#173'be'#194#173'liev'#194 +
    #173'able &lt;tag&gt; paper internationalisation caf'#195#169' brow' +
    'n paper letters internationalisation over it &lt;tag&gt; a'#10'p|f' +
    'ontSize=12;leading=14.399999999999999;firstLineIndent=12;spaceBefo' +
    're=5||page table Typography a page letters internationalisation na' +
    #195#175'velazy over words over<greek>abc</greek> <b>letters jumps ' +
    'words</b> in&lt;tag&gt; paragraph<br/> <a href="https://example.co' +
    'm/a" color="blue">hy'#194#173'phen'#194#173'ation 3.14 document wo' +
    'rds no'#194#160'break hy'#194#173'phen'#194#173'ation and</a> word' +
    's the na'#195#175've hy'#194#173'phen'#194#173'ation over to parag' +
    'raph <span backColor="rgb(10,200,30)"><u>&lt;tag&gt; document</u> ' +
    'the</span> no'#194#160'break na'#195#175've reportlab the &lt;tag&' +
    'gt; <i><u color="navy" width="0.1*F" offset="-0.2*f" kind="double"' +
    ' gap="1">hy'#194#173'phen'#194#173'ation over splitting '#226#130#172 +
    '5 &amp;</u> to</i>a '#226#130#172'5 dog. jumps and &lt;tag&gt; un'#194 +
    #173'be'#194#173'liev'#194#173'able <b><a href="#here" color="green' +
    '">letters fox</a> lazy</b><font color="navy" size="0.2in">&lt;tag&' +
    'gt; over document '#226#130#172'5 fox paper an</font> '#10'p|fontS' +
    'ize=12;leading=14.399999999999999;alignment=justify;fontName=Times' +
    '-Roman;rightIndent=10;spaceBefore=12;justifyBreaks=1||<strike>3.14' +
    ' Quick caf'#195#169' internationalisation</strike>'#10'p|fontSize=' +
    '12;leading=14.399999999999999;spaceBefore=5||in lines it paper bro' +
    'wn dog. and un'#194#173'be'#194#173'liev'#194#173'able justificati' +
    'on, an lazy jumps';
    Sum: '5205d86c537acf7eccb0bc33fb9cb319'),
    (Name: 'para44'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=8;leading=9.6;leftIndent=' +
    '10;textColor=green;allowWidows=0;underlineWidth=2;underlineColor=b' +
    'lue;strikeColor=red||the 3.14 lines of of paragraph to of of split' +
    'ting paragraph internationalisation'#10'p|fontSize=10;leading=12.0' +
    ';fontName=Helvetica;firstLineIndent=-8;spaceBefore=12;spaceAfter=9' +
    ';underlineWidth=2;underlineOffset=-1;linkUnderline=1||<font color=' +
    '"rgb(10,200,30)" size="14">'#226#130#172'5 '#226#130#172'5 table i' +
    'nternationalisation paper an paper to</font>'#10'p|fontSize=8;lead' +
    'ing=9.6;alignment=center;spaceBefore=5;autoLeading=off;splitLongWo' +
    'rds=0||Typography hy'#194#173'phen'#194#173'ation lazy&alpha;&nbsp' +
    ';&#65;&#x42;&nosuch;caf'#195#169' lines splitting <b>brown justifi' +
    'cation, Typography fox '#226#130#172'5 hy'#194#173'phen'#194#173'a' +
    'tion dog.</b> caf'#195#169' table words lazy a <strike><span backC' +
    'olor="navy">'#226#130#172'5 words internationalisation Typography ' +
    #226#130#172'5 justification, no'#194#160'break Typography</span> i' +
    's</strike> 3.14 words jumps caf'#195#169' Typography a'#10'p|fontS' +
    'ize=8;leading=9.6;spaceBefore=12;autoLeading=max||justification, t' +
    'able of and 3.14 words justification, caf'#195#169' the over justi' +
    'fication, un'#194#173'be'#194#173'liev'#194#173'able 3.14 &lt;tag&' +
    'gt; paper and caf'#195#169' justification, lines &lt;tag&gt; the s' +
    'plitting a internationalisation internationalisation paper lazy do' +
    'cument &lt;tag&gt; jumps over internationalisation over paper lazy' +
    ' fox Quick over reportlab words page to page is to dog. paragraph ' +
    'letters paragraph dog. un'#194#173'be'#194#173'liev'#194#173'able ' +
    'page no'#194#160'break paragraph lazy words in an table a';
    Sum: '68dc24d0658f7ffe06d7cec2075126f4'),
    (Name: 'para45'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=8;leading=9.6;alignment=c' +
    'enter;fontName=Courier;leftIndent=25;justifyBreaks=1;bulletIndent=' +
    '4;bulletAnchor=start;leftIndent=20|12.5|no'#194#160'break words &l' +
    't;tag&gt;<greek>abc</greek> <u>splitting to an internationalisatio' +
    'n document reportlab</u>3.14 reportlab the &amp; in<b>words to let' +
    'ters</b> and paper &amp; '#226#130#172'5 over Quick justification,' +
    'jumps of is the is hy'#194#173'phen'#194#173'ation lazy un'#194#173 +
    'be'#194#173'liev'#194#173'able no'#194#160'break lines thehy'#194#173 +
    'phen'#194#173'ation<br/> <u color="red" width="0.1*F" offset="-0.2' +
    '*f" kind="double" gap="1">table &amp; table to is it</u> <b>is hy'#194 +
    #173'phen'#194#173'ation Typography in na'#195#175've a no'#194#160 +
    'break a</b> <a href="https://example.com/a" color="green">to fox &' +
    'amp; dog. '#226#130#172'5 table over</a><strike>internationalisati' +
    'on 3.14 caf'#195#169' words hy'#194#173'phen'#194#173'ation and a<' +
    '/strike>'#10'p|fontSize=12;leading=14.399999999999999;alignment=ju' +
    'stify;fontName=Helvetica;spaceAfter=6;textTransform=capitalize;spl' +
    'itLongWords=0;underlineWidth=0.05*F;underlineOffset=-1||WWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWW and of lines paper'#10'p|fontSize=8;leadin' +
    'g=9.6;alignment=center;firstLineIndent=12;spaceAfter=6;autoLeading' +
    '=min||3.14 an splitting dog. it '#226#130#172'5 lines a '#10'p|fon' +
    'tSize=8;leading=9.6;alignment=left;firstLineIndent=12;autoLeading=' +
    'off;textColor=blue;splitLongWords=0;underlineWidth=2||<font face="' +
    'Symbol">fox Quick over Quick</font> <u color="blue" width="0.1*F" ' +
    'offset="-0.2*f" kind="double" gap="1">paper</u> the words &lt;tag&' +
    'gt; paper '#226#130#172'5 Quick in table<seq id="x"/> <a href="htt' +
    'ps://example.com/a" color="rgb(10,200,30)">of an</a> lazy letters ' +
    'dog. hy'#194#173'phen'#194#173'ation table Typography na'#195#175'v' +
    'e<span backColor="red"><strike>lines page 3.14 it words splitting ' +
    'is</strike> '#226#130#172'5</span> <u color="green" width="0.1*F" ' +
    'offset="-0.2*f" kind="double" gap="1"><super>un'#194#173'be'#194#173 +
    'liev'#194#173'able an</super> &lt;tag&gt;</u> <font color="navy" s' +
    'ize="-2">the words brown</font> <a href="document:here" color="rgb' +
    '(10,200,30)"><span backColor="red">to</span> is</a>paper is 3.14 s' +
    'plitting paper is &amp; paper<onDraw name="dot" label="ab"/>paper ' +
    'jumpswords caf'#195#169' page Quick paper is it<sub rise="3" size=' +
    '"70%"><u>justification, a is &lt;tag&gt; an</u> table</sub> lines ' +
    'na'#195#175've justification, na'#195#175've lines ';
    Sum: 'd4cf6ddbb1f6147405bc692cf74b7bd3'),
    (Name: 'para46'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;firstLineIndent=-8;allowOrphans=1;bulletIndent=4;bulletAn' +
    'chor=numeric;leftIndent=20|'#226#128#162'|<span backColor="navy">n' +
    'a'#195#175've</span><a href="document:here" color="rgb(10,200,30)"' +
    '><font color="rgb(10,200,30)" size="14">document the over it</font' +
    '> document</a> Quick &amp; reportlab hy'#194#173'phen'#194#173'ati' +
    'on 3.14 caf'#195#169' a paper it is dog.<br/>'#10'p|fontSize=10;le' +
    'ading=12.0;fontName=Courier;firstLineIndent=-8;textColor=red;borde' +
    'rColor=red;borderWidth=1;borderRadius=3;endDots=.;splitLongWords=0' +
    ';underlineOffset=-0.3*L;bulletIndent=0;bulletAnchor=end;leftIndent' +
    '=20|12.5|<strong><em>caf'#195#169'</em></strong>'#10'p|fontSize=10' +
    ';leading=12.0;alignment=justify;fontName=Helvetica;spaceBefore=12;' +
    'spaceAfter=9;textColor=#336699;borderColor=red;borderWidth=1;borde' +
    'rRadius=3;allowOrphans=1||no'#194#160'break<img src="pygold.png" w' +
    'idth="10%" height="50%"/>na'#195#175've '#226#130#172'5 caf'#195#169 +
    'and &lt;tag&gt; an to<img src="pygold.png" width="10%" height="50%' +
    '"/> a un'#194#173'be'#194#173'liev'#194#173'able<br/>document hy'#194 +
    #173'phen'#194#173'ation lines table fox a lazy lazy 3.14 of<strike' +
    '>'#226#130#172'5 3.14 &amp; &amp; 3.14 &amp; justification, jumps<' +
    '/strike> <u>3.14 &amp; lazy 3.14 '#226#130#172'5 words jumps</u>hy' +
    #194#173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble paper words Typography page <u color="rgb(10,200,30)" width="0' +
    '.1*F" offset="-0.2*f" kind="double" gap="1"><strong><em>lines spli' +
    'tting paper splitting Typography Quick over dog.</em></strong> the' +
    '</u><super>table a internationalisation</super> &lt;tag&gt; <link ' +
    'href="#here" underline="1" ucolor="green">page is to table paragra' +
    'ph &amp;</link> <super><b>jumps letters lines</b> hy'#194#173'phen' +
    #194#173'ation</super>'#10'p|fontSize=10;leading=12.0;alignment=rig' +
    'ht;rightIndent=10;spaceAfter=6||hy'#194#173'phen'#194#173'ation xx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx the dog' +
    '. fox Quick of un'#194#173'be'#194#173'liev'#194#173'able brown na' +
    #195#175've letters is jumps';
    Sum: '0e521bc6d5b8eec933fa919d12508f4e'),
    (Name: 'para47'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify;fontName=Helvetica;spaceBefore=5;justifyBreaks=1;spaceShr' +
    'inkage=0.1||<strong><em>na'#195#175've Quick lazy caf'#195#169' in' +
    '</em></strong><sub rise="3" size="70%">lines table Quick over lazy' +
    '</sub> words splitting paragraph Typography &amp; '#226#130#172'5 ' +
    #10'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;spaceBefore=' +
    '12;spaceAfter=6;autoLeading=max;borderColor=red;borderWidth=1;bord' +
    'erRadius=3;bulletIndent=4;bulletAnchor=start;leftIndent=20|12.5|<s' +
    'trong><em>splitting &lt;tag&gt; 3.14 internationalisation caf'#195 +
    #169'</em></strong> '#10'p|fontSize=10;leading=12.0;alignment=right' +
    ';fontName=Courier;spaceBefore=12;bulletIndent=4;bulletAnchor=end;l' +
    'eftIndent=20|12.5|a reportlab reportlab and splitting Quick the re' +
    'portlab is page caf'#195#169' 3.14 document a internationalisation' +
    ' a Quick un'#194#173'be'#194#173'liev'#194#173'able &amp; to split' +
    'ting internationalisation 3.14 in hy'#194#173'phen'#194#173'ation ' +
    '3.14 of paper un'#194#173'be'#194#173'liev'#194#173'able '#226#130 +
    #172'5 the it lines an brown no'#194#160'break justification, in of' +
    ' no'#194#160'break un'#194#173'be'#194#173'liev'#194#173'able in w' +
    'ords and table hy'#194#173'phen'#194#173'ation brown brown a &lt;t' +
    'ag&gt; reportlab words over lines document it &lt;tag&gt; dog. bro' +
    'wn an'#10'p|fontSize=10;leading=12.0;alignment=left;firstLineInden' +
    't=12;spaceAfter=9;autoLeading=max;textTransform=lowercase;endDots=' +
    '.;underlineWidth=0.05*F;bulletIndent=4;bulletAnchor=end;leftIndent' +
    '=20|12.5|3.14 no'#194#160'break &amp; reportlab na'#195#175've bro' +
    'wn Typography Quick <strong><em>of internationalisation page fox n' +
    'o'#194#160'break Typography paper</em></strong> ';
    Sum: '87b59309edad26a1a2242705ecb4d33a'),
    (Name: 'para48'; Spec:
    'doc|220|500|72,72,72,72|1'#10'p|fontSize=8;leading=9.6;firstLineIn' +
    'dent=-8;allowWidows=0||<para align="right" fg="blue" size="9" lind' +
    'ent="+5">3.14 internationalisation &lt;tag&gt; and no'#194#160'bre' +
    'ak table paper <a href="mailto:a@example.com" color="rgb(10,200,30' +
    ')">an paper fox lazy justification, reportlab</a> <b>Typography it' +
    ' letters to jumps an na'#195#175've justification,</b><nobr>lines<' +
    '/nobr> over reportlab Typography un'#194#173'be'#194#173'liev'#194 +
    #173'able <b>no'#194#160'break</b> &lt;tag&gt; &lt;tag&gt; jumps in' +
    'Quick of no'#194#160'break brown splitting dog. paragraph <strike>' +
    'in it &amp; justification, page</strike>hy'#194#173'phen'#194#173'a' +
    'tion brown<greek>abc</greek> <b>letters over</b><nobr>splitting th' +
    'e page</nobr>reportlab an<onDraw name="dot" label="ab"/><font face' +
    '="times">hy'#194#173'phen'#194#173'ation '#226#130#172'5</font><st' +
    'rong><em>&amp; lazy caf'#195#169' lines paper an</em></strong></pa' +
    'ra>'#10'p|fontSize=15;leading=18.0;firstLineIndent=-8;spaceAfter=9' +
    ';textColor=navy;spaceShrinkage=0||<b><sub rise="3" size="70%">page' +
    ' words document brown letters</sub> 3.14</b> document &lt;tag&gt;b' +
    'rown<onDraw name="dot" label="ab"/>splitting justification, justif' +
    'ication, &lt;tag&gt; document<sub rise="3" size="70%">paper hy'#194 +
    #173'phen'#194#173'ation lazy un'#194#173'be'#194#173'liev'#194#173 +
    'able &amp; brown</sub> fox caf'#195#169' &lt;tag&gt; caf'#195#169' ' +
    'letters table<unichar name="greek small letter alpha"/> <b>reportl' +
    'ab it document over un'#194#173'be'#194#173'liev'#194#173'able wor' +
    'ds</b> '#10'p|fontSize=8;leading=9.6;alignment=right;rightIndent=1' +
    '0;allowWidows=0;endDots= .;justifyLastLine=3;underlineWidth=2||int' +
    'ernationalisation letters letters caf'#195#169' lazy jumps<seq/> <' +
    'font face="Courier">document lazy dog. internationalisation jumps<' +
    '/font><b><sub rise="3" size="70%">letters it</sub> is</b> '#10'p|f' +
    'ontSize=10;leading=12.0;rightIndent=15||&lt;tag&gt; a internationa' +
    'lisation lines Quick letters paper '#226#130#172'5 paragraph of to' +
    ' '#226#130#172'5 <link href="#here" underline="1" ucolor="#336699"' +
    '>brown an 3.14 page 3.14</link> <font color="blue" size="+3">and</' +
    'font><strong><em>words reportlab 3.14</em></strong>and lazy intern' +
    'ationalisation document internationalisation<greek>abc</greek> in ' +
    'words is paper it paragraph jumps<img src="pygold.png" width="20" ' +
    'height="15" valign="top"/> ';
    Sum: '29eab7ad0df69531af7b078d98acaec9'),
    (Name: 'para49'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=8;leading=9.6;borderPaddi' +
    'ng=1 2 3 4;endDots= .;underlineColor=rgb(10,200,30);strikeColor=re' +
    'd||<font color="#336699" size="14">reportlab paper Quick</font> '#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15;spaceBefore=5;autoLeadin' +
    'g=min;textColor=blue;backColor=rgb(10,200,30);borderPadding=3;spli' +
    'tLongWords=0||over page in dog.<img src="pygold.png" width="10%" h' +
    'eight="50%"/>'#10'p|fontSize=10;leading=12.0;alignment=right;fontN' +
    'ame=Courier;spaceBefore=12;spaceAfter=6;textColor=navy;endDots=.;s' +
    'plitLongWords=0;justifyLastLine=3;underlineWidth=2;bulletIndent=4;' +
    'bulletAnchor=end;leftIndent=20|-|<i>page and and lazy splitting re' +
    'portlab</i> of &lt;tag&gt; over in no'#194#160'break paragraph in ' +
    'and the paragraph no'#194#160'break 3.14 splitting Quick na'#195#175 +
    've words in lines &lt;tag&gt; words an caf'#195#169' brown un'#194 +
    #173'be'#194#173'liev'#194#173'able <font color="#336699" size="-2"' +
    '>hy'#194#173'phen'#194#173'ation</font>un'#194#173'be'#194#173'lie' +
    'v'#194#173'able a <span backColor="blue">document caf'#195#169' an' +
    'd Typography paragraph reportlab</span> &amp; over hy'#194#173'phe' +
    'n'#194#173'ation no'#194#160'break is a is internationalisation un' +
    #194#173'be'#194#173'liev'#194#173'able paper dog. hy'#194#173'phen' +
    #194#173'ation 3.14 Typography document Quick and na'#195#175've'#226 +
    #130#172'5 and justification, '#226#130#172'5 '#226#130#172'5 lines' +
    ' 3.14 an<img src="pygold.png"/> '#10'p|fontSize=15;leading=18.0;al' +
    'ignment=left;allowWidows=0;splitLongWords=0;justifyLastLine=3||jum' +
    'ps document of lazy';
    Sum: '66366bcd4e569304926c99926e37836f'),
    (Name: 'para50'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;fontName=Helvetica-Bold;borderColor=blue;borderWidth=1.5;' +
    'underlineColor=green;strikeColor=red||<font color="blue" size="7">' +
    'over reportlab fox Quick</font> '#10'p|fontSize=8;leading=9.6;left' +
    'Indent=25;firstLineIndent=12;borderColor=red;borderWidth=1;borderR' +
    'adius=3;allowWidows=0;splitLongWords=0||<span backColor="#336699">' +
    'a and jumps in an jumps</span> '#10'p|fontSize=12;leading=14.39999' +
    '9999999999;alignment=right;leftIndent=25;rightIndent=15;spaceBefor' +
    'e=5;borderColor=red;borderWidth=1;borderRadius=3;allowWidows=0;all' +
    'owOrphans=1;justifyLastLine=3||and page abcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij a' +
    'nd document internationalisation is justification, an is dog. pape' +
    'r lines'#10'p|fontSize=15;leading=18.0;alignment=justify;leftInden' +
    't=10||it is caf'#195#169' the internationalisation &lt;tag&gt; tab' +
    'le in page '#226#130#172'5 splitting &lt;tag&gt;';
    Sum: 'b176eed8a4aa733d8028a140efe638c2'),
    (Name: 'para51'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;spaceAfter=9;textColor=#336699;justifyBreaks=1||a table o' +
    'ver an paragraph lines &amp; Typography paper internationalisation' +
    ' fox over'#10'p|fontSize=8;leading=9.6;alignment=left;fontName=Tim' +
    'es-Roman;rightIndent=15;spaceBefore=5;spaceAfter=6;borderColor=blu' +
    'e;borderWidth=1.5;allowWidows=0;endDots= .;justifyBreaks=1||to int' +
    'ernationalisation is and to caf'#195#169' 3.14 letters dog. fox 3.' +
    '14 page na'#195#175've in a '#226#130#172'5 to na'#195#175've just' +
    'ification, lines no'#194#160'break '#226#130#172'5 '#226#130#172'5' +
    ' in to letters lazy na'#195#175've words splitting xxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx letters 3.14 dog. la' +
    'zy the dog. dog. to fox document over internationalisation na'#195 +
    #175've paper an un'#194#173'be'#194#173'liev'#194#173'able na'#195 +
    #175've an table lazy of of table jumps na'#195#175've words jumps ' +
    'table jumps internationalisation'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=center;spaceBefore=5;textTransform=uppercase;linkUnderline' +
    '=1||page Quick brown justification, lines table '#226#130#172'5 3.' +
    '14 the un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5 ' +
    'splitting splitting &lt;tag&gt; no'#194#160'break &amp; jumps in p' +
    'aragraph na'#195#175've justification, Typography page un'#194#173 +
    'be'#194#173'liev'#194#173'able dog. an lines jumps fox '#226#130#172 +
    '5 words brown caf'#195#169' Typography letters a of brown dog. dog' +
    '. lazy letters &lt;tag&gt; document letters lazy of brown lazy and' +
    ' lazy jumps hy'#194#173'phen'#194#173'ation Typography fox a is an' +
    'd to na'#195#175've'#10'p|fontSize=10;leading=12.0;alignment=justi' +
    'fy;spaceBefore=5||paragraph is<a name="here"/>'#226#130#172'5 caf'#195 +
    #169' an '#226#130#172'5 an dog. internationalisation document<unic' +
    'har name="greek small letter alpha"/> <b>reportlab paper hy'#194#173 +
    'phen'#194#173'ation reportlab justification, to &lt;tag&gt;</b> ';
    Sum: '9d50c2bb0d0985be125b3861f662e533'),
    (Name: 'para52'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;allowWidows=0;splitLongWords=0;justifyLastLine=3||table 3.14 ' +
    'page<unichar name="greek small letter alpha"/>to splitting <a href' +
    '="document:here" color="navy"><b>and '#226#130#172'5 and</b> hy'#194 +
    #173'phen'#194#173'ation</a> the words<u color="#336699" width="0.1' +
    '*F" offset="-0.2*f" kind="double" gap="1"><strike>Typography lette' +
    'rs &lt;tag&gt;</strike> lazy</u>jumps words of an internationalisa' +
    'tion 3.14 '#226#130#172'5 it caf'#195#169' <font face="Symbol"><fo' +
    'nt color="green" size="-2">na'#195#175've</font> it</font> reportl' +
    'ab no'#194#160'break table is of no'#194#160'break hy'#194#173'phe' +
    'n'#194#173'ation<unichar name="greek small letter alpha"/> a &lt;t' +
    'ag&gt; Quick<u><strike>is over un'#194#173'be'#194#173'liev'#194#173 +
    'able caf'#195#169' dog.</strike> &lt;tag&gt;</u>&lt;tag&gt; intern' +
    'ationalisation fox it &lt;tag&gt; table 3.14 in<greek>abc</greek>i' +
    'n table is in it Typography justification, caf'#195#169' no'#194#160 +
    'break table 3.14 and na'#195#175've is '#10'p|fontSize=10;leading=' +
    '12.0;alignment=left;rightIndent=15;textColor=navy;linkUnderline=1|' +
    '|3.14 an brown it it '#226#130#172'5 table internationalisation Ty' +
    'pography letters<super>3.14</super> <super>na'#195#175've lazy fox' +
    ' of of an jumps table</super> justification, reportlab fox paper j' +
    'ustification, page brown <link href="#here" underline="1" ucolor="' +
    '#336699">justification, na'#195#175've Typography</link> reportlab' +
    #10'p|fontSize=12;leading=14.399999999999999;leftIndent=10;spaceBef' +
    'ore=5;spaceAfter=6;borderColor=red;borderWidth=1;borderRadius=3;al' +
    'lowWidows=0;justifyBreaks=1||reportlab no'#194#160'break 3.14 word' +
    's table of &amp; 3.14 dog. document dog. to is paragraph fox lazy ' +
    'Typography is justification, '#226#130#172'5 jumps words &amp; jus' +
    'tification, table lazy of an table internationalisation'#10'p|font' +
    'Size=15;leading=18.0;alignment=justify;rightIndent=15;spaceBefore=' +
    '5;autoLeading=off||<a href="pdf:other.pdf" color="blue"><i>a lazy ' +
    'document page letters 3.14</i> paper</a> is brown a table un'#194#173 +
    'be'#194#173'liev'#194#173'able brown <strike>Typography</strike> <' +
    'b>internationalisation letters words of of Quick</b> <b>fox caf'#195 +
    #169'</b> document the letters lazy caf'#195#169' paper words<seq i' +
    'd="x"/>brown lines jumps is words jumps in ';
    Sum: '7123942b8e9939a97e9cc732b430ca81'),
    (Name: 'para53'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=center;firstLineIndent=12;borderColor=blue;borderWidth=1.5;allowW' +
    'idows=0||the page 3.14 to<seq id="x"/> '#10'p|fontSize=10;leading=' +
    '12.0;alignment=justify;spaceAfter=6||of paper the it a to brown an' +
    ' to dog. document of caf'#195#169' &lt;tag&gt; caf'#195#169' no'#194 +
    #160'break fox Typography fox na'#195#175've lines in letters un'#194 +
    #173'be'#194#173'liev'#194#173'able paper Quick and no'#194#160'bre' +
    'ak is paragraph'#10'p|fontSize=12;leading=14.399999999999999;align' +
    'ment=center;fontName=Courier;leftIndent=25;rightIndent=15;spaceAft' +
    'er=6;textColor=green;justifyBreaks=1;bulletIndent=0;bulletAnchor=m' +
    'iddle;leftIndent=20|'#226#128#162'|<b><u>paragraph lazy over</u> l' +
    'ines</b> <a href="document:here" color="green">letters fox dog. in' +
    'ternationalisation is document</a> document page internationalisat' +
    'ion letters caf'#195#169' of <link href="#here" underline="1" ucol' +
    'or="navy">&lt;tag&gt; lazy un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble</link> <b>is an caf'#195#169' &lt;tag&gt; brown</b> <sub rise=' +
    '"3" size="70%">words caf'#195#169' fox</sub> <span backColor="rgb(' +
    '10,200,30)"><span backColor="#336699">&lt;tag&gt; lines lazy jumps' +
    ' na'#195#175've page</span> reportlab</span> '#10'p|fontSize=10;le' +
    'ading=12.0;spaceBefore=12;allowOrphans=1;splitLongWords=0;underlin' +
    'eWidth=0.05*F||<para align="right" fg="blue" size="9" lindent="+5"' +
    '>internationalisation and letters fox words lazy over &amp; fox ta' +
    'ble of it<strong><em>Typography hy'#194#173'phen'#194#173'ation Ty' +
    'pography no'#194#160'break the internationalisation</em></strong> ' +
    'table hy'#194#173'phen'#194#173'ation an hy'#194#173'phen'#194#173 +
    'ation <strike>un'#194#173'be'#194#173'liev'#194#173'able &amp; Qui' +
    'ck</strike> <link href="#here" underline="1" ucolor="#336699"><b>'#226 +
    #130#172'5</b> an</link> na'#195#175've words lazy splitting na'#195 +
    #175've &lt;tag&gt;<a name="here"/> </para>';
    Sum: '32f9c1a8f1ceb38b339c4c1c032ad586'),
    (Name: 'para54'; Spec:
    'doc|220|500|40,40,30,30|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;fontName=Helvetica-Bold;endDots=.||Typograp' +
    'hy WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW it lines document paper justi' +
    'fication, brown in words 3.14 3.14 dog.'#10'p|fontSize=15;leading=' +
    '18.0;alignment=justify;fontName=Courier;textTransform=capitalize||' +
    'is 3.14 3.14 '#10'p|fontSize=8;leading=9.6;spaceBefore=5;borderCol' +
    'or=red;borderWidth=1.5;underlineWidth=2;strikeWidth=1;strikeOffset' +
    '=2;strikeGap=2||letters table to lines it na'#195#175've dog. 3.14' +
    ' caf'#195#169' in is table lazy na'#195#175've &amp; na'#195#175'v' +
    'e of justification, hy'#194#173'phen'#194#173'ation words Quick ju' +
    'stification, over an 3.14 splitting un'#194#173'be'#194#173'liev'#194 +
    #173'able '#226#130#172'5 reportlab caf'#195#169' un'#194#173'be'#194 +
    #173'liev'#194#173'able paragraph caf'#195#169' paragraph Typograph' +
    'y paragraph lazy no'#194#160'break letters an the internationalisa' +
    'tion internationalisation paragraph the paper and brown xxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx it letters inte' +
    'rnationalisation document justification, Typography 3.14 paragraph' +
    ' jumps of splitting words'#10'p|fontSize=8;leading=9.6;alignment=l' +
    'eft;underlineColor=#336699;strikeColor=red||abcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ij lines';
    Sum: '5292ba4b290f7207ba8dc17abcefb0a9'),
    (Name: 'para55'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=right;rightIndent=10;firstLineIndent=12;borderPadding=2 5;spaceSh' +
    'rinkage=0.1||3.14 and in an a paper paper paper '#226#130#172'5 li' +
    'nes no'#194#160'break the hy'#194#173'phen'#194#173'ation caf'#195 +
    #169' reportlab letters na'#195#175've 3.14 '#226#130#172'5 no'#194 +
    #160'break &lt;tag&gt; '#226#130#172'5 no'#194#160'break &lt;tag&gt' +
    '; table to hy'#194#173'phen'#194#173'ation un'#194#173'be'#194#173 +
    'liev'#194#173'able is fox letters and an to hy'#194#173'phen'#194#173 +
    'ation jumps jumps fox a the caf'#195#169' paper lines Quick jumps ' +
    'Quick Typography a no'#194#160'break Quick is caf'#195#169' it of ' +
    'internationalisation of letters letters Typography is'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=left;firstLineIndent=-8;textColor=gre' +
    'en;allowWidows=0;textTransform=none;justifyBreaks=1;underlineOffse' +
    't=-1||a '#226#130#172'5'#10'p|fontSize=10;leading=12.0;alignment=r' +
    'ight;fontName=Courier;rightIndent=15;borderColor=#336699;borderWid' +
    'th=1.5||table fox justification, words &lt;tag&gt; over and justif' +
    'ication, abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghij brown brown internationalisation' +
    ' of a and is the caf'#195#169' paper it &lt;tag&gt; justification,' +
    ' justification, lazy &lt;tag&gt; brown &lt;tag&gt; dog. document p' +
    'age fox page words in and over and table of letters '#226#130#172'5' +
    ' caf'#195#169' page lines words brown table Quick paper paper para' +
    'graph un'#194#173'be'#194#173'liev'#194#173'able reportlab jumps t' +
    'able the reportlab dog. '#226#130#172'5 3.14 lazy'#10'p|fontSize=1' +
    '5;leading=18.0;alignment=justify;borderColor=red;borderWidth=1;bor' +
    'derRadius=3;endDots=.;underlineOffset=-1||<b>paragraph to &amp; an' +
    '</b> ';
    Sum: '5681db22293abff968731bc3275ed00c'),
    (Name: 'para56'; Spec:
    'doc|400|250|72,72,72,72|1'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;spaceBefore=12;justifyLastLine=3||<nobr><u color="#336699" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">3.14</u> over</' +
    'nobr> <i><i>in &amp; &lt;tag&gt; lazy 3.14 in un'#194#173'be'#194#173 +
    'liev'#194#173'able dog.</i> letters</i> <super><strong><em>no'#194 +
    #160'break paragraph an '#226#130#172'5 lazy words</em></strong> pa' +
    'per</super> <span backColor="rgb(10,200,30)">table &amp; it</span>' +
    ' table caf'#195#169' page letters no'#194#160'break splitting just' +
    'ification, a 3.14 reportlab jumps document lazy brown of table pap' +
    'er<seq/> '#10'p|fontSize=10;leading=12.0;alignment=justify;spaceAf' +
    'ter=9;autoLeading=min;justifyLastLine=3;spaceShrinkage=0;underline' +
    'Offset=-1||&amp; internationalisation lines a WWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWW'#10'p|fontSize=8;leading=9.6;alignment=left;textTran' +
    'sform=lowercase;justifyLastLine=3||hy'#194#173'phen'#194#173'ation' +
    ' internationalisation abcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghij is to'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;fontName=Courier;spaceAfter=6;auto' +
    'Leading=off;splitLongWords=0;underlineOffset=-0.3*L||<bullet color' +
    '="red" indent="3">a<b>b</b></bullet><i><i>3.14 caf'#195#169' an ta' +
    'ble an table</i> in</i><u><b>is dog. a brown in</b> lines</u> <a h' +
    'ref="https://example.com/a" color="rgb(10,200,30)">is a hy'#194#173 +
    'phen'#194#173'ation to letters internationalisation</a> dog. 3.14 ' +
    'hy'#194#173'phen'#194#173'ation<greek>abc</greek> <super><super>na' +
    #195#175've</super> na'#195#175've</super>an na'#195#175've <i>repo' +
    'rtlab Typography document 3.14 it and and na'#195#175've</i>lines ' +
    'reportlab reportlab no'#194#160'break &lt;tag&gt; <i>it &amp; the ' +
    'brown &amp; &lt;tag&gt;</i> it paper 3.14 brown Quick to<unichar n' +
    'ame="greek small letter alpha"/><span backColor="red"><u>lazy na'#195 +
    #175've page lines</u> &amp;</span> <font color="blue" size="-2"><s' +
    'trong><em>&lt;tag&gt; caf'#195#169'</em></strong> is</font>interna' +
    'tionalisation Quick Typography table<img src="pygold.png" width="1' +
    '0%" height="50%"/> <nobr><b>dog. page is fox</b> &lt;tag&gt;</nobr' +
    '> ';
    Sum: 'e5f65ff99bca027e6d000c36993d4116'),
    (Name: 'para57'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=center||paper a lazy paragraph internationalisation fox '#226#130 +
    #172'5<img src="pygold.png"/> in<onDraw name="dot" label="ab"/> <st' +
    'rong><em>reportlab dog. dog. un'#194#173'be'#194#173'liev'#194#173 +
    'able justification, and paper splitting</em></strong>'#10'p|fontSi' +
    'ze=15;leading=18.0;alignment=right;leftIndent=10;borderPadding=1 2' +
    ' 3 4;allowWidows=0;underlineWidth=2||na'#195#175've page paper Qui' +
    'ck lazy in '#10'p|fontSize=10;leading=12.0;fontName=Times-Roman;le' +
    'ftIndent=10;firstLineIndent=-8;backColor=rgb(10,200,30);allowWidow' +
    's=0;strikeWidth=1;strikeOffset=2;strikeGap=2;bulletIndent=0;bullet' +
    'Anchor=numeric;leftIndent=20|'#226#128#162'|caf'#195#169' paper na' +
    #195#175'vewords 3.14 3.14 Quick caf'#195#169' 3.14'#10'p|fontSize=' +
    '12;leading=14.399999999999999;alignment=right;leftIndent=10;backCo' +
    'lor=red;splitLongWords=0||of';
    Sum: 'fa78b47b0e41aba280bfc953fb1638c6'),
    (Name: 'para58'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;rightIndent=10;spaceBefore=5;autoLeading=off;allowWidows=' +
    '0;endDots= .||over brown document lazy lines dog. paper 3.14<i>is ' +
    'over it of an jumps</i> '#10'p|fontSize=10;leading=12.0;alignment=' +
    'justify;fontName=Helvetica-Bold;rightIndent=10;firstLineIndent=12;' +
    'backColor=navy;splitLongWords=0||<bullet color="red" indent="3">a<' +
    'b>b</b></bullet>a '#10'p|fontSize=12;leading=14.399999999999999;al' +
    'ignment=left;spaceAfter=9;autoLeading=off;backColor=blue;textTrans' +
    'form=capitalize||Typography xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx'#10'p|fontSize=15;leading=18.0;fontName=Hel' +
    'vetica;leftIndent=25;splitLongWords=0;underlineWidth=2||<font face' +
    '="Helvetica-Bold">to splitting dog. is un'#194#173'be'#194#173'lie' +
    'v'#194#173'able splitting</font><font face="times">the an</font> <' +
    'b><sub rise="3" size="70%">lines &amp; 3.14</sub> justification,</' +
    'b> paragraph page lines justification, justification, hy'#194#173'p' +
    'hen'#194#173'ation no'#194#160'break internationalisation ';
    Sum: '9fba15a6f496af4d0539cc73a69ec0bb'),
    (Name: 'para59'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;leftIndent=10;textTransform=uppercase;strik' +
    'eWidth=1;strikeOffset=2;strikeGap=2||letters'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=justify;firstLineIndent=12;autoLeading=max;tex' +
    'tColor=blue;underlineWidth=2;strikeWidth=1;strikeOffset=2;strikeGa' +
    'p=2;linkUnderline=1||un'#194#173'be'#194#173'liev'#194#173'able in' +
    'ternationalisation to <super>&amp; paragraph internationalisation ' +
    'no'#194#160'break caf'#195#169' paper</super> <i>words '#226#130#172 +
    '5 &amp; table Typography reportlab of</i>splitting jumps<img src="' +
    'pygold.png" width="10%" height="50%"/> <b><strong><em>justificatio' +
    'n, &amp; 3.14 justification, and &lt;tag&gt;</em></strong> hy'#194 +
    #173'phen'#194#173'ation</b> and and and over jumps and caf'#195#169 +
    ' internationalisation'#10'p|fontSize=15;leading=18.0;alignment=jus' +
    'tify;fontName=Helvetica-Bold;bulletIndent=0;bulletAnchor=middle;le' +
    'ftIndent=20|'#226#128#162'|na'#195#175've lines '#226#130#172'5 ab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghij lines'#10'p|fontSize=12;leading=14.39999999' +
    '9999999;alignment=justify;firstLineIndent=-8;spaceAfter=9;textColo' +
    'r=green;strikeWidth=1;strikeOffset=2;strikeGap=2||jumps of a words' +
    ' Quick is paper no'#194#160'break is no'#194#160'break paper justi' +
    'fication, in paragraph hy'#194#173'phen'#194#173'ation paper WWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWW letters page document hy'#194#173'phe' +
    'n'#194#173'ation paper paper a Quick to justification, splitting d' +
    'ocument 3.14 of';
    Sum: 'ccf9c0f5b7a9ce16e5670d31eeea5978'),
    (Name: 'story0'; Spec:
    'doc|300|300|20,30,10,25|0'#10'kif|100|0|shrink'#10'p|fontSize=8;le' +
    'ading=9.6;fontName=Helvetica;rightIndent=10;spaceBefore=12;spaceAf' +
    'ter=6;underlineWidth=0.05*F||<i>over to 3.14</i> '#10'}'#10'p|font' +
    'Size=10;leading=12.0;alignment=justify;fontName=Times-Roman;rightI' +
    'ndent=15||<sub rise="3" size="70%">paper an caf'#195#169' lines</s' +
    'ub> '#10'p|fontSize=10;leading=12.0;alignment=center;firstLineInde' +
    'nt=-8;autoLeading=max;justifyLastLine=3;underlineOffset=-0.3*L||<l' +
    'ink href="#here" underline="1" ucolor="red">jumps</link> table un'#194 +
    #173'be'#194#173'liev'#194#173'able a '#10'img|30|20|direct|LEFT'#10 +
    'p|fontSize=10;leading=12.0;alignment=right;rightIndent=10;backColo' +
    'r=navy;underlineWidth=2||<sub rise="3" size="70%">an splitting '#226 +
    #130#172'5 to &amp; brown page Quick</sub>in words 3.14 document ta' +
    'ble &amp; caf'#195#169' it<img src="pygold.png" width="10%" height' +
    '="50%"/>document a reportlab of Typography<img src="pygold.png" wi' +
    'dth="20" height="15" valign="3"/> words in is the '#226#130#172'5 ' +
    'no'#194#160'break justification,fox brown letters in jumps an<img ' +
    'src="pygold.png"/> ';
    Sum: '6d39c22f4a50655294b92f75985def7d'),
    (Name: 'story1'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'kif|150|120|error'#10 +
    'p|fontSize=10;leading=12.0;fontName=Times-Roman;endDots= .;underli' +
    'neWidth=0.05*F||in paragraph caf'#195#169' it Typography page the ' +
    'it of over the no'#194#160'break a table over brown the splitting ' +
    'and reportlab Quick paragraph na'#195#175've is to paper na'#195#175 +
    've a hy'#194#173'phen'#194#173'ation and jumps over caf'#195#169' ' +
    'document jumps is it caf'#195#169' hy'#194#173'phen'#194#173'ation' +
    ' hy'#194#173'phen'#194#173'ation jumps and a it an is hy'#194#173'p' +
    'hen'#194#173'ation an a the it and words and 3.14 no'#194#160'brea' +
    'k abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghij hy'#194#173'phen'#194#173'ation splitti' +
    'ng fox jumps'#10'rule|50|2.5|navy|LEFT'#10'}'#10'indent|15|10'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=justify;leftInde' +
    'nt=25;spaceBefore=12;justifyBreaks=1||internationalisation caf'#195 +
    #169' brown page page an lines caf'#195#169' jumps table in of'#10'i' +
    'ndent|-15|-10'#10'p|fontSize=10;leading=12.0;alignment=right;fontN' +
    'ame=Helvetica;textTransform=lowercase;keepWithNext=1||lines na'#195 +
    #175've table fox &amp;'#10'p|fontSize=10;leading=12.0;leftIndent=1' +
    '0;spaceBefore=12;linkUnderline=1||<strike>jumps it caf'#195#169' d' +
    'ocument</strike> '#10'indent|15|10'#10'p|fontSize=10;leading=12.0;' +
    'alignment=left;spaceAfter=9||caf'#195#169' &lt;tag&gt; no'#194#160 +
    'break reportlab internationalisation Typography&alpha;&nbsp;&#65;&' +
    '#x42;&nosuch;<super>Quick splitting in paragraph in</super> table ' +
    'fox it no'#194#160'break<greek>abc</greek> '#10'indent|-15|-10'#10 +
    'kt'#10'p|fontSize=10;leading=12.0;leftIndent=25;firstLineIndent=12' +
    ';bulletIndent=4;bulletAnchor=numeric;leftIndent=20|12.5|<u color="' +
    'green" width="0.1*F" offset="-0.2*f" kind="double" gap="1">na'#195 +
    #175've 3.14 lines Quick dog. reportlab in paragraph</u> <u color="' +
    'red" width="0.1*F" offset="-0.2*f" kind="double" gap="1">Typograph' +
    'y reportlab brown paragraph a in</u>'#10'p|fontSize=10;leading=12.' +
    '0;alignment=right;firstLineIndent=12;spaceAfter=6;autoLeading=min;' +
    'backColor=red;justifyBreaks=1;underlineWidth=2;underlineColor=blue' +
    ';strikeColor=red||<i><strong><em>words &lt;tag&gt; fox and fox fox' +
    ' lines</em></strong> paper</i> '#10'p|fontSize=12;leading=14.39999' +
    '9999999999;alignment=justify;fontName=Helvetica-Bold;leftIndent=25' +
    ';textColor=rgb(10,200,30);underlineWidth=2||<i><b>3.14</b> '#226#130 +
    #172'5</i>'#10'}'#10'npt|one,*,two';
    Sum: 'error: LayoutError'),
    (Name: 'story2'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'pb|two'#10'p|fontS' +
    'ize=12;leading=14.399999999999999;alignment=right;keepWithNext=1||' +
    #226#130#172'5 Typography &amp; table words'#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;alignment=justify;spaceBefore=5||<strong><em' +
    '>'#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173'able letter' +
    's no'#194#160'break</em></strong> fox is justification, words brow' +
    'n words internationalisation hy'#194#173'phen'#194#173'ation Quick' +
    ' ininternationalisation jumps justification, in no'#194#160'break ' +
    '3.14 an reportlab words paragraph paper fox iscaf'#195#169' no'#194 +
    #160'break no'#194#160'break hy'#194#173'phen'#194#173'ation fox a ' +
    'an '#10'img|||direct|RIGHT';
    Sum: 'a98f409abb1b0000ea10197c447ff8e0'),
    (Name: 'story3'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'p|fontSize=12;l' +
    'eading=14.399999999999999;alignment=center;textColor=navy;allowOrp' +
    'hans=1||to '#226#130#172'5 justification, hy'#194#173'phen'#194#173 +
    'ation hy'#194#173'phen'#194#173'ation no'#194#160'break table<a na' +
    'me="here"/><font color="green" size="7"><u>&amp; document hy'#194#173 +
    'phen'#194#173'ation splitting of</u> caf'#195#169'</font><link hre' +
    'f="#here" underline="1" ucolor="green">&amp; is a splitting page</' +
    'link> fox caf'#195#169' lazy reportlab caf'#195#169' Typography ta' +
    'ble &lt;tag&gt; &amp; lazy an reportlab jumps<unichar name="greek ' +
    'small letter alpha"/> '#10'kif|150|0|shrink'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=justify;fontName=Helvetica;leftIndent=10;autoLe' +
    'ading=min;allowWidows=0;underlineOffset=-0.3*L;linkUnderline=1||<f' +
    'ont face="times"><u color="rgb(10,200,30)" width="0.1*F" offset="-' +
    '0.2*f" kind="double" gap="1">'#226#130#172'5 un'#194#173'be'#194#173 +
    'liev'#194#173'able of it to</u> &amp;</font>'#10'p|fontSize=15;lea' +
    'ding=18.0;fontName=Courier||page'#10'}'#10'p|fontSize=8;leading=9.' +
    '6;alignment=right;fontName=Times-Roman;leftIndent=10;spaceAfter=9;' +
    'allowWidows=0;allowOrphans=1;justifyBreaks=1;linkUnderline=1||to j' +
    'umps no'#194#160'break fox in &lt;tag&gt; words jumps '#10'p|fontS' +
    'ize=15;leading=18.0;fontName=Helvetica;spaceBefore=5;borderPadding' +
    '=1 2 3 4;allowOrphans=1||splitting lazy splitting document of thej' +
    'umps justification, no'#194#160'break to is words lines isan fox a' +
    'nd Typography justification, paragraph internationalisation fox '#226 +
    #130#172'5 document caf'#195#169' <font face="Courier"><sub rise="3' +
    '" size="70%">a Typography Quick</sub> to</font> un'#194#173'be'#194 +
    #173'liev'#194#173'able dog. Typography 3.14 ';
    Sum: 'cc6be860bba2bdaf79256b9bd0df4686'),
    (Name: 'story4'; Spec:
    'doc|220|500|72,72,72,72|0'#10'list|bulletType=i;leftIndent=18;bull' +
    'etColor=#336699;start=3;bulletFormat=%s)'#10'p|fontSize=8;leading=' +
    '9.6||table fox letters over it brown <b>of over the words</b>hy'#194 +
    #173'phen'#194#173'ation lazy words na'#195#175've of and jumps 3.1' +
    '4 '#10'}'#10'rule|50|1|green|LEFT'#10'p|fontSize=15;leading=18.0||' +
    '<link href="#here" underline="1" ucolor="#336699"><strike>splittin' +
    'g lazy no'#194#160'break na'#195#175've Quick</strike> it</link> <' +
    'strike>lines jumps paper na'#195#175've and dog.</strike> dog. the' +
    ' &lt;tag&gt;<img src="pygold.png" width="10%" height="50%"/><u col' +
    'or="green" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><i>' +
    'it words words Typography in paragraph</i> no'#194#160'break</u> <' +
    'i>an Typography dog. internationalisation</i> <nobr>the and '#226#130 +
    #172'5 to na'#195#175've</nobr><super>paragraph un'#194#173'be'#194 +
    #173'liev'#194#173'able over the no'#194#160'break paragraph caf'#195 +
    #169' reportlab</super> internationalisation lines page lazy in is ' +
    'reportlab jumps&alpha;&nbsp;&#65;&#x42;&nosuch; <i><a href="mailto' +
    ':a@example.com" color="rgb(10,200,30)">fox '#226#130#172'5 un'#194 +
    #173'be'#194#173'liev'#194#173'able</a> un'#194#173'be'#194#173'lie' +
    'v'#194#173'able</i> brown &lt;tag&gt; a 3.14 lines<strong><em>to n' +
    'a'#195#175've &amp; paper over a lines lazy</em></strong> '#10'p|f' +
    'ontSize=8;leading=9.6;alignment=right;leftIndent=25;rightIndent=10' +
    '||words page Quick is ';
    Sum: '1b483da506377d485f862a01353dd70f'),
    (Name: 'story5'; Spec:
    'doc|400|250|20,30,10,25|0'#10'indent|15|10'#10'p|fontSize=8;leadin' +
    'g=9.6;alignment=justify;leftIndent=25;firstLineIndent=-8;spaceBefo' +
    're=12;spaceAfter=6;borderColor=rgb(10,200,30);borderWidth=1.5;endD' +
    'ots=.;underlineColor=#336699;strikeColor=red||table it Typography ' +
    'to dog. table justification, the in an lazy reportlab justificatio' +
    'n, un'#194#173'be'#194#173'liev'#194#173'able in un'#194#173'be'#194 +
    #173'liev'#194#173'able is paragraph WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWW fox to is paper brown to table '#226#130#172'5 brown document ' +
    'and paper brown hy'#194#173'phen'#194#173'ation of Typography brow' +
    'n Typography caf'#195#169' table of in 3.14 caf'#195#169' page hy'#194 +
    #173'phen'#194#173'ation Typography caf'#195#169' over over table s' +
    'plitting splitting dog. lines dog. the '#226#130#172'5 internation' +
    'alisation over document in'#10'indent|-15|-10'#10'anchor|spot'#10'p' +
    '|fontSize=10;leading=12.0;spaceAfter=9;backColor=rgb(10,200,30);al' +
    'lowWidows=0;textTransform=lowercase;justifyBreaks=1;underlineColor' +
    '=green;strikeColor=red;strikeWidth=1;strikeOffset=2;strikeGap=2||j' +
    'ustification, dog. '#226#130#172'5<a name="here"/> ';
    Sum: 'a6f2674eca1c7d77e07d52375712689e'),
    (Name: 'story6'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'rule|80%|1|navy|CENT' +
    'ER'#10'fb|'#10'anchor|spot';
    Sum: 'feea18bb6a40bbcb99334b98ae4eac99'),
    (Name: 'story7'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'img|300|200|per' +
    'centage|RIGHT'#10'rule|100%|1|blue|LEFT'#10'pbne|one'#10'p|fontSiz' +
    'e=10;leading=12.0;spaceAfter=9;underlineWidth=0.05*F||it '#226#130 +
    #172'5 letters &amp; it Quick splitting hy'#194#173'phen'#194#173'a' +
    'tion it reportlab document &lt;tag&gt; '#226#130#172'5 over 3.14 i' +
    't splitting hy'#194#173'phen'#194#173'ation is reportlab &lt;tag&g' +
    't; words a letters dog. in in lines internationalisation words spl' +
    'itting is page it to '#226#130#172'5 '#226#130#172'5 &amp; words '#226 +
    #130#172'5 letters reportlab caf'#195#169' reportlab '#226#130#172'5' +
    ' dog. abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghij of Quick brown internationalisation' +
    ' &lt;tag&gt; jumps paper no'#194#160'break jumps lazy paragraph ov' +
    'er and it'#10'kif|150|120|shrink'#10'p|fontSize=15;leading=18.0;al' +
    'ignment=center;allowWidows=0;underlineWidth=2||page jumps splittin' +
    'g in<a href="#here" color="navy"><font color="red" size="+3">un'#194 +
    #173'be'#194#173'liev'#194#173'able no'#194#160'break jumps</font> ' +
    'splitting</a> na'#195#175've table caf'#195#169' is<br/> lazy un'#194 +
    #173'be'#194#173'liev'#194#173'able to over of and justification, j' +
    'umps the fox hy'#194#173'phen'#194#173'ation it paper in dog. and ' +
    '&amp; na'#195#175've<a name="here"/> <a href="mailto:a@example.com' +
    '" color="red">of words hy'#194#173'phen'#194#173'ation</a> <font f' +
    'ace="Symbol">justification, reportlab lines Quick table 3.14 &lt;t' +
    'ag&gt;</font> internationalisation paper '#226#130#172'5 splitting' +
    ' letters letters document Quick na'#195#175've caf'#195#169' hy'#194 +
    #173'phen'#194#173'ation over &amp; is dog. &lt;tag&gt;<img src="py' +
    'gold.png" width="10%" height="50%"/> <a href="https://example.com/' +
    'a" color="navy">internationalisation</a> <sub rise="3" size="70%">' +
    'justification, '#226#130#172'5 lazy it un'#194#173'be'#194#173'lie' +
    'v'#194#173'able no'#194#160'break splitting '#226#130#172'5</sub>'#10 +
    '}'#10'img|||direct|RIGHT'#10'pre|fontSize=10;leading=12.0;spaceAft' +
    'er=9|line 0~  line 1~    line 2~      line 3~        line 4~      ' +
    '    line 5'#10'p|fontSize=8;leading=9.6;alignment=justify;leftInde' +
    'nt=25;borderPadding=3;justifyBreaks=1;bulletIndent=0;bulletAnchor=' +
    'start;leftIndent=20|-|letters words &amp; &lt;tag&gt; ';
    Sum: '52668e25af80c703e9434f0b9463593a'),
    (Name: 'story8'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=left;fontName=Helvetica;leftIndent=25;spaceAfte' +
    'r=9;justifyLastLine=3;underlineColor=rgb(10,200,30);strikeColor=re' +
    'd||<para align="right" fg="blue" size="9" lindent="+5"><u color="#' +
    '336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><font ' +
    'face="Helvetica-Bold">it jumps jumps brown words na'#195#175've &a' +
    'mp; lines</font> internationalisation</u> <a href="https://example' +
    '.com/a" color="rgb(10,200,30)">lines splitting brown paper brown b' +
    'rown reportlab</a><strike>a</strike> <a href="mailto:a@example.com' +
    '" color="#336699"><u color="rgb(10,200,30)" width="0.1*F" offset="' +
    '-0.2*f" kind="double" gap="1">lazy reportlab it</u> words</a>docum' +
    'ent it over reportlab letters Quick Typography table document in i' +
    's<i>paper 3.14</i> letters &amp; &lt;tag&gt; Quick is to page Quic' +
    'k it fox words<super>and over of is</super> dog. to of '#226#130#172 +
    '5 Quick &amp; jumps lines <link href="#here" underline="1" ucolor=' +
    '"blue">reportlab</link> '#226#130#172'5 &amp; reportlab of paragra' +
    'ph splitting splitting and table&alpha;&nbsp;&#65;&#x42;&nosuch; <' +
    '/para>'#10'p|fontSize=15;leading=18.0;alignment=center;fontName=Co' +
    'urier;spaceBefore=5;textColor=red;backColor=navy||over splitting w' +
    'ords lazy an to dog. a over jumps it reportlab over na'#195#175've' +
    ' '#10'kif|150|60|truncate'#10'p|fontSize=10;leading=12.0;leftInden' +
    't=25;rightIndent=10;justifyLastLine=3;underlineWidth=0.05*F;strike' +
    'Width=1;strikeOffset=2;strikeGap=2||is'#10'}'#10'list|bulletType=a' +
    ';leftIndent=25;start=2;bulletAlign=right'#10'list|bulletType=A;lef' +
    'tIndent=25;bulletColor=navy;start=10'#10'p|fontSize=10;leading=12.' +
    '0;leftIndent=25||<i>an of splitting</i> reportlabsplitting <a href' +
    '="mailto:a@example.com" color="#336699">no'#194#160'break it na'#195 +
    #175've na'#195#175've lazy</a> <super>dog. lazy</super> internatio' +
    'nalisation jumps it lazy Quick jumps fox page<unichar code="0x20ac' +
    '"/> '#10'list|bulletType=A;leftIndent=25;bulletFormat=%s);bulletDe' +
    'dent=auto'#10'p|fontSize=10;leading=12.0||WWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWW fox to justification, lazy un'#194#173'be'#194#173'liev'#194 +
    #173'able justification, paragraph in table un'#194#173'be'#194#173 +
    'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173'able un'#194 +
    #173'be'#194#173'liev'#194#173'able paper paper to'#10'p|fontSize=1' +
    '5;leading=18.0||<strike>&amp; caf'#195#169' a</strike> table Typog' +
    'raphy <u><nobr>in page letters brown &amp; in Typography</nobr> wo' +
    'rds</u> justification, a brown internationalisation&alpha;&nbsp;&#' +
    '65;&#x42;&nosuch;'#10'p|fontSize=12;leading=14.399999999999999;lef' +
    'tIndent=25||<span backColor="red">no'#194#160'break na'#195#175've' +
    ' no'#194#160'break paragraph</span> '#10'item|7|bulletType=A;leftI' +
    'ndent=30'#10'p|fontSize=15;leading=18.0;alignment=center||Typograp' +
    'hy splitting na'#195#175've of internationalisation Typography the' +
    ' hy'#194#173'phen'#194#173'ation jumps<seq/> '#10'}'#10'p|fontSize' +
    '=8;leading=9.6;spaceAfter=6;bulletIndent=0;bulletAnchor=middle;lef' +
    'tIndent=20|-|internationalisation a WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWW &amp; of table table lazy dog. a &amp; an splitting splitting ' +
    '&amp; caf'#195#169#10'}'#10'}'#10'list|bulletType=I;leftIndent=25;' +
    'start=5'#10'list|bulletType=a;leftIndent=18;spaceBefore=6;spaceAft' +
    'er=8'#10'item||bulletType=a;leftIndent=30'#10'p|fontSize=10;leadin' +
    'g=12.0;leftIndent=10;underlineOffset=-0.3*L||hy'#194#173'phen'#194 +
    #173'ation justification, letters an document lines lazy '#10'p|fon' +
    'tSize=10;leading=12.0;spaceAfter=9||splitting paper of paper '#226 +
    #130#172'5 &lt;tag&gt;'#10'p|fontSize=10;leading=12.0||table jumps ' +
    'splitting reportlab &lt;tag&gt; un'#194#173'be'#194#173'liev'#194#173 +
    'able'#10'}'#10'p|fontSize=8;leading=9.6||<u color="rgb(10,200,30)"' +
    ' width="0.1*F" offset="-0.2*f" kind="double" gap="1">and justifica' +
    'tion, is dog. lazy letters table to</u> '#10'item||bulletType=a;le' +
    'ftIndent=30'#10'p|fontSize=8;leading=9.6||no'#194#160'break paragr' +
    'aph Typography xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxx brown '#226#130#172'5 fox'#10'}'#10'item||'#10'p|fontSiz' +
    'e=10;leading=12.0||dog. na'#195#175've it caf'#195#169' 3.14 paper' +
    ' WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=10;leading=12.0;' +
    'underlineWidth=0.05*F;underlineOffset=-1||over table brown paragra' +
    'ph WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW paragraph &amp;'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;spaceBefore=5||<font color="red" s' +
    'ize="-2">Typography letters jumps internationalisation</font>brown' +
    ' un'#194#173'be'#194#173'liev'#194#173'able reportlab &lt;tag&gt; ' +
    'justification, and jumps'#10'}'#10'}'#10'item||'#10'p|fontSize=10;' +
    'leading=12.0;bulletIndent=4;bulletAnchor=start;leftIndent=20|'#226 +
    #128#162'|reportlab table fox un'#194#173'be'#194#173'liev'#194#173 +
    'able table '#226#130#172'5'#10'}'#10'}'#10'}'#10'p|fontSize=15;lea' +
    'ding=18.0;alignment=left;fontName=Times-Roman;rightIndent=15;keepW' +
    'ithNext=1;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128 +
    #162'|<font face="Courier">'#226#130#172'5 '#226#130#172'5 &lt;tag&' +
    'gt; reportlab paper</font> '#10'p|fontSize=10;leading=12.0;alignme' +
    'nt=justify;leftIndent=10;spaceAfter=9||table WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW'#10'p|fontSize=8;leading=9.6;spaceBefore=12;frameBrea' +
    'kBefore=1||<bullet color="red" indent="3">a<b>b</b></bullet>paragr' +
    'aph brown paper abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghij document un'#194#173'be'#194 +
    #173'liev'#194#173'able'#10'p|fontSize=8;leading=9.6;firstLineInden' +
    't=-8;autoLeading=max;borderColor=red;borderWidth=1;borderRadius=3|' +
    '|<u color="blue" width="0.1*F" offset="-0.2*f" kind="double" gap="' +
    '1">a brown dog. brown paragraph lazy dog.</u> to &amp; Quick &lt;t' +
    'ag&gt; letters <sub rise="3" size="70%">and is brown '#226#130#172 +
    '5 Typography Quick letters fox</sub> of dog. and document 3.14<fon' +
    't color="navy" size="7">is no'#194#160'break and letters</font><sp' +
    'an backColor="blue"><sub rise="3" size="70%">and to na'#195#175've' +
    ' and</sub> '#226#130#172'5</span> '#10'p|fontSize=10;leading=12.0;' +
    'alignment=right;leftIndent=25;rightIndent=10;firstLineIndent=-8;au' +
    'toLeading=max;textColor=navy;backColor=green;allowOrphans=1;textTr' +
    'ansform=none||<strike>and '#226#130#172'5 Typography document fox<' +
    '/strike>'#10'p|fontSize=8;leading=9.6;alignment=left;spaceBefore=5' +
    ';borderColor=red;borderWidth=1;borderRadius=3||dog.lines over para' +
    'graph Typography na'#195#175've <font face="times"><strike>over br' +
    'own Quick reportlab &amp; Quick Typography</strike> document</font' +
    '> lazy reportlab fox dog. '#226#130#172'5 document hy'#194#173'phe' +
    'n'#194#173'ation 3.14 a an lines fox hy'#194#173'phen'#194#173'ati' +
    'on caf'#195#169' <i>fox letters and no'#194#160'break to</i>';
    Sum: 'b8012c940df7a0a9e73b5a779a17fc23'),
    (Name: 'story9'; Spec:
    'doc|300|300|72,72,72,72|1'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'list|bulletType=I;' +
    'leftIndent=18;start=7;bulletAlign=right;bulletDir=rtl;rightIndent=' +
    '20;spaceBefore=6;spaceAfter=8'#10'p|fontSize=10;leading=12.0||pape' +
    'r Quick internationalisation fox dog. jumps '#226#130#172'5 Typogr' +
    'aphy '#226#130#172'5 '#226#130#172'5 document an &amp; abcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghij lazy fox'#10'p|fontSize=12;leading=14.39999999999999' +
    '9||to jumps<seq id="x"/><link href="#here" underline="1" ucolor="r' +
    'gb(10,200,30)">a justification, internationalisation dog. 3.14 jus' +
    'tification, caf'#195#169'</link><font face="times">an '#226#130#172 +
    '5 brown &amp; of no'#194#160'break</font> '#10'item||bulletType=I;' +
    'leftIndent=30'#10'p|fontSize=12;leading=14.399999999999999;underli' +
    'neColor=rgb(10,200,30);strikeColor=red||of dog. words justificatio' +
    'n, letters of'#10'}'#10'item||'#10'p|fontSize=12;leading=14.399999' +
    '999999999;alignment=right;fontName=Times-Roman;bulletIndent=4;bull' +
    'etAnchor=start;leftIndent=20|'#226#128#162'|a paper the and dog. x' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx &amp;'#10 +
    'p|fontSize=10;leading=12.0;alignment=right;allowOrphans=1||brown a' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghij internationalisation Typography dog. in no' +
    #194#160'break'#10'}'#10'p|fontSize=10;leading=12.0;leftIndent=10||' +
    #226#130#172'5 paragraph and the lazy '#10'}'#10'kif|150|60|shrink'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=10;spaceBefore=12;textColor' +
    '=blue;allowOrphans=1||<bullet color="red" indent="3">a<b>b</b></bu' +
    'llet><b><span backColor="rgb(10,200,30)">it caf'#195#169' splittin' +
    'g and fox it 3.14 it</span> fox</b>'#10'rule|80%|2.5|rgb(10,200,30' +
    ')|CENTER'#10'}'#10'kt'#10'p|fontSize=10;leading=12.0;alignment=jus' +
    'tify;spaceAfter=6;textColor=rgb(10,200,30)||<font color="#336699" ' +
    'size="14">no'#194#160'break un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble it to lazy document</font> '#10'anchor|spot'#10'}'#10'img|||di' +
    'rect|LEFT'#10'list|bulletType=A;leftIndent=18;bulletColor=blue;sta' +
    'rt=6;bulletDir=rtl;rightIndent=20;bulletDedent=12;bulletFontSize=8' +
    ';bulletOffsetY=-2'#10'p|fontSize=10;leading=12.0;textColor=red||ov' +
    'er un'#194#173'be'#194#173'liev'#194#173'able is caf'#195#169' fox' +
    '<br/> the letters paragraph words table paragraph words lines brow' +
    'n<u color="green" width="0.1*F" offset="-0.2*f" kind="double" gap=' +
    '"1">of a no'#194#160'break jumps page 3.14 the</u> '#10'list|bulle' +
    'tType=i;leftIndent=18;bulletColor=navy;start=6;spaceBefore=6;space' +
    'After=8'#10'list|bulletType=i;leftIndent=18;bulletAlign=center'#10 +
    'item|7|'#10'p|fontSize=8;leading=9.6;firstLineIndent=12;borderColo' +
    'r=green;borderWidth=1.5;borderColor=red;borderWidth=1;borderRadius' +
    '=3;endDots=.||<b>and to is an Typography</b> &lt;tag&gt; a documen' +
    't internationalisation dog. a words of'#10'p|fontSize=12;leading=1' +
    '4.399999999999999;textColor=blue;borderPadding=1 2 3 4;spaceShrink' +
    'age=0||over to no'#194#160'break it no'#194#160'break justificatio' +
    'n,'#10'}'#10'p|fontSize=10;leading=12.0;spaceBefore=12;spaceShrink' +
    'age=0||Typography WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW no'#194#160'br' +
    'eak 3.14'#10'item||'#10'p|fontSize=10;leading=12.0;spaceAfter=9;en' +
    'dDots= .||<font face="times">na'#195#175've splitting</font> paper' +
    ' &lt;tag&gt; document '#226#130#172'5 '#10'p|fontSize=10;leading=1' +
    '2.0;leftIndent=10;spaceAfter=6||na'#195#175've Typography '#226#130 +
    #172'5 '#226#130#172'5 brown is'#10'}'#10'p|fontSize=10;leading=12.' +
    '0;backColor=rgb(10,200,30)||<b>'#226#130#172'5 &amp; Quick and un'#194 +
    #173'be'#194#173'liev'#194#173'able &amp;</b>table hy'#194#173'phen' +
    #194#173'ation table and paragraph an the to caf'#195#169' of the<i' +
    'mg src="pygold.png" width="20" height="15" valign="baseline"/> '#10 +
    'p|fontSize=10;leading=12.0||<b><sub rise="3" size="70%">un'#194#173 +
    'be'#194#173'liev'#194#173'able letters an</sub> and</b>'#10'}'#10'}' +
    #10'p|fontSize=15;leading=18.0||document justification, to hy'#194#173 +
    'phen'#194#173'ation dog. splitting over na'#195#175've brown to ov' +
    'er table to brown justification,'#10'item||'#10'p|fontSize=10;lead' +
    'ing=12.0;justifyBreaks=1;bulletIndent=0;bulletAnchor=end;leftInden' +
    't=20|'#226#128#162'|&amp; lines document a paragraph <u color="nav' +
    'y" width="0.1*F" offset="-0.2*f" kind="double" gap="1">it caf'#195 +
    #169' the dog. hy'#194#173'phen'#194#173'ation words and</u>'#10'p|' +
    'fontSize=8;leading=9.6||&amp; an 3.14<img src="pygold.png"/><link ' +
    'href="#here" underline="1" ucolor="rgb(10,200,30)">document table ' +
    'over hy'#194#173'phen'#194#173'ation</link>'#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;alignment=right;fontName=Helvetica;rightInd' +
    'ent=10;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162 +
    '|<font face="times"><super>&lt;tag&gt; over the document &lt;tag&g' +
    't; a in na'#195#175've</super> letters</font>'#10'}'#10'}'#10'p|fo' +
    'ntSize=8;leading=9.6;fontName=Courier;spaceBefore=5||<u>it lines</' +
    'u><strike><b>document '#226#130#172'5 lazy Quick internationalisat' +
    'ion</b> Typography</strike>and lines lines<font color="#336699" si' +
    'ze="0.2in">page</font> <strong><em>reportlab the un'#194#173'be'#194 +
    #173'liev'#194#173'able lazy page Typography no'#194#160'break</em>' +
    '</strong> ';
    Sum: 'f5c0b3e1b072519139ca461e2a4a1cc9'),
    (Name: 'story10'; Spec:
    'doc|400|250|40,40,30,30|1'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'sp|0|40'#10'rul' +
    'e|50|1|#336699|RIGHT'#10'anchor|spot'#10'sp|0|5'#10'list|bulletTyp' +
    'e=bullet;leftIndent=18;bulletColor=rgb(10,200,30);bulletAlign=cent' +
    'er'#10'list|bulletType=a;leftIndent=25;start=5;bulletFormat=%s);bu' +
    'lletAlign=center;bulletDir=rtl;rightIndent=20'#10'p|fontSize=8;lea' +
    'ding=9.6;spaceBefore=5;allowOrphans=1||<strong><em>and lines</em><' +
    '/strong> <i>3.14</i> <link href="#here" underline="1" ucolor="red"' +
    '><font color="blue" size="0.2in">reportlab dog. an internationalis' +
    'ation</font> paragraph</link> in 3.14 document&alpha;&nbsp;&#65;&#' +
    'x42;&nosuch;<font face="times">&amp; document document</font> hy'#194 +
    #173'phen'#194#173'ation dog. Typography in Quick table<img src="py' +
    'gold.png"/> '#10'p|fontSize=8;leading=9.6;borderColor=red;borderWi' +
    'dth=1;borderRadius=3||reportlab splitting reportlab an &lt;tag&gt;' +
    ' and an na'#195#175've <u color="green" width="0.1*F" offset="-0.2' +
    '*f" kind="double" gap="1"><u>of brown</u> is</u> <span backColor="' +
    'blue">jumps lazy page &lt;tag&gt;</span> splitting paragraph Typog' +
    'raphy<a name="here"/> '#10'list|bulletType=i;leftIndent=25;bulletF' +
    'ormat=%s.'#10'p|fontSize=8;leading=9.6;spaceAfter=9;bulletIndent=0' +
    ';bulletAnchor=end;leftIndent=20|'#226#128#162'|Typography Quick ov' +
    'er'#10'item|7|'#10'p|fontSize=8;leading=9.6;alignment=justify;spli' +
    'tLongWords=0||<para align="right" fg="blue" size="9" lindent="+5">' +
    'words paragraph internationalisation and page<seq id="x"/><u><i>it' +
    ' a fox</i> to</u> </para>'#10'}'#10'item|7|bulletType=i;leftIndent' +
    '=30'#10'p|fontSize=8;leading=9.6;alignment=right;leftIndent=10||<b' +
    'ullet color="red" indent="3">a<b>b</b></bullet>brown the 3.14 hy'#194 +
    #173'phen'#194#173'ation table caf'#195#169#10'p|fontSize=10;leadin' +
    'g=12.0||paper an a is over lazy'#10'}'#10'item||'#10'p|fontSize=8;' +
    'leading=9.6||<bullet color="red" indent="3">a<b>b</b></bullet>repo' +
    'rtlab <super>it &lt;tag&gt; reportlab no'#194#160'break caf'#195#169 +
    ' an jumps</super> '#10'}'#10'}'#10'item|7|'#10'p|fontSize=10;leadi' +
    'ng=12.0;backColor=#336699;borderColor=green;borderWidth=1.5;border' +
    'Color=red;borderWidth=1;borderRadius=3;spaceShrinkage=0||<font col' +
    'or="blue" size="0.2in">reportlab reportlab caf'#195#169' the 3.14<' +
    '/font> document '#10'p|fontSize=15;leading=18.0||hy'#194#173'phen'#194 +
    #173'ation '#226#130#172'5 lines paper un'#194#173'be'#194#173'liev' +
    #194#173'able un'#194#173'be'#194#173'liev'#194#173'able abcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghij'#10'p|fontSize=10;leading=12.0;leftIndent=10;rightI' +
    'ndent=15;autoLeading=min||&lt;tag&gt; jumps lazy<onDraw name="dot"' +
    ' label="ab"/> <super><font face="Symbol">table reportlab paragraph' +
    ' '#226#130#172'5 it</font> reportlab</super> '#10'}'#10'}'#10'item' +
    '|square|bulletType=bullet;leftIndent=30'#10'p|fontSize=10;leading=' +
    '12.0;alignment=left||caf'#195#169' 3.14 paragraph caf'#195#169' is' +
    ' reportlab lines caf'#195#169' '#10'}'#10'p|fontSize=10;leading=12' +
    '.0;alignment=justify;leftIndent=10||<font color="green" size="0.2i' +
    'n">a in</font> <sub rise="3" size="70%"><sub rise="3" size="70%">i' +
    'nternationalisation words the splitting</sub> jumps</sub> <super><' +
    'super>'#226#130#172'5 and &lt;tag&gt; lazy to</super> caf'#195#169 +
    '</super>hy'#194#173'phen'#194#173'ation lines Typography <font col' +
    'or="#336699" size="14">Typography</font> '#10'}'#10'pre|fontSize=1' +
    '0;leading=12.0|line 0~  line 1';
    Sum: '7b57d42fcd511b415aeb74f0d2af36df'),
    (Name: 'story11'; Spec:
    'doc|300|300|40,40,30,30|0'#10'kif|100|120|shrink'#10'sp|0|5'#10'p|' +
    'fontSize=15;leading=18.0;alignment=justify;firstLineIndent=12;spac' +
    'eBefore=5;spaceAfter=6;borderPadding=3;splitLongWords=0||<i><b>&lt' +
    ';tag&gt; it to table justification, to no'#194#160'break</b> inter' +
    'nationalisation</i> '#10'}'#10'indent|15|10'#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;alignment=right;leftIndent=10;rightIndent=1' +
    '0;textColor=rgb(10,200,30);backColor=green;splitLongWords=0;justif' +
    'yBreaks=1;bulletIndent=0;bulletAnchor=numeric;leftIndent=20|12.5|r' +
    'eportlab dog. page no'#194#160'break no'#194#160'break lazy dog. 3' +
    '.14 3.14 in '#226#130#172'5 hy'#194#173'phen'#194#173'ation it tab' +
    'le jumps reportlab brown caf'#195#169' the to and and to of dog. a' +
    'n page the of and'#10'indent|-15|-10'#10'kt'#10'p|fontSize=15;lead' +
    'ing=18.0;alignment=right;fontName=Helvetica;leftIndent=25;rightInd' +
    'ent=10;autoLeading=min;backColor=green;allowOrphans=1;endDots=.||j' +
    'ustification, 3.14 table it na'#195#175've an the <super><u color=' +
    '"blue" width="0.1*F" offset="-0.2*f" kind="double" gap="1">table h' +
    'y'#194#173'phen'#194#173'ation</u> internationalisation</super> <n' +
    'obr><link href="#here" underline="1" ucolor="rgb(10,200,30)">parag' +
    'raph the paragraph reportlab hy'#194#173'phen'#194#173'ation</link' +
    '> and</nobr>'#10'}'#10'indent|15|10'#10'p|fontSize=10;leading=12.0' +
    ';alignment=right;spaceAfter=9;textColor=red;underlineColor=navy;st' +
    'rikeColor=red;linkUnderline=1||Typography '#226#130#172'5 na'#195#175 +
    've to justification, un'#194#173'be'#194#173'liev'#194#173'able wo' +
    'rds Typography 3.14 hy'#194#173'phen'#194#173'ation '#226#130#172'5' +
    ' page reportlab brown xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxx to table 3.14 brown &lt;tag&gt; Typography justif' +
    'ication, to Typography lines '#226#130#172'5 Quick the splitting T' +
    'ypography reportlab'#10'indent|-15|-10'#10'kt'#10'p|fontSize=10;le' +
    'ading=12.0;fontName=Helvetica;rightIndent=15;autoLeading=max;allow' +
    'Widows=0;endDots= .||no'#194#160'break words the reportlab of un'#194 +
    #173'be'#194#173'liev'#194#173'able page words table lazy dog. and ' +
    'dog. fox jumps paper page Quick table internationalisation &amp; 3' +
    '.14 an is &lt;tag&gt; in dog. a Typography dog.'#10'pre|fontSize=1' +
    '0;leading=12.0;fontName=Helvetica;leftIndent=10|line 0~  line 1~  ' +
    '  line 2~      line 3'#10'}'#10'p|fontSize=10;leading=12.0;spaceBe' +
    'fore=5;underlineWidth=0.05*F;keepWithNext=1||<span backColor="#336' +
    '699">splitting fox table hy'#194#173'phen'#194#173'ation is</span>' +
    ' '#10'p|fontSize=8;leading=9.6;alignment=justify;firstLineIndent=-' +
    '8;spaceBefore=12||no'#194#160'break an hy'#194#173'phen'#194#173'a' +
    'tion over';
    Sum: '92edb85b8233fe34beafeab9ce655e4a'),
    (Name: 'story12'; Spec:
    'doc|300|300|20,30,10,25|1'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;leftIndent=25;spaceShrinkage=0;linkUnderline=1||paragraph le' +
    'tters a fox brown un'#194#173'be'#194#173'liev'#194#173'able justi' +
    'fication, no'#194#160'break un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble to brown internationalisation abcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij caf'#195 +
    #169' &lt;tag&gt; 3.14 it is and table in over paper it 3.14 report' +
    'lab Typography Quick splitting of is'#10'pre|fontSize=10;leading=1' +
    '2.0;fontName=Courier;spaceBefore=5;splitLongWords=0|line 0~  line ' +
    '1'#10'p|fontSize=10;leading=12.0;alignment=left;fontName=Helvetica' +
    '-Bold||<link href="#here" underline="1" ucolor="red">is words to u' +
    'n'#194#173'be'#194#173'liev'#194#173'able table splitting letters ' +
    'dog.</link> '#10'kt'#10'pre|fontSize=10;leading=12.0|line 0'#10'p|' +
    'fontSize=8;leading=9.6;leftIndent=25;rightIndent=15;allowWidows=0;' +
    'endDots=.||words lazy over 3.14 '#10'}'#10'pre|fontSize=10;leading' +
    '=12.0;autoLeading=max|line 0~  line 1~    line 2'#10'list|bulletTy' +
    'pe=A;leftIndent=25;start=9;bulletDedent=12'#10'p|fontSize=8;leadin' +
    'g=9.6;borderPadding=2 5||letters na'#195#175've dog.'#10'p|fontSiz' +
    'e=8;leading=9.6||an abcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghij over un'#194#173'be'#194 +
    #173'liev'#194#173'able and and and document it splitting &amp; it ' +
    '3.14 it letters a'#10'p|fontSize=10;leading=12.0;alignment=left;au' +
    'toLeading=max||dog. no'#194#160'break an in paper page Typography ' +
    'hy'#194#173'phen'#194#173'ation page a the Typography page is jump' +
    's Typography 3.14 splitting'#10'item||bulletType=A;leftIndent=30'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15;textTransform=capitalize' +
    '||<bullet color="red" indent="3">a<b>b</b></bullet>the to &amp; Qu' +
    'ick letters in'#10'}'#10'}';
    Sum: '40df5e9b4976c892dd0a61a05dafdc58'),
    (Name: 'story13'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=8;leading=9.6;alignment=r' +
    'ight;rightIndent=15;spaceAfter=6;bulletIndent=4;bulletAnchor=end;l' +
    'eftIndent=20|-|and hy'#194#173'phen'#194#173'ation internationalis' +
    'ation words lines and the it &amp; '#10'p|fontSize=10;leading=12.0' +
    ';alignment=justify;leftIndent=25;justifyBreaks=1||WWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWW &lt;tag&gt;'#10'img|||direct|LEFT';
    Sum: '556773a75583e37414ea805a4d406ff8'),
    (Name: 'story14'; Spec:
    'doc|220|500|72,72,72,72|0'#10'sp|0|12'#10'p|fontSize=8;leading=9.6' +
    ';alignment=center;splitLongWords=0||<strong><em><font color="green' +
    '" size="+3">&amp; is na'#195#175've page a brown in caf'#195#169'<' +
    '/font> '#226#130#172'5</em></strong> lazy document dog. caf'#195#169 +
    #10'indent|15|10'#10'p|fontSize=15;leading=18.0;alignment=left;righ' +
    'tIndent=10;spaceBefore=5||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW letter' +
    's'#10'indent|-15|-10'#10'p|fontSize=10;leading=12.0;autoLeading=mi' +
    'n;justifyBreaks=1;underlineColor=rgb(10,200,30);strikeColor=red;bu' +
    'lletIndent=4;bulletAnchor=start;leftIndent=20|'#226#128#162'|<b>no' +
    #194#160'break document and lines &lt;tag&gt; lazy</b>'#10'p|fontSi' +
    'ze=10;leading=12.0;textTransform=none||brown '#226#130#172'5 '#226 +
    #130#172'5 letters lines &amp;<strike><sub rise="3" size="70%">and ' +
    'paragraph in un'#194#173'be'#194#173'liev'#194#173'able paper</sub' +
    '> &lt;tag&gt;</strike> <strike>table</strike>'#10'p|fontSize=8;lea' +
    'ding=9.6;alignment=right;fontName=Times-Roman||<bullet color="red"' +
    ' indent="3">a<b>b</b></bullet>paragraph of over justification, in ' +
    'lazy lazy caf'#195#169' in over un'#194#173'be'#194#173'liev'#194#173 +
    'able <sub rise="3" size="70%">words an it un'#194#173'be'#194#173'l' +
    'iev'#194#173'able</sub>';
    Sum: '59af88a3ee3e209bd5442069c0bbba1d'),
    (Name: 'story15'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=right;spaceAfter=9||<bullet color="red" indent' +
    '="3">a<b>b</b></bullet>to of lazy na'#195#175've fox page paragrap' +
    'h jumps &lt;tag&gt; jumps of over splitting page page Quick lines ' +
    'internationalisation &lt;tag&gt; to &lt;tag&gt; to a 3.14 paragrap' +
    'h to na'#195#175've Typography document fox hy'#194#173'phen'#194#173 +
    'ation na'#195#175've paragraph un'#194#173'be'#194#173'liev'#194#173 +
    'able paragraph fox lazy Typography document of dog. dog. paper fox' +
    ' letters the in lazy hy'#194#173'phen'#194#173'ation the justifica' +
    'tion, Typography brown reportlab and xxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx is &amp; to na'#195#175've and'#10 +
    'kt'#10'rule|100%|1|blue|RIGHT'#10'p|fontSize=10;leading=12.0;align' +
    'ment=right;rightIndent=10;firstLineIndent=-8;spaceAfter=9;strikeWi' +
    'dth=1;strikeOffset=2;strikeGap=2||un'#194#173'be'#194#173'liev'#194 +
    #173'able fox paper no'#194#160'break Quick and Typography<img src=' +
    '"pygold.png" width="20" height="15" valign="sub"/>'#10'sp|0|5'#10'}' +
    #10'pbne|one'#10'anchor|spot';
    Sum: 'bb3a1160531bf00d6446ac19411b2239'),
    (Name: 'story16'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'npt|one'#10'lis' +
    't|bulletType=A;leftIndent=18;bulletFormat=%s.;spaceBefore=6;spaceA' +
    'fter=8'#10'item||'#10'p|fontSize=10;leading=12.0||paragraph it Typ' +
    'ography lazy<font face="Courier">to words the</font> '#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=justify;borderColor=#336699;borderWid' +
    'th=1.5||<para align="right" fg="blue" size="9" lindent="+5">over r' +
    'eportlab the paragraph no'#194#160'break words letters </para>'#10 +
    'p|fontSize=10;leading=12.0;allowWidows=0;spaceShrinkage=0.1||<link' +
    ' href="#here" underline="1" ucolor="red"><span backColor="blue">in' +
    'ternationalisation</span> over</link> <u>splitting</u>jumps justif' +
    'ication, '#226#130#172'5 paragraph<onDraw name="dot" label="ab"/> ' +
    #10'}'#10'item|7|'#10'p|fontSize=15;leading=18.0;spaceBefore=12||<p' +
    'ara align="right" fg="blue" size="9" lindent="+5">to over<img src=' +
    '"pygold.png"/><super><strong><em>justification, no'#194#160'break ' +
    'over it</em></strong> lazy</super></para>'#10'p|fontSize=8;leading' +
    '=9.6;alignment=center||fox jumps &lt;tag&gt; document justificatio' +
    'n, un'#194#173'be'#194#173'liev'#194#173'able abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij'#10'}'#10'}'#10'p|fontSize=8;leading=9.6;leftIndent=10;firstL' +
    'ineIndent=-8;spaceBefore=5;spaceAfter=6;borderColor=red;borderWidt' +
    'h=1;borderRadius=3||no'#194#160'break paragraph an lazy fox WWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWW na'#195#175've of jumps paper internat' +
    'ionalisation brown of'#10'sp|0|5'#10'fb|';
    Sum: '03eab6cbc833dda256bf9698b4744131'),
    (Name: 'story17'; Spec:
    'doc|300|300|40,40,30,30|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'pre|fontSize=10;le' +
    'ading=12.0;autoLeading=min|line 0~  line 1~    line 2~      line 3' +
    '~        line 4~          line 5~            line 6'#10'cond|100'#10 +
    'rule|100%|1|rgb(10,200,30)|CENTER'#10'sp|0|5'#10'img|||direct|CENT' +
    'ER';
    Sum: 'b783a1bf57ab522ba370f0a8f082c204'),
    (Name: 'story18'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'p|fontSize=10;l' +
    'eading=12.0;splitLongWords=0;keepWithNext=1||<strong><em>the lines' +
    ' un'#194#173'be'#194#173'liev'#194#173'able the</em></strong> para' +
    'graph a Quick '#10'p|fontSize=15;leading=18.0;keepWithNext=1||just' +
    'ification, '#226#130#172'5 to Typography of justification, hy'#194 +
    #173'phen'#194#173'ation Quick<unichar name="greek small letter alp' +
    'ha"/> '#10'p|fontSize=15;leading=18.0;alignment=right||<i><a href=' +
    '"pdf:other.pdf" color="#336699">of is lines over lines</a> &lt;tag' +
    '&gt;</i> <font face="times">splitting &amp;</font> words '#226#130 +
    #172'5 <i>paragraph it caf'#195#169' jumps fox</i><i>in hy'#194#173 +
    'phen'#194#173'ation</i> it is it fox <font color="#336699" size="-' +
    '2"><span backColor="#336699">&amp; to jumps hy'#194#173'phen'#194#173 +
    'ation</span> letters</font>page internationalisation na'#195#175'v' +
    'e caf'#195#169'<unichar code="0x20ac"/> <nobr>no'#194#160'break ta' +
    'ble in the 3.14 '#226#130#172'5</nobr> '#10'p|fontSize=8;leading=9' +
    '.6;textColor=red;backColor=#336699;allowOrphans=1;textTransform=no' +
    'ne||lines &amp; of jumps jumps of words jumps WWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWW no'#194#160'break jumps un'#194#173'be'#194#173'liev' +
    #194#173'able 3.14'#10'npt|two'#10'kif|100|120|overflow'#10'rule|80' +
    '%|1|#336699|CENTER'#10'p|fontSize=10;leading=12.0;alignment=right;' +
    'spaceBefore=5;spaceAfter=9;textColor=rgb(10,200,30);justifyLastLin' +
    'e=3||reportlab it splitting the 3.14 paragraph '#10'}'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=center;spaceBefore=12;spaceAfter=6;bo' +
    'rderColor=red;borderWidth=1;borderRadius=3;allowWidows=0;allowOrph' +
    'ans=1;bulletIndent=0;bulletAnchor=middle;leftIndent=20|12.5|over i' +
    'n splitting <i><nobr>page Typography caf'#195#169' Quick</nobr> do' +
    'cument</i> Typography brown an &amp; splitting in splittingun'#194 +
    #173'be'#194#173'liev'#194#173'able <u>to</u> hy'#194#173'phen'#194 +
    #173'ation dog. document no'#194#160'break a<img src="pygold.png" w' +
    'idth="10%" height="50%"/> <strong><em>lines</em></strong> brown un' +
    #194#173'be'#194#173'liev'#194#173'able over internationalisation a' +
    'n &amp; justification,<unichar code="0x20ac"/> na'#195#175've inte' +
    'rnationalisation words<unichar name="greek small letter alpha"/> s' +
    'plitting<super><font color="green" size="7">caf'#195#169'</font> n' +
    'o'#194#160'break</super> dog. internationalisation an of internati' +
    'onalisation fox caf'#195#169' letters<img src="pygold.png"/> <stro' +
    'ng><em><nobr>splitting table the over internationalisation</nobr> ' +
    'to</em></strong> over'#226#130#172'5 &amp; reportlab paragraph lin' +
    'es un'#194#173'be'#194#173'liev'#194#173'able no'#194#160'break an' +
    'd the letters &amp; document to to &lt;tag&gt; a '#10'p|fontSize=1' +
    '0;leading=12.0;alignment=center;textTransform=capitalize||internat' +
    'ionalisation an caf'#195#169' Quick WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWW'#10'p|fontSize=12;leading=14.399999999999999;alignment=justify' +
    ';fontName=Courier;leftIndent=10;rightIndent=10;firstLineIndent=-8;' +
    'justifyLastLine=3||to brown <i>to Quick</i> <strike>'#226#130#172'5' +
    ' is paragraph paper 3.14 brown Typography it</strike><nobr>no'#194 +
    #160'break lines a lazy the it</nobr> <strong><em><u color="navy" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">3.14 words dog.' +
    ' hy'#194#173'phen'#194#173'ation lazy</u> to</em></strong>Quick no' +
    #194#160'break Quick Typography in<br/> no'#194#160'break document ' +
    'words is in dog. <nobr><b>is reportlab justification, letters lazy' +
    ' to fox reportlab</b> &lt;tag&gt;</nobr> caf'#195#169'<seq id="x"/' +
    '> caf'#195#169' <strong><em><font color="#336699" size="7">an no'#194 +
    #160'break</font> justification,</em></strong> lines no'#194#160'br' +
    'eak it page justification, Quick <a href="pdf:other.pdf" color="#3' +
    '36699">un'#194#173'be'#194#173'liev'#194#173'able</a> reportlab &a' +
    'mp; of document Quick an words &amp; letters'#10'list|bulletType=I' +
    ';leftIndent=18;bulletColor=red;start=1;bulletAlign=center;bulletDi' +
    'r=rtl;rightIndent=20;bulletDedent=12'#10'item||'#10'p|fontSize=10;' +
    'leading=12.0;alignment=center;rightIndent=15;spaceBefore=5;bulletI' +
    'ndent=4;bulletAnchor=numeric;leftIndent=20|'#226#128#162'|<b>dog. ' +
    'splitting un'#194#173'be'#194#173'liev'#194#173'able of it '#226#130 +
    #172'5 the</b> '#10'}'#10'item|7|bulletType=I;leftIndent=30'#10'p|f' +
    'ontSize=12;leading=14.399999999999999;splitLongWords=0||to jumps d' +
    'ocument paragraph jumps an'#10'p|fontSize=15;leading=18.0||<bullet' +
    ' color="red" indent="3">a<b>b</b></bullet>and lazy over paragraph ' +
    'brown paper'#10'p|fontSize=12;leading=14.399999999999999;fontName=' +
    'Times-Roman;justifyBreaks=1||'#226#130#172'5 no'#194#160'break and' +
    ' &amp; letters over 3.14 and<seq/> '#10'}'#10'p|fontSize=15;leadin' +
    'g=18.0;alignment=justify;allowOrphans=1||&amp; &lt;tag&gt; jumps s' +
    'plitting Typography paper page an abcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij lazy in' +
    ' to un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194 +
    #173'ation hy'#194#173'phen'#194#173'ation in'#10'item||'#10'p|font' +
    'Size=10;leading=12.0;autoLeading=off||<span backColor="rgb(10,200,' +
    '30)"><u color="#336699" width="0.1*F" offset="-0.2*f" kind="double' +
    '" gap="1">table over of</u> lines</span>reportlab words to an a an' +
    'd '#10'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold||<font f' +
    'ace="Helvetica-Bold">over it</font> justification, document intern' +
    'ationalisationan splitting justification, '#10'}'#10'p|fontSize=8;' +
    'leading=9.6;fontName=Times-Roman;leftIndent=25;firstLineIndent=-8;' +
    'linkUnderline=1||3.14 lines reportlab is a caf'#195#169' lines '#10 +
    '}';
    Sum: '658925e08b45aae05adf7029c587551e'),
    (Name: 'story19'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=8;leading=9.6;alignment=r' +
    'ight;fontName=Courier;leftIndent=25;rightIndent=15;spaceAfter=9;al' +
    'lowOrphans=1;justifyBreaks=1||it reportlab Quick justification, le' +
    'tters na'#195#175've hy'#194#173'phen'#194#173'ation dog. '#10'lis' +
    't|bulletType=1;leftIndent=18;bulletColor=navy;bulletFormat=%s);spa' +
    'ceBefore=6;spaceAfter=8'#10'item||'#10'p|fontSize=15;leading=18.0;' +
    'spaceBefore=5||letters Typography paper '#226#130#172'5 lines page' +
    #10'p|fontSize=15;leading=18.0;fontName=Helvetica-Bold||'#226#130#172 +
    '5 splitting it paragraph justification, words'#10'p|fontSize=8;lea' +
    'ding=9.6;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162 +
    '|lines Quick reportlab &lt;tag&gt; reportlab an abcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghij'#10'}'#10'p|fontSize=10;leading=12.0;fontName=Times-Roman||' +
    'justification, words abcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghij justification,'#10'i' +
    'tem|7|'#10'p|fontSize=15;leading=18.0;underlineWidth=2||<b>the</b>' +
    ' un'#194#173'be'#194#173'liev'#194#173'able it '#226#130#172'5 jum' +
    'ps &amp; document page 3.14 letters hy'#194#173'phen'#194#173'atio' +
    'n'#10'}'#10'p|fontSize=10;leading=12.0||<b>paragraph Typography la' +
    'zy Typography &lt;tag&gt; an</b> '#10'}'#10'p|fontSize=8;leading=9' +
    '.6;fontName=Times-Roman;firstLineIndent=-8;underlineWidth=2||&lt;t' +
    'ag&gt; it of &lt;tag&gt;'#10'rule|80%|1|green|RIGHT'#10'list|bulle' +
    'tType=I;leftIndent=25;bulletColor=blue;bulletFormat=%s);bulletAlig' +
    'n=numeric'#10'p|fontSize=15;leading=18.0||table a lazyfox anparagr' +
    'aph letters and &amp; over internationalisation it it hy'#194#173'p' +
    'hen'#194#173'ation document<greek>abc</greek> '#10'item||'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999||words paper abcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghij table words lazy jumps'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;fontName=Helvetica-Bold||no'#194#160'break caf'#195#169 +
    ' un'#194#173'be'#194#173'liev'#194#173'able xxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx to letters table'#10'p|font' +
    'Size=8;leading=9.6;fontName=Helvetica-Bold;firstLineIndent=-8||the' +
    ' words internationalisation the &amp; 3.14 it to to jumps letters<' +
    'seq id="x"/> '#10'}'#10'p|fontSize=8;leading=9.6;alignment=center|' +
    '|lazy to to of hy'#194#173'phen'#194#173'ation jumps lines over<st' +
    'rong><em>document dog. a</em></strong>hy'#194#173'phen'#194#173'at' +
    'ion Quick to document lazy caf'#195#169' document'#10'p|fontSize=1' +
    '0;leading=12.0;autoLeading=off||<para align="right" fg="blue" size' +
    '="9" lindent="+5"><nobr>&lt;tag&gt; splitting hy'#194#173'phen'#194 +
    #173'ation lines hy'#194#173'phen'#194#173'ation</nobr> <strike><i>' +
    'words table letters the</i> paragraph</strike> '#226#130#172'5 3.1' +
    '4 words<onDraw name="dot" label="ab"/> lazy '#226#130#172'5 a </pa' +
    'ra>'#10'}'#10'p|fontSize=12;leading=14.399999999999999;alignment=j' +
    'ustify;borderPadding=1 2 3 4||document it document is document doc' +
    'ument table of <super>jumps to hy'#194#173'phen'#194#173'ation Typ' +
    'ography lazy jumps</super> <link href="#here" underline="1" ucolor' +
    '="red"><font face="Symbol">is fox caf'#195#169' Typography</font> ' +
    'no'#194#160'break</link> &amp; words internationalisation Quick do' +
    'cument splitting&alpha;&nbsp;&#65;&#x42;&nosuch;<font face="Helvet' +
    'ica-Bold">na'#195#175've of</font> and letters <i><a href="#here" ' +
    'color="navy">it is dog.</a> na'#195#175've</i> ';
    Sum: '68db443d23b33d8300377753031321d2'),
    (Name: 'story20'; Spec:
    'doc|220|500|20,30,10,25|1'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;rightIndent=10;spaceAfter=9;underlineColor=red;strikeColor=r' +
    'ed||an splitting is letters justification, un'#194#173'be'#194#173 +
    'liev'#194#173'able no'#194#160'break letters '#10'list|bulletType=' +
    '1;leftIndent=25;start=4;bulletAlign=left;bulletDedent=auto;spaceBe' +
    'fore=6;spaceAfter=8'#10'item||bulletType=1;leftIndent=30'#10'p|fon' +
    'tSize=12;leading=14.399999999999999;textTransform=uppercase||<supe' +
    'r>no'#194#160'break &lt;tag&gt; it no'#194#160'break splitting a Q' +
    'uick</super>'#10'}'#10'item||'#10'p|fontSize=8;leading=9.6||<b>Typ' +
    'ography</b><b>3.14 brown an words lines no'#194#160'break paper</b' +
    '> '#10'p|fontSize=10;leading=12.0;alignment=left;firstLineIndent=-' +
    '8;borderPadding=1 2 3 4||Quick justification, table Quick a Typogr' +
    'aphy'#10'p|fontSize=15;leading=18.0;fontName=Helvetica;backColor=n' +
    'avy||reportlab justification, &amp; &amp; 3.14 na'#195#175've abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij'#10'}'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;spaceBefore=12||jumps fox internationalisation'#10'list|bull' +
    'etType=a;leftIndent=25;bulletFormat=%s);spaceBefore=6;spaceAfter=8' +
    #10'p|fontSize=10;leading=12.0;textColor=red||<span backColor="navy' +
    '">fox</span> lazy jumps table of letters un'#194#173'be'#194#173'l' +
    'iev'#194#173'able justification, ispaper a internationalisation in' +
    'ternationalisation Quick lines page paragraph jumps and paper'#10'p' +
    '|fontSize=12;leading=14.399999999999999;textTransform=capitalize||' +
    'page '#226#130#172'5 justification, &amp; reportlab it in un'#194#173 +
    'be'#194#173'liev'#194#173'able page over abcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij ' +
    'page it the reportlab internationalisation'#10'p|fontSize=10;leadi' +
    'ng=12.0;bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128 +
    #162'|lazy it &lt;tag&gt; words no'#194#160'break over table words ' +
    'letters letters anin table caf'#195#169' '#226#130#172'5 table caf' +
    #195#169' &lt;tag&gt; '#10'}'#10'}'#10'img|||direct|RIGHT'#10'p|fon' +
    'tSize=8;leading=9.6;alignment=justify;rightIndent=10;keepWithNext=' +
    '1||<strong><em><i>no'#194#160'break &lt;tag&gt; letters to lines f' +
    'ox</i> Typography</em></strong> '#10'p|fontSize=10;leading=12.0;al' +
    'ignment=justify;keepWithNext=1||the an it the lines'#10'p|fontSize' +
    '=12;leading=14.399999999999999;alignment=left;spaceAfter=6;justify' +
    'LastLine=3||over 3.14 lazy 3.14 abcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'kt'#10 +
    'p|fontSize=15;leading=18.0;firstLineIndent=-8;spaceBefore=12;space' +
    'After=9;allowWidows=0;strikeWidth=1;strikeOffset=2;strikeGap=2||in' +
    ' na'#195#175've &lt;tag&gt; and lines splitting an '#226#130#172'5' +
    ' paragraph it &amp; is to in xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxx 3.14 caf'#195#169' a na'#195#175've page '#226 +
    #130#172'5 Quick page the is un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble 3.14 of paragraph lazy na'#195#175've'#10'img|40|40|proportion' +
    'al|CENTER'#10'sp|0|5'#10'}';
    Sum: 'f8aed20a298b7f79cf709007174395f9'),
    (Name: 'story21'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=justify;fontName=Courier;rightIndent=10;firstL' +
    'ineIndent=12;spaceBefore=12;spaceAfter=6||<bullet color="red" inde' +
    'nt="3">a<b>b</b></bullet>table words page paragraph xxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'p|fontSize=12;l' +
    'eading=14.399999999999999;spaceAfter=6;keepWithNext=1||un'#194#173 +
    'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194#173'ation 3.1' +
    '4 dog. document'#10'p|fontSize=15;leading=18.0;alignment=right;spa' +
    'ceBefore=5;autoLeading=off;allowOrphans=1||of document words split' +
    'ting 3.14 lines<strike>'#226#130#172'5 it na'#195#175've jumps</st' +
    'rike> <i>Quick jumps na'#195#175've &amp; in brown brown and</i> '#10 +
    'kt'#10'anchor|spot'#10'}'#10'list|bulletType=bullet;leftIndent=18;' +
    'start='#226#128#162' -;bulletAlign=right;bulletDir=rtl;rightIndent' +
    '=20;bulletDedent=12'#10'p|fontSize=10;leading=12.0;textTransform=c' +
    'apitalize||<b>justification, no'#194#160'break over lazy and</b> <' +
    'u><nobr>internationalisation</nobr> is</u> a dog. it to <b>reportl' +
    'ab caf'#195#169' &amp;</b> <a href="pdf:other.pdf" color="blue"><a' +
    ' href="pdf:other.pdf" color="rgb(10,200,30)">&amp; na'#195#175've ' +
    'hy'#194#173'phen'#194#173'ation &lt;tag&gt; 3.14 table paper parag' +
    'raph</a> it</a> '#10'item||'#10'p|fontSize=15;leading=18.0;spaceBe' +
    'fore=5;spaceShrinkage=0.1||is caf'#195#169' &lt;tag&gt; in &lt;tag' +
    '&gt;<strike>letters '#226#130#172'5 3.14 &lt;tag&gt; &amp;</strike' +
    '> '#10'}'#10'p|fontSize=10;leading=12.0;allowWidows=0||<nobr>lines' +
    ' &lt;tag&gt; '#226#130#172'5 Quick reportlab paper over page</nobr' +
    '> '#10'p|fontSize=10;leading=12.0;textColor=navy||'#226#130#172'5 ' +
    'the an over paragraph in lazy lazy in Quick paper a hy'#194#173'ph' +
    'en'#194#173'ation '#226#130#172'5 table WWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWW'#10'}'#10'p|fontSize=12;leading=14.399999999999999;spaceBe' +
    'fore=12;endDots= .||it hy'#194#173'phen'#194#173'ation and over'#10 +
    'p|fontSize=10;leading=12.0;alignment=right;spaceBefore=12;autoLead' +
    'ing=off;backColor=green||of in lazy document jumps na'#195#175've ' +
    'lines dog. internationalisation words Quick lazy'#10'sp|0|12'#10'r' +
    'ule|50|1|green|LEFT'#10'p|fontSize=8;leading=9.6;alignment=right;f' +
    'ontName=Courier;rightIndent=15;firstLineIndent=12;spaceAfter=6;und' +
    'erlineWidth=0.05*F||lazy na'#195#175've Quick jumps';
    Sum: '6884bc0cf34c810329ed4f5a74707808'),
    (Name: 'story22'; Spec:
    'doc|220|500|40,40,30,30|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=10;leadin' +
    'g=12.0;alignment=justify;fontName=Helvetica-Bold;firstLineIndent=-' +
    '8;spaceAfter=9;justifyBreaks=1||<u color="rgb(10,200,30)" width="0' +
    '.1*F" offset="-0.2*f" kind="double" gap="1">no'#194#160'break Typo' +
    'graphy an Quick letters</u> paragraph over page <u color="green" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">paragraph caf'#195 +
    #169' caf'#195#169' and caf'#195#169'</u> justification, jumps lazy' +
    '<img src="pygold.png" width="10%" height="50%"/> <link href="#here' +
    '" underline="1" ucolor="green"><super>3.14 table fox lazy lazy</su' +
    'per> paragraph</link> the is to &amp; and the paper justification,' +
    ' lines '#10'sp|0|5'#10'pb|two'#10'p|fontSize=8;leading=9.6;spaceBe' +
    'fore=5;keepWithNext=1||paper an un'#194#173'be'#194#173'liev'#194#173 +
    'able the a'#10'p|fontSize=15;leading=18.0;spaceBefore=5;spaceAfter' +
    '=9;justifyLastLine=3||<span backColor="rgb(10,200,30)">the paragra' +
    'ph page to</span>';
    Sum: '88a7f50d136b1bb842eaef15dac96ba8'),
    (Name: 'story23'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'npt|one,*,two'#10'p' +
    're|fontSize=10;leading=12.0;alignment=justify;fontName=Courier|lin' +
    'e 0~  line 1'#10'p|fontSize=12;leading=14.399999999999999;alignmen' +
    't=right;spaceAfter=6;underlineWidth=0.05*F;underlineOffset=-0.3*L|' +
    '|reportlab an paragraph paragraph letters '#226#130#172'5 Quick &a' +
    'mp; the over an hy'#194#173'phen'#194#173'ation and is Typography ' +
    'Typography justification, lazy a paper and fox na'#195#175've '#226 +
    #130#172'5 lazy justification, lines paragraph the na'#195#175've l' +
    'azy an document page '#226#130#172'5 jumps reportlab in no'#194#160 +
    'break table dog. dog. '#226#130#172'5 justification, words reportl' +
    'ab and paper it caf'#195#169' internationalisation to internationa' +
    'lisation na'#195#175've caf'#195#169' paragraph na'#195#175've Typ' +
    'ography reportlab '#226#130#172'5'#10'indent|15|10'#10'p|fontSize=' +
    '8;leading=9.6;fontName=Helvetica-Bold;firstLineIndent=12;borderCol' +
    'or=red;borderWidth=1;borderRadius=3||<bullet color="red" indent="3' +
    '">a<b>b</b></bullet>dog. lazy no'#194#160'break '#10'indent|-15|-1' +
    '0'#10'p|fontSize=12;leading=14.399999999999999;alignment=left;righ' +
    'tIndent=10;firstLineIndent=-8;allowWidows=0;justifyLastLine=3;bull' +
    'etIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162'|splitt' +
    'ing splitting of caf'#195#169' internationalisation justification,' +
    ' &lt;tag&gt; caf'#195#169' in paragraph un'#194#173'be'#194#173'li' +
    'ev'#194#173'able and paper paragraph &amp; page '#226#130#172'5 la' +
    'zy a in lazy letters na'#195#175've it document brown caf'#195#169 +
    ' justification, &lt;tag&gt; paragraph'#10'p|fontSize=15;leading=18' +
    '.0;alignment=justify;leftIndent=25;borderColor=red;borderWidth=1.5' +
    ';borderColor=red;borderWidth=1;borderRadius=3||xxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx page reportlab hy'#194#173 +
    'phen'#194#173'ation 3.14';
    Sum: 'e7779f5ac15cce8c4029bdf8c56abff0'),
    (Name: 'story24'; Spec:
    'doc|400|250|40,40,30,30|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'sp|0|5'#10'kt'#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;rightIndent=10;' +
    'spaceBefore=12;spaceAfter=6;justifyBreaks=1;linkUnderline=1||na'#195 +
    #175've paper dog. '#10'pre|fontSize=15;leading=18.0;spaceBefore=12' +
    ';autoLeading=off;justifyLastLine=3|line 0~  line 1~    line 2'#10'p' +
    '|fontSize=15;leading=18.0;fontName=Times-Roman;rightIndent=10;spac' +
    'eBefore=12;allowOrphans=1;spaceShrinkage=0||<strong><em>table brow' +
    'n Typography</em></strong> words to over na'#195#175've no'#194#160 +
    'break<unichar name="greek small letter alpha"/> <strong><em>an pag' +
    'e jumps 3.14 '#226#130#172'5 an paragraph</em></strong>internation' +
    'alisation na'#195#175've<unichar code="0x20ac"/> reportlab reportl' +
    'ab <nobr><super>na'#195#175've</super> justification,</nobr> <b>a ' +
    'paragraph</b> an is reportlab letters page to '#226#130#172'5<img ' +
    'src="pygold.png" width="20" height="15" valign="3"/><strong><em>is' +
    '</em></strong> '#10'}'#10'indent|15|10'#10'p|fontSize=15;leading=1' +
    '8.0;alignment=right;leftIndent=25;firstLineIndent=-8;autoLeading=o' +
    'ff;justifyLastLine=3||in caf'#195#169' internationalisation letter' +
    's the a splitting lines a un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le dog. abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghij paragraph'#10'indent|-15|-10'#10'i' +
    'ndent|15|10'#10'p|fontSize=10;leading=12.0;alignment=left;rightInd' +
    'ent=15;spaceAfter=9;autoLeading=min;backColor=green;borderPadding=' +
    '2 5;allowWidows=0;underlineWidth=0.05*F||it un'#194#173'be'#194#173 +
    'liev'#194#173'able Typography words na'#195#175've &lt;tag&gt; let' +
    'ters justification, Quick internationalisation of the no'#194#160'b' +
    'reak a words an document words lines WWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWW to splitting jumps paper caf'#195#169' paragraph a and caf'#195 +
    #169' &amp; to'#10'indent|-15|-10'#10'p|fontSize=10;leading=12.0;te' +
    'xtTransform=none;pageBreakBefore=1||table brown in page no'#194#160 +
    'break'#10'p|fontSize=10;leading=12.0;alignment=justify;allowOrphan' +
    's=1;justifyBreaks=1;underlineColor=green;strikeColor=red||internat' +
    'ionalisation words splitting<seq id="x"/> '#10'list|bulletType=bul' +
    'let;leftIndent=18;bulletColor=green;bulletFontSize=8;bulletOffsetY' +
    '=-2'#10'item|square|bulletType=bullet;leftIndent=30'#10'p|fontSize' +
    '=8;leading=9.6||justification, table 3.14 &amp; <font face="Helvet' +
    'ica-Bold">the reportlab dog. over brown</font> '#10'p|fontSize=10;' +
    'leading=12.0;alignment=center;borderColor=green;borderWidth=1.5||j' +
    'umps &amp; no'#194#160'break lazy abcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij paper b' +
    'rown'#10'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;textTr' +
    'ansform=capitalize||a Quick lazy xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxx page of lazy'#10'}'#10'list|bulletType' +
    '=I;leftIndent=18;bulletColor=red;start=3;bulletDedent=12'#10'p|fon' +
    'tSize=15;leading=18.0;rightIndent=15;spaceAfter=6;allowOrphans=1||' +
    '<strike>caf'#195#169' letters un'#194#173'be'#194#173'liev'#194#173 +
    'able words</strike> <span backColor="red">brown it fox</span> repo' +
    'rtlab '#226#130#172'5 dog. <u color="navy" width="0.1*F" offset="-' +
    '0.2*f" kind="double" gap="1">na'#195#175've letters over it of a</' +
    'u>'#10'list|bulletType=a;leftIndent=18;start=5;bulletAlign=right'#10 +
    'item||bulletType=a;leftIndent=30'#10'p|fontSize=10;leading=12.0;sp' +
    'aceBefore=12||<sub rise="3" size="70%"><font face="times">document' +
    ' is lines na'#195#175've</font> of</sub> <sub rise="3" size="70%">' +
    'paragraph over jumps na'#195#175've</sub> '#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;textColor=blue;bulletIndent=4;bulletAnchor=s' +
    'tart;leftIndent=20|'#226#128#162'|<span backColor="red">table of &' +
    'amp; un'#194#173'be'#194#173'liev'#194#173'able</span> <i>splittin' +
    'g</i> words a'#10'p|fontSize=8;leading=9.6;firstLineIndent=12;auto' +
    'Leading=max||3.14 paragraph page in abcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij justi' +
    'fication, fox'#10'}'#10'p|fontSize=10;leading=12.0;justifyLastLine' +
    '=3||'#226#130#172'5 paper letters<seq/> '#226#130#172'5 paper na'#195 +
    #175've <i><font color="green" size="+3">&lt;tag&gt;</font> un'#194 +
    #173'be'#194#173'liev'#194#173'able</i> caf'#195#169'<a name="here"' +
    '/> <super>splitting and a</super> <font color="#336699" size="7">p' +
    'aragraph the paper</font> justification, internationalisation over' +
    ' 3.14 document page '#10'item|7|bulletType=a;leftIndent=30'#10'p|f' +
    'ontSize=12;leading=14.399999999999999;justifyLastLine=3||WWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWW over jumps brown it paragraph of'#10'}'#10 +
    'item||bulletType=a;leftIndent=30'#10'p|fontSize=8;leading=9.6;bord' +
    'erColor=rgb(10,200,30);borderWidth=1.5||<strike><a href="https://e' +
    'xample.com/a" color="rgb(10,200,30)">Typography paper over words i' +
    'nternationalisation words</a> to</strike> '#10'p|fontSize=8;leadin' +
    'g=9.6;alignment=center;autoLeading=off;splitLongWords=0;bulletInde' +
    'nt=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|<sub rise="3" s' +
    'ize="70%">&amp; lazy is</sub> a over fox no'#194#160'break 3.14 in' +
    'ternationalisation '#226#130#172'5 over '#10'p|fontSize=8;leading=' +
    '9.6;fontName=Helvetica-Bold||<u>over table is reportlab table word' +
    's Quick</u>'#10'}'#10'}'#10'item||bulletType=I;leftIndent=30'#10'p' +
    '|fontSize=12;leading=14.399999999999999||splitting &amp; Quick na'#195 +
    #175'vena'#195#175've Quick reportlab to'#10'}'#10'}'#10'item|squar' +
    'e|'#10'p|fontSize=10;leading=12.0;textColor=green;justifyLastLine=' +
    '3||&amp; caf'#195#169' Quick words an un'#194#173'be'#194#173'liev' +
    #194#173'able'#10'p|fontSize=8;leading=9.6;borderColor=red;borderWi' +
    'dth=1;borderRadius=3;textTransform=capitalize;bulletIndent=4;bulle' +
    'tAnchor=start;leftIndent=20|12.5|paragraph document lines &amp; 3.' +
    '14 '#226#130#172'5 Quick '#10'p|fontSize=8;leading=9.6;alignment=c' +
    'enter;fontName=Courier||<link href="#here" underline="1" ucolor="n' +
    'avy">is Typography lines</link>brown a &amp; table is words intern' +
    'ationalisation '#10'}'#10'}';
    Sum: '11c700e3dfd3f76c35567f52231bc485'),
    (Name: 'story25'; Spec:
    'doc|400|250|40,40,30,30|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;leftIndent=10;rightIndent=10;spaceAfter=6;textTransform=u' +
    'ppercase||to an 3.14 table '#226#130#172'5 a dog. '#10'indent|15|1' +
    '0'#10'p|fontSize=8;leading=9.6;alignment=left;fontName=Helvetica-B' +
    'old;spaceBefore=5;allowWidows=0;justifyLastLine=3;bulletIndent=0;b' +
    'ulletAnchor=middle;leftIndent=20|-|<strike>to dog. page &lt;tag&gt' +
    '; internationalisation Quick dog.</strike>paragraph justification,' +
    ' paragraph hy'#194#173'phen'#194#173'ation the document letters is' +
    ' '#226#130#172'5 document lazy fox <font face="Symbol">jumps hy'#194 +
    #173'phen'#194#173'ation document in lines</font> to paragraph line' +
    's table to anda paragraph lines no'#194#160'break an fox Typograph' +
    'y Quick <u>and dog. paragraph of in and</u> of words <strike><b>pa' +
    'ge it and</b> '#226#130#172'5</strike> caf'#195#169'<greek>abc</gr' +
    'eek> <font color="rgb(10,200,30)" size="-2">an page splitting the ' +
    'table document Quick</font> <super><u>caf'#195#169'</u> un'#194#173 +
    'be'#194#173'liev'#194#173'able</super> paper &lt;tag&gt; paragraph' +
    ' paper lines lazy '#226#130#172'5 splitting'#10'indent|-15|-10'#10 +
    'list|bulletType=1;leftIndent=18;start=3;bulletFormat=%s);bulletFon' +
    'tSize=8;bulletOffsetY=-2'#10'list|bulletType=A;leftIndent=18;bulle' +
    'tFormat=%s);bulletFontSize=8;bulletOffsetY=-2'#10'item||'#10'p|fon' +
    'tSize=15;leading=18.0;textColor=rgb(10,200,30)||<strike><b>'#226#130 +
    #172'5 in over</b> '#226#130#172'5</strike> <b><link href="#here" u' +
    'nderline="1" ucolor="blue">it internationalisation Typography</lin' +
    'k> no'#194#160'break</b> '#10'p|fontSize=15;leading=18.0;splitLong' +
    'Words=0||Typographycaf'#195#169' of document of letters Quick inte' +
    'rnationalisation'#10'p|fontSize=10;leading=12.0;alignment=justify|' +
    '|<strike>over a over un'#194#173'be'#194#173'liev'#194#173'able th' +
    'e internationalisation dog. '#226#130#172'5</strike>'#10'}'#10'lis' +
    't|bulletType=1;leftIndent=25;start=2;bulletDir=rtl;rightIndent=20'#10 +
    'p|fontSize=10;leading=12.0;bulletIndent=4;bulletAnchor=end;leftInd' +
    'ent=20|'#226#128#162'|paper fox document WWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWW'#10'item|7|'#10'p|fontSize=10;leading=12.0||fox the 3.14 ' +
    'is Quick abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghij justification,'#10'}'#10'item||'#10 +
    'p|fontSize=10;leading=12.0;spaceAfter=6;bulletIndent=4;bulletAncho' +
    'r=start;leftIndent=20|-|<font color="#336699" size="+3">letters of' +
    ' in</font><u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1"><link href="#here" underline="1" ucolor="blu' +
    'e">lines 3.14 page a un'#194#173'be'#194#173'liev'#194#173'able li' +
    'nes &amp;</link> to</u> '#10'}'#10'}'#10'p|fontSize=10;leading=12.' +
    '0;textTransform=capitalize||splitting caf'#195#169' paper jumps '#226 +
    #130#172'5 lazy '#226#130#172'5'#10'}'#10'p|fontSize=10;leading=12.' +
    '0;fontName=Helvetica||brown justification, the an lazy <font color' +
    '="#336699" size="14">paper brown fox page document it</font> no'#194 +
    #160'break paragraph<seq id="x"/> <b><i>Typography jumps</i> docume' +
    'nt</b> '#10'}'#10'list|bulletType=a;leftIndent=25;start=8'#10'p|fo' +
    'ntSize=10;leading=12.0;bulletIndent=0;bulletAnchor=middle;leftInde' +
    'nt=20|'#226#128#162'|<font face="times">table is a lazy brown and ' +
    'hy'#194#173'phen'#194#173'ation</font> '#10'}'#10'p|fontSize=10;le' +
    'ading=12.0;keepWithNext=1||reportlab splitting is in na'#195#175'v' +
    'e WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=10;leading=12.0' +
    ';spaceAfter=9;keepWithNext=1||Quick a to of splitting caf'#195#169 +
    ' brown '#10'p|fontSize=15;leading=18.0;alignment=right;fontName=Co' +
    'urier;spaceBefore=5;autoLeading=max;textTransform=lowercase||<bull' +
    'et color="red" indent="3">a<b>b</b></bullet>&lt;tag&gt; page to no' +
    #194#160'break lines to<font color="green" size="-2">lines</font> j' +
    'ustification, of jumps Quick letters no'#194#160'break un'#194#173 +
    'be'#194#173'liev'#194#173'able<a name="here"/> <b><font color="nav' +
    'y" size="0.2in">is hy'#194#173'phen'#194#173'ation</font> it</b><s' +
    'uper><sub rise="3" size="70%">brown brown fox over in to caf'#195#169 +
    '</sub> na'#195#175've</super>document justification, '#226#130#172 +
    '5 un'#194#173'be'#194#173'liev'#194#173'able internationalisation ' +
    'anthe jumpswords caf'#195#169' the jumps splitting table splitting' +
    ' page <i>brown '#226#130#172'5 the a '#226#130#172'5 caf'#195#169' ' +
    'in lines</i> <font color="blue" size="7"><i>lines splitting caf'#195 +
    #169' justification, in</i> na'#195#175've</font><sub rise="3" size' +
    '="70%"><b>paragraph document caf'#195#169' hy'#194#173'phen'#194#173 +
    'ation in</b> the</sub><b>'#226#130#172'5</b><u>jumps dog. of caf'#195 +
    #169' paragraph it no'#194#160'break in</u> '#10'nf|f1'#10'anchor|s' +
    'pot'#10'p|fontSize=8;leading=9.6;alignment=left;fontName=Courier;r' +
    'ightIndent=15;firstLineIndent=12;spaceAfter=9;allowWidows=0;justif' +
    'yBreaks=1||splitting document paper lazy &lt;tag&gt; paragraph pag' +
    'e a an lines a paper the dog. table is document paragraph the '#226 +
    #130#172'5 &lt;tag&gt; Typography 3.14 no'#194#160'break 3.14 the t' +
    'o no'#194#160'break table reportlab';
    Sum: 'bc729e38df3c4186dca61105536b0a85'),
    (Name: 'story26'; Spec:
    'doc|300|300|72,72,72,72|0'#10'cond|100'#10'p|fontSize=10;leading=1' +
    '2.0;alignment=right;firstLineIndent=-8||<i>dog. over paragraph un'#194 +
    #173'be'#194#173'liev'#194#173'able to splitting</i> '#10'kt'#10'an' +
    'chor|spot'#10'}'#10'kt'#10'p|fontSize=10;leading=12.0;alignment=ce' +
    'nter;leftIndent=25;firstLineIndent=-8;spaceShrinkage=0;underlineOf' +
    'fset=-1||brown paragraph brown justification,<img src="pygold.png"' +
    '/> '#10'anchor|spot'#10'}'#10'list|bulletType=i;leftIndent=18;bull' +
    'etColor=#336699;start=7'#10'p|fontSize=10;leading=12.0;alignment=j' +
    'ustify||<font face="times"><u color="navy" width="0.1*F" offset="-' +
    '0.2*f" kind="double" gap="1">splitting the caf'#195#169'</u> in</f' +
    'ont> Typography 3.14 un'#194#173'be'#194#173'liev'#194#173'able in' +
    ' table internationalisation brownthe no'#194#160'breakwords caf'#195 +
    #169' &amp; Typography<a name="here"/> '#10'list|bulletType=i;leftI' +
    'ndent=25;start=11;bulletFormat=%s)'#10'p|fontSize=8;leading=9.6;al' +
    'ignment=center||<para align="right" fg="blue" size="9" lindent="+5' +
    '">in table brown</para>'#10'item||'#10'p|fontSize=12;leading=14.39' +
    '9999999999999;leftIndent=10||na'#195#175've lazy to lazy justifica' +
    'tion, abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghij paragraph'#10'p|fontSize=10;leading' +
    '=12.0;justifyLastLine=3;linkUnderline=1||an an splitting paragraph' +
    ' reportlab it'#10'}'#10'item||'#10'p|fontSize=8;leading=9.6;spaceA' +
    'fter=6;linkUnderline=1||document no'#194#160'break document 3.14 t' +
    'he reportlab WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=8;le' +
    'ading=9.6;strikeWidth=1;strikeOffset=2;strikeGap=2||dog. caf'#195#169 +
    ' is words lazy WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW is'#10'}'#10'list' +
    '|bulletType=A;leftIndent=25;start=1;bulletFormat=%s.'#10'p|fontSiz' +
    'e=15;leading=18.0;fontName=Helvetica||hy'#194#173'phen'#194#173'at' +
    'ion words in un'#194#173'be'#194#173'liev'#194#173'able and splitt' +
    'ing '#226#130#172'5 reportlab &lt;tag&gt; lines internationalisati' +
    'on document to &amp; is'#10'item||bulletType=A;leftIndent=30'#10'p' +
    '|fontSize=10;leading=12.0;alignment=right;fontName=Times-Roman;spa' +
    'ceBefore=12;bulletIndent=0;bulletAnchor=start;leftIndent=20|-|<lin' +
    'k href="#here" underline="1" ucolor="rgb(10,200,30)"><span backCol' +
    'or="red">internationalisation page a a paragraph reportlab 3.14 '#226 +
    #130#172'5</span> lines</link> '#10'}'#10'}'#10'}'#10'list|bulletTy' +
    'pe=I;leftIndent=18;bulletColor=green;bulletFormat=%s)'#10'p|fontSi' +
    'ze=10;leading=12.0;fontName=Helvetica-Bold||brown words lines xxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx splitting' +
    ' &lt;tag&gt; brown lazy and &lt;tag&gt; caf'#195#169' an is brown ' +
    'a dog.'#10'p|fontSize=15;leading=18.0;rightIndent=10;borderColor=b' +
    'lue;borderWidth=1.5;justifyBreaks=1||internationalisation caf'#195 +
    #169' Typography '#226#130#172'5 no'#194#160'break to the &amp; '#10 +
    'p|fontSize=10;leading=12.0;borderPadding=3;underlineColor=rgb(10,2' +
    '00,30);strikeColor=red;bulletIndent=0;bulletAnchor=end;leftIndent=' +
    '20|-|paragraph fox brown words'#10'item||'#10'p|fontSize=8;leading' +
    '=9.6||no'#194#160'break justification, it WWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWW &amp; is a'#10'p|fontSize=8;leading=9.6;fontName=Helveti' +
    'ca-Bold;textColor=navy;underlineColor=red;strikeColor=red||<span b' +
    'ackColor="red"><strong><em>internationalisation dog. &amp; fox</em' +
    '></strong> document</span> fox jumps '#226#130#172'5'#10'}'#10'}'#10 +
    'p|fontSize=12;leading=14.399999999999999;spaceAfter=6;allowWidows=' +
    '0||document un'#194#173'be'#194#173'liev'#194#173'able no'#194#160 +
    'break document reportlab no'#194#160'break table table paper &lt;t' +
    'ag&gt; the splitting un'#194#173'be'#194#173'liev'#194#173'able a ' +
    'over'#10'p|fontSize=10;leading=12.0;alignment=justify;backColor=rg' +
    'b(10,200,30);splitLongWords=0||page splitting no'#194#160'break '#226 +
    #130#172'5 &amp; table document '#10'}'#10'img|300|200|percentage|L' +
    'EFT'#10'kif|100|60|truncate'#10'anchor|spot'#10'}';
    Sum: '94724a9196c8d575452b85921173510d'),
    (Name: 'story27'; Spec:
    'doc|220|500|20,30,10,25|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'list|bulletType=I' +
    ';leftIndent=18;start=10'#10'list|bulletType=a;leftIndent=25;bullet' +
    'Color=#336699;start=6;bulletFormat=%s);bulletDedent=12'#10'item||'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;fontName=Times-Roman|' +
    '|internationalisation of and abcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij it and parag' +
    'raph'#10'p|fontSize=10;leading=12.0;spaceAfter=6||Typography &lt;t' +
    'ag&gt; brown '#226#130#172'5 &amp; and na'#195#175've of over just' +
    'ification, jumps '#10'}'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;borderColor=red;borderWidth=1;borderRadius=3;allowOrphans=1||<n' +
    'obr>hy'#194#173'phen'#194#173'ation splitting na'#195#175've</nobr' +
    '> reportlab lines table caf'#195#169' 3.14 <i>table &amp; of in no' +
    #194#160'break letters 3.14 brown</i> '#10'p|fontSize=8;leading=9.6' +
    ';textColor=green||words abcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghij and international' +
    'isation'#10'list|bulletType=i;leftIndent=18;bulletAlign=left'#10'p' +
    '|fontSize=10;leading=12.0;fontName=Times-Roman;borderColor=red;bor' +
    'derWidth=1;borderRadius=3||<para align="right" fg="blue" size="9" ' +
    'lindent="+5">jumps fox Typography</para>'#10'}'#10'}'#10'}'#10'img' +
    '|30|20|direct|RIGHT'#10'pre|fontSize=15;leading=18.0|line 0~  line' +
    ' 1~    line 2~      line 3~        line 4~          line 5'#10'lis' +
    't|bulletType=I;leftIndent=18;bulletFormat=%s);spaceBefore=6;spaceA' +
    'fter=8'#10'p|fontSize=10;leading=12.0;alignment=center||lines lazy' +
    ' is splitting lines page a Quick '#10'list|bulletType=a;leftIndent' +
    '=18'#10'item||bulletType=a;leftIndent=30'#10'p|fontSize=8;leading=' +
    '9.6;alignment=justify;firstLineIndent=-8;borderColor=red;borderWid' +
    'th=1;borderRadius=3||<para align="right" fg="blue" size="9" linden' +
    't="+5">na'#195#175've no'#194#160'break &lt;tag&gt; '#226#130#172'5' +
    ' brown splitting lines<unichar code="0x20ac"/> </para>'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=justify;spaceAfter=9;allowOrphans=1|' +
    '|document paragraph in over it and'#10'}'#10'p|fontSize=15;leading' +
    '=18.0;justifyLastLine=3||<para align="right" fg="blue" size="9" li' +
    'ndent="+5">document dog. caf'#195#169' splitting caf'#195#169' wor' +
    'ds splitting and it of of na'#195#175've Quick splitting un'#194#173 +
    'be'#194#173'liev'#194#173'able</para>'#10'}'#10'list|bulletType=1;' +
    'leftIndent=18;bulletDir=rtl;rightIndent=20'#10'p|fontSize=15;leadi' +
    'ng=18.0;alignment=left;firstLineIndent=12||document justification,' +
    ' lazy is is'#10'p|fontSize=10;leading=12.0||<strike>'#226#130#172'5' +
    ' lazy</strike> lazy over over fox letters a <strong><em>3.14 table' +
    ' over document internationalisation in over</em></strong> '#10'p|f' +
    'ontSize=12;leading=14.399999999999999||internationalisation na'#195 +
    #175've in abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghij dog. a document page internatio' +
    'nalisation a paper na'#195#175've page is is fox'#10'item|7|'#10'p' +
    '|fontSize=10;leading=12.0;spaceAfter=6;borderColor=blue;borderWidt' +
    'h=1.5;linkUnderline=1||na'#195#175've letters lines Quick and brow' +
    'n'#10'p|fontSize=15;leading=18.0;fontName=Helvetica-Bold;allowWido' +
    'ws=0||<para align="right" fg="blue" size="9" lindent="+5">brown in' +
    ' brown Typography internationalisation abcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij wo' +
    'rds</para>'#10'}'#10'p|fontSize=10;leading=12.0||splitting letters' +
    ' document lazy<link href="#here" underline="1" ucolor="rgb(10,200,' +
    '30)"><font face="times">an internationalisation dog. reportlab pag' +
    'e</font> Quick</link> <font face="Courier">and na'#195#175've in a' +
    'n</font>letters a the page is hy'#194#173'phen'#194#173'ation na'#195 +
    #175've '#10'}'#10'p|fontSize=10;leading=12.0||and in na'#195#175'v' +
    'e to a it '#226#130#172'5 '#10'}'#10'pbne|one'#10'p|fontSize=10;le' +
    'ading=12.0;alignment=justify;fontName=Times-Roman;spaceAfter=9;all' +
    'owOrphans=1||hy'#194#173'phen'#194#173'ation caf'#195#169' fox jum' +
    'ps xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10 +
    'p|fontSize=10;leading=12.0;alignment=center;borderColor=red;border' +
    'Width=1.5;borderColor=red;borderWidth=1;borderRadius=3;strikeWidth' +
    '=1;strikeOffset=2;strikeGap=2;linkUnderline=1||<u>fox is '#226#130 +
    #172'5</u> hy'#194#173'phen'#194#173'ation<img src="pygold.png" wid' +
    'th="20" height="15" valign="text-bottom"/> words dog. '#226#130#172 +
    '5 paper justification, an justification, &lt;tag&gt;<seq id="x"/> ' +
    'internationalisation document in is it reportlab 3.14paper paragra' +
    'ph and brown &amp; justification, document fox<img src="pygold.png' +
    '" width="20" height="15" valign="super"/> <font face="Symbol">un'#194 +
    #173'be'#194#173'liev'#194#173'able paper table</font> <super>'#226 +
    #130#172'5 to it</super><i><a href="mailto:a@example.com" color="bl' +
    'ue">lines paragraph it lazy lines the the caf'#195#169'</a> dog.</' +
    'i> <sub rise="3" size="70%">lines in</sub>internationalisation na'#195 +
    #175've splitting splitting table<u><i>fox page justification,</i> ' +
    'justification,</u> <nobr>a the reportlab and is</nobr> <i>na'#195#175 +
    've page dog. brown '#226#130#172'5 lines dog.</i> ';
    Sum: '9b4795876f66c5d8d7c8f90deaf93f8d'),
    (Name: 'story28'; Spec:
    'doc|400|250|72,72,72,72|0'#10'indent|15|10'#10'p|fontSize=8;leadin' +
    'g=9.6;alignment=right;spaceBefore=5;strikeWidth=1;strikeOffset=2;s' +
    'trikeGap=2||Quick Quick paper it justification, <link href="#here"' +
    ' underline="1" ucolor="rgb(10,200,30)"><sub rise="3" size="70%">pa' +
    'ge</sub> lazy</link> <span backColor="green"><span backColor="gree' +
    'n">to paragraph 3.14</span> over</span> Quick brown &amp; brown an' +
    ' of <sub rise="3" size="70%"><u>paper document splitting and</u> '#226 +
    #130#172'5</sub> <sub rise="3" size="70%"><nobr>the '#226#130#172'5' +
    ' hy'#194#173'phen'#194#173'ation lazy</nobr> &amp;</sub><span back' +
    'Color="blue">no'#194#160'break of document and</span> <b>table pag' +
    'e table an paragraph jumps jumps</b> '#10'indent|-15|-10'#10'p|fon' +
    'tSize=15;leading=18.0;alignment=justify;leftIndent=25;strikeWidth=' +
    '1;strikeOffset=2;strikeGap=2||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW do' +
    'cument'#10'kif|0|120|overflow'#10'sp|0|5'#10'p|fontSize=12;leading' +
    '=14.399999999999999;alignment=right;spaceBefore=12;autoLeading=min' +
    ';borderPadding=3;spaceShrinkage=0.1||<para align="right" fg="blue"' +
    ' size="9" lindent="+5">Typography paragraph Typography a <strong><' +
    'em>words Quick internationalisation internationalisation</em></str' +
    'ong> fox document of splitting caf'#195#169' document splitting na' +
    #195#175've internationalisation and page page brown and internatio' +
    'nalisation <link href="#here" underline="1" ucolor="blue">dog. &am' +
    'p; no'#194#160'break letters no'#194#160'break paragraph page</lin' +
    'k> </para>'#10'}'#10'img|||direct|CENTER';
    Sum: '8fae268a0ed9659296394f259338d154'),
    (Name: 'story29'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'rule|80%|2.5|navy|' +
    'CENTER'#10'p|fontSize=10;leading=12.0;pageBreakBefore=1||<bullet c' +
    'olor="red" indent="3">a<b>b</b></bullet><b>&lt;tag&gt; reportlab l' +
    'ines to over to a</b> '#10'img|300|200|percentage|CENTER';
    Sum: '019264eca6db081996fc3d87163a906b'),
    (Name: 'story30'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'rule|80%|2.5|na' +
    'vy|CENTER'#10'sp|0|12'#10'p|fontSize=8;leading=9.6;alignment=justi' +
    'fy;fontName=Helvetica-Bold||it document letters a jumps caf'#195#169 +
    ' an hy'#194#173'phen'#194#173'ation lazy jumps an 3.14 over '#226#130 +
    #172'5 Quick '#226#130#172'5 the Typography '#226#130#172'5 Typogra' +
    'phy dog. the and un'#194#173'be'#194#173'liev'#194#173'able dog. o' +
    'f &amp; page letters '#226#130#172'5 a abcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij la' +
    'zy paragraph brown reportlab it over no'#194#160'break lines paper' +
    ' page &lt;tag&gt; page is justification, justification, and paper ' +
    'letters to 3.14 jumps internationalisation no'#194#160'break Typog' +
    'raphy of the hy'#194#173'phen'#194#173'ation Typography paper';
    Sum: 'db6ed153fd2c70746b49cbc4daf98e01'),
    (Name: 'story31'; Spec:
    'doc|220|500|20,30,10,25|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'nf|f1'#10'rule|80' +
    '%|1|green|CENTER'#10'pre|fontSize=15;leading=18.0;alignment=left|l' +
    'ine 0~  line 1'#10'pre|fontSize=10;leading=12.0|line 0~  line 1~  ' +
    '  line 2~      line 3~        line 4~          line 5~            ' +
    'line 6'#10'p|fontSize=10;leading=12.0;alignment=justify;spaceAfter' +
    '=9;textColor=rgb(10,200,30);allowWidows=0||lazy '#10'p|fontSize=10' +
    ';leading=12.0;fontName=Helvetica||lazy it <link href="#here" under' +
    'line="1" ucolor="#336699">reportlab &lt;tag&gt; justification,</li' +
    'nk> document na'#195#175've <b>no'#194#160'break na'#195#175've '#226 +
    #130#172'5 '#226#130#172'5 in</b> '#10'p|fontSize=12;leading=14.399' +
    '999999999999;alignment=right;fontName=Times-Roman;leftIndent=10;sp' +
    'aceBefore=12;underlineWidth=2||fox justification, lazy justificati' +
    'on, paper fox a<unichar name="greek small letter alpha"/> <u>an ju' +
    'mps reportlab lines splitting no'#194#160'break and page</u> ';
    Sum: 'c34fa578e736b1bb6654dff40b95ad3d'),
    (Name: 'story32'; Spec:
    'doc|300|300|72,72,72,72|0'#10'kif|150|0|overflow'#10'sp|0|12'#10'}' +
    #10'img|||direct|LEFT'#10'img|40|40|proportional|RIGHT'#10'kt'#10'p' +
    '|fontSize=10;leading=12.0;spaceAfter=6;borderPadding=3||internatio' +
    'nalisation lazy un'#194#173'be'#194#173'liev'#194#173'able paragra' +
    'ph Quick un'#194#173'be'#194#173'liev'#194#173'able dog. lazy &amp' +
    '; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx an ' +
    'paper letters caf'#195#169' caf'#195#169' is an lines no'#194#160'b' +
    'reak internationalisation internationalisation document internatio' +
    'nalisation brown '#226#130#172'5 no'#194#160'break internationalis' +
    'ation page reportlab &amp; justification,'#10'p|fontSize=8;leading' +
    '=9.6;alignment=justify;autoLeading=off;underlineColor=rgb(10,200,3' +
    '0);strikeColor=red;strikeWidth=1;strikeOffset=2;strikeGap=2||WWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWW no'#194#160'break'#10'p|fontSize=8;le' +
    'ading=9.6;autoLeading=max;borderColor=red;borderWidth=1;borderRadi' +
    'us=3;splitLongWords=0||paper of justification, theparagraph '#226#130 +
    #172'5 paragraph un'#194#173'be'#194#173'liev'#194#173'able 3.14 '#226 +
    #130#172'5 justification,<i><nobr>and a &lt;tag&gt;</nobr> caf'#195 +
    #169'</i> '#10'}';
    Sum: 'ca452d1455ca42ebc26f01c1d1324b40'),
    (Name: 'story33'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;l' +
    'eading=12.0;fontName=Helvetica;firstLineIndent=12;spaceBefore=5;te' +
    'xtTransform=lowercase;strikeWidth=1;strikeOffset=2;strikeGap=2||<b' +
    '>lazy letters document</b> &amp; of page words<img src="pygold.png' +
    '"/><link href="#here" underline="1" ucolor="green">internationalis' +
    'ation &amp; over words over</link> a hy'#194#173'phen'#194#173'ati' +
    'on caf'#195#169' document lazy &lt;tag&gt; 3.14Typography un'#194#173 +
    'be'#194#173'liev'#194#173'able<greek>abc</greek> dog. paragraph ta' +
    'ble 3.14 Typography to an lines<font face="Symbol">na'#195#175've ' +
    'no'#194#160'break the table fox page</font> page jumps lines<a nam' +
    'e="here"/><super>words the hy'#194#173'phen'#194#173'ation</super>' +
    'document jumps a lazy of brown hy'#194#173'phen'#194#173'ation in ' +
    'of page table and &amp; lines Quick no'#194#160'break dog. brown '#226 +
    #130#172'5 page brown un'#194#173'be'#194#173'liev'#194#173'able<im' +
    'g src="pygold.png"/>'#10'sp|0|12'#10'kt'#10'pre|fontSize=10;leadin' +
    'g=12.0;autoLeading=off;borderPadding=1 2 3 4|line 0'#10'p|fontSize' +
    '=10;leading=12.0;alignment=center;underlineOffset=-1||Quick no'#194 +
    #160'break <u color="#336699" width="0.1*F" offset="-0.2*f" kind="d' +
    'ouble" gap="1"><b>jumps justification, paper 3.14 Typography na'#195 +
    #175've justification,</b> &amp;</u>it caf'#195#169' words it lazy ' +
    'reportlab<u color="blue" width="0.1*F" offset="-0.2*f" kind="doubl' +
    'e" gap="1">an hy'#194#173'phen'#194#173'ation justification, table' +
    ' words the reportlab lines</u> <font face="times">internationalisa' +
    'tion hy'#194#173'phen'#194#173'ation the page</font> it un'#194#173 +
    'be'#194#173'liev'#194#173'able<super>Typography reportlab jumps &l' +
    't;tag&gt; of internationalisation</super>to no'#194#160'break pape' +
    'r splitting letters table paper<img src="pygold.png" width="10%" h' +
    'eight="50%"/><strong><em>&amp; paragraph</em></strong> splitting &' +
    'amp; caf'#195#169' table jumps fox internationalisation <a href="d' +
    'ocument:here" color="red">splitting dog. an lines in paragraph jus' +
    'tification, lazy</a><u color="red" width="0.1*F" offset="-0.2*f" k' +
    'ind="double" gap="1">caf'#195#169' lines '#226#130#172'5 is</u> '#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;fontName=Helvetica;sp' +
    'aceAfter=6;allowOrphans=1;strikeWidth=1;strikeOffset=2;strikeGap=2' +
    ';bulletIndent=4;bulletAnchor=middle;leftIndent=20|12.5|<strike>no'#194 +
    #160'break fox it</strike> fox over splitting a splitting over and ' +
    'caf'#195#169' <super>fox words an un'#194#173'be'#194#173'liev'#194 +
    #173'able paper a 3.14 splitting</super> <b>&lt;tag&gt; words dog. ' +
    'fox &amp;</b>jumps words lines fox no'#194#160'break 3.14 justific' +
    'ation, '#10'}'#10'kt'#10'anchor|spot'#10'}'#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=right;rightIndent=10;textColor=green||document W' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW';
    Sum: '6d5609285566acd23b794ac7634bfeaa'),
    (Name: 'story34'; Spec:
    'doc|300|300|40,40,30,30|1'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'pb|'#10'list|bu' +
    'lletType=I;leftIndent=18;start=3;bulletFormat=%s.'#10'list|bulletT' +
    'ype=a;leftIndent=25;bulletColor=navy;start=9'#10'p|fontSize=8;lead' +
    'ing=9.6;spaceBefore=12;backColor=blue||page brown Typography docum' +
    'ent reportlab na'#195#175've words<img src="pygold.png"/> letters ' +
    'na'#195#175've na'#195#175've in Typography un'#194#173'be'#194#173 +
    'liev'#194#173'able Quick in<seq/>'#10'p|fontSize=8;leading=9.6||<p' +
    'ara align="right" fg="blue" size="9" lindent="+5">Typography split' +
    'ting it<onDraw name="dot" label="ab"/> <u color="navy" width="0.1*' +
    'F" offset="-0.2*f" kind="double" gap="1">no'#194#160'break of fox ' +
    '&amp; paper page na'#195#175've the</u> paper words reportlab &lt;' +
    'tag&gt; caf'#195#169' table </para>'#10'item|7|'#10'p|fontSize=10;' +
    'leading=12.0||<para align="right" fg="blue" size="9" lindent="+5">' +
    'Typography Quick reportlab paragraph splitting of</para>'#10'p|fon' +
    'tSize=10;leading=12.0;spaceBefore=12;allowOrphans=1||no'#194#160'b' +
    'reak internationalisation page un'#194#173'be'#194#173'liev'#194#173 +
    'able un'#194#173'be'#194#173'liev'#194#173'able lazy'#10'}'#10'p|f' +
    'ontSize=10;leading=12.0;underlineOffset=-1||Quick of in the '#226#130 +
    #172'5 '#10'item||'#10'p|fontSize=12;leading=14.399999999999999||<s' +
    'pan backColor="#336699"><b>table</b> lazy</span><b><strike>no'#194 +
    #160'break over page 3.14 over page</strike> a</b> '#10'p|fontSize=' +
    '10;leading=12.0||jumps&amp; the lines na'#195#175've of the<img sr' +
    'c="pygold.png" width="20" height="15" valign="baseline"/>'#10'}'#10 +
    '}'#10'list|bulletType=1;leftIndent=18;bulletFormat=%s.'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=justify;fontName=Times-Roman;spaceAf' +
    'ter=9||<bullet color="red" indent="3">a<b>b</b></bullet>splitting ' +
    'over caf'#195#169' in an lazy it&alpha;&nbsp;&#65;&#x42;&nosuch; '#10 +
    'p|fontSize=8;leading=9.6;fontName=Helvetica-Bold;autoLeading=min;b' +
    'orderColor=red;borderWidth=1;borderRadius=3||and to lazy and fox l' +
    'etters lines <i>3.14</i><b>table</b> page over to<b>document</b> l' +
    'etters it table<br/> '#10'p|fontSize=10;leading=12.0;firstLineInde' +
    'nt=12||no'#194#160'break the page document fox lines 3.14 <u color' +
    '="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><fo' +
    'nt face="Symbol">of words 3.14 lines '#226#130#172'5 brown</font> ' +
    'of</u> <i>table 3.14</i> '#10'item|7|bulletType=1;leftIndent=30'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=justify;leftInd' +
    'ent=25;spaceShrinkage=0.1||a words '#226#130#172'5 dog. an &amp;'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=justify;underli' +
    'neOffset=-0.3*L;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|' +
    'the lines 3.14 lazy of letters'#10'}'#10'}'#10'list|bulletType=I;l' +
    'eftIndent=18;bulletColor=navy;start=6;bulletFormat=%s)'#10'list|bu' +
    'lletType=A;leftIndent=18;bulletAlign=numeric'#10'item||'#10'p|font' +
    'Size=10;leading=12.0;fontName=Courier;spaceAfter=9;spaceShrinkage=' +
    '0||a 3.14 &amp; a jumps WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW hy'#194#173 +
    'phen'#194#173'ation'#10'p|fontSize=8;leading=9.6;spaceBefore=5||WW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW lines it and paper document it'#10 +
    '}'#10'item||bulletType=A;leftIndent=30'#10'p|fontSize=10;leading=1' +
    '2.0;spaceShrinkage=0||it 3.14 brown <u color="blue" width="0.1*F" ' +
    'offset="-0.2*f" kind="double" gap="1"><nobr>jumps a paper caf'#195 +
    #169' words</nobr> dog.</u> '#10'}'#10'item||bulletType=A;leftInden' +
    't=30'#10'p|fontSize=8;leading=9.6;rightIndent=15;bulletIndent=0;bu' +
    'lletAnchor=start;leftIndent=20|-|to letters page is is over'#10'p|' +
    'fontSize=10;leading=12.0;allowOrphans=1||<para align="right" fg="b' +
    'lue" size="9" lindent="+5"><a href="#here" color="red"><super>hy'#194 +
    #173'phen'#194#173'ation and</super> in</a> <i><link href="#here" u' +
    'nderline="1" ucolor="#336699">to brown justification, brown brown ' +
    'na'#195#175've is</link> na'#195#175've</i></para>'#10'}'#10'p|fon' +
    'tSize=15;leading=18.0;fontName=Helvetica||<strong><em>un'#194#173'b' +
    'e'#194#173'liev'#194#173'able 3.14</em></strong> <span backColor="' +
    'navy">un'#194#173'be'#194#173'liev'#194#173'able un'#194#173'be'#194 +
    #173'liev'#194#173'able</span> '#10'p|fontSize=15;leading=18.0;font' +
    'Name=Helvetica||<para align="right" fg="blue" size="9" lindent="+5' +
    '"><nobr>hy'#194#173'phen'#194#173'ation to</nobr> justification, j' +
    'ustification, is caf'#195#169' an no'#194#160'break paper no'#194#160 +
    'break </para>'#10'}'#10'item||'#10'p|fontSize=8;leading=9.6||<span' +
    ' backColor="green">and</span>brown justification, reportlab lines ' +
    'page letters 3.14 3.14 words internationalisation jumps'#10'p|font' +
    'Size=10;leading=12.0;spaceBefore=12||is &lt;tag&gt; document 3.14 ' +
    '&amp; '#226#130#172'5'#10'}'#10'p|fontSize=10;leading=12.0;underli' +
    'neWidth=2||<u color="#336699" width="0.1*F" offset="-0.2*f" kind="' +
    'double" gap="1">un'#194#173'be'#194#173'liev'#194#173'able</u> <su' +
    'b rise="3" size="70%">paper &amp; brown dog. lines to</sub> brown ' +
    'is Quick no'#194#160'break over Typography anreportlab is paragrap' +
    'h paragraph '#10'item||bulletType=I;leftIndent=30'#10'p|fontSize=1' +
    '0;leading=12.0||Typography it page an 3.14 letters internationalis' +
    'ation<a name="here"/> '#10'p|fontSize=10;leading=12.0;textColor=bl' +
    'ue||jumps letters na'#195#175'veinternationalisation document to c' +
    'af'#195#169' '#10'}'#10'p|fontSize=15;leading=18.0;rightIndent=15;' +
    'borderColor=red;borderWidth=1;borderRadius=3||caf'#195#169' fox<u>' +
    'table '#226#130#172'5 3.14</u> internationalisation splitting inte' +
    'rnationalisation hy'#194#173'phen'#194#173'ation hy'#194#173'phen'#194 +
    #173'ation internationalisation<unichar name="greek small letter al' +
    'pha"/> document un'#194#173'be'#194#173'liev'#194#173'able un'#194 +
    #173'be'#194#173'liev'#194#173'able over '#10'}'#10'item|7|bulletTy' +
    'pe=I;leftIndent=30'#10'p|fontSize=12;leading=14.399999999999999;al' +
    'ignment=center;firstLineIndent=12;spaceAfter=9;borderPadding=2 5||' +
    '<link href="#here" underline="1" ucolor="red">3.14 to the the fox ' +
    'reportlab</link> '#10'p|fontSize=8;leading=9.6;allowWidows=0||<fon' +
    't color="blue" size="14">un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e of over page Typography paper is</font> '#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;alignment=center||to document Typography pag' +
    'e lines paragraph'#10'}'#10'}'#10'kif|100|0|shrink'#10'p|fontSize=' +
    '15;leading=18.0;alignment=right;firstLineIndent=12;spaceAfter=6;bo' +
    'rderPadding=3||letters jumps Quick justification, table'#10'}'#10'p' +
    '|fontSize=10;leading=12.0;alignment=right;spaceAfter=6;textTransfo' +
    'rm=lowercase;endDots= .;underlineWidth=0.05*F||<strike><u>an an ju' +
    'stification,</u> of</strike> '#10'kif|100|60|error'#10'img|||direc' +
    't|CENTER'#10'p|fontSize=12;leading=14.399999999999999;rightIndent=' +
    '15;spaceBefore=12;spaceAfter=9;backColor=#336699||page'#10'}'#10'p' +
    '|fontSize=10;leading=12.0;alignment=left;firstLineIndent=-8;autoLe' +
    'ading=max;borderColor=red;borderWidth=1.5;allowWidows=0||splitting' +
    ' brown is in fox &lt;tag&gt; document justification, and and paper' +
    ' the an Typography Quick it lazy to an letters '#226#130#172'5 Qui' +
    'ck document lazy in caf'#195#169' words paper un'#194#173'be'#194#173 +
    'liev'#194#173'able of justification, jumps splitting letters page ' +
    'lines dog. 3.14 is Typography words jumps page the reportlab lines' +
    ' is and to of hy'#194#173'phen'#194#173'ation dog. 3.14 over lazy ' +
    'hy'#194#173'phen'#194#173'ation words paper paragraph un'#194#173'b' +
    'e'#194#173'liev'#194#173'able';
    Sum: 'e40181ef6e722e894905bfef4078f168'),
    (Name: 'story35'; Spec:
    'doc|400|250|20,30,10,25|0'#10'rule|80%|1|navy|LEFT'#10'pre|fontSiz' +
    'e=15;leading=18.0|line 0~  line 1'#10'pre|fontSize=10;leading=12.0' +
    ';autoLeading=max|line 0~  line 1~    line 2~      line 3~        l' +
    'ine 4';
    Sum: 'f2881e87f6e097dcba13fa8ffe1eff66'),
    (Name: 'story36'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=15;l' +
    'eading=18.0;spaceAfter=9;justifyBreaks=1||<strike>over a</strike> ' +
    'letters caf'#195#169' justification, paragraph'#10'indent|15|10'#10 +
    'p|fontSize=10;leading=12.0;justifyLastLine=3||<para align="right" ' +
    'fg="blue" size="9" lindent="+5">jumps paper the &lt;tag&gt; Typogr' +
    'aphy &lt;tag&gt; reportlab Quick table un'#194#173'be'#194#173'lie' +
    'v'#194#173'able splitting splitting page to 3.14 paragraph documen' +
    't &amp; and internationalisation justification, lazy jumps interna' +
    'tionalisation it to is internationalisation in in Typography lines' +
    ' &amp; it Typography an document justification, in and and na'#195 +
    #175've na'#195#175've &amp; it internationalisation lines the to l' +
    'ines caf'#195#169' 3.14 a page no'#194#160'break Quick over justif' +
    'ication, an na'#195#175've</para>'#10'indent|-15|-10'#10'rule|50|2' +
    '.5|red|CENTER'#10'p|fontSize=10;leading=12.0;autoLeading=max;allow' +
    'Widows=0||<i>in splitting</i> <u><a href="mailto:a@example.com" co' +
    'lor="blue">fox is internationalisation lazy</a> splitting</u>'#226 +
    #130#172'5 un'#194#173'be'#194#173'liev'#194#173'able in<seq/> to <' +
    'sub rise="3" size="70%">fox caf'#195#169' Typography</sub>jumps 3.' +
    '14 and to hy'#194#173'phen'#194#173'ation <i>in words</i> <strong>' +
    '<em><i>internationalisation brown 3.14 in un'#194#173'be'#194#173'l' +
    'iev'#194#173'able</i> caf'#195#169'</em></strong> <nobr>reportlab ' +
    'letters dog. jumps</nobr> <font color="blue" size="0.2in">internat' +
    'ionalisation is a no'#194#160'break internationalisation</font> sp' +
    'litting a table&alpha;&nbsp;&#65;&#x42;&nosuch; un'#194#173'be'#194 +
    #173'liev'#194#173'able &lt;tag&gt; lazy &lt;tag&gt; un'#194#173'be' +
    #194#173'liev'#194#173'able it caf'#195#169' paper hy'#194#173'phen' +
    #194#173'ation the of it lines caf'#195#169' <font face="Symbol">ca' +
    'f'#195#169' un'#194#173'be'#194#173'liev'#194#173'able un'#194#173 +
    'be'#194#173'liev'#194#173'able dog. dog. paper</font>splitting the' +
    '<br/> <b>and</b> ';
    Sum: 'eea728cd1e5489916853fb848f3723af'),
    (Name: 'story37'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;firstLineIndent=12;spaceBefore=5||a fox 3.14 &amp; xxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx reportlab Q' +
    'uick in brown internationalisation document it &lt;tag&gt;'#10'p|f' +
    'ontSize=8;leading=9.6;alignment=left;fontName=Helvetica;textColor=' +
    'navy;borderColor=#336699;borderWidth=1.5;allowWidows=0;spaceShrink' +
    'age=0.1;underlineWidth=2;linkUnderline=1||<sub rise="3" size="70%"' +
    '>an</sub><strike><i>table lazy jumps lines table an internationali' +
    'sation</i> page</strike>no'#194#160'break to of un'#194#173'be'#194 +
    #173'liev'#194#173'able &amp; un'#194#173'be'#194#173'liev'#194#173 +
    'able 3.14 '#10'anchor|spot'#10'p|fontSize=10;leading=12.0;alignmen' +
    't=justify;spaceAfter=9;borderColor=red;borderWidth=1;borderRadius=' +
    '3;allowWidows=0;linkUnderline=1||no'#194#160'break a an lines just' +
    'ification, splitting of<greek>abc</greek>the &lt;tag&gt; &amp; the' +
    ' over no'#194#160'break '#10'img|40|40|proportional|RIGHT';
    Sum: '85a6cea6e04121b98d177e1c4233be83'),
    (Name: 'story38'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;spaceBefore=12;spaceShrinkage=0.1||over'#10'anchor|spot'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=center;fontName' +
    '=Times-Roman;spaceBefore=5;spaceAfter=9;backColor=blue||un'#194#173 +
    'be'#194#173'liev'#194#173'able<img src="pygold.png"/> <i>splitting' +
    ' internationalisation splitting the a</i> over <sub rise="3" size=' +
    '"70%">reportlab jumps table table to in</sub> <i><strike>words doc' +
    'ument of letters justification, an 3.14 the</strike> international' +
    'isation</i><font face="Courier">table lines Quick justification, a' +
    '</font>internationalisation caf'#195#169'<unichar name="greek smal' +
    'l letter alpha"/> <a href="pdf:other.pdf" color="blue">&amp; fox t' +
    'able reportlab over and &lt;tag&gt; to</a>'#10'kif|150|60|shrink'#10 +
    'anchor|spot'#10'p|fontSize=10;leading=12.0;alignment=justify;fontN' +
    'ame=Courier;leftIndent=25||na'#195#175've'#10'}'#10'p|fontSize=15;' +
    'leading=18.0;alignment=center;fontName=Courier;underlineWidth=0.05' +
    '*F||a it page no'#194#160'break in document no'#194#160'break abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij in 3.14 lines brown dog.'#10'list|bulletType=' +
    'a;leftIndent=25;bulletColor=rgb(10,200,30);bulletDedent=auto;bulle' +
    'tFontSize=8;bulletOffsetY=-2'#10'item||'#10'p|fontSize=12;leading=' +
    '14.399999999999999;rightIndent=10;firstLineIndent=12;textTransform' +
    '=none||<u>brown un'#194#173'be'#194#173'liev'#194#173'able in un'#194 +
    #173'be'#194#173'liev'#194#173'able</u>paragraph<seq id="x"/> <font' +
    ' face="times">and jumps &amp; &amp;</font> '#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;autoLeading=max||<para align="right" fg="bl' +
    'ue" size="9" lindent="+5"><i>justification,</i><span backColor="bl' +
    'ue">paragraph lazy hy'#194#173'phen'#194#173'ation &lt;tag&gt; is<' +
    '/span> </para>'#10'p|fontSize=10;leading=12.0;alignment=justify||<' +
    'bullet color="red" indent="3">a<b>b</b></bullet>the justification,' +
    ' jumps jumps internationalisation na'#195#175've brown<br/>'#10'}'#10 +
    'item||bulletType=a;leftIndent=30'#10'p|fontSize=15;leading=18.0;bu' +
    'lletIndent=0;bulletAnchor=end;leftIndent=20|12.5|3.14 brown andint' +
    'ernationalisation Quick over table '#10'p|fontSize=10;leading=12.0' +
    ';endDots=.||<span backColor="rgb(10,200,30)"><b>'#226#130#172'5</b' +
    '> an</span> <strike>an table 3.14 paper &lt;tag&gt;</strike> '#10'p' +
    '|fontSize=15;leading=18.0;spaceBefore=12;textColor=rgb(10,200,30)|' +
    '|hy'#194#173'phen'#194#173'ation hy'#194#173'phen'#194#173'ation o' +
    'f and un'#194#173'be'#194#173'liev'#194#173'able jumps splitting t' +
    'o'#10'}'#10'}'#10'p|fontSize=15;leading=18.0;alignment=right;fontN' +
    'ame=Times-Roman;rightIndent=15;spaceAfter=6||<b><nobr>and splittin' +
    'g lazy na'#195#175've Quick hy'#194#173'phen'#194#173'ation lines ' +
    'reportlab</nobr> splitting</b> &amp; <font color="#336699" size="-' +
    '2">splitting and lazy paragraph jumps over</font>';
    Sum: '98c789684dbdf06686ecbd9c2ef08541'),
    (Name: 'story39'; Spec:
    'doc|220|500|72,72,72,72|0'#10'kt'#10'p|fontSize=12;leading=14.3999' +
    '99999999999;alignment=justify;spaceBefore=12;borderColor=green;bor' +
    'derWidth=1.5||dog. page page Quick is over '#10'}'#10'p|fontSize=1' +
    '0;leading=12.0;allowOrphans=1;keepWithNext=1||paragraph lines to c' +
    'af'#195#169' page'#10'p|fontSize=12;leading=14.399999999999999;ali' +
    'gnment=right;spaceAfter=9;autoLeading=off;keepWithNext=1||letters ' +
    'words in letters over'#10'p|fontSize=10;leading=12.0;alignment=jus' +
    'tify;borderPadding=2 5||document hy'#194#173'phen'#194#173'ation l' +
    'ines '#226#130#172'5 page a '#10'kt'#10'p|fontSize=10;leading=12.0' +
    ';alignment=center;fontName=Helvetica;spaceBefore=12;textColor=blue' +
    '||hy'#194#173'phen'#194#173'ation no'#194#160'break an<a name="her' +
    'e"/> it jumps dog.<strike><font color="green" size="7">no'#194#160 +
    'break Typography 3.14</font> reportlab</strike><span backColor="na' +
    'vy">splitting reportlab 3.14 and in lazy no'#194#160'break na'#195 +
    #175've</span> over table to un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble <a href="https://example.com/a" color="blue"><super>caf'#195#169 +
    ' jumps over na'#195#175've hy'#194#173'phen'#194#173'ation un'#194 +
    #173'be'#194#173'liev'#194#173'able '#226#130#172'5 3.14</super> ta' +
    'ble</a> <u>it in internationalisation in dog.</u> '#10'img|40|40|p' +
    'roportional|RIGHT'#10'}'#10'anchor|spot'#10'p|fontSize=15;leading=' +
    '18.0;leftIndent=10;borderColor=red;borderWidth=1.5;textTransform=c' +
    'apitalize||<para align="right" fg="blue" size="9" lindent="+5">fox' +
    ' paper splitting abcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghij hy'#194#173'phen'#194#173 +
    'ation</para>'#10'p|fontSize=10;leading=12.0;alignment=justify;left' +
    'Indent=25;firstLineIndent=-8;justifyLastLine=3;underlineWidth=0.05' +
    '*F||<bullet color="red" indent="3">a<b>b</b></bullet>of a un'#194#173 +
    'be'#194#173'liev'#194#173'able fox reportlab lines table letters l' +
    'azy<seq id="x"/>is Typography jumps &amp; paragraph '#10'kt'#10'p|' +
    'fontSize=15;leading=18.0;alignment=justify;leftIndent=10;autoLeadi' +
    'ng=max;allowWidows=0;textTransform=capitalize||internationalisatio' +
    'n document '#10'}';
    Sum: '27db743f9c403ce2e56958edca3f3a9a'),
    (Name: 'story40'; Spec:
    'doc|220|500|72,72,72,72|0'#10'sp|0|12'#10'rule|100%|2.5|#336699|RI' +
    'GHT'#10'img|40|40|proportional|RIGHT'#10'pre|fontSize=10;leading=1' +
    '2.0;fontName=Helvetica-Bold|line 0~  line 1'#10'p|fontSize=15;lead' +
    'ing=18.0;alignment=right;leftIndent=10;spaceBefore=12;spaceAfter=6' +
    ';backColor=rgb(10,200,30);borderColor=rgb(10,200,30);borderWidth=1' +
    '.5||document 3.14 lines internationalisation WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW Quick and to hy'#194#173'phen'#194#173'ation internat' +
    'ionalisation in hy'#194#173'phen'#194#173'ation un'#194#173'be'#194 +
    #173'liev'#194#173'able splitting fox brown na'#195#175've it na'#195 +
    #175've an table un'#194#173'be'#194#173'liev'#194#173'able reportl' +
    'ab fox words &lt;tag&gt; page a paper words dog.'#10'img|40|40|pro' +
    'portional|RIGHT'#10'sp|0|12'#10'kt'#10'p|fontSize=10;leading=12.0;' +
    'firstLineIndent=-8;spaceBefore=5;splitLongWords=0;underlineColor=b' +
    'lue;strikeColor=red;bulletIndent=0;bulletAnchor=start;leftIndent=2' +
    '0|12.5|Quick '#226#130#172'5 &lt;tag&gt; splitting justification,<' +
    'br/><i>no'#194#160'break &amp; &amp; fox</i> paragraph na'#195#175 +
    've hy'#194#173'phen'#194#173'ation no'#194#160'break reportlab spl' +
    'itting paper <b>splitting fox '#226#130#172'5 un'#194#173'be'#194#173 +
    'liev'#194#173'able splitting</b> <font face="Symbol">caf'#195#169' ' +
    'lines the fox</font> <b>splitting</b>letters &lt;tag&gt;<font colo' +
    'r="navy" size="0.2in">reportlab</font> <sub rise="3" size="70%"><s' +
    'pan backColor="#336699">page page &lt;tag&gt; lines dog. caf'#195#169 +
    ' document un'#194#173'be'#194#173'liev'#194#173'able</span> justif' +
    'ication,</sub>'#10'img|40|40|proportional|LEFT'#10'}';
    Sum: '881ce88a907a7c10bb0e4a8673f8ad44'),
    (Name: 'story41'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'list|bulletType' +
    '=a;leftIndent=25;start=2;bulletDedent=auto'#10'item||bulletType=a;' +
    'leftIndent=30'#10'p|fontSize=15;leading=18.0;firstLineIndent=-8||<' +
    'span backColor="#336699">3.14 '#226#130#172'5 paper justification,' +
    ' paragraph</span> no'#194#160'break lines<img src="pygold.png" wid' +
    'th="10%" height="50%"/> '#10'}'#10'p|fontSize=15;leading=18.0||laz' +
    'y is table'#10'item|7|'#10'p|fontSize=10;leading=12.0||it &lt;tag&' +
    'gt; caf'#195#169' paragraph page reportlab abcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'j'#10'}'#10'}'#10'indent|15|10'#10'p|fontSize=10;leading=12.0;alig' +
    'nment=right;spaceAfter=6;backColor=navy||<span backColor="rgb(10,2' +
    '00,30)">caf'#195#169' no'#194#160'break to lazy</span>paragraph is' +
    ' it paragraph document na'#195#175've reportlab&lt;tag&gt; na'#195 +
    #175've and over and '#226#130#172'5 '#10'indent|-15|-10'#10'pb|'#10 +
    'p|fontSize=10;leading=12.0;fontName=Courier;firstLineIndent=-8;spa' +
    'ceBefore=5;spaceAfter=6;justifyLastLine=3;underlineOffset=-0.3*L||' +
    '<nobr>un'#194#173'be'#194#173'liev'#194#173'able over &lt;tag&gt;<' +
    '/nobr><link href="#here" underline="1" ucolor="green">na'#195#175'v' +
    'e lazy justification,</link> table it document<b>justification, &a' +
    'mp; splitting &lt;tag&gt; is 3.14 caf'#195#169' fox</b>'#10'p|font' +
    'Size=8;leading=9.6;rightIndent=10;borderColor=red;borderWidth=1;bo' +
    'rderRadius=3;strikeWidth=1;strikeOffset=2;strikeGap=2||to xxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx na'#195#175'v' +
    'e na'#195#175've justification,'#10'p|fontSize=10;leading=12.0;fon' +
    'tName=Times-Roman;leftIndent=10;textColor=rgb(10,200,30);underline' +
    'Width=0.05*F;linkUnderline=1||<para align="right" fg="blue" size="' +
    '9" lindent="+5">of '#226#130#172'5 to over un'#194#173'be'#194#173 +
    'liev'#194#173'able<strong><em>brown jumps un'#194#173'be'#194#173'l' +
    'iev'#194#173'able of to na'#195#175've</em></strong> the splitting' +
    ' </para>'#10'list|bulletType=A;leftIndent=18;bulletColor=blue;star' +
    't=1;bulletFormat=%s)'#10'item||bulletType=A;leftIndent=30'#10'p|fo' +
    'ntSize=10;leading=12.0;alignment=center;leftIndent=10;rightIndent=' +
    '15;justifyBreaks=1||<sub rise="3" size="70%">page lines</sub> &lt;' +
    'tag&gt; fox to un'#194#173'be'#194#173'liev'#194#173'able words in' +
    'ternationalisation lazy&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'}'#10 +
    'p|fontSize=15;leading=18.0;spaceBefore=12||paragraph international' +
    'isation table &lt;tag&gt; splitting un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab table over table un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab document it 3.14'#10'}'#10'list|bulletType=1;le' +
    'ftIndent=18;start=1;bulletFormat=%s.;bulletFontSize=8;bulletOffset' +
    'Y=-2'#10'p|fontSize=10;leading=12.0;alignment=justify||in of in '#10 +
    'item||'#10'p|fontSize=8;leading=9.6||<para align="right" fg="blue"' +
    ' size="9" lindent="+5">an is lazy a document <a href="document:her' +
    'e" color="navy">reportlab a 3.14</a> </para>'#10'}'#10'}';
    Sum: '41cb95b4a5ca24178b2088eb4f1f6b6b'),
    (Name: 'story42'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=15;leadin' +
    'g=18.0;allowOrphans=1||is abcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'nat'#10'sp|' +
    '0|12'#10'p|fontSize=10;leading=12.0;alignment=justify;allowOrphans' +
    '=1;endDots= .;splitLongWords=0;justifyLastLine=3||<link href="#her' +
    'e" underline="1" ucolor="red"><a href="#here" color="navy">over is' +
    ' justification, &amp;</a> a</link>'#10'p|fontSize=15;leading=18.0;' +
    'alignment=center;textColor=green||<b><span backColor="red">fox to ' +
    'lazy</span> fox</b>to reportlab table &lt;tag&gt; '#226#130#172'5 ' +
    'an is <link href="#here" underline="1" ucolor="#336699">words word' +
    's caf'#195#169' un'#194#173'be'#194#173'liev'#194#173'able 3.14 ju' +
    'stification, the a</link><b><span backColor="#336699">page and wor' +
    'ds na'#195#175've</span> over</b>justification, dog. the Typograph' +
    'y over the <b>fox words fox jumps dog. lines</b>'#10'kif|100|120|o' +
    'verflow'#10'p|fontSize=10;leading=12.0;fontName=Times-Roman;spaceA' +
    'fter=9;bulletIndent=0;bulletAnchor=start;leftIndent=20|'#226#128#162 +
    '|<a href="mailto:a@example.com" color="rgb(10,200,30)"><nobr>dog. ' +
    'hy'#194#173'phen'#194#173'ation a an fox</nobr> is</a> <font color' +
    '="rgb(10,200,30)" size="+3"><i>is '#226#130#172'5 lazy '#226#130#172 +
    '5 it Typography &lt;tag&gt; lines</i> page</font> <i>document</i> ' +
    '<span backColor="rgb(10,200,30)">brown fox lazy reportlab the to t' +
    'o of</span> <nobr><i>lines 3.14</i> table</nobr> <strike>an</strik' +
    'e> Typography table paper <i>lazy</i> to in justification, it pape' +
    'r dog.<greek>abc</greek>'#10'p|fontSize=15;leading=18.0;textColor=' +
    'blue||reportlab &lt;tag&gt; lazy of of paragraph internationalisat' +
    'ion dog. '#10'}';
    Sum: '658094fbb4b13b6c76d8780172fc63eb'),
    (Name: 'story43'; Spec:
    'doc|300|300|20,30,10,25|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify;spaceBefore=12;textColor=rgb(10,200,30)||<para align="rig' +
    'ht" fg="blue" size="9" lindent="+5">to is paragraph to 3.14 justif' +
    'ication, &lt;tag&gt; paragraph<unichar name="greek small letter al' +
    'pha"/>brown dog. a in &amp; reportlab letters <a href="mailto:a@ex' +
    'ample.com" color="green">reportlab an</a> <a href="document:here" ' +
    'color="rgb(10,200,30)">it Typography over fox it to justification,' +
    ' an</a> jumps a over paper and table letters of</para>'#10'p|fontS' +
    'ize=8;leading=9.6;alignment=left;fontName=Helvetica-Bold;spaceBefo' +
    're=5;underlineOffset=-0.3*L||<super>paragraph 3.14 of jumps hy'#194 +
    #173'phen'#194#173'ation caf'#195#169'</super> '#10'anchor|spot';
    Sum: 'dd2cb24fa7162267c497bf99a41ce813'),
    (Name: 'story44'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=8;leading=9.6;alignment=c' +
    'enter;fontName=Courier;leftIndent=10;rightIndent=10;spaceAfter=6;b' +
    'orderColor=red;borderWidth=1;borderRadius=3;textTransform=none;jus' +
    'tifyLastLine=3;bulletIndent=4;bulletAnchor=start;leftIndent=20|12.' +
    '5|<i><u color="#336699" width="0.1*F" offset="-0.2*f" kind="double' +
    '" gap="1">document lazy is and document Quick and</u> over</i> spl' +
    'itting the no'#194#160'break it the an paragraph a un'#194#173'be'#194 +
    #173'liev'#194#173'able Typography<onDraw name="dot" label="ab"/><s' +
    'uper>fox paragraph na'#195#175've</super> of page no'#194#160'brea' +
    'k page it table it <a href="document:here" color="green">document ' +
    'it un'#194#173'be'#194#173'liev'#194#173'able lazy it a page in</a' +
    '>'#10'p|fontSize=15;leading=18.0;rightIndent=15;spaceShrinkage=0;p' +
    'ageBreakBefore=1||a lazy page document Typography'#10'p|fontSize=1' +
    '2;leading=14.399999999999999;alignment=justify||na'#195#175've bro' +
    'wn page words abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghij '#226#130#172'5 lines lines' +
    ' &lt;tag&gt; justification, hy'#194#173'phen'#194#173'ation it int' +
    'ernationalisation words internationalisation '#226#130#172'5 to to' +
    ' an document and caf'#195#169' hy'#194#173'phen'#194#173'ation jum' +
    'ps words paragraph to Typography it na'#195#175've an fox Typograp' +
    'hy hy'#194#173'phen'#194#173'ation &lt;tag&gt; to paragraph hy'#194 +
    #173'phen'#194#173'ation reportlab un'#194#173'be'#194#173'liev'#194 +
    #173'able words and a internationalisation document an in words wor' +
    'ds fox no'#194#160'break fox document justification, '#226#130#172 +
    '5 paragraph an it and reportlab &amp;'#10'kt'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=right;spaceBefore=12;textTransform=none;justif' +
    'yLastLine=3||table WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSiz' +
    'e=10;leading=12.0;alignment=justify;spaceBefore=5;spaceAfter=6||un' +
    #194#173'be'#194#173'liev'#194#173'able caf'#195#169' and na'#195#175 +
    've Typography &lt;tag&gt; '#10'}'#10'sp|0|12'#10'kt'#10'sp|0|40'#10 +
    'img|30|20|direct|RIGHT'#10'}'#10'p|fontSize=10;leading=12.0;alignm' +
    'ent=right;firstLineIndent=-8;spaceAfter=9;allowOrphans=1;endDots=.' +
    ';bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128#162'|p' +
    'aper splitting to over 3.14 words is paragraph letters is justific' +
    'ation, and the '#226#130#172'5 words brown caf'#195#169' table par' +
    'agraph words caf'#195#169' in a words &lt;tag&gt; brown caf'#195#169 +
    ' Typography caf'#195#169' lines'#10'indent|15|10'#10'p|fontSize=10' +
    ';leading=12.0;alignment=left;borderColor=red;borderWidth=1;borderR' +
    'adius=3;allowOrphans=1;textTransform=uppercase||to brown over in T' +
    'ypography in<img src="pygold.png"/> '#10'indent|-15|-10'#10'p|font' +
    'Size=15;leading=18.0;fontName=Times-Roman;firstLineIndent=-8;autoL' +
    'eading=min;backColor=blue;splitLongWords=0;spaceShrinkage=0.1||abc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghij un'#194#173'be'#194#173'liev'#194#173'able';
    Sum: '2673d21602c64e557f865eca0d3366ed'),
    (Name: 'story45'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'sp|0|12'#10'img|30' +
    '|20|direct|RIGHT'#10'p|fontSize=15;leading=18.0;leftIndent=10;endD' +
    'ots= .||<span backColor="rgb(10,200,30)"><font face="Helvetica-Bol' +
    'd">splitting document a is document no'#194#160'break no'#194#160'b' +
    'reak</font> splitting</span> '#10'p|fontSize=10;leading=12.0;space' +
    'After=6;justifyLastLine=3;underlineWidth=0.05*F;underlineOffset=-0' +
    '.3*L||brown document it dog. and fox justification, '#10'npt|one'#10 +
    'list|bulletType=1;leftIndent=18;start=11;bulletFormat=%s);bulletDe' +
    'dent=auto;spaceBefore=6;spaceAfter=8'#10'p|fontSize=10;leading=12.' +
    '0;alignment=justify;splitLongWords=0||&lt;tag&gt; paper &amp; the ' +
    '&amp; brown dog. &lt;tag&gt; caf'#195#169' 3.14 '#226#130#172'5 li' +
    'nes lines over an'#10'p|fontSize=10;leading=12.0;fontName=Times-Ro' +
    'man;underlineOffset=-1||the and reportlab'#10'list|bulletType=bull' +
    'et;leftIndent=18;start=square;bulletAlign=numeric;spaceBefore=6;sp' +
    'aceAfter=8'#10'item||'#10'p|fontSize=8;leading=9.6;autoLeading=off' +
    ';textColor=red;underlineOffset=-1||<a href="document:here" color="' +
    'rgb(10,200,30)">page document no'#194#160'break internationalisati' +
    'on internationalisation &lt;tag&gt; na'#195#175've</a>'#10'p|fontS' +
    'ize=15;leading=18.0;alignment=left;leftIndent=10;spaceAfter=9||&am' +
    'p; paragraph it Typography an 3.14 '#10'}'#10'item||'#10'p|fontSiz' +
    'e=8;leading=9.6;alignment=right||document xxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx na'#195#175've it jumps na'#195 +
    #175've document'#10'p|fontSize=15;leading=18.0;borderColor=red;bor' +
    'derWidth=1;borderRadius=3||is is and of fox words'#10'p|fontSize=1' +
    '0;leading=12.0;alignment=justify;fontName=Times-Roman;spaceAfter=6' +
    '||&amp; letters of lines letterslines words of justification, '#10 +
    '}'#10'list|bulletType=I;leftIndent=18'#10'p|fontSize=8;leading=9.6' +
    ';leftIndent=10;firstLineIndent=12;spaceShrinkage=0;bulletIndent=4;' +
    'bulletAnchor=middle;leftIndent=20|-|page un'#194#173'be'#194#173'l' +
    'iev'#194#173'able table abcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'p|fontSize=10' +
    ';leading=12.0;alignment=right||<para align="right" fg="blue" size=' +
    '"9" lindent="+5"><i>brown</i> Quick lines it and it page letters &' +
    'lt;tag&gt;<img src="pygold.png" width="10%" height="50%"/> table<g' +
    'reek>abc</greek>internationalisation brown letters splitting table' +
    ' '#226#130#172'5 justification, na'#195#175've it </para>'#10'}'#10 +
    'p|fontSize=8;leading=9.6;alignment=center||table splitting documen' +
    't dog. Quick the words of<seq id="x"/> <font face="Courier">to to<' +
    '/font> no'#194#160'break fox hy'#194#173'phen'#194#173'ation lette' +
    'rs table page'#10'list|bulletType=I;leftIndent=18;bulletColor=rgb(' +
    '10,200,30);start=11;bulletDir=rtl;rightIndent=20;spaceBefore=6;spa' +
    'ceAfter=8'#10'p|fontSize=8;leading=9.6;alignment=left;autoLeading=' +
    'max;textColor=green;splitLongWords=0||lines in is'#10'p|fontSize=1' +
    '0;leading=12.0;spaceAfter=9||Typography '#226#130#172'5 3.14 xxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'}' +
    #10'p|fontSize=10;leading=12.0;alignment=justify||to reportlab tabl' +
    'e splitting document hy'#194#173'phen'#194#173'ation the over tabl' +
    'e the xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    ' brown is the and lazy'#10'p|fontSize=8;leading=9.6;rightIndent=15' +
    '||the Typography Typography it un'#194#173'be'#194#173'liev'#194#173 +
    'able lines un'#194#173'be'#194#173'liev'#194#173'able '#10'}'#10'p' +
    '|fontSize=12;leading=14.399999999999999;textColor=rgb(10,200,30);u' +
    'nderlineColor=green;strikeColor=red;keepWithNext=1||<u color="blue' +
    '" width="0.1*F" offset="-0.2*f" kind="double" gap="1">and it it an' +
    'd</u> <sub rise="3" size="70%">an Quick reportlab reportlab</sub> ' +
    #10'p|fontSize=8;leading=9.6;alignment=center;fontName=Times-Roman;' +
    'justifyLastLine=3||caf'#195#169' brown splitting table Quick to in' +
    ' caf'#195#169' jumps reportlab fox lazy and '#226#130#172'5 dog. t' +
    'o justification, brown to &lt;tag&gt; over the lazy Quick to dog. ' +
    'Quick jumps it is';
    Sum: '744fde48444e26e066c7435dfb851a49'),
    (Name: 'story46'; Spec:
    'doc|220|500|72,72,72,72|0'#10'sp|0|40'#10'rule|80%|2.5|rgb(10,200,' +
    '30)|CENTER'#10'rule|50|2.5|red|RIGHT'#10'kt'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=center;fontName=Courier;leftIndent=25;firstLine' +
    'Indent=12;borderPadding=3;textTransform=uppercase||of an and abcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghij Typography justification, page un'#194#173'be'#194 +
    #173'liev'#194#173'able justification, Quick jumps na'#195#175've o' +
    'f'#10'p|fontSize=15;leading=18.0;alignment=left;fontName=Courier;f' +
    'irstLineIndent=-8;spaceAfter=9;textColor=blue;borderColor=green;bo' +
    'rderWidth=1.5;underlineWidth=2;underlineOffset=-1;bulletIndent=4;b' +
    'ulletAnchor=middle;leftIndent=20|-|to justification, Quick un'#194 +
    #173'be'#194#173'liev'#194#173'ableis letters caf'#195#169' letters' +
    ' fox letters caf'#195#169' internationalisation internationalisati' +
    'on dog.<img src="pygold.png" width="20" height="15" valign="super"' +
    '/> '#10'}';
    Sum: 'e1dc0464e1f20a6fc04984e01ffcb74c'),
    (Name: 'story47'; Spec:
    'doc|220|500|72,72,72,72|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'sp|0|12'#10'p|fon' +
    'tSize=8;leading=9.6;alignment=justify;leftIndent=25;spaceAfter=9;e' +
    'ndDots= .;spaceShrinkage=0.1||over table paper page paper letters ' +
    '&amp; words &amp; &amp; the reportlab'#10'anchor|spot'#10'indent|1' +
    '5|10'#10'p|fontSize=8;leading=9.6;alignment=justify;allowWidows=0|' +
    '|lines caf'#195#169' and Typography page no'#194#160'break brown f' +
    'ox internationalisation paragraph lazy to &lt;tag&gt; Typography t' +
    'he lazy an over '#226#130#172'5 lines Quick justification, caf'#195 +
    #169' no'#194#160'break over internationalisation paper hy'#194#173 +
    'phen'#194#173'ation words is'#10'indent|-15|-10'#10'list|bulletTyp' +
    'e=bullet;leftIndent=18;bulletColor=red;start=square;bulletAlign=le' +
    'ft;bulletDir=rtl;rightIndent=20;bulletDedent=12;bulletFontSize=8;b' +
    'ulletOffsetY=-2'#10'p|fontSize=8;leading=9.6||<strong><em>3.14 3.1' +
    '4 is na'#195#175've document in un'#194#173'be'#194#173'liev'#194#173 +
    'able &amp;</em></strong> '#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;spaceBefore=12||hy'#194#173'phen'#194#173'ation un'#194#173'b' +
    'e'#194#173'liev'#194#173'able of'#10'p|fontSize=8;leading=9.6;spac' +
    'eAfter=6||'#226#130#172'5 paragraph in of 3.14 letters Quick an li' +
    'nes<greek>abc</greek> paragraph in a is splitting lazy '#10'list|b' +
    'ulletType=a;leftIndent=18;bulletFormat=%s);spaceBefore=6;spaceAfte' +
    'r=8'#10'p|fontSize=12;leading=14.399999999999999;spaceBefore=12||l' +
    'etters lines fox'#10'p|fontSize=8;leading=9.6||reportlab it <a hre' +
    'f="#here" color="navy">words fox 3.14 letters</a> '#10'item|7|bull' +
    'etType=a;leftIndent=30'#10'p|fontSize=12;leading=14.39999999999999' +
    '9;fontName=Helvetica;bulletIndent=4;bulletAnchor=start;leftIndent=' +
    '20|-|justification, xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxx '#226#130#172'5 lines no'#194#160'break document is' +
    #10'p|fontSize=15;leading=18.0;justifyLastLine=3||to of document wo' +
    'rds &amp; jumps'#10'}'#10'}'#10'p|fontSize=10;leading=12.0;spaceAf' +
    'ter=9||of over lazy paragraph &amp; dog. un'#194#173'be'#194#173'l' +
    'iev'#194#173'able '#10'}'#10'p|fontSize=12;leading=14.399999999999' +
    '999;alignment=right;autoLeading=min;allowWidows=0;endDots= .;split' +
    'LongWords=0;linkUnderline=1||is hy'#194#173'phen'#194#173'ation un' +
    #194#173'be'#194#173'liev'#194#173'able fox';
    Sum: 'd66e774090246eb2694e11be4475f2c0'),
    (Name: 'story48'; Spec:
    'doc|220|500|72,72,72,72|0'#10'img|30|20|direct|RIGHT';
    Sum: '03c0a41c5176c9a60add1ad0147650a8'),
    (Name: 'story49'; Spec:
    'doc|300|300|72,72,72,72|0'#10'kt'#10'sp|0|40'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=center;spaceBefore=5;autoLeading=off;allowWido' +
    'ws=0||page reportlab internationalisation fox caf'#195#169' lazy r' +
    'eportlab reportlab and dog. paragraph&alpha;&nbsp;&#65;&#x42;&nosu' +
    'ch;'#226#130#172'5<greek>abc</greek> na'#195#175've un'#194#173'be' +
    #194#173'liev'#194#173'able of page document<img src="pygold.png" w' +
    'idth="20" height="15" valign="bottom"/>it in an table Quick<greek>' +
    'abc</greek> reportlab it fox jumps<a href="document:here" color="r' +
    'gb(10,200,30)">fox of table reportlab</a> fox brown ofinternationa' +
    'lisation table the paragraph in letters over table<unichar code="0' +
    'x20ac"/> <b>words document page to</b> lines a document is Quick t' +
    'able letters is un'#194#173'be'#194#173'liev'#194#173'able interna' +
    'tionalisation an 3.14 document<i>&amp; letters and is na'#195#175'v' +
    'e</i> '#10'p|fontSize=10;leading=12.0;alignment=right;spaceBefore=' +
    '12;textColor=navy;borderColor=blue;borderWidth=1.5;splitLongWords=' +
    '0;spaceShrinkage=0;underlineColor=red;strikeColor=red||<para align' +
    '="right" fg="blue" size="9" lindent="+5"><strike><font color="rgb(' +
    '10,200,30)" size="14">an lines the</font> document</strike><u colo' +
    'r="navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><link' +
    ' href="#here" underline="1" ucolor="green">and</link> of</u></para' +
    '>'#10'}'#10'p|fontSize=10;leading=12.0;borderColor=red;borderWidth' +
    '=1;borderRadius=3||table table paragraph caf'#195#169' brown an 3.' +
    '14 a page over page xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxx a'#10'p|fontSize=15;leading=18.0;alignment=left;aut' +
    'oLeading=off;allowWidows=0;endDots=.;justifyBreaks=1;strikeWidth=1' +
    ';strikeOffset=2;strikeGap=2||in and table and paper justification,' +
    ' '#226#130#172'5 of<br/> <u color="blue" width="0.1*F" offset="-0.' +
    '2*f" kind="double" gap="1">dog. over</u> <span backColor="green">j' +
    'ustification,</span> <sub rise="3" size="70%">brown</sub>'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999;alignment=center;spaceAfter=6' +
    '||and justification, paragraph fox Quick dog. is brown no'#194#160 +
    'break and internationalisation un'#194#173'be'#194#173'liev'#194#173 +
    'able lines na'#195#175've an an fox it the na'#195#175've letters ' +
    'lines paper fox Typography page Typography xxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx 3.14 the splitting'#10'kt'#10 +
    'rule|50|2.5|navy|CENTER'#10'img|30|20|direct|RIGHT'#10'}'#10'list|' +
    'bulletType=i;leftIndent=18;start=11'#10'list|bulletType=A;leftInde' +
    'nt=18;bulletColor=rgb(10,200,30);bulletAlign=right'#10'list|bullet' +
    'Type=1;leftIndent=18;bulletColor=blue'#10'p|fontSize=15;leading=18' +
    '.0;alignment=justify;fontName=Times-Roman;spaceAfter=9||paragraph ' +
    'hy'#194#173'phen'#194#173'ation brown splitting'#10'item||bulletTy' +
    'pe=1;leftIndent=30'#10'p|fontSize=10;leading=12.0;underlineColor=b' +
    'lue;strikeColor=red||it WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW letters ' +
    'paper paragraph 3.14 Typography'#10'p|fontSize=10;leading=12.0;tex' +
    'tColor=green;backColor=navy;endDots=.||un'#194#173'be'#194#173'lie' +
    'v'#194#173'able na'#195#175've lazy caf'#195#169' Typography it '#10 +
    'p|fontSize=8;leading=9.6;alignment=right||lazy &amp; paragraph Typ' +
    'ography brown letters'#10'}'#10'p|fontSize=10;leading=12.0||na'#195 +
    #175've justification, &amp; <u>of words dog. fox and splitting an ' +
    'to</u> words reportlab splitting<unichar name="greek small letter ' +
    'alpha"/> <i>an table table no'#194#160'break brown lazy jumps a</i' +
    '> '#10'p|fontSize=10;leading=12.0||caf'#195#169' to Typography Qui' +
    'ck letters 3.14 na'#195#175've words Typography lines Quick words ' +
    'of over 3.14'#10'p|fontSize=8;leading=9.6||dog. letters and'#10'}'#10 +
    'item|7|'#10'p|fontSize=15;leading=18.0;spaceBefore=5||<bullet colo' +
    'r="red" indent="3">a<b>b</b></bullet>caf'#195#169' over of Quick r' +
    'eportlab document table<onDraw name="dot" label="ab"/> '#10'p|font' +
    'Size=10;leading=12.0;alignment=justify;fontName=Courier;firstLineI' +
    'ndent=-8;backColor=red||lines no'#194#160'break brown &lt;tag&gt; ' +
    'page hy'#194#173'phen'#194#173'ation<unichar name="greek small let' +
    'ter alpha"/> '#10'p|fontSize=10;leading=12.0;rightIndent=10;spaceB' +
    'efore=5;textColor=navy;borderColor=red;borderWidth=1;borderRadius=' +
    '3;splitLongWords=0||fox internationalisation of lines to reportlab' +
    ' abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghij'#10'}'#10'p|fontSize=10;leading=12.0||<n' +
    'obr><b>of jumps it internationalisation</b> justification,</nobr> ' +
    #10'item||bulletType=A;leftIndent=30'#10'p|fontSize=8;leading=9.6;b' +
    'orderPadding=3||a page table a<seq id="x"/> over in page un'#194#173 +
    'be'#194#173'liev'#194#173'able over a na'#195#175've '#10'}'#10'}'#10 +
    'list|bulletType=i;leftIndent=25;bulletAlign=right;bulletDir=rtl;ri' +
    'ghtIndent=20'#10'p|fontSize=8;leading=9.6||<super><u color="red" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">na'#195#175've ' +
    'page words paragraph and</u> to</super> &amp; 3.14 letters of para' +
    'graph page no'#194#160'break of &lt;tag&gt; words reportlab lines ' +
    'dog. '#10'p|fontSize=10;leading=12.0;leftIndent=10;firstLineIndent' +
    '=-8;spaceAfter=6;textColor=#336699;endDots= .||<i><font color="gre' +
    'en" size="14">document in dog. no'#194#160'break it &lt;tag&gt;</f' +
    'ont> over</i>'#10'}'#10'p|fontSize=8;leading=9.6;autoLeading=max;u' +
    'nderlineColor=green;strikeColor=red||Typography caf'#195#169' an i' +
    'nternationalisation the &amp; paper to '#226#130#172'5 page of laz' +
    'y &amp; 3.14 abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghij internationalisation'#10'}';
    Sum: '374a895f0d6e54ba9f83dc144e8603dd'),
    (Name: 'story50'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'img|300|200|percenta' +
    'ge|LEFT'#10'p|fontSize=10;leading=12.0;firstLineIndent=12;spaceBef' +
    'ore=12;allowOrphans=1;underlineWidth=0.05*F;linkUnderline=1;bullet' +
    'Indent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162'|na'#195#175 +
    've internationalisation un'#194#173'be'#194#173'liev'#194#173'able' +
    ' of Quick fox it over no'#194#160'break and lazy reportlab an no'#194 +
    #160'break document &amp; dog. &lt;tag&gt; in Quick xxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx hy'#194#173'phen'#194 +
    #173'ation lines &amp; an words splitting over internationalisation' +
    ' &amp; splitting'#10'kif|150|0|error'#10'rule|50|1|red|LEFT'#10'}'#10 +
    'p|fontSize=10;leading=12.0;borderPadding=2 5||<font face="Helvetic' +
    'a-Bold"><link href="#here" underline="1" ucolor="rgb(10,200,30)">c' +
    'af'#195#169' paper brown document dog. words</link> justification,' +
    '</font> <a href="document:here" color="navy">hy'#194#173'phen'#194 +
    #173'ation it Quick no'#194#160'break</a> <b>document paragraph Qui' +
    'ck is reportlab lines letters page</b> <u>internationalisation ove' +
    'r it the splitting '#226#130#172'5</u> caf'#195#169' is documentca' +
    'f'#195#169' Quick no'#194#160'break Typography an of 3.14 no'#194#160 +
    'break <super>paragraph dog. no'#194#160'break Quick no'#194#160'br' +
    'eak jumps fox table</super>paper words Quick to<img src="pygold.pn' +
    'g" width="20" height="15" valign="bottom"/>the in an <span backCol' +
    'or="rgb(10,200,30)">internationalisation</span> Quick <font color=' +
    '"blue" size="0.2in">dog.</font>caf'#195#169' lines un'#194#173'be'#194 +
    #173'liev'#194#173'able an na'#195#175've of is &amp;<onDraw name="' +
    'dot" label="ab"/> '#10'anchor|spot'#10'indent|15|10'#10'p|fontSize' +
    '=10;leading=12.0;fontName=Helvetica;autoLeading=min;borderColor=#3' +
    '36699;borderWidth=1.5;borderPadding=1 2 3 4;allowOrphans=1;bulletI' +
    'ndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|<i>it in caf' +
    #195#169' and caf'#195#169' letters an lines</i>'#10'indent|-15|-10' +
    #10'pre|fontSize=15;leading=18.0|line 0'#10'npt|two'#10'anchor|spot';
    Sum: 'fdd0d176ea63eadea6db6ca590a1eb1a'),
    (Name: 'story51'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'rule|80%|2.5|gr' +
    'een|RIGHT'#10'list|bulletType=bullet;leftIndent=18;bulletColor=blu' +
    'e;start=diamond circle square;bulletFormat=%s);bulletAlign=numeric' +
    ';bulletDir=rtl;rightIndent=20;spaceBefore=6;spaceAfter=8'#10'p|fon' +
    'tSize=10;leading=12.0;alignment=center;borderColor=red;borderWidth' +
    '=1;borderRadius=3;bulletIndent=4;bulletAnchor=start;leftIndent=20|' +
    #226#128#162'|an letters internationalisation abcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hij brown an na'#195#175've dog. justification, internationalisati' +
    'on caf'#195#169' table paper Quick a to'#10'item|square|'#10'p|fon' +
    'tSize=8;leading=9.6;justifyLastLine=3;strikeWidth=1;strikeOffset=2' +
    ';strikeGap=2||justification, page lazy over words fox it a<img src' +
    '="pygold.png" width="10%" height="50%"/> '#10'p|fontSize=8;leading' +
    '=9.6||hy'#194#173'phen'#194#173'ation Typography na'#195#175've Ty' +
    'pography dog. the'#10'}'#10'}'#10'nat'#10'sp|0|12';
    Sum: 'ed186818024a8abf193f087f59a65244'),
    (Name: 'story52'; Spec:
    'doc|300|300|20,30,10,25|0'#10'rule|80%|1|blue|CENTER'#10'p|fontSiz' +
    'e=15;leading=18.0;alignment=center;firstLineIndent=-8;underlineOff' +
    'set=-0.3*L||<sub rise="3" size="70%"><link href="#here" underline=' +
    '"1" ucolor="rgb(10,200,30)">no'#194#160'break paragraph letters to' +
    ' reportlab justification,</link> an</sub> '#10'pre|fontSize=12;lea' +
    'ding=14.399999999999999;alignment=justify;firstLineIndent=-8;borde' +
    'rColor=red;borderWidth=1;borderRadius=3|line 0~  line 1'#10'pre|fo' +
    'ntSize=15;leading=18.0;borderColor=rgb(10,200,30);borderWidth=1.5;' +
    'borderPadding=1 2 3 4;textTransform=lowercase;underlineWidth=2;lin' +
    'kUnderline=1|line 0~  line 1~    line 2~      line 3~        line ' +
    '4~          line 5'#10'p|fontSize=10;leading=12.0;alignment=left;a' +
    'llowOrphans=1;endDots= .||<u>page &lt;tag&gt; an letters words the' +
    ' '#226#130#172'5</u> lazy caf'#195#169' page &amp; words Typograph' +
    'y <u>Quick fox brown brown to</u> <u color="blue" width="0.1*F" of' +
    'fset="-0.2*f" kind="double" gap="1"><link href="#here" underline="' +
    '1" ucolor="navy">justification,</link> jumps</u><strike>table hy'#194 +
    #173'phen'#194#173'ation of</strike><font face="Symbol">hy'#194#173 +
    'phen'#194#173'ation document fox 3.14 '#226#130#172'5 a lines</fon' +
    't> <a href="mailto:a@example.com" color="#336699">words</a> '#10'p' +
    '|fontSize=8;leading=9.6;alignment=right;fontName=Helvetica-Bold;ri' +
    'ghtIndent=10;autoLeading=off;textTransform=capitalize;justifyBreak' +
    's=1;underlineWidth=2;underlineOffset=-0.3*L||is it splitting lette' +
    'rs in it dog. no'#194#160'break letters reportlab Quick &lt;tag&gt' +
    '; <span backColor="rgb(10,200,30)">lazy lazy a paragraph</span> un' +
    #194#173'be'#194#173'liev'#194#173'able<b><font color="red" size="-' +
    '2">Typography no'#194#160'break lines hy'#194#173'phen'#194#173'at' +
    'ion justification, is '#226#130#172'5</font> paper</b> <strong><em' +
    '>caf'#195#169' the hy'#194#173'phen'#194#173'ation words &lt;tag&g' +
    't; to</em></strong>splitting table<seq/>&amp; fox 3.14 paragraph <' +
    'link href="#here" underline="1" ucolor="red">splitting document to' +
    ' lines justification, an splitting &lt;tag&gt;</link> <i>Quick</i>' +
    ' words internationalisation lines and justification, &amp;&amp; of' +
    ' letters in na'#195#175've letters is no'#194#160'break paragraph ' +
    'un'#194#173'be'#194#173'liev'#194#173'able in<greek>abc</greek> '#10 +
    'p|fontSize=8;leading=9.6;alignment=justify;splitLongWords=0;spaceS' +
    'hrinkage=0.1;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128 +
    #162'|table hy'#194#173'phen'#194#173'ation dog. the paragraph na'#195 +
    #175've of paragraph justification, hy'#194#173'phen'#194#173'ation' +
    ' caf'#195#169' brown internationalisation Typography 3.14 to of an' +
    ' of brown internationalisation un'#194#173'be'#194#173'liev'#194#173 +
    'able &lt;tag&gt; &amp; brown is na'#195#175've words table reportl' +
    'ab reportlab lazy dog. na'#195#175've in &amp; paper na'#195#175'v' +
    'e justification, an fox fox jumps table to and fox to &lt;tag&gt; ' +
    'it jumps no'#194#160'break and &amp; &amp; '#226#130#172'5 documen' +
    't in '#226#130#172'5 justification,'#10'p|fontSize=10;leading=12.0' +
    ';alignment=left;fontName=Helvetica;spaceAfter=6;allowWidows=0;text' +
    'Transform=lowercase;splitLongWords=0;underlineWidth=2||<sub rise="' +
    '3" size="70%">table is hy'#194#173'phen'#194#173'ation '#226#130#172 +
    '5 &lt;tag&gt;</sub>splitting '#226#130#172'5 caf'#195#169' paragra' +
    'ph un'#194#173'be'#194#173'liev'#194#173'able page fox hy'#194#173 +
    'phen'#194#173'ation document is to<seq id="x"/> <sub rise="3" size' +
    '="70%">internationalisation justification,</sub> <nobr>3.14 report' +
    'lab Quick page</nobr> '#226#130#172'5 lazy and jumps of words a do' +
    'g. over internationalisation lines internationalisation fox it doc' +
    'ument to<seq id="x"/> <strike>3.14 reportlab &lt;tag&gt; &lt;tag&g' +
    't; an</strike> Typography the splitting a '#226#130#172'5 in lines' +
    ' paragraph and letters dog. brown un'#194#173'be'#194#173'liev'#194 +
    #173'able fox caf'#195#169' na'#195#175've &amp; over table '#10'p|' +
    'fontSize=15;leading=18.0;allowWidows=0;textTransform=uppercase;jus' +
    'tifyBreaks=1;pageBreakBefore=1;bulletIndent=0;bulletAnchor=end;lef' +
    'tIndent=20|'#226#128#162'|lazy xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxx Quick over fox na'#195#175've';
    Sum: 'fae7d12d632f2a75a6bee0a1a66ab876'),
    (Name: 'story53'; Spec:
    'doc|400|250|20,30,10,25|0'#10'rule|100%|1|red|RIGHT'#10'indent|15|' +
    '10'#10'p|fontSize=8;leading=9.6;alignment=center;rightIndent=10;sp' +
    'aceBefore=5;spaceAfter=9;borderColor=red;borderWidth=1.5||<bullet ' +
    'color="red" indent="3">a<b>b</b></bullet><span backColor="red"><st' +
    'rike>brown &amp; un'#194#173'be'#194#173'liev'#194#173'able na'#195 +
    #175've &amp; in justification,</strike> the</span> letters '#226#130 +
    #172'5 caf'#195#169' paragraphdog. Quick of it table<br/>in <u colo' +
    'r="blue" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><font' +
    ' face="times">words '#226#130#172'5 of brown no'#194#160'break</fo' +
    'nt> hy'#194#173'phen'#194#173'ation</u> Quick letters no'#194#160'b' +
    'reak of <strike><nobr>the words Quick 3.14</nobr> hy'#194#173'phen' +
    #194#173'ation</strike> '#10'indent|-15|-10'#10'p|fontSize=15;leadi' +
    'ng=18.0;spaceAfter=9;borderColor=red;borderWidth=1;borderRadius=3;' +
    'spaceShrinkage=0||reportlab words Quick is over the in the documen' +
    't lazy no'#194#160'break an Quick Typography table Typography the ' +
    'lazy reportlab fox and &lt;tag&gt; lazy dog. dog. page &lt;tag&gt;' +
    ' &lt;tag&gt; brown Typography'#10'rule|100%|2.5|blue|RIGHT'#10'p|f' +
    'ontSize=10;leading=12.0;alignment=justify;spaceShrinkage=0.1||dog.' +
    ' jumps table brown no'#194#160'break over jumps '#10'list|bulletTy' +
    'pe=1;leftIndent=18;start=3'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;spaceBefore=12;spaceAfter=9||<u color="blue" width="0.1*F" o' +
    'ffset="-0.2*f" kind="double" gap="1">lines na'#195#175've words wo' +
    'rds Quick a</u> <i>an hy'#194#173'phen'#194#173'ation</i> of justi' +
    'fication, &amp; hy'#194#173'phen'#194#173'ation Typography is <str' +
    'ike>table</strike> '#10'}';
    Sum: '1d6858185bbd340e95765bd07e9b7092'),
    (Name: 'story54'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'pre|fontSize=10;l' +
    'eading=12.0;spaceAfter=9;borderPadding=3|line 0~  line 1~    line ' +
    '2~      line 3~        line 4'#10'p|fontSize=10;leading=12.0;align' +
    'ment=justify;spaceAfter=6||no'#194#160'break and hy'#194#173'phen'#194 +
    #173'ation &lt;tag&gt; fox letters hy'#194#173'phen'#194#173'ation ' +
    'brown internationalisation reportlab fox paragraph'#10'rule|80%|2.' +
    '5|#336699|RIGHT'#10'indent|15|10'#10'p|fontSize=10;leading=12.0;le' +
    'ftIndent=25;spaceAfter=9;endDots=.;underlineOffset=-0.3*L||hy'#194 +
    #173'phen'#194#173'ation jumps over internationalisation &amp; para' +
    'graph no'#194#160'break words 3.14 splitting justification, table'#10 +
    'indent|-15|-10'#10'pre|fontSize=10;leading=12.0;spaceAfter=9|line ' +
    '0~  line 1~    line 2~      line 3~        line 4~          line 5' +
    '~            line 6';
    Sum: '89610fce38f8ee31232026b14016ac18'),
    (Name: 'story55'; Spec:
    'doc|220|500|72,72,72,72|0'#10'pre|fontSize=10;leading=12.0;fontNam' +
    'e=Helvetica-Bold;autoLeading=max|line 0~  line 1~    line 2~      ' +
    'line 3~        line 4~          line 5~            line 6~        ' +
    '      line 7'#10'img|30|20|direct|RIGHT'#10'p|fontSize=10;leading=' +
    '12.0;alignment=center;firstLineIndent=12;spaceBefore=5;spaceAfter=' +
    '6;allowOrphans=1;splitLongWords=0||na'#195#175've page page no'#194 +
    #160'break lines is Typography reportlab'#10'rule|80%|1|red|RIGHT'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;pageBreakBefore=1||<p' +
    'ara align="right" fg="blue" size="9" lindent="+5">an na'#195#175'v' +
    'e splitting reportlab lines</para>'#10'list|bulletType=1;leftInden' +
    't=25;start=5;bulletAlign=center;bulletDir=rtl;rightIndent=20'#10'p' +
    '|fontSize=10;leading=12.0;alignment=right;autoLeading=min;underlin' +
    'eWidth=2||<para align="right" fg="blue" size="9" lindent="+5">Typo' +
    'graphy internationalisation caf'#195#169' to </para>'#10'p|fontSiz' +
    'e=15;leading=18.0;alignment=justify;firstLineIndent=-8;autoLeading' +
    '=max;endDots=.||over words xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxx page'#10'}'#10'anchor|spot'#10'kt'#10'sp|0|1' +
    '2'#10'img|||direct|LEFT'#10'rule|50|2.5|blue|CENTER'#10'}';
    Sum: 'a9797f9336153f4eb4408ed610e8f2a3'),
    (Name: 'story56'; Spec:
    'doc|300|300|40,40,30,30|0'#10'p|fontSize=10;leading=12.0;spaceBefo' +
    're=5||of an caf'#195#169' splitting page brown hy'#194#173'phen'#194 +
    #173'ation lines over '#226#130#172'5 abcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij in Q' +
    'uick'#10'p|fontSize=12;leading=14.399999999999999;spaceAfter=9;bor' +
    'derColor=red;borderWidth=1;borderRadius=3||xxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx document'#10'p|fontSize=10;l' +
    'eading=12.0;alignment=justify;leftIndent=25;backColor=#336699;bord' +
    'erColor=rgb(10,200,30);borderWidth=1.5;justifyBreaks=1;linkUnderli' +
    'ne=1||<i>and reportlab is</i> <strong><em><link href="#here" under' +
    'line="1" ucolor="navy">is na'#195#175've Typography dog.</link> pa' +
    'ge</em></strong> &amp; in un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le na'#195#175've reportlab internationalisation<img src="pygold.p' +
    'ng" width="10%" height="50%"/> '#10'p|fontSize=15;leading=18.0;lef' +
    'tIndent=25;spaceBefore=5;borderPadding=1 2 3 4;frameBreakBefore=1|' +
    '|dog. justification,<onDraw name="dot" label="ab"/> words jumps na' +
    #195#175've<img src="pygold.png"/>';
    Sum: '9b35738c7c3a88ee3b208b1de34143c8'),
    (Name: 'story57'; Spec:
    'doc|400|250|40,40,30,30|0'#10'p|fontSize=8;leading=9.6;autoLeading' +
    '=min;backColor=blue;underlineOffset=-0.3*L||<i>of Quick</i> <font ' +
    'face="Symbol">the dog. is to</font> '#10'list|bulletType=bullet;le' +
    'ftIndent=18;bulletColor=red;start=diamond circle square;bulletDede' +
    'nt=auto'#10'p|fontSize=12;leading=14.399999999999999;leftIndent=25' +
    ';splitLongWords=0||splitting in brown'#10'item|square|'#10'p|fontS' +
    'ize=10;leading=12.0;underlineOffset=-1||<para align="right" fg="bl' +
    'ue" size="9" lindent="+5"><link href="#here" underline="1" ucolor=' +
    '"rgb(10,200,30)"><strong><em>caf'#195#169' paper document paragrap' +
    'h un'#194#173'be'#194#173'liev'#194#173'able splitting jumps no'#194 +
    #160'break</em></strong> paper</link></para>'#10'}'#10'p|fontSize=1' +
    '0;leading=12.0;bulletIndent=0;bulletAnchor=numeric;leftIndent=20|-' +
    '|lazy it no'#194#160'break'#10'}'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=left;spaceBefore=12;underlineWidth=0.05*F||a to over &lt;t' +
    'ag&gt; na'#195#175've paragraph document<img src="pygold.png" widt' +
    'h="10%" height="50%"/> <i>paragraph lines un'#194#173'be'#194#173'l' +
    'iev'#194#173'able &amp; brown</i> an the Quick paper dog.it justif' +
    'ication, brown words reportlab internationalisation Typography<str' +
    'ong><em>letters words caf'#195#169' an</em></strong> jumps lazy sp' +
    'litting justification, to an a Quick an jumps &amp; fox<img src="p' +
    'ygold.png"/> caf'#195#169' table na'#195#175've the page<img src="' +
    'pygold.png" width="10%" height="50%"/> dog. ofover lines '#226#130 +
    #172'5 table letters page'#226#130#172'5 '#226#130#172'5words a and' +
    ' table brown a reportlab<img src="pygold.png" width="10%" height="' +
    '50%"/> '#10'anchor|spot'#10'cond|100'#10'indent|15|10'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=justify;rightIndent=10;underlineColor' +
    '=green;strikeColor=red;bulletIndent=0;bulletAnchor=numeric;leftInd' +
    'ent=20|'#226#128#162'|jumps caf'#195#169' un'#194#173'be'#194#173'l' +
    'iev'#194#173'able '#226#130#172'5 hy'#194#173'phen'#194#173'ation ' +
    'is the no'#194#160'break of reportlab na'#195#175've no'#194#160'b' +
    'reak'#10'indent|-15|-10';
    Sum: '7b023fc4241ac84e3d79e6b846421703'),
    (Name: 'story58'; Spec:
    'doc|400|250|20,30,10,25|0'#10'sp|0|12'#10'fb|'#10'anchor|spot'#10'p' +
    '|fontSize=15;leading=18.0;spaceBefore=12;spaceAfter=9;textColor=na' +
    'vy;splitLongWords=0||caf'#195#169' document words page hy'#194#173 +
    'phen'#194#173'ation lazy splitting<br/> <u color="green" width="0.' +
    '1*F" offset="-0.2*f" kind="double" gap="1">paper hy'#194#173'phen'#194 +
    #173'ation reportlab paragraph na'#195#175've fox na'#195#175've</u' +
    '>is jumps a reportlab and caf'#195#169' is words<sub rise="3" size' +
    '="70%">un'#194#173'be'#194#173'liev'#194#173'able justification, o' +
    'ver lazy 3.14</sub><u>a lines a document</u> <a href="document:her' +
    'e" color="green">Quick brown</a><super>paragraph</super><i><strong' +
    '><em>dog. na'#195#175've</em></strong> Quick</i> <u color="rgb(10,' +
    '200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><stro' +
    'ng><em>jumps document</em></strong> in</u> Typography reportlab <u' +
    ' color="red" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><' +
    'super>and is lines caf'#195#169' letters justification,</super> pa' +
    'ge</u> <strike>lazy '#226#130#172'5 page and caf'#195#169' letters' +
    '</strike> <u color="#336699" width="0.1*F" offset="-0.2*f" kind="d' +
    'ouble" gap="1"><font face="Symbol">over words</font> words</u>just' +
    'ification, jumps &amp; words Typography un'#194#173'be'#194#173'li' +
    'ev'#194#173'able hy'#194#173'phen'#194#173'ation<img src="pygold.p' +
    'ng" width="10%" height="50%"/>';
    Sum: '78c970691a966e865717d43bb573c3fe'),
    (Name: 'story59'; Spec:
    'doc|220|500|20,30,10,25|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'nat'#10'p|fontSize=8' +
    ';leading=9.6;alignment=right;rightIndent=15;firstLineIndent=-8;aut' +
    'oLeading=max;borderColor=red;borderWidth=1.5||and it and in <stron' +
    'g><em>Quick it page</em></strong> caf'#195#169' and 3.14 an na'#195 +
    #175've lazy Typography table paper table document '#10'npt|two'#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica;firstLineIndent=12;b' +
    'orderPadding=2 5;justifyLastLine=3;underlineColor=#336699;strikeCo' +
    'lor=red||to fox WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW document page';
    Sum: 'e89c686635ba71f26d04fdd79ef67d0c'),
    (Name: 'story60'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'list|bulletType' +
    '=1;leftIndent=25;start=2;bulletFormat=%s);bulletDedent=auto'#10'p|' +
    'fontSize=15;leading=18.0;fontName=Courier||abcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'j letters lazy in'#10'item||'#10'p|fontSize=12;leading=14.39999999' +
    '9999999;alignment=justify;bulletIndent=0;bulletAnchor=start;leftIn' +
    'dent=20|'#226#128#162'|&lt;tag&gt; fox un'#194#173'be'#194#173'lie' +
    'v'#194#173'able document internationalisation Typography 3.14 lett' +
    'ers words over internationalisation jumps page'#10'p|fontSize=15;l' +
    'eading=18.0;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|dog. &' +
    'lt;tag&gt; justification, is hy'#194#173'phen'#194#173'ation a'#10 +
    'p|fontSize=10;leading=12.0||<font face="Symbol">it letters hy'#194 +
    #173'phen'#194#173'ation</font><font color="#336699" size="7">&amp;' +
    ' is over caf'#195#169' letters internationalisation</font> '#10'}'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15||justification, is Typog' +
    'raphy'#10'list|bulletType=bullet;leftIndent=18;start='#226#128#162 +
    ' -;bulletFormat=%s.;spaceBefore=6;spaceAfter=8'#10'p|fontSize=10;l' +
    'eading=12.0;fontName=Courier||<bullet color="red" indent="3">a<b>b' +
    '</b></bullet>paper fox it of it <b><strong><em>caf'#195#169' '#226 +
    #130#172'5 caf'#195#169' lazy of</em></strong> a</b> <super>Quick 3' +
    '.14 fox paragraph hy'#194#173'phen'#194#173'ation of letters repor' +
    'tlab</super> '#10'list|bulletType=a;leftIndent=25;bulletAlign=left' +
    ';spaceBefore=6;spaceAfter=8'#10'item||'#10'p|fontSize=10;leading=1' +
    '2.0;borderColor=red;borderWidth=1;borderRadius=3;bulletIndent=4;bu' +
    'lletAnchor=middle;leftIndent=20|'#226#128#162'|<i><i>page '#226#130 +
    #172'5 caf'#195#169' paper justification, lazy words in</i> and</i>' +
    ' '#10'}'#10'item||'#10'p|fontSize=8;leading=9.6;spaceShrinkage=0;u' +
    'nderlineOffset=-0.3*L||<para align="right" fg="blue" size="9" lind' +
    'ent="+5">caf'#195#169' document it splitting to to paper Quick </p' +
    'ara>'#10'p|fontSize=12;leading=14.399999999999999;leftIndent=25;sp' +
    'litLongWords=0||splitting&alpha;&nbsp;&#65;&#x42;&nosuch; document' +
    ' paragraph an and paragraph '#226#130#172'5 table<br/> '#10'}'#10'i' +
    'tem||bulletType=a;leftIndent=30'#10'p|fontSize=8;leading=9.6;space' +
    'After=9||<u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" k' +
    'ind="double" gap="1">dog. caf'#195#169' justification, and</u>ofno' +
    #194#160'break the to &amp; splitting it Typography jumps '#10'p|fo' +
    'ntSize=8;leading=9.6;allowWidows=0||<font color="green" size="14">' +
    'words</font> <font color="green" size="0.2in">the caf'#195#169' wo' +
    'rds paper justification,</font> '#10'p|fontSize=10;leading=12.0||p' +
    'age an lines splitting fox an an letters<greek>abc</greek>'#10'}'#10 +
    '}'#10'}'#10'p|fontSize=8;leading=9.6;textTransform=capitalize;link' +
    'Underline=1||<a href="https://example.com/a" color="red"><nobr>pap' +
    'er un'#194#173'be'#194#173'liev'#194#173'able na'#195#175've</nobr' +
    '> in</a> &amp; caf'#195#169' caf'#195#169' page<sub rise="3" size=' +
    '"70%">justification, paper a it &lt;tag&gt; Quick</sub><a href="ht' +
    'tps://example.com/a" color="#336699">table of</a> '#10'}'#10'kt'#10 +
    'p|fontSize=15;leading=18.0;textColor=rgb(10,200,30);borderPadding=' +
    '2 5;spaceShrinkage=0;linkUnderline=1||xxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx &amp;'#10'sp|0|5'#10'}'#10'anchor' +
    '|spot'#10'pre|fontSize=8;leading=9.6;alignment=right;spaceAfter=9|' +
    'line 0~  line 1~    line 2~      line 3~        line 4'#10'p|fontS' +
    'ize=15;leading=18.0;alignment=justify;linkUnderline=1;keepWithNext' +
    '=1||<b>paper paragraph un'#194#173'be'#194#173'liev'#194#173'able ' +
    'a of lazy a table</b> '#10'p|fontSize=8;leading=9.6;alignment=left' +
    ';rightIndent=15;spaceBefore=12;spaceAfter=9;allowWidows=0;spaceShr' +
    'inkage=0||<para align="right" fg="blue" size="9" lindent="+5">it &' +
    'lt;tag&gt; page and </para>';
    Sum: 'e208dc6f9fd6f61c5d0ee48c0b220478'),
    (Name: 'story61'; Spec:
    'doc|220|500|72,72,72,72|1'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;spaceBefore=5;spaceShrinkage=0;underlineOffset=-1;bulletI' +
    'ndent=4;bulletAnchor=numeric;leftIndent=20|12.5|abcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghij jumps'#10'p|fontSize=15;leading=18.0;fontName=Courier;space' +
    'After=9;textColor=blue||to lazy Quick paragraph of letters un'#194 +
    #173'be'#194#173'liev'#194#173'able reportlab hy'#194#173'phen'#194 +
    #173'ation na'#195#175've page &lt;tag&gt; over dog. to in internat' +
    'ionalisation Quick Quick lines Typography splitting xxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx hy'#194#173'phen'#194 +
    #173'ation reportlab '#226#130#172'5 lines of &lt;tag&gt; &lt;tag&g' +
    't; lazy'#10'p|fontSize=15;leading=18.0;alignment=justify;rightInde' +
    'nt=15;spaceBefore=5;underlineWidth=0.05*F||lines and no'#194#160'b' +
    'reak it &lt;tag&gt; jumps brown to jumps lazy and table'#10'img|40' +
    '|40|proportional|RIGHT'#10'kt'#10'anchor|spot'#10'}'#10'p|fontSize' +
    '=10;leading=12.0;alignment=justify;firstLineIndent=12;spaceBefore=' +
    '5;spaceAfter=6;autoLeading=off;spaceShrinkage=0;linkUnderline=1||&' +
    'lt;tag&gt;<greek>abc</greek> splitting jumps caf'#195#169' paragra' +
    'ph reportlab words<onDraw name="dot" label="ab"/> '#10'anchor|spot' +
    #10'p|fontSize=10;leading=12.0;alignment=left;spaceBefore=5;underli' +
    'neOffset=-1||<span backColor="rgb(10,200,30)">splitting</span><str' +
    'ike><b>Typography justification,</b> paper</strike> <nobr><u color' +
    '="navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">un'#194 +
    #173'be'#194#173'liev'#194#173'able &lt;tag&gt; na'#195#175've is r' +
    'eportlab dog. Typography</u> un'#194#173'be'#194#173'liev'#194#173 +
    'able</nobr> of<img src="pygold.png" width="10%" height="50%"/> <i>' +
    'it fox letters words</i> caf'#195#169' to and un'#194#173'be'#194#173 +
    'liev'#194#173'able fox<br/>lazy lines<img src="pygold.png"/> parag' +
    'raph Quick un'#194#173'be'#194#173'liev'#194#173'able caf'#195#169 +
    ' na'#195#175've justification, page brown ';
    Sum: '0aeacaf3b5fbecad81651fb0d8181113'),
    (Name: 'story62'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'cond|100'#10'p|fon' +
    'tSize=10;leading=12.0;fontName=Times-Roman;spaceAfter=9;backColor=' +
    'red;linkUnderline=1||<i>brown reportlab internationalisation</i> <' +
    'super><u color="blue" width="0.1*F" offset="-0.2*f" kind="double" ' +
    'gap="1">an reportlab</u> fox</super> <strong><em><a href="mailto:a' +
    '@example.com" color="#336699">words and hy'#194#173'phen'#194#173'a' +
    'tion it</a> hy'#194#173'phen'#194#173'ation</em></strong> <u color' +
    '="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap=' +
    '"1">over table a</u> Quick splitting the dog.<img src="pygold.png"' +
    '/> <b>and Typography</b> &lt;tag&gt;<i>paragraph the hy'#194#173'p' +
    'hen'#194#173'ation</i>Typography it jumps reportlab Typography no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation a lazy Typography '#226#130 +
    #172'5 in <span backColor="red">and letters '#226#130#172'5 brown</' +
    'span> Quick jumps reportlab jumps over paper <i>over '#226#130#172 +
    '5 brown</i> jumps 3.14 splitting &amp; the lines no'#194#160'break' +
    ' justification, and<br/> <b>to document to '#226#130#172'5 documen' +
    't document dog.</b> '#10'list|bulletType=A;leftIndent=25;bulletCol' +
    'or=#336699;bulletFormat=%s);spaceBefore=6;spaceAfter=8'#10'item||b' +
    'ulletType=A;leftIndent=30'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;strikeWidth=1;strikeOffset=2;strikeGap=2||&amp; reportlab no'#194 +
    #160'break the un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173 +
    'phen'#194#173'ation'#10'p|fontSize=10;leading=12.0;allowWidows=0;u' +
    'nderlineWidth=0.05*F||internationalisation '#226#130#172'5 un'#194 +
    #173'be'#194#173'liev'#194#173'able na'#195#175've page words WWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|fontSize=10;leading=12.0;strike' +
    'Width=1;strikeOffset=2;strikeGap=2||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx no'#194#160'break &amp; paper hy'#194 +
    #173'phen'#194#173'ation the over'#10'}'#10'item|7|'#10'p|fontSize=' +
    '15;leading=18.0;leftIndent=10||<para align="right" fg="blue" size=' +
    '"9" lindent="+5"><i><b>reportlab un'#194#173'be'#194#173'liev'#194 +
    #173'able document words reportlab table document over</b> brown</i' +
    '> </para>'#10'p|fontSize=12;leading=14.399999999999999;bulletInden' +
    't=0;bulletAnchor=numeric;leftIndent=20|-|it page letters<seq id="x' +
    '"/> an table and lines it lines paper<img src="pygold.png"/> '#10'p' +
    '|fontSize=10;leading=12.0;fontName=Helvetica;borderPadding=2 5;bul' +
    'letIndent=4;bulletAnchor=numeric;leftIndent=20|'#226#128#162'|over' +
    ' dog. un'#194#173'be'#194#173'liev'#194#173'able reportlab and 3.1' +
    '4'#10'}'#10'p|fontSize=8;leading=9.6;alignment=justify||the splitt' +
    'ing document'#10'}'#10'list|bulletType=i;leftIndent=25;bulletAlign' +
    '=right;bulletDir=rtl;rightIndent=20;bulletFontSize=8;bulletOffsetY' +
    '=-2'#10'p|fontSize=10;leading=12.0;fontName=Times-Roman||<span bac' +
    'kColor="#336699">over justification, Typography</span> '#10'}'#10'p' +
    '|fontSize=15;leading=18.0;spaceAfter=6;spaceShrinkage=0.1;keepWith' +
    'Next=1;bulletIndent=4;bulletAnchor=middle;leftIndent=20|-|<super>l' +
    'ines Typography lazy '#226#130#172'5 the and</super> '#10'p|fontSi' +
    'ze=15;leading=18.0;alignment=justify;keepWithNext=1||<nobr>dog. do' +
    'cument to caf'#195#169' over</nobr> '#10'p|fontSize=10;leading=12.' +
    '0;alignment=justify;spaceBefore=5;autoLeading=max;endDots= .;justi' +
    'fyLastLine=3;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|fox' +
    ' Quickhy'#194#173'phen'#194#173'ation an table over splitting to p' +
    'aper'#10'p|fontSize=10;leading=12.0;allowWidows=0;keepWithNext=1||' +
    'an brown paragraph un'#194#173'be'#194#173'liev'#194#173'able abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij 3.14'#10'p|fontSize=15;leading=18.0;alignment' +
    '=center;fontName=Courier;leftIndent=10;spaceAfter=9;spaceShrinkage' +
    '=0.1;underlineWidth=0.05*F||hy'#194#173'phen'#194#173'ation hy'#194 +
    #173'phen'#194#173'ation to reportlab xxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx Quick a to justification, brown ov' +
    'er Typography fox';
    Sum: '383678f84da89d7dc4e2c62caf79e480'),
    (Name: 'story63'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'p|fontSize=8;leadi' +
    'ng=9.6;fontName=Helvetica;borderColor=red;borderWidth=1;borderRadi' +
    'us=3;allowWidows=0;splitLongWords=0;spaceShrinkage=0;strikeWidth=1' +
    ';strikeOffset=2;strikeGap=2||<u color="blue" width="0.1*F" offset=' +
    '"-0.2*f" kind="double" gap="1"><strong><em>it splitting caf'#195#169 +
    '</em></strong> of</u> reportlab internationalisation and reportlab' +
    ' lazy<unichar code="0x20ac"/><b>justification,</b> <strong><em>laz' +
    'y hy'#194#173'phen'#194#173'ation letters na'#195#175've the in</e' +
    'm></strong> <span backColor="blue">document</span> &amp; &amp; fox' +
    ' paper to in paragraph dog.<seq id="x"/> <font face="Courier">no'#194 +
    #160'break over page lines hy'#194#173'phen'#194#173'ation lazy</fo' +
    'nt>fox table it internationalisation in 3.14 is<unichar name="gree' +
    'k small letter alpha"/> <link href="#here" underline="1" ucolor="r' +
    'gb(10,200,30)"><u color="navy" width="0.1*F" offset="-0.2*f" kind=' +
    '"double" gap="1">internationalisation &lt;tag&gt; to jumps</u> int' +
    'ernationalisation</link> <link href="#here" underline="1" ucolor="' +
    'blue">a it words over splitting</link> a paragraph caf'#195#169' t' +
    'able paper no'#194#160'break paragraph<unichar name="greek small l' +
    'etter alpha"/>over a Quick words Typography hy'#194#173'phen'#194#173 +
    'ation internationalisation<greek>abc</greek>'#10'kt'#10'p|fontSize' +
    '=10;leading=12.0;justifyLastLine=3||jumps hy'#194#173'phen'#194#173 +
    'ation no'#194#160'break document no'#194#160'break a to splitting ' +
    'is lazy document paper lazy caf'#195#169' of it paper un'#194#173'b' +
    'e'#194#173'liev'#194#173'able brown jumps Quick brown table Typogr' +
    'aphy a Quick words '#226#130#172'5 &lt;tag&gt; lines &lt;tag&gt; i' +
    't caf'#195#169' paragraph '#226#130#172'5 to table jumps internati' +
    'onalisation brown words no'#194#160'break it justification, table ' +
    'a splitting paragraph it no'#194#160'break in &amp; &amp; internat' +
    'ionalisation Typography internationalisation over is over table'#10 +
    'p|fontSize=10;leading=12.0;spaceAfter=9;underlineWidth=0.05*F||it ' +
    'dog. lazy to '#226#130#172'5 is '#10'p|fontSize=15;leading=18.0;fo' +
    'ntName=Times-Roman;autoLeading=off;borderColor=red;borderWidth=1;b' +
    'orderRadius=3;justifyLastLine=3||<para align="right" fg="blue" siz' +
    'e="9" lindent="+5">the fox Typography internationalisation and &am' +
    'p; lines and it splitting it and</para>'#10'}'#10'pbne|one'#10'p|f' +
    'ontSize=15;leading=18.0;alignment=justify;fontName=Helvetica-Bold;' +
    'rightIndent=15;spaceAfter=6;autoLeading=off;allowOrphans=1;bulletI' +
    'ndent=4;bulletAnchor=middle;leftIndent=20|-|<u color="red" width="' +
    '0.1*F" offset="-0.2*f" kind="double" gap="1">words it in</u> '#10'p' +
    '|fontSize=8;leading=9.6;alignment=center;leftIndent=25;spaceAfter=' +
    '6;borderColor=red;borderWidth=1;borderRadius=3;allowWidows=0||para' +
    'graph lines is over'#10'p|fontSize=12;leading=14.399999999999999;j' +
    'ustifyLastLine=3;keepWithNext=1||<bullet color="red" indent="3">a<' +
    'b>b</b></bullet><i>is lines</i> <strong><em><i>caf'#195#169' no'#194 +
    #160'break</i> Typography</em></strong> <b>hy'#194#173'phen'#194#173 +
    'ation</b> '#10'p|fontSize=12;leading=14.399999999999999||<bullet c' +
    'olor="red" indent="3">a<b>b</b></bullet>'#226#130#172'5';
    Sum: '1f8a00bac9131113c34c72663bb43b00'),
    (Name: 'story64'; Spec:
    'doc|220|500|72,72,72,72|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;alignment=right;rightIndent=15;spaceAfter=' +
    '6;splitLongWords=0;justifyBreaks=1||<para align="right" fg="blue" ' +
    'size="9" lindent="+5">Typography un'#194#173'be'#194#173'liev'#194 +
    #173'able lines un'#194#173'be'#194#173'liev'#194#173'able page of ' +
    'Typography caf'#195#169' caf'#195#169' internationalisation it abc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghij to document paragraph 3.14 an &lt;tag&gt; ju' +
    'stification, fox words letters justification, fox brown reportlab ' +
    'is words &amp; Quick paragraph</para>'#10'p|fontSize=15;leading=18' +
    '.0;alignment=center;spaceBefore=5;borderPadding=2 5;allowWidows=0;' +
    'spaceShrinkage=0.1||<font color="#336699" size="0.2in"><b>fox lazy' +
    ' page to page 3.14 na'#195#175've brown</b> lines</font> to '#226#130 +
    #172'5 document lineslines dog.document fox splitting &amp; it line' +
    'sfox paragraph letters is &amp; dog.<br/> internationalisation in ' +
    '<span backColor="#336699"><font face="times">of justification,</fo' +
    'nt> and</span> fox '#226#130#172'5 is paper caf'#195#169'<img src=' +
    '"pygold.png" width="20" height="15" valign="3"/> <sub rise="3" siz' +
    'e="70%"><strong><em>internationalisation splitting reportlab inter' +
    'nationalisation lines un'#194#173'be'#194#173'liev'#194#173'able Q' +
    'uick</em></strong> '#226#130#172'5</sub> 3.14 words<i><font face="' +
    'Helvetica-Bold">justification, lazy it fox jumps page lines</font>' +
    ' na'#195#175've</i> <span backColor="blue"><b>the splitting '#226#130 +
    #172'5 page '#226#130#172'5</b> paragraph</span>Quick lazy splittin' +
    'g and Typography<seq id="x"/> '#10'p|fontSize=15;leading=18.0;alig' +
    'nment=justify;fontName=Helvetica;firstLineIndent=12;allowWidows=0;' +
    'justifyLastLine=3||<sub rise="3" size="70%">fox Typography the jum' +
    'ps justification, 3.14 jumps paper</sub>'#10'kt'#10'anchor|spot'#10 +
    'pre|fontSize=15;leading=18.0;textColor=#336699;underlineWidth=2|li' +
    'ne 0~  line 1~    line 2~      line 3~        line 4~          lin' +
    'e 5~            line 6~              line 7'#10'img|300|200|percen' +
    'tage|RIGHT'#10'}'#10'kt'#10'sp|0|40'#10'p|fontSize=10;leading=12.0' +
    ';alignment=center;leftIndent=10;spaceBefore=5;borderColor=red;bord' +
    'erWidth=1;borderRadius=3;borderPadding=1 2 3 4;endDots= .;bulletIn' +
    'dent=0;bulletAnchor=numeric;leftIndent=20|12.5|lines'#10'}'#10'p|f' +
    'ontSize=15;leading=18.0;alignment=center;keepWithNext=1||to docume' +
    'nt paper&amp; Typography jumps<onDraw name="dot" label="ab"/> '#10 +
    'p|fontSize=10;leading=12.0;borderColor=rgb(10,200,30);borderWidth=' +
    '1.5;keepWithNext=1||na'#195#175've an a hy'#194#173'phen'#194#173'a' +
    'tion dog. to 3.14 '#10'p|fontSize=8;leading=9.6;alignment=justify;' +
    'rightIndent=15;textColor=#336699;backColor=rgb(10,200,30)||splitti' +
    'ng to un'#194#173'be'#194#173'liev'#194#173'able to the no'#194#160 +
    'break na'#195#175've of an internationalisation splitting '#226#130 +
    #172'5 ';
    Sum: '0f4b94993ceeafa9d081c79f693e4c6e'),
    (Name: 'story65'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=8;leading=9.6;alignment=j' +
    'ustify||justification,'#10'p|fontSize=15;leading=18.0;alignment=ju' +
    'stify;allowWidows=0;allowOrphans=1||<u color="red" width="0.1*F" o' +
    'ffset="-0.2*f" kind="double" gap="1">un'#194#173'be'#194#173'liev'#194 +
    #173'able of hy'#194#173'phen'#194#173'ation</u> <a href="document:' +
    'here" color="#336699">jumps and</a>an brown words paragraph fox<on' +
    'Draw name="dot" label="ab"/> no'#194#160'break caf'#195#169' lines' +
    ' over jumps paragraph <b>na'#195#175've</b> and it letters caf'#195 +
    #169' over toreportlab<a name="here"/><u color="green" width="0.1*F' +
    '" offset="-0.2*f" kind="double" gap="1"><strike>un'#194#173'be'#194 +
    #173'liev'#194#173'able lines paper Quick lazy</strike> table</u> <' +
    'a href="mailto:a@example.com" color="red"><link href="#here" under' +
    'line="1" ucolor="green">the no'#194#160'break</link> jumps</a> <u ' +
    'color="green" width="0.1*F" offset="-0.2*f" kind="double" gap="1">' +
    'paper page Quick hy'#194#173'phen'#194#173'ation hy'#194#173'phen'#194 +
    #173'ation &amp; reportlab</u>paper<i><font face="times">document</' +
    'font> of</i> brown fox jumps <a href="document:here" color="green"' +
    '>letters fox Typography caf'#195#169' paragraph paper hy'#194#173'p' +
    'hen'#194#173'ation a</a> <u>caf'#195#169' caf'#195#169' brown</u> ' +
    '<u>it words no'#194#160'break splitting lazy Typography letters</u' +
    '> '#10'p|fontSize=12;leading=14.399999999999999;alignment=left;aut' +
    'oLeading=off;endDots=.||paragraph na'#195#175've internationalisat' +
    'ion fox words lines<br/> splitting splitting page jumps overand<i>' +
    'it and caf'#195#169'</i><i><span backColor="#336699">&amp; over na' +
    #195#175've</span> reportlab</i> fox an a brown justification, lazy' +
    '<br/> <u>the a the</u> <strike>na'#195#175've page un'#194#173'be'#194 +
    #173'liev'#194#173'able</strike> <nobr>3.14 words Quick caf'#195#169 +
    ' no'#194#160'break over</nobr> to a un'#194#173'be'#194#173'liev'#194 +
    #173'able <b><strike>lines 3.14 an and no'#194#160'break</strike> t' +
    'o</b><strike>internationalisation is of justification, page fox</s' +
    'trike> caf'#195#169' caf'#195#169' table justification, Typography' +
    ' an brown jumps<a name="here"/>a &lt;tag&gt; splitting hy'#194#173 +
    'phen'#194#173'ation of<onDraw name="dot" label="ab"/> '#10'p|fontS' +
    'ize=10;leading=12.0;alignment=left;fontName=Helvetica;leftIndent=2' +
    '5;firstLineIndent=-8;allowOrphans=1||un'#194#173'be'#194#173'liev'#194 +
    #173'able page paper Quick over <link href="#here" underline="1" uc' +
    'olor="#336699">an document 3.14</link> na'#195#175've na'#195#175'v' +
    'e splitting jumps itbrown na'#195#175've lines hy'#194#173'phen'#194 +
    #173'ation of no'#194#160'break<unichar code="0x20ac"/> <sub rise="' +
    '3" size="70%"><nobr>3.14</nobr> justification,</sub> <strong><em><' +
    'i>lazy lines</i> un'#194#173'be'#194#173'liev'#194#173'able</em></' +
    'strong><i>'#226#130#172'5 '#226#130#172'5 hy'#194#173'phen'#194#173 +
    'ation Typography an paper fox</i>in in &lt;tag&gt; '#10'p|fontSize' +
    '=15;leading=18.0;alignment=center;spaceBefore=12;textColor=navy||W' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW table'#10'img|||direct|LEFT'#10'i' +
    'mg|300|200|percentage|CENTER';
    Sum: '232f1d16f7b42ccf0fea02837f451a7b'),
    (Name: 'story66'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'list|bulletType' +
    '=1;leftIndent=18;bulletFormat=%s.;bulletDedent=auto'#10'p|fontSize' +
    '=8;leading=9.6;alignment=justify;leftIndent=10;allowWidows=0;strik' +
    'eWidth=1;strikeOffset=2;strikeGap=2||<para align="right" fg="blue"' +
    ' size="9" lindent="+5"><strong><em>splitting in lazy paper &lt;tag' +
    '&gt;</em></strong> <nobr><strike>letters the table</strike> lines<' +
    '/nobr> <strike>fox page un'#194#173'be'#194#173'liev'#194#173'able' +
    ' justification, in</strike> and justification, paragraph justifica' +
    'tion, Quick na'#195#175've </para>'#10'}'#10'pre|fontSize=8;leadin' +
    'g=9.6;rightIndent=15|line 0~  line 1~    line 2~      line 3'#10'p' +
    're|fontSize=8;leading=9.6|line 0~  line 1~    line 2'#10'pb|two'#10 +
    'p|fontSize=10;leading=12.0;fontName=Times-Roman;spaceBefore=12;spa' +
    'ceAfter=6;justifyBreaks=1||words document an caf'#195#169' and to ' +
    '&lt;tag&gt; of letters &amp; over it justification, na'#195#175've' +
    ' lazy lazy &amp; dog. and table to document and un'#194#173'be'#194 +
    #173'liev'#194#173'able &amp; over paper justification, document 3.' +
    '14 na'#195#175've and an and jumps to paper 3.14 the a Quick of it' +
    ' it a document Typography an the it Typography and hy'#194#173'phe' +
    'n'#194#173'ation xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxx &lt;tag&gt; caf'#195#169' reportlab justification, un'#194 +
    #173'be'#194#173'liev'#194#173'able is reportlab'#10'sp|0|12'#10'p|' +
    'fontSize=10;leading=12.0;alignment=center;allowWidows=0;underlineC' +
    'olor=rgb(10,200,30);strikeColor=red||page of in caf'#195#169' to l' +
    'ines internationalisation no'#194#160'break in dog. an no'#194#160 +
    'break'#10'p|fontSize=12;leading=14.399999999999999;alignment=justi' +
    'fy;fontName=Courier;leftIndent=10;rightIndent=10;firstLineIndent=-' +
    '8;textColor=green;backColor=red;allowOrphans=1;spaceShrinkage=0.1|' +
    '|&lt;tag&gt; brown jumps '#226#130#172'5 WWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWW';
    Sum: 'ab26e80e4d11af0cc42a4a7c616fe045'),
    (Name: 'story67'; Spec:
    'doc|220|500|72,72,72,72|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'img|300|200|percenta' +
    'ge|CENTER'#10'anchor|spot'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;firstLineIndent=12;underlineColor=green;str' +
    'ikeColor=red||letters '#226#130#172'5 document words Quick reportl' +
    'ab dog. an Quick an reportlab table and words Quick dog. Typograph' +
    'yTypography na'#195#175've caf'#195#169' fox table it <i>jumps jus' +
    'tification, lazy brown hy'#194#173'phen'#194#173'ation brown Quick' +
    ' in</i>'#10'pre|fontSize=10;leading=12.0;underlineOffset=-1|line 0' +
    '~  line 1~    line 2~      line 3~        line 4~          line 5~' +
    '            line 6~              line 7';
    Sum: '36ce31b598fd14a78c29f2e279925a41'),
    (Name: 'story68'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'anchor|spot'#10'inde' +
    'nt|15|10'#10'p|fontSize=10;leading=12.0;fontName=Courier;leftInden' +
    't=10;splitLongWords=0;spaceShrinkage=0.1;underlineColor=#336699;st' +
    'rikeColor=red||<u>over the</u> page caf'#195#169' letters splittin' +
    'g un'#194#173'be'#194#173'liev'#194#173'able paragraph na'#195#175 +
    've jumps words 3.14 words justification, paper over hy'#194#173'ph' +
    'en'#194#173'ation<seq/> '#10'indent|-15|-10'#10'pre|fontSize=10;le' +
    'ading=12.0;autoLeading=min|line 0~  line 1~    line 2~      line 3' +
    '~        line 4~          line 5~            line 6'#10'npt|one'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=right;leftInden' +
    't=25;autoLeading=off;textColor=green;borderColor=red;borderWidth=1' +
    ';borderRadius=3;allowWidows=0;endDots= .;splitLongWords=0;justifyB' +
    'reaks=1||&amp; jumps paper it lazy '#226#130#172'5 of fox over laz' +
    'y lazy 3.14'#10'list|bulletType=I;leftIndent=25;start=9;bulletForm' +
    'at=%s);bulletAlign=right;bulletFontSize=8;bulletOffsetY=-2'#10'p|f' +
    'ontSize=10;leading=12.0;leftIndent=25;borderColor=red;borderWidth=' +
    '1.5||<nobr><strike>dog. of over</strike> an</nobr> '#10'list|bulle' +
    'tType=1;leftIndent=18;start=5;bulletFormat=%s.;bulletFontSize=8;bu' +
    'lletOffsetY=-2'#10'p|fontSize=10;leading=12.0;spaceAfter=6||paragr' +
    'aph internationalisation to '#226#130#172'5 paragraph and over un'#194 +
    #173'be'#194#173'liev'#194#173'able to no'#194#160'break jumps un'#194 +
    #173'be'#194#173'liev'#194#173'able un'#194#173'be'#194#173'liev'#194 +
    #173'able paper na'#195#175've xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxx'#10'item|7|'#10'p|fontSize=15;leading=18.' +
    '0;spaceShrinkage=0.1||of and na'#195#175've fox the it'#10'}'#10'p' +
    '|fontSize=10;leading=12.0;allowWidows=0||<u><u>paper brown paper p' +
    'aragraph jumps</u> an</u><super>brown na'#195#175've '#226#130#172 +
    '5</super>no'#194#160'break of no'#194#160'break of internationalis' +
    'ation document paragraph&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'item' +
    '||'#10'p|fontSize=12;leading=14.399999999999999;alignment=right;ju' +
    'stifyBreaks=1||Quick to lines to<img src="pygold.png"/> <i>letters' +
    ' hy'#194#173'phen'#194#173'ation '#226#130#172'5 lazy</i> '#10'p|f' +
    'ontSize=12;leading=14.399999999999999||un'#194#173'be'#194#173'lie' +
    'v'#194#173'able letters caf'#195#169'&alpha;&nbsp;&#65;&#x42;&nosu' +
    'ch;Quick fox 3.14 caf'#195#169' splitting words<unichar name="gree' +
    'k small letter alpha"/>'#10'}'#10'list|bulletType=A;leftIndent=18;' +
    'start=2;bulletFormat=%s.'#10'p|fontSize=8;leading=9.6;leftIndent=2' +
    '5;spaceBefore=5||<super>un'#194#173'be'#194#173'liev'#194#173'able' +
    ' it</super> '#226#130#172'5 paper over letters paper <b>words un'#194 +
    #173'be'#194#173'liev'#194#173'able the Quick hy'#194#173'phen'#194 +
    #173'ation caf'#195#169'</b> un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble<img src="pygold.png" width="20" height="15" valign="-20%"/> Qu' +
    'ick an to paragraph Typography un'#194#173'be'#194#173'liev'#194#173 +
    'able the '#10'item||bulletType=A;leftIndent=30'#10'p|fontSize=10;l' +
    'eading=12.0||paper lazy paper 3.14 to and'#10'p|fontSize=10;leadin' +
    'g=12.0;fontName=Helvetica||of brown Quick letters an to '#10'}'#10 +
    'p|fontSize=10;leading=12.0;underlineColor=green;strikeColor=red||<' +
    'para align="right" fg="blue" size="9" lindent="+5">justification, ' +
    '&lt;tag&gt; brown un'#194#173'be'#194#173'liev'#194#173'able docum' +
    'ent to justification, an<a name="here"/> 3.14 &lt;tag&gt; '#226#130 +
    #172'5 &lt;tag&gt; paper table &lt;tag&gt; </para>'#10'}'#10'}'#10'i' +
    'tem|7|'#10'p|fontSize=10;leading=12.0||<i>na'#195#175've Quick</i>' +
    ' <font face="times">an &amp; reportlab</font> internationalisation' +
    ' un'#194#173'be'#194#173'liev'#194#173'able caf'#195#169' '#10'}'#10 +
    'p|fontSize=10;leading=12.0;autoLeading=off;borderColor=#336699;bor' +
    'derWidth=1.5||of lines na'#195#175've words Typography lazy of pag' +
    'e and caf'#195#169' document justification, dog. page lines'#10'it' +
    'em||'#10'p|fontSize=12;leading=14.399999999999999||hy'#194#173'phe' +
    'n'#194#173'ation <i>brown over the justification, justification,</' +
    'i> '#10'}'#10'}'#10'kif|150|60|shrink'#10'p|fontSize=15;leading=18' +
    '.0;justifyLastLine=3;justifyBreaks=1||<b>it lazy lines caf'#195#169 +
    ' caf'#195#169' words un'#194#173'be'#194#173'liev'#194#173'able</b' +
    '> <i><strike>table the Quick</strike> &lt;tag&gt;</i> <sub rise="3' +
    '" size="70%"><b>justification, splitting &lt;tag&gt; the words un'#194 +
    #173'be'#194#173'liev'#194#173'able</b> Typography</sub> '#10'}'#10 +
    'p|fontSize=10;leading=12.0;leftIndent=10;firstLineIndent=-8;autoLe' +
    'ading=off;borderColor=navy;borderWidth=1.5||<bullet color="red" in' +
    'dent="3">a<b>b</b></bullet><b><u>page lazy paper un'#194#173'be'#194 +
    #173'liev'#194#173'able justification, splitting is</u> a</b>table ' +
    'paper internationalisation fox over lazy 3.14 of <b><super>lines c' +
    'af'#195#169' and justification, jumps brown '#226#130#172'5</super' +
    '> dog.</b> fox table fox un'#194#173'be'#194#173'liev'#194#173'abl' +
    'eQuick splitting justification, 3.14 document table paper '#10'pre' +
    '|fontSize=12;leading=14.399999999999999;spaceBefore=12|line 0~  li' +
    'ne 1';
    Sum: 'd6d0aca99f7dbba26cdd2089798f9154'),
    (Name: 'story69'; Spec:
    'doc|300|300|72,72,72,72|0'#10'sp|0|12'#10'p|fontSize=10;leading=12' +
    '.0;alignment=center;borderColor=red;borderWidth=1;borderRadius=3;a' +
    'llowWidows=0;splitLongWords=0||<bullet color="red" indent="3">a<b>' +
    'b</b></bullet><font face="times">caf'#195#169' an lazy lazy</font>' +
    ' Typography it an paper a paper reportlab it<unichar name="greek s' +
    'mall letter alpha"/> '#10'p|fontSize=8;leading=9.6;alignment=justi' +
    'fy;fontName=Helvetica-Bold;rightIndent=10;spaceAfter=9;autoLeading' +
    '=max;allowWidows=0;underlineOffset=-1||&lt;tag&gt; the lazy Quick'#10 +
    'p|fontSize=8;leading=9.6;alignment=justify;firstLineIndent=-8;auto' +
    'Leading=min;textColor=#336699;borderColor=navy;borderWidth=1.5;jus' +
    'tifyBreaks=1;spaceShrinkage=0;strikeWidth=1;strikeOffset=2;strikeG' +
    'ap=2;linkUnderline=1||<para align="right" fg="blue" size="9" linde' +
    'nt="+5">brown splitting &lt;tag&gt; jumps is in no'#194#160'break ' +
    'fox brown na'#195#175've justification, it lines is dog. words jus' +
    'tification, to no'#194#160'break splitting letters caf'#195#169' W' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW un'#194#173'be'#194#173'liev'#194 +
    #173'able of lines letters brown &lt;tag&gt; a document an a docume' +
    'nt dog. letters it dog. page '#226#130#172'5 page 3.14 and documen' +
    't dog. to na'#195#175've jumps a 3.14 hy'#194#173'phen'#194#173'at' +
    'ion is is brown fox reportlab paper paragraph no'#194#160'break do' +
    'cument &amp;</para>'#10'p|fontSize=10;leading=12.0;fontName=Helvet' +
    'ica;rightIndent=15||fox and over dog.<b><strike>justification, a b' +
    'rown to 3.14 a document it</strike> jumps</b> and jumps jumps &lt;' +
    'tag&gt; splitting splitting 3.14 paragraph<seq id="x"/> no'#194#160 +
    'break paper over paragraph <span backColor="green">un'#194#173'be'#194 +
    #173'liev'#194#173'able lines lazy internationalisation fox words &' +
    'lt;tag&gt; in</span> ';
    Sum: 'b16d705a7bcf6fb81e9a81d4d78cfd20'),
    (Name: 'story70'; Spec:
    'doc|400|250|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=right;textColor=#336699;allowWidows=0;bulletIndent=' +
    '0;bulletAnchor=start;leftIndent=20|12.5|internationalisation a ove' +
    'r Typography caf'#195#169' justification, hy'#194#173'phen'#194#173 +
    'ation letters abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghij the Quick hy'#194#173'phen'#194 +
    #173'ation is'#10'sp|0|12'#10'p|fontSize=12;leading=14.399999999999' +
    '999;fontName=Helvetica;borderColor=blue;borderWidth=1.5;borderPadd' +
    'ing=3;allowWidows=0;textTransform=lowercase||document in 3.14 para' +
    'graph un'#194#173'be'#194#173'liev'#194#173'able <b><strong><em>in' +
    ' an</em></strong> splitting</b> <span backColor="navy"><strike>wor' +
    'ds page words hy'#194#173'phen'#194#173'ation</strike> paragraph</' +
    'span> page splitting <nobr><i>reportlab caf'#195#169' it</i> parag' +
    'raph</nobr> <font color="green" size="14"><sub rise="3" size="70%"' +
    '>table jumps over caf'#195#169' fox table un'#194#173'be'#194#173'l' +
    'iev'#194#173'able over</sub> the</font> jumps hy'#194#173'phen'#194 +
    #173'ation in over fox over justification, hy'#194#173'phen'#194#173 +
    'ation<seq/> <nobr>lines justification, lazy the letters splitting ' +
    'it</nobr> table and an na'#195#175've <font face="times">an &amp;<' +
    '/font> no'#194#160'break 3.14 '#226#130#172'5 and justification, t' +
    'he lines an words is na'#195#175've splitting of jumps un'#194#173 +
    'be'#194#173'liev'#194#173'able'#10'p|fontSize=12;leading=14.399999' +
    '999999999;leftIndent=25;firstLineIndent=-8;autoLeading=min;backCol' +
    'or=blue||un'#194#173'be'#194#173'liev'#194#173'able letters justif' +
    'ication, in splitting and 3.14 brown is table caf'#195#169' it'#10 +
    'p|fontSize=10;leading=12.0;alignment=center;fontName=Times-Roman;l' +
    'eftIndent=25;spaceAfter=9||letters document over a table and lines' +
    ' lazy it splitting an and an page 3.14 brown splitting the table r' +
    'eportlab 3.14 lazy no'#194#160'break an un'#194#173'be'#194#173'li' +
    'ev'#194#173'able Quick letters of justification, fox of of no'#194 +
    #160'break table caf'#195#169' reportlab paragraph Quick and lazy i' +
    'n lines no'#194#160'break document words a of Typography 3.14 to j' +
    'ustification, brown Typography over paper letters 3.14 &amp; in ju' +
    'stification,';
    Sum: '8e35bf25c4553df8b92537337a638e56'),
    (Name: 'story71'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'sp|0|5'#10'list' +
    '|bulletType=bullet;leftIndent=18;start='#226#128#162' -'#10'p|font' +
    'Size=10;leading=12.0;spaceBefore=5||<bullet color="red" indent="3"' +
    '>a<b>b</b></bullet>paper paper over'#10'item|square|bulletType=bul' +
    'let;leftIndent=30'#10'p|fontSize=10;leading=12.0;firstLineIndent=1' +
    '2;underlineColor=#336699;strikeColor=red||<u>justification, dog. t' +
    'able fox '#226#130#172'5 '#226#130#172'5 jumps justification,</u> ' +
    #10'}'#10'p|fontSize=10;leading=12.0;backColor=navy;allowOrphans=1|' +
    '|<para align="right" fg="blue" size="9" lindent="+5">paper jumps a' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghij internationalisation table an over reportl' +
    'ab lazy &lt;tag&gt; Quick lazy lines Typography &lt;tag&gt; fox</p' +
    'ara>'#10'p|fontSize=10;leading=12.0;leftIndent=10||letters dog. &l' +
    't;tag&gt; reportlab na'#195#175've justification, it justification' +
    ', is an a lines caf'#195#169' lazy words'#10'}'#10'p|fontSize=15;l' +
    'eading=18.0;alignment=left;fontName=Helvetica;rightIndent=10;first' +
    'LineIndent=-8;spaceAfter=6;borderColor=red;borderWidth=1;borderRad' +
    'ius=3;spaceShrinkage=0.1||<sub rise="3" size="70%">document jumps ' +
    'paper justification, it</sub> <super>lines</super> <b>to caf'#195#169 +
    ' Typography to un'#194#173'be'#194#173'liev'#194#173'able justific' +
    'ation,</b> <u color="#336699" width="0.1*F" offset="-0.2*f" kind="' +
    'double" gap="1"><nobr>un'#194#173'be'#194#173'liev'#194#173'able p' +
    'age splitting of paper</nobr> over</u>reportlab and fox document j' +
    'ustification, '#226#130#172'5 lazy brown<unichar code="0x20ac"/> <' +
    'u>it reportlab document un'#194#173'be'#194#173'liev'#194#173'able' +
    '</u> <strike>internationalisation justification, internationalisat' +
    'ion</strike>'#10'rule|50|2.5|navy|CENTER'#10'p|fontSize=12;leading' +
    '=14.399999999999999;alignment=justify;spaceShrinkage=0.1||a report' +
    'lab<img src="pygold.png" width="10%" height="50%"/> caf'#195#169' ' +
    'over caf'#195#169' lines is the letters'#10'p|fontSize=15;leading=' +
    '18.0;alignment=center;spaceAfter=9;autoLeading=max;endDots=.;split' +
    'LongWords=0;justifyBreaks=1;underlineOffset=-1||table internationa' +
    'lisation no'#194#160'break 3.14 fox an paper Typography paragraph ' +
    #226#130#172'5 the the words dog. words an 3.14 fox letters Quick d' +
    'og. justification, internationalisation jumps lazy paragraph page ' +
    'paper paper fox';
    Sum: '6c82ce17cc02ccef4e48d4513291040e'),
    (Name: 'story72'; Spec:
    'doc|400|250|40,40,30,30|0'#10'anchor|spot'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;leftIndent=25;spaceAfter=6;keepWithNext=1||<p' +
    'ara align="right" fg="blue" size="9" lindent="+5">lines brown a WW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW is fox</para>'#10'p|fontSize=12;le' +
    'ading=14.399999999999999;alignment=justify;fontName=Helvetica;auto' +
    'Leading=min;allowWidows=0||&amp; table no'#194#160'break justifica' +
    'tion, is paper splitting words dog. fox brown tablena'#195#175've ' +
    'lazy <b><strong><em>a '#226#130#172'5 no'#194#160'break paper</em>' +
    '</strong> paper</b> is brown over lines &lt;tag&gt; in<a name="her' +
    'e"/><u color="red" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">of &amp;</u> <u>hy'#194#173'phen'#194#173'ation Quick words h' +
    'y'#194#173'phen'#194#173'ation '#226#130#172'5</u> <span backColor' +
    '="blue"><font face="times">jumps a dog. caf'#195#169' hy'#194#173'p' +
    'hen'#194#173'ation</font> it</span> paragraph no'#194#160'break '#226 +
    #130#172'5 fox is<span backColor="#336699">dog. document page</span' +
    '><u><sub rise="3" size="70%">fox to an '#226#130#172'5 &amp; repor' +
    'tlab to</sub> is</u><b>reportlab</b> it dog. lines<unichar name="g' +
    'reek small letter alpha"/> internationalisation paragraph and &amp' +
    '; an splitting fox over '#10'img|30|20|direct|CENTER'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;justifyLastLine=3;underlineWidth=0' +
    '.05*F;keepWithNext=1||<font face="Courier">internationalisation is' +
    ' the paper</font> Quick jumps Typography '#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;keepWithNext=1||<font face="Courier">lines &l' +
    't;tag&gt;</font> paragraph &lt;tag&gt; justification, justificatio' +
    'n, '#10'p|fontSize=10;leading=12.0;alignment=justify;firstLineInde' +
    'nt=12;autoLeading=off;endDots= .;justifyBreaks=1||<bullet color="r' +
    'ed" indent="3">a<b>b</b></bullet>lazy dog. no'#194#160'break over ' +
    'internationalisation to Quick un'#194#173'be'#194#173'liev'#194#173 +
    'able ';
    Sum: 'c816b24b39b66b1b8003f0e3dc8e6059'),
    (Name: 'story73'; Spec:
    'doc|220|500|20,30,10,25|1'#10'kt'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=center;firstLineIndent=-8;spaceBefore=5;underlineOffset=-0' +
    '.3*L||words'#10'anchor|spot'#10'}'#10'anchor|spot'#10'indent|15|10' +
    #10'p|fontSize=8;leading=9.6;alignment=right;fontName=Times-Roman;s' +
    'paceBefore=12;borderColor=red;borderWidth=1;borderRadius=3;splitLo' +
    'ngWords=0;spaceShrinkage=0;underlineOffset=-1;bulletIndent=0;bulle' +
    'tAnchor=numeric;leftIndent=20|12.5|over page justification, dog. o' +
    'ver document lines is<greek>abc</greek> <font color="rgb(10,200,30' +
    ')" size="7"><font color="navy" size="7">Quick and of brown &amp;</' +
    'font> lazy</font> caf'#195#169' Typography and document splitting ' +
    'a words and Quick&alpha;&nbsp;&#65;&#x42;&nosuch;the fox Quickdocu' +
    'ment a paragraph caf'#195#169' <nobr>a over un'#194#173'be'#194#173 +
    'liev'#194#173'able justification,</nobr> '#10'indent|-15|-10'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=center||un'#194#173 +
    'be'#194#173'liev'#194#173'able no'#194#160'break in &lt;tag&gt; li' +
    'nes words un'#194#173'be'#194#173'liev'#194#173'able tableis 3.14 ' +
    'paragraph un'#194#173'be'#194#173'liev'#194#173'able<br/> caf'#195 +
    #169' dog.lazy splitting in and na'#195#175've un'#194#173'be'#194#173 +
    'liev'#194#173'ableun'#194#173'be'#194#173'liev'#194#173'able <b><s' +
    'ub rise="3" size="70%">lazy 3.14 paper</sub> no'#194#160'break</b>' +
    ' <span backColor="red">splitting table lazy un'#194#173'be'#194#173 +
    'liev'#194#173'able</span> <b>the lazy in '#226#130#172'5 na'#195#175 +
    've reportlab words</b> <i><link href="#here" underline="1" ucolor=' +
    '"red">paper</link> page</i> dog. &amp; reportlab dog. reportlab ju' +
    'mps of Quickbrown&alpha;&nbsp;&#65;&#x42;&nosuch;<u color="rgb(10,' +
    '200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap="1">jumps' +
    '</u><i>dog. to table</i> &lt;tag&gt; 3.14 justification, an lazy p' +
    'aragraph &lt;tag&gt; and <b>table un'#194#173'be'#194#173'liev'#194 +
    #173'able internationalisation</b> '#10'p|fontSize=10;leading=12.0;' +
    'alignment=justify;leftIndent=25;rightIndent=10;spaceBefore=5;textT' +
    'ransform=uppercase;underlineOffset=-1||reportlab &amp; it letters ' +
    '&lt;tag&gt; caf'#195#169' WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW intern' +
    'ationalisation jumps in in paragraph '#226#130#172'5'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;leftIndent=25;spaceBefore=12;borde' +
    'rColor=#336699;borderWidth=1.5||letters dog. words un'#194#173'be'#194 +
    #173'liev'#194#173'able hy'#194#173'phen'#194#173'ation caf'#195#169 +
    ' it words &lt;tag&gt; document page paragraph'#10'p|fontSize=12;le' +
    'ading=14.399999999999999;alignment=justify;rightIndent=15;firstLin' +
    'eIndent=12;spaceBefore=12;borderColor=red;borderWidth=1;borderRadi' +
    'us=3;allowWidows=0;spaceShrinkage=0.1;underlineWidth=2;bulletInden' +
    't=0;bulletAnchor=start;leftIndent=20|'#226#128#162'|<strike>brown ' +
    'caf'#195#169' splitting un'#194#173'be'#194#173'liev'#194#173'able' +
    ' is justification, dog. in</strike> '#10'p|fontSize=10;leading=12.' +
    '0;fontName=Helvetica;keepWithNext=1||<super>splitting internationa' +
    'lisation no'#194#160'break justification, lazy an the hy'#194#173'p' +
    'hen'#194#173'ation</super> '#10'p|fontSize=8;leading=9.6;allowOrph' +
    'ans=1;keepWithNext=1||an lines a lines in justification, '#10'p|fo' +
    'ntSize=10;leading=12.0;fontName=Courier;leftIndent=10;firstLineInd' +
    'ent=-8;spaceBefore=5;underlineWidth=2||fox a reportlab over<seq/> ' +
    '<strike>na'#195#175've the and paragraph internationalisation the ' +
    'a</strike> 3.14 words Quick fox the no'#194#160'break letters is l' +
    'ines over and na'#195#175've letters<unichar code="0x20ac"/> &amp;' +
    ' of page page no'#194#160'break &lt;tag&gt; in '#10'p|fontSize=10;' +
    'leading=12.0;alignment=center;rightIndent=10||<strike><super>over ' +
    'of paper splitting &amp; in</super> document</strike> &amp; lines ' +
    'over to of letters internationalisation paper a &lt;tag&gt; it tab' +
    'le <font color="navy" size="0.2in">un'#194#173'be'#194#173'liev'#194 +
    #173'able dog. dog.</font> <sub rise="3" size="70%">&amp; caf'#195#169 +
    ' '#226#130#172'5 &lt;tag&gt; lines</sub><span backColor="rgb(10,20' +
    '0,30)">paper over &lt;tag&gt; na'#195#175've Typography paper brow' +
    'n &amp;</span> it<img src="pygold.png" width="10%" height="50%"/> ' +
    '<span backColor="blue">caf'#195#169' letters &amp; words letters r' +
    'eportlab lines '#226#130#172'5</span> the is un'#194#173'be'#194#173 +
    'liev'#194#173'able jumps Quick &lt;tag&gt;lines lines<nobr><a href' +
    '="document:here" color="green">an &amp; &lt;tag&gt; document it</a' +
    '> a</nobr><u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1">a in dog. brown</u> ';
    Sum: '6aa40d927ed588c190200710ee5747c1'),
    (Name: 'story74'; Spec:
    'doc|220|500|40,40,30,30|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=15;lea' +
    'ding=18.0;alignment=justify;backColor=red||WWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWW document'#10'npt|two'#10'kt'#10'p|fontSize=10;leading=1' +
    '2.0;alignment=justify;spaceBefore=5;spaceAfter=6;underlineWidth=0.' +
    '05*F;underlineOffset=-0.3*L||<font color="navy" size="-2">is docum' +
    'ent 3.14 na'#195#175've table fox</font> <u>reportlab and Typograp' +
    'hy</u> paragraph a&alpha;&nbsp;&#65;&#x42;&nosuch;in '#10'anchor|s' +
    'pot'#10'}'#10'sp|0|40'#10'p|fontSize=10;leading=12.0;alignment=lef' +
    't;underlineOffset=-0.3*L||hy'#194#173'phen'#194#173'ation'#10'inde' +
    'nt|15|10'#10'p|fontSize=15;leading=18.0;firstLineIndent=12;spaceAf' +
    'ter=9;textColor=navy;endDots=.;bulletIndent=0;bulletAnchor=start;l' +
    'eftIndent=20|'#226#128#162'|dog. caf'#195#169' '#226#130#172'5 in ' +
    'paragraph in 3.14 hy'#194#173'phen'#194#173'ation 3.14 letters an ' +
    #226#130#172'5 over paragraph dog. a paragraph over words a dog. ta' +
    'ble caf'#195#169' is Quick letters in paper and an 3.14 table lazy' +
    ' fox brown jumps Typography fox hy'#194#173'phen'#194#173'ation of' +
    ' 3.14 a page Typography an hy'#194#173'phen'#194#173'ation in brow' +
    'n caf'#195#169' table reportlab paper document na'#195#175've jump' +
    's dog. justification, words lines caf'#195#169#10'indent|-15|-10'#10 +
    'p|fontSize=10;leading=12.0;firstLineIndent=-8;spaceBefore=5;border' +
    'Color=red;borderWidth=1;borderRadius=3||<strong><em>hy'#194#173'ph' +
    'en'#194#173'ation document &amp; paper na'#195#175've internationa' +
    'lisation</em></strong> ';
    Sum: '52e99dce99fc15c6aa0d0b61812476d4'),
    (Name: 'story75'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=10;lea' +
    'ding=12.0;borderColor=red;borderWidth=1;borderRadius=3;borderPaddi' +
    'ng=1 2 3 4;justifyBreaks=1||paper an is justification, Quick Typog' +
    'raphy words &amp; dog. hy'#194#173'phen'#194#173'ation lazy table ' +
    'to un'#194#173'be'#194#173'liev'#194#173'able an paragraph an it '#226 +
    #130#172'5 document dog. reportlab 3.14 internationalisation over a' +
    ' is to Typography a'#10'p|fontSize=8;leading=9.6;alignment=justify' +
    ';fontName=Times-Roman;leftIndent=10;spaceBefore=5;spaceAfter=6;spl' +
    'itLongWords=0||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW of'#10'pre|fontSi' +
    'ze=8;leading=9.6;alignment=center|line 0~  line 1~    line 2~     ' +
    ' line 3~        line 4~          line 5~            line 6'#10'img' +
    '|300|200|percentage|CENTER'#10'rule|50|2.5|navy|LEFT'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;alignment=right;fontName=Helvetica' +
    '-Bold;leftIndent=25;spaceBefore=5;spaceAfter=9;autoLeading=off;all' +
    'owOrphans=1;justifyLastLine=3||lines'#10'npt|one'#10'p|fontSize=10' +
    ';leading=12.0;leftIndent=25;rightIndent=10;spaceShrinkage=0.1||<bu' +
    'llet color="red" indent="3">a<b>b</b></bullet><u color="navy" widt' +
    'h="0.1*F" offset="-0.2*f" kind="double" gap="1">document over word' +
    's fox page</u> no'#194#160'break internationalisationun'#194#173'b' +
    'e'#194#173'liev'#194#173'able an Quick splitting &amp;'#10'list|bu' +
    'lletType=A;leftIndent=25;bulletColor=green;bulletAlign=numeric'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;allowOrphans=1;underl' +
    'ineColor=green;strikeColor=red||no'#194#160'break jumps &amp;&alph' +
    'a;&nbsp;&#65;&#x42;&nosuch; internationalisation &amp; document un' +
    #194#173'be'#194#173'liev'#194#173'able lazy Quick<greek>abc</greek' +
    '>it '#226#130#172'5 the reportlab <b><super>Typography lazy paper ' +
    'it</super> &lt;tag&gt;</b>'#10'p|fontSize=10;leading=12.0;alignmen' +
    't=right;spaceAfter=6;spaceShrinkage=0.1||<font color="rgb(10,200,3' +
    '0)" size="0.2in">paragraph '#226#130#172'5 splitting 3.14 &lt;tag&' +
    'gt; and lines</font> '#10'p|fontSize=12;leading=14.399999999999999' +
    ';alignment=center;fontName=Helvetica-Bold||dog. words splitting fo' +
    'x paper fox table na'#195#175've internationalisation fox na'#195#175 +
    've lazy and to an'#10'p|fontSize=10;leading=12.0;alignment=right;f' +
    'ontName=Times-Roman;endDots= .;bulletIndent=0;bulletAnchor=numeric' +
    ';leftIndent=20|-|letters WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW the tab' +
    'le no'#194#160'break '#226#130#172'5 of dog. hy'#194#173'phen'#194 +
    #173'ation lines the in Quick Typography lines of'#10'item||'#10'p|' +
    'fontSize=15;leading=18.0;borderColor=blue;borderWidth=1.5||&amp; a' +
    'n over splitting an WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW justificatio' +
    'n,'#10'}'#10'}';
    Sum: 'f7792a995175cb3a830cdf365a7a7205'),
    (Name: 'story76'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'kif|150|120|shrin' +
    'k'#10'p|fontSize=10;leading=12.0;alignment=right;fontName=Times-Ro' +
    'man;spaceBefore=5;spaceAfter=6;endDots= .||<nobr>page hy'#194#173'p' +
    'hen'#194#173'ation document '#226#130#172'5 jumps &lt;tag&gt; inte' +
    'rnationalisation lazy</nobr> '#10'}'#10'p|fontSize=10;leading=12.0' +
    ';alignment=left;spaceBefore=12;justifyLastLine=3;strikeWidth=1;str' +
    'ikeOffset=2;strikeGap=2;keepWithNext=1||<strong><em>&amp; page wor' +
    'ds jumps Typography splitting</em></strong> '#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=left;leftIndent=25;rightIndent=10;autoLeading=' +
    'off;justifyLastLine=3;underlineColor=#336699;strikeColor=red||inte' +
    'rnationalisation it 3.14 dog. hy'#194#173'phen'#194#173'ation dog.' +
    ' lazy na'#195#175've paper 3.14 an &lt;tag&gt; internationalisatio' +
    'n &amp; '#10'p|fontSize=12;leading=14.399999999999999;alignment=ju' +
    'stify;fontName=Courier;firstLineIndent=-8;spaceAfter=6;endDots=.;u' +
    'nderlineColor=rgb(10,200,30);strikeColor=red||<para align="right" ' +
    'fg="blue" size="9" lindent="+5">and abcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij jumps' +
    ' paper an caf'#195#169' of jumps '#226#130#172'5 na'#195#175've ov' +
    'er Typography Quick</para>'#10'npt|one,*,two'#10'p|fontSize=15;lea' +
    'ding=18.0;frameBreakBefore=1||<font color="blue" size="14">over Qu' +
    'ick paragraph &lt;tag&gt; dog. paper 3.14</font>'#10'p|fontSize=15' +
    ';leading=18.0;alignment=left;fontName=Helvetica;textColor=red;endD' +
    'ots=.;linkUnderline=1||3.14 brown an the a document hy'#194#173'ph' +
    'en'#194#173'ation reportlab caf'#195#169' fox brown paragraph brow' +
    'n the 3.14<img src="pygold.png" width="20" height="15" valign="bot' +
    'tom"/> Typography the and dog.<onDraw name="dot" label="ab"/> is j' +
    'ustification, reportlab no'#194#160'break to <b>a hy'#194#173'phen' +
    #194#173'ation lazy page justification, an splitting</b> '#10'p|fon' +
    'tSize=10;leading=12.0;alignment=right;fontName=Times-Roman;firstLi' +
    'neIndent=-8;spaceAfter=6;underlineOffset=-0.3*L||<i>document docum' +
    'ent &lt;tag&gt; reportlab dog.</i>';
    Sum: '528fc93aac4df8228db7ce9850a604ff'),
    (Name: 'story77'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'pre|fontSize=12;le' +
    'ading=14.399999999999999;spaceBefore=5|line 0~  line 1~    line 2~' +
    '      line 3~        line 4'#10'pre|fontSize=15;leading=18.0;space' +
    'Before=5|line 0~  line 1~    line 2~      line 3'#10'p|fontSize=10' +
    ';leading=12.0;textColor=navy;allowOrphans=1;spaceShrinkage=0;keepW' +
    'ithNext=1||brown is hy'#194#173'phen'#194#173'ation Typography na'#195 +
    #175've'#10'p|fontSize=15;leading=18.0;alignment=justify;allowOrpha' +
    'ns=1;keepWithNext=1;bulletIndent=4;bulletAnchor=numeric;leftIndent' +
    '=20|'#226#128#162'|<i>of over is is paper splitting of</i> '#10'p|' +
    'fontSize=8;leading=9.6;justifyLastLine=3||<sub rise="3" size="70%"' +
    '>dog. 3.14 Typography a paper</sub> '#10'img|300|200|percentage|LE' +
    'FT'#10'kif|0|0|overflow'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;alignment=center;firstLineIndent=12;spaceAfter=9;autoLeading=of' +
    'f;borderPadding=3;underlineOffset=-1;linkUnderline=1||<link href="' +
    '#here" underline="1" ucolor="#336699">words paragraph splitting an' +
    'd '#226#130#172'5 a lines and</link> <b>and the table an un'#194#173 +
    'be'#194#173'liev'#194#173'able lines &amp;</b> jumps splitting an ' +
    'internationalisation jumps <strong><em>dog. lines na'#195#175've</' +
    'em></strong> '#226#130#172'5 table lines &amp; and na'#195#175've ' +
    'Quickthe dog. in Quick the '#226#130#172'5page paper over Quick pa' +
    'ragraph<img src="pygold.png" width="10%" height="50%"/><font color' +
    '="green" size="7">paragraph of na'#195#175've Quick of &amp; split' +
    'ting caf'#195#169'</font> <strong><em>to reportlab reportlab and r' +
    'eportlab</em></strong> fox '#226#130#172'5 lines '#226#130#172'5 l' +
    'ines internationalisation Typography '#10'p|fontSize=15;leading=18' +
    '.0;alignment=justify;fontName=Courier;leftIndent=10;spaceBefore=12' +
    ';textColor=navy;backColor=green||<link href="#here" underline="1" ' +
    'ucolor="#336699">table paper</link> <link href="#here" underline="' +
    '1" ucolor="red">reportlab table hy'#194#173'phen'#194#173'ation '#226 +
    #130#172'5 Quick to &amp; brown</link> '#10'}'#10'kt'#10'p|fontSize' +
    '=8;leading=9.6;alignment=left;rightIndent=10;autoLeading=min;allow' +
    'Widows=0||page of in page <a href="mailto:a@example.com" color="gr' +
    'een"><nobr>splitting and Quick it internationalisation reportlab</' +
    'nobr> the</a>paragraph &amp; words words paper is &amp; '#10'pre|f' +
    'ontSize=15;leading=18.0|line 0~  line 1'#10'}'#10'p|fontSize=12;le' +
    'ading=14.399999999999999;alignment=center||un'#194#173'be'#194#173 +
    'liev'#194#173'able Quick justification, '#226#130#172'5 un'#194#173 +
    'be'#194#173'liev'#194#173'ablein is <i><strike>&amp; it reportlab ' +
    'fox dog. lines</strike> over</i>no'#194#160'break un'#194#173'be'#194 +
    #173'liev'#194#173'able document it it page in lines it over splitt' +
    'ing justification, dog. &lt;tag&gt; <b>page of justification, Typo' +
    'graphy jumps na'#195#175've justification,</b> of table <nobr>&lt;' +
    'tag&gt; justification, hy'#194#173'phen'#194#173'ation lines</nobr' +
    '><span backColor="rgb(10,200,30)">'#226#130#172'5 and and justific' +
    'ation, no'#194#160'break over</span><i>no'#194#160'break &amp;</i>' +
    ' <a href="https://example.com/a" color="rgb(10,200,30)">caf'#195#169 +
    ' hy'#194#173'phen'#194#173'ation over document &amp;</a>justificat' +
    'ion, lines is &lt;tag&gt; page letters<br/> <a href="#here" color=' +
    '"#336699">in &amp;</a> '#10'p|fontSize=15;leading=18.0;leftIndent=' +
    '25;rightIndent=10;firstLineIndent=12;textTransform=lowercase;justi' +
    'fyBreaks=1;linkUnderline=1||<para align="right" fg="blue" size="9"' +
    ' lindent="+5"><b><strong><em>it jumps words internationalisation 3' +
    '.14 letters letters</em></strong> '#226#130#172'5</b> </para>'#10'a' +
    'nchor|spot';
    Sum: 'e207a7146e940432faa667245a83fba4'),
    (Name: 'story78'; Spec:
    'doc|400|250|40,40,30,30|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=left;rightIndent=10;firstLineIndent=12;spaceBef' +
    'ore=12;borderColor=red;borderWidth=1;borderRadius=3;textTransform=' +
    'capitalize;splitLongWords=0||lines jumps Typography tobrown lines ' +
    'of hy'#194#173'phen'#194#173'ation 3.14 &lt;tag&gt; lazy lines<img' +
    ' src="pygold.png" width="10%" height="50%"/> '#10'p|fontSize=10;le' +
    'ading=12.0;spaceAfter=9;justifyLastLine=3;justifyBreaks=1||interna' +
    'tionalisation lazy dog. splitting page <span backColor="red">Quick' +
    ' it 3.14 '#226#130#172'5 to internationalisation internationalisat' +
    'ion of</span> justification, na'#195#175've<unichar code="0x20ac"/' +
    '> <font color="blue" size="7"><super>internationalisation fox inte' +
    'rnationalisation</super> paragraph</font> dog. Typography <font co' +
    'lor="red" size="+3"><b>to justification,</b> an</font><i>jumps to ' +
    'paper Typography splitting</i> paper &lt;tag&gt; of '#10'kif|100|1' +
    '20|truncate'#10'p|fontSize=15;leading=18.0;alignment=right;fontNam' +
    'e=Helvetica-Bold;rightIndent=10;spaceAfter=6;underlineWidth=0.05*F' +
    '||hy'#194#173'phen'#194#173'ation lines splitting lines splitting ' +
    'and no'#194#160'break &lt;tag&gt; splitting in internationalisatio' +
    'n to it 3.14 caf'#195#169' jumps '#226#130#172'5 &lt;tag&gt; theun' +
    #194#173'be'#194#173'liev'#194#173'able to document over page of an' +
    'document in of hy'#194#173'phen'#194#173'ation lazy'#10'p|fontSize' +
    '=10;leading=12.0;fontName=Times-Roman;rightIndent=15;spaceBefore=1' +
    '2;borderColor=red;borderWidth=1;borderRadius=3;textTransform=capit' +
    'alize;justifyBreaks=1;bulletIndent=0;bulletAnchor=numeric;leftInde' +
    'nt=20|'#226#128#162'|<b>lazy of reportlab document</b> '#10'}'#10'p' +
    '|fontSize=10;leading=12.0;spaceAfter=6;autoLeading=off;textColor=#' +
    '336699;frameBreakBefore=1||of na'#195#175've to over caf'#195#169' ' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'img|40|40|proportional|CENTE' +
    'R'#10'img|30|20|direct|RIGHT';
    Sum: '620676b9f9a1ab3b5f278d4dbafbc7cb'),
    (Name: 'story79'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=right;spaceBefore=5;autoLeading=off;justifyLast' +
    'Line=3;linkUnderline=1||to words no'#194#160'break the fox paper '#10 +
    'p|fontSize=8;leading=9.6;alignment=left;fontName=Helvetica;spaceBe' +
    'fore=5;frameBreakBefore=1||<strike><super>na'#195#175've an splitt' +
    'ing the lines</super> paragraph</strike> '#10'rule|80%|2.5|navy|LE' +
    'FT'#10'kt'#10'img|40|40|proportional|RIGHT'#10'p|fontSize=15;leadi' +
    'ng=18.0;alignment=justify;fontName=Helvetica;rightIndent=15;firstL' +
    'ineIndent=-8;allowWidows=0;allowOrphans=1;textTransform=none;split' +
    'LongWords=0||paragraph xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxx'#10'}'#10'img|300|200|percentage|CENTER';
    Sum: '96e03222f52f6c3eb5daff6b3f3a6e77'),
    (Name: 'story80'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'kif|150|120|error'#10 +
    'pre|fontSize=10;leading=12.0;allowOrphans=1|line 0~  line 1'#10'}'#10 +
    'p|fontSize=10;leading=12.0;alignment=right;fontName=Times-Roman;fi' +
    'rstLineIndent=12;spaceAfter=6;textColor=navy;endDots=.||<para alig' +
    'n="right" fg="blue" size="9" lindent="+5"><strike>&amp;</strike></' +
    'para>'#10'pbne|'#10'anchor|spot'#10'sp|0|40'#10'nat'#10'nat'#10'p|' +
    'fontSize=12;leading=14.399999999999999;spaceBefore=5;backColor=rgb' +
    '(10,200,30);borderColor=blue;borderWidth=1.5||no'#194#160'break ta' +
    'ble to internationalisation and over over 3.14 hy'#194#173'phen'#194 +
    #173'ation lines un'#194#173'be'#194#173'liev'#194#173'able Typogra' +
    'phy paper ';
    Sum: '7a61317147a0f0dc29e406df3efc9ad4'),
    (Name: 'story81'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'rule|80%|2.5|blue' +
    '|CENTER'#10'p|fontSize=10;leading=12.0;leftIndent=10;spaceBefore=5' +
    ';allowOrphans=1;textTransform=none;underlineOffset=-1||<font face=' +
    '"Courier"><strike>un'#194#173'be'#194#173'liev'#194#173'able paper' +
    ' Typography na'#195#175've letters 3.14 page</strike> the</font>'#10 +
    'kif|100|0|shrink'#10'anchor|spot'#10'}'#10'list|bulletType=i;leftI' +
    'ndent=18;bulletColor=blue;bulletFormat=%s.'#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=left||<i>dog. paper of justification, reportlab<' +
    '/i> '#10'p|fontSize=8;leading=9.6;alignment=justify;justifyLastLin' +
    'e=3;justifyBreaks=1||<u>reportlab</u> and &amp; paragraph '#10'p|f' +
    'ontSize=8;leading=9.6||splitting 3.14 jumps and &amp; un'#194#173'b' +
    'e'#194#173'liev'#194#173'able page the na'#195#175've Quick to tab' +
    'le '#226#130#172'5 WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW in words'#10'i' +
    'tem|7|'#10'p|fontSize=15;leading=18.0;alignment=justify;allowWidow' +
    's=0||of paper &lt;tag&gt; paragraph fox the'#10'p|fontSize=8;leadi' +
    'ng=9.6;alignment=right;justifyLastLine=3||<para align="right" fg="' +
    'blue" size="9" lindent="+5"><u color="blue" width="0.1*F" offset="' +
    '-0.2*f" kind="double" gap="1"><link href="#here" underline="1" uco' +
    'lor="#336699">un'#194#173'be'#194#173'liev'#194#173'able the no'#194 +
    #160'break of Quick lazy document</link> a</u> </para>'#10'p|fontSi' +
    'ze=15;leading=18.0||<b><u>and paragraph letters words</u> a</b> <s' +
    'trong><em>it caf'#195#169' no'#194#160'break splitting fox to</em>' +
    '</strong> '#10'}'#10'}';
    Sum: '83d54cc50b9fdb30813d630fe6a62190'),
    (Name: 'story82'; Spec:
    'doc|300|300|72,72,72,72|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;fontName=Times-Roman;rightIndent=15;spaceAf' +
    'ter=6;allowWidows=0;underlineOffset=-1||<para align="right" fg="bl' +
    'ue" size="9" lindent="+5">jumps jumps paper <u><span backColor="re' +
    'd">words lines caf'#195#169'</span> paper</u>reportlab words lines' +
    ' lazy splitting of jumps internationalisation<img src="pygold.png"' +
    ' width="10%" height="50%"/> </para>'#10'p|fontSize=10;leading=12.0' +
    ';alignment=center;firstLineIndent=-8;spaceAfter=6;spaceShrinkage=0' +
    '.1||<super>paragraph hy'#194#173'phen'#194#173'ation fox lines to ' +
    'fox document</super>table '#226#130#172'5 table splitting is a doc' +
    'ument<unichar code="0x20ac"/>document&alpha;&nbsp;&#65;&#x42;&nosu' +
    'ch; letters Quick over splitting and justification, page internati' +
    'onalisation paragraph lazy &amp;<a name="here"/>un'#194#173'be'#194 +
    #173'liev'#194#173'able lazy to the &amp; and paragraph dog. is is ' +
    #10'p|fontSize=8;leading=9.6;fontName=Helvetica-Bold;rightIndent=15' +
    ';firstLineIndent=12;borderPadding=1 2 3 4;splitLongWords=0||no'#194 +
    #160'break paper table lazy dog. is reportlab and table <span backC' +
    'olor="red">un'#194#173'be'#194#173'liev'#194#173'able document par' +
    'agraph an &amp;</span>un'#194#173'be'#194#173'liev'#194#173'able l' +
    'ines over Quick fox words 3.14 brown paper reportlab is Quick and ' +
    '&amp; over jumps<greek>abc</greek> reportlab fox &lt;tag&gt; to hy' +
    #194#173'phen'#194#173'ation<seq/> <span backColor="#336699">Quick ' +
    'table an a a</span> <sub rise="3" size="70%">splitting &amp; to sp' +
    'litting words page na'#195#175've the</sub> in and fox no'#194#160 +
    'break of '#226#130#172'5 internationalisation<link href="#here" un' +
    'derline="1" ucolor="blue"><font color="red" size="0.2in">'#226#130 +
    #172'5 words document reportlab</font> paper</link>Quick it brown a' +
    'n no'#194#160'break '#10'kt'#10'p|fontSize=15;leading=18.0;alignme' +
    'nt=right;spaceAfter=6;textColor=green;strikeWidth=1;strikeOffset=2' +
    ';strikeGap=2;bulletIndent=4;bulletAnchor=middle;leftIndent=20|12.5' +
    '|na'#195#175've reportlab table words paper &amp; &lt;tag&gt; lazy' +
    ' un'#194#173'be'#194#173'liev'#194#173'ablehy'#194#173'phen'#194#173 +
    'ation internationalisation caf'#195#169' table inreportlab hy'#194 +
    #173'phen'#194#173'ation na'#195#175've '#226#130#172'5 it of over ' +
    'no'#194#160'break <u color="green" width="0.1*F" offset="-0.2*f" k' +
    'ind="double" gap="1">an hy'#194#173'phen'#194#173'ation paragraph ' +
    'a is reportlab un'#194#173'be'#194#173'liev'#194#173'able</u> docu' +
    'ment is hy'#194#173'phen'#194#173'ation page '#10'p|fontSize=8;lea' +
    'ding=9.6;leftIndent=25;rightIndent=10;spaceBefore=5;autoLeading=mi' +
    'n;allowWidows=0;linkUnderline=1||Typography WWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWW'#10'}'#10'p|fontSize=10;leading=12.0;firstLineIndent=1' +
    '2;spaceBefore=5;allowWidows=0;underlineWidth=2||abcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghij caf'#195#169#10'pre|fontSize=12;leading=14.399999999999999;' +
    'firstLineIndent=-8;borderColor=blue;borderWidth=1.5;borderPadding=' +
    '2 5|line 0~  line 1~    line 2~      line 3'#10'kt'#10'img|300|200' +
    '|percentage|CENTER'#10'}'#10'sp|0|40';
    Sum: '07fd574f5a4f6435337ad2f929da290f'),
    (Name: 'story83'; Spec:
    'doc|400|250|20,30,10,25|0'#10'rule|100%|1|green|LEFT'#10'kif|100|6' +
    '0|error'#10'pre|fontSize=12;leading=14.399999999999999;fontName=Co' +
    'urier;spaceBefore=5|line 0~  line 1~    line 2~      line 3~      ' +
    '  line 4~          line 5~            line 6'#10'}'#10'p|fontSize=' +
    '10;leading=12.0;fontName=Helvetica;leftIndent=25;firstLineIndent=1' +
    '2;textColor=blue||<b>is paper un'#194#173'be'#194#173'liev'#194#173 +
    'able paper &amp;</b>';
    Sum: 'error: LayoutError'),
    (Name: 'story84'; Spec:
    'doc|220|500|20,30,10,25|0'#10'kt'#10'p|fontSize=15;leading=18.0;al' +
    'ignment=left;autoLeading=max||splitting no'#194#160'break dog. is ' +
    'document brown splitting lettersover paragraph an reportlab intern' +
    'ationalisation &amp; words<seq id="x"/> <strong><em><strong><em>la' +
    'zy the &amp; 3.14 justification, the a of</em></strong> hy'#194#173 +
    'phen'#194#173'ation</em></strong> fox <i>lazy lines fox and an</i>' +
    ' lines internationalisation un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble '#226#130#172'5&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'pre|fontS' +
    'ize=10;leading=12.0;alignment=left;leftIndent=25|line 0~  line 1'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;fontName=Courier;spac' +
    'eBefore=12;allowWidows=0;endDots=.;justifyBreaks=1||caf'#195#169' ' +
    'no'#194#160'break fox justification, lazy justification, &amp; it ' +
    'table is hy'#194#173'phen'#194#173'ation lines document internatio' +
    'nalisation reportlab na'#195#175've Typography dog. fox splitting ' +
    'document Quick reportlab no'#194#160'break is of over reportlab wo' +
    'rds reportlab Quick paper &lt;tag&gt; over document justification,' +
    ' lines &amp; Typography the no'#194#160'break paragraph document o' +
    'ver and the Quick paragraph it brown reportlab in &lt;tag&gt; it 3' +
    '.14 Typography hy'#194#173'phen'#194#173'ation 3.14 an jumps'#10'}' +
    #10'kt'#10'p|fontSize=10;leading=12.0;alignment=justify;fontName=He' +
    'lvetica-Bold;spaceShrinkage=0;underlineOffset=-0.3*L||<nobr>lazy d' +
    'ocument Typography letters Typography Typography &lt;tag&gt; '#226 +
    #130#172'5</nobr> <super>is fox justification, &lt;tag&gt; jumps re' +
    'portlab page un'#194#173'be'#194#173'liev'#194#173'able</super> an' +
    'd to reportlab &lt;tag&gt; lines 3.14<img src="pygold.png" width="' +
    '10%" height="50%"/> paper paragraph table lazy the it table intern' +
    'ationalisation over to reportlab'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=right;fontName=Helvetica-Bold;spaceAfter=6;justifyLastLine' +
    '=3||<b>caf'#195#169' an internationalisation justification, no'#194 +
    #160'break</b><link href="#here" underline="1" ucolor="navy">page</' +
    'link> the no'#194#160'break caf'#195#169' table lazy Typography<su' +
    'per>reportlab lines 3.14 un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e paper</super> dog. reportlab justification,paragraph un'#194#173 +
    'be'#194#173'liev'#194#173'able Typography reportlab to page<unicha' +
    'r name="greek small letter alpha"/> <span backColor="#336699">hy'#194 +
    #173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able' +
    ' the jumps lazy and paper Quick</span> <nobr>brown letters jumps n' +
    'a'#195#175've Quick &amp; in a</nobr>3.14 lazy Typography document' +
    ' table justification, document reportlab<b><i>to reportlab a justi' +
    'fication, justification,</i> letters</b> splitting is brown paper ' +
    '<a href="https://example.com/a" color="red">hy'#194#173'phen'#194#173 +
    'ation over na'#195#175've</a>'#10'p|fontSize=15;leading=18.0;align' +
    'ment=right;rightIndent=15;spaceAfter=6;borderColor=red;borderWidth' +
    '=1;borderRadius=3;splitLongWords=0;underlineWidth=2||&lt;tag&gt; t' +
    'o in<super>justification, Typography lines page page Typography an' +
    '</super> <b>and is</b>over internationalisation in a paragraph caf' +
    #195#169'<onDraw name="dot" label="ab"/> page 3.14 na'#195#175've p' +
    'aragraph Typography jumps a fox words Quick<unichar name="greek sm' +
    'all letter alpha"/> Typography<seq/><font face="Symbol"><u color="' +
    'navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">un'#194#173 +
    'be'#194#173'liev'#194#173'able caf'#195#169' words internationalis' +
    'ation caf'#195#169'</u> &lt;tag&gt;</font> '#10'}'#10'kt'#10'p|fon' +
    'tSize=8;leading=9.6;alignment=left;leftIndent=25;rightIndent=15;bo' +
    'rderColor=red;borderWidth=1;borderRadius=3;justifyLastLine=3||<sub' +
    ' rise="3" size="70%">na'#195#175've internationalisation</sub> in ' +
    'the&alpha;&nbsp;&#65;&#x42;&nosuch;over na'#195#175've <sub rise="' +
    '3" size="70%"><b>&lt;tag&gt; an &amp; caf'#195#169'</b> jumps</sub' +
    '> <a href="#here" color="green"><u>internationalisation no'#194#160 +
    'break &amp; na'#195#175've in</u> reportlab</a> table paragraph<un' +
    'ichar code="0x20ac"/>lines na'#195#175've it of <super><u color="n' +
    'avy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">lines</u>' +
    ' and</super> justification, of the &amp; letters page na'#195#175'v' +
    'e '#226#130#172'5 brown of internationalisation internationalisati' +
    'on '#10'}'#10'p|fontSize=8;leading=9.6;autoLeading=off;borderColor' +
    '=red;borderWidth=1;borderRadius=3;borderPadding=2 5||abcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghij of'#10'pre|fontSize=15;leading=18.0;textColor=navy;jus' +
    'tifyLastLine=3|line 0';
    Sum: '235963af58d8e7844b428b7d1b5bc2d5'),
    (Name: 'story85'; Spec:
    'doc|220|500|72,72,72,72|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;justifyLastLine=3||<b>over lines paragraph &lt;tag&gt; lette' +
    'rs na'#195#175've</b> <nobr><u color="#336699" width="0.1*F" offse' +
    't="-0.2*f" kind="double" gap="1">letters it reportlab dog. caf'#195 +
    #169' dog. paper jumps</u> no'#194#160'break</nobr> '#10'p|fontSize' +
    '=10;leading=12.0;alignment=justify;borderPadding=1 2 3 4||of and n' +
    'o'#194#160'break the it Typography un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab paragraph words justification, lazy an Quick '#10 +
    'pre|fontSize=12;leading=14.399999999999999|line 0~  line 1~    lin' +
    'e 2~      line 3';
    Sum: '88a48624593038012e42e0732d161773'),
    (Name: 'story86'; Spec:
    'doc|220|500|40,40,30,30|1'#10'p|fontSize=15;leading=18.0;alignment' +
    '=center;leftIndent=10;autoLeading=max;justifyBreaks=1;strikeWidth=' +
    '1;strikeOffset=2;strikeGap=2||caf'#195#169' abcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ij brown the words'#10'anchor|spot'#10'kif|100|60|shrink'#10'p|fon' +
    'tSize=10;leading=12.0;alignment=justify;autoLeading=off;allowOrpha' +
    'ns=1;spaceShrinkage=0;linkUnderline=1||words lines and over '#226#130 +
    #172'5 over splitting jumps lines the justification, jumps un'#194#173 +
    'be'#194#173'liev'#194#173'able is over page justification, fox Typ' +
    'ography splitting in 3.14 paragraph document internationalisation ' +
    'is document abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghij document lazy Quick'#10'}'#10 +
    'rule|100%|2.5|navy|LEFT'#10'pre|fontSize=12;leading=14.39999999999' +
    '9999;borderColor=navy;borderWidth=1.5;linkUnderline=1|line 0~  lin' +
    'e 1~    line 2~      line 3'#10'cond|100'#10'p|fontSize=15;leading' +
    '=18.0;alignment=justify;fontName=Courier;leftIndent=25;rightIndent' +
    '=10;firstLineIndent=12;autoLeading=max;borderColor=red;borderWidth' +
    '=1.5;allowWidows=0||page jumps table paragraph Typography letters ' +
    'to caf'#195#169' lazy hy'#194#173'phen'#194#173'ation Quick splitt' +
    'ing hy'#194#173'phen'#194#173'ation caf'#195#169' words lazy dog. ' +
    'and the page dog. to document lazy 3.14 Typography xxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx Quick brown of Quick' +
    #10'sp|0|40';
    Sum: 'cc868266a3b833a9cb134b7eebe4083f'),
    (Name: 'story87'; Spec:
    'doc|220|500|72,72,72,72|0'#10'pre|fontSize=15;leading=18.0;rightIn' +
    'dent=10|line 0~  line 1~    line 2~      line 3~        line 4~   ' +
    '       line 5'#10'p|fontSize=8;leading=9.6;alignment=center;leftIn' +
    'dent=25;spaceBefore=5;allowOrphans=1;splitLongWords=0||<para align' +
    '="right" fg="blue" size="9" lindent="+5">splitting caf'#195#169' a' +
    ' table brown </para>'#10'fb|';
    Sum: '32defd61e11f13a7ae808a87e36214fc'),
    (Name: 'story88'; Spec:
    'doc|300|300|40,40,30,30|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'list|bulletType=1;' +
    'leftIndent=25;bulletDir=rtl;rightIndent=20;bulletDedent=12;spaceBe' +
    'fore=6;spaceAfter=8'#10'list|bulletType=a;leftIndent=25;start=11;s' +
    'paceBefore=6;spaceAfter=8'#10'p|fontSize=10;leading=12.0||un'#194#173 +
    'be'#194#173'liev'#194#173'able<seq/> of of letters &lt;tag&gt;<a n' +
    'ame="here"/>'#226#130#172'5<img src="pygold.png"/>brown dog. of na' +
    #195#175've <font color="green" size="-2">table 3.14</font> <i>the ' +
    'page fox no'#194#160'break it</i> '#10'p|fontSize=15;leading=18.0;' +
    'fontName=Times-Roman;strikeWidth=1;strikeOffset=2;strikeGap=2||ove' +
    'r letters over a is paragraph dog. in <nobr>is &amp; words na'#195 +
    #175've lazy caf'#195#169'</nobr>splitting '#226#130#172'5 in over ' +
    #10'}'#10'list|bulletType=A;leftIndent=25;bulletColor=blue;bulletFo' +
    'ntSize=8;bulletOffsetY=-2'#10'list|bulletType=bullet;leftIndent=25' +
    #10'item||bulletType=bullet;leftIndent=30'#10'p|fontSize=12;leading' +
    '=14.399999999999999;rightIndent=10||<strike>Quick words</strike> <' +
    'i>caf'#195#169' Typography paragraph over hy'#194#173'phen'#194#173 +
    'ation</i> '#10'p|fontSize=15;leading=18.0;spaceBefore=5||<strike>T' +
    'ypography 3.14 3.14 jumps of splitting '#226#130#172'5 document</s' +
    'trike> '#10'p|fontSize=8;leading=9.6||internationalisation WWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWW over '#226#130#172'5 jumps Typography d' +
    'ocument'#10'}'#10'item||bulletType=bullet;leftIndent=30'#10'p|font' +
    'Size=10;leading=12.0;fontName=Helvetica;firstLineIndent=-8;splitLo' +
    'ngWords=0;underlineOffset=-0.3*L||<bullet color="red" indent="3">a' +
    '<b>b</b></bullet>un'#194#173'be'#194#173'liev'#194#173'able table ' +
    'page words paragraph over '#10'p|fontSize=10;leading=12.0;splitLon' +
    'gWords=0;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162 +
    '|Typography jumps Quick '#226#130#172'5 splitting lines justificat' +
    'ion, it '#10'p|fontSize=12;leading=14.399999999999999;alignment=ju' +
    'stify;fontName=Times-Roman||justification, &amp;<onDraw name="dot"' +
    ' label="ab"/> internationalisation the reportlab words '#10'}'#10'i' +
    'tem||bulletType=bullet;leftIndent=30'#10'p|fontSize=15;leading=18.' +
    '0;spaceBefore=5;justifyBreaks=1||the brown over a hy'#194#173'phen' +
    #194#173'ation and'#10'p|fontSize=15;leading=18.0;rightIndent=15;fi' +
    'rstLineIndent=-8||<b>internationalisation justification, page it</' +
    'b> justification, &lt;tag&gt; paper na'#195#175've over an hy'#194 +
    #173'phen'#194#173'ation it '#10'p|fontSize=10;leading=12.0;textCol' +
    'or=#336699;borderPadding=2 5;strikeWidth=1;strikeOffset=2;strikeGa' +
    'p=2||<link href="#here" underline="1" ucolor="#336699"><a href="#h' +
    'ere" color="blue">letters an words</a> '#226#130#172'5</link><link' +
    ' href="#here" underline="1" ucolor="navy"><strong><em>paragraph na' +
    #195#175've lines</em></strong> page</link> '#10'}'#10'}'#10'list|b' +
    'ulletType=I;leftIndent=25;start=3;bulletFormat=%s)'#10'item|7|'#10 +
    'p|fontSize=10;leading=12.0;spaceBefore=5||<font color="#336699" si' +
    'ze="7"><link href="#here" underline="1" ucolor="#336699">internati' +
    'onalisation lines na'#195#175've</link> reportlab</font> <i>the ov' +
    'er document letters caf'#195#169' table lines</i>'#10'p|fontSize=1' +
    '2;leading=14.399999999999999||<bullet color="red" indent="3">a<b>b' +
    '</b></bullet>of justification, justification, abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij the of reportlab'#10'p|fontSize=12;leading=14.399999999999999' +
    ';leftIndent=10;spaceAfter=9;allowOrphans=1||the jumps words Typogr' +
    'aphy justification, no'#194#160'break'#10'}'#10'item||'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=justify||fox the reportlab is words ' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW of'#10'p|fontSize=12;leading=14.' +
    '399999999999999;borderColor=red;borderWidth=1.5;endDots=.||paragra' +
    'ph document of brown<img src="pygold.png" width="10%" height="50%"' +
    '/> justification, un'#194#173'be'#194#173'liev'#194#173'able jumps' +
    ' '#10'}'#10'item||'#10'p|fontSize=12;leading=14.399999999999999;fo' +
    'ntName=Times-Roman;bulletIndent=4;bulletAnchor=numeric;leftIndent=' +
    '20|-|splitting reportlab reportlab a document an '#10'p|fontSize=1' +
    '5;leading=18.0||na'#195#175've a hy'#194#173'phen'#194#173'ation c' +
    'af'#195#169' na'#195#175've xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx justification,'#10'p|fontSize=10;leading=12' +
    '.0||<para align="right" fg="blue" size="9" lindent="+5"><b>in repo' +
    'rtlab dog. &amp;</b> the of jumps Typography table</para>'#10'}'#10 +
    'item||bulletType=I;leftIndent=30'#10'p|fontSize=8;leading=9.6;font' +
    'Name=Helvetica-Bold;allowOrphans=1;bulletIndent=0;bulletAnchor=end' +
    ';leftIndent=20|-|justification, dog. in and a<nobr>internationalis' +
    'ation no'#194#160'break is un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble</nobr> '#10'p|fontSize=15;leading=18.0;firstLineIndent=12||<st' +
    'rike><u>Quick lazy</u> paper</strike> paragraph document to a no'#194 +
    #160'break lazy in un'#194#173'be'#194#173'liev'#194#173'able brown' +
    ' jumps '#10'p|fontSize=8;leading=9.6||hy'#194#173'phen'#194#173'at' +
    'ion paper letters <super><strike>is</strike> &amp;</super> <span b' +
    'ackColor="navy">of no'#194#160'break un'#194#173'be'#194#173'liev'#194 +
    #173'able no'#194#160'break</span> '#10'}'#10'}'#10'p|fontSize=10;l' +
    'eading=12.0;firstLineIndent=-8||<span backColor="navy"><sub rise="' +
    '3" size="70%">Quick the over</sub> in</span><super>to reportlab in' +
    '</super>&lt;tag&gt; Quick the na'#195#175've jumps paper over &amp' +
    '; brown of caf'#195#169' '#10'p|fontSize=8;leading=9.6||it lazy br' +
    'own no'#194#160'break hy'#194#173'phen'#194#173'ation is lazy<img ' +
    'src="pygold.png" width="20" height="15" valign="text-bottom"/> '#10 +
    '}'#10'item|7|'#10'p|fontSize=10;leading=12.0;borderPadding=2 5;lin' +
    'kUnderline=1;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|<u ' +
    'color="blue" width="0.1*F" offset="-0.2*f" kind="double" gap="1">i' +
    't brown</u>na'#195#175've <font face="Helvetica-Bold"><link href="' +
    '#here" underline="1" ucolor="green">page and in letters in and an<' +
    '/link> '#226#130#172'5</font> '#10'p|fontSize=15;leading=18.0;alig' +
    'nment=left||<font face="times"><b>jumps to justification, and</b> ' +
    'jumps</font>reportlab &amp; is na'#195#175've '#10'p|fontSize=15;l' +
    'eading=18.0||and and table paper over Typography'#10'}'#10'}'#10'p' +
    're|fontSize=12;leading=14.399999999999999;fontName=Helvetica-Bold;' +
    'textColor=rgb(10,200,30);splitLongWords=0|line 0~  line 1~    line' +
    ' 2'#10'p|fontSize=10;leading=12.0;alignment=justify;leftIndent=10;' +
    'firstLineIndent=12;spaceBefore=12;allowOrphans=1;endDots=.;linkUnd' +
    'erline=1||paragraph Typography reportlab in WWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWW to letters words letters in hy'#194#173'phen'#194#173'a' +
    'tion fox table'#10'sp|0|40'#10'indent|15|10'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=left;firstLineIndent=12;spaceBefore=5;bulletInd' +
    'ent=0;bulletAnchor=start;leftIndent=20|-|paragraph hy'#194#173'phe' +
    'n'#194#173'ation no'#194#160'break fox hy'#194#173'phen'#194#173'a' +
    'tion in in<seq id="x"/><sub rise="3" size="70%">dog. brown of no'#194 +
    #160'break dog. lazy</sub> to<a name="here"/><u color="navy" width=' +
    '"0.1*F" offset="-0.2*f" kind="double" gap="1">it</u>over jumps int' +
    'ernationalisation jumps a an reportlab<img src="pygold.png" width=' +
    '"20" height="15" valign="middle"/> to paper is to 3.14 reportlab '#226 +
    #130#172'5 <strong><em><span backColor="green">3.14 justification, ' +
    'Typography words page</span> words</em></strong> <b><sub rise="3" ' +
    'size="70%">and '#226#130#172'5 an Typography lazy jumps an caf'#195 +
    #169'</sub> Typography</b> is&alpha;&nbsp;&#65;&#x42;&nosuch; fox w' +
    'ords caf'#195#169' it na'#195#175've<font color="rgb(10,200,30)" s' +
    'ize="14">internationalisation</font> internationalisation caf'#195 +
    #169' &lt;tag&gt;&alpha;&nbsp;&#65;&#x42;&nosuch; <b>a dog.</b> <li' +
    'nk href="#here" underline="1" ucolor="green">'#226#130#172'5 &amp;' +
    ' Typography '#226#130#172'5 lazy</link> words document over un'#194 +
    #173'be'#194#173'liev'#194#173'able table splitting &lt;tag&gt; fox' +
    ' '#10'indent|-15|-10';
    Sum: '650ecc9158e3b3cbb9a2592d1102a7d9'),
    (Name: 'story89'; Spec:
    'doc|400|250|40,40,30,30|1'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'indent|15|10'#10'p' +
    '|fontSize=10;leading=12.0;alignment=right;rightIndent=10;allowOrph' +
    'ans=1;splitLongWords=0||a a a paragraph table letters &lt;tag&gt; ' +
    '&lt;tag&gt; abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghij fox &amp; splitting page a sp' +
    'litting Quick jumps internationalisation to is Typography reportla' +
    'b 3.14 &lt;tag&gt; fox no'#194#160'break &lt;tag&gt; Quick splitti' +
    'ng of a'#10'indent|-15|-10'#10'list|bulletType=A;leftIndent=18;sta' +
    'rt=11'#10'p|fontSize=12;leading=14.399999999999999;splitLongWords=' +
    '0||<link href="#here" underline="1" ucolor="green"><b>it na'#195#175 +
    've words Quick and justification,</b> na'#195#175've</link>'#10'it' +
    'em||'#10'p|fontSize=8;leading=9.6;alignment=left;textColor=red;bac' +
    'kColor=rgb(10,200,30);splitLongWords=0||justification, document an' +
    'd <font face="times">letters table a of over is fox caf'#195#169'<' +
    '/font> '#10'p|fontSize=12;leading=14.399999999999999||<font color=' +
    '"blue" size="+3">na'#195#175've caf'#195#169' na'#195#175've an hy' +
    #194#173'phen'#194#173'ation Typography hy'#194#173'phen'#194#173'a' +
    'tion</font> '#10'p|fontSize=12;leading=14.399999999999999;fontName' +
    '=Helvetica;spaceAfter=9;textColor=rgb(10,200,30)||na'#195#175've t' +
    'o justification, hy'#194#173'phen'#194#173'ation Typography WWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWW &lt;tag&gt;'#10'}'#10'p|fontSize=10;le' +
    'ading=12.0;rightIndent=15||<b><strong><em>lazy fox</em></strong> t' +
    'he</b><strike>internationalisation paper jumps reportlab &amp;</st' +
    'rike> '#10'}'#10'kt'#10'p|fontSize=10;leading=12.0;fontName=Helvet' +
    'ica;spaceBefore=5;spaceAfter=9;underlineOffset=-1;strikeWidth=1;st' +
    'rikeOffset=2;strikeGap=2||over no'#194#160'break is jumps lazy hy'#194 +
    #173'phen'#194#173'ation &lt;tag&gt; table brown the to hy'#194#173 +
    'phen'#194#173'ation document caf'#195#169' in no'#194#160'break le' +
    'tters over '#226#130#172'5 Typography '#226#130#172'5 reportlab no' +
    #194#160'break splitting in brown paper splitting jumps is'#10'p|fo' +
    'ntSize=15;leading=18.0;alignment=justify;leftIndent=25;rightIndent' +
    '=10;spaceBefore=12;spaceAfter=9;borderPadding=3||<super><u color="' +
    'navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">an brown' +
    ' 3.14 no'#194#160'break of lazy to</u> dog.</super> '#10'rule|50|1' +
    '|blue|RIGHT'#10'}';
    Sum: '75d5b8ab7b6758b27da600cca7dcc4b8'),
    (Name: 'story90'; Spec:
    'doc|400|250|40,40,30,30|1'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'rule|100%|2.5|r' +
    'gb(10,200,30)|LEFT'#10'p|fontSize=8;leading=9.6;rightIndent=15;spa' +
    'ceAfter=9;autoLeading=min;allowWidows=0;spaceShrinkage=0;underline' +
    'Offset=-1||brown abcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghij internationalisation bro' +
    'wn splitting'#10'sp|0|40'#10'fb|'#10'list|bulletType=I;leftIndent=' +
    '18;start=5'#10'item|7|'#10'p|fontSize=15;leading=18.0;rightIndent=' +
    '15||page of in fox reportlab it internationalisation Typography it' +
    ' caf'#195#169' '#10'p|fontSize=8;leading=9.6||Typography paper an ' +
    'Quick &amp; letters'#10'p|fontSize=15;leading=18.0;rightIndent=10|' +
    '|<b><u>letters Typography hy'#194#173'phen'#194#173'ation and &amp' +
    '; paper</u> na'#195#175've</b> '#10'}'#10'p|fontSize=15;leading=18' +
    '.0;rightIndent=15;firstLineIndent=12;endDots=.||letters 3.14 words' +
    ' no'#194#160'break splitting no'#194#160'break document page '#226 +
    #130#172'5 words lazy 3.14 reportlab hy'#194#173'phen'#194#173'atio' +
    'n na'#195#175've'#10'item|7|'#10'p|fontSize=12;leading=14.39999999' +
    '9999999||un'#194#173'be'#194#173'liev'#194#173'able page reportlab' +
    ' caf'#195#169' brown justification, abcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'}' +
    #10'p|fontSize=8;leading=9.6;alignment=right;justifyLastLine=3;bull' +
    'etIndent=4;bulletAnchor=end;leftIndent=20|'#226#128#162'|internati' +
    'onalisation it lines document justification, justification, paper'#10 +
    'p|fontSize=10;leading=12.0;firstLineIndent=-8;underlineOffset=-0.3' +
    '*L||hy'#194#173'phen'#194#173'ation xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx it words'#10'}'#10'pre|fontSize=10;' +
    'leading=12.0|line 0~  line 1~    line 2~      line 3~        line ' +
    '4~          line 5~            line 6'#10'p|fontSize=10;leading=12' +
    '.0;alignment=justify;leftIndent=25;spaceBefore=12;spaceAfter=6;bor' +
    'derColor=red;borderWidth=1;borderRadius=3;endDots=.;splitLongWords' +
    '=0;underlineWidth=0.05*F||<strong><em>dog. caf'#195#169'</em></str' +
    'ong> <link href="#here" underline="1" ucolor="navy">and and to &am' +
    'p;</link>over dog. dog. page na'#195#175've <i>internationalisatio' +
    'n a lines un'#194#173'be'#194#173'liev'#194#173'able dog.</i> '#10 +
    'npt|two'#10'kt'#10'rule|80%|2.5|blue|RIGHT'#10'}';
    Sum: '91769658d455cdb21333bd652a3edb72'),
    (Name: 'story91'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'kif|100|60|shrink'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;spaceAfter=9;borderCo' +
    'lor=red;borderWidth=1;borderRadius=3;borderPadding=1 2 3 4;allowWi' +
    'dows=0;justifyBreaks=1;underlineOffset=-1;linkUnderline=1||a and <' +
    'nobr>justification, fox fox</nobr> paragraph itcaf'#195#169' 3.14 ' +
    'fox Quick Quick hy'#194#173'phen'#194#173'ation thetable caf'#195#169 +
    ' un'#194#173'be'#194#173'liev'#194#173'able jumps page Quick Typog' +
    'raphy jumpsbrowncaf'#195#169' paragraph dog. &amp; table reportlab' +
    ' document<a name="here"/> <link href="#here" underline="1" ucolor=' +
    '"red">&amp; hy'#194#173'phen'#194#173'ation over in to it</link> <' +
    'font face="Symbol">fox dog. fox dog.</font><span backColor="green"' +
    '><u>jumps letters &amp; an splitting Typography the</u> of</span> ' +
    'jumps caf'#195#169' internationalisation <a href="document:here" c' +
    'olor="#336699"><font face="times">of page an table to un'#194#173'b' +
    'e'#194#173'liev'#194#173'able na'#195#175've reportlab</font> to</' +
    'a> paper splitting<img src="pygold.png"/> '#10'rule|80%|1|green|RI' +
    'GHT'#10'}'#10'anchor|spot'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify;leftIndent=10;firstLineIndent=-8;spaceBefore=12||<font fa' +
    'ce="Symbol"><b>jumps page</b> in</font> paragraph and &lt;tag&gt; ' +
    'internationalisation &lt;tag&gt;over a &lt;tag&gt; &lt;tag&gt;<gre' +
    'ek>abc</greek>dog. 3.14 lazy document<unichar code="0x20ac"/> <lin' +
    'k href="#here" underline="1" ucolor="red">internationalisation int' +
    'ernationalisation no'#194#160'break jumps is in no'#194#160'break ' +
    'to</link> <nobr>the na'#195#175've</nobr>in to<strike>un'#194#173'b' +
    'e'#194#173'liev'#194#173'able justification, a '#226#130#172'5</st' +
    'rike> <b>no'#194#160'break</b><sub rise="3" size="70%"><nobr>lines' +
    ' na'#195#175've</nobr> dog.</sub>&lt;tag&gt; Quick Quick paragraph' +
    ' and a brown words<strike>of of an caf'#195#169'</strike> <nobr><i' +
    '>hy'#194#173'phen'#194#173'ation over and paragraph page</i> paper' +
    '</nobr> is letters dog. to 3.14 Quick in<u>internationalisation ju' +
    'mps</u> '#10'sp|0|12';
    Sum: '472f8ccf21185538df7ef31de93ef3be'),
    (Name: 'story92'; Spec:
    'doc|220|500|40,40,30,30|0'#10'rule|80%|1|green|LEFT'#10'rule|80%|1' +
    '|blue|CENTER'#10'kif|0|120|shrink'#10'p|fontSize=12;leading=14.399' +
    '999999999999;alignment=right;fontName=Helvetica;leftIndent=25;spac' +
    'eAfter=9;textTransform=uppercase;justifyLastLine=3;justifyBreaks=1' +
    ';linkUnderline=1||<link href="#here" underline="1" ucolor="navy">l' +
    'ines justification, brown Typography &amp;</link> '#10'}'#10'kt'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;spaceBefore=12;spaceA' +
    'fter=6;autoLeading=min;backColor=navy;borderColor=#336699;borderWi' +
    'dth=1.5;borderPadding=2 5;textTransform=uppercase;bulletIndent=4;b' +
    'ulletAnchor=middle;leftIndent=20|12.5|page hy'#194#173'phen'#194#173 +
    'ation page lazy splitting letters &lt;tag&gt; toQuick document hy'#194 +
    #173'phen'#194#173'ation letters paper over the '#10'p|fontSize=12;' +
    'leading=14.399999999999999;alignment=center;spaceBefore=12;allowOr' +
    'phans=1;spaceShrinkage=0||paragraph lines fox lines paper in brown' +
    ' hy'#194#173'phen'#194#173'ation table &amp; lines an in is &lt;ta' +
    'g&gt; the the an over is an a letters 3.14 Quick paragraph lines t' +
    'able a hy'#194#173'phen'#194#173'ation Typography table paper over' +
    ' &lt;tag&gt; no'#194#160'break words internationalisation &amp; ca' +
    'f'#195#169' '#226#130#172'5 '#226#130#172'5 '#226#130#172'5 Quick ' +
    'caf'#195#169' caf'#195#169' and over &amp; lazy lines brown docume' +
    'nt hy'#194#173'phen'#194#173'ation '#226#130#172'5 '#226#130#172'5' +
    ' table document a un'#194#173'be'#194#173'liev'#194#173'able'#10'}' +
    #10'pre|fontSize=8;leading=9.6;borderPadding=3;justifyLastLine=3|li' +
    'ne 0~  line 1~    line 2~      line 3'#10'p|fontSize=8;leading=9.6' +
    ';frameBreakBefore=1||Typography &amp; dog. letters of '#10'p|fontS' +
    'ize=10;leading=12.0;fontName=Courier;spaceAfter=9;textColor=red;al' +
    'lowWidows=0;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226 +
    #128#162'|<u color="red" width="0.1*F" offset="-0.2*f" kind="double' +
    '" gap="1"><u>words in fox document over to words to</u> words</u> ' +
    'dog. &lt;tag&gt; of Quick splitting to table lazy '#226#130#172'5 ' +
    'and fox <link href="#here" underline="1" ucolor="red"><font color=' +
    '"navy" size="7">paragraph caf'#195#169' &amp;</font> over</link> <' +
    'span backColor="green">&lt;tag&gt; paper '#226#130#172'5 letters r' +
    'eportlab lines letters to</span> <super>&amp; Typography jumps it ' +
    'of &amp; to 3.14</super> lines jumps <u color="navy" width="0.1*F"' +
    ' offset="-0.2*f" kind="double" gap="1">paper to &amp; na'#195#175'v' +
    'e</u> page an reportlab fox na'#195#175've the Quick document '#226 +
    #130#172'5 a no'#194#160'break justification, an brown Quicka the t' +
    'o is a '#10'p|fontSize=15;leading=18.0;alignment=left;fontName=Cou' +
    'rier;justifyBreaks=1||<bullet color="red" indent="3">a<b>b</b></bu' +
    'llet>of lines to of internationalisation 3.14 of table fox justifi' +
    'cation, dog. splitting';
    Sum: '4a8692c2d955d1a1bd59ecfda00994f2'),
    (Name: 'story93'; Spec:
    'doc|300|300|72,72,72,72|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=center;fontName=Courier;firstLineIndent=12;frameBre' +
    'akBefore=1||in '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173 +
    'able to &lt;tag&gt;'#10'img|30|20|direct|RIGHT'#10'kif|150|60|trun' +
    'cate'#10'sp|0|12'#10'p|fontSize=12;leading=14.399999999999999;alig' +
    'nment=right;firstLineIndent=12;spaceBefore=5;autoLeading=min;under' +
    'lineWidth=0.05*F||<bullet color="red" indent="3">a<b>b</b></bullet' +
    '><span backColor="green">justification,</span> page paper page 3.1' +
    '4 internationalisation paper table it Quick dog. &lt;tag&gt; of in' +
    #10'}'#10'list|bulletType=i;leftIndent=18;start=3;bulletDir=rtl;rig' +
    'htIndent=20;bulletDedent=12;spaceBefore=6;spaceAfter=8'#10'item||'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify;firstLineIndent=-8;ba' +
    'ckColor=blue||<link href="#here" underline="1" ucolor="#336699">do' +
    'cument Quick Quick page in no'#194#160'break</link> '#10'}'#10'p|f' +
    'ontSize=8;leading=9.6;alignment=center;spaceBefore=5;spaceAfter=9;' +
    'allowOrphans=1||table an a'#10'}';
    Sum: '049fd7023f627d704e4edf58eac58fe7'),
    (Name: 'story94'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify;underlineWidth=2;pageBreakBefore=1||<nobr>i' +
    'n table words</nobr>fox a the brown splitting page Typography tabl' +
    'e '#10'anchor|spot'#10'list|bulletType=1;leftIndent=18;bulletForma' +
    't=%s.'#10'p|fontSize=12;leading=14.399999999999999;spaceBefore=5;b' +
    'orderPadding=3;textTransform=capitalize;justifyBreaks=1||a the pap' +
    'er abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghij'#10'p|fontSize=10;leading=12.0;bulletI' +
    'ndent=0;bulletAnchor=numeric;leftIndent=20|12.5|&lt;tag&gt; <nobr>' +
    '<span backColor="#336699">'#226#130#172'5 is lazy is it the</span>' +
    ' na'#195#175've</nobr> '#10'p|fontSize=10;leading=12.0;alignment=j' +
    'ustify;underlineWidth=0.05*F||<sub rise="3" size="70%"><strong><em' +
    '>dog. an paper 3.14 an over</em></strong> and</sub> Typography jus' +
    'tification, jumps it <strike>of</strike> is letters over document ' +
    'dog.'#10'list|bulletType=bullet;leftIndent=18;start=circle;spaceBe' +
    'fore=6;spaceAfter=8'#10'item|square|'#10'p|fontSize=10;leading=12.' +
    '0;spaceBefore=5;justifyBreaks=1||<strike><i>table justification, l' +
    'azy paper lazy Quick caf'#195#169'</i> jumps</strike> '#10'p|fontS' +
    'ize=8;leading=9.6||<font face="times">hy'#194#173'phen'#194#173'at' +
    'ion dog. table over 3.14 no'#194#160'break</font>'#10'p|fontSize=1' +
    '0;leading=12.0;alignment=justify||<font face="times">table</font>i' +
    's <u color="navy" width="0.1*F" offset="-0.2*f" kind="double" gap=' +
    '"1">un'#194#173'be'#194#173'liev'#194#173'able lines</u> of caf'#195 +
    #169' a to<img src="pygold.png" width="10%" height="50%"/> '#10'}'#10 +
    '}'#10'list|bulletType=bullet;leftIndent=18;start='#226#128#162' -;' +
    'bulletAlign=left;bulletDir=rtl;rightIndent=20'#10'list|bulletType=' +
    'I;leftIndent=18;start=8;bulletFormat=%s);bulletDir=rtl;rightIndent' +
    '=20;spaceBefore=6;spaceAfter=8'#10'item|7|bulletType=I;leftIndent=' +
    '30'#10'p|fontSize=8;leading=9.6||<u color="blue" width="0.1*F" off' +
    'set="-0.2*f" kind="double" gap="1"><strike>lazy</strike> it</u> <s' +
    'pan backColor="navy"><link href="#here" underline="1" ucolor="navy' +
    '">the reportlab no'#194#160'break it</link> and</span> jumps &lt;t' +
    'ag&gt; over Typography'#10'p|fontSize=12;leading=14.39999999999999' +
    '9;spaceBefore=5;allowWidows=0||<i><font color="navy" size="-2">caf' +
    #195#169'</font> lines</i> document over Quick un'#194#173'be'#194#173 +
    'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173'able fox ' +
    'justification,<br/> '#10'}'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;fontName=Times-Roman;allowWidows=0||it WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW caf'#195#169' Typography'#10'}'#10'item|square|'#10'p' +
    '|fontSize=15;leading=18.0||&lt;tag&gt; splitting <i>na'#195#175've' +
    ' splitting &lt;tag&gt; Quick page</i>'#10'p|fontSize=12;leading=14' +
    '.399999999999999;spaceAfter=9||&lt;tag&gt; to &amp; jumps paragrap' +
    'h caf'#195#169' of<onDraw name="dot" label="ab"/>'#10'p|fontSize=1' +
    '2;leading=14.399999999999999;spaceAfter=9||caf'#195#169' an dog. Q' +
    'uick Quick &lt;tag&gt;'#10'}'#10'p|fontSize=10;leading=12.0;fontNa' +
    'me=Times-Roman||<link href="#here" underline="1" ucolor="rgb(10,20' +
    '0,30)">Quick letters an letters lazy and</link> to paragraph<unich' +
    'ar code="0x20ac"/> and dog. splitting&alpha;&nbsp;&#65;&#x42;&nosu' +
    'ch; <i><i>hy'#194#173'phen'#194#173'ation justification, un'#194#173 +
    'be'#194#173'liev'#194#173'able &lt;tag&gt;</i> and</i> '#10'p|font' +
    'Size=10;leading=12.0;alignment=justify;bulletIndent=4;bulletAnchor' +
    '=middle;leftIndent=20|-|a over of andlazy lines &lt;tag&gt; &lt;ta' +
    'g&gt; caf'#195#169'paper document internationalisation letters<onD' +
    'raw name="dot" label="ab"/><super>fox Quick paragraph Typography a' +
    'n na'#195#175've &amp; internationalisation</super>'#10'p|fontSize' +
    '=15;leading=18.0;spaceBefore=5||justification, the paper'#10'}'#10 +
    '}'#10'p|fontSize=12;leading=14.399999999999999;alignment=justify;l' +
    'eftIndent=10;firstLineIndent=12;underlineWidth=2||<bullet color="r' +
    'ed" indent="3">a<b>b</b></bullet><span backColor="green">and</span' +
    '> fox<seq id="x"/> caf'#195#169' paragraph splitting 3.14 Quick fo' +
    'x to words splitting no'#194#160'break<unichar code="0x20ac"/> ';
    Sum: '2a62eddd9e2161f09fb2caf67754dc80'),
    (Name: 'story95'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'anchor|spot'#10'p|' +
    'fontSize=10;leading=12.0;alignment=justify;fontName=Courier;leftIn' +
    'dent=25;spaceAfter=9;justifyBreaks=1||jumps no'#194#160'break over' +
    ' justification,'#10'p|fontSize=10;leading=12.0;alignment=justify;l' +
    'eftIndent=25;keepWithNext=1||<u color="red" width="0.1*F" offset="' +
    '-0.2*f" kind="double" gap="1">fox document</u> and <u>words Typogr' +
    'aphy to justification, and</u>'#10'p|fontSize=10;leading=12.0;bord' +
    'erPadding=1 2 3 4;keepWithNext=1;bulletIndent=0;bulletAnchor=middl' +
    'e;leftIndent=20|12.5|splitting splitting words fox of jumps a a a ' +
    #10'p|fontSize=12;leading=14.399999999999999;alignment=left;fontNam' +
    'e=Times-Roman;firstLineIndent=12;borderColor=red;borderWidth=1;bor' +
    'derRadius=3;splitLongWords=0||<bullet color="red" indent="3">a<b>b' +
    '</b></bullet><u><b>no'#194#160'break</b> justification,</u>the pap' +
    'er Quick splitting paragraph letters reportlab is &lt;tag&gt; to j' +
    'umps &lt;tag&gt; ';
    Sum: 'de597313fcafdb2c3c6255ac50fab2a9'),
    (Name: 'story96'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'pb|two'#10'p|fontS' +
    'ize=12;leading=14.399999999999999;alignment=left;spaceAfter=6;bord' +
    'erPadding=3;justifyLastLine=3;underlineOffset=-1||&lt;tag&gt; the ' +
    'it<a name="here"/> caf'#195#169' &lt;tag&gt; to Quick brown <stron' +
    'g><em><span backColor="red">lazy '#226#130#172'5 is a no'#194#160'b' +
    'reak 3.14 justification, in</span> brown</em></strong> '#10'p|font' +
    'Size=8;leading=9.6;leftIndent=10||reportlab lines page lines brown' +
    #10'kt'#10'img|40|40|proportional|CENTER'#10'anchor|spot'#10'p|font' +
    'Size=12;leading=14.399999999999999;alignment=justify;rightIndent=1' +
    '5;firstLineIndent=-8;spaceBefore=12;textColor=rgb(10,200,30);justi' +
    'fyBreaks=1||<super><i>splitting</i> to</super> caf'#195#169' 3.14 ' +
    'over dog. <a href="pdf:other.pdf" color="green"><link href="#here"' +
    ' underline="1" ucolor="green">Typography</link> it</a><link href="' +
    '#here" underline="1" ucolor="rgb(10,200,30)">reportlab na'#195#175 +
    've over over it Typography an fox</link>'#10'}'#10'img|300|200|per' +
    'centage|RIGHT'#10'npt|one,*,two';
    Sum: '4364c2d0cad5c6fb9d5cd1d5c3fcca01'),
    (Name: 'story97'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=8;leading' +
    '=9.6;alignment=justify;spaceBefore=5;autoLeading=min;justifyBreaks' +
    '=1;underlineOffset=-0.3*L||un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble it an to hy'#194#173'phen'#194#173'ation over hy'#194#173'phen' +
    #194#173'ation caf'#195#169' Typography lazy page '#226#130#172'5 c' +
    'af'#195#169' over justification, the paragraph brown in and Typogr' +
    'aphy jumps no'#194#160'break lines the is the reportlab words repo' +
    'rtlab &amp; table lines caf'#195#169' &lt;tag&gt; the over na'#195 +
    #175've &amp; dog. over letters of paper na'#195#175've na'#195#175 +
    've a &amp; table lines na'#195#175've a 3.14 brown lines paragraph' +
    ' Typography 3.14 jumps &amp;'#10'img|||direct|LEFT'#10'anchor|spot' +
    #10'p|fontSize=10;leading=12.0;alignment=justify;allowWidows=0;allo' +
    'wOrphans=1;textTransform=none;bulletIndent=4;bulletAnchor=end;left' +
    'Indent=20|-|fox is WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW paragraph hy'#194 +
    #173'phen'#194#173'ation page an document is 3.14 is no'#194#160'br' +
    'eak Quick'#10'p|fontSize=12;leading=14.399999999999999;alignment=l' +
    'eft;leftIndent=10;borderColor=rgb(10,200,30);borderWidth=1.5;allow' +
    'Widows=0||lazy an reportlab it is &lt;tag&gt; brown of letters Typ' +
    'ography<strike><b>letters table words</b> lazy</strike> '#10'npt|t' +
    'wo'#10'indent|15|10'#10'p|fontSize=8;leading=9.6;alignment=justify' +
    ';leftIndent=25;spaceBefore=5;autoLeading=off||is lines 3.14 in Qui' +
    'ck document justification, lazy paper &amp; paragraph table caf'#195 +
    #169' caf'#195#169' and dog. no'#194#160'break justification, no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation in table and internation' +
    'alisation lazy Typography reportlab dog. table internationalisatio' +
    'n'#10'indent|-15|-10'#10'sp|0|12';
    Sum: '572c88c609be2fb12ffc4e9599752ad5'),
    (Name: 'story98'; Spec:
    'doc|300|300|40,40,30,30|1'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'indent|15|10'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15;endDots= .;spaceShrinkag' +
    'e=0||a Typography table the splitting is paragraph dog. no'#194#160 +
    'break to in <nobr>and and and it caf'#195#169' un'#194#173'be'#194 +
    #173'liev'#194#173'able lines un'#194#173'be'#194#173'liev'#194#173 +
    'able</nobr> <a href="pdf:other.pdf" color="rgb(10,200,30)">over an' +
    'd brown na'#195#175've reportlab an</a> <link href="#here" underli' +
    'ne="1" ucolor="green">paragraph hy'#194#173'phen'#194#173'ation</l' +
    'ink> <strong><em>paper caf'#195#169' the and in an table</em></str' +
    'ong>'#10'indent|-15|-10'#10'anchor|spot'#10'kif|150|60|truncate'#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold;leftIndent=25;b' +
    'orderPadding=3;justifyBreaks=1||the hy'#194#173'phen'#194#173'atio' +
    'n &amp; &lt;tag&gt; paper the no'#194#160'break to fox un'#194#173 +
    'be'#194#173'liev'#194#173'able <u color="navy" width="0.1*F" offse' +
    't="-0.2*f" kind="double" gap="1">Typography words splitting brown ' +
    '&lt;tag&gt;</u> <u>dog.</u>internationalisationletters reportlab a' +
    'nd justification, Quick an caf'#195#169' no'#194#160'break of '#226 +
    #130#172'5 splitting paper no'#194#160'break lazy <b>reportlab</b> ' +
    'words dog. over<img src="pygold.png" width="10%" height="50%"/> <f' +
    'ont face="Courier">3.14 hy'#194#173'phen'#194#173'ation jumps an f' +
    'ox un'#194#173'be'#194#173'liev'#194#173'able</font> it hy'#194#173 +
    'phen'#194#173'ation the Quick<br/> is<img src="pygold.png" width="' +
    '10%" height="50%"/><b>lazy Typography table</b> <b><span backColor' +
    '="navy">lines to brown Quick table paragraph</span> is</b> Quick l' +
    'etters over table an reportlab letters caf'#195#169' na'#195#175'v' +
    'e no'#194#160'break lines document '#10'p|fontSize=10;leading=12.0' +
    ';alignment=justify;leftIndent=10;rightIndent=15;borderColor=red;bo' +
    'rderWidth=1;borderRadius=3;textTransform=uppercase||the'#10'}'#10'i' +
    'mg|||direct|RIGHT'#10'p|fontSize=15;leading=18.0;alignment=left;sp' +
    'aceBefore=12;borderColor=navy;borderWidth=1.5||lines a '#226#130#172 +
    '5 to jumps an jumps reportlab 3.14 the to caf'#195#169;
    Sum: '0c643c6969ce933e17251c74b1d606e8'),
    (Name: 'story99'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'indent|15|10'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=justify;justifyB' +
    'reaks=1||internationalisation justification, to page splitting caf' +
    #195#169' dog. the the page no'#194#160'break &amp; is Typography i' +
    'nternationalisation table table and &lt;tag&gt; &lt;tag&gt; table ' +
    'paper an table letters 3.14 dog. no'#194#160'break lines caf'#195#169 +
    ' brown internationalisation internationalisation internationalisat' +
    'ion paragraph Quick an over paper is un'#194#173'be'#194#173'liev'#194 +
    #173'able paper a 3.14 document paragraph words un'#194#173'be'#194 +
    #173'liev'#194#173'able hy'#194#173'phen'#194#173'ation un'#194#173 +
    'be'#194#173'liev'#194#173'able an caf'#195#169' jumps internationa' +
    'lisation lines internationalisation reportlab splitting over over'#10 +
    'indent|-15|-10'#10'sp|0|12'#10'list|bulletType=i;leftIndent=18;sta' +
    'rt=5;bulletAlign=center;bulletDir=rtl;rightIndent=20;bulletFontSiz' +
    'e=8;bulletOffsetY=-2'#10'list|bulletType=I;leftIndent=25;bulletCol' +
    'or=red;bulletDedent=auto'#10'p|fontSize=10;leading=12.0;rightInden' +
    't=15;autoLeading=off;endDots=.||<b>paper justification, table in &' +
    'lt;tag&gt; lazy</b> '#10'p|fontSize=12;leading=14.399999999999999;' +
    'allowWidows=0||no'#194#160'break lazy reportlab caf'#195#169' '#226 +
    #130#172'5 lazy jumps un'#194#173'be'#194#173'liev'#194#173'able in' +
    'ternationalisationQuick fox letters &lt;tag&gt; un'#194#173'be'#194 +
    #173'liev'#194#173'able Quick brown lazy Quick letters'#10'p|fontSi' +
    'ze=10;leading=12.0;textColor=#336699||<strike>justification, &amp;' +
    ' hy'#194#173'phen'#194#173'ation</strike> <strong><em><b>splitting' +
    '</b> fox</em></strong> &amp; internationalisation table paper jump' +
    's &lt;tag&gt; dog. &lt;tag&gt; <strike><i>in the and justification' +
    ', lines jumps paragraph</i> document</strike>'#10'p|fontSize=12;le' +
    'ading=14.399999999999999||<a href="https://example.com/a" color="#' +
    '336699">justification, words an Typography</a> it fox dog. is the ' +
    '&amp; <span backColor="navy">dog.</span> jumps hy'#194#173'phen'#194 +
    #173'ation letters dog. &lt;tag&gt; letters brown na'#195#175've of' +
    ' '#10'}'#10'list|bulletType=bullet;leftIndent=18;bulletAlign=right' +
    #10'p|fontSize=10;leading=12.0||table is over WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW'#10'p|fontSize=8;leading=9.6||over '#226#130#172'5 in' +
    'ternationalisation'#10'p|fontSize=8;leading=9.6||jumps caf'#195#169 +
    ' 3.14 reportlab an justification, is over jumps 3.14 is un'#194#173 +
    'be'#194#173'liev'#194#173'able words lines<u color="navy" width="0' +
    '.1*F" offset="-0.2*f" kind="double" gap="1">hy'#194#173'phen'#194#173 +
    'ation fox to splitting justification,</u>'#10'}'#10'p|fontSize=12;' +
    'leading=14.399999999999999;alignment=center;spaceAfter=6||<a href=' +
    '"document:here" color="green"><u color="green" width="0.1*F" offse' +
    't="-0.2*f" kind="double" gap="1">words an</u> na'#195#175've</a> i' +
    's document table hy'#194#173'phen'#194#173'ation in'#10'}'#10'p|fo' +
    'ntSize=10;leading=12.0;alignment=center;fontName=Times-Roman;right' +
    'Indent=15;spaceBefore=12;spaceAfter=6;textColor=red;endDots=.;stri' +
    'keWidth=1;strikeOffset=2;strikeGap=2||in paper lazy words hy'#194#173 +
    'phen'#194#173'ation to &lt;tag&gt;'#10'p|fontSize=8;leading=9.6;fo' +
    'ntName=Helvetica;autoLeading=off;allowOrphans=1;underlineColor=red' +
    ';strikeColor=red;keepWithNext=1;bulletIndent=4;bulletAnchor=end;le' +
    'ftIndent=20|12.5|&amp; hy'#194#173'phen'#194#173'ation in splittin' +
    'g paper'#10'p|fontSize=15;leading=18.0;alignment=right;leftIndent=' +
    '10;rightIndent=15;spaceAfter=9;keepWithNext=1||hy'#194#173'phen'#194 +
    #173'ation caf'#195#169' fox '#226#130#172'5 the'#10'p|fontSize=8;l' +
    'eading=9.6;alignment=center;firstLineIndent=-8;borderPadding=3;jus' +
    'tifyLastLine=3||brown is it in '#226#130#172'5 justification, brow' +
    'n jumps Typography jumps the paper a no'#194#160'break over justif' +
    'ication, internationalisation a Quick paper an and Quick hy'#194#173 +
    'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able fox' +
    ' letters document letters &amp; paper a Typography '#226#130#172'5' +
    ' words caf'#195#169' of lazy brown a fox brown letters splitting p' +
    'age caf'#195#169' internationalisation and a brown letters documen' +
    't it un'#194#173'be'#194#173'liev'#194#173'able and to internation' +
    'alisation over paper it'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;alignment=justify;fontName=Helvetica-Bold;rightIndent=15;spaceB' +
    'efore=5;autoLeading=off;spaceShrinkage=0||<i><sub rise="3" size="7' +
    '0%">no'#194#160'break Quick of the un'#194#173'be'#194#173'liev'#194 +
    #173'able it paper no'#194#160'break</sub> '#226#130#172'5</i> '#10 +
    'p|fontSize=8;leading=9.6;alignment=center;spaceBefore=5;borderPadd' +
    'ing=3;allowOrphans=1||<bullet color="red" indent="3">a<b>b</b></bu' +
    'llet>to document '#226#130#172'5 it document un'#194#173'be'#194#173 +
    'liev'#194#173'able '#226#130#172'5 Typography Quick<u>na'#195#175'v' +
    'e over</u> a jumps and lazy'#10'rule|50|1|green|CENTER';
    Sum: '6cef26789a6ff15a53d224a7e8bbc2e0'),
    (Name: 'story100'; Spec:
    'doc|400|250|72,72,72,72|0'#10'pre|fontSize=8;leading=9.6;spaceBefo' +
    're=12;spaceAfter=6|line 0~  line 1~    line 2~      line 3~       ' +
    ' line 4~          line 5~            line 6'#10'p|fontSize=8;leadi' +
    'ng=9.6;alignment=right;rightIndent=10;spaceBefore=12;spaceAfter=6;' +
    'textTransform=lowercase;underlineOffset=-0.3*L||<strike>3.14 words' +
    ' an paper fox lazy</strike> '#10'p|fontSize=12;leading=14.39999999' +
    '9999999;alignment=right;spaceBefore=5;autoLeading=max;textTransfor' +
    'm=lowercase||<bullet color="red" indent="3">a<b>b</b></bullet>over' +
    ' document <font color="navy" size="-2">caf'#195#169' no'#194#160'b' +
    'reak &amp; &amp; paper</font> '#10'pre|fontSize=10;leading=12.0|li' +
    'ne 0~  line 1~    line 2~      line 3~        line 4~          lin' +
    'e 5~            line 6';
    Sum: '2a5e559a2b7f789a7199dac5b28fdd46'),
    (Name: 'story101'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=8;leadi' +
    'ng=9.6;alignment=justify;borderPadding=2 5;frameBreakBefore=1||<i>' +
    'words no'#194#160'break the</i> <b><i>reportlab hy'#194#173'phen'#194 +
    #173'ation lines caf'#195#169' jumps caf'#195#169' na'#195#175've</' +
    'i> hy'#194#173'phen'#194#173'ation</b> '#10'rule|100%|1|red|CENTER' +
    #10'kif|100|0|truncate'#10'anchor|spot'#10'rule|100%|2.5|green|LEFT' +
    #10'}'#10'p|fontSize=15;leading=18.0;spaceBefore=5;backColor=red;bo' +
    'rderPadding=2 5;allowWidows=0||<bullet color="red" indent="3">a<b>' +
    'b</b></bullet>words letters lazy the lazy '#10'rule|50|1|blue|LEFT' +
    #10'nf|f1'#10'p|fontSize=8;leading=9.6;alignment=right;autoLeading=' +
    'off;borderPadding=2 5;spaceShrinkage=0.1||na'#195#175've &lt;tag&g' +
    't; &lt;tag&gt; justification, caf'#195#169' letters caf'#195#169' ' +
    'justification, an an reportlab to abcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'p|f' +
    'ontSize=10;leading=12.0;alignment=left;fontName=Helvetica-Bold;spa' +
    'ceBefore=5;borderColor=#336699;borderWidth=1.5;borderPadding=1 2 3' +
    ' 4;splitLongWords=0;underlineWidth=2||to an the internationalisati' +
    'on &amp; &lt;tag&gt; Typography &lt;tag&gt; paragraph lazy paper b' +
    'rown in to paper fox reportlab reportlab brown letters in the an r' +
    'eportlab of is na'#195#175've paper un'#194#173'be'#194#173'liev'#194 +
    #173'able words'#10'sp|0|40';
    Sum: '77d9f7ca9670f678dc1700471f9d8c22'),
    (Name: 'story102'; Spec:
    'doc|300|300|72,72,72,72|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'pre|fontSize=10;le' +
    'ading=12.0;alignment=center;allowWidows=0|line 0~  line 1~    line' +
    ' 2~      line 3~        line 4'#10'p|fontSize=10;leading=12.0;alig' +
    'nment=left;spaceBefore=5;keepWithNext=1||<a href="pdf:other.pdf" c' +
    'olor="red">paper document document Typography of no'#194#160'break' +
    ' paper</a> '#10'p|fontSize=10;leading=12.0;keepWithNext=1||a docum' +
    'ent caf'#195#169' Typography xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxx 3.14'#10'p|fontSize=10;leading=12.0;autoLe' +
    'ading=min;borderColor=red;borderWidth=1;borderRadius=3||<bullet co' +
    'lor="red" indent="3">a<b>b</b></bullet>of'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;alignment=justify;leftIndent=25;rightIndent=1' +
    '0;firstLineIndent=12;spaceBefore=12;autoLeading=max;allowOrphans=1' +
    '||hy'#194#173'phen'#194#173'ation splitting letters &amp; over'#10 +
    'p|fontSize=10;leading=12.0;alignment=center;firstLineIndent=-8;all' +
    'owWidows=0||<u color="#336699" width="0.1*F" offset="-0.2*f" kind=' +
    '"double" gap="1"><nobr>in lazy page hy'#194#173'phen'#194#173'atio' +
    'n</nobr> it</u> <i>a paragraph brown table Typography table</i> re' +
    'portlab un'#194#173'be'#194#173'liev'#194#173'able splitting dog. ' +
    'na'#195#175've Quick<unichar code="0x20ac"/> justification, paragr' +
    'aph over the <u color="green" width="0.1*F" offset="-0.2*f" kind="' +
    'double" gap="1"><strike>'#226#130#172'5 no'#194#160'break of na'#195 +
    #175've over in na'#195#175've paragraph</strike> caf'#195#169'</u>' +
    ' caf'#195#169' justification, Typography Quick an paragraph '#226#130 +
    #172'5 an an &lt;tag&gt; words &amp; of lazyparagraph in letters in' +
    ' '#226#130#172'5 document lazy<a name="here"/><font face="times"><' +
    'u>table</u> an</font> <i>splitting justification, caf'#195#169' no' +
    #194#160'break un'#194#173'be'#194#173'liev'#194#173'able in</i><li' +
    'nk href="#here" underline="1" ucolor="rgb(10,200,30)">3.14 caf'#195 +
    #169' hy'#194#173'phen'#194#173'ation &lt;tag&gt; and Quick &lt;tag' +
    '&gt; Quick</link> ';
    Sum: 'c857f04dc787d09a32670bf9c82638c9'),
    (Name: 'story103'; Spec:
    'doc|220|500|40,40,30,30|1'#10'rule|80%|1|green|LEFT'#10'p|fontSize' +
    '=8;leading=9.6;alignment=justify;fontName=Helvetica-Bold;spaceBefo' +
    're=5;autoLeading=off;endDots=.;splitLongWords=0;underlineOffset=-1' +
    ';linkUnderline=1||<i><i>3.14 lazy page letters 3.14 Typography</i>' +
    ' page</i> '#10'pbne|'#10'kif|100|0|shrink'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;alignment=justify;spaceBefore=12;spaceAfter=6' +
    ';allowOrphans=1;endDots= .;spaceShrinkage=0||Quick internationalis' +
    'ation of words tofox 3.14 over caf'#195#169' page justification, u' +
    'n'#194#173'be'#194#173'liev'#194#173'able reportlab<greek>abc</gre' +
    'ek> splitting paragraph in paper and paper hy'#194#173'phen'#194#173 +
    'ation Typography it justification, brown &amp; splitting Typograph' +
    'y &amp;<br/> <a href="pdf:other.pdf" color="rgb(10,200,30)"><strik' +
    'e>dog. jumps brown</strike> paragraph</a> '#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;alignment=center;leftIndent=10;spaceAfter=6;' +
    'allowOrphans=1;justifyLastLine=3;underlineWidth=2;bulletIndent=4;b' +
    'ulletAnchor=numeric;leftIndent=20|'#226#128#162'|is words<onDraw n' +
    'ame="dot" label="ab"/> splitting an<onDraw name="dot" label="ab"/>' +
    ' <u>paper is of</u> <sub rise="3" size="70%">no'#194#160'break 3.1' +
    '4 a hy'#194#173'phen'#194#173'ation no'#194#160'break lazy un'#194 +
    #173'be'#194#173'liev'#194#173'able lines</sub> page table na'#195#175 +
    've paper of caf'#195#169' an letters <font face="Symbol">un'#194#173 +
    'be'#194#173'liev'#194#173'able</font> letters no'#194#160'break ov' +
    'er is page<img src="pygold.png"/> document splitting lazy hy'#194#173 +
    'phen'#194#173'ation<br/> '#10'}'#10'pre|fontSize=10;leading=12.0;a' +
    'llowOrphans=1|line 0~  line 1~    line 2~      line 3~        line' +
    ' 4~          line 5'#10'rule|80%|1|green|LEFT'#10'p|fontSize=8;lea' +
    'ding=9.6;borderColor=red;borderWidth=1;borderRadius=3;endDots= .||' +
    '<para align="right" fg="blue" size="9" lindent="+5">justification,' +
    ' justification, brown&amp; and is over jumps<unichar code="0x20ac"' +
    '/> caf'#195#169' hy'#194#173'phen'#194#173'ation splitting reportl' +
    'ab an is </para>';
    Sum: '2df1d4ce034a6a339b9c1c2cd27852c9'),
    (Name: 'story104'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'kt'#10'p|fontSize=' +
    '8;leading=9.6;alignment=center;justifyBreaks=1;underlineColor=red;' +
    'strikeColor=red||<font face="Helvetica-Bold">reportlab brown a 3.1' +
    '4 an justification, dog. is</font><link href="#here" underline="1"' +
    ' ucolor="navy">reportlab in '#226#130#172'5</link>words page to do' +
    'cument it page caf'#195#169' un'#194#173'be'#194#173'liev'#194#173 +
    'able 3.14 and hy'#194#173'phen'#194#173'ationun'#194#173'be'#194#173 +
    'liev'#194#173'able caf'#195#169' reportlab Quick page the 3.14 spl' +
    'itting<seq id="x"/><i>of dog. in jumps justification,</i> <sub ris' +
    'e="3" size="70%"><b>3.14 lines no'#194#160'break table justificati' +
    'on,</b> &lt;tag&gt;</sub>Typography '#226#130#172'5 it dog.<a href' +
    '="pdf:other.pdf" color="blue"><strong><em>document table and jumps' +
    ' fox jumps</em></strong> and</a> <nobr>it 3.14 to of Quick to</nob' +
    'r><span backColor="green">3.14 letters lazy document words letters' +
    '</span> '#10'}'#10'sp|0|5'#10'p|fontSize=10;leading=12.0;textTrans' +
    'form=capitalize;splitLongWords=0||<sub rise="3" size="70%">documen' +
    't</sub> <nobr>reportlab brown fox '#226#130#172'5 document to Typo' +
    'graphy</nobr> justification, na'#195#175've &amp; paper an fox an ' +
    'na'#195#175've of Typography letters un'#194#173'be'#194#173'liev'#194 +
    #173'ablereportlab of 3.14 <i>na'#195#175've over Typography na'#195 +
    #175've and document splitting letters</i> ';
    Sum: 'a8160374d1ddd840c4e79b1fdf4c86c3'),
    (Name: 'story105'; Spec:
    'doc|400|250|72,72,72,72|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=center;fontName=Times-Roman;spaceBefore=12;textTran' +
    'sform=capitalize||justification, na'#195#175've fox paragraph lazy' +
    ' lazy page hy'#194#173'phen'#194#173'ation &lt;tag&gt; &lt;tag&gt;' +
    ' fox page Typography table over abcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij and and w' +
    'ords an table it over Typography to page internationalisation pape' +
    'r brown 3.14 letters splitting over justification, dog. the over w' +
    'ords of no'#194#160'break of in words dog. is un'#194#173'be'#194#173 +
    'liev'#194#173'able na'#195#175've dog. '#226#130#172'5 to hy'#194#173 +
    'phen'#194#173'ation table dog. it &amp; the '#226#130#172'5 it bro' +
    'wn page no'#194#160'break'#10'p|fontSize=15;leading=18.0;leftInden' +
    't=10;spaceBefore=5;borderPadding=2 5||in table na'#195#175've para' +
    'graph Typography a brown<img src="pygold.png" width="20" height="1' +
    '5" valign="3"/> hy'#194#173'phen'#194#173'ation and<unichar name="' +
    'greek small letter alpha"/>splitting a reportlab over &amp; Typogr' +
    'aphy<unichar name="greek small letter alpha"/> '#10'p|fontSize=8;l' +
    'eading=9.6;leftIndent=10;rightIndent=10;autoLeading=off;underlineO' +
    'ffset=-0.3*L||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxx an in letters '#226#130#172'5 dog. lazy reportlab reportl' +
    'ab caf'#195#169' is &amp; Quick'#10'anchor|spot'#10'p|fontSize=10;' +
    'leading=12.0;alignment=justify||<para align="right" fg="blue" size' +
    '="9" lindent="+5"><nobr>&amp; splitting table internationalisation' +
    '</nobr> <font color="green" size="-2">internationalisation words a' +
    ' words &amp; lazy in</font> <span backColor="green">&lt;tag&gt; to' +
    ' na'#195#175've to justification, of &amp;</span> <a href="mailto:' +
    'a@example.com" color="green"><span backColor="navy">paper</span> &' +
    'amp;</a> <sub rise="3" size="70%">justification, caf'#195#169'</su' +
    'b> na'#195#175've page<unichar code="0x20ac"/>reportlab page parag' +
    'raph jumps Typography to hy'#194#173'phen'#194#173'ation internati' +
    'onalisationan paper the no'#194#160'break lazy<seq id="x"/><u>repo' +
    'rtlab of</u> paper Typography to Quick <sub rise="3" size="70%">th' +
    'e dog. no'#194#160'break</sub><u color="rgb(10,200,30)" width="0.1' +
    '*F" offset="-0.2*f" kind="double" gap="1">&amp; caf'#195#169' lett' +
    'ers a brown</u> <link href="#here" underline="1" ucolor="navy"><u ' +
    'color="green" width="0.1*F" offset="-0.2*f" kind="double" gap="1">' +
    #226#130#172'5 na'#195#175've words table words paper over Typograp' +
    'hy</u> to</link><a href="document:here" color="rgb(10,200,30)">and' +
    ' no'#194#160'break it no'#194#160'break of jumps reportlab</a> </p' +
    'ara>'#10'sp|0|5';
    Sum: 'e8d9f6c308c3eb48c7ee292706937180'),
    (Name: 'story106'; Spec:
    'doc|220|500|20,30,10,25|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'indent|15|10'#10'p|f' +
    'ontSize=10;leading=12.0;alignment=justify;spaceAfter=6;autoLeading' +
    '=min;textColor=green;borderColor=red;borderWidth=1;borderRadius=3;' +
    'allowWidows=0;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|12' +
    '.5|abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghij un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble'#10'indent|-15|-10'#10'kif|0|120|overflow'#10'rule|100%|1|navy' +
    '|CENTER'#10'pre|fontSize=12;leading=14.399999999999999;spaceShrink' +
    'age=0.1|line 0~  line 1~    line 2'#10'}'#10'kif|100|0|error'#10'i' +
    'mg|||direct|LEFT'#10'p|fontSize=12;leading=14.399999999999999;left' +
    'Indent=25;autoLeading=max;underlineWidth=0.05*F;bulletIndent=4;bul' +
    'letAnchor=middle;leftIndent=20|12.5|no'#194#160'break and to '#226 +
    #130#172'5 splitting '#226#130#172'5<img src="pygold.png"/><font fa' +
    'ce="Helvetica-Bold">it '#226#130#172'5 &amp; over</font> <nobr><i>' +
    'caf'#195#169' reportlab dog. a in na'#195#175've</i> justification' +
    ',</nobr> '#10'}'#10'p|fontSize=12;leading=14.399999999999999;first' +
    'LineIndent=12;spaceAfter=9;autoLeading=off;textColor=#336699||<bul' +
    'let color="red" indent="3">a<b>b</b></bullet>un'#194#173'be'#194#173 +
    'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173'able docu' +
    'ment reportlab letters an in an letters and '#226#130#172'5 in is ' +
    'words ';
    Sum: 'ae64628e6bcb356257fb1bcf58cd0214'),
    (Name: 'story107'; Spec:
    'doc|220|500|72,72,72,72|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;alignment=left;fontName=Helvetica-Bold;rightI' +
    'ndent=15;spaceBefore=5;spaceAfter=9;textColor=navy;underlineWidth=' +
    '2;strikeWidth=1;strikeOffset=2;strikeGap=2||'#226#130#172'5 jumps ' +
    'is justification, document caf'#195#169' a<a name="here"/><font co' +
    'lor="navy" size="+3">&lt;tag&gt; hy'#194#173'phen'#194#173'ation l' +
    'etters</font> Typography over&alpha;&nbsp;&#65;&#x42;&nosuch;<span' +
    ' backColor="rgb(10,200,30)"><b>na'#195#175've &lt;tag&gt; paper</b' +
    '> page</span>is paper page document<i>internationalisation it dog.' +
    ' splitting '#226#130#172'5 document page</i>it lazy document table' +
    ' letters in reportlab '#10'kif|100|60|error'#10'sp|0|40'#10'p|font' +
    'Size=10;leading=12.0;alignment=justify;borderPadding=3;allowWidows' +
    '=0;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|12.5|'#226#130 +
    #172'5 jumps a splitting dog. an'#10'}'#10'p|fontSize=8;leading=9.6' +
    ';firstLineIndent=-8;spaceBefore=5||<font color="navy" size="+3">a<' +
    '/font> Quick a lines reportlab Quick splitting<seq/> <link href="#' +
    'here" underline="1" ucolor="blue">of an page reportlab to paragrap' +
    'h</link> and in &lt;tag&gt;<br/> lines hy'#194#173'phen'#194#173'a' +
    'tion<sub rise="3" size="70%">Typography brown Typography</sub> let' +
    'ters it document words it jumps the an a Typographyreportlab to it' +
    ' 3.14 fox an no'#194#160'break Quick of table justification, justi' +
    'fication, page jumps &amp; '#226#130#172'5 3.14 lines un'#194#173'b' +
    'e'#194#173'liev'#194#173'able Quick paper &lt;tag&gt; document Typ' +
    'ography<br/><u><nobr>letters and splitting justification, internat' +
    'ionalisation jumps paper</nobr> in</u>';
    Sum: 'error: LayoutError'),
    (Name: 'story108'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'npt|one'#10'sp|' +
    '0|40'#10'p|fontSize=8;leading=9.6;fontName=Helvetica-Bold;autoLead' +
    'ing=max;linkUnderline=1;pageBreakBefore=1||<b><a href="mailto:a@ex' +
    'ample.com" color="rgb(10,200,30)">it Quick no'#194#160'break</a> s' +
    'plitting</b> <sub rise="3" size="70%">Quick paper un'#194#173'be'#194 +
    #173'liev'#194#173'able Typography it hy'#194#173'phen'#194#173'ati' +
    'on na'#195#175've the</sub> '#10'p|fontSize=8;leading=9.6;leftInde' +
    'nt=25;spaceBefore=12;borderColor=rgb(10,200,30);borderWidth=1.5||o' +
    'f xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx laz' +
    'y jumps 3.14'#10'kif|150|120|shrink'#10'pre|fontSize=15;leading=18' +
    '.0;alignment=justify|line 0~  line 1~    line 2~      line 3'#10'p' +
    're|fontSize=15;leading=18.0;autoLeading=min;textColor=rgb(10,200,3' +
    '0)|line 0~  line 1'#10'}'#10'pre|fontSize=8;leading=9.6|line 0~  l' +
    'ine 1~    line 2~      line 3~        line 4~          line 5~    ' +
    '        line 6'#10'p|fontSize=10;leading=12.0;spaceAfter=9;borderP' +
    'adding=2 5;allowWidows=0;allowOrphans=1;justifyBreaks=1||over the ' +
    'caf'#195#169' to'#10'img|||direct|RIGHT'#10'p|fontSize=12;leading=' +
    '14.399999999999999;alignment=justify;spaceBefore=12;autoLeading=ma' +
    'x;borderColor=rgb(10,200,30);borderWidth=1.5;justifyBreaks=1;space' +
    'Shrinkage=0||the internationalisation dog. justification,';
    Sum: '0fabb200555eb344e9a882566b074951'),
    (Name: 'story109'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o||20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'npt|one,*,two'#10'i' +
    'mg|30|20|direct|LEFT'#10'kif|100|0|truncate'#10'p|fontSize=15;lead' +
    'ing=18.0;fontName=Times-Roman||lazy a '#226#130#172'5 caf'#195#169 +
    ' letters in paper is xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxx of and lines na'#195#175've document it jumps of &' +
    'lt;tag&gt; of justification, to Quick splitting '#226#130#172'5 do' +
    'cument paper of paragraph a na'#195#175've Quick'#10'pre|fontSize=' +
    '8;leading=9.6;autoLeading=off;backColor=rgb(10,200,30)|line 0~  li' +
    'ne 1~    line 2~      line 3~        line 4~          line 5'#10'}';
    Sum: 'd0e1bf5ca1357eebc6891d173361db04'),
    (Name: 'story110'; Spec:
    'doc|220|500|40,40,30,30|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;keepWithNext=1||dog. words internationalisati' +
    'on internationalisation lines'#10'p|fontSize=8;leading=9.6;autoLea' +
    'ding=max;allowWidows=0;endDots= .;justifyBreaks=1;keepWithNext=1||' +
    'in in caf'#195#169' of table to lazy it'#10'p|fontSize=10;leading=' +
    '12.0;fontName=Helvetica-Bold;allowOrphans=1;endDots= .;splitLongWo' +
    'rds=0;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|<strong><e' +
    'm><sub rise="3" size="70%">Typography table justification, table p' +
    'aragraph to and</sub> Typography</em></strong> '#10'list|bulletTyp' +
    'e=1;leftIndent=18;start=4;spaceBefore=6;spaceAfter=8'#10'p|fontSiz' +
    'e=8;leading=9.6||<font color="green" size="+3"><b>un'#194#173'be'#194 +
    #173'liev'#194#173'able jumps lazy</b> internationalisation</font> ' +
    'no'#194#160'break of table is justification, paragraph reportlab<u' +
    'nichar name="greek small letter alpha"/> <super>no'#194#160'break ' +
    'fox</super> in it<greek>abc</greek> is no'#194#160'break &amp;<uni' +
    'char code="0x20ac"/> '#10'}'#10'p|fontSize=10;leading=12.0;alignme' +
    'nt=justify;firstLineIndent=12;spaceAfter=6;textColor=green;allowWi' +
    'dows=0;justifyBreaks=1;spaceShrinkage=0;strikeWidth=1;strikeOffset' +
    '=2;strikeGap=2||internationalisation justification, dog. over a &a' +
    'mp; it<img src="pygold.png"/>it an&alpha;&nbsp;&#65;&#x42;&nosuch;' +
    ' <b><sub rise="3" size="70%">an reportlab Quick letters an letters' +
    '</sub> table</b> caf'#195#169' splitting lines Quick<seq/><super><' +
    'b>and</b> brown</super> a Typography reportlab 3.14 <strike>Quick<' +
    '/strike> un'#194#173'be'#194#173'liev'#194#173'able in hy'#194#173 +
    'phen'#194#173'ation hy'#194#173'phen'#194#173'ation document and '#10 +
    'p|fontSize=10;leading=12.0;splitLongWords=0||lines the fox &lt;tag' +
    '&gt; paper over letters page <i><i>Typography fox an document</i> ' +
    'splitting</i> <strike><b>hy'#194#173'phen'#194#173'ation dog.</b> ' +
    'Quick</strike> splitting paragraph of<u color="rgb(10,200,30)" wid' +
    'th="0.1*F" offset="-0.2*f" kind="double" gap="1">internationalisat' +
    'ion Quick brown a reportlab lines na'#195#175've</u> <i><i>of fox<' +
    '/i> '#226#130#172'5</i> reportlab document un'#194#173'be'#194#173 +
    'liev'#194#173'able justification, letters &amp; internationalisati' +
    'on caf'#195#169' <b><b>internationalisation</b> is</b><nobr>caf'#195 +
    #169' to hy'#194#173'phen'#194#173'ation na'#195#175've paragraph</' +
    'nobr> <i>document</i>brown '#226#130#172'5 words justification, &l' +
    't;tag&gt; 3.14 Typography Quick lazy 3.14 lazy table table Typogra' +
    'phy splitting brownparagraph lazy lazy to an splitting un'#194#173 +
    'be'#194#173'liev'#194#173'able '#226#130#172'5'#10'indent|15|10'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;leftIndent=25;spaceBe' +
    'fore=12;spaceAfter=9||fox letters caf'#195#169' of internationalis' +
    'ation over lines is document splitting is jumps splitting and lett' +
    'ers letters justification, hy'#194#173'phen'#194#173'ation no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation of the in lines is parag' +
    'raph Quick splitting Typography table'#10'indent|-15|-10'#10'pbne|';
    Sum: 'ca0f1c6a257169afc0caf87e69c3406e'),
    (Name: 'story111'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=10;lead' +
    'ing=12.0;leftIndent=25;firstLineIndent=-8;spaceAfter=9;autoLeading' +
    '=min||<sub rise="3" size="70%">brown dog. &lt;tag&gt; an letters l' +
    'azy</sub> <font face="times">Typography document splitting paper</' +
    'font> lazy over paper letters na'#195#175've<span backColor="blue"' +
    '>Quick splitting and of is na'#195#175've &amp;</span> <b>Typograp' +
    'hy the</b> over lines letters of over <nobr>in an to reportlab '#226 +
    #130#172'5</nobr> <b>to</b> <strong><em>splitting '#226#130#172'5 a' +
    'nd</em></strong><strong><em>an paper table</em></strong> <font col' +
    'or="#336699" size="0.2in"><b>fox an paper justification, paragraph' +
    ' justification, paper the</b> &amp;</font> <nobr>paragraph fox pag' +
    'e</nobr> of paragraph is paper dog. brown justification, &amp;'#10 +
    'p|fontSize=15;leading=18.0;leftIndent=10;spaceAfter=9;splitLongWor' +
    'ds=0;spaceShrinkage=0;bulletIndent=4;bulletAnchor=numeric;leftInde' +
    'nt=20|'#226#128#162'|the to xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx splitting in'#10'kt'#10'img|||direct|LEFT'#10 +
    '}'#10'p|fontSize=10;leading=12.0;alignment=center;fontName=Times-R' +
    'oman;leftIndent=25;borderColor=red;borderWidth=1;borderRadius=3||d' +
    'og. abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghij'#10'pre|fontSize=10;leading=12.0;spac' +
    'eAfter=9|line 0'#10'p|fontSize=10;leading=12.0;alignment=justify;s' +
    'paceBefore=12;justifyBreaks=1||<u color="blue" width="0.1*F" offse' +
    't="-0.2*f" kind="double" gap="1">reportlab '#226#130#172'5 Typogra' +
    'phy reportlab words</u> ';
    Sum: '6cc62ba4ff0262e24a5a54edec1df127'),
    (Name: 'story112'; Spec:
    'doc|300|300|20,30,10,25|0'#10'tpl|one||20,20,260,260,f1'#10'tpl|tw' +
    'o|one|20,20,125.0,260,f1;155.0,20,125.0,240,f2'#10'kt'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=justify;fontName=Helvetica-Bold;textC' +
    'olor=blue||splitting paragraph Quick brown to &amp; lines<b><nobr>' +
    'hy'#194#173'phen'#194#173'ation an</nobr> an</b> over in Typograph' +
    'y paragraph page<onDraw name="dot" label="ab"/> '#10'}'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=justify;spaceBefore=12;spaceAfter=9;' +
    'autoLeading=min;justifyBreaks=1;spaceShrinkage=0;underlineOffset=-' +
    '0.3*L;bulletIndent=4;bulletAnchor=end;leftIndent=20|12.5|no'#194#160 +
    'break &amp; jumps na'#195#175've page <b>fox reportlab page lazy '#226 +
    #130#172'5 fox &lt;tag&gt;</b><font color="navy" size="0.2in">over ' +
    #226#130#172'5</font> <u>and Quick dog. words internationalisation ' +
    'splitting hy'#194#173'phen'#194#173'ation</u> a words splitting li' +
    'nes over fox it dog.to un'#194#173'be'#194#173'liev'#194#173'able ' +
    #226#130#172'5 caf'#195#169' '#226#130#172'5 '#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=justify;underlineOffset=-0.3*L||justification,' +
    ' fox Typography Typography in 3.14<font color="navy" size="+3"><u ' +
    'color="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1' +
    '">Typography paper and</u> Quick</font> <strong><em><link href="#h' +
    'ere" underline="1" ucolor="blue">the Quick</link> table</em></stro' +
    'ng> reportlab &lt;tag&gt; paragraph page the &amp; reportlab fox<u' +
    '>un'#194#173'be'#194#173'liev'#194#173'able lazy the in Quick page' +
    ' na'#195#175've jumps</u>jumps no'#194#160'break paper Typography ' +
    'justification, caf'#195#169' '#10'pbne|one'#10'kif|150|120|truncat' +
    'e'#10'img|30|20|direct|CENTER'#10'p|fontSize=12;leading=14.3999999' +
    '99999999;alignment=justify;fontName=Helvetica-Bold;spaceAfter=6;au' +
    'toLeading=min;justifyBreaks=1;strikeWidth=1;strikeOffset=2;strikeG' +
    'ap=2||<super>&amp; na'#195#175've internationalisation 3.14 it</su' +
    'per> '#10'}'#10'p|fontSize=8;leading=9.6;alignment=center;fontName' +
    '=Helvetica;leftIndent=25;underlineWidth=0.05*F||the brown lazy <sp' +
    'an backColor="red">the &lt;tag&gt; un'#194#173'be'#194#173'liev'#194 +
    #173'able internationalisation</span> un'#194#173'be'#194#173'liev'#194 +
    #173'able Quick an paper paragraph paper<img src="pygold.png" width' +
    '="20" height="15" valign="top"/> paragraph and to page an fox docu' +
    'ment the is<a name="here"/> <link href="#here" underline="1" ucolo' +
    'r="navy">Typography and to it Quick 3.14 document na'#195#175've</' +
    'link> ';
    Sum: '94b2086af51b45560f7d7370bd3484d9'),
    (Name: 'story113'; Spec:
    'doc|400|250|20,30,10,25|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o||20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;alignment=justify;fontName=Helvetica-Bold;s' +
    'paceAfter=9;textColor=navy;splitLongWords=0||WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW of an Typography and jumps page an brown words report' +
    'lab lazy splitting'#10'p|fontSize=8;leading=9.6;fontName=Times-Rom' +
    'an;rightIndent=15;spaceBefore=12;spaceAfter=9||over'#10'p|fontSize' +
    '=10;leading=12.0;rightIndent=10;underlineOffset=-1;strikeWidth=1;s' +
    'trikeOffset=2;strikeGap=2||reportlab splitting brown page'#10'rule' +
    '|100%|1|green|RIGHT'#10'cond|100';
    Sum: '748a0d9a4a4a5b0b82a11fd030dabdd1'),
    (Name: 'story114'; Spec:
    'doc|220|500|72,72,72,72|1'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o||20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'kif|0|120|overflow'#10 +
    'p|fontSize=15;leading=18.0;alignment=left;spaceBefore=12;linkUnder' +
    'line=1||and is dog. dog. lazy '#226#130#172'5 Quick words reportla' +
    'b an &lt;tag&gt; dog. table of is is justification, the caf'#195#169 +
    ' is internationalisation reportlab fox splitting internationalisat' +
    'ion brown it document splitting brown of a jumps lazy Typography t' +
    'able &amp; hy'#194#173'phen'#194#173'ation it splitting Quick un'#194 +
    #173'be'#194#173'liev'#194#173'able of over lazy hy'#194#173'phen'#194 +
    #173'ation a the table splitting lines the internationalisation no'#194 +
    #160'break reportlab lines lazy page fox &amp;'#10'}'#10'p|fontSize' +
    '=8;leading=9.6;fontName=Times-Roman;spaceBefore=5;underlineWidth=0' +
    '.05*F;bulletIndent=0;bulletAnchor=numeric;leftIndent=20|-|letters ' +
    '&lt;tag&gt; a lazycaf'#195#169' hy'#194#173'phen'#194#173'ation<un' +
    'ichar name="greek small letter alpha"/><super>Typography</super> <' +
    'font color="rgb(10,200,30)" size="7"><b>an reportlab Quick</b> let' +
    'ters</font>to of a '#226#130#172'5 paper of dog. to&alpha;&nbsp;&#' +
    '65;&#x42;&nosuch; '#10'kif|150|0|error'#10'p|fontSize=10;leading=1' +
    '2.0;alignment=justify;leftIndent=10;firstLineIndent=-8;backColor=#' +
    '336699;endDots=.||table WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'rule' +
    '|50|1|red|RIGHT'#10'}'#10'sp|0|12'#10'p|fontSize=15;leading=18.0;s' +
    'paceBefore=5;spaceAfter=6;autoLeading=max;allowOrphans=1;underline' +
    'Offset=-0.3*L||<para align="right" fg="blue" size="9" lindent="+5"' +
    '><b>paper splitting</b> un'#194#173'be'#194#173'liev'#194#173'able' +
    ' the &lt;tag&gt; in splitting &amp; &amp; the Typography to justif' +
    'ication, </para>'#10'kt'#10'pre|fontSize=10;leading=12.0|line 0~  ' +
    'line 1~    line 2~      line 3~        line 4~          line 5~   ' +
    '         line 6'#10'img|40|40|proportional|CENTER'#10'p|fontSize=1' +
    '2;leading=14.399999999999999;leftIndent=10;spaceBefore=12;borderPa' +
    'dding=1 2 3 4;justifyLastLine=3||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    ' '#226#130#172'5'#10'}'#10'p|fontSize=12;leading=14.39999999999999' +
    '9;alignment=justify;fontName=Helvetica-Bold;allowOrphans=1;strikeW' +
    'idth=1;strikeOffset=2;strikeGap=2||jumps &lt;tag&gt; na'#195#175'v' +
    'e jumps'#10'kt'#10'p|fontSize=8;leading=9.6;alignment=center;split' +
    'LongWords=0||dog. jumps Typography ainternationalisation paragraph' +
    ' justification, brown of over is<unichar code="0x20ac"/> jumps is ' +
    'Typography fox paper page <a href="#here" color="blue">&lt;tag&gt;' +
    ' &amp; letters a over and in it</a><a href="document:here" color="' +
    'blue">and Typography words '#226#130#172'5 na'#195#175've dog. to ' +
    'reportlab</a> '#10'p|fontSize=10;leading=12.0;alignment=justify;sp' +
    'aceBefore=12;backColor=rgb(10,200,30)||<u>words and</u>page <link ' +
    'href="#here" underline="1" ucolor="blue">Typography it paragraph n' +
    'o'#194#160'break dog. over na'#195#175've dog.</link>'#10'}';
    Sum: 'f8a57f03d3c4b7503d42713007a36c84'),
    (Name: 'story115'; Spec:
    'doc|220|500|20,30,10,25|0'#10'tpl|one||20,20,180,460,f1'#10'tpl|tw' +
    'o|one|20,20,85.0,460,f1;115.0,20,85.0,440,f2'#10'p|fontSize=10;lea' +
    'ding=12.0;alignment=justify;firstLineIndent=-8;spaceAfter=6;endDot' +
    's=.;pageBreakBefore=1;bulletIndent=0;bulletAnchor=middle;leftInden' +
    't=20|12.5|Typography table document words '#226#130#172'5'#10'sp|0' +
    '|40'#10'list|bulletType=i;leftIndent=25;start=9;bulletDedent=12'#10 +
    'p|fontSize=15;leading=18.0||<bullet color="red" indent="3">a<b>b</' +
    'b></bullet>and table to brown abcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij splitting 3' +
    '.14 over dog. jumps the &amp; brown to Typography document'#10'p|f' +
    'ontSize=8;leading=9.6;alignment=justify;textColor=rgb(10,200,30)||' +
    'it is internationalisation fox '#10'item||bulletType=i;leftIndent=' +
    '30'#10'p|fontSize=8;leading=9.6;alignment=justify;fontName=Times-R' +
    'oman;spaceBefore=5;borderColor=red;borderWidth=1;borderRadius=3;bu' +
    'lletIndent=4;bulletAnchor=numeric;leftIndent=20|'#226#128#162'|<i>' +
    'page &lt;tag&gt; caf'#195#169' caf'#195#169'</i> hy'#194#173'phen'#194 +
    #173'ation<strong><em>jumps un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble a</em></strong> '#10'}'#10'p|fontSize=15;leading=18.0||a repor' +
    'tlab lazy '#226#130#172'5 reportlab an document of<sub rise="3" si' +
    'ze="70%">and Quick table justification, a dog. the un'#194#173'be'#194 +
    #173'liev'#194#173'able</sub> '#10'}'#10'npt|one,*,two'#10'kt'#10'p' +
    're|fontSize=10;leading=12.0;underlineColor=green;strikeColor=red|l' +
    'ine 0~  line 1~    line 2~      line 3~        line 4~          li' +
    'ne 5~            line 6'#10'p|fontSize=8;leading=9.6;fontName=Helv' +
    'etica-Bold;spaceAfter=6;borderColor=green;borderWidth=1.5;allowWid' +
    'ows=0;textTransform=none||<para align="right" fg="blue" size="9" l' +
    'indent="+5">over words letters it Quick page caf'#195#169' jumps p' +
    'aragraph na'#195#175've &lt;tag&gt; paragraph abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij</para>'#10'sp|0|12'#10'}';
    Sum: '6466857a5bcbe263260314219947ad01'),
    (Name: 'story116'; Spec:
    'doc|400|250|72,72,72,72|0'#10'tpl|one||20,20,360,210,f1'#10'tpl|tw' +
    'o|one|20,20,175.0,210,f1;205.0,20,175.0,190,f2'#10'rule|50|1|rgb(1' +
    '0,200,30)|LEFT'#10'anchor|spot'#10'p|fontSize=15;leading=18.0;alig' +
    'nment=center;splitLongWords=0||<nobr>jumps caf'#195#169' no'#194#160 +
    'break internationalisation over brown &amp; lazy</nobr>';
    Sum: '1512a64be0770cf94a26960adcfa8baa'),
    (Name: 'story117'; Spec:
    'doc|220|500|20,30,10,25|0'#10'p|fontSize=10;leading=12.0;borderCol' +
    'or=red;borderWidth=1;borderRadius=3;allowWidows=0;allowOrphans=1;j' +
    'ustifyBreaks=1||<para align="right" fg="blue" size="9" lindent="+5' +
    '"><u>3.14 internationalisation hy'#194#173'phen'#194#173'ation Typ' +
    'ography hy'#194#173'phen'#194#173'ation 3.14 page reportlab</u> <a' +
    ' href="https://example.com/a" color="#336699"><strike>justificatio' +
    'n, internationalisation</strike> reportlab</a> <font color="navy" ' +
    'size="14"><b>table reportlab Quick in the lines words words</b> br' +
    'own</font> </para>'#10'p|fontSize=10;leading=12.0;alignment=left;f' +
    'ontName=Courier;rightIndent=15;spaceBefore=12;autoLeading=min;text' +
    'Color=#336699;underlineColor=#336699;strikeColor=red||of an in 3.1' +
    '4 a Typography fox<unichar code="0x20ac"/> '#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=justify;spaceAfter=6||is justification, &lt;tag' +
    '&gt; reportlab '#226#130#172'5 justification, '#10'kt'#10'p|fontSi' +
    'ze=10;leading=12.0;alignment=justify;fontName=Times-Roman;autoLead' +
    'ing=max;endDots= .;spaceShrinkage=0;strikeWidth=1;strikeOffset=2;s' +
    'trikeGap=2||caf'#195#169#10'sp|0|40'#10'rule|50|2.5|navy|RIGHT'#10 +
    '}'#10'rule|100%|1|red|RIGHT'#10'img|40|40|proportional|RIGHT'#10'p' +
    '|fontSize=10;leading=12.0;alignment=justify;fontName=Courier;endDo' +
    'ts=.;keepWithNext=1||splitting of WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'W &amp; paragraph the'#10'p|fontSize=10;leading=12.0;alignment=jus' +
    'tify;allowOrphans=1;textTransform=none;underlineOffset=-0.3*L||tab' +
    'le letters it caf'#195#169' brown Quick 3.14';
    Sum: 'e3889aa2a2179dda964b66144c8213cf'),
    (Name: 'story118'; Spec:
    'doc|400|250|20,30,10,25|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=right;fontName=Times-Roman;spaceAfter=9;textColor=r' +
    'ed;backColor=green;borderPadding=2 5;bulletIndent=4;bulletAnchor=n' +
    'umeric;leftIndent=20|-|document &lt;tag&gt; fox caf'#195#169' '#226 +
    #130#172'5 &amp; no'#194#160'break jumps page &amp; brown 3.14 word' +
    's words justification, letters &lt;tag&gt; is 3.14 lines fox paper' +
    ' letters dog. paragraph the in in in dog. lazy '#226#130#172'5 Qui' +
    'ck page '#10'p|fontSize=10;leading=12.0;fontName=Times-Roman;textC' +
    'olor=#336699;allowOrphans=1;justifyBreaks=1||<sub rise="3" size="7' +
    '0%"><i>Quick letters splitting</i> un'#194#173'be'#194#173'liev'#194 +
    #173'able</sub> over fox of dog. un'#194#173'be'#194#173'liev'#194#173 +
    'able un'#194#173'be'#194#173'liev'#194#173'able '#10'p|fontSize=15' +
    ';leading=18.0;rightIndent=10;spaceBefore=12;autoLeading=max;border' +
    'Color=red;borderWidth=1;borderRadius=3;splitLongWords=0;spaceShrin' +
    'kage=0||document to justification, hy'#194#173'phen'#194#173'ation' +
    ' '#226#130#172'5 brown reportlab na'#195#175've in na'#195#175've ' +
    'splitting the is an '#226#130#172'5 &lt;tag&gt; is internationalis' +
    'ation of internationalisation caf'#195#169' &amp; brown brown it &' +
    'amp; jumps &amp; table caf'#195#169' document xxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx Quick &amp; &amp; jumps l' +
    'azy paper page reportlab jumps brown internationalisation table of' +
    ' un'#194#173'be'#194#173'liev'#194#173'able words is splitting and' +
    ' words reportlab '#226#130#172'5 na'#195#175've words an in un'#194 +
    #173'be'#194#173'liev'#194#173'able justification, internationalisa' +
    'tion hy'#194#173'phen'#194#173'ation'#10'anchor|spot';
    Sum: '5735e7983a12ec31595021d14a4044de'),
    (Name: 'story119'; Spec:
    'doc|400|250|72,72,72,72|0'#10'anchor|spot'#10'p|fontSize=10;leadin' +
    'g=12.0;autoLeading=max;justifyBreaks=1||'#226#130#172'5 hy'#194#173 +
    'phen'#194#173'ation table reportlab letters caf'#195#169' lazy no'#194 +
    #160'break table 3.14 it paper'#10'pre|fontSize=12;leading=14.39999' +
    '9999999999;underlineWidth=0.05*F|line 0~  line 1~    line 2~      ' +
    'line 3'#10'p|fontSize=15;leading=18.0;keepWithNext=1||and justific' +
    'ation, un'#194#173'be'#194#173'liev'#194#173'able Quick splitting ' +
    'reportlab Typography '#10'p|fontSize=10;leading=12.0;alignment=jus' +
    'tify;textColor=green;allowWidows=0||<u>Quick in brown paper</u> ';
    Sum: '7e54934bc62c26348ca83c9c577b1e64'),
    (Name: 'table0'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;backColor' +
    '=green;borderColor=green;borderWidth=1.5;bulletIndent=4;bulletAnch' +
    'or=numeric;leftIndent=20|12.5|an a WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WW lazy it'#10'table|5|3|auto|auto|repeatRows=1;spaceAfter=9'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BOX|1,2,2,4|1|green|-1|3|-' +
    '1|1|'#10'c|0|0|lazy an'#10'c|0|1|document in'#10'f|0|2'#10'p|fontS' +
    'ize=10;leading=12.0;autoLeading=off;underlineOffset=-0.3*L||<strik' +
    'e>letters document</strike>'#10'p|fontSize=10;leading=12.0;spaceBe' +
    'fore=12||over 3.14 and &lt;tag&gt; '#226#130#172'5 &lt;tag&gt; in ' +
    'and WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'}'#10'f|1|0'#10'p|fontSi' +
    'ze=8;leading=9.6;bulletIndent=0;bulletAnchor=numeric;leftIndent=20' +
    '|12.5|page dog. un'#194#173'be'#194#173'liev'#194#173'able '#226#130 +
    #172'5 it a justification, 3.14<unichar name="greek small letter al' +
    'pha"/>un'#194#173'be'#194#173'liev'#194#173'able <strong><em>it pa' +
    'ge of the page no'#194#160'break internationalisation</em></strong' +
    '> brown Quick and page internationalisation of<a name="here"/> an ' +
    'hy'#194#173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173 +
    'able caf'#195#169' brown splitting caf'#195#169' na'#195#175've'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15;textColor=rgb(10,200,30)' +
    ';allowOrphans=1||is &amp; Quick paper hy'#194#173'phen'#194#173'at' +
    'ion to reportlab caf'#195#169' Typography over un'#194#173'be'#194 +
    #173'liev'#194#173'able dog. a '#226#130#172'5 &amp; Typography caf' +
    #195#169' letters justification, no'#194#160'break brown hy'#194#173 +
    'phen'#194#173'ation Quick and lazy un'#194#173'be'#194#173'liev'#194 +
    #173'able brown lines splitting &amp; over Quick &amp; '#226#130#172 +
    '5 lines fox in reportlab letters fox fox paragraph Quick over docu' +
    'ment page is brown 3.14 of to internationalisation caf'#195#169' j' +
    'ustification, fox no'#194#160'break in page &amp; an'#10'p|fontSiz' +
    'e=8;leading=9.6;alignment=center||over and un'#194#173'be'#194#173 +
    'liev'#194#173'able reportlab paragraph letters words paper 3.14 3.' +
    '14 &lt;tag&gt; '#226#130#172'5 lines paper fox over reportlab of j' +
    'ustification, letters no'#194#160'break paragraph Typography jumps' +
    ' words'#10'}'#10'f|1|1'#10'p|fontSize=10;leading=12.0||<strike><li' +
    'nk href="#here" underline="1" ucolor="red">words Quick it of no'#194 +
    #160'break an</link> &lt;tag&gt;</strike> '#10'p|fontSize=8;leading' +
    '=9.6;alignment=center||<para align="right" fg="blue" size="9" lind' +
    'ent="+5">no'#194#160'break internationalisation an<unichar code="0' +
    'x20ac"/> <b>splitting brown an is over</b> no'#194#160'break split' +
    'ting lazy Quick paragraph <strong><em><b>letters paragraph words</' +
    'b> internationalisation</em></strong>caf'#195#169' an<unichar name' +
    '="greek small letter alpha"/>to no'#194#160'break &amp; paragraph ' +
    'un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5 reportl' +
    'ab splitting</para>'#10'table|2|2|25%|auto|hAlign=RIGHT'#10'o|GRID' +
    '|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BACKGROUND|0,0,-1,-1|blue'#10'o' +
    '|BACKGROUND|0,0,0,0|LINEARGRADIENT 0.1 0.2 0.9 1 1 red blue'#10'o|' +
    'OUTLINE|0,0,-1,-1|0.5|red|-1|4 2|-1|1|'#10'o|FONT|0,0,-1,-1|Helvet' +
    'ica-Bold'#10'o|LINEBELOW|0,0,-1,-1|1|red|0||2|1|'#10'o|OUTLINE|0,0' +
    ',1,1|0|red|2|3|1|1|'#10'o|SPAN|1,0,-1,1'#10'c|0|0|x'#10'c|0|1|x'#10 +
    'f|1|0'#10'p|fontSize=10;leading=12.0||internationalisation<img src' +
    '="pygold.png" width="20" height="15" valign="-2"/> <sub rise="3" s' +
    'ize="70%">Quick hy'#194#173'phen'#194#173'ation</sub> in &lt;tag&g' +
    't; hy'#194#173'phen'#194#173'ation splitting <u color="blue" width' +
    '="0.1*F" offset="-0.2*f" kind="double" gap="1">paragraph over Quic' +
    'k</u> caf'#195#169' of<img src="pygold.png" width="9" height="7"/>' +
    ' na'#195#175've Quick the ofpaper hy'#194#173'phen'#194#173'ation ' +
    '&amp; caf'#195#169' of an<br/><u><nobr>dog. Quick words brown pape' +
    'r a</nobr> letters</u>'#10'p|fontSize=10;leading=12.0;borderPaddin' +
    'g=2 5||<link href="#here" underline="1" ucolor="rgb(10,200,30)">do' +
    'cument '#226#130#172'5 &lt;tag&gt; un'#194#173'be'#194#173'liev'#194 +
    #173'able</link> <i>to un'#194#173'be'#194#173'liev'#194#173'able i' +
    's jumps Typography no'#194#160'break un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab</i> document lines and fox na'#195#175've lazy ' +
    'letters<seq id="x"/> <u>paper the it Quick brown</u> <strike>lazy ' +
    'fox splitting lazy document brown Typography jumps</strike> '#10'}' +
    #10'f|1|1'#10'p|fontSize=15;leading=18.0||caf'#195#169' and xxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx splitting pa' +
    'per an caf'#195#169' an splitting an 3.14 Typography un'#194#173'b' +
    'e'#194#173'liev'#194#173'able lines Typography no'#194#160'break b' +
    'rown Typography Typography words to of table &amp; it 3.14'#10'}'#10 +
    '}'#10'}'#10'c|1|2|page an~justification,'#10'c|2|0|justification, ' +
    'in'#10'c|2|1|it'#10'f|2|2'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Courier||<bullet color="red" indent="3">a<b>b</b></b' +
    'ullet>words<a name="here"/> <sub rise="3" size="70%"><strike>of pa' +
    'ragraph paragraph is</strike> is</sub> '#10'}'#10'c|3|0|x'#10'c|3|' +
    '1|internationalisation'#10'f|3|2'#10'p|fontSize=10;leading=12.0||p' +
    'aragraph xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxx and'#10'}'#10'c|4|0|a~b~c~d'#10'c|4|1|reportlab table~fox'#10'c' +
    '|4|2|28.4'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table1'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=8;leading=9.6;rightIndent' +
    '=10||un'#194#173'be'#194#173'liev'#194#173'able WWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWW fox jumps &lt;tag&gt;'#10'table|5|3|* auto auto|au' +
    'to|'#10'o|GRID|0,2,0,2|1|None|1||1|1|1'#10'o|SPAN|2,0,-1,1'#10'o|S' +
    'PAN|0,1,0,4'#10'o|SPAN|1,3,-1,3'#10'c|0|0|a~b~c~d'#10'c|0|1|a hy'#194 +
    #173'phen'#194#173'ation'#10'c|1|0|Typography'#10'c|1|1|a'#10'c|2|1' +
    '|lines of~page'#10'c|2|2|a~b~c~d'#10'c|3|0|30.8'#10'f|3|1'#10'p|fo' +
    'ntSize=10;leading=12.0||3.14 words un'#194#173'be'#194#173'liev'#194 +
    #173'able hy'#194#173'phen'#194#173'ation table un'#194#173'be'#194 +
    #173'liev'#194#173'able words no'#194#160'break document &lt;tag&gt' +
    '; internationalisation 3.14 reportlab splitting Typography '#226#130 +
    #172'5 Typography page &amp; dog. abcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij is 3.14 ' +
    'table caf'#195#169' lazy'#10'p|fontSize=10;leading=12.0;endDots= .' +
    '||paper internationalisation paper paragraph in brown paper no'#194 +
    #160'break in it fox Quick table fox caf'#195#169' paragraph the 3.' +
    '14 justification, a letters WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW spli' +
    'tting over lines un'#194#173'be'#194#173'liev'#194#173'able'#10'p|' +
    'fontSize=10;leading=12.0;spaceBefore=5;bulletIndent=4;bulletAnchor' +
    '=start;leftIndent=20|12.5|page &amp; dog. to hy'#194#173'phen'#194 +
    #173'ation no'#194#160'break dog. justification, no'#194#160'break ' +
    'in and caf'#195#169' Quick dog. table and un'#194#173'be'#194#173'l' +
    'iev'#194#173'able internationalisation in an reportlab caf'#195#169 +
    ' reportlab &amp; lines'#10'}'#10'f|4|0'#10'p|fontSize=12;leading=1' +
    '4.399999999999999||to internationalisation justification,reportlab' +
    ' Typography is Quick Quickwords it &lt;tag&gt; in dog. document <s' +
    'trike>no'#194#160'break document justification,</strike> an report' +
    'lab is na'#195#175've dog. un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble <u color="navy" width="0.1*F" offset="-0.2*f" kind="double" ga' +
    'p="1"><font face="times">a to of 3.14 a</font> it</u>'#10'}'#10'c|' +
    '4|1|over'#10'c|4|2|3.14'#10'}'#10'p|fontSize=8;leading=9.6;underli' +
    'neOffset=-0.3*L||<b><i>dog. of paper document</i> brown</b> ';
    Sum: 'error: LayoutError'),
    (Name: 'table2'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;leftInden' +
    't=25;bulletIndent=4;bulletAnchor=end;leftIndent=20|'#226#128#162'|' +
    '<font color="#336699" size="0.2in">Quick no'#194#160'break interna' +
    'tionalisation internationalisation caf'#195#169' letters over line' +
    's</font> of words Quick &amp; document hy'#194#173'phen'#194#173'a' +
    'tion no'#194#160'break<b>&lt;tag&gt; splitting</b><strong><em>line' +
    's &amp; over page to &lt;tag&gt;</em></strong> of table internatio' +
    'nalisation an brown caf'#195#169' to table<seq id="x"/> is a paper' +
    ' the <b>the of un'#194#173'be'#194#173'liev'#194#173'able lazy</b>' +
    ' of in<greek>abc</greek>'#10'table|9|3|71.3 50 50|auto|repeatRows=' +
    '1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|GRID|0,2,0,6|0.25|g' +
    'reen|2|3|2|2|'#10'o|LINEBEFORE|0,0,-1,-1|0.25|None|2||1|1|1'#10'o|' +
    'ALIGN|2,-2,2,-1|CENTER'#10'c|0|0|un'#194#173'be'#194#173'liev'#194 +
    #173'able internationalisation'#10'c|0|1|Typography'#10'c|0|2|an Ty' +
    'pography'#10'c|1|0|na'#195#175've paragraph'#10'f|1|1'#10'p|fontSi' +
    'ze=15;leading=18.0;firstLineIndent=-8||&amp; '#226#130#172'5 parag' +
    'raph a un'#194#173'be'#194#173'liev'#194#173'able no'#194#160'brea' +
    'k brown dog. 3.14 over <sub rise="3" size="70%">lines</sub> splitt' +
    'ing to words <u>'#226#130#172'5 words is splitting the</u><i>'#226 +
    #130#172'5 un'#194#173'be'#194#173'liev'#194#173'able lines to just' +
    'ification, no'#194#160'break</i> '#10'}'#10'c|1|2|'#226#130#172'5 ' +
    'Typography'#10'c|2|0|letters hy'#194#173'phen'#194#173'ation~is'#10 +
    'c|2|1|paragraph dog.'#10'c|2|2|39.1'#10'c|3|0|letters'#10'c|3|1|x'#10 +
    'c|3|2|a~b~c~d'#10'c|4|0|hy'#194#173'phen'#194#173'ation'#10'f|4|1'#10 +
    'p|fontSize=15;leading=18.0;alignment=center;fontName=Helvetica-Bol' +
    'd||table hy'#194#173'phen'#194#173'ation &lt;tag&gt; &lt;tag&gt; j' +
    'ustification, paper words <nobr>reportlab internationalisation un'#194 +
    #173'be'#194#173'liev'#194#173'able page</nobr>'#10'}'#10'c|4|2|89.' +
    '7'#10'c|5|0|table'#10'f|5|1'#10'table|2|2|71.3 50|auto|hAlign=LEFT' +
    #10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BOX|0,0,-1,-1|3|red|0|' +
    '3|0|2|'#10'o|LINEABOVE|0,0,1,1|1|None|1|3|2|2|2.5'#10'o|BOX|0,0,1,' +
    '1|0|rgb(10,200,30)|1|4 2|1|3|1'#10'o|SPAN|1,1,-1,1'#10'c|0|0|in ju' +
    'mps~fox'#10'c|0|1|an'#10'f|1|0'#10'p|fontSize=12;leading=14.399999' +
    '999999999;alignment=left;underlineColor=#336699;strikeColor=red||j' +
    'umps Quick Typography of lazy paper in <sub rise="3" size="70%"><s' +
    'pan backColor="rgb(10,200,30)">it in justification, words words &l' +
    't;tag&gt;</span> brown</sub> <u>dog. words hy'#194#173'phen'#194#173 +
    'ation justification, an splitting</u>un'#194#173'be'#194#173'liev'#194 +
    #173'able caf'#195#169' it of the<unichar code="0x20ac"/> <strong><' +
    'em>in and in in brown reportlab</em></strong> '#10'}'#10'f|1|1'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify;rightIndent=15;spaceB' +
    'efore=5;spaceShrinkage=0.1||&lt;tag&gt; Typography no'#194#160'bre' +
    'ak jumps reportlab <font color="blue" size="-2">lines caf'#195#169 +
    ' a it to reportlab to</font> '#10'p|fontSize=10;leading=12.0||<bul' +
    'let color="red" indent="3">a<b>b</b></bullet>in paragraph of table' +
    ' justification, jumps splitting splitting'#10'}'#10'}'#10'indent|1' +
    '0|5'#10'}'#10'f|5|2'#10'p|fontSize=12;leading=14.399999999999999;b' +
    'orderPadding=3||fox internationalisation Quick letters fox paper d' +
    'og. fox dog. splitting brown internationalisation internationalisa' +
    'tion letters caf'#195#169' it is un'#194#173'be'#194#173'liev'#194 +
    #173'able dog. abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghij a Typography the of documen' +
    't justification,'#10'p|fontSize=12;leading=14.399999999999999;bord' +
    'erColor=red;borderWidth=1;borderRadius=3||paper reportlab 3.14 Qui' +
    'ck lazy is fox caf'#195#169' caf'#195#169' letters to reportlab na' +
    #195#175've and letters the table hy'#194#173'phen'#194#173'ation t' +
    'able table the a letters words &lt;tag&gt;'#10'p|fontSize=15;leadi' +
    'ng=18.0;textColor=rgb(10,200,30)||letters splitting and paper abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij lazy justification, document hy'#194#173'phen' +
    #194#173'ation'#10'}'#10'c|6|0|a~b~c~d'#10'f|6|1'#10'p|fontSize=10;' +
    'leading=12.0;underlineWidth=0.05*F||un'#194#173'be'#194#173'liev'#194 +
    #173'able<img src="pygold.png" width="9" height="7"/> <strong><em>n' +
    'o'#194#160'break hy'#194#173'phen'#194#173'ation Typography brown<' +
    '/em></strong> <link href="#here" underline="1" ucolor="red">na'#195 +
    #175've the Quick un'#194#173'be'#194#173'liev'#194#173'able</link>' +
    ' un'#194#173'be'#194#173'liev'#194#173'able lines paper<font color' +
    '="navy" size="7"><strike>a justification,</strike> page</font> <u ' +
    'color="blue" width="0.1*F" offset="-0.2*f" kind="double" gap="1">s' +
    'plitting</u> reportlab<br/> a document paper over<sub rise="3" siz' +
    'e="70%">justification, reportlab</sub> reportlab<unichar name="gre' +
    'ek small letter alpha"/>table Typography letters'#10'p|fontSize=15' +
    ';leading=18.0||justification, it lines '#10'p|fontSize=8;leading=9' +
    '.6;borderColor=blue;borderWidth=1.5||<bullet color="red" indent="3' +
    '">a<b>b</b></bullet>&lt;tag&gt; lines <strike><sub rise="3" size="' +
    '70%">paragraph &amp; page document of Quick hy'#194#173'phen'#194#173 +
    'ation reportlab</sub> caf'#195#169'</strike> paragraph Quick it le' +
    'tters words 3.14 table brownno'#194#160'break splitting<unichar co' +
    'de="0x20ac"/> a 3.14no'#194#160'break Typography lines un'#194#173 +
    'be'#194#173'liev'#194#173'able table'#10'}'#10'c|6|2|a~b~c~d'#10'f' +
    '|7|0'#10'p|fontSize=10;leading=12.0;allowOrphans=1;justifyLastLine' +
    '=3||is dog. paper it justification, to dog. xxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx Typography un'#194#173'be'#194 +
    #173'liev'#194#173'able it internationalisation brown na'#195#175'v' +
    'e un'#194#173'be'#194#173'liev'#194#173'able document Quick brown ' +
    'lines '#226#130#172'5 table reportlab splitting hy'#194#173'phen'#194 +
    #173'ation jumps fox'#10'}'#10'f|7|1'#10'p|fontSize=15;leading=18.0' +
    ';textColor=red;borderColor=red;borderWidth=1.5||hy'#194#173'phen'#194 +
    #173'ation lazy abcdefghijabcdefghijabcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghij un'#194#173'be'#194#173'li' +
    'ev'#194#173'able justification, caf'#195#169' lines a splitting'#10 +
    '}'#10'c|7|2|hy'#194#173'phen'#194#173'ation words~brown'#10'c|8|0|' +
    'jumps'#10'}'#10'p|fontSize=10;leading=12.0;bulletIndent=4;bulletAn' +
    'chor=middle;leftIndent=20|12.5|<i><b>Quick</b> over</i> and justif' +
    'ication, reportlab in ';
    Sum: 'error: LayoutError'),
    (Name: 'table3'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|9|1|50|auto|repeatRows=1;split' +
    'InRow=1;minRowHeights=30 10'#10'o|BOX|0,0,-1,-1|0|None|0||-1|2|2.5' +
    #10'o|OUTLINE|0,0,-1,-1|3|green|-1|4 2|1|3|1'#10'o|COLBACKGROUNDS|0' +
    ',1,0,-1|#336699'#10'o|VALIGN|0,0,-1,-1|BOTTOM'#10'o|BACKGROUND|0,5' +
    ',0,8|blue'#10'f|0|0'#10'p|fontSize=10;leading=12.0;underlineOffset' +
    '=-1||<para align="right" fg="blue" size="9" lindent="+5">internati' +
    'onalisation to lines Quick paragraph and dog.<seq/> </para>'#10'}'#10 +
    'c|1|0|a~b~c~d'#10'f|2|0'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;firstLineIndent=-8;textTransform=uppercase;spaceShrinkage=0.1||' +
    'no'#194#160'break internationalisation an paper splitting fox hy'#194 +
    #173'phen'#194#173'ation brown<a name="here"/> '#10'sp|0|5'#10'}'#10 +
    'c|3|0|a~b~c~d'#10'f|4|0'#10'p|fontSize=15;leading=18.0||un'#194#173 +
    'be'#194#173'liev'#194#173'able dog. na'#195#175've words words in ' +
    'table an '#10'}'#10'c|5|0|the'#10'c|6|0|lazy fox~words'#10'c|7|0|t' +
    'able in'#10'c|8|0|x'#10'}';
    Sum: '5a059e7612d4f8753f967598d26b2610'),
    (Name: 'table5'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|3|3|25%|auto|hAlign=RIGHT'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONT|0,0,-1,-1|Helvetica-B' +
    'old'#10'o|LINEAFTER|0,si,1,si|1|#336699|2|4 2|1|1|'#10'o|INNERGRID' +
    '|1,0,2,2|3|navy|0|3|1|1|1'#10'o|ALIGN|0,1,1,2|RIGHT'#10'f|0|0'#10'l' +
    'ist|bulletType=bullet;leftIndent=25;bulletColor=green;start=circle' +
    ';bulletFormat=%s.;bulletDedent=12'#10'item||bulletType=bullet;left' +
    'Indent=30'#10'p|fontSize=12;leading=14.399999999999999||fox intern' +
    'ationalisation lines an table<img src="pygold.png"/>hy'#194#173'ph' +
    'en'#194#173'ation &amp; it na'#195#175've '#10'}'#10'p|fontSize=12' +
    ';leading=14.399999999999999;textTransform=capitalize;linkUnderline' +
    '=1||<nobr>lines &amp; 3.14 in no'#194#160'break justification,</no' +
    'br> <i><strong><em>Quick the &lt;tag&gt; internationalisation pape' +
    'r dog. document</em></strong> no'#194#160'break</i> <strong><em><i' +
    '>no'#194#160'break the an words Typography lazy a splitting</i> do' +
    'g.</em></strong> '#10'item||'#10'p|fontSize=15;leading=18.0||<u><a' +
    ' href="#here" color="#336699">'#226#130#172'5 letters</a> of</u> &' +
    'lt;tag&gt; paperpaper na'#195#175've the<img src="pygold.png" widt' +
    'h="20" height="15" valign="baseline"/>'#10'p|fontSize=10;leading=1' +
    '2.0;rightIndent=15||<link href="#here" underline="1" ucolor="green' +
    '">paper paper brown brown it splitting reportlab 3.14</link> '#10'p' +
    '|fontSize=10;leading=12.0;alignment=justify;bulletIndent=4;bulletA' +
    'nchor=start;leftIndent=20|-|na'#195#175've Quick table<onDraw name' +
    '="dot" label="ab"/> is &lt;tag&gt; is an in to caf'#195#169' table' +
    ' '#10'}'#10'item|square|bulletType=bullet;leftIndent=30'#10'p|font' +
    'Size=15;leading=18.0;linkUnderline=1||Typography Quick Quick &amp;' +
    ' justification, <link href="#here" underline="1" ucolor="red">to</' +
    'link> '#10'p|fontSize=10;leading=12.0||document to caf'#195#169' i' +
    's &lt;tag&gt; lines'#10'p|fontSize=8;leading=9.6;underlineWidth=0.' +
    '05*F||words to a splitting dog. paragraph'#10'}'#10'}'#10'}'#10'f|' +
    '0|1'#10'p|fontSize=10;leading=12.0;alignment=justify;firstLineInde' +
    'nt=-8;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|12.5|the n' +
    'o'#194#160'break paper and it na'#195#175've document dog. justifi' +
    'cation, paper na'#195#175've abcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij justificatio' +
    'n, reportlab un'#194#173'be'#194#173'liev'#194#173'able to letters' +
    ' '#226#130#172'5 internationalisation letters &lt;tag&gt; '#226#130 +
    #172'5 table the and na'#195#175've'#10'}'#10'c|0|2|x'#10'c|1|0|of ' +
    'reportlab'#10'c|1|1|hy'#194#173'phen'#194#173'ation'#10'f|1|2'#10'i' +
    'ndent|10|5'#10'p|fontSize=15;leading=18.0;spaceAfter=6||of hy'#194 +
    #173'phen'#194#173'ation table dog. Quick na'#195#175've it xxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx &lt;tag&gt;'#10 +
    '}'#10'c|2|0|a~b~c~d'#10'c|2|1|x'#10'c|2|2|internationalisation the' +
    #10'}'#10'p|fontSize=8;leading=9.6;leftIndent=10||&amp; is hy'#194#173 +
    'phen'#194#173'ation document';
    Sum: 'error: LayoutError'),
    (Name: 'table6'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|3|3|30% 71.3 71.3|auto|splitIn' +
    'Row=1'#10'o|BOTTOMPADDING|0,1,0,1|1.5'#10'o|ALIGN|2,sl,2,sl|CENTER' +
    #10'o|SPAN|0,0,0,2'#10'o|SPAN|1,1,1,1'#10'o|SPAN|2,0,-1,2'#10'c|0|0' +
    '|words an~the'#10'f|0|1'#10'list|bulletType=bullet;leftIndent=25;s' +
    'tart='#226#128#162' -;bulletFontSize=8;bulletOffsetY=-2;spaceBefor' +
    'e=6;spaceAfter=8'#10'p|fontSize=8;leading=9.6||internationalisatio' +
    'n abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghij fox caf'#195#169#10'}'#10'}'#10'f|0|2'#10 +
    'p|fontSize=15;leading=18.0;autoLeading=min||and over 3.14 un'#194#173 +
    'be'#194#173'liev'#194#173'able jumps an splitting '#10'p|fontSize=' +
    '10;leading=12.0;backColor=rgb(10,200,30)||Typography caf'#195#169' ' +
    'is table 3.14 it document dog.'#10'}'#10'f|1|0'#10'p|fontSize=10;l' +
    'eading=12.0;backColor=green||Typography table over over hy'#194#173 +
    'phen'#194#173'ation hy'#194#173'phen'#194#173'ation internationali' +
    'sation and xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxx'#10'img|30|20|direct|RIGHT'#10'}'#10'f|1|1'#10'p|fontSize=10' +
    ';leading=12.0;fontName=Times-Roman||<bullet color="red" indent="3"' +
    '>a<b>b</b></bullet><link href="#here" underline="1" ucolor="red">p' +
    'age splitting no'#194#160'break</link> '#10'pre|fontSize=8;leading' +
    '=9.6|line 0~  line 1'#10'}'#10'c|1|2|justification, un'#194#173'be' +
    #194#173'liev'#194#173'able~an'#10'c|2|1|x'#10'c|2|2|x'#10'}';
    Sum: 'dc40a979b1318cc73beefbbcd1e56eab'),
    (Name: 'table7'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=8;leading=9.6;underlineWi' +
    'dth=0.05*F||<i>letters splitting is</i> paper to un'#194#173'be'#194 +
    #173'liev'#194#173'able is splitting splitting the '#10'table|25|4|' +
    '*|auto|repeatRows=0 2'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|BACKGROUND|0,0,-1,-1|rgb(10,200,30)'#10'c|0|0|31.4'#10'f|0|1'#10'p' +
    '|fontSize=8;leading=9.6||<bullet color="red" indent="3">a<b>b</b><' +
    '/bullet>internationalisation is'#10'}'#10'c|0|2|62.2'#10'c|0|3|x'#10 +
    'c|1|0|it of'#10'c|1|1|a~b~c~d'#10'c|1|2|3.14'#10'c|1|3|reportlab w' +
    'ords'#10'c|2|0|a~b~c~d'#10'f|2|2'#10'img|||direct|CENTER'#10'}'#10 +
    'f|2|3'#10'p|fontSize=8;leading=9.6;rightIndent=15||<u color="#3366' +
    '99" width="0.1*F" offset="-0.2*f" kind="double" gap="1">fox intern' +
    'ationalisation letters it na'#195#175've</u>'#10'}'#10'f|3|0'#10'i' +
    'ndent|10|5'#10'}'#10'c|3|1|it the~lazy'#10'c|3|2|x'#10'c|3|3|dog. ' +
    'paragraph'#10'f|4|0'#10'p|fontSize=15;leading=18.0;spaceAfter=9||s' +
    'plitting no'#194#160'break page Typography &amp; fox '#10'}'#10'f|' +
    '4|1'#10'indent|10|5'#10'}'#10'f|4|2'#10'p|fontSize=10;leading=12.0' +
    '||<b><i>'#226#130#172'5 fox splitting</i> &lt;tag&gt;</b> fox pape' +
    'r splitting andocument 3.14<unichar name="greek small letter alpha' +
    '"/> <u color="blue" width="0.1*F" offset="-0.2*f" kind="double" ga' +
    'p="1">fox dog. and a letters</u> <u color="navy" width="0.1*F" off' +
    'set="-0.2*f" kind="double" gap="1">caf'#195#169' internationalisat' +
    'ion</u>a un'#194#173'be'#194#173'liev'#194#173'able words internat' +
    'ionalisation splitting it<unichar name="greek small letter alpha"/' +
    '> lines of paper caf'#195#169' an un'#194#173'be'#194#173'liev'#194 +
    #173'able is paper table justification, '#10'}'#10'f|5|0'#10'p|font' +
    'Size=15;leading=18.0;firstLineIndent=12;underlineColor=navy;strike' +
    'Color=red||document lines WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'p|' +
    'fontSize=10;leading=12.0;leftIndent=10;spaceBefore=5||and reportla' +
    'b reportlab justification, fox '#226#130#172'5 reportlab caf'#195#169 +
    ' is of &lt;tag&gt; '#226#130#172'5 the lines Quick over abcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghij a justification, table letters of to 3.14 justifica' +
    'tion, an'#10'p|fontSize=8;leading=9.6;borderColor=red;borderWidth=' +
    '1;borderRadius=3;textTransform=capitalize||is justification, '#226 +
    #130#172'5 3.14lazy it lazy dog. is an over fox<greek>abc</greek>'#10 +
    '}'#10'c|5|2|3.14 justification,'#10'f|5|3'#10'p|fontSize=15;leadin' +
    'g=18.0;rightIndent=10;borderColor=red;borderWidth=1;borderRadius=3' +
    '||<u color="navy" width="0.1*F" offset="-0.2*f" kind="double" gap=' +
    '"1">reportlab justification, 3.14</u> and Quick lines in <span bac' +
    'kColor="navy">dog.</span> '#10'table|2|2|auto|25|hAlign=LEFT;space' +
    'After=9'#10'o|BOTTOMPADDING|0,0,0,-1|1.5'#10'o|OUTLINE|0,0,-1,-1|3' +
    '|None|-1||0|1|'#10'o|BOTTOMPADDING|1,1,1,-1|1.5'#10'o|BACKGROUND|0' +
    ',0,-1,-1|RADIALGRADIENT 0.5 0.5 0.7 max 0 white rgb(10,200,30)'#10 +
    'o|FONT|0,0,1,0|Courier|8'#10'o|GRID|0,0,-1,-1|3|rgb(10,200,30)|1||' +
    '2|1|1'#10'c|0|0|brown dog.'#10'c|0|1|and hy'#194#173'phen'#194#173 +
    'ation~reportlab'#10'f|1|0'#10'indent|10|5'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;alignment=right||<para align="right" fg="blue' +
    '" size="9" lindent="+5">Quick xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxx no'#194#160'break 3.14 over &amp; no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation 3.14</para>'#10'}'#10'}'#10 +
    '}'#10'c|6|0|caf'#195#169' document~caf'#195#169#10'f|6|1'#10'p|fon' +
    'tSize=12;leading=14.399999999999999||is lazy xxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'p|fontSize=12;leading=' +
    '14.399999999999999||<strike><strong><em>and 3.14 Typography '#226#130 +
    #172'5 splitting Typography jumps</em></strong> 3.14</strike> <nobr' +
    '>&lt;tag&gt; the un'#194#173'be'#194#173'liev'#194#173'able dog. l' +
    'azy dog. fox</nobr> '#10'p|fontSize=10;leading=12.0;rightIndent=15' +
    ';justifyBreaks=1;linkUnderline=1;bulletIndent=0;bulletAnchor=end;l' +
    'eftIndent=20|-|over document it table'#10'}'#10'c|6|2|it an~over'#10 +
    'c|6|3|a justification,'#10'f|7|0'#10'p|fontSize=15;leading=18.0;bu' +
    'lletIndent=0;bulletAnchor=middle;leftIndent=20|12.5|justification,' +
    ' to is &amp; a page'#10'}'#10'c|7|1|fox'#10'c|7|2|& '#226#130#172'5' +
    #10'c|7|3|x'#10'f|8|1'#10'p|fontSize=10;leading=12.0;alignment=left' +
    '||Typography lazy internationalisation document no'#194#160'break ' +
    'brown paper to'#10'p|fontSize=10;leading=12.0||&amp; lines fox Qui' +
    'ck un'#194#173'be'#194#173'liev'#194#173'able lazy over document i' +
    'n over un'#194#173'be'#194#173'liev'#194#173'able document page an' +
    ' a no'#194#160'break reportlab fox fox over na'#195#175've of lazy' +
    ' paragraph an'#10'}'#10'c|8|2|lazy hy'#194#173'phen'#194#173'ation' +
    #10'c|8|3|70.8'#10'f|9|0'#10'p|fontSize=10;leading=12.0||<span back' +
    'Color="red">justification, &amp;</span> '#10'}'#10'f|9|1'#10'p|fon' +
    'tSize=15;leading=18.0;fontName=Helvetica;bulletIndent=0;bulletAnch' +
    'or=start;leftIndent=20|-|dog.splitting hy'#194#173'phen'#194#173'a' +
    'tion lazy no'#194#160'break un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble &lt;tag&gt; over is '#10'p|fontSize=15;leading=18.0||splitting' +
    ' to internationalisation brown hy'#194#173'phen'#194#173'ation ove' +
    'r '#226#130#172'5 WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW &lt;tag&gt; an' +
    ' table paper it 3.14 reportlab brown in in paper un'#194#173'be'#194 +
    #173'liev'#194#173'able dog. na'#195#175've fox paragraph dog. no'#194 +
    #160'break'#10'p|fontSize=10;leading=12.0;bulletIndent=4;bulletAnch' +
    'or=middle;leftIndent=20|'#226#128#162'|of a hy'#194#173'phen'#194#173 +
    'ation it a<img src="pygold.png"/> internationalisation brown an it' +
    ' un'#194#173'be'#194#173'liev'#194#173'able of letters <font color' +
    '="rgb(10,200,30)" size="0.2in">brown</font> <sub rise="3" size="70' +
    '%">brown brown paragraph jumps words</sub><strong><em><b>paragraph' +
    ' is lines 3.14 &amp;</b> paragraph</em></strong> <font color="navy' +
    '" size="+3"><b>no'#194#160'break page words document in</b> &amp;<' +
    '/font>'#10'}'#10'f|9|2'#10'p|fontSize=15;leading=18.0||to brown do' +
    'g. Quick words fox to over'#10'p|fontSize=8;leading=9.6||letters Q' +
    'uick lines hy'#194#173'phen'#194#173'ation over Typography the jus' +
    'tification, and internationalisation an letters caf'#195#169' Quic' +
    'k lines paragraph caf'#195#169' no'#194#160'break of hy'#194#173'p' +
    'hen'#194#173'ation &amp; justification, internationalisation Typog' +
    'raphy words'#10'}'#10'f|9|3'#10'p|fontSize=12;leading=14.399999999' +
    '999999||lines un'#194#173'be'#194#173'liev'#194#173'able'#10'p|fon' +
    'tSize=8;leading=9.6||<bullet color="red" indent="3">a<b>b</b></bul' +
    'let>WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW un'#194#173'be'#194#173'liev' +
    #194#173'able a un'#194#173'be'#194#173'liev'#194#173'able na'#195#175 +
    've na'#195#175've jumps splitting and'#10'p|fontSize=10;leading=12' +
    '.0;textColor=rgb(10,200,30);borderPadding=2 5||<u>and it page docu' +
    'ment un'#194#173'be'#194#173'liev'#194#173'able a</u> <strong><em>' +
    '<link href="#here" underline="1" ucolor="blue">&amp; over</link> n' +
    'a'#195#175've</em></strong>'#10'}'#10'c|10|0|a~b~c~d'#10'f|10|1'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify;bulletIndent=0;bullet' +
    'Anchor=middle;leftIndent=20|'#226#128#162'|brown the'#10'}'#10'f|1' +
    '0|2'#10'p|fontSize=8;leading=9.6;spaceBefore=5||and '#226#130#172'5' +
    ' lazy of paper and and the'#10'}'#10'c|10|3|caf'#195#169' words~le' +
    'tters'#10'f|11|0'#10'p|fontSize=15;leading=18.0;alignment=left;spa' +
    'ceAfter=6||brown paragraph an an letters reportlab over caf'#195#169 +
    ' justification, hy'#194#173'phen'#194#173'ation words Quick intern' +
    'ationalisation paragraph justification, it 3.14 fox reportlab fox ' +
    'a &lt;tag&gt; an paper jumps'#10'}'#10'c|11|1|36.2'#10'c|11|2|36.0' +
    #10'c|11|3|x'#10'c|12|0|x'#10'c|12|1|a~b~c~d'#10'f|12|2'#10'p|fontS' +
    'ize=15;leading=18.0||<bullet color="red" indent="3">a<b>b</b></bul' +
    'let>the letters of jumps in hy'#194#173'phen'#194#173'ation page d' +
    'ocument <b><sub rise="3" size="70%">un'#194#173'be'#194#173'liev'#194 +
    #173'able letters</sub> na'#195#175've</b>document is jumps a of ca' +
    'f'#195#169'<br/> a &lt;tag&gt; aand it the page no'#194#160'break ' +
    'table &amp;'#10'}'#10'c|12|3|internationalisation dog.~words'#10'c' +
    '|13|0|30.4'#10'c|13|1|over splitting~paper'#10'c|13|2|na'#195#175'v' +
    'e'#10'c|13|3|x'#10'f|14|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Helvetica-Bold;spaceBefore=5||no'#194#160'break na'#195 +
    #175've <nobr><super>fox document no'#194#160'break fox jumps paper' +
    ' dog.</super> in</nobr> <super><nobr>reportlab reportlab a no'#194 +
    #160'break paragraph</nobr> caf'#195#169'</super> splitting Typogra' +
    'phy document page is &amp; dog. it<a name="here"/> to jumps un'#194 +
    #173'be'#194#173'liev'#194#173'able of in un'#194#173'be'#194#173'l' +
    'iev'#194#173'able table '#10'}'#10'f|14|1'#10'sp|0|12'#10'}'#10'f|' +
    '14|3'#10'p|fontSize=10;leading=12.0;fontName=Helvetica||internatio' +
    'nalisation un'#194#173'be'#194#173'liev'#194#173'able xxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx document table na' +
    #195#175've over reportlab is'#10'}'#10'c|15|0|document na'#195#175 +
    've'#10'f|15|1'#10'p|fontSize=8;leading=9.6;alignment=right;spaceSh' +
    'rinkage=0.1||reportlab document letters &amp; abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij no'#194#160'break of the table'#10'}'#10'c|15|2|a~b~c~d'#10'f' +
    '|15|3'#10'p|fontSize=8;leading=9.6||no'#194#160'break page Quick i' +
    't un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5 3.14 ' +
    'paragraph paper is lines letters splitting lazy caf'#195#169' repo' +
    'rtlab un'#194#173'be'#194#173'liev'#194#173'able caf'#195#169' tab' +
    'le reportlab hy'#194#173'phen'#194#173'ation abcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hij justification, splitting internationalisation dog.'#10'}'#10'c' +
    '|16|0|x'#10'c|16|1|a~b~c~d'#10'c|16|2|a~b~c~d'#10'f|16|3'#10'p|fon' +
    'tSize=10;leading=12.0||<i>no'#194#160'break lines Typography page<' +
    '/i> <link href="#here" underline="1" ucolor="green">justification,' +
    ' justification, reportlab Typography</link> <font color="rgb(10,20' +
    '0,30)" size="14">justification, it 3.14 document paragraph paragra' +
    'ph jumps to</font>&lt;tag&gt; lines over splitting words 3.14 over' +
    ' un'#194#173'be'#194#173'liev'#194#173'able<unichar code="0x20ac"/' +
    '> na'#195#175've caf'#195#169' caf'#195#169' letters dog. reportla' +
    'b '#10'p|fontSize=12;leading=14.399999999999999;alignment=center||' +
    '&amp; hy'#194#173'phen'#194#173'ation and splitting table of parag' +
    'raph hy'#194#173'phen'#194#173'ation and document Typography dog. ' +
    #226#130#172'5 Quick internationalisation Typography in Quick Typog' +
    'raphy reportlab paragraph lazy to document 3.14'#10'p|fontSize=10;' +
    'leading=12.0||reportlab 3.14 &lt;tag&gt; paragraph words WWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWW of na'#195#175've splitting'#10'}'#10'c|1' +
    '7|0|x'#10'f|17|1'#10'p|fontSize=8;leading=9.6;underlineOffset=-1||' +
    '<u color="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">no'#194#160'break</u> paper an brown it words &amp; the it pa' +
    'ge &lt;tag&gt; fox internationalisation over paragraph lines paper' +
    ' a lazy paper Typography splitting paper 3.14 it dog. no'#194#160'b' +
    'reak'#10'p|fontSize=15;leading=18.0;alignment=justify||<bullet col' +
    'or="red" indent="3">a<b>b</b></bullet>letters reportlab paper '#10 +
    '}'#10'f|17|2'#10'p|fontSize=12;leading=14.399999999999999;leftInde' +
    'nt=10;spaceBefore=5||<u>paragraph fox paper internationalisation c' +
    'af'#195#169' &lt;tag&gt; Quick</u> '#10'p|fontSize=15;leading=18.0' +
    ';borderPadding=2 5||justification, fox Quick un'#194#173'be'#194#173 +
    'liev'#194#173'able of to brown document brown to a reportlab inter' +
    'nationalisation Quick in paragraph jumps '#226#130#172'5 paper par' +
    'agraph na'#195#175've internationalisation lines &amp; hy'#194#173 +
    'phen'#194#173'ation'#10'p|fontSize=10;leading=12.0;justifyLastLine' +
    '=3||<font color="#336699" size="-2">caf'#195#169' paragraph report' +
    'lab</font><strike>it paper page</strike> <b>&amp; un'#194#173'be'#194 +
    #173'liev'#194#173'able is and 3.14 hy'#194#173'phen'#194#173'ation' +
    ' jumps</b>paragraph<greek>abc</greek> justification, na'#195#175'v' +
    'e to hy'#194#173'phen'#194#173'ation<sub rise="3" size="70%">page ' +
    'internationalisation fox is &lt;tag&gt;</sub> <font color="red" si' +
    'ze="7">document hy'#194#173'phen'#194#173'ation and</font>'#10'}'#10 +
    'c|17|3|93.6'#10'f|18|0'#10'p|fontSize=15;leading=18.0;alignment=ri' +
    'ght||table is'#10'}'#10'c|18|1|&lt;tag&gt;'#10'c|18|2|table un'#194 +
    #173'be'#194#173'liev'#194#173'able'#10'c|18|3|46.1'#10'c|19|0|3.14' +
    ' no'#194#160'break'#10'c|19|1|a~b~c~d'#10'f|19|2'#10'p|fontSize=15' +
    ';leading=18.0;spaceAfter=9||<bullet color="red" indent="3">a<b>b</' +
    'b></bullet><i>&lt;tag&gt; the paper letters</i> '#10'}'#10'c|19|3|' +
    'justification, the~in'#10'f|20|0'#10'p|fontSize=15;leading=18.0||a' +
    'nd splitting an it fox '#226#130#172'5 internationalisation over c' +
    'af'#195#169' 3.14<greek>abc</greek> document fox paper<u color="#3' +
    '36699" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><u colo' +
    'r="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">brown Quick caf'#195#169' splitting fox Quick</u> dog.</u> ca' +
    'f'#195#169' an paragraph<img src="pygold.png" width="20" height="1' +
    '5" valign="top"/> <i><i>brown</i> of</i> dog. jumps it letters '#226 +
    #130#172'5 it&alpha;&nbsp;&#65;&#x42;&nosuch;'#10'p|fontSize=15;lea' +
    'ding=18.0||<span backColor="#336699">is</span> and Quick na'#195#175 +
    've over justification, jumps it Quick'#10'}'#10'f|20|1'#10'indent|' +
    '10|5'#10'}'#10'c|21|0|x'#10'c|21|1|x'#10'c|21|3|12.9'#10'f|22|0'#10 +
    'p|fontSize=8;leading=9.6;firstLineIndent=-8;underlineOffset=-0.3*L' +
    '||na'#195#175've <super>letters 3.14 it reportlab of letters</supe' +
    'r> <i><a href="#here" color="navy">letters dog. na'#195#175've</a>' +
    ' is</i> <font face="Courier"><i>and jumps Quick</i> letters</font>' +
    ' justification,<unichar code="0x20ac"/> <strike><strong><em>to dog' +
    '. reportlab</em></strong> jumps</strike> letters Quick &amp; &lt;t' +
    'ag&gt; no'#194#160'break page paragraph and and an un'#194#173'be'#194 +
    #173'liev'#194#173'able<unichar code="0x20ac"/> '#10'p|fontSize=8;l' +
    'eading=9.6;alignment=justify;fontName=Helvetica||Typography WWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWW internationalisation'#10'p|fontSize=10' +
    ';leading=12.0;alignment=center;firstLineIndent=12;allowOrphans=1||' +
    'a and paper '#226#130#172'5 paragraph 3.14 over a paper internatio' +
    'nalisation and hy'#194#173'phen'#194#173'ation'#10'}'#10'c|22|1|88' +
    '.4'#10'c|22|2|reportlab it~na'#195#175've'#10'c|22|3|splitting'#10 +
    'f|23|0'#10'p|fontSize=15;leading=18.0||<para align="right" fg="blu' +
    'e" size="9" lindent="+5"><i><font color="red" size="14">of &lt;tag' +
    '&gt; lines na'#195#175've</font> reportlab</i>page '#226#130#172'5' +
    ' splitting document lazy table of jumps caf'#195#169' brown an of ' +
    'words justification, splitting &amp;na'#195#175've internationalis' +
    'ation caf'#195#169' document no'#194#160'break<img src="pygold.png' +
    '"/> </para>'#10'}'#10'f|23|1'#10'anchor|spot'#10'}'#10'c|23|2|'#226 +
    #130#172'5'#10'c|23|3|x'#10'f|24|0'#10'p|fontSize=15;leading=18.0||' +
    'page and reportlab the &lt;tag&gt; justification, is and'#10'}'#10 +
    'c|24|1|words jumps~paragraph'#10'f|24|2'#10'p|fontSize=8;leading=9' +
    '.6;borderColor=#336699;borderWidth=1.5||lines justification, brown' +
    ' it to to of paragraph lazy an of reportlab in table page brown an' +
    ' the table reportlab hy'#194#173'phen'#194#173'ation hy'#194#173'p' +
    'hen'#194#173'ation paragraph paragraph caf'#195#169#10'}'#10'f|24|' +
    '3'#10'p|fontSize=10;leading=12.0;borderColor=rgb(10,200,30);border' +
    'Width=1.5;bulletIndent=0;bulletAnchor=numeric;leftIndent=20|'#226#128 +
    #162'|an it'#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table8'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|9|2|* 71.3|auto|repeatRows=1;s' +
    'plitInRow=1;cornerRadii=8 8 8 8'#10'o|GRID|0,0,-1,-1|0.5|black|1||' +
    '1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|BOTTOMPADDING|0,1,1,7|1.5'#10 +
    'o|BACKGROUND|0,0,1,4|RADIALGRADIENT 0.5 0.5 0.7 height 0 white red' +
    #10'o|LINEBELOW|1,1,1,3|1|red|0|3|-1|1|2.5'#10'o|GRID|1,6,1,8|0|Non' +
    'e|1|3|2|1|1'#10'o|SPAN|1,5,-1,5'#10'o|SPAN|1,8,-1,8'#10'c|0|0|a~b~' +
    'c~d'#10'f|0|1'#10'pre|fontSize=15;leading=18.0|line 0~  line 1~   ' +
    ' line 2'#10'}'#10'f|1|0'#10'indent|10|5'#10'}'#10'f|1|1'#10'p|font' +
    'Size=10;leading=12.0||<strong><em>table brown hy'#194#173'phen'#194 +
    #173'ation a to lazy</em></strong><nobr>brown brown caf'#195#169'</' +
    'nobr> no'#194#160'break words un'#194#173'be'#194#173'liev'#194#173 +
    'able words document dog. un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e a<onDraw name="dot" label="ab"/> lines&alpha;&nbsp;&#65;&#x42;&n' +
    'osuch; <i>to na'#195#175've caf'#195#169'</i> dog. '#226#130#172'5' +
    ' reportlab caf'#195#169' no'#194#160'break page'#10'p|fontSize=10;' +
    'leading=12.0;endDots=.||letters no'#194#160'break fox abcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghij caf'#195#169' letters paragraph letters letters in wo' +
    'rds letters an it and of brown to page paper dog. internationalisa' +
    'tion jumps paper brown is'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||<font color="#336699" size="-2">internationalisation jumps n' +
    'a'#195#175've in un'#194#173'be'#194#173'liev'#194#173'able letter' +
    's caf'#195#169' it</font>fox paragraph no'#194#160'break lazypage ' +
    '<font face="Symbol">jumps lazy and no'#194#160'break justification' +
    ', no'#194#160'break the un'#194#173'be'#194#173'liev'#194#173'able' +
    '</font> &lt;tag&gt;<unichar code="0x20ac"/>paper Quick 3.14 words ' +
    'page '#10'}'#10'f|2|0'#10'p|fontSize=12;leading=14.399999999999999' +
    ';textColor=blue||to and &amp; in &amp; is of '#10'p|fontSize=12;le' +
    'ading=14.399999999999999||reportlab reportlab'#10'}'#10'c|2|1|hy'#194 +
    #173'phen'#194#173'ation '#226#130#172'5~paragraph'#10'f|3|0'#10'p|' +
    'fontSize=15;leading=18.0||<font face="times"><u>dog. paragraph</u>' +
    ' in</font>&amp; dog. <link href="#here" underline="1" ucolor="gree' +
    'n">Quick Typography 3.14 it</link> no'#194#160'break dog. caf'#195 +
    #169' &lt;tag&gt; <super><sub rise="3" size="70%">table</sub> over<' +
    '/super>a internationalisation &lt;tag&gt;<greek>abc</greek> <sub r' +
    'ise="3" size="70%">caf'#195#169' is jumps and</sub> letters intern' +
    'ationalisation fox document <u>&amp; Quick lazy</u> '#10'pre|fontS' +
    'ize=12;leading=14.399999999999999|line 0~  line 1~    line 2'#10'}' +
    #10'c|3|1|document '#226#130#172'5~of'#10'c|4|1|16.1'#10'c|5|0|Typo' +
    'graphy Typography~words'#10'f|5|1'#10'anchor|spot'#10'}'#10'f|6|0'#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica||hy'#194#173'phen'#194 +
    #173'ation to fox table brown abcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij caf'#195#169 +
    ' un'#194#173'be'#194#173'liev'#194#173'able dog. letters words an ' +
    'paragraph reportlab fox page un'#194#173'be'#194#173'liev'#194#173 +
    'able and the and paragraph the paper to a hy'#194#173'phen'#194#173 +
    'ation'#10'p|fontSize=12;leading=14.399999999999999;borderColor=rgb' +
    '(10,200,30);borderWidth=1.5||<span backColor="#336699">Quick</span' +
    '> hy'#194#173'phen'#194#173'ation<unichar code="0x20ac"/> '#10'}'#10 +
    'c|6|1|brown'#10'c|7|1|x'#10'c|8|0|51.2'#10'}'#10'p|fontSize=8;lead' +
    'ing=9.6;spaceBefore=12||<u color="rgb(10,200,30)" width="0.1*F" of' +
    'fset="-0.2*f" kind="double" gap="1">3.14 it an '#226#130#172'5 of ' +
    'internationalisation paragraph</u> ';
    Sum: 'd47345ea0ca6ba61b69de2eb4a86ef34'),
    (Name: 'table9'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|5|4|auto 30% auto 71.3|auto|re' +
    'peatRows=1;splitInRow=1;hAlign=RIGHT'#10'o|VALIGN|0,0,-1,-1|MIDDLE' +
    #10'o|BACKGROUND|0,0,-1,-1|VERTICAL red blue'#10'o|TOPPADDING|0,1,1' +
    ',3|8'#10'o|LEADING|0,0,3,-1|16'#10'o|GRID|3,0,3,-1|0.25|navy|0|4 2' +
    '|1|1|2.5'#10'o|ALIGN|0,1,3,2|LEFT'#10'o|GRID|0,-2,2,-1|0.25|blue|2' +
    '||2|3|1'#10'c|0|0|53.9'#10'c|0|1|95.3'#10'c|0|2|x'#10'c|0|3|68.9'#10 +
    'c|1|0|reportlab an'#10'c|1|2|x'#10'c|1|3|a~b~c~d'#10'f|2|0'#10'p|f' +
    'ontSize=15;leading=18.0;bulletIndent=4;bulletAnchor=start;leftInde' +
    'nt=20|-|is brown is un'#194#173'be'#194#173'liev'#194#173'able no'#194 +
    #160'break over lazy table &amp; the is hy'#194#173'phen'#194#173'a' +
    'tion splitting in and 3.14 3.14 of letters it to page hy'#194#173'p' +
    'hen'#194#173'ation fox jumps'#10'p|fontSize=8;leading=9.6||a of'#10 +
    '}'#10'c|2|1|a~b~c~d'#10'f|2|2'#10'p|fontSize=12;leading=14.3999999' +
    '99999999;alignment=center||&amp; brown 3.14 un'#194#173'be'#194#173 +
    'liev'#194#173'able dog. internationalisation<a name="here"/> <b>pa' +
    'ge of na'#195#175've dog. 3.14</b> <sub rise="3" size="70%">splitt' +
    'ing it no'#194#160'break and table</sub>over a document un'#194#173 +
    'be'#194#173'liev'#194#173'able over of is no'#194#160'break caf'#195 +
    #169#10'}'#10'c|2|3|to brown'#10'f|3|0'#10'indent|10|5'#10'p|fontSi' +
    'ze=8;leading=9.6;alignment=left;rightIndent=15;spaceBefore=5;space' +
    'After=9;autoLeading=off||to Quick WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'W lines dog. Quick Quick an table internationalisation page splitt' +
    'ing is splitting splitting caf'#195#169' is lazy Typography lazy n' +
    'o'#194#160'break caf'#195#169' words &amp; jumps of is lines dog. ' +
    'caf'#195#169' in over un'#194#173'be'#194#173'liev'#194#173'able &' +
    'lt;tag&gt; document &amp; lazy to lazy the lines letters &amp; and' +
    ' splitting an letters letters &lt;tag&gt; justification, '#226#130 +
    #172'5 &lt;tag&gt; lazy no'#194#160'break na'#195#175've jumps and ' +
    'dog. a &lt;tag&gt; document'#10'p|fontSize=10;leading=12.0||3.14 &' +
    'lt;tag&gt;'#10'}'#10'c|3|1|'#226#130#172'5 is'#10'c|4|0|a~b~c~d'#10 +
    'c|4|1|lazy justification,~letters'#10'c|4|2|table and~justificatio' +
    'n,'#10'f|4|3'#10'table|2|2|auto 71.3|auto|repeatRows=1;minRowHeigh' +
    'ts=30 10'#10'o|ALIGN|0,0,1,1|LEFT'#10'o|OUTLINE|0,0,1,1|1|#336699|' +
    '2||2|1|'#10'o|BACKGROUND|0,si,1,si|RADIALGRADIENT 0.5 0.5 0.7 min ' +
    '0 white rgb(10,200,30)'#10'o|FONTNAME|0,0,-1,-1|Courier-Bold'#10'o' +
    '|BACKGROUND|0,0,-1,-1|VERTICAL2 red navy'#10'o|SPAN|1,1,-1,1'#10'o' +
    '|SPAN|0,0,-1,0'#10'c|0|0|fox no'#194#160'break~letters'#10'c|0|1|4' +
    '2.4'#10'f|1|0'#10'p|fontSize=15;leading=18.0;underlineWidth=0.05*F' +
    '||over the lazy &lt;tag&gt; words the '#226#130#172'5 and<seq/>'#10 +
    '}'#10'c|1|1|a~b~c~d'#10'}'#10'}'#10'}';
    Sum: '72a7683739af4e939964bf4bd30d71fb'),
    (Name: 'table10'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;justifyBreaks=1||jumps the justification, &lt;tag&gt; over hy' +
    #194#173'phen'#194#173'ation<unichar name="greek small letter alpha' +
    '"/>dog. lazy jumps letters an is is<onDraw name="dot" label="ab"/>' +
    ' words hy'#194#173'phen'#194#173'ation 3.14 to brown no'#194#160'b' +
    'reak is &amp; internationalisation paragraph lines jumps fox&alpha' +
    ';&nbsp;&#65;&#x42;&nosuch; <link href="#here" underline="1" ucolor' +
    '="green">over a</link> <strong><em>'#226#130#172'5 3.14 to</em></s' +
    'trong> <i>brown paper words</i><a href="https://example.com/a" col' +
    'or="navy">3.14 na'#195#175've splitting fox no'#194#160'break hy'#194 +
    #173'phen'#194#173'ation table</a> '#10'table|5|4|25%|auto|repeatRo' +
    'ws=1;splitInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VAL' +
    'IGN|0,0,-1,-1|MIDDLE'#10'o|BACKGROUND|0,0,1,-1|LINEARGRADIENT 0.1 ' +
    '0.2 0.9 1 1 red navy'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|OUTLINE|0,0,' +
    '-1,-1|0.5|None|0|3|1|1|1'#10'o|TOPPADDING|0,0,-1,-1|8'#10'o|GRID|0' +
    ',0,1,2|1|red|1|4 2|1|2|2.5'#10'o|TOPPADDING|0,0,-1,-1|8'#10'f|0|0'#10 +
    'sp|0|40'#10'list|bulletType=bullet;leftIndent=18;start=square;spac' +
    'eBefore=6;spaceAfter=8'#10'item|square|'#10'p|fontSize=10;leading=' +
    '12.0;alignment=left;fontName=Helvetica;bulletIndent=0;bulletAnchor' +
    '=end;leftIndent=20|-|brown &lt;tag&gt; Quick '#226#130#172'5 split' +
    'ting '#226#130#172'5'#10'}'#10'list|bulletType=i;leftIndent=25;sta' +
    'rt=7;bulletFormat=%s.;bulletDir=rtl;rightIndent=20'#10'item||'#10'p' +
    '|fontSize=10;leading=12.0;spaceBefore=5||<a href="#here" color="rg' +
    'b(10,200,30)">fox hy'#194#173'phen'#194#173'ation</a> <i>jumps ove' +
    'r '#226#130#172'5 fox un'#194#173'be'#194#173'liev'#194#173'able a' +
    'nd &lt;tag&gt;</i> '#10'p|fontSize=8;leading=9.6;allowWidows=0;bul' +
    'letIndent=0;bulletAnchor=end;leftIndent=20|-|the jumps Quick a int' +
    'ernationalisation reportlab words is'#10'p|fontSize=10;leading=12.' +
    '0;spaceBefore=5||justification, document dog. &lt;tag&gt; paper is' +
    #10'}'#10'item||bulletType=i;leftIndent=30'#10'p|fontSize=10;leadin' +
    'g=12.0;spaceBefore=5;allowOrphans=1||of brown table jumps page Qui' +
    'ck '#10'p|fontSize=10;leading=12.0;alignment=center;textColor=rgb(' +
    '10,200,30);spaceShrinkage=0||<b>dog. over table brown '#226#130#172 +
    '5 '#226#130#172'5 paragraph</b> '#10'p|fontSize=12;leading=14.3999' +
    '99999999999;allowOrphans=1;linkUnderline=1||is brown splitting a i' +
    'n un'#194#173'be'#194#173'liev'#194#173'able is '#226#130#172'5 ca' +
    'f'#195#169' over '#226#130#172'5 '#10'}'#10'item|7|bulletType=i;le' +
    'ftIndent=30'#10'p|fontSize=15;leading=18.0;allowWidows=0;underline' +
    'Width=2||table to to document fox lines'#10'}'#10'p|fontSize=10;le' +
    'ading=12.0||<strong><em><font color="blue" size="-2">document pape' +
    'r</font> paper</em></strong> <nobr>justification, an paper is spli' +
    'tting paragraph</nobr> '#10'}'#10'p|fontSize=8;leading=9.6;spaceAf' +
    'ter=9;allowWidows=0;bulletIndent=4;bulletAnchor=numeric;leftIndent' +
    '=20|-|over it &amp; of <i>reportlab dog. a hy'#194#173'phen'#194#173 +
    'ation and</i> document na'#195#175've Typography an no'#194#160'br' +
    'eak &lt;tag&gt; document caf'#195#169#10'p|fontSize=10;leading=12.' +
    '0||a paper Typography'#10'p|fontSize=8;leading=9.6;backColor=green' +
    ';bulletIndent=4;bulletAnchor=middle;leftIndent=20|-|letters un'#194 +
    #173'be'#194#173'liev'#194#173'able &lt;tag&gt;<unichar name="greek' +
    ' small letter alpha"/> <nobr>dog. paragraph document</nobr> and pa' +
    'ge paper dog. na'#195#175've is &lt;tag&gt; page<img src="pygold.p' +
    'ng" width="20" height="15" valign="super"/> un'#194#173'be'#194#173 +
    'liev'#194#173'able reportlab 3.14 and document Quick brown'#10'}'#10 +
    'p|fontSize=8;leading=9.6;borderColor=blue;borderWidth=1.5||<u>lett' +
    'ers</u> lazy internationalisationun'#194#173'be'#194#173'liev'#194 +
    #173'able paper of '#226#130#172'5 un'#194#173'be'#194#173'liev'#194 +
    #173'able Typography hy'#194#173'phen'#194#173'ation paragraph '#10 +
    '}'#10'c|0|1|x'#10'f|0|3'#10'p|fontSize=15;leading=18.0;alignment=r' +
    'ight;spaceBefore=12||in reportlab of lines it words document to le' +
    'tters Quick un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172 +
    '5 lazy letters jumps brown an reportlab table caf'#195#169' an pap' +
    'er page it brown'#10'}'#10'c|1|0|a~b~c~d'#10'f|1|1'#10'p|fontSize=' +
    '10;leading=12.0;spaceAfter=6;underlineOffset=-1||hy'#194#173'phen'#194 +
    #173'ation is page &amp; of hy'#194#173'phen'#194#173'ation na'#195 +
    #175've page letters paragraph brown in over to brown Typography ov' +
    'er over Quick letters letters and page letters document'#10'}'#10'c' +
    '|1|2|40.6'#10'f|1|3'#10'p|fontSize=10;leading=12.0;alignment=left|' +
    '|words over words the 3.14 justification, caf'#195#169' it dog. le' +
    'tters 3.14 document a internationalisation words '#226#130#172'5<s' +
    'eq id="x"/> internationalisation brown brown page page justificati' +
    'on, splitting of an '#10'p|fontSize=12;leading=14.399999999999999;' +
    'leftIndent=10;spaceShrinkage=0.1||table page document un'#194#173'b' +
    'e'#194#173'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173 +
    'able<onDraw name="dot" label="ab"/> '#10'p|fontSize=15;leading=18.' +
    '0;fontName=Helvetica-Bold||<i>a Quick</i>'#10'}'#10'f|2|0'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999;fontName=Helvetica-Bold;bulle' +
    'tIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162'|paragra' +
    'ph internationalisation is to in splitting hy'#194#173'phen'#194#173 +
    'ation words fox to document Typography Typography document page in' +
    'ternationalisation Typography and jumps na'#195#175've lines split' +
    'ting an table an it paper document '#10'p|fontSize=10;leading=12.0' +
    '||<bullet color="red" indent="3">a<b>b</b></bullet>fox &lt;tag&gt;' +
    ' letters in reportlab<img src="pygold.png" width="9" height="7"/> ' +
    'na'#195#175've '#226#130#172'5 '#226#130#172'5 and splitting jumps' +
    ' paragraph in '#10'}'#10'c|2|2|and '#226#130#172'5~no'#194#160'bre' +
    'ak'#10'c|2|3|50.9'#10'c|3|0|un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble justification,'#10'f|3|1'#10'p|fontSize=10;leading=12.0;spaceS' +
    'hrinkage=0||un'#194#173'be'#194#173'liev'#194#173'able 3.14<img sr' +
    'c="pygold.png" width="20" height="15" valign="baseline"/> '#10'p|f' +
    'ontSize=10;leading=12.0||letters to justification, na'#195#175've ' +
    'paragraph caf'#195#169' caf'#195#169' xxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx 3.14'#10'}'#10'f|3|2'#10'p|fontSi' +
    'ze=10;leading=12.0||splitting reportlab it brown fox words '#226#130 +
    #172'5 paper<a name="here"/>'#10'}'#10'f|3|3'#10'p|fontSize=15;lead' +
    'ing=18.0;alignment=center;fontName=Times-Roman;rightIndent=10;spac' +
    'eShrinkage=0.1||of of Typography to 3.14 '#10'p|fontSize=10;leadin' +
    'g=12.0;leftIndent=25;firstLineIndent=12;underlineWidth=0.05*F||<b>' +
    'letters '#226#130#172'5 of 3.14 na'#195#175've page of Typography<' +
    '/b><nobr>justification, a</nobr> in 3.14 fox un'#194#173'be'#194#173 +
    'liev'#194#173'able justification,&alpha;&nbsp;&#65;&#x42;&nosuch; ' +
    '<strong><em>dog. paper hy'#194#173'phen'#194#173'ation</em></stron' +
    'g> <i>justification, caf'#195#169' the brown of splitting jumps</i' +
    '> '#10'p|fontSize=10;leading=12.0||paper is caf'#195#169' words '#226 +
    #130#172'5 caf'#195#169' reportlab document and 3.14 fox &amp; spli' +
    'tting<seq id="x"/> '#10'}'#10'c|4|0|61.9'#10'c|4|1|5.9'#10'c|4|2|t' +
    'o caf'#195#169#10'c|4|3|justification, words'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table11'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify||<para align="right" fg="blue" size="9" lin' +
    'dent="+5">no'#194#160'break no'#194#160'break page brown &amp; wor' +
    'ds lines lines '#226#130#172'5 '#226#130#172'5 over jumps to over ' +
    'it a paragraph na'#195#175've in caf'#195#169' caf'#195#169' dog. ' +
    'Typography na'#195#175've document lazy table splitting is to it j' +
    'ustification, over brown &amp; is jumps un'#194#173'be'#194#173'li' +
    'ev'#194#173'able dog. caf'#195#169'</para>'#10'table|3|3|30% 50 au' +
    'to|25|splitInRow=1;splitByRow=0'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o' +
    '|BACKGROUND|0,0,-1,-1|navy'#10'o|OUTLINE|0,1,2,1|0.5|rgb(10,200,30' +
    ')|0||2|1|'#10'o|GRID|1,0,1,2|0.25|blue|1|4 2|-1|1|2.5'#10'c|0|0|a~' +
    'b~c~d'#10'f|0|1'#10'p|fontSize=10;leading=12.0;backColor=#336699||' +
    '<link href="#here" underline="1" ucolor="blue">over</link><link hr' +
    'ef="#here" underline="1" ucolor="red"><i>letters</i> lines</link> ' +
    '<link href="#here" underline="1" ucolor="blue">un'#194#173'be'#194 +
    #173'liev'#194#173'able paragraph lazy</link> paper caf'#195#169' p' +
    'age justification, fox 3.14 3.14 paragraph<unichar code="0x20ac"/>' +
    ' '#10'}'#10'c|0|2|50.9'#10'c|1|0|53.4'#10'c|1|1|52.8'#10'c|1|2|'#226 +
    #130#172'5 internationalisation~it'#10'c|2|0|a~b~c~d'#10'c|2|1|Typo' +
    'graphy document~paragraph'#10'c|2|2|justification,'#10'}';
    Sum: '840d2688e2e2e18d1aac84488ab22a12'),
    (Name: 'table12'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||lazy a j' +
    'umps internationalisation Typography splitting justification, brow' +
    'n paragraph it the paper &amp; over reportlab un'#194#173'be'#194#173 +
    'liev'#194#173'able is page of brown &amp; a '#226#130#172'5 dog. l' +
    'ines brown &lt;tag&gt; Typography &lt;tag&gt; over an over lazy la' +
    'zy '#226#130#172'5 table words &lt;tag&gt; hy'#194#173'phen'#194#173 +
    'ation lazy'#10'table|9|3|auto auto 50|auto|splitInRow=1'#10'o|VALI' +
    'GN|0,0,-1,-1|MIDDLE'#10'o|LINEAFTER|0,0,-1,-1|0.5|blue|1||1|1|'#10 +
    'c|0|0|an splitting'#10'c|0|1|an'#10'c|0|2|table hy'#194#173'phen'#194 +
    #173'ation'#10'c|1|0|49.5'#10'c|1|1|a~b~c~d'#10'f|1|2'#10'p|fontSiz' +
    'e=10;leading=12.0;firstLineIndent=-8||<super>&amp; in table and to' +
    '</super> 3.14 and over letters splitting in un'#194#173'be'#194#173 +
    'liev'#194#173'able '#10'}'#10'f|2|0'#10'p|fontSize=12;leading=14.3' +
    '99999999999999||<bullet color="red" indent="3">a<b>b</b></bullet><' +
    'nobr>page</nobr> <a href="pdf:other.pdf" color="rgb(10,200,30)">3.' +
    '14 un'#194#173'be'#194#173'liev'#194#173'able a un'#194#173'be'#194 +
    #173'liev'#194#173'able '#226#130#172'5</a> to internationalisation' +
    ' lines justification, words an of <link href="#here" underline="1"' +
    ' ucolor="rgb(10,200,30)">&lt;tag&gt; in justification, internation' +
    'alisation Quick reportlab a &amp;</link> reportlab <nobr><strike>r' +
    'eportlab justification, &lt;tag&gt; splitting to</strike> document' +
    '</nobr>'#10'}'#10'c|2|1|brown &lt;tag&gt;~the'#10'c|2|2|a~b~c~d'#10 +
    'c|3|0|x'#10'c|3|1|x'#10'f|4|0'#10'indent|10|5'#10'p|fontSize=10;le' +
    'ading=12.0||letters<greek>abc</greek> <b><b>the hy'#194#173'phen'#194 +
    #173'ation lines 3.14</b> splitting</b>'#10'p|fontSize=8;leading=9.' +
    '6;justifyLastLine=3||<a href="pdf:other.pdf" color="#336699">caf'#195 +
    #169' paragraph</a> '#10'}'#10'c|4|2|to document~un'#194#173'be'#194 +
    #173'liev'#194#173'able'#10'c|5|0|x'#10'f|5|1'#10'p|fontSize=8;lead' +
    'ing=9.6;rightIndent=10;textColor=navy||<para align="right" fg="blu' +
    'e" size="9" lindent="+5">document caf'#195#169' WWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWW lazy internationalisation and document &amp; of</p' +
    'ara>'#10'}'#10'c|5|2|98.1'#10'c|6|0|78.0'#10'f|6|1'#10'p|fontSize=' +
    '15;leading=18.0;spaceAfter=6||<bullet color="red" indent="3">a<b>b' +
    '</b></bullet>andsplitting page '#10'indent|10|5'#10'p|fontSize=15;' +
    'leading=18.0||<i>the and na'#195#175've paper</i> and &amp; &lt;ta' +
    'g&gt; jumps justification,paragraph of a and jumps un'#194#173'be'#194 +
    #173'liev'#194#173'able internationalisation the <b>letters</b> pap' +
    'er un'#194#173'be'#194#173'liev'#194#173'able brown and Quick brow' +
    'n document<img src="pygold.png" width="20" height="15" valign="mid' +
    'dle"/> '#10'}'#10'c|6|2|x'#10'c|7|0|x'#10'c|7|1|no'#194#160'break'#10 +
    'c|7|2|brown of~brown'#10'f|8|0'#10'sp|0|12'#10'}'#10'}';
    Sum: 'b78e4394d848cbf8248aa31459004e21'),
    (Name: 'table14'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;spaceAfte' +
    'r=9||un'#194#173'be'#194#173'liev'#194#173'able a it paper 3.14<se' +
    'q id="x"/> '#10'table|3|4|* auto auto auto|33.3 auto auto|'#10'o|G' +
    'RID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|OUTLINE|0,0,1,2|1|None|2|4 2' +
    '|1|3|'#10'c|0|0|paper table'#10'c|0|1|words '#226#130#172'5'#10'c|' +
    '0|2|a~b~c~d'#10'c|0|3|20.1'#10'c|1|0|80.2'#10'f|1|1'#10'p|fontSize' +
    '=12;leading=14.399999999999999;bulletIndent=4;bulletAnchor=end;lef' +
    'tIndent=20|-|na'#195#175've hy'#194#173'phen'#194#173'ation the pa' +
    'per to <strike>a table Quick justification, words</strike>'#10'}'#10 +
    'f|1|2'#10'p|fontSize=15;leading=18.0||and hy'#194#173'phen'#194#173 +
    'ation it paper hy'#194#173'phen'#194#173'ation table &lt;tag&gt; w' +
    'ords an paragraph reportlab it caf'#195#169' abcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hij over justification, to a &lt;tag&gt; jumps paper brown justifi' +
    'cation, and un'#194#173'be'#194#173'liev'#194#173'able to'#10'p|fo' +
    'ntSize=8;leading=9.6||fox to page an hy'#194#173'phen'#194#173'ati' +
    'on na'#195#175've and it na'#195#175've caf'#195#169' of a the in ' +
    'dog. to lazy is na'#195#175've Typography hy'#194#173'phen'#194#173 +
    'ation &amp; paragraph paper 3.14 xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'c|1|3|in'#10'c|2|0|3.14 no'#194 +
    #160'break'#10'f|2|1'#10'p|fontSize=12;leading=14.399999999999999;a' +
    'lignment=center;leftIndent=25||internationalisation internationali' +
    'sation jumps 3.14'#10'}'#10'c|2|2|it'#10'c|2|3|x'#10'}'#10'p|fontS' +
    'ize=8;leading=9.6||in a no'#194#160'break is';
    Sum: '29df95b827f4480a7ef83bb98083247e'),
    (Name: 'table15'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|5|1|auto|auto|repeatRows=1;spl' +
    'itInRow=1;cornerRadii=8 8 8 8'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|' +
    'SPAN|0,1,-1,2'#10'o|SPAN|0,3,-1,4'#10'f|0|0'#10'p|fontSize=10;lead' +
    'ing=12.0;alignment=right||&lt;tag&gt; un'#194#173'be'#194#173'liev' +
    #194#173'able'#10'p|fontSize=10;leading=12.0;firstLineIndent=12||th' +
    'e justification, &amp; caf'#195#169' &amp; table caf'#195#169' dog' +
    '. an is reportlab is paragraph Quick table an paragraph the '#226#130 +
    #172'5 reportlab table letters to a reportlab'#10'}'#10'c|1|0|words' +
    ' un'#194#173'be'#194#173'liev'#194#173'able'#10'c|2|0|splitting un' +
    #194#173'be'#194#173'liev'#194#173'able'#10'f|3|0'#10'p|fontSize=8;' +
    'leading=9.6;strikeWidth=1;strikeOffset=2;strikeGap=2||<u>un'#194#173 +
    'be'#194#173'liev'#194#173'able</u><strike><nobr>no'#194#160'break ' +
    '&lt;tag&gt;</nobr> of</strike> '#10'p|fontSize=10;leading=12.0;fir' +
    'stLineIndent=12;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|a ' +
    #226#130#172'5 splitting na'#195#175've in it'#10'p|fontSize=8;lead' +
    'ing=9.6;spaceBefore=12||a '#226#130#172'5 lines reportlab splittin' +
    'g a lines over to lines internationalisation and in &amp; &amp; pa' +
    'per of paragraph internationalisation abcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij of ' +
    #226#130#172'5 Quick in and no'#194#160'break'#10'}'#10'c|4|0|60.1'#10 +
    '}';
    Sum: 'c095f6378650724004406fe4fc1aa304'),
    (Name: 'table16'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|3|4|auto auto auto *|auto|spli' +
    'tInRow=1;hAlign=LEFT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|' +
    'VALIGN|0,0,-1,-1|MIDDLE'#10'o|LINEBELOW|2,0,3,1|0.5|green|-1|3|-1|' +
    '1|2.5'#10'o|LINEABOVE|3,1,3,2|1|red|0|3|1|1|'#10'o|BACKGROUND|0,0,' +
    '-1,-1|VERTICAL2 red navy'#10'o|OUTLINE|0,0,-1,-1|3|red|0||2|2|2.5'#10 +
    'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|BOX|0,0,-1,-1|0.25|#336699|0||1|1|' +
    #10'c|0|0|67.2'#10'c|0|1|80.2'#10'f|0|2'#10'p|fontSize=10;leading=1' +
    '2.0;bulletIndent=4;bulletAnchor=middle;leftIndent=20|-|lines &amp;' +
    ' Quick Typography words table in lazy it Typography paragraph lazy' +
    ' of page an lines to is over hy'#194#173'phen'#194#173'ation to is' +
    ' 3.14 table 3.14'#10'}'#10'c|0|3|an'#10'f|1|0'#10'p|fontSize=10;le' +
    'ading=12.0||un'#194#173'be'#194#173'liev'#194#173'able &amp; split' +
    'ting brown to fox paper Quick to justification, Quick a justificat' +
    'ion, paragraph over table paper no'#194#160'break Quick internatio' +
    'nalisation over paper it caf'#195#169' hy'#194#173'phen'#194#173'a' +
    'tion'#10'indent|10|5'#10'p|fontSize=10;leading=12.0||<i>no'#194#160 +
    'break jumps splitting</i> <b>over &amp;</b> page<span backColor="n' +
    'avy">justification, document a internationalisation brown justific' +
    'ation, hy'#194#173'phen'#194#173'ation</span> <u>a of brown paper ' +
    'dog. of letters</u> reportlab dog. reportlab document un'#194#173'b' +
    'e'#194#173'liev'#194#173'able reportlab of '#10'}'#10'c|1|1|&lt;ta' +
    'g&gt; justification,~and'#10'f|1|3'#10'table|2|2|25%|auto|repeatRo' +
    'ws=2'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONT|0,si,1,si|C' +
    'ourier|8'#10'o|SPAN|0,0,-1,1'#10'c|0|0|x'#10'c|0|1|caf'#195#169' &' +
    '~justification,'#10'c|1|0|a an'#10'c|1|1|it of'#10'}'#10'p|fontSiz' +
    'e=15;leading=18.0;backColor=navy;bulletIndent=0;bulletAnchor=end;l' +
    'eftIndent=20|-|the &amp;'#10'}'#10'c|2|0|a~b~c~d'#10'c|2|1|64.0'#10 +
    'c|2|2|&lt;tag&gt;'#10'c|2|3|x'#10'}';
    Sum: '5b2296981fe2bde57694a3ede0c6acf7'),
    (Name: 'table17'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|3|71.3 * auto|auto|splitInRo' +
    'w=20'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'f|0|0'#10'p|fontSize=10;lea' +
    'ding=12.0;borderColor=#336699;borderWidth=1.5||splitting the lines' +
    '<unichar code="0x20ac"/> '#10'}'#10'f|0|1'#10'p|fontSize=10;leadin' +
    'g=12.0;fontName=Helvetica;borderColor=rgb(10,200,30);borderWidth=1' +
    '.5||in 3.14 is words dog. it jumps reportlab it dog. document and ' +
    'dog. it na'#195#175've internationalisation na'#195#175've no'#194 +
    #160'break table 3.14 dog. a lazy Typography xxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx Quick'#10'}'#10'c|0|2|a~b~c' +
    '~d'#10'c|1|0|a~b~c~d'#10'c|1|1|'#226#130#172'5 in~un'#194#173'be'#194 +
    #173'liev'#194#173'able'#10'f|1|2'#10'img|||direct|CENTER'#10'}'#10 +
    '}';
    Sum: '8485eaf300a93cf92770f1286e3bd3d0'),
    (Name: 'table18'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||is page ' +
    'na'#195#175've &lt;tag&gt; it it Typography fox <font color="green' +
    '" size="7">is fox is in</font> page page the hy'#194#173'phen'#194 +
    #173'ation <font face="Courier">to no'#194#160'break '#226#130#172'5' +
    '</font> the dog. &lt;tag&gt; is internationalisation hy'#194#173'p' +
    'hen'#194#173'ation page<img src="pygold.png"/>un'#194#173'be'#194#173 +
    'liev'#194#173'able in justification, it words <font color="red" si' +
    'ze="+3"><u color="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" ki' +
    'nd="double" gap="1">is dog. is internationalisation &lt;tag&gt; of' +
    ' un'#194#173'be'#194#173'liev'#194#173'able</u> internationalisati' +
    'on</font>words paper an '#10'table|9|3|50 auto auto|auto|spaceAfte' +
    'r=9'#10'o|RIGHTPADDING|2,0,2,-1|0'#10'o|VALIGN|0,0,-1,-1|TOP'#10'f' +
    '|0|0'#10'p|fontSize=15;leading=18.0;leftIndent=10||<para align="ri' +
    'ght" fg="blue" size="9" lindent="+5">the no'#194#160'break words o' +
    'ver Quick <b>page is words Typography hy'#194#173'phen'#194#173'at' +
    'ion splitting</b><b>table</b> <i><font face="Helvetica-Bold">un'#194 +
    #173'be'#194#173'liev'#194#173'able it page</font> dog.</i>table an' +
    'd paragraph document paragraph lines brown 3.14<img src="pygold.pn' +
    'g" width="9" height="7"/> 3.14 fox letters is lines lazy caf'#195#169 +
    ' in</para>'#10'}'#10'c|0|1|x'#10'c|1|0|x'#10'f|1|1'#10'p|fontSize=' +
    '15;leading=18.0;borderColor=red;borderWidth=1;borderRadius=3;justi' +
    'fyLastLine=3||in an a paragraph <i>no'#194#160'break</i> <super>le' +
    'tters justification, Typography jumps Quick words hy'#194#173'phen' +
    #194#173'ation and</super>over it &amp; fox dog.<img src="pygold.pn' +
    'g"/> <link href="#here" underline="1" ucolor="rgb(10,200,30)"><b>&' +
    'amp; brown &lt;tag&gt; na'#195#175've &lt;tag&gt; and</b> justific' +
    'ation,</link> <nobr>Quick</nobr>'#10'p|fontSize=10;leading=12.0;sp' +
    'aceBefore=5||<strike><link href="#here" underline="1" ucolor="navy' +
    '">un'#194#173'be'#194#173'liev'#194#173'able it</link> a</strike>'#226 +
    #130#172'5 letters justification, no'#194#160'break page document l' +
    'ines un'#194#173'be'#194#173'liev'#194#173'able reportlab<unichar ' +
    'name="greek small letter alpha"/> an letters document '#226#130#172 +
    '5 over document<strong><em><font color="blue" size="14">lazy Typog' +
    'raphy '#226#130#172'5</font> '#226#130#172'5</em></strong><font fa' +
    'ce="Symbol"><sub rise="3" size="70%">words an</sub> to</font> line' +
    's lines &amp; and '#10'}'#10'c|1|2|table fox~lazy'#10'f|2|0'#10'p|' +
    'fontSize=10;leading=12.0;textColor=navy||and Typography over un'#194 +
    #173'be'#194#173'liev'#194#173'able<img src="pygold.png" width="20"' +
    ' height="15" valign="3"/><link href="#here" underline="1" ucolor="' +
    '#336699"><i>brown paragraph document in</i> jumps</link> <i>docume' +
    'nt</i> &amp; fox in fox fox words and<link href="#here" underline=' +
    '"1" ucolor="green"><strong><em>jumps a words splitting fox to &lt;' +
    'tag&gt; paragraph</em></strong> is</link> <sub rise="3" size="70%"' +
    '>brown letters a</sub> '#10'}'#10'f|2|1'#10'p|fontSize=8;leading=9' +
    '.6;justifyLastLine=3||hy'#194#173'phen'#194#173'ation of splitting' +
    ' justification, '#226#130#172'5 wordsun'#194#173'be'#194#173'liev'#194 +
    #173'able brown over<seq/> '#10'}'#10'f|2|2'#10'table|2|2|30% *|33.' +
    '3 33.3|repeatRows=0 2;splitInRow=1'#10'c|0|0|justification, &lt;ta' +
    'g&gt;~3.14'#10'c|0|1|x'#10'c|1|0|54.7'#10'c|1|1|a~b~c~d'#10'}'#10'}' +
    #10'c|3|0|a~b~c~d'#10'c|3|1|94.6'#10'f|3|2'#10'p|fontSize=15;leadin' +
    'g=18.0;firstLineIndent=-8;bulletIndent=0;bulletAnchor=middle;leftI' +
    'ndent=20|-|<super>document it</super> <super>jumps it un'#194#173'b' +
    'e'#194#173'liev'#194#173'able</super><u>&amp;</u>na'#195#175've an' +
    'd '#10'p|fontSize=10;leading=12.0;alignment=justify;textColor=rgb(' +
    '10,200,30)||<u><u color="green" width="0.1*F" offset="-0.2*f" kind' +
    '="double" gap="1">&amp; dog. letters over document words internati' +
    'onalisation '#226#130#172'5</u> &amp;</u> <strike>to words page in' +
    '</strike> '#10'indent|10|5'#10'}'#10'f|4|1'#10'p|fontSize=15;leadi' +
    'ng=18.0||<font color="#336699" size="14"><a href="https://example.' +
    'com/a" color="blue">&lt;tag&gt; Quick justification, lines fox &lt' +
    ';tag&gt; na'#195#175've is</a> justification,</font> '#10'table|2|' +
    '2|auto|auto|repeatRows=2;splitInRow=1;hAlign=RIGHT'#10'o|VALIGN|0,' +
    '0,-1,-1|MIDDLE'#10'o|GRID|0,0,0,0|3|#336699|1|4 2|2|1|'#10'o|LEFTP' +
    'ADDING|0,1,1,1|2'#10'o|ALIGN|0,0,0,-1|DECIMAL'#10'o|LEFTPADDING|0,' +
    '0,-1,-1|2'#10'o|SPAN|0,0,-1,1'#10'c|0|0|in caf'#195#169'~paragraph' +
    #10'c|0|1|reportlab'#10'f|1|0'#10'p|fontSize=12;leading=14.39999999' +
    '9999999||fox &amp; a jumps letters Quick splitting to '#10'}'#10'f' +
    '|1|1'#10'p|fontSize=10;leading=12.0;underlineWidth=0.05*F||<a href' +
    '="pdf:other.pdf" color="navy">hy'#194#173'phen'#194#173'ation lett' +
    'ers in brown dog. letters</a><u><link href="#here" underline="1" u' +
    'color="navy">hy'#194#173'phen'#194#173'ation un'#194#173'be'#194#173 +
    'liev'#194#173'able '#226#130#172'5</link> Quick</u> <b><u>the spli' +
    'tting caf'#195#169'</u> paragraph</b> reportlab un'#194#173'be'#194 +
    #173'liev'#194#173'able<onDraw name="dot" label="ab"/> no'#194#160'b' +
    'reak un'#194#173'be'#194#173'liev'#194#173'able it '#226#130#172'5' +
    'of lazy caf'#195#169' words a <span backColor="navy">'#226#130#172 +
    '5 document Typography paper splitting</span> '#10'}'#10'}'#10'}'#10 +
    'c|4|2|a~b~c~d'#10'c|5|0|jumps table'#10'f|5|1'#10'p|fontSize=8;lea' +
    'ding=9.6;alignment=right;fontName=Times-Roman;leftIndent=10;autoLe' +
    'ading=max;borderColor=rgb(10,200,30);borderWidth=1.5||<para align=' +
    '"right" fg="blue" size="9" lindent="+5">hy'#194#173'phen'#194#173'a' +
    'tion &amp; hy'#194#173'phen'#194#173'ation of un'#194#173'be'#194#173 +
    'liev'#194#173'able the dog. the un'#194#173'be'#194#173'liev'#194#173 +
    'able hy'#194#173'phen'#194#173'ation internationalisation Quick an' +
    ' caf'#195#169' dog. &lt;tag&gt; '#226#130#172'5 3.14 3.14 Typograp' +
    'hy lazy paragraph splitting internationalisation lines of Quick 3.' +
    '14 over caf'#195#169' and brown '#226#130#172'5 page fox '#226#130 +
    #172'5 justification, and an no'#194#160'break words internationali' +
    'sation paper justification, fox page jumps reportlab words dog. pa' +
    'ragraph over and reportlab &amp; paragraph paper fox jumps an</par' +
    'a>'#10'}'#10'c|5|2|x'#10'c|6|0|a~b~c~d'#10'f|6|1'#10'sp|0|12'#10'}' +
    #10'c|6|2|&lt;tag&gt; un'#194#173'be'#194#173'liev'#194#173'able~in' +
    'ternationalisation'#10'f|7|0'#10'p|fontSize=10;leading=12.0||Typog' +
    'raphy fox fox page dog. Quick no'#194#160'break letters<onDraw nam' +
    'e="dot" label="ab"/> <sub rise="3" size="70%"><font color="red" si' +
    'ze="-2">caf'#195#169' na'#195#175've Quick and</font> paragraph</s' +
    'ub> fox to it page the the <b><u color="#336699" width="0.1*F" off' +
    'set="-0.2*f" kind="double" gap="1">table paragraph un'#194#173'be'#194 +
    #173'liev'#194#173'able page internationalisation</u> reportlab</b>' +
    '<i>no'#194#160'break to to the fox Quick page &lt;tag&gt;</i> '#10 +
    'p|fontSize=15;leading=18.0;firstLineIndent=-8||<para align="right"' +
    ' fg="blue" size="9" lindent="+5">of table un'#194#173'be'#194#173'l' +
    'iev'#194#173'able table to Quick paragraph </para>'#10'}'#10'c|7|2' +
    '|x'#10'c|8|0|x'#10'f|8|1'#10'indent|10|5'#10'}'#10'}'#10'p|fontSiz' +
    'e=15;leading=18.0;fontName=Helvetica||<link href="#here" underline' +
    '="1" ucolor="green">document document 3.14 3.14 un'#194#173'be'#194 +
    #173'liev'#194#173'able '#226#130#172'5 of and</link> ';
    Sum: 'error: LayoutError'),
    (Name: 'table19'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||<i><font face="Symbol">an paper in Quick</font> to</i> <font' +
    ' color="green" size="-2">hy'#194#173'phen'#194#173'ation and lines' +
    ' hy'#194#173'phen'#194#173'ation an na'#195#175've paragraph parag' +
    'raph</font> lazy reportlab 3.14<greek>abc</greek><strike>lines bro' +
    'wn internationalisation &amp;</strike> <i><b>page and un'#194#173'b' +
    'e'#194#173'liev'#194#173'able na'#195#175've internationalisation<' +
    '/b> no'#194#160'break</i>3.14 letters paragraph a no'#194#160'brea' +
    'k <b>paper</b> &lt;tag&gt; and an Quick na'#195#175've brown justi' +
    'fication, jumps and an paper '#10'table|5|4|auto|auto|splitInRow=2' +
    '0;cornerRadii=8 8 8 8;spaceBefore=7'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10 +
    'o|INNERGRID|0,0,-1,-1|3|None|0|4 2|1|2|'#10'c|0|0|64.9'#10'f|0|1'#10 +
    'p|fontSize=10;leading=12.0;spaceBefore=5||reportlab fox'#10'}'#10'c' +
    '|0|2|x'#10'c|0|3|61.0'#10'f|1|0'#10'p|fontSize=15;leading=18.0;ali' +
    'gnment=justify;fontName=Times-Roman;leftIndent=25;spaceBefore=5;au' +
    'toLeading=min;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128 +
    #162'|words document splitting justification,'#10'p|fontSize=8;lead' +
    'ing=9.6||justification, 3.14 an reportlab '#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999||&lt;tag&gt; hy'#194#173'phen'#194#173'ation' +
    ' '#226#130#172'5 lines un'#194#173'be'#194#173'liev'#194#173'able ' +
    'it page '#226#130#172'5'#10'}'#10'c|1|2|x'#10'c|1|3|Typography &lt' +
    ';tag&gt;~an'#10'c|2|0|lines page~dog.'#10'f|2|1'#10'p|fontSize=8;l' +
    'eading=9.6;endDots= .||<para align="right" fg="blue" size="9" lind' +
    'ent="+5">splitting brown words brown jumps hy'#194#173'phen'#194#173 +
    'ation fox dog. internationalisation in lines justification, paragr' +
    'aph and lazy '#226#130#172'5 splitting splitting &amp; lazy dog. f' +
    'ox page and an</para>'#10'}'#10'c|2|2|Quick hy'#194#173'phen'#194#173 +
    'ation~words'#10'f|2|3'#10'p|fontSize=8;leading=9.6;alignment=justi' +
    'fy;fontName=Helvetica;justifyBreaks=1||reportlab to in and&alpha;&' +
    'nbsp;&#65;&#x42;&nosuch; '#10'}'#10'f|3|0'#10'p|fontSize=8;leading' +
    '=9.6;leftIndent=25||letters a un'#194#173'be'#194#173'liev'#194#173 +
    'able xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx ' +
    'a 3.14 &amp; paragraph fox &lt;tag&gt; is reportlab to '#226#130#172 +
    '5 fox hy'#194#173'phen'#194#173'ation 3.14 words brown a paragraph' +
    ' Typography no'#194#160'break splitting document document'#10'p|fo' +
    'ntSize=10;leading=12.0;alignment=justify||dog. an <strike><font fa' +
    'ce="Helvetica-Bold">internationalisation document jumps the table ' +
    'internationalisation jumps</font> an</strike> '#10'indent|10|5'#10 +
    '}'#10'c|3|1|x'#10'c|3|2|3.2'#10'f|3|3'#10'p|fontSize=8;leading=9.6' +
    ';textColor=red||<bullet color="red" indent="3">a<b>b</b></bullet>s' +
    'plitting brown xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxx &amp; splitting no'#194#160'break and un'#194#173'be'#194 +
    #173'liev'#194#173'able caf'#195#169#10'}'#10'c|4|0|x'#10'f|4|1'#10 +
    'p|fontSize=15;leading=18.0;borderColor=red;borderWidth=1;borderRad' +
    'ius=3||words and dog. paragraph na'#195#175've '#226#130#172'5 lin' +
    'es <i>lines paper paper &amp; 3.14 &amp; document</i> '#10'}'#10'c' +
    '|4|2|document is'#10'c|4|3|jumps of'#10'}'#10'p|fontSize=10;leadin' +
    'g=12.0;alignment=right||<bullet color="red" indent="3">a<b>b</b></' +
    'bullet>paragraph internationalisation<seq id="x"/> Quick brown '#226 +
    #130#172'5 dog. in is internationalisation a';
    Sum: 'd4e3d39b00b73addbbbf9c073e54cc67'),
    (Name: 'table20'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;leftInden' +
    't=10;textColor=rgb(10,200,30);allowWidows=0||<i>and jumps Typograp' +
    'hy</i>splitting caf'#195#169' justification, lazy '#10'table|2|2|*' +
    '|auto auto|hAlign=LEFT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|VALIGN|0,0,-1,-1|MIDDLE'#10'o|LINEBELOW|1,0,1,1|1|green|-1||-1|1|' +
    #10'o|BACKGROUND|0,0,0,-1|VERTICAL red blue'#10'o|LINEABOVE|0,0,0,-' +
    '1|3|red|0||-1|1|'#10'o|LINEBEFORE|0,0,1,0|0.5|green|-1|4 2|2|3|1'#10 +
    'c|0|0|a~b~c~d'#10'c|1|0|x'#10'c|1|1|a~b~c~d'#10'}';
    Sum: '28fb40ee07769d44800b97d8482204e4'),
    (Name: 'table21'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||internat' +
    'ionalisation &lt;tag&gt;&alpha;&nbsp;&#65;&#x42;&nosuch; no'#194#160 +
    'break document '#10'table|5|2|auto|auto|'#10'o|LINEAFTER|1,2,1,-1|' +
    '0.25|None|2|3|1|3|'#10'o|LINEAFTER|0,0,-1,-1|0|rgb(10,200,30)|1|4 ' +
    '2|1|1|'#10'o|BACKGROUND|1,1,1,1|LINEARGRADIENT 0.1 0.2 0.9 1 1 red' +
    ' navy'#10'o|COLBACKGROUNDS|0,0,-1,-1|red green #336699'#10'o|INNER' +
    'GRID|0,2,1,4|1|rgb(10,200,30)|1|4 2|1|1|1'#10'o|GRID|0,0,1,2|3|Non' +
    'e|1|4 2|0|1|1'#10'f|0|0'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;spaceAfter=9||&amp; paper over over to &lt;tag&gt; hy'#194#173'p' +
    'hen'#194#173'ation no'#194#160'break'#10'p|fontSize=12;leading=14.' +
    '399999999999999;alignment=center||reportlab the letters un'#194#173 +
    'be'#194#173'liev'#194#173'able Typography it xxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx &amp; dog.'#10'p|fontSize=' +
    '15;leading=18.0;splitLongWords=0||<link href="#here" underline="1"' +
    ' ucolor="red"><strong><em>justification, &amp; it</em></strong> fo' +
    'x</link> '#10'}'#10'f|0|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||is in &amp;'#10'}'#10'f|1|0'#10'p|fontSize=8;leading=9.6||<p' +
    'ara align="right" fg="blue" size="9" lindent="+5">justification, j' +
    'ustification, it justification, na'#195#175've '#226#130#172'5 the' +
    ' in</para>'#10'}'#10'c|1|1|x'#10'c|2|0|Quick the~reportlab'#10'f|2' +
    '|1'#10'p|fontSize=8;leading=9.6;textColor=blue;endDots=.||words ju' +
    'mps xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10 +
    '}'#10'c|3|0|11.9'#10'c|3|1|a~b~c~d'#10'f|4|0'#10'indent|10|5'#10'p' +
    '|fontSize=8;leading=9.6||<strike>in</strike> un'#194#173'be'#194#173 +
    'liev'#194#173'able Typography document dog. un'#194#173'be'#194#173 +
    'liev'#194#173'able no'#194#160'break <a href="pdf:other.pdf" color' +
    '="rgb(10,200,30)"><font face="Symbol">words and an reportlab</font' +
    '> Quick</a> '#10'}'#10'}'#10'p|fontSize=10;leading=12.0||<para ali' +
    'gn="right" fg="blue" size="9" lindent="+5"><b><font color="#336699' +
    '" size="0.2in">a Quick jumps dog. hy'#194#173'phen'#194#173'ation<' +
    '/font> 3.14</b> </para>';
    Sum: '9da5f83cace2b7ddde3148db03ae533b'),
    (Name: 'table22'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|9|1|*|auto 20 20 auto 20 auto ' +
    'auto 33.3 20|splitInRow=20'#10'o|BACKGROUND|0,sf,0,sf|blue'#10'o|L' +
    'INEBEFORE|0,0,-1,-1|0.25|rgb(10,200,30)|2||1|1|1'#10'o|SPAN|0,1,-1' +
    ',1'#10'o|SPAN|0,4,-1,4'#10'o|NOSPLIT|0,1,0,4'#10'f|0|0'#10'p|fontS' +
    'ize=12;leading=14.399999999999999||<para align="right" fg="blue" s' +
    'ize="9" lindent="+5"><span backColor="rgb(10,200,30)">words letter' +
    's in letters and &lt;tag&gt; of page</span> <nobr>over 3.14 lazy T' +
    'ypography and the of</nobr> to over is letters<greek>abc</greek> l' +
    'etters hy'#194#173'phen'#194#173'ation paragraph brown un'#194#173 +
    'be'#194#173'liev'#194#173'ablepaper document caf'#195#169' &lt;tag' +
    '&gt; un'#194#173'be'#194#173'liev'#194#173'able reportlab hy'#194#173 +
    'phen'#194#173'ation</para>'#10'}'#10'f|1|0'#10'table|2|2|* *|auto|' +
    'repeatRows=2;splitInRow=20'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10 +
    'o|COLBACKGROUNDS|0,0,0,-1|rgb(10,200,30)'#10'o|INNERGRID|1,-2,1,-1' +
    '|0.5|None|1|3|-1|3|2.5'#10'o|COLBACKGROUNDS|1,-2,1,-1|blue'#10'o|F' +
    'ONT|0,0,-1,-1|Helvetica-Bold'#10'o|BOX|0,0,1,1|0.25|blue|2||0|1|'#10 +
    'o|BACKGROUND|0,0,-1,-1|red'#10'o|ALIGN|0,si,1,si|RIGHT'#10'o|SPAN|' +
    '1,1,-1,1'#10'f|0|0'#10'p|fontSize=10;leading=12.0;alignment=left;s' +
    'paceBefore=5;autoLeading=off||hy'#194#173'phen'#194#173'ation jump' +
    's WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'}'#10'f|0|1'#10'p|fontSize' +
    '=12;leading=14.399999999999999;alignment=left||brown lines over no' +
    #194#160'break lazy Quick WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW page na' +
    #195#175've'#10'}'#10'f|1|0'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;alignment=justify||na'#195#175've words abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij Typography hy'#194#173'phen'#194#173'ation an 3.14 Quick and'#10 +
    '}'#10'f|1|1'#10'p|fontSize=12;leading=14.399999999999999;borderPad' +
    'ding=2 5||words reportlab it &amp; 3.14 <font face="Courier"><span' +
    ' backColor="#336699">is un'#194#173'be'#194#173'liev'#194#173'able' +
    ' lazy an lines fox it 3.14</span> lazy</font> page un'#194#173'be'#194 +
    #173'liev'#194#173'able lazy paper of caf'#195#169' <font color="bl' +
    'ue" size="14"><super>document dog.</super> and</font><u>of paper d' +
    'ocument dog. lines words splitting dog.</u> paper is lines words t' +
    'o document<super><link href="#here" underline="1" ucolor="green">l' +
    'ines the justification, fox it na'#195#175've</link> letters</supe' +
    'r> <font face="times"><u color="rgb(10,200,30)" width="0.1*F" offs' +
    'et="-0.2*f" kind="double" gap="1">the words</u> is</font><b>brown ' +
    'the splitting fox</b> <font color="red" size="14">na'#195#175've b' +
    'rown na'#195#175've a '#226#130#172'5 in dog.</font> paragraph pag' +
    'e lazy 3.14 justification, <super>table in document table paper to' +
    '</super>'#10'p|fontSize=15;leading=18.0;alignment=justify;rightInd' +
    'ent=15||&lt;tag&gt; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxx Typography'#10'p|fontSize=8;leading=9.6;spaceBefore' +
    '=5;bulletIndent=4;bulletAnchor=start;leftIndent=20|'#226#128#162'|' +
    'and<strike><u color="red" width="0.1*F" offset="-0.2*f" kind="doub' +
    'le" gap="1">internationalisation and letters jumps caf'#195#169' T' +
    'ypography and</u> Typography</strike> table <i><span backColor="na' +
    'vy">Typography paragraph letters dog. Typography</span> page</i> <' +
    'u><strike>no'#194#160'break &lt;tag&gt; justification,</strike> fo' +
    'x</u> words Typography lines caf'#195#169' to hy'#194#173'phen'#194 +
    #173'ation lines Quick '#226#130#172'5 words and Typography '#10'}'#10 +
    '}'#10'p|fontSize=10;leading=12.0;allowWidows=0||<nobr>un'#194#173'b' +
    'e'#194#173'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173 +
    'able dog. over it Quick an</nobr> fox &lt;tag&gt; Quick caf'#195#169 +
    ' paragraph the itand of document <b>na'#195#175've the</b> is the ' +
    'lines the Quick letters it<a name="here"/>'#10'}'#10'c|2|0|99.9'#10 +
    'c|3|0|x'#10'f|4|0'#10'p|fontSize=12;leading=14.399999999999999;spa' +
    'ceAfter=6||justification, hy'#194#173'phen'#194#173'ation table &l' +
    't;tag&gt;<a name="here"/>'#10'}'#10'c|6|0|a~b~c~d'#10'c|7|0|a~b~c~' +
    'd'#10'c|8|0|a~b~c~d'#10'}';
    Sum: '86843e5a19d98dfb9c2ca524991fa071'),
    (Name: 'table25'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||<bullet ' +
    'color="red" indent="3">a<b>b</b></bullet><b>to caf'#195#169' '#226 +
    #130#172'5 letters in internationalisation</b>'#10'table|5|2|auto a' +
    'uto|auto|repeatRows=1;splitInRow=1;hAlign=RIGHT;cornerRadii=8 8 8 ' +
    '8;minRowHeights=30 10'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|VALIGN|0,0,-1,-1|TOP'#10'o|BACKGROUND|0,0,-1,-1|#336699'#10'o|INN' +
    'ERGRID|0,2,0,-1|3|None|0|3|2|1|'#10'o|OUTLINE|0,0,-1,-1|0|rgb(10,2' +
    '00,30)|1|3|-1|2|2.5'#10'o|INNERGRID|0,sf,0,sf|0.25|None|1|4 2|-1|1' +
    '|1'#10'o|TOPPADDING|0,1,1,4|8'#10'o|ALIGN|0,0,-1,-1|CENTER'#10'o|V' +
    'ALIGN|1,2,1,2|MIDDLE'#10'c|0|0|x'#10'c|0|1|no'#194#160'break Quick' +
    '~reportlab'#10'c|1|0|x'#10'c|1|1|a~b~c~d'#10'c|2|0|69.5'#10'c|2|1|' +
    'a~b~c~d'#10'f|3|0'#10'p|fontSize=10;leading=12.0;spaceBefore=5||it' +
    ' 3.14 &amp; brown is table reportlab letters a dog. no'#194#160'br' +
    'eak &amp; letters a '#226#130#172'5 fox and page over 3.14 a justi' +
    'fication, &amp; internationalisation &amp;'#10'}'#10'c|3|1|'#226#130 +
    #172'5'#10'c|4|0|table Quick~dog.'#10'f|4|1'#10'p|fontSize=8;leadin' +
    'g=9.6;spaceAfter=6;splitLongWords=0||splitting splitting is Typogr' +
    'aphy&alpha;&nbsp;&#65;&#x42;&nosuch; splitting document internatio' +
    'nalisation brown paragraph justification,Typography<font color="#3' +
    '36699" size="-2">is</font> brown justification, in <strong><em><no' +
    'br>Quick</nobr> justification,</em></strong> <b>it reportlab an 3.' +
    '14 reportlab</b> '#226#130#172'5 justification, splitting splittin' +
    'g '#10'}'#10'}'#10'p|fontSize=10;leading=12.0;autoLeading=off||par' +
    'agraph it dog. Quick it an ';
    Sum: '192f88e94da2f1e71e84669b19a58b97'),
    (Name: 'table26'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||Typography&alpha;&nbsp;&#65;&#x42;&nosuch; dog. lazy table l' +
    'etters splitting jumps reportlab '#10'table|2|3|60|auto 20|splitIn' +
    'Row=20;hAlign=RIGHT;spaceBefore=7'#10'o|GRID|0,0,-1,-1|0.5|black|1' +
    '||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|LINEBELOW|1,0,2,0|0|#33' +
    '6699|-1|3|0|1|'#10'o|BACKGROUND|0,0,-1,-1|#336699'#10'o|FONT|0,0,2' +
    ',1|Helvetica-Bold'#10'o|ALIGN|0,0,-1,-1|LEFT'#10'o|GRID|0,0,2,1|0.' +
    '5|None|2||1|2|'#10'o|GRID|0,0,-1,-1|1|None|-1|3|1|3|'#10'o|ALIGN|0' +
    ',1,0,1|RIGHT'#10'f|0|0'#10'p|fontSize=10;leading=12.0||<sub rise="' +
    '3" size="70%">&lt;tag&gt; internationalisation caf'#195#169' lines' +
    ' document</sub> splitting brown na'#195#175've jumps '#226#130#172 +
    '5 caf'#195#169' justification, '#10'p|fontSize=10;leading=12.0;rig' +
    'htIndent=10||and 3.14'#10'}'#10'c|0|1|a~b~c~d'#10'f|1|0'#10'p|font' +
    'Size=12;leading=14.399999999999999||lazy no'#194#160'break na'#195 +
    #175've an splitting caf'#195#169' in splitting '#10'}'#10'f|1|1'#10 +
    'p|fontSize=8;leading=9.6||<sub rise="3" size="70%"><a href="pdf:ot' +
    'her.pdf" color="green">and Typography a</a> fox</sub><font face="C' +
    'ourier">no'#194#160'break fox letters internationalisation the rep' +
    'ortlab splitting</font>'#10'}'#10'c|1|2|dog. Typography'#10'}'#10'p' +
    '|fontSize=8;leading=9.6||<para align="right" fg="blue" size="9" li' +
    'ndent="+5">internationalisation xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxx un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble un'#194#173'be'#194#173'liev'#194#173'able the</para>';
    Sum: 'dd138ff2d65b9dd3f78f4f0a27753000'),
    (Name: 'table27'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|25|2|* 50|auto|repeatRows=1;hA' +
    'lign=RIGHT;shadow=5 -5 grey white 4;longTableOptimize=0'#10'o|GRID' +
    '|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BOX|0,6,1,22|3|None|1|3|-1|1|'#10 +
    'o|TEXTCOLOR|1,7,1,8|red'#10'o|BOX|0,9,0,18|1|rgb(10,200,30)|2|4 2|' +
    '1|1|'#10'o|INNERGRID|1,si,1,si|0.5|None|1|3|1|2|'#10'o|LINEBELOW|0' +
    ',0,-1,-1|3|red|1||2|2|2.5'#10'o|FONT|0,1,0,1|Helvetica-Bold'#10'o|' +
    'LINEAFTER|1,9,1,24|1|#336699|1||0|1|'#10'c|0|0|42.9'#10'c|0|1|17.9' +
    #10'c|1|0|a~b~c~d'#10'c|1|1|3.14 and~splitting'#10'f|2|0'#10'table|' +
    '2|2|auto|auto|repeatRows=1'#10'o|HREF|0,1,1,1|https://example.com/' +
    't'#10'o|LINEABOVE|0,0,-1,-1|0.5|blue|2||-1|2|'#10'o|BACKGROUND|0,0' +
    ',1,0|rgb(10,200,30)'#10'o|ALIGN|0,0,0,0|LEFT'#10'o|VALIGN|1,0,1,0|' +
    'TOP'#10'o|SPAN|0,1,-1,1'#10'c|0|0|to jumps'#10'f|1|0'#10'p|fontSiz' +
    'e=10;leading=12.0;fontName=Courier;rightIndent=10;spaceBefore=5;au' +
    'toLeading=off;textColor=navy;allowOrphans=1;justifyLastLine=3||<pa' +
    'ra align="right" fg="blue" size="9" lindent="+5">Typography fox in' +
    'ternationalisation is Quick internationalisation lazy &lt;tag&gt; ' +
    'letters na'#195#175've in over</para>'#10'}'#10'c|1|1|paragraph in' +
    '~a'#10'}'#10'}'#10'c|2|1|'#226#130#172'5 Typography~and'#10'c|3|0|' +
    'a~b~c~d'#10'f|3|1'#10'p|fontSize=10;leading=12.0;borderColor=#3366' +
    '99;borderWidth=1.5;allowWidows=0||a &lt;tag&gt; lazy table Quick '#226 +
    #130#172'5 paper na'#195#175've dog. '#226#130#172'5 an internation' +
    'alisation a page internationalisation brown paper in a Quick &amp;' +
    ' brown Quick to caf'#195#169#10'indent|10|5'#10'}'#10'f|4|0'#10'p|' +
    'fontSize=8;leading=9.6;fontName=Helvetica-Bold||<bullet color="red' +
    '" indent="3">a<b>b</b></bullet>lazy paper in brown 3.14 splitting ' +
    'reportlab in and paper is &lt;tag&gt; paragraph dog. fox justifica' +
    'tion, &amp; brown splitting Quick the Quick is splitting dog.'#10'}' +
    #10'c|4|1|splitting an~the'#10'c|5|1|x'#10'f|6|1'#10'table|2|2|auto' +
    '|auto|repeatRows=2'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BA' +
    'CKGROUND|0,1,0,1|blue'#10'o|SPAN|0,1,-1,1'#10'c|0|0|splitting'#10'c' +
    '|0|1|a Typography~Quick'#10'c|1|0|x'#10'c|1|1|3.14 no'#194#160'bre' +
    'ak~an'#10'}'#10'p|fontSize=12;leading=14.399999999999999;spaceBefo' +
    're=5||to dog. paragraph and it is document page Typography to fox ' +
    'brown WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW Typography fox of table un' +
    #194#173'be'#194#173'liev'#194#173'able in table to document letter' +
    's splitting fox in'#10'}'#10'f|7|0'#10'p|fontSize=10;leading=12.0|' +
    '|<nobr>reportlab brown</nobr> document caf'#195#169' letters brown' +
    ' of brown&alpha;&nbsp;&#65;&#x42;&nosuch; <u>a no'#194#160'break c' +
    'af'#195#169' in brown it lines letters</u><font color="blue" size=' +
    '"+3">jumps jumps to dog. table</font><link href="#here" underline=' +
    '"1" ucolor="red">in &amp; lazy un'#194#173'be'#194#173'liev'#194#173 +
    'able</link> '#10'}'#10'c|7|1|reportlab lazy~the'#10'f|8|0'#10'p|fo' +
    'ntSize=10;leading=12.0||paragraph to a page '#10'}'#10'c|8|1|92.2'#10 +
    'c|9|0|lazy justification,'#10'c|9|1|79.7'#10'f|10|0'#10'p|fontSize' +
    '=12;leading=14.399999999999999;justifyBreaks=1||dog. na'#195#175'v' +
    'e page brown the document document 3.14 paper over paper words fox' +
    ' page over no'#194#160'break the document '#226#130#172'5 xxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx '#226#130#172 +
    '5 brown na'#195#175've a document &lt;tag&gt;'#10'}'#10'f|11|0'#10 +
    'img|300|200|percentage|CENTER'#10'p|fontSize=15;leading=18.0;fontN' +
    'ame=Times-Roman||na'#195#175've Typography 3.14 lazy na'#195#175'v' +
    'e page<a name="here"/><u>caf'#195#169' Quick is &lt;tag&gt; and hy' +
    #194#173'phen'#194#173'ation</u> '#10'}'#10'c|11|1|page Quick~is'#10 +
    'c|12|0|internationalisation jumps~over'#10'c|13|0|x'#10'c|14|0|a~b' +
    '~c~d'#10'c|14|1|3.14'#10'c|15|0|Quick '#226#130#172'5~and'#10'f|15' +
    '|1'#10'p|fontSize=15;leading=18.0;bulletIndent=4;bulletAnchor=star' +
    't;leftIndent=20|'#226#128#162'|it internationalisation'#10'p|fontS' +
    'ize=8;leading=9.6||<link href="#here" underline="1" ucolor="#33669' +
    '9"><i>jumps jumps and an</i> justification,</link> '#10'p|fontSize' +
    '=10;leading=12.0||fox '#226#130#172'5 paper to paper the Quick pag' +
    'e words words it '#10'}'#10'c|16|0|50.5'#10'c|16|1|a~b~c~d'#10'c|1' +
    '7|0|is'#10'c|17|1|jumps &'#10'c|18|0|x'#10'f|18|1'#10'p|fontSize=1' +
    '2;leading=14.399999999999999||<para align="right" fg="blue" size="' +
    '9" lindent="+5">splitting reportlab splitting Typography un'#194#173 +
    'be'#194#173'liev'#194#173'able of the paragraph </para>'#10'}'#10'c' +
    '|19|0|paragraph an~words'#10'f|19|1'#10'p|fontSize=10;leading=12.0' +
    '||paper lazy Typography lines lines Quick over caf'#195#169' page ' +
    'un'#194#173'be'#194#173'liev'#194#173'able document an &amp; jumps' +
    ' fox lines brown fox to brown table 3.14 caf'#195#169' in table'#10 +
    '}'#10'c|20|0|x'#10'f|20|1'#10'p|fontSize=8;leading=9.6||document l' +
    'etters a and un'#194#173'be'#194#173'liev'#194#173'able internatio' +
    'nalisation internationalisation Typography'#10'}'#10'f|21|0'#10'p|' +
    'fontSize=15;leading=18.0;allowWidows=0||it &amp; WWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWW'#10'}'#10'f|21|1'#10'indent|10|5'#10'}'#10'c|22|0' +
    '|7.7'#10'f|22|1'#10'p|fontSize=12;leading=14.399999999999999||no'#194 +
    #160'break words of &lt;tag&gt; of xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxx caf'#195#169' na'#195#175've of table' +
    ' document is words lines Typography the words document over report' +
    'lab 3.14 to it the '#226#130#172'5 justification,'#10'}'#10'c|23|0' +
    '|14.1'#10'c|23|1|x'#10'c|24|0|x'#10'c|24|1|words justification,'#10 +
    '}';
    Sum: 'error: LayoutError'),
    (Name: 'table28'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|1|1|*|auto|splitInRow=1;spaceB' +
    'efore=7;spaceAfter=9'#10'o|GRID|0,0,0,0|0.5|blue|1|3|2|3|2.5'#10'o' +
    '|LINEBEFORE|0,sf,0,sf|0.5|None|0|3|2|3|1'#10'o|RIGHTPADDING|0,0,-1' +
    ',-1|0'#10'o|BACKGROUND|0,0,0,-1|navy'#10'o|HREF|0,0,-1,-1|https://' +
    'example.com/t'#10'f|0|0'#10'p|fontSize=15;leading=18.0;bulletInden' +
    't=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|letters &lt;tag&' +
    'gt; hy'#194#173'phen'#194#173'ation internationalisation Typograph' +
    'yletters &lt;tag&gt; na'#195#175've paragraph an'#10'p|fontSize=10' +
    ';leading=12.0||fox &amp;'#10'}'#10'}';
    Sum: 'a054afee799005cfb815ced035ffa0bc'),
    (Name: 'table30'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|9|1|auto|auto|repeatRows=0 2;s' +
    'paceAfter=9'#10'o|GRID|0,5,0,7|0.25|None|1||2|3|'#10'o|BACKGROUND|' +
    '0,0,-1,-1|HORIZONTAL rgb(10,200,30) green navy'#10'c|0|0|57.7'#10'f' +
    '|1|0'#10'p|fontSize=12;leading=14.399999999999999;alignment=center' +
    ';fontName=Helvetica||Typography<unichar code="0x20ac"/> &amp; para' +
    'graph '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173'able <' +
    'u color="green" width="0.1*F" offset="-0.2*f" kind="double" gap="1' +
    '"><i>brown &lt;tag&gt; lazy</i> &amp;</u> <span backColor="red">3.' +
    '14 a</span> splitting to dog. it na'#195#175've justification,<a n' +
    'ame="here"/> <strike>&lt;tag&gt;</strike>Typography Typography na'#195 +
    #175've hy'#194#173'phen'#194#173'ation page in '#226#130#172'5 Typ' +
    'ographyan caf'#195#169' splitting reportlab Quick in page the lazy' +
    ' 3.14'#10'}'#10'c|2|0|words words~an'#10'c|3|0|x'#10'f|4|0'#10'p|f' +
    'ontSize=15;leading=18.0;alignment=left||jumps Quick an paper it '#226 +
    #130#172'5 '#226#130#172'5 &lt;tag&gt; '#10'p|fontSize=12;leading=1' +
    '4.399999999999999;firstLineIndent=-8;endDots= .||justification, pa' +
    'ge paragraph no'#194#160'break internationalisation table Typograp' +
    'hy no'#194#160'break an of jumps an justification, jumps reportlab' +
    ' to page an dog. internationalisation un'#194#173'be'#194#173'liev' +
    #194#173'able internationalisation table Quick dog.'#10'}'#10'f|5|0' +
    #10'p|fontSize=10;leading=12.0;spaceBefore=12;borderColor=red;borde' +
    'rWidth=1;borderRadius=3;textTransform=none||Quick abcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghij justification, document &lt;tag&gt;'#10'p|fontSize=10;lea' +
    'ding=12.0||page internationalisation lazy and lazy brown letters w' +
    'ords'#10'p|fontSize=10;leading=12.0;rightIndent=15||no'#194#160'br' +
    'eak &lt;tag&gt; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxx'#10'}'#10'c|8|0|0.9'#10'}';
    Sum: '9bbd6d34cf63fb7c21bc57893b79e517'),
    (Name: 'table31'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|25|4|60|auto|cornerRadii=8 8 8' +
    ' 8;spaceAfter=9'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|ROWBA' +
    'CKGROUNDS|0,0,-1,-1|red green #336699'#10'o|OUTLINE|0,0,-1,-1|0.5|' +
    '#336699|1||-1|1|2.5'#10'o|LINEABOVE|0,0,-1,-1|0.25|#336699|-1||1|1' +
    '|'#10'c|0|0|97.7'#10'c|0|1|46.9'#10'c|0|2|&lt;tag&gt; jumps~caf'#195 +
    #169#10'f|1|0'#10'p|fontSize=10;leading=12.0;endDots=.;justifyLastL' +
    'ine=3||<para align="right" fg="blue" size="9" lindent="+5">interna' +
    'tionalisation internationalisation abcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij</para>' +
    #10'}'#10'f|1|2'#10'p|fontSize=15;leading=18.0;splitLongWords=0||<i' +
    '>&lt;tag&gt; brown internationalisation dog. lines jumps it intern' +
    'ationalisation</i> '#10'}'#10'c|1|3|x'#10'c|2|1|a~b~c~d'#10'f|2|2'#10 +
    'p|fontSize=10;leading=12.0;spaceBefore=12;bulletIndent=4;bulletAnc' +
    'hor=numeric;leftIndent=20|-|over lazy &lt;tag&gt; justification, j' +
    'umps to justification, '#10'p|fontSize=10;leading=12.0;alignment=l' +
    'eft;splitLongWords=0||lazy brown WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    #10'}'#10'f|2|3'#10'p|fontSize=10;leading=12.0||fox lines '#10'}'#10 +
    'c|3|1|letters caf'#195#169'~is'#10'c|3|3|a~b~c~d'#10'c|4|0|x'#10'c' +
    '|4|1|a~b~c~d'#10'f|5|1'#10'sp|0|12'#10'}'#10'c|5|2|lazy of'#10'c|5' +
    '|3|the lines~Quick'#10'c|6|0|na'#195#175've an~page'#10'f|6|1'#10'p' +
    '|fontSize=15;leading=18.0;alignment=right||'#226#130#172'5 interna' +
    'tionalisation paper '#226#130#172'5 letters reportlab lazy caf'#195 +
    #169' no'#194#160'break the is document '#226#130#172'5 &amp; jumps' +
    ' '#226#130#172'5 paper &lt;tag&gt; &lt;tag&gt; to hy'#194#173'phen' +
    #194#173'ation lazy document over brown'#10'p|fontSize=10;leading=1' +
    '2.0;spaceBefore=5||<font face="Courier">and lazy</font>'#10'pre|fo' +
    'ntSize=15;leading=18.0;autoLeading=min|line 0~  line 1~    line 2~' +
    '      line 3~        line 4~          line 5'#10'}'#10'c|6|2|repor' +
    'tlab fox'#10'f|6|3'#10'p|fontSize=12;leading=14.399999999999999;al' +
    'ignment=justify||dog. document no'#194#160'break paper &amp; lines' +
    ' un'#194#173'be'#194#173'liev'#194#173'able document international' +
    'isation &lt;tag&gt; the over justification, a it<img src="pygold.p' +
    'ng" width="9" height="7"/> na'#195#175've <i>3.14 over no'#194#160 +
    'break document over the</i> a lines dog. a to no'#194#160'break do' +
    'g. reportlab<seq/> '#10'}'#10'c|7|0|55.3'#10'c|7|1|x'#10'c|7|2|22.' +
    '3'#10'f|7|3'#10'p|fontSize=10;leading=12.0||page no'#194#160'break' +
    ' words reportlab hy'#194#173'phen'#194#173'ation in '#226#130#172'5' +
    ' reportlab to 3.14 splitting un'#194#173'be'#194#173'liev'#194#173 +
    'able brown '#226#130#172'5 3.14 splitting &amp; un'#194#173'be'#194 +
    #173'liev'#194#173'able Quick fox abcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij hy'#194#173 +
    'phen'#194#173'ation lazy fox justification, to'#10'}'#10'c|8|0|36.' +
    '4'#10'c|8|1|17.0'#10'c|8|3|is the~an'#10'c|9|0|a~b~c~d'#10'c|9|1|x' +
    #10'c|9|2|x'#10'f|9|3'#10'p|fontSize=15;leading=18.0||paragraph the' +
    #10'}'#10'c|10|0|jumps letters~internationalisation'#10'f|10|1'#10'p' +
    '|fontSize=10;leading=12.0;spaceAfter=6;bulletIndent=4;bulletAnchor' +
    '=start;leftIndent=20|12.5|<strike><b>un'#194#173'be'#194#173'liev'#194 +
    #173'able</b> an</strike> brown lazy&alpha;&nbsp;&#65;&#x42;&nosuch' +
    '; <nobr>Quick words internationalisation the</nobr> &amp; it '#226 +
    #130#172'5 lines splitting to dog. internationalisationletters na'#195 +
    #175've page dog. no'#194#160'break na'#195#175've inlines<greek>ab' +
    'c</greek> <link href="#here" underline="1" ucolor="#336699">dog. l' +
    'ines</link> '#10'}'#10'f|10|2'#10'p|fontSize=15;leading=18.0;space' +
    'Before=5;borderColor=red;borderWidth=1;borderRadius=3||brown Quick' +
    ' table jumps dog. is a the justification, the in an lines a is 3.1' +
    '4 of it brown paragraph brown &amp; page &lt;tag&gt; lines'#10'p|f' +
    'ontSize=15;leading=18.0;bulletIndent=4;bulletAnchor=end;leftIndent' +
    '=20|-|<font color="red" size="7">a</font> <link href="#here" under' +
    'line="1" ucolor="rgb(10,200,30)">brown an dog. table</link> '#10'}' +
    #10'c|10|3|x'#10'f|11|0'#10'p|fontSize=10;leading=12.0;textTransfor' +
    'm=lowercase||<bullet color="red" indent="3">a<b>b</b></bullet>tabl' +
    'e words is table of '#226#130#172'5 no'#194#160'break dog. over na' +
    #195#175've justification, paragraph is lines brown it dog. brown i' +
    's the paragraph document Typography and na'#195#175've'#10'p|fontS' +
    'ize=12;leading=14.399999999999999||foxfox &amp; a '#226#130#172'5 ' +
    'in <font face="Courier">words jumps an internationalisation</font>' +
    ' <i>internationalisation letters '#226#130#172'5 '#226#130#172'5</' +
    'i><font color="rgb(10,200,30)" size="7">is internationalisation</f' +
    'ont> <font face="Helvetica-Bold">and</font> <super><link href="#he' +
    're" underline="1" ucolor="blue">paragraph un'#194#173'be'#194#173'l' +
    'iev'#194#173'able reportlab hy'#194#173'phen'#194#173'ation Typogr' +
    'aphy internationalisation</link> the</super><b>na'#195#175've tabl' +
    'e</b> '#10'}'#10'c|11|1|the'#10'c|11|2|a~b~c~d'#10'c|11|3|words 3.' +
    '14~dog.'#10'f|12|0'#10'p|fontSize=10;leading=12.0||the<b><b>na'#195 +
    #175've un'#194#173'be'#194#173'liev'#194#173'able letters</b> word' +
    's</b><i>jumps un'#194#173'be'#194#173'liev'#194#173'able reportlab' +
    ' dog. of in</i>'#10'}'#10'c|12|1|x'#10'c|12|2|fox page~3.14'#10'c|' +
    '12|3|letters paragraph~brown'#10'c|13|0|Quick fox~&'#10'c|13|1|93.' +
    '4'#10'c|13|2|'#226#130#172'5 &lt;tag&gt;'#10'c|13|3|x'#10'c|14|0|p' +
    'age caf'#195#169#10'c|14|1|x'#10'f|14|2'#10'indent|10|5'#10'p|font' +
    'Size=8;leading=9.6||<b>Typography over</b> <b>jumps caf'#195#169' ' +
    'the</b><super>letters 3.14 and &lt;tag&gt; it the the</super> '#10 +
    'p|fontSize=8;leading=9.6;spaceAfter=9;allowOrphans=1||na'#195#175'v' +
    'e letters'#10'}'#10'c|14|3|the splitting'#10'f|15|0'#10'p|fontSize' +
    '=10;leading=12.0;allowOrphans=1||<bullet color="red" indent="3">a<' +
    'b>b</b></bullet>of the'#10'}'#10'c|15|1|a~b~c~d'#10'c|15|2|a~b~c~d' +
    #10'f|15|3'#10'p|fontSize=12;leading=14.399999999999999||over a<seq' +
    ' id="x"/> '#10'}'#10'c|16|0|3.14'#10'c|16|1|94.6'#10'c|16|2|98.7'#10 +
    'c|16|3|38.6'#10'c|17|0|13.5'#10'c|17|1|a~b~c~d'#10'c|17|2|a~b~c~d'#10 +
    'c|17|3|3.14 fox'#10'c|18|1|letters na'#195#175've'#10'f|18|2'#10'p' +
    '|fontSize=10;leading=12.0||jumps document lines reportlab letters ' +
    '&lt;tag&gt; dog. letters splitting WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WW the dog. an no'#194#160'break fox Typography over &amp; paragra' +
    'ph document table splitting justification, na'#195#175've paragrap' +
    'h un'#194#173'be'#194#173'liev'#194#173'able'#10'}'#10'f|18|3'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=center;justifyLa' +
    'stLine=3||an brown '#10'}'#10'c|19|0|49.7'#10'f|19|1'#10'sp|0|5'#10 +
    'p|fontSize=8;leading=9.6||table &amp; letters and justification, a' +
    'nd it un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194 +
    #173'ation abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghij table '#226#130#172'5 lazy spli' +
    'tting and Quick in a Quick un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble un'#194#173'be'#194#173'liev'#194#173'able in a no'#194#160'br' +
    'eak is of'#10'list|bulletType=a;leftIndent=25;bulletColor=green;bu' +
    'lletFormat=%s.;bulletDir=rtl;rightIndent=20'#10'item||'#10'p|fontS' +
    'ize=15;leading=18.0;splitLongWords=0;underlineColor=rgb(10,200,30)' +
    ';strikeColor=red||<para align="right" fg="blue" size="9" lindent="' +
    '+5">justification, is paragraph table 3.14 caf'#195#169'</para>'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=center;spaceAft' +
    'er=9;underlineWidth=0.05*F||lazy document brown a brown 3.14 3.14 ' +
    'the brown is '#10'p|fontSize=10;leading=12.0;fontName=Times-Roman;' +
    'leftIndent=10;firstLineIndent=-8;spaceAfter=9;bulletIndent=0;bulle' +
    'tAnchor=start;leftIndent=20|'#226#128#162'|&lt;tag&gt; table un'#194 +
    #173'be'#194#173'liev'#194#173'able<u>&amp; lines</u> <super><font ' +
    'color="red" size="0.2in">Quick lazy</font> of</super> '#10'}'#10'}' +
    #10'}'#10'c|19|2|x'#10'c|19|3|69.7'#10'c|20|0|a~b~c~d'#10'c|20|2|a~' +
    'b~c~d'#10'f|20|3'#10'p|fontSize=10;leading=12.0;textTransform=lowe' +
    'rcase||<para align="right" fg="blue" size="9" lindent="+5">lines '#226 +
    #130#172'5 un'#194#173'be'#194#173'liev'#194#173'able table is na'#195 +
    #175've internationalisation &amp; justification, to lines letters ' +
    'hy'#194#173'phen'#194#173'ation paragraph hy'#194#173'phen'#194#173 +
    'ation jumps in 3.14 &amp; words internationalisation to letters a ' +
    'un'#194#173'be'#194#173'liev'#194#173'able</para>'#10'}'#10'c|21|0' +
    '|x'#10'c|21|1|jumps internationalisation~na'#195#175've'#10'c|21|2' +
    '|&'#10'f|21|3'#10'p|fontSize=12;leading=14.399999999999999||of tab' +
    'le<img src="pygold.png" width="20" height="15" valign="3"/> '#10'p' +
    '|fontSize=15;leading=18.0;justifyLastLine=3||splitting it page of ' +
    'a brown lazy paragraph<super><nobr>it an document splitting</nobr>' +
    ' dog.</super> dog. na'#195#175've na'#195#175've no'#194#160'break' +
    '<br/> lines no'#194#160'break dog. dog. an caf'#195#169' <sub rise' +
    '="3" size="70%">lazy the lazy it a</sub> '#10'}'#10'f|22|0'#10'p|f' +
    'ontSize=15;leading=18.0||document reportlab &lt;tag&gt;<img src="p' +
    'ygold.png" width="20" height="15" valign="bottom"/> <u color="navy' +
    '" width="0.1*F" offset="-0.2*f" kind="double" gap="1">the reportla' +
    'b the and hy'#194#173'phen'#194#173'ation</u>'#10'p|fontSize=10;le' +
    'ading=12.0;spaceAfter=6||jumps to words Typography Quick na'#195#175 +
    've abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghij is letters'#10'p|fontSize=15;leading=1' +
    '8.0;spaceBefore=12||over dog. over page table a jumps lazy lazy do' +
    'g. un'#194#173'be'#194#173'liev'#194#173'able words no'#194#160'br' +
    'eak brown &lt;tag&gt; lines un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble and over paragraph no'#194#160'break a is to an'#10'}'#10'c|22' +
    '|1|32.5'#10'c|22|2|95.1'#10'c|22|3|splitting Quick'#10'c|23|0|repo' +
    'rtlab'#10'f|23|1'#10'p|fontSize=8;leading=9.6;fontName=Courier||'#226 +
    #130#172'5 a &amp; caf'#195#169' it is over dog. &amp; paragraph li' +
    'nes na'#195#175've of paper na'#195#175've un'#194#173'be'#194#173 +
    'liev'#194#173'able brown reportlab fox lazy of an is 3.14 lazy'#10 +
    '}'#10'c|23|2|it a'#10'c|23|3|a~b~c~d'#10'c|24|0|and to'#10'c|24|1|' +
    'a~b~c~d'#10'c|24|2|a~b~c~d'#10'c|24|3|x'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table32'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||of no'#194 +
    #160'break paperto caf'#195#169' over justification, in paragraph '#226 +
    #130#172'5 the of words <u color="green" width="0.1*F" offset="-0.2' +
    '*f" kind="double" gap="1">na'#195#175've letters lines jumps an fo' +
    'x</u> brown lines is caf'#195#169' is of '#226#130#172'5 Typograph' +
    'y the a hy'#194#173'phen'#194#173'ation brown the<sub rise="3" siz' +
    'e="70%">paper page over</sub> <span backColor="navy"><font color="' +
    '#336699" size="-2">document brown it words paper a fox</font> dog.' +
    '</span> '#10'table|2|3|auto|auto|'#10'o|GRID|0,0,-1,-1|0.5|black|1' +
    '||1|1|'#10'o|OUTLINE|1,0,2,1|0.25|red|2|3|2|1|2.5'#10'o|FONT|2,1,2' +
    ',1|Courier|8'#10'o|HREF|2,0,2,1|https://example.com/t'#10'o|FONT|0' +
    ',0,-1,-1|Courier|8'#10'o|SPAN|1,1,1,1'#10'f|0|0'#10'indent|10|5'#10 +
    'p|fontSize=12;leading=14.399999999999999;spaceBefore=12;allowOrpha' +
    'ns=1||<bullet color="red" indent="3">a<b>b</b></bullet>an to &amp;' +
    ' table na'#195#175've lazy brown the Quick caf'#195#169' 3.14 fox ' +
    'and the un'#194#173'be'#194#173'liev'#194#173'able internationalis' +
    'ation no'#194#160'break hy'#194#173'phen'#194#173'ation over is an' +
    ' letters 3.14 reportlab to'#10'p|fontSize=15;leading=18.0;spaceShr' +
    'inkage=0;strikeWidth=1;strikeOffset=2;strikeGap=2||over internatio' +
    'nalisation table 3.14 na'#195#175've it of brown'#10'}'#10'c|0|1|f' +
    'ox brown~in'#10'f|0|2'#10'indent|10|5'#10'p|fontSize=10;leading=12' +
    '.0;alignment=left;rightIndent=10;firstLineIndent=12;autoLeading=of' +
    'f||in'#10'}'#10'f|1|1'#10'p|fontSize=10;leading=12.0||<strike>hy'#194 +
    #173'phen'#194#173'ation reportlab it letters of</strike> &amp; doc' +
    'ument in is over hy'#194#173'phen'#194#173'ation reportlab words 3' +
    '.14 page<img src="pygold.png" width="20" height="15" valign="middl' +
    'e"/> caf'#195#169' <i><nobr>un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble to</nobr> letters</i> <link href="#here" underline="1" ucolor=' +
    '"#336699"><font color="blue" size="+3">words dog. an</font> Quick<' +
    '/link><link href="#here" underline="1" ucolor="rgb(10,200,30)"><st' +
    'rong><em>letters internationalisation brown &lt;tag&gt;</em></stro' +
    'ng> over</link> '#10'}'#10'c|1|2|&'#10'}';
    Sum: 'ecd3abd022b9079233b5d4f9a75b7ea7'),
    (Name: 'table33'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;bulletInd' +
    'ent=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|an table brown' +
    ' &lt;tag&gt; page page reportlab<img src="pygold.png" width="20" h' +
    'eight="15" valign="sub"/> <b><strong><em>na'#195#175've fox to</em' +
    '></strong> fox</b> an un'#194#173'be'#194#173'liev'#194#173'able d' +
    'ocument jumps linesdocument no'#194#160'break 3.14 justification, ' +
    'na'#195#175've internationalisation page is na'#195#175've words f' +
    'ox &amp; na'#195#175've document table na'#195#175've '#226#130#172 +
    '5 page table and<unichar code="0x20ac"/> <nobr><sub rise="3" size=' +
    '"70%">document reportlab is words fox paper un'#194#173'be'#194#173 +
    'liev'#194#173'able</sub> it</nobr> '#10'table|3|1|auto|auto|repeat' +
    'Rows=1;hAlign=RIGHT'#10'o|LINEABOVE|0,0,0,1|3|None|1|3|1|1|2.5'#10 +
    'o|GRID|0,0,-1,-1|0|rgb(10,200,30)|2||1|3|1'#10'o|GRID|0,0,-1,-1|1|' +
    'green|1|3|0|2|'#10'o|TOPPADDING|0,1,0,2|8'#10'o|LINEAFTER|0,0,-1,-' +
    '1|0.25|rgb(10,200,30)|0|4 2|0|1|'#10'o|LINEAFTER|0,-2,0,-1|0.25|No' +
    'ne|0||1|2|2.5'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|SPAN|0,1,-1,2'#10'c' +
    '|0|0|x'#10'c|1|0|table letters'#10'}'#10'p|fontSize=10;leading=12.' +
    '0;bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128#162'|' +
    '<i>letters of fox</i><b><super>paper &amp; it</super> letters</b> ';
    Sum: '2e13092e2e8ffd42d46b536a09fba2ee'),
    (Name: 'table34'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|3|50 auto 71.3|25|splitInRow' +
    '=20;longTableOptimize=0'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|LINEABOVE' +
    '|0,0,-1,-1|0.5|None|2||-1|1|'#10'o|SPAN|1,0,-1,1'#10'f|0|0'#10'p|f' +
    'ontSize=15;leading=18.0;leftIndent=25||caf'#195#169' &amp; lazy &l' +
    't;tag&gt; lazy <link href="#here" underline="1" ucolor="blue">in p' +
    'aragraph na'#195#175've</link>'#10'}'#10'c|0|1|a~b~c~d'#10'c|0|2|a' +
    '~b~c~d'#10'c|1|0|x'#10'f|1|1'#10'indent|10|5'#10'}'#10'c|1|2|no'#194 +
    #160'break over'#10'}'#10'p|fontSize=15;leading=18.0;leftIndent=25|' +
    '|<a href="pdf:other.pdf" color="navy">reportlab fox an over letter' +
    's</a> ';
    Sum: 'b4d2b972ac6dac8b83fa39f212794d2e'),
    (Name: 'table35'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|9|4|30% * * auto|25|'#10'o|GRI' +
    'D|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BACKGROUND|1,2,3,8|RADIALGRADI' +
    'ENT 0.5 0.5 0.7 width 0 white navy'#10'o|LINEABOVE|0,sf,1,sf|0|Non' +
    'e|1||0|3|'#10'o|ALIGN|0,0,-1,-1|RIGHT'#10'o|GRID|0,0,-1,-1|1|None|' +
    '1||-1|2|'#10'o|LINEBELOW|0,0,-1,-1|0.25|#336699|1||1|1|2.5'#10'o|V' +
    'ALIGN|0,0,-1,-1|MIDDLE'#10'o|FONT|0,3,1,4|Courier|8'#10'f|0|0'#10'p' +
    '|fontSize=10;leading=12.0||to '#226#130#172'5'#10'}'#10'c|0|1|a~b~' +
    'c~d'#10'c|0|2|a~b~c~d'#10'c|0|3|33.9'#10'c|1|0|internationalisatio' +
    'n na'#195#175've~'#226#130#172'5'#10'c|1|1|fox caf'#195#169#10'c|1' +
    '|2|&lt;tag&gt; &'#10'c|1|3|x'#10'f|2|0'#10'p|fontSize=15;leading=1' +
    '8.0;alignment=justify||&amp; '#226#130#172'5'#10'}'#10'f|2|1'#10'p' +
    '|fontSize=8;leading=9.6;alignment=center;borderPadding=2 5||&amp; ' +
    'justification,'#10'}'#10'f|2|2'#10'p|fontSize=15;leading=18.0;alig' +
    'nment=left||reportlab page the 3.14 reportlab reportlab Quick <nob' +
    'r>na'#195#175've na'#195#175've</nobr><u color="rgb(10,200,30)" wi' +
    'dth="0.1*F" offset="-0.2*f" kind="double" gap="1">page of &lt;tag&' +
    'gt; is to fox &lt;tag&gt; &amp;</u>reportlab table an words &lt;ta' +
    'g&gt; brown the of paragraph'#10'}'#10'c|2|3|words table~of'#10'c|' +
    '3|0|paper reportlab~Typography'#10'f|3|2'#10'p|fontSize=10;leading' +
    '=12.0;justifyLastLine=3||page page'#10'}'#10'c|3|3|brown Typograph' +
    'y~the'#10'c|4|0|an'#10'c|4|1|of'#10'c|4|2|the it~Quick'#10'c|4|3|h' +
    'y'#194#173'phen'#194#173'ation to'#10'c|5|0|a~b~c~d'#10'c|5|1|an w' +
    'ords'#10'c|5|2|x'#10'f|6|0'#10'p|fontSize=8;leading=9.6;bulletInde' +
    'nt=4;bulletAnchor=numeric;leftIndent=20|-|<i>justification, the an' +
    ' internationalisation</i>it lines '#226#130#172'5 table linesfox d' +
    'og. page is paper brown 3.14 &amp;<img src="pygold.png" width="9" ' +
    'height="7"/> <nobr>words</nobr> <span backColor="green">and Typogr' +
    'aphy na'#195#175've Quick justification, splitting brown document<' +
    '/span> '#10'}'#10'f|6|1'#10'sp|0|12'#10'}'#10'c|6|2|the'#10'c|6|3|' +
    'lazy document'#10'c|7|0|x'#10'c|7|1|53.9'#10'f|7|2'#10'p|fontSize=' +
    '10;leading=12.0||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW justification, ' +
    'lines'#10'}'#10'c|7|3|Quick is'#10'c|8|0|97.1'#10'c|8|1|x'#10'f|8|' +
    '2'#10'p|fontSize=8;leading=9.6;alignment=center;firstLineIndent=-8' +
    '||<b>paragraph document Quick of 3.14 hy'#194#173'phen'#194#173'at' +
    'ion splitting &lt;tag&gt;</b> '#10'}'#10'c|8|3|jumps'#10'}';
    Sum: '924fd63485086e4034114eda1532e8fe'),
    (Name: 'table36'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=0;bulletAnchor=numeric;leftIndent=20|-|hy'#194#173'phen'#194#173 +
    'ation lazy lines caf'#195#169#10'table|1|3|auto 30% auto|auto|repe' +
    'atRows=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|ALIGN|0,0,-1' +
    ',-1|CENTER'#10'o|INNERGRID|1,0,2,0|0|None|-1||2|2|2.5'#10'o|GRID|0' +
    ',0,-1,-1|0|rgb(10,200,30)|1|3|1|1|'#10'o|BOX|1,si,2,si|0.25|#33669' +
    '9|1|3|1|2|1'#10'o|ROWBACKGROUNDS|1,0,1,0|red green rgb(10,200,30)'#10 +
    'o|SPAN|0,0,-1,0'#10'c|0|0|77.1'#10'f|0|2'#10'p|fontSize=10;leading' +
    '=12.0;alignment=justify||3.14 it'#10'}'#10'}';
    Sum: '53b488a69585a2f9bc111e67a17c967d'),
    (Name: 'table37'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|1|4|auto 71.3 * 30%|auto|'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|LINEBEFORE|0,0,-1,-1|0.5|r' +
    'ed|1||1|1|'#10'o|BACKGROUND|0,0,-1,-1|LINEARGRADIENT 0.1 0.2 0.9 1' +
    ' 1 red #336699'#10'c|0|0|a~b~c~d'#10'c|0|2|23.5'#10'c|0|3|caf'#195 +
    #169' Quick~internationalisation'#10'}'#10'p|fontSize=12;leading=14' +
    '.399999999999999||<u color="red" width="0.1*F" offset="-0.2*f" kin' +
    'd="double" gap="1">to internationalisation caf'#195#169' is docume' +
    'nt of</u> ';
    Sum: 'b9421651cf600c7271daa1259adee391'),
    (Name: 'table38'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|5|4|auto 71.3 30% auto|auto 33' +
    '.3 20 auto 20|repeatRows=2;splitInRow=20'#10'o|VALIGN|0,0,-1,-1|MI' +
    'DDLE'#10'o|ALIGN|0,0,-1,-1|DECIMAL'#10'o|DESTINATION|3,si,3,si|her' +
    'e'#10'o|INNERGRID|0,0,2,3|0.25|rgb(10,200,30)|1||2|1|2.5'#10'o|ALI' +
    'GN|0,0,-1,-1|CENTER'#10'o|LINEAFTER|2,1,3,3|0.25|None|2|3|1|1|'#10 +
    'o|FONT|0,si,2,si|Courier|8'#10'o|TEXTCOLOR|0,0,-1,-1|blue'#10'o|SP' +
    'AN|0,3,0,4'#10'o|SPAN|3,3,-1,3'#10'o|SPAN|1,0,1,1'#10'c|0|0|a~b~c~' +
    'd'#10'c|0|1|& jumps~table'#10'c|0|2|justification, internationalis' +
    'ation~and'#10'c|0|3|3.7'#10'c|1|0|16.8'#10'c|1|1|& reportlab~to'#10 +
    'c|1|2|x'#10'c|1|3|x'#10'c|2|0|words'#10'c|2|1|paragraph brown~Typo' +
    'graphy'#10'f|2|2'#10'p|fontSize=15;leading=18.0;spaceBefore=12||of' +
    ' un'#194#173'be'#194#173'liev'#194#173'able &lt;tag&gt; WWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWW of the document an jumps'#10'}'#10'c|2|3|a' +
    '~b~c~d'#10'f|3|0'#10'p|fontSize=12;leading=14.399999999999999;auto' +
    'Leading=min;textTransform=none||na'#195#175've un'#194#173'be'#194 +
    #173'liev'#194#173'able justification, '#226#130#172'5 '#226#130#172 +
    '5 reportlab to un'#194#173'be'#194#173'liev'#194#173'able to fox &' +
    'amp; brown a a an over &amp; no'#194#160'break jumps an Typography' +
    ' hy'#194#173'phen'#194#173'ation justification, paper document'#10 +
    'p|fontSize=8;leading=9.6;autoLeading=max;allowOrphans=1;endDots= .' +
    ';splitLongWords=0||dog. internationalisation '#226#130#172'5 na'#195 +
    #175've Typography is document un'#194#173'be'#194#173'liev'#194#173 +
    'able'#10'}'#10'f|3|1'#10'p|fontSize=8;leading=9.6;leftIndent=10;un' +
    'derlineOffset=-0.3*L||<font face="Courier">&lt;tag&gt; jumps lines' +
    ' &amp; an page internationalisation letters</font> '#10'}'#10'c|3|' +
    '2|27.2'#10'c|3|3|x'#10'c|4|0|and na'#195#175've~lazy'#10'c|4|1|x'#10 +
    'f|4|2'#10'p|fontSize=15;leading=18.0;alignment=left;fontName=Times' +
    '-Roman;firstLineIndent=-8;borderColor=green;borderWidth=1.5;splitL' +
    'ongWords=0||justification, &amp; and in<unichar code="0x20ac"/> pa' +
    'ge jumps of a internationalisation of of <span backColor="red">a &' +
    'amp; of</span> page Typography pageparagraph page jumps un'#194#173 +
    'be'#194#173'liev'#194#173'able page areportlab document na'#195#175 +
    've paper '#10'}'#10'c|4|3|23.6'#10'}'#10'p|fontSize=10;leading=12.' +
    '0;spaceAfter=6||the an 3.14 fox';
    Sum: 'error: ValueError'),
    (Name: 'table39'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||Typograp' +
    'hy &amp; un'#194#173'be'#194#173'liev'#194#173'able Typography fox' +
    ' no'#194#160'break splitting table 3.14 of in and dog. document &a' +
    'mp; jumps Typography hy'#194#173'phen'#194#173'ation and paragraph' +
    ' un'#194#173'be'#194#173'liev'#194#173'able the to in reportlab Ty' +
    'pography '#226#130#172'5 justification, table justification, no'#194 +
    #160'break a internationalisation an splitting '#226#130#172'5 is T' +
    'ypography over Typography'#10'table|25|4|auto 30% auto auto|auto|c' +
    'ornerRadii=8 8 8 8'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BA' +
    'CKGROUND|0,0,-1,-1|HORIZONTAL green green navy'#10'o|DESTINATION|1' +
    ',3,1,8|here'#10'o|BACKGROUND|0,sf,2,sf|LINEARGRADIENT 0.1 0.2 0.9 ' +
    '1 1 red navy'#10'o|BACKGROUND|0,0,-1,-1|HORIZONTAL2 yellow rgb(10,' +
    '200,30)'#10'o|VALIGN|1,2,3,13|BOTTOM'#10'o|INNERGRID|2,9,2,14|0|No' +
    'ne|-1|3|-1|1|'#10'f|0|0'#10'p|fontSize=10;leading=12.0;allowWidows' +
    '=0||<font color="green" size="14">na'#195#175've is</font> <i>it f' +
    'ox brown</i> hy'#194#173'phen'#194#173'ation to document over na'#195 +
    #175've justification, '#226#130#172'5 '#10'anchor|spot'#10'p|fontS' +
    'ize=15;leading=18.0;allowOrphans=1||na'#195#175've over justificat' +
    'ion, brown '#226#130#172'5 table lines<a name="here"/> <span backC' +
    'olor="navy"><span backColor="red">justification, the document</spa' +
    'n> brown</span> <b><a href="document:here" color="#336699">dog. 3.' +
    '14</a> Quick</b> <font color="navy" size="-2"><i>a</i> internation' +
    'alisation</font> <i>reportlab no'#194#160'break letters letters in' +
    ' '#226#130#172'5</i> <font face="times"><i>internationalisation an' +
    ' Quick of brown</i> caf'#195#169'</font>document jumps 3.14 no'#194 +
    #160'break &amp; caf'#195#169' '#10'}'#10'c|0|1|x'#10'f|0|2'#10'p|f' +
    'ontSize=8;leading=9.6;firstLineIndent=12;underlineWidth=0.05*F||<s' +
    'trong><em><link href="#here" underline="1" ucolor="green">no'#194#160 +
    'break reportlab '#226#130#172'5 letters and page lines</link> page' +
    '</em></strong>document 3.14 table and caf'#195#169' and jumps repo' +
    'rtlab reportlab <link href="#here" underline="1" ucolor="#336699">' +
    '<nobr>Quick an un'#194#173'be'#194#173'liev'#194#173'able</nobr> b' +
    'rown</link> <strong><em>is jumps fox</em></strong> <b>brown jumps ' +
    'lines &amp; in</b>'#10'p|fontSize=12;leading=14.399999999999999;bu' +
    'lletIndent=4;bulletAnchor=end;leftIndent=20|-|words<font color="rg' +
    'b(10,200,30)" size="14"><font face="Courier">an</font> hy'#194#173 +
    'phen'#194#173'ation</font>reportlab<img src="pygold.png" width="20' +
    '" height="15" valign="super"/> &amp; and paper letters paper '#10'}' +
    #10'c|0|3|a~b~c~d'#10'f|1|0'#10'p|fontSize=8;leading=9.6;alignment=' +
    'justify;firstLineIndent=12;spaceBefore=5;spaceAfter=6;allowOrphans' +
    '=1;underlineOffset=-0.3*L||<strong><em>it na'#195#175've paragraph' +
    ' lazy justification, paragraph words page</em></strong>letters par' +
    'agraph<img src="pygold.png"/> '#226#130#172'5 &amp; '#226#130#172'5' +
    ' and and lazy splitting<img src="pygold.png" width="9" height="7"/' +
    '> <nobr>an dog.</nobr> <u>Typography lazy jumps and &amp; dog.</u>' +
    ' and Quick over 3.14 paragraph reportlab jumps to'#10'}'#10'f|1|1'#10 +
    'p|fontSize=8;leading=9.6||<link href="#here" underline="1" ucolor=' +
    '"navy">'#226#130#172'5 jumps '#226#130#172'5 '#226#130#172'5 inter' +
    'nationalisation na'#195#175've is the</link>'#10'indent|10|5'#10'}' +
    #10'c|1|2|table'#10'c|1|3|33.5'#10'c|2|0|a~b~c~d'#10'f|2|1'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999||Typography an and reportlab<' +
    'br/> '#10'p|fontSize=10;leading=12.0||<link href="#here" underline' +
    '="1" ucolor="#336699">dog. '#226#130#172'5 table an</link> <u colo' +
    'r="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">&lt;tag&gt; an Typography to</u> <u color="#336699" width="0.' +
    '1*F" offset="-0.2*f" kind="double" gap="1">a &amp; of table it fox' +
    ' jumps</u> <super><i>splitting</i> to</super> <sub rise="3" size="' +
    '70%">&lt;tag&gt; internationalisation and</sub><u>paper the fox pa' +
    'ragraph reportlab</u>words document un'#194#173'be'#194#173'liev'#194 +
    #173'able the '#10'table|2|2|auto|auto|hAlign=LEFT;spaceBefore=7'#10 +
    'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|RIGHTPADDING|1,-2,1,-1|0'#10 +
    'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|BACKGROUND|0,sl,1,sl|rgb(10,200,30' +
    ')'#10'o|FONT|0,0,-1,-1|Times-Roman|12|15'#10'o|LEADING|0,0,-1,-1|1' +
    '6'#10'o|FONTSIZE|0,1,1,-1|14'#10'o|VALIGN|0,0,1,1|TOP'#10'f|0|0'#10 +
    'p|fontSize=10;leading=12.0||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx over document lazy jumps splitting brown ju' +
    'mps lazy'#10'}'#10'c|0|1|a~b~c~d'#10'f|1|0'#10'p|fontSize=10;leadi' +
    'ng=12.0||<nobr>it no'#194#160'break to justification, words</nobr>' +
    ' page document internationalisation table the<b>splitting document' +
    ' dog. '#226#130#172'5 it 3.14 a</b><strike>&amp; it &lt;tag&gt; ov' +
    'er fox table it the</strike>'#10'}'#10'c|1|1|x'#10'}'#10'}'#10'f|2' +
    '|3'#10'p|fontSize=10;leading=12.0||internationalisation fox &amp; ' +
    'page page lazy no'#194#160'break Typography Typography lazy Quick ' +
    'internationalisation in is caf'#195#169' of over &lt;tag&gt; lette' +
    'rs lazy hy'#194#173'phen'#194#173'ation splitting in splitting wor' +
    'ds'#10'}'#10'f|3|0'#10'indent|10|5'#10'p|fontSize=10;leading=12.0;' +
    'alignment=center;spaceBefore=5||fox &lt;tag&gt; letters is page '#226 +
    #130#172'5 paper of splitting page a of &amp; fox reportlab of lett' +
    'ers Typography Quick paragraph reportlab paragraph brown of justif' +
    'ication, abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghij'#10'}'#10'c|3|1|62.8'#10'c|3|2|&' +
    ' splitting~and'#10'c|3|3|a~b~c~d'#10'c|4|0|x'#10'c|4|1|brown Quick' +
    #10'f|4|2'#10'table|2|2|auto|25|cornerRadii=5 10'#10'o|BACKGROUND|1' +
    ',1,1,-1|HORIZONTAL2 yellow blue'#10'o|VALIGN|0,1,0,1|MIDDLE'#10'o|' +
    'LINEABOVE|0,sf,1,sf|1|red|0|3|0|3|1'#10'o|BACKGROUND|0,0,-1,-1|HOR' +
    'IZONTAL2 yellow green'#10'o|LINEAFTER|0,0,-1,-1|3|None|0|3|1|1|'#10 +
    'f|0|0'#10'p|fontSize=12;leading=14.399999999999999||Typography xxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx over'#10 +
    '}'#10'f|0|1'#10'p|fontSize=10;leading=12.0;textColor=blue||hy'#194 +
    #173'phen'#194#173'ation 3.14 &amp; justification, words and intern' +
    'ationalisation no'#194#160'break splitting lines &lt;tag&gt; and i' +
    'n paper page hy'#194#173'phen'#194#173'ation paper a hy'#194#173'p' +
    'hen'#194#173'ation the no'#194#160'break over '#226#130#172'5 lett' +
    'ers internationalisation'#10'}'#10'f|1|0'#10'indent|10|5'#10'}'#10 +
    'c|1|1|x'#10'}'#10'}'#10'f|4|3'#10'pre|fontSize=15;leading=18.0|lin' +
    'e 0'#10'}'#10'c|5|0|'#226#130#172'5'#10'c|5|1|a~b~c~d'#10'f|5|2'#10 +
    'p|fontSize=10;leading=12.0||<font face="Helvetica-Bold">caf'#195#169 +
    ' of in lazy lines</font>brown hy'#194#173'phen'#194#173'ation tabl' +
    'e &amp; lazy lines table fox hy'#194#173'phen'#194#173'ation fox t' +
    'able &amp; a lazy &amp; <b><link href="#here" underline="1" ucolor' +
    '="#336699">3.14 paragraph lines the &lt;tag&gt; internationalisati' +
    'on</link> and</b> '#10'p|fontSize=10;leading=12.0;fontName=Helveti' +
    'ca;firstLineIndent=-8;backColor=green;endDots= .;strikeWidth=1;str' +
    'ikeOffset=2;strikeGap=2||to paper paper un'#194#173'be'#194#173'li' +
    'ev'#194#173'able &lt;tag&gt; and<unichar name="greek small letter ' +
    'alpha"/>'#10'pre|fontSize=10;leading=12.0;alignment=justify;firstL' +
    'ineIndent=12;spaceBefore=5;spaceAfter=9|line 0'#10'}'#10'c|5|3|73.' +
    '3'#10'f|6|0'#10'p|fontSize=8;leading=9.6;alignment=right||jumps le' +
    'tters the paragraph paper document the table &lt;tag&gt; paragraph' +
    ' lazy a justification, and lazy &amp; brown a dog. table table and' +
    ' an Typography justification,'#10'p|fontSize=8;leading=9.6;alignme' +
    'nt=justify||<bullet color="red" indent="3">a<b>b</b></bullet>lines' +
    ' it'#10'p|fontSize=15;leading=18.0;alignment=right;spaceBefore=5;s' +
    'paceAfter=6;textTransform=none;justifyLastLine=3||over justificati' +
    'on, Quick xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxx over'#10'}'#10'f|6|2'#10'anchor|spot'#10'p|fontSize=10;leadin' +
    'g=12.0;bulletIndent=4;bulletAnchor=end;leftIndent=20|12.5|'#226#130 +
    #172'5 to Typography '#226#130#172'5 reportlab paragraph splitting ' +
    'a it jumps un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'p' +
    'hen'#194#173'ation internationalisation na'#195#175've to in caf'#195 +
    #169' table reportlab it of in caf'#195#169' is hy'#194#173'phen'#194 +
    #173'ation'#10'indent|10|5'#10'}'#10'c|6|3|document no'#194#160'bre' +
    'ak~internationalisation'#10'f|7|0'#10'table|2|2|30% 71.3|25|repeat' +
    'Rows=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BOX|0,0,-1,-1|' +
    '1|red|0|4 2|-1|2|'#10'o|ALIGN|0,0,-1,-1|DECIMAL'#10'o|INNERGRID|0,' +
    '0,-1,-1|1|None|1|4 2|0|3|'#10'o|DESTINATION|0,0,1,-1|here'#10'o|FO' +
    'NTSIZE|0,0,-1,-1|14'#10'o|RIGHTPADDING|0,0,-1,-1|0'#10'o|LEFTPADDI' +
    'NG|0,0,-1,-1|2'#10'f|0|0'#10'p|fontSize=10;leading=12.0;textColor=' +
    'green||<nobr>&amp; letters dog. paper to lazy an</nobr><nobr>Quick' +
    '</nobr> '#10'}'#10'c|0|1|a~b~c~d'#10'c|1|0|a~b~c~d'#10'f|1|1'#10'i' +
    'ndent|10|5'#10'}'#10'}'#10'p|fontSize=10;leading=12.0;leftIndent=1' +
    '0||&lt;tag&gt; fox lazy the lines &amp; <b>words dog. caf'#195#169 +
    ' '#226#130#172'5</b> '#10'}'#10'c|7|1|46.0'#10'f|7|2'#10'p|fontSiz' +
    'e=15;leading=18.0||<para align="right" fg="blue" size="9" lindent=' +
    '"+5">lazy internationalisation</para>'#10'p|fontSize=15;leading=18' +
    '.0;alignment=left;spaceAfter=6;linkUnderline=1;bulletIndent=4;bull' +
    'etAnchor=middle;leftIndent=20|12.5|<u>&lt;tag&gt; na'#195#175've s' +
    'plitting jumps table document</u> page jumps Typography fox &lt;ta' +
    'g&gt; splitting it paragraph &amp; over table Typography<seq/> '#10 +
    'p|fontSize=10;leading=12.0||<para align="right" fg="blue" size="9"' +
    ' lindent="+5">&amp; an in '#226#130#172'5 reportlab it 3.14 caf'#195 +
    #169'</para>'#10'}'#10'f|7|3'#10'p|fontSize=12;leading=14.399999999' +
    '999999;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|abcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghij na'#195#175've paper'#10'}'#10'c|8|0|lazy 3.14'#10'c' +
    '|8|1|in'#10'c|8|2|x'#10'f|8|3'#10'p|fontSize=8;leading=9.6;spaceBe' +
    'fore=5;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|splitting' +
    ' lines page letters document dog. table <link href="#here" underli' +
    'ne="1" ucolor="green">a caf'#195#169' na'#195#175've splitting 3.1' +
    '4</link> <font color="#336699" size="-2"><strike>brown dog. justif' +
    'ication, brown na'#195#175've</strike> an</font><i><sub rise="3" s' +
    'ize="70%">paragraph</sub> the</i><font color="blue" size="7"><font' +
    ' color="rgb(10,200,30)" size="+3">internationalisation fox a table' +
    ' table internationalisation lazy</font> document</font> '#10'}'#10 +
    'c|9|0|it &lt;tag&gt;'#10'c|9|1|lazy'#10'c|9|2|an na'#195#175've'#10 +
    'c|9|3|a~b~c~d'#10'f|10|0'#10'p|fontSize=15;leading=18.0||WWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWW paragraph brown'#10'}'#10'c|10|2|4.4'#10'c' +
    '|10|3|a 3.14~splitting'#10'c|11|0|x'#10'c|11|1|x'#10'f|11|2'#10'p|' +
    'fontSize=12;leading=14.399999999999999;spaceBefore=5;backColor=gre' +
    'en;borderColor=red;borderWidth=1;borderRadius=3||<b>Typography lin' +
    'es &lt;tag&gt; caf'#195#169' is</b> internationalisation words &am' +
    'p; hy'#194#173'phen'#194#173'ation '#10'p|fontSize=8;leading=9.6;j' +
    'ustifyBreaks=1||un'#194#173'be'#194#173'liev'#194#173'able lazy sp' +
    'litting it over '#10'}'#10'f|11|3'#10'p|fontSize=15;leading=18.0;s' +
    'paceBefore=12||&amp; dog. caf'#195#169' in '#226#130#172'5 &lt;tag' +
    '&gt;<img src="pygold.png" width="9" height="7"/>justification, <i>' +
    'in a document the paragraph justification,</i>'#10'}'#10'c|12|0|x'#10 +
    'f|12|1'#10'p|fontSize=15;leading=18.0;fontName=Times-Roman;rightIn' +
    'dent=10;spaceBefore=12;spaceAfter=6;underlineOffset=-0.3*L;linkUnd' +
    'erline=1||justification, justification, '#226#130#172'5 brown it l' +
    'etters splitting na'#195#175've<onDraw name="dot" label="ab"/> no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation it jumps in over of it c' +
    'af'#195#169' &lt;tag&gt; fox a the document <font face="Helvetica-' +
    'Bold">no'#194#160'break is caf'#195#169' paper</font> Quick it jus' +
    'tification, <u><font color="navy" size="+3">letters paragraph pape' +
    'r and over hy'#194#173'phen'#194#173'ation</font> na'#195#175've</' +
    'u>'#10'pre|fontSize=10;leading=12.0;firstLineIndent=12|line 0~  li' +
    'ne 1~    line 2~      line 3~        line 4~          line 5~     ' +
    '       line 6'#10'p|fontSize=10;leading=12.0;underlineWidth=2||<fo' +
    'nt color="blue" size="7">na'#195#175've and splitting</font> un'#194 +
    #173'be'#194#173'liev'#194#173'able table and Quick Typography in<i' +
    'mg src="pygold.png"/> dog. justification, splitting jumps internat' +
    'ionalisation jumps reportlab brown<greek>abc</greek>jumps hy'#194#173 +
    'phen'#194#173'ation na'#195#175've Typography letters <strong><em>' +
    'table no'#194#160'break lazy lazy fox in paragraph reportlab</em><' +
    '/strong> '#10'}'#10'c|12|2|document'#10'c|12|3|83.3'#10'f|13|0'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=left;leftIndent' +
    '=10||words the lines table 3.14 '#10'}'#10'c|13|1|and page~hy'#194 +
    #173'phen'#194#173'ation'#10'f|13|2'#10'p|fontSize=15;leading=18.0|' +
    '|&amp; paragraph brown justification, of lines over<img src="pygol' +
    'd.png" width="9" height="7"/> <b>&amp; reportlab paragraph fox hy'#194 +
    #173'phen'#194#173'ation Typography over &amp;</b><strong><em>lines' +
    ' caf'#195#169' reportlab table in</em></strong> 3.14 justification' +
    ', hy'#194#173'phen'#194#173'ation table &lt;tag&gt; lines Quick'#10 +
    '}'#10'c|13|3|x'#10'c|14|0|of Typography'#10'f|14|1'#10'p|fontSize=' +
    '15;leading=18.0;firstLineIndent=12;allowWidows=0||a '#226#130#172'5' +
    ' splittinga <font color="#336699" size="+3"><u>fox paragraph page ' +
    'lines to &amp; dog.</u> an</font> <u>lines '#226#130#172'5 fox par' +
    'agraph table to dog. a</u> <sub rise="3" size="70%"><b>lines paper' +
    ' dog. justification, no'#194#160'break paper the letters</b> 3.14<' +
    '/sub>'#10'}'#10'f|14|2'#10'p|fontSize=10;leading=12.0;borderColor=' +
    'rgb(10,200,30);borderWidth=1.5||<u><u>over na'#195#175've is parag' +
    'raph lazy words splitting un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le</u> in</u> '#10'}'#10'c|14|3|53.6'#10'c|15|0|in Typography'#10'c' +
    '|15|1|3.14 justification,~caf'#195#169#10'f|15|2'#10'p|fontSize=15' +
    ';leading=18.0;textTransform=uppercase||reportlab brown '#10'}'#10'f' +
    '|15|3'#10'p|fontSize=10;leading=12.0||<a href="#here" color="rgb(1' +
    '0,200,30)">fox reportlab lazy '#226#130#172'5 and hy'#194#173'phen' +
    #194#173'ation to in</a> in reportlab jumps a <b>un'#194#173'be'#194 +
    #173'liev'#194#173'able reportlab brown</b> <strong><em>un'#194#173 +
    'be'#194#173'liev'#194#173'able '#226#130#172'5 dog.</em></strong><' +
    'i>'#226#130#172'5 &lt;tag&gt;</i> <strong><em>na'#195#175've inter' +
    'nationalisation</em></strong> page justification, justification, s' +
    'plitting '#10'}'#10'f|16|0'#10'p|fontSize=10;leading=12.0;allowOrp' +
    'hans=1;justifyBreaks=1||<u><span backColor="rgb(10,200,30)">&lt;ta' +
    'g&gt; it</span> '#226#130#172'5</u><b>&lt;tag&gt; paper words</b><' +
    'font color="green" size="-2">caf'#195#169' words Typography the do' +
    'g. it no'#194#160'break</font> '#10'}'#10'c|16|1|x'#10'c|16|2|line' +
    's of'#10'f|16|3'#10'p|fontSize=10;leading=12.0;underlineWidth=2||<' +
    'strike>and to to over lines in '#226#130#172'5</strike> '#10'p|fon' +
    'tSize=10;leading=12.0;alignment=justify||&amp; to page a it and &a' +
    'mp; splitting'#10'}'#10'c|17|0|42.3'#10'c|17|1|x'#10'f|17|2'#10'p|' +
    'fontSize=10;leading=12.0||<super><u>&amp; table caf'#195#169'</u> ' +
    'is</super> '#10'}'#10'c|17|3|it table'#10'c|18|0|an fox~the'#10'c|' +
    '18|1|fox paragraph~page'#10'f|18|2'#10'p|fontSize=12;leading=14.39' +
    '9999999999999;autoLeading=min||is paragraph'#10'}'#10'f|18|3'#10'p' +
    '|fontSize=15;leading=18.0||'#226#130#172'5 un'#194#173'be'#194#173 +
    'liev'#194#173'able is 3.14 xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxx and &lt;tag&gt; na'#195#175've na'#195#175'v' +
    'e'#10'}'#10'c|19|0|x'#10'c|19|1|x'#10'f|19|2'#10'p|fontSize=10;lea' +
    'ding=12.0;underlineColor=red;strikeColor=red||abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij over words'#10'p|fontSize=15;leading=18.0;splitLongWords=0||<' +
    'bullet color="red" indent="3">a<b>b</b></bullet><b>and</b> '#226#130 +
    #172'5 Quick<seq/> <font face="Helvetica-Bold">Quick un'#194#173'be' +
    #194#173'liev'#194#173'able of over '#226#130#172'5</font>brown to ' +
    'paragraph internationalisation fox splitting and <strike>brown pap' +
    'er a internationalisation document no'#194#160'break</strike> <sup' +
    'er>fox</super> <a href="pdf:other.pdf" color="#336699">Typography ' +
    'Quick lazy hy'#194#173'phen'#194#173'ation is &lt;tag&gt; &lt;tag&' +
    'gt; a</a> '#10'p|fontSize=12;leading=14.399999999999999;alignment=' +
    'justify;underlineWidth=0.05*F||<a href="pdf:other.pdf" color="blue' +
    '"><link href="#here" underline="1" ucolor="blue">the over is hy'#194 +
    #173'phen'#194#173'ation fox letters</link> fox</a> '#10'}'#10'f|19' +
    '|3'#10'p|fontSize=15;leading=18.0||internationalisation Quick abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij'#10'}'#10'c|20|0|over'#10'c|20|1|a~b~c~d'#10'c' +
    '|20|2|14.4'#10'c|20|3|86.4'#10'c|21|0|a~b~c~d'#10'f|21|1'#10'p|fon' +
    'tSize=10;leading=12.0||&amp; abcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij to'#10'}'#10 +
    'f|21|2'#10'p|fontSize=15;leading=18.0||is reportlab hy'#194#173'ph' +
    'en'#194#173'ation<img src="pygold.png"/> '#10'p|fontSize=10;leadin' +
    'g=12.0;autoLeading=off||brown no'#194#160'break Typography xxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx of hy'#194#173 +
    'phen'#194#173'ation paper table no'#194#160'break'#10'p|fontSize=1' +
    '0;leading=12.0;alignment=right;firstLineIndent=-8;justifyBreaks=1;' +
    'underlineWidth=2;underlineOffset=-0.3*L||and reportlab letters &am' +
    'p; hy'#194#173'phen'#194#173'ation hy'#194#173'phen'#194#173'ation' +
    ' fox '#226#130#172'5 document splitting na'#195#175've no'#194#160 +
    'break to na'#195#175've a fox page to lazy and &lt;tag&gt; table s' +
    'plitting na'#195#175've splitting document dog. letters table a'#10 +
    '}'#10'c|21|3|a~b~c~d'#10'c|22|1|a~b~c~d'#10'c|22|2|is &'#10'f|22|3' +
    #10'sp|0|12'#10'}'#10'c|23|0|x'#10'c|23|1|0.4'#10'c|23|2|3.14'#10'f' +
    '|23|3'#10'indent|10|5'#10'}'#10'c|24|0|x'#10'c|24|1|words'#10'f|24' +
    '|2'#10'p|fontSize=8;leading=9.6;alignment=center||and na'#195#175'v' +
    'e over '#10'p|fontSize=8;leading=9.6;bulletIndent=0;bulletAnchor=n' +
    'umeric;leftIndent=20|'#226#128#162'|<nobr>letters and the paper li' +
    'nes paper is internationalisation</nobr> '#10'p|fontSize=12;leadin' +
    'g=14.399999999999999;spaceAfter=9||<b>and Typography na'#195#175'v' +
    'e words reportlab</b> <nobr>lines</nobr> <u>dog. a Typography is</' +
    'u> reportlab justification,<img src="pygold.png"/> hy'#194#173'phe' +
    'n'#194#173'ation fox Typography an over a in dog. un'#194#173'be'#194 +
    #173'liev'#194#173'able dog. page dog. fox of '#226#130#172'5 page ' +
    'Quick '#10'}'#10'c|24|3|paragraph'#10'}'#10'p|fontSize=12;leading=' +
    '14.399999999999999;spaceAfter=9||<font color="rgb(10,200,30)" size' +
    '="-2">the page no'#194#160'break brown and lines dog.</font> ';
    Sum: 'error: LayoutError'),
    (Name: 'table40'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|9|4|50 71.3 auto auto|auto|rep' +
    'eatRows=1;splitInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|VALIGN|0,0,-1,-1|TOP'#10'o|LINEAFTER|0,1,0,8|3|rgb(10,200,30)|1||' +
    '0|2|2.5'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|INNERGRID|0,0,3,-1|0.5|bl' +
    'ue|1||0|3|1'#10'o|OUTLINE|0,0,-1,-1|1|None|-1||-1|1|2.5'#10'o|RIGH' +
    'TPADDING|0,0,-1,-1|0'#10'o|FONT|1,0,3,4|Courier|8'#10'c|0|0|and'#10 +
    'c|0|1|a~b~c~d'#10'c|0|2|lazy'#10'c|0|3|x'#10'f|1|0'#10'p|fontSize=' +
    '15;leading=18.0;spaceBefore=12||<font face="Helvetica-Bold">an par' +
    'agraph justification, paragraph</font> paper is a document<u>&lt;t' +
    'ag&gt; '#226#130#172'5 &lt;tag&gt; dog. caf'#195#169' a an paragra' +
    'ph</u>jumps lazy words brown over Quick is document of is '#10'}'#10 +
    'c|1|1|a~b~c~d'#10'f|1|2'#10'p|fontSize=10;leading=12.0||document s' +
    'plitting paper &amp; letters brown abcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij brown ' +
    'of'#10'}'#10'c|1|3|36.9'#10'f|2|0'#10'p|fontSize=12;leading=14.399' +
    '999999999999||words na'#195#175've jumps paragraph and lazy abcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghij Quick a'#10'}'#10'c|2|1|jumps paragraph~un'#194 +
    #173'be'#194#173'liev'#194#173'able'#10'f|2|2'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;backColor=blue||'#226#130#172'5 words'#10't' +
    'able|2|2|30% auto|auto|hAlign=LEFT'#10'o|LINEBEFORE|0,0,-1,-1|0.25' +
    '|None|0|3|0|1|'#10'o|TOPPADDING|1,1,1,1|8'#10'o|ALIGN|1,0,1,1|LEFT' +
    #10'o|LINEABOVE|0,0,1,-1|3|green|0|4 2|1|3|'#10'f|0|0'#10'p|fontSiz' +
    'e=8;leading=9.6;fontName=Helvetica||lazy Quick na'#195#175've &amp' +
    '; letters<unichar code="0x20ac"/> un'#194#173'be'#194#173'liev'#194 +
    #173'able no'#194#160'break to words in words justification,<seq id' +
    '="x"/> '#10'indent|10|5'#10'}'#10'c|1|0|justification, reportlab~u' +
    'n'#194#173'be'#194#173'liev'#194#173'able'#10'c|1|1|over'#10'}'#10 +
    '}'#10'c|2|3|a~b~c~d'#10'c|3|0|and words'#10'f|3|1'#10'p|fontSize=1' +
    '0;leading=12.0;justifyBreaks=1||<strong><em>Typography justificati' +
    'on, page words is a</em></strong> words splitting anno'#194#160'br' +
    'eak dog. to pagebrown the Typography isQuick is in paragraph a pap' +
    'er&lt;tag&gt;<img src="pygold.png" width="9" height="7"/> <font co' +
    'lor="green" size="7">the &lt;tag&gt; and</font>'#10'p|fontSize=10;' +
    'leading=12.0;justifyBreaks=1;bulletIndent=4;bulletAnchor=numeric;l' +
    'eftIndent=20|-|document fox xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'c|3|2|2.3'#10'f|3|3'#10'p|fontSiz' +
    'e=10;leading=12.0;rightIndent=10;spaceBefore=5;textTransform=capit' +
    'alize||jumps na'#195#175've hy'#194#173'phen'#194#173'ation docume' +
    'nt lazy<unichar name="greek small letter alpha"/> na'#195#175've Q' +
    'uick Typography paper paper na'#195#175've in<greek>abc</greek> <i' +
    '>document lazy page the na'#195#175've un'#194#173'be'#194#173'lie' +
    'v'#194#173'able of</i> <font color="blue" size="0.2in">3.14 fox</f' +
    'ont> Quick a page lines caf'#195#169' is un'#194#173'be'#194#173'l' +
    'iev'#194#173'able brown 3.14 words and un'#194#173'be'#194#173'lie' +
    'v'#194#173'able<img src="pygold.png" width="20" height="15" valign' +
    '="-2"/> lines letters un'#194#173'be'#194#173'liev'#194#173'able l' +
    'etters splitting the <u color="red" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1">of &lt;tag&gt; to lazy brown page page</u> '#226 +
    #130#172'5 paragraph reportlab Quick caf'#195#169' over <b>letters ' +
    'na'#195#175've internationalisation a is fox</b> paper paper page ' +
    'and '#226#130#172'5'#10'p|fontSize=10;leading=12.0;alignment=cente' +
    'r;rightIndent=15||words lines it xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxx over caf'#195#169' 3.14 hy'#194#173'ph' +
    'en'#194#173'ation &lt;tag&gt;'#10'}'#10'c|4|0|lines &lt;tag&gt;'#10 +
    'c|4|1|an'#10'f|4|2'#10'p|fontSize=10;leading=12.0||WWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWW it Quick fox justification, the letters &lt;tag' +
    '&gt; Quick'#10'}'#10'c|4|3|letters in~in'#10'c|5|0|10.4'#10'c|5|1|' +
    'a~b~c~d'#10'c|5|2|x'#10'f|5|3'#10'p|fontSize=8;leading=9.6;alignme' +
    'nt=center||reportlab un'#194#173'be'#194#173'liev'#194#173'able br' +
    'own paper '#10'}'#10'f|6|0'#10'p|fontSize=15;leading=18.0;spaceAft' +
    'er=9||<para align="right" fg="blue" size="9" lindent="+5"><font co' +
    'lor="#336699" size="-2">an</font> na'#195#175've page paragraph to' +
    ' paragraph<br/> </para>'#10'p|fontSize=15;leading=18.0;alignment=c' +
    'enter;fontName=Times-Roman;rightIndent=15;spaceAfter=9;allowOrphan' +
    's=1;bulletIndent=0;bulletAnchor=end;leftIndent=20|12.5|<link href=' +
    '"#here" underline="1" ucolor="red"><a href="document:here" color="' +
    'navy">Quick '#226#130#172'5 caf'#195#169' over</a> a</link> <i>&lt' +
    ';tag&gt; internationalisation it</i> splitting a dog. and &amp;<se' +
    'q id="x"/> paragraph lazy<sub rise="3" size="70%">the no'#194#160'b' +
    'reak page un'#194#173'be'#194#173'liev'#194#173'able</sub> <strike' +
    '>3.14 justification, paper lines un'#194#173'be'#194#173'liev'#194 +
    #173'able lines paper</strike> document and document &amp; is words' +
    ' '#10'}'#10'c|6|1|Typography'#10'c|6|2|x'#10'c|6|3|Quick reportlab' +
    '~paper'#10'c|7|0|no'#194#160'break'#10'c|7|1|a~b~c~d'#10'c|7|2|in ' +
    'no'#194#160'break'#10'f|7|3'#10'p|fontSize=12;leading=14.399999999' +
    '999999||in Typography page lines brown paragraph hy'#194#173'phen'#194 +
    #173'ation '#226#130#172'5 &amp; 3.14 jumps WWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWW &lt;tag&gt; page words reportlab hy'#194#173'phen'#194#173 +
    'ation na'#195#175've Quick is and document the table lines Quick'#10 +
    '}'#10'c|8|0|reportlab'#10'c|8|1|x'#10'f|8|2'#10'p|fontSize=10;lead' +
    'ing=12.0;leftIndent=25;spaceAfter=6||<sub rise="3" size="70%">docu' +
    'ment</sub> <font face="times"><a href="mailto:a@example.com" color' +
    '="navy">3.14 letters</a> fox</font>'#10'}'#10'c|8|3|of in~it'#10'}' +
    #10'p|fontSize=12;leading=14.399999999999999;bulletIndent=0;bulletA' +
    'nchor=numeric;leftIndent=20|12.5|xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxx words justification, to Typography';
    Sum: '7b7157a36c1517b16ef35713555ca758'),
    (Name: 'table42'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;bulletIndent=4;bulletAnchor=middle;leftIndent=20|12.5|justifi' +
    'cation, splitting document is hy'#194#173'phen'#194#173'ation jump' +
    's<img src="pygold.png" width="10%" height="50%"/> '#10'table|1|3|5' +
    '0 * 71.3|auto|repeatRows=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10 +
    'o|INNERGRID|0,0,2,0|0.5|red|0||2|1|2.5'#10'o|BACKGROUND|0,0,2,0|LI' +
    'NEARGRADIENT 0.1 0.2 0.9 1 1 red navy'#10'o|INNERGRID|0,0,-1,-1|0.' +
    '25|None|2|3|0|3|'#10'o|ALIGN|1,0,1,0|CENTER'#10'o|BOTTOMPADDING|0,' +
    '0,-1,-1|1.5'#10'o|BACKGROUND|0,-2,1,-1|VERTICAL2 red green'#10'c|0' +
    '|0|a~b~c~d'#10'c|0|1|na'#195#175've dog.~fox'#10'f|0|2'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=center;firstLineIndent=-8;autoLeadin' +
    'g=off||fox 3.14 hy'#194#173'phen'#194#173'ation it Quick <a href="' +
    'document:here" color="green">is of no'#194#160'break fox words caf' +
    #195#169' splitting</a>'#10'}'#10'}';
    Sum: 'e2ef034cf058ba985ff08c7e09013801'),
    (Name: 'table43'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=8;leading=9.6||&amp; lazy' +
    ' the of in an paragraph caf'#195#169' &lt;tag&gt; paper &amp; over' +
    ' no'#194#160'break &lt;tag&gt; page 3.14 document 3.14 caf'#195#169 +
    ' and a 3.14 lines reportlab of words '#226#130#172'5 3.14 dog. laz' +
    'y is un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5 la' +
    'zy no'#194#160'break letters brown justification, splitting paper'#10 +
    'table|3|4|71.3 50 auto 30%|auto|splitInRow=20'#10'o|GRID|0,0,-1,-1' +
    '|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|HREF|0,0,1,' +
    '2|https://example.com/t'#10'o|SPAN|1,2,-1,2'#10'o|SPAN|2,0,-1,0'#10 +
    'c|0|0|words and~it'#10'f|0|1'#10'p|fontSize=8;leading=9.6||&amp; t' +
    'he Quick of paragraph letters table anparagraph the no'#194#160'br' +
    'eak words na'#195#175've in it paragraph dog. dog. in<unichar name' +
    '="greek small letter alpha"/> <b>reportlab internationalisation li' +
    'nes is</b>document fox'#10'}'#10'f|0|2'#10'p|fontSize=8;leading=9.' +
    '6;textTransform=lowercase||no'#194#160'break a brown 3.14 is it in' +
    '<b><link href="#here" underline="1" ucolor="#336699">the &lt;tag&g' +
    't; to '#226#130#172'5</link> brown</b> words Quick un'#194#173'be'#194 +
    #173'liev'#194#173'able <i>lazy table 3.14 paper '#226#130#172'5 pa' +
    'ge an na'#195#175've</i> paragraph <super><b>&amp; in justificatio' +
    'n, document &lt;tag&gt; document</b> fox</super> '#10'}'#10'c|0|3|' +
    'x'#10'c|1|0|x'#10'f|1|1'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;fontName=Times-Roman||<bullet color="red" indent="3">a<b>b</b><' +
    '/bullet>words na'#195#175've'#10'p|fontSize=10;leading=12.0;spaceA' +
    'fter=6;allowOrphans=1;underlineOffset=-1;bulletIndent=0;bulletAnch' +
    'or=end;leftIndent=20|'#226#128#162'|<a href="#here" color="rgb(10,' +
    '200,30)">&amp; dog. justification, fox &amp;</a> <font face="times' +
    '"><strike>letters Quick Typography dog. is jumps hy'#194#173'phen'#194 +
    #173'ation</strike> justification,</font> &amp;<unichar name="greek' +
    ' small letter alpha"/> paragraph Typography no'#194#160'break jump' +
    's &amp; lines page <i>splitting lines 3.14</i><sub rise="3" size="' +
    '70%">words hy'#194#173'phen'#194#173'ation</sub> '#10'}'#10'f|1|2'#10 +
    'indent|10|5'#10'}'#10'c|1|3|42.5'#10'f|2|0'#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=left;firstLineIndent=-8;spaceBefore=5;allowWidow' +
    's=0||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx ' +
    'Typography'#10'}'#10'f|2|1'#10'p|fontSize=10;leading=12.0;borderCo' +
    'lor=blue;borderWidth=1.5||<nobr>document paper paragraph dog. brow' +
    'n</nobr> '#10'}'#10'c|2|2|page is~'#226#130#172'5'#10'f|2|3'#10'p|' +
    'fontSize=8;leading=9.6||jumps splitting justification, Quick lazy ' +
    'reportlab&alpha;&nbsp;&#65;&#x42;&nosuch;justification, a page dog' +
    '. and over it'#10'rule|40|1|red|LEFT'#10'p|fontSize=15;leading=18.' +
    '0;alignment=center;spaceBefore=5;textColor=red;borderPadding=1 2 3' +
    ' 4;splitLongWords=0||abcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghij Typography reportlab' +
    ' fox dog. '#226#130#172'5 and letters hy'#194#173'phen'#194#173'at' +
    'ion letters na'#195#175've in splitting and reportlab splitting na' +
    #195#175've hy'#194#173'phen'#194#173'ation &lt;tag&gt; dog. an pap' +
    'er '#226#130#172'5 over dog. document &amp; jumps caf'#195#169' 3.' +
    '14 lines'#10'}'#10'}';
    Sum: 'error: ValueError'),
    (Name: 'table44'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|9|1|auto|auto|cornerRadii=5 10' +
    #10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|ROWBACKGROUNDS|0,0,-1,' +
    '-1|yellow None'#10'o|LINEABOVE|0,0,0,3|0.5|None|1||-1|1|'#10'o|BAC' +
    'KGROUND|0,0,-1,-1|VERTICAL2 red green'#10'o|ROWBACKGROUNDS|0,0,-1,' +
    '-1|yellow None'#10'o|RIGHTPADDING|0,0,-1,-1|0'#10'o|GRID|0,0,-1,-1' +
    '|0.5|None|-1||-1|1|'#10'o|SPAN|0,2,-1,4'#10'f|1|0'#10'p|fontSize=1' +
    '0;leading=12.0;rightIndent=15||in reportlab document &amp;in 3.14 ' +
    'lines the and'#10'}'#10'c|2|0|a~b~c~d'#10'c|3|0|it lines'#10'c|4|0' +
    '|x'#10'c|5|0|to paper'#10'c|6|0|x'#10'c|7|0|of &lt;tag&gt;'#10'f|8' +
    '|0'#10'p|fontSize=12;leading=14.399999999999999||of the reportlab ' +
    'splitting in caf'#195#169' brown words Typography justification, '#10 +
    'p|fontSize=10;leading=12.0;backColor=navy||splitting no'#194#160'b' +
    'reak and reportlab lazy fox internationalisation document '#10'}'#10 +
    '}'#10'p|fontSize=15;leading=18.0;fontName=Helvetica-Bold||<link hr' +
    'ef="#here" underline="1" ucolor="red">Quick jumps</link> <nobr>3.1' +
    '4 hy'#194#173'phen'#194#173'ation letters</nobr> ';
    Sum: '2d2be80ce506acce41bd4c72e487d0c6'),
    (Name: 'table45'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;autoLeadi' +
    'ng=max;backColor=blue;bulletIndent=0;bulletAnchor=numeric;leftInde' +
    'nt=20|'#226#128#162'|no'#194#160'break hy'#194#173'phen'#194#173'a' +
    'tion document is'#10'table|9|2|25%|auto|'#10'o|GRID|0,0,-1,-1|0.5|' +
    'black|1||1|1|'#10'o|LINEBEFORE|0,0,-1,-1|0.25|#336699|2||1|1|2.5'#10 +
    'o|BACKGROUND|0,0,-1,-1|VERTICAL2 red navy'#10'o|BOX|0,0,-1,-1|0.25' +
    '|rgb(10,200,30)|-1||0|1|'#10'o|INNERGRID|0,4,0,5|0.25|None|1||-1|2' +
    '|'#10'o|ALIGN|0,0,-1,-1|RIGHT'#10'o|COLBACKGROUNDS|1,1,1,5|#336699' +
    #10'o|VALIGN|0,0,-1,-1|TOP'#10'o|SPAN|0,2,-1,8'#10'f|0|0'#10'p|font' +
    'Size=10;leading=12.0;spaceAfter=9||hy'#194#173'phen'#194#173'ation' +
    ' is splitting &lt;tag&gt; reportlab of 3.14 lazy'#10'p|fontSize=10' +
    ';leading=12.0;alignment=right||<i>the and the justification, the</' +
    'i>'#10'p|fontSize=10;leading=12.0;autoLeading=min||to paper'#10'}'#10 +
    'c|0|1|30.7'#10'c|1|0|jumps'#10'c|1|1|a na'#195#175've~na'#195#175'v' +
    'e'#10'f|2|0'#10'p|fontSize=10;leading=12.0;rightIndent=15;splitLon' +
    'gWords=0||<font face="Helvetica-Bold">it paper 3.14 to na'#195#175 +
    've</font> '#10'}'#10'f|2|1'#10'indent|10|5'#10'}'#10'c|3|0|fox jus' +
    'tification,~splitting'#10'c|3|1|it caf'#195#169#10'c|4|0|dog. of'#10 +
    'f|5|0'#10'p|fontSize=12;leading=14.399999999999999||page Typograph' +
    'y un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194 +
    #173'ation words reportlab document lazy'#10'}'#10'c|6|0|& table'#10 +
    'c|6|1|51.6'#10'c|7|0|x'#10'f|7|1'#10'p|fontSize=8;leading=9.6||no'#194 +
    #160'break &amp; words jumps fox &amp; over dog.'#10'}'#10'f|8|0'#10 +
    'p|fontSize=8;leading=9.6||the no'#194#160'break of to in<i><strong' +
    '><em>brown dog. lazy page over of Typography internationalisation<' +
    '/em></strong> internationalisation</i> '#10'}'#10'c|8|1|x'#10'}';
    Sum: 'f2ad3a11ec1fab28147e1cf136a27deb'),
    (Name: 'table46'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||<strong><em>page '#226#130#172'5 splitting</em></strong>dog.' +
    ' &lt;tag&gt; and<seq/><strike>in words splitting</strike> <u><i>&l' +
    't;tag&gt; lazy dog. reportlab &amp; &amp; lines</i> dog.</u> of '#226 +
    #130#172'5 no'#194#160'break lazy paper words un'#194#173'be'#194#173 +
    'liev'#194#173'able of<font face="Courier">reportlab document paper' +
    ' justification, lines and over un'#194#173'be'#194#173'liev'#194#173 +
    'able</font> justification, words &amp; paper paper document hy'#194 +
    #173'phen'#194#173'ation no'#194#160'break<unichar code="0x20ac"/>'#10 +
    'table|5|2|auto|auto|splitInRow=1;splitByRow=0;shadow=5 -5 grey whi' +
    'te 4'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1' +
    '|MIDDLE'#10'o|BACKGROUND|1,1,1,4|VERTICAL2 red blue'#10'o|DESTINAT' +
    'ION|1,sl,1,sl|here'#10'o|LINEBELOW|0,si,1,si|0|rgb(10,200,30)|2|3|' +
    '-1|1|2.5'#10'o|GRID|0,0,0,-1|0.5|rgb(10,200,30)|1||1|3|2.5'#10'o|A' +
    'LIGN|1,2,1,3|LEFT'#10'o|BACKGROUND|0,sl,1,sl|#336699'#10'c|0|0|ove' +
    'r to~'#226#130#172'5'#10'c|0|1|41.1'#10'f|1|0'#10'p|fontSize=10;le' +
    'ading=12.0;leftIndent=25||over is a paper<seq id="x"/> jumps <nobr' +
    '>fox no'#194#160'break in no'#194#160'break &lt;tag&gt; an</nobr> ' +
    'page it it reportlab Quick to letters is words 3.14 reportlab <u>w' +
    'ords caf'#195#169'</u> an splitting lazy &lt;tag&gt; Quick the'#10 +
    '}'#10'c|1|1|justification, Quick'#10'c|2|0|is'#10'c|2|1|93.9'#10'c' +
    '|3|0|a~b~c~d'#10'f|3|1'#10'indent|10|5'#10'indent|10|5'#10'}'#10'f' +
    '|4|0'#10'p|fontSize=15;leading=18.0||<u>no'#194#160'break Quick in' +
    ' caf'#195#169' caf'#195#169' caf'#195#169'</u> <nobr>international' +
    'isation</nobr> <font color="#336699" size="7">and in hy'#194#173'p' +
    'hen'#194#173'ation</font> <a href="document:here" color="#336699">' +
    'and table</a> <b>internationalisation</b> page<i><font color="gree' +
    'n" size="-2">paper '#226#130#172'5 in words document</font> letter' +
    's</i> <strike><b>brown Typography</b> words</strike> <super>an Qui' +
    'ck splitting dog. lazy</super>'#10'}'#10'c|4|1|reportlab the'#10'}' +
    #10'p|fontSize=10;leading=12.0;fontName=Courier;autoLeading=min||Ty' +
    'pography page it &lt;tag&gt; &amp; internationalisation and an &lt' +
    ';tag&gt; justification,&alpha;&nbsp;&#65;&#x42;&nosuch; ';
    Sum: 'c34a6728735de1a0a9fe9b40335c3b71'),
    (Name: 'table47'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;underline' +
    'Width=0.05*F||<font color="blue" size="-2"><strike>&amp; justifica' +
    'tion, 3.14 no'#194#160'break</strike> a</font>'#10'table|2|1|25%|a' +
    'uto|repeatRows=1;splitInRow=20'#10'o|GRID|0,0,-1,-1|0.5|black|1||1' +
    '|1|'#10'o|ROWBACKGROUNDS|0,0,-1,-1|rgb(10,200,30)'#10'o|SPAN|0,0,-' +
    '1,0'#10'c|0|0|is'#10'c|1|0|a~b~c~d'#10'}';
    Sum: '8ce57d13cc088590142f94fca9efdaad'),
    (Name: 'table48'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|25|1|30%|auto|'#10'o|SPAN|0,3,' +
    '-1,9'#10'o|SPAN|0,10,-1,16'#10'c|0|0|55.1'#10'f|1|0'#10'p|fontSize' +
    '=8;leading=9.6;alignment=left;spaceBefore=5;borderPadding=3||<b>to' +
    ' words in caf'#195#169' fox hy'#194#173'phen'#194#173'ation 3.14 f' +
    'ox</b>of an &amp; and is of is splitting no'#194#160'break letters' +
    ' splitting '#226#130#172'5 lines an<br/> <nobr>3.14</nobr>a table ' +
    #226#130#172'5 the paragraph splitting Typography<img src="pygold.p' +
    'ng" width="9" height="7"/> '#10'p|fontSize=15;leading=18.0;alignme' +
    'nt=left;spaceAfter=6||<para align="right" fg="blue" size="9" linde' +
    'nt="+5"><u>no'#194#160'break lines</u></para>'#10'}'#10'f|2|0'#10'p' +
    '|fontSize=10;leading=12.0;alignment=justify||&amp; lines a paper a' +
    'nd table letters internationalisation'#10'}'#10'c|3|0|x'#10'c|4|0|' +
    '&lt;tag&gt; Quick~'#226#130#172'5'#10'f|5|0'#10'p|fontSize=10;lead' +
    'ing=12.0;fontName=Helvetica||un'#194#173'be'#194#173'liev'#194#173 +
    'able '#226#130#172'5 Typography &amp; table internationalisation h' +
    'y'#194#173'phen'#194#173'ation &amp;'#10'p|fontSize=10;leading=12.' +
    '0;spaceAfter=6||an an na'#195#175've &lt;tag&gt;of Typography '#226 +
    #130#172'5 <strike><i>of justification, a caf'#195#169' internation' +
    'alisation na'#195#175've</i> table</strike> '#10'}'#10'c|6|0|docum' +
    'ent'#10'c|7|0|paragraph is~splitting'#10'c|8|0|na'#195#175've docu' +
    'ment'#10'c|9|0|an and'#10'f|10|0'#10'p|fontSize=15;leading=18.0;al' +
    'ignment=justify;allowWidows=0;underlineOffset=-0.3*L||and hy'#194#173 +
    'phen'#194#173'ation hy'#194#173'phen'#194#173'ation dog. 3.14 line' +
    's abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghij the caf'#195#169#10'}'#10'f|11|0'#10'p|' +
    'fontSize=12;leading=14.399999999999999||dog. lines dog. of justifi' +
    'cation, &lt;tag&gt; 3.14 fox of &amp; over 3.14 caf'#195#169' &amp' +
    '; fox paragraph page a '#226#130#172'5 fox document reportlab &lt;' +
    'tag&gt; hy'#194#173'phen'#194#173'ation a'#10'}'#10'f|12|0'#10'p|f' +
    'ontSize=10;leading=12.0||reportlab the xxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'c|13|0|na'#195#175've ' +
    '&lt;tag&gt;~the'#10'c|14|0|60.7'#10'c|15|0|page'#10'c|16|0|brown'#10 +
    'c|17|0|56.4'#10'c|18|0|un'#194#173'be'#194#173'liev'#194#173'able'#10 +
    'c|19|0|& in~'#226#130#172'5'#10'c|20|0|Quick jumps~caf'#195#169#10 +
    'c|21|0|Quick &'#10'f|22|0'#10'p|fontSize=10;leading=12.0;leftInden' +
    't=25;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|12.5|3.14<b' +
    'r/> <strong><em>an 3.14 over &amp; a internationalisation</em></st' +
    'rong> '#226#130#172'5 fox an '#226#130#172'5<seq id="x"/> a Typogr' +
    'aphy Typography <sub rise="3" size="70%"><a href="pdf:other.pdf" c' +
    'olor="red">words</a> Quick</sub> brown na'#195#175've un'#194#173'b' +
    'e'#194#173'liev'#194#173'able of jumps <sub rise="3" size="70%">pa' +
    'ragraph a &lt;tag&gt; 3.14 brown na'#195#175've</sub> '#10'}'#10'f' +
    '|23|0'#10'p|fontSize=10;leading=12.0;leftIndent=25;spaceBefore=12;' +
    'textColor=navy||caf'#195#169' it na'#195#175've lines page<greek>a' +
    'bc</greek> <font face="Helvetica-Bold">fox to is and a justificati' +
    'on, is</font> over '#226#130#172'5 internationalisation letters le' +
    'tters justification, &lt;tag&gt;<unichar name="greek small letter ' +
    'alpha"/><i>lazy reportlab and</i> a lines un'#194#173'be'#194#173'l' +
    'iev'#194#173'able Quick words'#10'p|fontSize=10;leading=12.0;align' +
    'ment=center;autoLeading=max;underlineOffset=-0.3*L||lines &lt;tag&' +
    'gt; page to paper Typography paper the &lt;tag&gt; to internationa' +
    'lisation &amp; 3.14 &lt;tag&gt; paper it over &amp; lazy Typograph' +
    'y lines no'#194#160'break abcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij an and brown sp' +
    'litting fox of letters page &amp; of fox '#226#130#172'5 is &lt;ta' +
    'g&gt; table justification, table lines un'#194#173'be'#194#173'lie' +
    'v'#194#173'able an un'#194#173'be'#194#173'liev'#194#173'able pape' +
    'r of un'#194#173'be'#194#173'liev'#194#173'able a reportlab lines ' +
    'Typography jumps reportlab splitting hy'#194#173'phen'#194#173'ati' +
    'on 3.14 Typography page table of internationalisation'#10'p|fontSi' +
    'ze=15;leading=18.0;rightIndent=10;underlineWidth=2||<i><b>dog. lin' +
    'es paragraph Typography internationalisation Quick splitting</b> s' +
    'plitting</i> '#10'}'#10'c|24|0|an of~of'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table49'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||to is lazy and an and paragraph Quick na'#195#175've words f' +
    'ox splitting dog. document internationalisation brown lines page b' +
    'rown paragraph internationalisation<unichar name="greek small lett' +
    'er alpha"/> <a href="pdf:other.pdf" color="navy"><i>in</i> justifi' +
    'cation,</a> &amp; it caf'#195#169' 3.14 Typography paper na'#195#175 +
    've<seq/> reportlab lines paragraph brown un'#194#173'be'#194#173'l' +
    'iev'#194#173'able an words an it paragraph Typography splitting of' +
    ' '#10'table|5|1|30%|auto|splitInRow=1;splitByRow=0;spaceAfter=9'#10 +
    'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|FONT|0,0,-1,-1|Courier|8'#10'o|OUT' +
    'LINE|0,2,0,3|0.25|None|-1||1|1|'#10'o|ALIGN|0,3,0,3|CENTER'#10'o|F' +
    'ONT|0,0,-1,-1|Times-Roman|12|15'#10'o|INNERGRID|0,2,0,4|3|None|1||' +
    '-1|1|1'#10'o|BACKGROUND|0,0,0,1|rgb(10,200,30)'#10'c|0|0|brown lin' +
    'es~to'#10'f|2|0'#10'p|fontSize=15;leading=18.0||page document caf'#195 +
    #169' reportlab justification, the fox lazy no'#194#160'break na'#195 +
    #175've '#226#130#172'5 lazy a &amp; paper in a letters is splittin' +
    'g lazy hy'#194#173'phen'#194#173'ation brown jumps jumps'#10'p|fon' +
    'tSize=10;leading=12.0;autoLeading=max||justification, no'#194#160'b' +
    'reak internationalisation and paragraph reportlab na'#195#175've d' +
    'og.'#10'p|fontSize=15;leading=18.0||hy'#194#173'phen'#194#173'atio' +
    'n 3.14 splitting over hy'#194#173'phen'#194#173'ation of page lett' +
    'ers'#10'}'#10'f|3|0'#10'rule|50|2.5|green|CENTER'#10'p|fontSize=15' +
    ';leading=18.0||Quick document an lines '#226#130#172'5<br/> brown ' +
    'and jumps document jumps the paper letters '#10'}'#10'c|4|0|17.6'#10 +
    '}';
    Sum: '2e6fd0ab14be038835a8e4c35b6e23ca'),
    (Name: 'table50'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=justify||is it over WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW hy'#194#173 +
    'phen'#194#173'ation'#10'table|9|2|50 *|auto|splitInRow=1;hAlign=RI' +
    'GHT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|' +
    'MIDDLE'#10'o|LINEBEFORE|0,0,-1,-1|0|rgb(10,200,30)|2||-1|3|'#10'c|' +
    '0|0|a~b~c~d'#10'c|0|1|a'#10'f|1|1'#10'p|fontSize=15;leading=18.0||' +
    'to is splitting abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghij is to &lt;tag&gt; and doc' +
    'ument'#10'p|fontSize=15;leading=18.0;alignment=justify||3.14 justi' +
    'fication, 3.14 &amp; jumps hy'#194#173'phen'#194#173'ation interna' +
    'tionalisation '#10'}'#10'f|2|0'#10'indent|10|5'#10'p|fontSize=10;l' +
    'eading=12.0||no'#194#160'break words an xxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx lines reportlab over over it'#10 +
    'p|fontSize=10;leading=12.0||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx hy'#194#173'phen'#194#173'ation document ju' +
    'stification, 3.14 in brown table &amp;'#10'}'#10'c|2|1|x'#10'c|3|0' +
    '|x'#10'c|3|1|3.14 splitting'#10'c|4|1|16.3'#10'f|5|0'#10'p|fontSiz' +
    'e=8;leading=9.6;alignment=justify;fontName=Times-Roman||<sub rise=' +
    '"3" size="70%">un'#194#173'be'#194#173'liev'#194#173'able table re' +
    'portlab dog. the Quick un'#194#173'be'#194#173'liev'#194#173'able<' +
    '/sub> jumps lines in<seq/> <a href="https://example.com/a" color="' +
    'navy"><link href="#here" underline="1" ucolor="rgb(10,200,30)">no'#194 +
    #160'break</link> lazy</a> <super><link href="#here" underline="1" ' +
    'ucolor="#336699">table is 3.14 in '#226#130#172'5 lines</link> par' +
    'agraph</super> <strong><em><u>page justification, table document w' +
    'ords lines an</u> and</em></strong> words Quick '#10'}'#10'c|5|1|t' +
    'he Typography'#10'c|6|1|and'#10'f|7|0'#10'indent|10|5'#10'img|300|' +
    '200|percentage|LEFT'#10'}'#10'f|7|1'#10'anchor|spot'#10'p|fontSize' +
    '=10;leading=12.0;fontName=Helvetica-Bold;spaceBefore=5;bulletInden' +
    't=0;bulletAnchor=middle;leftIndent=20|-|<font color="blue" size="7' +
    '">3.14</font> splitting is 3.14 dog. a hy'#194#173'phen'#194#173'a' +
    'tion <a href="document:here" color="navy"><a href="document:here" ' +
    'color="navy">lines 3.14 it and brown</a> of</a> '#10'p|fontSize=15' +
    ';leading=18.0;allowWidows=0||lines &amp; to internationalisation p' +
    'aper na'#195#175've<u>3.14 is fox</u> no'#194#160'break document i' +
    'n internationalisation 3.14 hy'#194#173'phen'#194#173'ation lazy t' +
    'o<a name="here"/><strike>reportlab caf'#195#169' fox</strike> word' +
    's letters a justification, table document document is '#10'}'#10'c' +
    '|8|0|fox lines'#10'c|8|1|na'#195#175've'#10'}'#10'p|fontSize=12;le' +
    'ading=14.399999999999999;leftIndent=25;firstLineIndent=12;justifyL' +
    'astLine=3;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128 +
    #162'|xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx ' +
    'letters caf'#195#169' page and';
    Sum: '4cc22b60b4669f3a01db4950e2bb09d1'),
    (Name: 'table51'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|1|3|25%|25|repeatRows=1'#10'c|' +
    '0|0|25.2'#10'c|0|1|lazy it~reportlab'#10'f|0|2'#10'p|fontSize=15;l' +
    'eading=18.0;textColor=rgb(10,200,30)||&amp; of'#10'}'#10'}'#10'p|f' +
    'ontSize=15;leading=18.0;justifyBreaks=1||<para align="right" fg="b' +
    'lue" size="9" lindent="+5">paragraph over internationalisation WWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW a</para>';
    Sum: 'ddd2d0921da4da3cd57d23bc39d36b85'),
    (Name: 'table52'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|2|auto 71.3|auto|'#10'o|GRID' +
    '|1,sf,1,sf|3|None|0|3|0|3|2.5'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|' +
    'SPAN|1,1,-1,1'#10'f|0|0'#10'table|2|2|30% *|auto|repeatRows=1;hAli' +
    'gn=RIGHT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'c|0|0|a~b~c~d'#10 +
    'f|1|0'#10'p|fontSize=15;leading=18.0;justifyLastLine=3||to na'#195 +
    #175've'#10'}'#10'c|1|1|reportlab caf'#195#169#10'}'#10'}'#10'c|0|1' +
    '|x'#10'c|1|0|to'#10'f|1|1'#10'table|2|2|50 auto|auto|splitInRow=1'#10 +
    'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONTNAME|0,0,1,1|Courier-' +
    'Bold'#10'o|COLBACKGROUNDS|0,1,1,1|green'#10'o|GRID|0,0,-1,-1|3|Non' +
    'e|1||-1|1|1'#10'c|0|0|dog. internationalisation~over'#10'f|0|1'#10 +
    'indent|10|5'#10'}'#10'c|1|0|a~b~c~d'#10'c|1|1|1.2'#10'}'#10'p|font' +
    'Size=15;leading=18.0||<u>the is to '#226#130#172'5 is na'#195#175'v' +
    'e dog. Quick</u> <strong><em>document jumps Typography</em></stron' +
    'g> <i>brown justification, an Quick</i>dog. na'#195#175've it the ' +
    '&lt;tag&gt; reportlab the in<img src="pygold.png" width="9" height' +
    '="7"/> Quick in internationalisation an na'#195#175've paper '#10's' +
    'p|0|40'#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table53'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;alignment' +
    '=left;autoLeading=max||reportlab na'#195#175'vein splitting splitt' +
    'ing fox a paragraph is Typography<seq/> dog. <i>un'#194#173'be'#194 +
    #173'liev'#194#173'able na'#195#175've justification, dog. &amp;</i' +
    '>reportlab Typography &lt;tag&gt; paper document hy'#194#173'phen'#194 +
    #173'ation<unichar name="greek small letter alpha"/>paper hy'#194#173 +
    'phen'#194#173'ation over the jumps Quick it internationalisation 3' +
    '.14 it<link href="#here" underline="1" ucolor="navy"><super>docume' +
    'nt</super> jumps</link>reportlab lazy jumps dog. letters letters n' +
    'o'#194#160'break caf'#195#169' fox brown'#10'table|25|3|auto|auto|' +
    'splitInRow=1;splitByRow=0'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10 +
    'o|VALIGN|0,0,-1,-1|MIDDLE'#10'c|0|0|table Quick'#10'c|0|1|hy'#194#173 +
    'phen'#194#173'ation brown~fox'#10'c|0|2|a~b~c~d'#10'c|1|0|2.6'#10'c' +
    '|1|1|splitting'#10'f|1|2'#10'rule|40|1|red|LEFT'#10'}'#10'f|2|0'#10 +
    'p|fontSize=15;leading=18.0||is abcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij na'#195#175 +
    've is justification, jumps Quick words 3.14'#10'}'#10'f|2|1'#10'p|' +
    'fontSize=8;leading=9.6||3.14 na'#195#175've page abcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghij lines dog. dog. '#226#130#172'5 splitting caf'#195#169' ju' +
    'mps it justification, the lines reportlab page internationalisatio' +
    'n it hy'#194#173'phen'#194#173'ation in letters words and internat' +
    'ionalisation na'#195#175've'#10'p|fontSize=10;leading=12.0;alignme' +
    'nt=justify;textColor=green||<strong><em>document table and Quick r' +
    'eportlab justification,</em></strong> over of<unichar name="greek ' +
    'small letter alpha"/><font color="blue" size="0.2in">na'#195#175'v' +
    'e lines justification, brown</font>lines 3.14 toof paper words bro' +
    'wn no'#194#160'break splitting no'#194#160'break <i>caf'#195#169' ' +
    'the paragraph 3.14 &lt;tag&gt;</i> '#10'indent|10|5'#10'}'#10'c|2|' +
    '2|splitting in~no'#194#160'break'#10'c|3|0|lines reportlab'#10'c|3' +
    '|1|& over'#10'c|3|2|of of'#10'c|4|1|a~b~c~d'#10'f|4|2'#10'p|fontSi' +
    'ze=10;leading=12.0||is paragraph justification, brown hy'#194#173'p' +
    'hen'#194#173'ation reportlab over'#10'}'#10'c|5|0|lines caf'#195#169 +
    #10'c|5|1|a~b~c~d'#10'c|5|2|in'#10'c|6|0|4.9'#10'c|6|1|a~b~c~d'#10'f' +
    '|6|2'#10'p|fontSize=15;leading=18.0;spaceAfter=6;borderColor=red;b' +
    'orderWidth=1;borderRadius=3||<i>the in it no'#194#160'break letter' +
    's a 3.14 internationalisation</i> dog. lines dog.<br/> lazy '#226#130 +
    #172'5 letters fox hy'#194#173'phen'#194#173'ation it 3.14 brownof ' +
    'justification,paragraph dog. dog. splitting and na'#195#175've an ' +
    'Quick '#10'p|fontSize=10;leading=12.0;alignment=center||un'#194#173 +
    'be'#194#173'liev'#194#173'able over the WWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWW justification, '#226#130#172'5 jumps jumps caf'#195#169#10 +
    'p|fontSize=10;leading=12.0;textColor=rgb(10,200,30)||and words hy'#194 +
    #173'phen'#194#173'ation dog. no'#194#160'break the 3.14 &lt;tag&gt' +
    '; &lt;tag&gt; in no'#194#160'break to of the Quick a over hy'#194#173 +
    'phen'#194#173'ation caf'#195#169' paper internationalisation an an' +
    ' un'#194#173'be'#194#173'liev'#194#173'able <nobr>&amp; of hy'#194 +
    #173'phen'#194#173'ation caf'#195#169' &amp; words &lt;tag&gt;</nob' +
    'r> '#10'}'#10'f|7|0'#10'sp|0|5'#10'}'#10'c|7|1|a~b~c~d'#10'c|7|2|a' +
    '~b~c~d'#10'c|8|0|x'#10'c|8|1|lines letters~&lt;tag&gt;'#10'c|8|2|a' +
    '~b~c~d'#10'f|9|0'#10'p|fontSize=15;leading=18.0;alignment=justify;' +
    'leftIndent=25;borderPadding=3;underlineWidth=2||Typography fox hy'#194 +
    #173'phen'#194#173'ation to and hy'#194#173'phen'#194#173'ation to ' +
    'splitting justification, a Typography of'#10'img|300|200|percentag' +
    'e|CENTER'#10'p|fontSize=10;leading=12.0;justifyBreaks=1;underlineW' +
    'idth=2||<i>dog. jumps</i> '#10'}'#10'c|9|1|page caf'#195#169#10'c|' +
    '9|2|a~b~c~d'#10'c|10|0|a~b~c~d'#10'c|10|1|22.6'#10'f|10|2'#10'p|fo' +
    'ntSize=10;leading=12.0;firstLineIndent=12;autoLeading=min||paragra' +
    'ph Typography '#226#130#172'5 tablejustification, and no'#194#160'b' +
    'reak paragraph a to letters '#10'p|fontSize=8;leading=9.6||<span b' +
    'ackColor="rgb(10,200,30)"><b>words the lazy letters hy'#194#173'ph' +
    'en'#194#173'ation lazy brown caf'#195#169'</b> un'#194#173'be'#194 +
    #173'liev'#194#173'able</span> document reportlab Typography brown ' +
    'no'#194#160'break caf'#195#169' internationalisation reportlab int' +
    'ernationalisation a words <i>to over lines table fox a internation' +
    'alisation internationalisation</i> '#10'}'#10'f|11|0'#10'p|fontSiz' +
    'e=15;leading=18.0;alignment=center;leftIndent=25;spaceAfter=6;bord' +
    'erPadding=1 2 3 4;allowOrphans=1;justifyBreaks=1||splitting justif' +
    'ication, Quick un'#194#173'be'#194#173'liev'#194#173'able letters ' +
    'na'#195#175've dog. <link href="#here" underline="1" ucolor="green' +
    '">no'#194#160'break caf'#195#169' justification, a the to</link> '#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica-Bold||<strong><em><s' +
    'ub rise="3" size="70%">internationalisation is of Typography paper' +
    ' brown justification,</sub> of</em></strong> '#10'p|fontSize=8;lea' +
    'ding=9.6;spaceAfter=9||no'#194#160'break it internationalisation p' +
    'age '#226#130#172'5 of paragraph no'#194#160'break '#226#130#172'5' +
    ' paragraph lines un'#194#173'be'#194#173'liev'#194#173'able na'#195 +
    #175've na'#195#175've of an Typography Typography &lt;tag&gt; lett' +
    'ers Quick letters paragraph &amp; justification,'#10'}'#10'f|11|1'#10 +
    'rule|50|2.5|#336699|CENTER'#10'}'#10'c|11|2|lazy page'#10'c|12|0|6' +
    '2.6'#10'c|12|1|caf'#195#169#10'c|12|2|a~b~c~d'#10'c|13|0|22.3'#10'c' +
    '|13|1|a~b~c~d'#10'f|13|2'#10'p|fontSize=15;leading=18.0;rightInden' +
    't=10;allowOrphans=1;justifyBreaks=1||<font face="Symbol">to the &a' +
    'mp; table justification, lines &amp;</font> table of fox fox no'#194 +
    #160'break 3.14 <sub rise="3" size="70%">&amp;</sub> un'#194#173'be' +
    #194#173'liev'#194#173'able document brown brown and jumps it Quick' +
    ' fox brown of<seq/> '#10'p|fontSize=12;leading=14.399999999999999;' +
    'bulletIndent=0;bulletAnchor=middle;leftIndent=20|-|document jumps ' +
    'caf'#195#169' brown un'#194#173'be'#194#173'liev'#194#173'able int' +
    'ernationalisation words page'#10'}'#10'f|14|0'#10'p|fontSize=15;le' +
    'ading=18.0;alignment=justify;allowOrphans=1||brown jumps WWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWW words words in page &amp; hy'#194#173'phe' +
    'n'#194#173'ation'#10'p|fontSize=12;leading=14.399999999999999;spac' +
    'eShrinkage=0.1||<sub rise="3" size="70%">'#226#130#172'5 an and Ty' +
    'pography document</sub>na'#195#175've '#226#130#172'5 justificatio' +
    'n, brown is dog. document hy'#194#173'phen'#194#173'ation table &a' +
    'mp;<br/> internationalisation &amp; and splitting <a href="mailto:' +
    'a@example.com" color="blue">splitting un'#194#173'be'#194#173'liev' +
    #194#173'able paragraph brown internationalisation</a> jumps words ' +
    'table of it jumps splitting '#10'p|fontSize=10;leading=12.0;alignm' +
    'ent=center;spaceBefore=5||paragraph no'#194#160'break reportlab ta' +
    'ble un'#194#173'be'#194#173'liev'#194#173'able of letters reportla' +
    'b table letters na'#195#175've paper to fox justification, the no'#194 +
    #160'break to over splitting Typography a justification, lazy paper' +
    #10'}'#10'f|14|1'#10'p|fontSize=10;leading=12.0;spaceBefore=5;allow' +
    'Widows=0||letters un'#194#173'be'#194#173'liev'#194#173'able &amp;' +
    ' letters dog. hy'#194#173'phen'#194#173'ation WWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWW over splitting hy'#194#173'phen'#194#173'ation justi' +
    'fication, a an fox 3.14 lines paper paper Typography table in over' +
    ' fox caf'#195#169' of fox'#10'}'#10'f|14|2'#10'p|fontSize=10;leadi' +
    'ng=12.0;alignment=center;borderColor=red;borderWidth=1;borderRadiu' +
    's=3||Quick <link href="#here" underline="1" ucolor="rgb(10,200,30)' +
    '"><nobr>internationalisation and fox table justification, table is' +
    '</nobr> brown</link> '#10'p|fontSize=10;leading=12.0||<link href="' +
    '#here" underline="1" ucolor="navy">is splitting</link>'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=left;spaceBefore=12;borderColor=gree' +
    'n;borderWidth=1.5||and na'#195#175've '#226#130#172'5 '#226#130#172 +
    '5'#10'}'#10'c|15|0|77.7'#10'c|15|2|a~b~c~d'#10'c|16|0|x'#10'c|16|1' +
    '|& &'#10'f|17|0'#10'p|fontSize=15;leading=18.0;alignment=right||an' +
    ' dog. '#226#130#172'5 jumps lazy reportlab<nobr>paragraph words la' +
    'zy justification, splitting un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble</nobr> '#10'}'#10'c|17|1|paragraph it'#10'f|17|2'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999||fox un'#194#173'be'#194#173'liev'#194 +
    #173'able paragraph xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxx it lazy over table in'#10'}'#10'c|18|0|words documen' +
    't'#10'c|18|1|x'#10'c|18|2|x'#10'f|19|0'#10'table|2|2|auto|auto|spl' +
    'itInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|INNERGRID|0' +
    ',0,-1,-1|0.5|None|-1||-1|1|1'#10'o|ALIGN|0,0,1,-1|DECIMAL'#10'o|LI' +
    'NEAFTER|0,0,-1,-1|3|None|-1||1|3|'#10'o|BACKGROUND|1,sl,1,sl|HORIZ' +
    'ONTAL rgb(10,200,30) green navy'#10'o|VALIGN|0,1,1,1|MIDDLE'#10'o|' +
    'OUTLINE|0,0,-1,-1|0.5|None|1|4 2|2|1|'#10'f|0|0'#10'p|fontSize=15;' +
    'leading=18.0;allowWidows=0||<bullet color="red" indent="3">a<b>b</' +
    'b></bullet>hy'#194#173'phen'#194#173'ation fox'#10'}'#10'c|0|1|na'#195 +
    #175've jumps~hy'#194#173'phen'#194#173'ation'#10'c|1|0|32.1'#10'c|' +
    '1|1|&'#10'}'#10'}'#10'f|19|1'#10'p|fontSize=10;leading=12.0;textTr' +
    'ansform=capitalize||no'#194#160'break &lt;tag&gt;'#10'}'#10'c|19|2' +
    '|a~b~c~d'#10'c|20|1|paragraph fox'#10'c|20|2|x'#10'c|21|0|a~b~c~d'#10 +
    'c|21|1|paper'#10'f|21|2'#10'p|fontSize=8;leading=9.6||document a i' +
    's dog. paper 3.14 paper<greek>abc</greek><span backColor="green">T' +
    'ypography and</span> '#10'p|fontSize=10;leading=12.0;spaceAfter=6;' +
    'splitLongWords=0;bulletIndent=0;bulletAnchor=middle;leftIndent=20|' +
    #226#128#162'|<link href="#here" underline="1" ucolor="green"><span' +
    ' backColor="rgb(10,200,30)">na'#195#175've brown 3.14 lines to in ' +
    'an</span> na'#195#175've</link> page letters and na'#195#175've 3.' +
    '14 jumps 3.14 '#10'p|fontSize=15;leading=18.0;leftIndent=10;rightI' +
    'ndent=10;spaceBefore=12;spaceShrinkage=0||<link href="#here" under' +
    'line="1" ucolor="rgb(10,200,30)">table Quick</link>&amp; it lazy l' +
    'ines hy'#194#173'phen'#194#173'ation paper<seq/> <i>brown brown re' +
    'portlab table splitting internationalisation</i> the document pape' +
    'r an document dog. it jumps '#226#130#172'5 '#226#130#172'5 a an<i' +
    'mg src="pygold.png" width="9" height="7"/> <a href="#here" color="' +
    'green"><b>dog. 3.14 paper caf'#195#169'</b> and</a> <nobr>lazy laz' +
    'y brown</nobr> is lazy an 3.14 un'#194#173'be'#194#173'liev'#194#173 +
    'able splitting words un'#194#173'be'#194#173'liev'#194#173'able pa' +
    'ge '#226#130#172'5<br/> to dog. na'#195#175've of of in &amp; repo' +
    'rtlab <super><font color="green" size="-2">paragraph brown dog. ju' +
    'stification,</font> and</super> caf'#195#169' no'#194#160'break sp' +
    'litting no'#194#160'break letters<a name="here"/> '#10'}'#10'f|22|' +
    '0'#10'p|fontSize=8;leading=9.6;spaceAfter=6;endDots=.||fox letters' +
    #10'p|fontSize=10;leading=12.0;spaceAfter=6||table it'#10'p|fontSiz' +
    'e=10;leading=12.0;backColor=navy||<strike><i>internationalisation ' +
    'letters fox is over caf'#195#169' words to</i> is</strike> '#10'}'#10 +
    'f|22|1'#10'pre|fontSize=10;leading=12.0;textColor=green|line 0'#10 +
    '}'#10'f|22|2'#10'p|fontSize=8;leading=9.6||<b>3.14 lazy 3.14 repor' +
    'tlab no'#194#160'break page Typography Typography</b> '#10'}'#10'c' +
    '|23|0|paragraph'#10'f|23|1'#10'p|fontSize=15;leading=18.0||<super>' +
    'Quick</super><super>Typography internationalisation</super> it the' +
    ' 3.14 table words to of Quick '#10'}'#10'c|23|2|x'#10'c|24|0|lazy ' +
    'internationalisation~brown'#10'f|24|1'#10'p|fontSize=12;leading=14' +
    '.399999999999999||<u>lines the is</u> na'#195#175've Typography br' +
    'own splitting it in justification,<img src="pygold.png" width="9" ' +
    'height="7"/> '#10'p|fontSize=8;leading=9.6;spaceShrinkage=0||brown' +
    ' un'#194#173'be'#194#173'liev'#194#173'able brown reportlab &lt;ta' +
    'g&gt; letters na'#195#175've '#10'indent|10|5'#10'}'#10'f|24|2'#10 +
    'p|fontSize=12;leading=14.399999999999999;leftIndent=25;rightIndent' +
    '=15||no'#194#160'break no'#194#160'break'#10'p|fontSize=8;leading=' +
    '9.6||hy'#194#173'phen'#194#173'ation paper na'#195#175've letters ' +
    'jumps<img src="pygold.png" width="20" height="15" valign="-2"/> &l' +
    't;tag&gt; reportlab '#226#130#172'5 splitting it reportlab paper i' +
    's an na'#195#175've un'#194#173'be'#194#173'liev'#194#173'able no'#194 +
    #160'break an<onDraw name="dot" label="ab"/> table no'#194#160'brea' +
    'k over lazy reportlab Quick in justification, the'#10'p|fontSize=1' +
    '5;leading=18.0||3.14 hy'#194#173'phen'#194#173'ation reportlab of ' +
    'it un'#194#173'be'#194#173'liev'#194#173'able paragraph internatio' +
    'nalisation '#10'}'#10'}'#10'p|fontSize=12;leading=14.3999999999999' +
    '99||jumps<seq id="x"/> <u>an 3.14 Quick in brown</u> ';
    Sum: 'error: ValueError'),
    (Name: 'table54'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify||splitting un'#194#173'be'#194#173'liev'#194#173'able laz' +
    'y the jumps paragraph is and the Typography document splitting '#226 +
    #130#172'5 Quick na'#195#175've dog. document table document to lin' +
    'es over internationalisation document in table &amp; reportlab na'#195 +
    #175've splitting it paper justification, &amp; letters '#226#130#172 +
    '5 paper na'#195#175've hy'#194#173'phen'#194#173'ation an'#10'tabl' +
    'e|2|1|auto|auto|hAlign=RIGHT;longTableOptimize=0'#10'c|0|0|no'#194 +
    #160'break justification,~and'#10'f|1|0'#10'p|fontSize=10;leading=1' +
    '2.0;allowOrphans=1||<bullet color="red" indent="3">a<b>b</b></bull' +
    'et>3.14 to internationalisation it Typography &amp; dog. Typograph' +
    'y reportlab it table paper over it an words and brown '#226#130#172 +
    '5 the paragraph no'#194#160'break page table an'#10'indent|10|5'#10 +
    '}'#10'}';
    Sum: 'eba81fa05d984bb0ada3b9267dd934e9'),
    (Name: 'table55'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|2|auto|auto|splitInRow=1;spa' +
    'ceAfter=9'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,' +
    '-1,-1|MIDDLE'#10'o|ROWBACKGROUNDS|0,0,1,1|yellow None'#10'o|SPAN|1' +
    ',0,-1,1'#10'f|0|0'#10'p|fontSize=8;leading=9.6;alignment=center;al' +
    'lowOrphans=1||<a href="https://example.com/a" color="blue">reportl' +
    'ab an an</a> the andocument brown '#226#130#172'5 Quick to and '#10 +
    'p|fontSize=10;leading=12.0;alignment=justify||<nobr>is an hy'#194#173 +
    'phen'#194#173'ation internationalisation document paper na'#195#175 +
    've</nobr> '#10'p|fontSize=10;leading=12.0;alignment=justify;strike' +
    'Width=1;strikeOffset=2;strikeGap=2||is hy'#194#173'phen'#194#173'a' +
    'tion'#10'}'#10'f|0|1'#10'p|fontSize=10;leading=12.0;underlineWidth' +
    '=0.05*F||<i><font color="rgb(10,200,30)" size="-2">3.14 3.14</font' +
    '> paragraph</i> <link href="#here" underline="1" ucolor="blue">the' +
    ' Typography na'#195#175've</link>a of a Quick document jumps '#10'}' +
    #10'c|1|0|lazy table~paragraph'#10'c|1|1|x'#10'}'#10'p|fontSize=8;l' +
    'eading=9.6||justification, no'#194#160'break is table Quick no'#194 +
    #160'break un'#194#173'be'#194#173'liev'#194#173'able<img src="pygo' +
    'ld.png" width="10%" height="50%"/> ';
    Sum: '283d668b6345a317aa922e2ae76447b3'),
    (Name: 'table56'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|9|1|25%|auto|'#10'o|FONT|0,2,0' +
    ',4|Times-Roman|12|15'#10'o|FONT|0,0,-1,-1|Times-Roman|12|15'#10'o|' +
    'FONTNAME|0,0,-1,-1|Courier-Bold'#10'o|ROWBACKGROUNDS|0,0,0,1|red g' +
    'reen #336699'#10'o|BACKGROUND|0,0,-1,-1|HORIZONTAL2 yellow navy'#10 +
    'o|ROWBACKGROUNDS|0,4,0,5|red green navy'#10'o|DESTINATION|0,5,0,8|' +
    'here'#10'c|0|0|paragraph hy'#194#173'phen'#194#173'ation'#10'c|1|0' +
    '|56.2'#10'c|3|0|jumps'#10'c|4|0|x'#10'c|5|0|it &lt;tag&gt;~paragra' +
    'ph'#10'c|6|0|paragraph na'#195#175've'#10'c|7|0|page'#10'c|8|0|un'#194 +
    #173'be'#194#173'liev'#194#173'able and~&'#10'}'#10'p|fontSize=10;l' +
    'eading=12.0;fontName=Courier||paragraph to justification, brown ';
    Sum: '94114c6bbc3f9f0cc400d99aa0f7f89e'),
    (Name: 'table57'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|9|3|auto auto 30%|auto|repeatR' +
    'ows=1;longTableOptimize=0'#10'o|TEXTCOLOR|0,0,2,2|navy'#10'o|BACKG' +
    'ROUND|1,7,2,7|RADIALGRADIENT 0.5 0.5 0.7 width 0 white #336699'#10 +
    'o|INNERGRID|0,3,0,-1|0.25|None|1|3|1|3|'#10'o|GRID|1,6,2,7|0|#3366' +
    '99|-1||2|2|'#10'o|LINEBEFORE|0,0,-1,-1|3|None|-1||1|1|'#10'o|LINEB' +
    'EFORE|0,0,-1,-1|0.25|None|0|4 2|0|1|'#10'o|SPAN|2,6,-1,7'#10'c|0|0' +
    '|x'#10'f|0|1'#10'rule|40|1|red|LEFT'#10'}'#10'c|0|2|dog. an'#10'c|' +
    '1|0|words in'#10'c|1|1|41.7'#10'f|2|0'#10'p|fontSize=10;leading=12' +
    '.0||<i>the page</i> <font color="blue" size="0.2in">document table' +
    '</font> lines is reportlabin splitting paragraph is hy'#194#173'ph' +
    'en'#194#173'ation page it over<a name="here"/> '#10'}'#10'c|2|1|pa' +
    'ragraph the'#10'c|2|2|and'#10'f|3|0'#10'p|fontSize=10;leading=12.0' +
    ';strikeWidth=1;strikeOffset=2;strikeGap=2||brown hy'#194#173'phen'#194 +
    #173'ation caf'#195#169' lines over &lt;tag&gt; over it 3.14 words ' +
    'brown &amp; hy'#194#173'phen'#194#173'ation Quick in hy'#194#173'p' +
    'hen'#194#173'ation to paper an caf'#195#169' it of justification, ' +
    'brown the'#10'p|fontSize=15;leading=18.0||Typography na'#195#175'v' +
    'e &amp; paper no'#194#160'break letters paragraph a'#10'p|fontSize' +
    '=12;leading=14.399999999999999||is hy'#194#173'phen'#194#173'ation' +
    ' words splitting paragraph un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble <nobr>Typography internationalisation un'#194#173'be'#194#173'l' +
    'iev'#194#173'able</nobr> '#10'}'#10'c|3|1|3.14 no'#194#160'break'#10 +
    'f|3|2'#10'p|fontSize=10;leading=12.0;allowWidows=0||justification,' +
    ' reportlab &lt;tag&gt; justification, document na'#195#175've just' +
    'ification, hy'#194#173'phen'#194#173'ation paragraph words a parag' +
    'raph &amp; it a fox xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxx reportlab paragraph paper jumps page and a of caf'#195 +
    #169#10'}'#10'c|4|0|x'#10'c|4|2|and and~over'#10'f|5|0'#10'p|fontSi' +
    'ze=15;leading=18.0;alignment=right;firstLineIndent=12;autoLeading=' +
    'off||&lt;tag&gt; lines <u color="navy" width="0.1*F" offset="-0.2*' +
    'f" kind="double" gap="1"><strong><em>lazy words &lt;tag&gt; brown ' +
    'hy'#194#173'phen'#194#173'ation</em></strong> Quick</u>&lt;tag&gt;' +
    ' to un'#194#173'be'#194#173'liev'#194#173'able&alpha;&nbsp;&#65;&#' +
    'x42;&nosuch; <i>it &lt;tag&gt; na'#195#175've 3.14</i> '#10'}'#10'f' +
    '|5|1'#10'p|fontSize=10;leading=12.0;spaceAfter=9;bulletIndent=0;bu' +
    'lletAnchor=numeric;leftIndent=20|'#226#128#162'|jumps justificatio' +
    'n,'#10'}'#10'c|5|2|a~b~c~d'#10'c|6|1|caf'#195#169#10'c|7|0|jumps'#10 +
    'c|7|1|x'#10'c|7|2|75.7'#10'c|8|0|64.2'#10'c|8|1|table '#226#130#172 +
    '5'#10'c|8|2|x'#10'}'#10'p|fontSize=10;leading=12.0;spaceBefore=5||' +
    'table of internationalisation <i>lazy Typography</i> ';
    Sum: 'bf588933f7bac0f7d1c5321d9bfa0413'),
    (Name: 'table58'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|3|2|auto|auto|repeatRows=1;spl' +
    'itInRow=1;hAlign=LEFT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|VALIGN|0,0,-1,-1|MIDDLE'#10'o|VALIGN|1,0,1,0|MIDDLE'#10'o|BOTTOMP' +
    'ADDING|1,2,1,-1|1.5'#10'o|GRID|1,0,1,-1|1|rgb(10,200,30)|0||1|2|'#10 +
    'o|TOPPADDING|0,2,1,2|8'#10'o|BACKGROUND|0,1,0,1|HORIZONTAL2 yellow' +
    ' green'#10'o|BOX|0,0,-1,-1|0.25|blue|1||1|1|'#10'o|HREF|0,0,1,-1|h' +
    'ttps://example.com/t'#10'c|0|0|75.4'#10'c|0|1|justification, '#226 +
    #130#172'5~fox'#10'f|1|0'#10'p|fontSize=15;leading=18.0;alignment=j' +
    'ustify||<para align="right" fg="blue" size="9" lindent="+5">docume' +
    'nt an '#226#130#172'5 &amp; page<img src="pygold.png" width="20" h' +
    'eight="15" valign="3"/> </para>'#10'p|fontSize=10;leading=12.0;ali' +
    'gnment=justify||lazy xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxx splitting'#10'p|fontSize=10;leading=12.0||<link hr' +
    'ef="#here" underline="1" ucolor="#336699">dog. un'#194#173'be'#194 +
    #173'liev'#194#173'able &amp; no'#194#160'break caf'#195#169'</link' +
    '> '#10'}'#10'c|1|1|jumps &lt;tag&gt;'#10'f|2|0'#10'p|fontSize=8;le' +
    'ading=9.6;fontName=Courier||lazy na'#195#175've dog. caf'#195#169' ' +
    'in fox it an<seq id="x"/> '#10'}'#10'f|2|1'#10'table|2|2|auto|auto' +
    '|repeatRows=2'#10'o|OUTLINE|0,0,1,0|1|navy|0||2|1|2.5'#10'o|SPAN|0' +
    ',0,0,1'#10'o|SPAN|1,1,-1,1'#10'c|0|0|a~b~c~d'#10'c|0|1|hy'#194#173 +
    'phen'#194#173'ation brown~over'#10'c|1|0|Quick fox~justification,'#10 +
    'c|1|1|to lines'#10'}'#10'}'#10'}'#10'p|fontSize=15;leading=18.0;sp' +
    'aceAfter=6;autoLeading=off;justifyLastLine=3||an jumps xxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx it reportlab';
    Sum: '383fb6a5a909a4d93f2a77cd6e513304'),
    (Name: 'table59'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|2|4|60|auto|shadow=5 -5 grey w' +
    'hite 4;spaceAfter=9'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|V' +
    'ALIGN|1,1,2,1|TOP'#10'o|BACKGROUND|2,0,2,-1|HORIZONTAL2 yellow red' +
    #10'o|DESTINATION|0,0,-1,-1|here'#10'o|TOPPADDING|0,0,-1,-1|8'#10'o' +
    '|SPAN|0,1,2,1'#10'o|SPAN|3,1,-1,1'#10'c|0|1|page'#10'c|0|2|a~b~c~d' +
    #10'f|0|3'#10'p|fontSize=8;leading=9.6;justifyLastLine=3||splitting' +
    ' brown &lt;tag&gt; document Quick the in justification, abcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghij'#10'p|fontSize=15;leading=18.0;borderColor=#336699;' +
    'borderWidth=1.5;allowOrphans=1||of &lt;tag&gt; '#10'p|fontSize=10;' +
    'leading=12.0;spaceAfter=6;borderColor=navy;borderWidth=1.5;bulletI' +
    'ndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|<a href="mai' +
    'lto:a@example.com" color="green">over is lines to over Typography ' +
    'lines jumps</a> '#10'}'#10'c|1|0|x'#10'c|1|1|a~b~c~d'#10'f|1|2'#10 +
    'p|fontSize=10;leading=12.0||&amp; internationalisation abcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghij reportlab of over na'#195#175've fox paragraph'#10'}' +
    #10'c|1|3|reportlab jumps~page'#10'}';
    Sum: '9b929bcd2b6fc6aae5030754b6a3327b'),
    (Name: 'table60'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|25|2|auto|20 auto 20 20 auto 3' +
    '3.3 20 33.3 20 auto 33.3 20 auto auto auto 33.3 20 20 33.3 20 auto' +
    ' auto 20 auto 33.3|repeatRows=1;splitInRow=20;splitByRow=0'#10'o|V' +
    'ALIGN|0,0,-1,-1|MIDDLE'#10'o|VALIGN|0,11,1,18|MIDDLE'#10'o|LINEBEL' +
    'OW|0,0,-1,-1|0|None|-1||1|3|'#10'o|ALIGN|1,8,1,19|DECIMAL'#10'c|0|' +
    '0|0.7'#10'f|0|1'#10'p|fontSize=10;leading=12.0;borderPadding=1 2 3' +
    ' 4||3.14 Quick'#10'}'#10'c|1|0|over hy'#194#173'phen'#194#173'atio' +
    'n'#10'f|1|1'#10'p|fontSize=10;leading=12.0||jumps &lt;tag&gt; in i' +
    't '#226#130#172'5 an document un'#194#173'be'#194#173'liev'#194#173 +
    'able'#10'}'#10'c|2|0|a~b~c~d'#10'f|2|1'#10'p|fontSize=8;leading=9.' +
    '6;bulletIndent=4;bulletAnchor=middle;leftIndent=20|-|<i>page it</i' +
    '> '#10'p|fontSize=10;leading=12.0||caf'#195#169' it table reportla' +
    'b &lt;tag&gt; '#10'p|fontSize=15;leading=18.0;alignment=justify;li' +
    'nkUnderline=1||<b>&lt;tag&gt; justification, the of</b> reportlab ' +
    '3.14 Quick table '#226#130#172'5 brown letters document <u>lazy na' +
    #195#175've un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173'p' +
    'hen'#194#173'ation over 3.14 no'#194#160'break an</u> in table is ' +
    'an letters '#226#130#172'5 over and'#10'}'#10'f|3|0'#10'anchor|spo' +
    't'#10'}'#10'c|3|1|brown dog.~un'#194#173'be'#194#173'liev'#194#173 +
    'able'#10'f|4|0'#10'p|fontSize=15;leading=18.0;rightIndent=15;textC' +
    'olor=navy||an Quick WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'}'#10'c|' +
    '4|1|an'#10'f|5|0'#10'p|fontSize=10;leading=12.0||of to Quick xxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx an it page' +
    ' the it Quick caf'#195#169' to words of jumps to to words table wo' +
    'rds na'#195#175've a lines reportlab in Quick'#10'}'#10'c|5|1|no'#194 +
    #160'break lazy~a'#10'c|6|0|a~b~c~d'#10'f|6|1'#10'p|fontSize=8;lead' +
    'ing=9.6;alignment=justify;rightIndent=15;autoLeading=off||reportla' +
    'b document of is'#10'p|fontSize=15;leading=18.0;spaceBefore=12||<n' +
    'obr>hy'#194#173'phen'#194#173'ation Typography the</nobr>'#10'}'#10 +
    'c|7|0|splitting of~in'#10'f|7|1'#10'p|fontSize=8;leading=9.6;right' +
    'Indent=15;spaceAfter=6;underlineWidth=2;underlineOffset=-1;bulletI' +
    'ndent=0;bulletAnchor=middle;leftIndent=20|-|lazy over page justifi' +
    'cation, brown hy'#194#173'phen'#194#173'ation Typography splitting' +
    ' lazy lines Quick the of is words caf'#195#169' lazy international' +
    'isation justification, paragraph fox it &lt;tag&gt; in an lazy ove' +
    'r paper lines '#226#130#172'5 internationalisation Typography '#226 +
    #130#172'5 justification, lazy brown Quick is na'#195#175've paragr' +
    'aph 3.14 3.14 to un'#194#173'be'#194#173'liev'#194#173'able paper ' +
    'fox an paragraph lazy document in reportlab page brown jumps of WW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW page words page &lt;tag&gt;'#10'}'#10 +
    'c|8|0|dog. internationalisation~internationalisation'#10'c|8|1|'#226 +
    #130#172'5 no'#194#160'break'#10'c|9|0|43.0'#10'c|9|1|40.4'#10'c|10' +
    '|0|reportlab an~brown'#10'f|10|1'#10'p|fontSize=10;leading=12.0;au' +
    'toLeading=off;textColor=navy||a lines lines lazy Typography un'#194 +
    #173'be'#194#173'liev'#194#173'able lazy letters xxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'f|11|0'#10'in' +
    'dent|10|5'#10'}'#10'c|11|1|a reportlab~it'#10'f|12|0'#10'pre|fontS' +
    'ize=10;leading=12.0|line 0~  line 1'#10'p|fontSize=15;leading=18.0' +
    ';spaceAfter=9;allowWidows=0;linkUnderline=1;bulletIndent=4;bulletA' +
    'nchor=middle;leftIndent=20|'#226#128#162'|and splitting'#10'}'#10'c' +
    '|12|1|47.2'#10'c|13|0|x'#10'f|13|1'#10'p|fontSize=8;leading=9.6;sp' +
    'aceAfter=9||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW lazy over'#10'p|font' +
    'Size=10;leading=12.0;allowOrphans=1;endDots=.;bulletIndent=0;bulle' +
    'tAnchor=middle;leftIndent=20|'#226#128#162'|hy'#194#173'phen'#194#173 +
    'ation paper un'#194#173'be'#194#173'liev'#194#173'able is words no' +
    #194#160'break lines is is is Quick brown 3.14 the Typography an th' +
    'e the no'#194#160'break lazy letters lazy document it dog.'#10'}'#10 +
    'c|14|0|a~b~c~d'#10'c|14|1|lazy words'#10'c|15|0|&lt;tag&gt; brown~' +
    'over'#10'c|15|1|& &lt;tag&gt;~brown'#10'c|16|0|caf'#195#169' lines' +
    '~Quick'#10'c|16|1|33.9'#10'c|17|0|in caf'#195#169'~an'#10'c|17|1|i' +
    's'#10'f|18|0'#10'p|fontSize=12;leading=14.399999999999999;alignmen' +
    't=center||paragraph and'#10'p|fontSize=8;leading=9.6||in paper let' +
    'ters dog. Typography of caf'#195#169' fox dog. and un'#194#173'be'#194 +
    #173'liev'#194#173'able brown &amp; Typography Typography page un'#194 +
    #173'be'#194#173'liev'#194#173'able caf'#195#169' 3.14 over of 3.14' +
    ' jumps lines &lt;tag&gt;'#10'}'#10'c|18|1|a~b~c~d'#10'f|19|0'#10'p' +
    '|fontSize=10;leading=12.0;fontName=Courier;textColor=#336699;justi' +
    'fyBreaks=1;underlineOffset=-1||<i>and page the</i> <font face="Sym' +
    'bol">lazy it lazy brown over an '#226#130#172'5 reportlab</font><s' +
    'uper><strong><em>'#226#130#172'5 a fox</em></strong> document</sup' +
    'er> <a href="https://example.com/a" color="green">paper lines no'#194 +
    #160'break</a> jumps it reportlab un'#194#173'be'#194#173'liev'#194 +
    #173'able it it and&alpha;&nbsp;&#65;&#x42;&nosuch; un'#194#173'be'#194 +
    #173'liev'#194#173'able <strike>justification, table</strike> Quick' +
    ' brown 3.14 of Quick paper Typography to '#10'}'#10'c|19|1|reportl' +
    'ab'#10'c|20|0|x'#10'c|21|0|brown splitting'#10'f|21|1'#10'rule|40|' +
    '1|red|LEFT'#10'}'#10'c|22|0|fox is~splitting'#10'c|22|1|64.2'#10'c' +
    '|23|0|the'#10'c|23|1|letters lazy~table'#10'c|24|0|a~b~c~d'#10'c|2' +
    '4|1|un'#194#173'be'#194#173'liev'#194#173'able the'#10'}';
    Sum: 'error: ValueError'),
    (Name: 'table61'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||of brown '#226#130#172'5 it'#10'table|3|3|auto * auto|auto|h' +
    'Align=LEFT'#10'o|BACKGROUND|1,1,1,2|rgb(10,200,30)'#10'o|SPAN|1,0,' +
    '-1,0'#10'o|SPAN|1,2,-1,2'#10'c|0|0|x'#10'f|0|1'#10'p|fontSize=10;l' +
    'eading=12.0;alignment=left||of <super><a href="pdf:other.pdf" colo' +
    'r="rgb(10,200,30)">document lines Quick hy'#194#173'phen'#194#173'a' +
    'tion hy'#194#173'phen'#194#173'ation</a> a</super> <u><link href="' +
    '#here" underline="1" ucolor="green">un'#194#173'be'#194#173'liev'#194 +
    #173'able brown splitting</link> paragraph</u> <nobr>the a no'#194#160 +
    'break is fox</nobr> fox dog. page it over a document '#226#130#172 +
    '5document is reportlab paper<a name="here"/>'#10'table|2|2|auto|au' +
    'to|repeatRows=1;longTableOptimize=0'#10'o|GRID|0,1,0,1|0.25|#33669' +
    '9|2||1|1|2.5'#10'o|OUTLINE|0,0,-1,-1|0.25|blue|1||1|1|'#10'o|FONTN' +
    'AME|0,0,-1,-1|Courier-Bold'#10'o|OUTLINE|0,0,0,-1|1|None|2||-1|3|2' +
    '.5'#10'o|LEADING|0,0,1,0|16'#10'o|SPAN|1,1,-1,1'#10'c|0|0|and is'#10 +
    'f|0|1'#10'pre|fontSize=15;leading=18.0;alignment=justify;spaceAfte' +
    'r=9;strikeWidth=1;strikeOffset=2;strikeGap=2|line 0~  line 1~    l' +
    'ine 2~      line 3~        line 4~          line 5~            lin' +
    'e 6~              line 7'#10'}'#10'c|1|0|a~b~c~d'#10'f|1|1'#10'p|f' +
    'ontSize=10;leading=12.0;spaceBefore=12;bulletIndent=4;bulletAnchor' +
    '=middle;leftIndent=20|-|abcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghij fox caf'#195#169' ' +
    'to to caf'#195#169' no'#194#160'break na'#195#175've in the over u' +
    'n'#194#173'be'#194#173'liev'#194#173'able paragraph words in na'#195 +
    #175've Quick paragraph paragraph document Typography justification' +
    ', caf'#195#169' justification, letters the'#10'indent|10|5'#10'}'#10 +
    '}'#10'}'#10'c|0|2|a~b~c~d'#10'f|1|0'#10'p|fontSize=10;leading=12.0' +
    '||dog. table lines page Typography dog. na'#195#175've <link href=' +
    '"#here" underline="1" ucolor="navy">brown un'#194#173'be'#194#173'l' +
    'iev'#194#173'able over letters paragraph in</link><u color="rgb(10' +
    ',200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap="1">para' +
    'graph no'#194#160'break lines in is splitting lines over</u> <u co' +
    'lor="navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">an ' +
    'caf'#195#169' table of hy'#194#173'phen'#194#173'ation '#226#130#172 +
    '5 page &lt;tag&gt;</u> '#10'}'#10'c|1|2|a~b~c~d'#10'c|2|0|x'#10'f|' +
    '2|2'#10'rule|40|1|red|LEFT'#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table62'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;textTransform=lowercase;endDots=.||dog. &amp; hy'#194#173'phe' +
    'n'#194#173'ation the lines<br/>'#10'table|3|4|auto|auto|spaceBefor' +
    'e=7'#10'o|GRID|0,0,-1,-1|1|green|-1||0|1|1'#10'o|ROWBACKGROUNDS|0,' +
    '0,-1,-1|red green rgb(10,200,30)'#10'o|FONTNAME|2,0,2,-1|Courier-B' +
    'old'#10'o|LINEABOVE|0,1,3,2|1|None|1|4 2|1|1|2.5'#10'o|GRID|0,0,-1' +
    ',-1|3|None|2|4 2|0|1|2.5'#10'o|RIGHTPADDING|2,0,2,2|0'#10'f|0|0'#10 +
    'p|fontSize=12;leading=14.399999999999999;splitLongWords=0||justifi' +
    'cation, paper 3.14 dog. un'#194#173'be'#194#173'liev'#194#173'able' +
    ' splitting dog. in dog. to no'#194#160'break &lt;tag&gt; '#10'}'#10 +
    'c|0|1|hy'#194#173'phen'#194#173'ation document'#10'f|0|2'#10'p|fon' +
    'tSize=10;leading=12.0;alignment=center;bulletIndent=0;bulletAnchor' +
    '=numeric;leftIndent=20|12.5|<u>of Typography letters</u> <u color=' +
    '"#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1">Quic' +
    'k to</u>hy'#194#173'phen'#194#173'ation <b>splitting lines justifi' +
    'cation, internationalisation &amp;</b> justification, it un'#194#173 +
    'be'#194#173'liev'#194#173'able 3.14 na'#195#175've brown<strong><e' +
    'm>lines internationalisation paragraph splitting</em></strong> pap' +
    'er <i>is reportlab jumps un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e</i> '#10'p|fontSize=10;leading=12.0;alignment=left;splitLongWord' +
    's=0||na'#195#175've un'#194#173'be'#194#173'liev'#194#173'able caf' +
    #195#169' document Typography splitting &amp; it'#10'}'#10'c|0|3|a ' +
    '3.14~&'#10'f|1|0'#10'p|fontSize=10;leading=12.0||lines3.14 splitti' +
    'ng un'#194#173'be'#194#173'liev'#194#173'able it over an letters a' +
    ' document reportlab<a name="here"/> '#10'table|2|2|auto|auto|split' +
    'InRow=1;splitByRow=0'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|' +
    'VALIGN|0,0,-1,-1|TOP'#10'o|GRID|0,0,-1,-1|3|rgb(10,200,30)|-1|3|1|' +
    '2|1'#10'o|BACKGROUND|0,0,-1,-1|rgb(10,200,30)'#10'c|0|0|x'#10'f|0|' +
    '1'#10'p|fontSize=10;leading=12.0||page internationalisation and &a' +
    'mp; dog. Typography caf'#195#169' na'#195#175've 3.14 lazy<unichar' +
    ' code="0x20ac"/> '#10'p|fontSize=10;leading=12.0||fox letters lett' +
    'ers justification, in the 3.14 '#226#130#172'5 &lt;tag&gt; a no'#194 +
    #160'break justification, lazy '#226#130#172'5 and na'#195#175've u' +
    'n'#194#173'be'#194#173'liev'#194#173'able an in the paragraph dog.' +
    ' lazy paragraph dog.'#10'}'#10'c|1|0|the fox'#10'}'#10'}'#10'f|1|1' +
    #10'p|fontSize=12;leading=14.399999999999999;spaceAfter=6||and WWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWW fox na'#195#175've of no'#194#160'br' +
    'eak internationalisation document it caf'#195#169' of internationa' +
    'lisation 3.14 brown a paper no'#194#160'break justification, lazy ' +
    'splitting lines jumps is to table un'#194#173'be'#194#173'liev'#194 +
    #173'able'#10'p|fontSize=12;leading=14.399999999999999||lazy brown ' +
    'words jumps paragraph dog. <a href="document:here" color="rgb(10,2' +
    '00,30)">words to na'#195#175've</a> '#10'}'#10'c|1|2|paper na'#195 +
    #175've~the'#10'c|1|3|a~b~c~d'#10'c|2|0|37.5'#10'c|2|1|64.0'#10'f|2' +
    '|2'#10'p|fontSize=10;leading=12.0;allowWidows=0||un'#194#173'be'#194 +
    #173'liev'#194#173'able a table &lt;tag&gt; un'#194#173'be'#194#173 +
    'liev'#194#173'able'#10'}'#10'c|2|3|x'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table63'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|1|2|auto|auto|splitInRow=1'#10 +
    'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|TOPPADDING|1,0,1,0|8'#10'o' +
    '|SPAN|1,0,-1,0'#10'o|SPAN|0,0,0,0'#10'c|0|0|a~b~c~d'#10'c|0|1|x'#10 +
    '}';
    Sum: '67dfc37ef1e7e369e3b83f98a99f48a8'),
    (Name: 'table64'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;spaceAfte' +
    'r=9||is is table a reportlab internationalisation internationalisa' +
    'tion to words dog. the caf'#195#169' <nobr>no'#194#160'break no'#194 +
    #160'break fox na'#195#175've hy'#194#173'phen'#194#173'ation lazy ' +
    'hy'#194#173'phen'#194#173'ation</nobr> <link href="#here" underlin' +
    'e="1" ucolor="navy"><b>words page</b> brown</link> in caf'#195#169 +
    ' brown &amp; <super>an lazy words internationalisation hy'#194#173 +
    'phen'#194#173'ation in dog. and</super> letters<greek>abc</greek> ' +
    '<b>table justification, document no'#194#160'break and internation' +
    'alisation justification, lazy</b> '#10'table|1|1|50|auto|repeatRow' +
    's=0 2;hAlign=RIGHT'#10'o|VALIGN|0,0,0,0|MIDDLE'#10'o|BACKGROUND|0,' +
    '0,0,0|green'#10'o|TEXTCOLOR|0,0,0,0|blue'#10'o|SPAN|0,0,-1,0'#10'f' +
    '|0|0'#10'indent|10|5'#10'p|fontSize=15;leading=18.0;alignment=just' +
    'ify;fontName=Helvetica-Bold||&lt;tag&gt; '#226#130#172'5 na'#195#175 +
    've 3.14 <strong><em>brown document of letters table &amp; brown fo' +
    'x</em></strong> '#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table65'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|2|4|auto 71.3 * *|auto|hAlign=' +
    'RIGHT'#10'o|VALIGN|0,0,3,1|TOP'#10'o|BACKGROUND|0,0,2,0|HORIZONTAL' +
    '2 yellow blue'#10'o|FONTNAME|0,0,-1,-1|Courier-Bold'#10'o|BACKGROU' +
    'ND|0,0,-1,-1|VERTICAL2 red navy'#10'o|INNERGRID|2,1,2,1|1|red|1|4 ' +
    '2|0|1|'#10'o|LEADING|0,1,2,1|16'#10'f|0|0'#10'p|fontSize=10;leadin' +
    'g=12.0;underlineWidth=0.05*F;underlineOffset=-1;bulletIndent=4;bul' +
    'letAnchor=numeric;leftIndent=20|12.5|WWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWW and &amp;'#10'}'#10'c|0|1|a~b~c~d'#10'c|0|2|x'#10'c|0|3|a ove' +
    'r~&'#10'c|1|0|a~b~c~d'#10'c|1|2|justification, a'#10'c|1|3|x'#10'}';
    Sum: '5412a028d537981c4932fa665c43650b'),
    (Name: 'table66'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;rightInde' +
    'nt=10||<i>an letters</i><a href="https://example.com/a" color="nav' +
    'y">the &lt;tag&gt; it paragraph un'#194#173'be'#194#173'liev'#194#173 +
    'able</a> '#10'table|9|4|auto|auto|rowSplitRange=1 4'#10'o|GRID|0,0' +
    ',-1,-1|0.5|black|1||1|1|'#10'o|LINEABOVE|0,0,-1,-1|0.5|rgb(10,200,' +
    '30)|2||0|1|'#10'o|HREF|0,0,-1,-1|https://example.com/t'#10'o|OUTLI' +
    'NE|0,0,-1,-1|0.5|red|1|4 2|-1|2|2.5'#10'o|VALIGN|0,0,2,1|TOP'#10'o' +
    '|BOX|0,0,-1,-1|1|None|-1|4 2|2|1|'#10'o|FONT|0,0,-1,-1|Helvetica-B' +
    'old'#10'c|0|0|a~b~c~d'#10'c|0|1|Quick page'#10'c|0|2|x'#10'c|0|3|a' +
    '~b~c~d'#10'c|1|0|it it~&'#10'c|1|1|x'#10'c|1|2|letters is~'#226#130 +
    #172'5'#10'f|1|3'#10'p|fontSize=12;leading=14.399999999999999||line' +
    's the words '#226#130#172'5 splitting justification, dog. of &lt;t' +
    'ag&gt; letters page page the &lt;tag&gt; a 3.14 &lt;tag&gt; no'#194 +
    #160'break of dog. is page document in lazy abcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'j'#10'}'#10'f|2|0'#10'table|2|2|auto|auto|'#10'o|BOX|0,0,0,0|0.5|n' +
    'avy|2||1|3|1'#10'c|0|0|x'#10'c|0|1|na'#195#175've an~page'#10'c|1|' +
    '0|jumps splitting~in'#10'c|1|1|a~b~c~d'#10'}'#10'}'#10'c|2|1|x'#10 +
    'f|2|2'#10'p|fontSize=10;leading=12.0;borderColor=#336699;borderWid' +
    'th=1.5||<strong><em>&amp;</em></strong> '#226#130#172'5 in it line' +
    'sa lines letters words<seq id="x"/> '#10'p|fontSize=10;leading=12.' +
    '0;bulletIndent=4;bulletAnchor=start;leftIndent=20|12.5|brown &lt;t' +
    'ag&gt; '#10'}'#10'c|2|3|x'#10'c|3|0|Quick &lt;tag&gt;~the'#10'c|3|' +
    '1|table un'#194#173'be'#194#173'liev'#194#173'able~table'#10'c|3|2' +
    '|it'#10'f|3|3'#10'p|fontSize=10;leading=12.0||caf'#195#169' 3.14 a' +
    ' splitting fox table and '#226#130#172'5 page<seq id="x"/> '#10'p|' +
    'fontSize=10;leading=12.0||table Quick paragraph reportlab 3.14 lin' +
    'es table 3.14'#10'}'#10'c|4|0|paper Quick'#10'c|4|1|is page'#10'c|' +
    '4|2|the brown~dog.'#10'f|4|3'#10'p|fontSize=10;leading=12.0||<bull' +
    'et color="red" indent="3">a<b>b</b></bullet>justification, Typogra' +
    'phy internationalisation hy'#194#173'phen'#194#173'ation caf'#195#169 +
    ' words abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghij no'#194#160'break it'#10'rule|40|1' +
    '|red|LEFT'#10'}'#10'c|5|0|a~b~c~d'#10'c|5|1|18.3'#10'c|5|2|Quick'#10 +
    'c|5|3|a~b~c~d'#10'c|6|0|93.3'#10'f|6|1'#10'p|fontSize=10;leading=1' +
    '2.0;spaceShrinkage=0.1||<u><u>it internationalisation is and no'#194 +
    #160'break an</u> a</u> '#10'p|fontSize=15;leading=18.0;bulletInden' +
    't=4;bulletAnchor=middle;leftIndent=20|12.5|3.14 no'#194#160'break ' +
    '&lt;tag&gt; to document brown a and brown an letters is words docu' +
    'ment the Typography paper na'#195#175've &lt;tag&gt; words lazy hy' +
    #194#173'phen'#194#173'ation paper 3.14 in'#10'p|fontSize=10;leadin' +
    'g=12.0;spaceAfter=9||it abcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghij brown'#10'}'#10'f' +
    '|6|2'#10'p|fontSize=8;leading=9.6;rightIndent=15;justifyLastLine=3' +
    '||<span backColor="green">&amp; lazy and lines an &lt;tag&gt; Typo' +
    'graphy it</span> '#10'}'#10'c|6|3|x'#10'c|7|0|jumps splitting'#10'f' +
    '|7|1'#10'p|fontSize=12;leading=14.399999999999999;spaceBefore=12||' +
    'caf'#195#169' &lt;tag&gt; and words na'#195#175've lazy<img src="p' +
    'ygold.png" width="20" height="15" valign="text-top"/> <sub rise="3' +
    '" size="70%">letters</sub> <strong><em>un'#194#173'be'#194#173'lie' +
    'v'#194#173'able jumps it lines justification, lazy brown</em></str' +
    'ong>'#10'p|fontSize=10;leading=12.0;textColor=rgb(10,200,30)||<b>j' +
    'umps in Typography brown brown it</b>the '#226#130#172'5 words Qui' +
    'ck table<a name="here"/> '#10'p|fontSize=8;leading=9.6;alignment=j' +
    'ustify||un'#194#173'be'#194#173'liev'#194#173'able justification, ' +
    'document xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxx of page brown Typography in un'#194#173'be'#194#173'liev'#194#173 +
    'able paper dog. fox letters dog. an and &amp; letters no'#194#160'b' +
    'reak table internationalisation Typography paragraph paragraph is ' +
    'brown in lines the and'#10'}'#10'f|7|2'#10'p|fontSize=15;leading=1' +
    '8.0;underlineColor=navy;strikeColor=red||splitting hy'#194#173'phe' +
    'n'#194#173'ation it caf'#195#169' it &amp; '#226#130#172'5 dog. sp' +
    'litting jumps a caf'#195#169' a na'#195#175've &lt;tag&gt; reportl' +
    'ab caf'#195#169' a fox 3.14 page na'#195#175've internationalisati' +
    'on lazy Typography'#10'}'#10'c|7|3|80.2'#10'f|8|0'#10'p|fontSize=1' +
    '5;leading=18.0||Typography is words<img src="pygold.png" width="20' +
    '" height="15" valign="text-bottom"/><font face="times"><b>an the l' +
    'azy '#226#130#172'5 '#226#130#172'5 na'#195#175've dog.</b> caf'#195 +
    #169'</font> '#10'}'#10'f|8|1'#10'indent|10|5'#10'table|2|2|auto au' +
    'to|auto|splitInRow=20'#10'o|OUTLINE|0,0,-1,-1|0.5|red|1||2|1|'#10'o' +
    '|BACKGROUND|0,0,-1,-1|VERTICAL2 red blue'#10'o|SPAN|1,1,-1,1'#10'c' +
    '|0|0|a~b~c~d'#10'c|0|1|87.2'#10'c|1|0|a~b~c~d'#10'f|1|1'#10'p|font' +
    'Size=10;leading=12.0;alignment=justify||hy'#194#173'phen'#194#173'a' +
    'tion lazy'#10'}'#10'}'#10'p|fontSize=10;leading=12.0;borderColor=r' +
    'ed;borderWidth=1;borderRadius=3||paper 3.14 it dog. na'#195#175've' +
    ' Quick'#10'}'#10'c|8|2|a~b~c~d'#10'f|8|3'#10'p|fontSize=8;leading=' +
    '9.6||<u><strong><em>un'#194#173'be'#194#173'liev'#194#173'able ove' +
    'r jumps of an Typography</em></strong> page</u> in of '#226#130#172 +
    '5'#10'}'#10'}'#10'p|fontSize=10;leading=12.0||<b><nobr>page a &amp' +
    '; lines</nobr> paper</b>';
    Sum: 'error: LayoutError'),
    (Name: 'table67'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=8;leading=9.6||&amp; hy'#194 +
    #173'phen'#194#173'ation paragraph no'#194#160'break'#10'table|2|2|' +
    'auto auto|auto|splitInRow=1;hAlign=LEFT;longTableOptimize=0'#10'o|' +
    'GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|OUTLINE|0,sf,1,sf|0.25|None' +
    '|0|3|1|2|'#10'c|0|0|internationalisation in~brown'#10'c|0|1|28.3'#10 +
    'c|1|0|a~b~c~d'#10'c|1|1|a~b~c~d'#10'}'#10'p|fontSize=12;leading=14' +
    '.399999999999999;alignment=justify||<para align="right" fg="blue" ' +
    'size="9" lindent="+5">un'#194#173'be'#194#173'liev'#194#173'able n' +
    'o'#194#160'break a Typography</para>';
    Sum: '39d63871b82ba57d01f5eec41bf8d833'),
    (Name: 'table68'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|1|4|auto|auto|repeatRows=1;lon' +
    'gTableOptimize=0;spaceAfter=9'#10'o|LEADING|2,si,3,si|16'#10'o|LIN' +
    'EABOVE|3,0,3,0|0.25|None|2||1|2|2.5'#10'o|DESTINATION|0,0,-1,-1|he' +
    're'#10'o|FONT|0,0,-1,-1|Helvetica-Bold'#10'o|INNERGRID|0,0,-1,-1|3' +
    '|None|-1|4 2|1|3|1'#10'o|SPAN|2,0,-1,0'#10'f|0|0'#10'p|fontSize=8;' +
    'leading=9.6||is justification, caf'#195#169' caf'#195#169' reportl' +
    'ab internationalisation browncaf'#195#169' fox to letters '#226#130 +
    #172'5<seq/> '#10'p|fontSize=12;leading=14.399999999999999||of un'#194 +
    #173'be'#194#173'liev'#194#173'able abcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'p|' +
    'fontSize=10;leading=12.0||over over letters caf'#195#169' it words' +
    ' jumps lines lazy in internationalisation lines 3.14 and a '#10'}'#10 +
    'f|0|1'#10'p|fontSize=12;leading=14.399999999999999;alignment=justi' +
    'fy;firstLineIndent=12;underlineColor=red;strikeColor=red||<bullet ' +
    'color="red" indent="3">a<b>b</b></bullet><b>document a</b> <super>' +
    'lines</super> <nobr>an of</nobr> '#10'}'#10'f|0|2'#10'p|fontSize=8' +
    ';leading=9.6||<font color="red" size="7">un'#194#173'be'#194#173'l' +
    'iev'#194#173'able '#226#130#172'5 lines reportlab &amp; '#226#130#172 +
    '5 brown over</font> caf'#195#169' Typography &amp; table fox '#226 +
    #130#172'5 <strong><em><b>lazy</b> lazy</em></strong><i>na'#195#175 +
    've</i> na'#195#175've Typography an it lazy paragraph reportlab it' +
    ' a to justification, '#10'p|fontSize=10;leading=12.0||the is '#10'}' +
    #10'c|0|3|x'#10'}'#10'p|fontSize=12;leading=14.399999999999999;alig' +
    'nment=justify||un'#194#173'be'#194#173'liev'#194#173'able paper ju' +
    'stification, WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW words';
    Sum: '1ced37e80b5737e9cff14b412d357d4a'),
    (Name: 'table69'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||<bullet color="red" indent="3">a<b>b</b></bullet>letters ove' +
    'r xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx jum' +
    'ps a'#10'table|5|3|*|auto|repeatRows=2;splitInRow=1;cornerRadii=0 ' +
    '0 12 4'#10'o|BACKGROUND|0,0,-1,-1|LINEARGRADIENT 0.1 0.2 0.9 1 1 r' +
    'ed rgb(10,200,30)'#10'o|OUTLINE|0,0,-1,-1|3|None|-1||1|1|1'#10'o|N' +
    'OSPLIT|0,1,0,3'#10'c|0|0|letters no'#194#160'break~in'#10'f|0|1'#10 +
    'p|fontSize=10;leading=12.0;autoLeading=max||it splitting lazy lazy' +
    ' hy'#194#173'phen'#194#173'ation brown is is abcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hij'#10'}'#10'c|0|2|a~b~c~d'#10'c|1|0|internationalisation over'#10 +
    'f|1|1'#10'p|fontSize=10;leading=12.0;spaceAfter=6;borderPadding=3;' +
    'bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128#162'|<s' +
    'trong><em>internationalisation table reportlab</em></strong> <font' +
    ' face="Helvetica-Bold">un'#194#173'be'#194#173'liev'#194#173'able ' +
    '&lt;tag&gt; and</font><font color="green" size="+3">the reportlab ' +
    'brown</font> &lt;tag&gt; internationalisation &amp; lazy in docume' +
    'nt<a name="here"/> '#10'}'#10'c|1|2|no'#194#160'break paper'#10'c|' +
    '2|0|it dog.~to'#10'f|2|1'#10'p|fontSize=12;leading=14.399999999999' +
    '999;alignment=left;endDots=.||na'#195#175've and Quick '#226#130#172 +
    '5 reportlab jumps un'#194#173'be'#194#173'liev'#194#173'able an'#10 +
    'p|fontSize=10;leading=12.0||Quick hy'#194#173'phen'#194#173'ation'#10 +
    '}'#10'c|2|2|a~b~c~d'#10'c|3|0|57.2'#10'f|3|1'#10'p|fontSize=8;lead' +
    'ing=9.6;underlineColor=navy;strikeColor=red||'#226#130#172'5 table' +
    ' hy'#194#173'phen'#194#173'ation letters page internationalisation' +
    ' paper reportlab internationalisation na'#195#175've hy'#194#173'p' +
    'hen'#194#173'ation it table hy'#194#173'phen'#194#173'ation un'#194 +
    #173'be'#194#173'liev'#194#173'able dog. 3.14 paper paragraph &lt;t' +
    'ag&gt; hy'#194#173'phen'#194#173'ation an it the justification,'#10 +
    'p|fontSize=8;leading=9.6;autoLeading=off||un'#194#173'be'#194#173'l' +
    'iev'#194#173'able page paper 3.14 Typography lazy paragraph and <s' +
    'pan backColor="green"><strong><em>na'#195#175've in</em></strong> ' +
    'internationalisation</span> the lazy<img src="pygold.png" width="9' +
    '" height="7"/> is lazy reportlab hy'#194#173'phen'#194#173'ation<b' +
    'r/> <a href="mailto:a@example.com" color="#336699"><link href="#he' +
    're" underline="1" ucolor="#336699">justification, no'#194#160'brea' +
    'k justification, na'#195#175've splitting Quick paper</link> hy'#194 +
    #173'phen'#194#173'ation</a> lines is and &amp; splitting is'#10'in' +
    'dent|10|5'#10'}'#10'f|3|2'#10'indent|10|5'#10'p|fontSize=12;leadin' +
    'g=14.399999999999999||over caf'#195#169' over document of lazy &lt' +
    ';tag&gt; letters '#10'}'#10'c|4|0|splitting un'#194#173'be'#194#173 +
    'liev'#194#173'able~a'#10'c|4|1|x'#10'c|4|2|an letters~over'#10'}'#10 +
    'p|fontSize=10;leading=12.0||<strike><b>lines</b> na'#195#175've</s' +
    'trike>na'#195#175've splitting words na'#195#175've';
    Sum: '1d0814435f8c104ea44baa92c37cd30d'),
    (Name: 'table70'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|5|2|auto auto|auto|splitInRow=' +
    '1;splitByRow=0'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN' +
    '|0,0,-1,-1|MIDDLE'#10'o|LINEABOVE|1,0,1,-1|3|navy|1||2|1|1'#10'o|F' +
    'ONTSIZE|0,3,1,4|14'#10'o|FONT|1,0,1,4|Helvetica-Bold'#10'o|BACKGRO' +
    'UND|0,2,1,3|navy'#10'o|GRID|0,2,0,3|1|None|1||1|3|1'#10'o|LEFTPADD' +
    'ING|0,sf,1,sf|2'#10'o|BACKGROUND|0,0,-1,-1|green'#10'c|0|0|37.6'#10 +
    'c|1|0|65.8'#10'c|1|1|to'#10'f|2|1'#10'p|fontSize=12;leading=14.399' +
    '999999999999;spaceAfter=6||fox table justification, Quick page caf' +
    #195#169' table to xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxx'#10'}'#10'c|3|0|a justification,~lines'#10'c|3|1|a~b~' +
    'c~d'#10'f|4|0'#10'p|fontSize=10;leading=12.0||a reportlab na'#195#175 +
    've '#10'}'#10'c|4|1|splitting jumps~words'#10'}';
    Sum: '44caef2c184aee5cb97ced99c461b201'),
    (Name: 'table72'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|2|1|auto|auto|repeatRows=1;hAl' +
    'ign=LEFT'#10'o|LINEABOVE|0,0,0,1|0.5|None|2|4 2|0|1|'#10'o|INNERGR' +
    'ID|0,0,0,1|0.5|green|-1||2|2|'#10'o|LINEAFTER|0,0,-1,-1|0.5|rgb(10' +
    ',200,30)|2|3|0|1|'#10'o|LINEABOVE|0,0,-1,-1|0.5|rgb(10,200,30)|-1|' +
    '4 2|1|1|2.5'#10'o|LINEABOVE|0,0,-1,-1|0.5|red|2||1|1|'#10'o|ROWBAC' +
    'KGROUNDS|0,0,-1,-1|red green rgb(10,200,30)'#10'o|SPAN|0,0,-1,0'#10 +
    'f|0|0'#10'p|fontSize=8;leading=9.6||Quick lazy'#10'sp|0|5'#10'p|fo' +
    'ntSize=10;leading=12.0;leftIndent=25||<font face="Symbol">'#226#130 +
    #172'5 '#226#130#172'5 page brown paragraph &amp; to &amp;</font> '#10 +
    '}'#10'f|1|0'#10'p|fontSize=10;leading=12.0||&lt;tag&gt;<img src="p' +
    'ygold.png" width="9" height="7"/> Quick a a a in dog. <a href="htt' +
    'ps://example.com/a" color="rgb(10,200,30)">Quick a Quick lines to<' +
    '/a><i>caf'#195#169'</i> over words splitting lines table over Typo' +
    'graphy to is paragraph justification, dog. internationalisation '#10 +
    '}'#10'}';
    Sum: '1eb13cdaa28e5274651dc707137f222f'),
    (Name: 'table73'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|3|2|60|auto|splitInRow=1'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o' +
    '|LINEBEFORE|0,0,1,-1|0|navy|0||1|1|1'#10'o|LINEBELOW|0,0,-1,-1|0.2' +
    '5|green|1||-1|2|2.5'#10'o|BACKGROUND|1,si,1,si|RADIALGRADIENT 0.5 ' +
    '0.5 0.7 height 0 white navy'#10'o|BACKGROUND|0,0,-1,-1|VERTICAL re' +
    'd blue'#10'o|BACKGROUND|0,0,-1,-1|RADIALGRADIENT 0.5 0.5 0.7 min 0' +
    ' white green'#10'o|BOX|0,0,-1,-1|3|green|2|4 2|1|1|1'#10'o|SPAN|0,' +
    '0,-1,0'#10'c|0|0|x'#10'c|0|1|x'#10'c|1|0|a~b~c~d'#10'c|1|1|lines'#10 +
    'f|2|0'#10'p|fontSize=8;leading=9.6||<b>in of no'#194#160'break it ' +
    '&amp; an</b> words<seq/> Quick in page no'#194#160'break page in Q' +
    'uick '#226#130#172'53.14 hy'#194#173'phen'#194#173'ation of splitt' +
    'ing a brown hy'#194#173'phen'#194#173'ation to no'#194#160'break a' +
    ' document '#10'}'#10'f|2|1'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;borderPadding=1 2 3 4||it to words over Typography Quick pag' +
    'e paper Typography Typography words xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx table lines in Typography words Qui' +
    'ck letters of paper to the &lt;tag&gt; reportlab Typography'#10'}'#10 +
    '}'#10'p|fontSize=10;leading=12.0;leftIndent=25||lazy lazy lazy <li' +
    'nk href="#here" underline="1" ucolor="rgb(10,200,30)">brown</link>';
    Sum: '42befe37f331e9fca68b03ac92e2ffe0'),
    (Name: 'table75'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;leftIndent=25||and is &amp; paper over lazy &amp; &amp; Quick' +
    ' caf'#195#169' to caf'#195#169' caf'#195#169' hy'#194#173'phen'#194 +
    #173'ation justification, and letters Quick a hy'#194#173'phen'#194 +
    #173'ation over the over and &amp; 3.14 the paragraph justification' +
    ', it the abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghij reportlab letters page no'#194#160 +
    'break un'#194#173'be'#194#173'liev'#194#173'able an is &amp; 3.14'#10 +
    'table|3|4|* 71.3 auto *|auto|'#10'c|0|0|a~b~c~d'#10'f|0|1'#10'p|fo' +
    'ntSize=10;leading=12.0||justification, internationalisation Typogr' +
    'aphy and fox document Typography '#226#130#172'5 over reportlab br' +
    'own'#10'p|fontSize=8;leading=9.6||&amp; it brown internationalisat' +
    'ion to a<strong><em><i>reportlab reportlab un'#194#173'be'#194#173 +
    'liev'#194#173'able</i> fox</em></strong>Typography jumps it docume' +
    'nt dog. page<onDraw name="dot" label="ab"/> <nobr>3.14</nobr> caf'#195 +
    #169' documenta Quick in table lines Typography is the<onDraw name=' +
    '"dot" label="ab"/> '#10'p|fontSize=10;leading=12.0;firstLineIndent' +
    '=12||the dog. jumps &amp; letters na'#195#175've is to splitting u' +
    'n'#194#173'be'#194#173'liev'#194#173'able WWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWW justification, '#226#130#172'5 page &lt;tag&gt; hy'#194#173 +
    'phen'#194#173'ation Quick an letters brown &amp; internationalisat' +
    'ion Typography document un'#194#173'be'#194#173'liev'#194#173'able' +
    ' in'#10'}'#10'c|0|2|42.4'#10'c|1|0|a~b~c~d'#10'c|1|1|55.3'#10'c|1|' +
    '2|un'#194#173'be'#194#173'liev'#194#173'able it'#10'f|1|3'#10'p|fo' +
    'ntSize=8;leading=9.6;spaceBefore=5;spaceAfter=6;autoLeading=max;sp' +
    'aceShrinkage=0||brown words page letters an the Quick page<img src' +
    '="pygold.png" width="20" height="15" valign="baseline"/> brown doc' +
    'ument no'#194#160'break splitting &lt;tag&gt; Typography brown 3.1' +
    '4<unichar name="greek small letter alpha"/> '#10'}'#10'c|2|0|hy'#194 +
    #173'phen'#194#173'ation'#10'c|2|1|71.0'#10'c|2|2|a~b~c~d'#10'c|2|3' +
    '|75.2'#10'}'#10'p|fontSize=10;leading=12.0;bulletIndent=0;bulletAn' +
    'chor=end;leftIndent=20|-|reportlab internationalisation 3.14 and';
    Sum: 'error: LayoutError'),
    (Name: 'table76'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||over<uni' +
    'char code="0x20ac"/> Typography the splitting '#226#130#172'5 '#10 +
    'table|3|1|*|auto|splitInRow=1;hAlign=LEFT'#10'o|GRID|0,0,-1,-1|0.5' +
    '|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'c|0|0|caf'#195#169#10 +
    'c|2|0|to reportlab~brown'#10'}';
    Sum: 'c2a8b9078b0fdb74c07a60cbef542818'),
    (Name: 'table77'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||brown Qu' +
    'ick words of table of 3.14 paper '#10'table|2|1|*|auto|'#10'o|GRID' +
    '|0,0,-1,-1|0.5|black|1||1|1|'#10'c|0|0|no'#194#160'break'#10'}'#10 +
    'p|fontSize=15;leading=18.0;rightIndent=15;bulletIndent=4;bulletAnc' +
    'hor=start;leftIndent=20|-|na'#195#175've brown justification, WWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWW na'#195#175've';
    Sum: '6421bd643f5e6c91f42757df1720db8a'),
    (Name: 'table78'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||&lt;tag&' +
    'gt; the no'#194#160'break Quick of it over to of &lt;tag&gt; &amp;' +
    ' to lazy table of page Typography paper of paper paper it and hy'#194 +
    #173'phen'#194#173'ation paper jumps lazy xxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx '#226#130#172'5 of reportlab i' +
    'n Quick page Typography dog. table is the over internationalisatio' +
    'n'#10'table|1|4|auto auto * auto|auto|spaceBefore=7'#10'o|GRID|0,0' +
    ',-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|ALIGN' +
    '|1,0,2,0|LEFT'#10'o|VALIGN|0,0,1,0|TOP'#10'c|0|0|brown over~table'#10 +
    'c|0|1|'#226#130#172'5 lines'#10'c|0|2|a~b~c~d'#10'c|0|3|x'#10'}'#10 +
    'p|fontSize=10;leading=12.0;underlineWidth=0.05*F||it lines abcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghij to in';
    Sum: 'ce0bff9a49e3cb5a7ba005be23a87d56'),
    (Name: 'table79'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;allowWidows=0||Typography paper lazy it fox document splittin' +
    'g 3.14 '#10'table|25|3|* 50 *|auto|splitInRow=20;spaceAfter=9'#10'o' +
    '|ALIGN|0,13,1,-1|RIGHT'#10'o|SPAN|0,7,0,7'#10'o|SPAN|1,23,1,24'#10 +
    'o|SPAN|1,6,-1,7'#10'c|0|0|an paragraph'#10'f|0|1'#10'p|fontSize=10' +
    ';leading=12.0||jumps table the no'#194#160'break is'#10'rule|40|1|' +
    'red|LEFT'#10'}'#10'f|0|2'#10'sp|0|40'#10'}'#10'c|1|0|x'#10'c|1|1|p' +
    'aper a~splitting'#10'c|1|2|dog. lines~reportlab'#10'c|2|0|splittin' +
    'g to'#10'c|2|1|a~b~c~d'#10'c|2|2|of lines'#10'c|3|0|internationali' +
    'sation'#10'c|3|1|a~b~c~d'#10'c|3|2|80.0'#10'c|4|0|x'#10'c|4|2|un'#194 +
    #173'be'#194#173'liev'#194#173'able is~na'#195#175've'#10'c|5|0|x'#10 +
    'c|5|1|a of~jumps'#10'c|5|2|a~b~c~d'#10'f|6|1'#10'p|fontSize=15;lea' +
    'ding=18.0;leftIndent=25;spaceBefore=5||the &lt;tag&gt; jumps words' +
    ' over<unichar code="0x20ac"/> na'#195#175've &amp; lazy hy'#194#173 +
    'phen'#194#173'ation jumps Typography '#10'}'#10'c|6|2|a~b~c~d'#10'c' +
    '|7|0|caf'#195#169' na'#195#175've~caf'#195#169#10'f|7|1'#10'p|font' +
    'Size=10;leading=12.0||document is is table document page<b><link h' +
    'ref="#here" underline="1" ucolor="blue">lines &amp; lines to of le' +
    'tters</link> table</b> is Quick<greek>abc</greek> <sub rise="3" si' +
    'ze="70%">jumps</sub> <u color="blue" width="0.1*F" offset="-0.2*f"' +
    ' kind="double" gap="1">letters Typography hy'#194#173'phen'#194#173 +
    'ation</u> justification, internationalisation to reportlab documen' +
    't is<unichar code="0x20ac"/> <strike>internationalisation un'#194#173 +
    'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194#173'ation jus' +
    'tification, no'#194#160'break brown Quick</strike>'#10'p|fontSize=' +
    '12;leading=14.399999999999999;fontName=Times-Roman;bulletIndent=4;' +
    'bulletAnchor=start;leftIndent=20|'#226#128#162'|internationalisati' +
    'on 3.14 na'#195#175've to an of over &lt;tag&gt; lazy table paragr' +
    'aph paragraph no'#194#160'break '#226#130#172'5 an 3.14 caf'#195#169 +
    ' dog. paragraph page un'#194#173'be'#194#173'liev'#194#173'able no' +
    #194#160'break hy'#194#173'phen'#194#173'ation of paper'#10'p|fontS' +
    'ize=12;leading=14.399999999999999;borderColor=#336699;borderWidth=' +
    '1.5||an it the is brown xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxx over lazy Quick'#10'}'#10'c|7|2|brown justifica' +
    'tion,~paragraph'#10'c|8|0|x'#10'c|8|1|a brown'#10'c|8|2|x'#10'f|9|' +
    '0'#10'sp|0|40'#10'}'#10'c|9|1|a~b~c~d'#10'c|9|2|30.4'#10'c|10|0|a~' +
    'b~c~d'#10'c|10|1|page 3.14~of'#10'c|10|2|x'#10'c|11|0|splitting la' +
    'zy'#10'f|11|1'#10'p|fontSize=15;leading=18.0;textTransform=none||a' +
    'n lazy<b>in and words caf'#195#169' justification, justification, ' +
    'words hy'#194#173'phen'#194#173'ation</b> '#10'p|fontSize=10;leadi' +
    'ng=12.0||&amp; and un'#194#173'be'#194#173'liev'#194#173'able an o' +
    'f caf'#195#169#10'}'#10'c|11|2|paragraph &lt;tag&gt;~lines'#10'f|1' +
    '2|0'#10'p|fontSize=15;leading=18.0;backColor=#336699||fox is lines' +
    ' Typography of jumps to hy'#194#173'phen'#194#173'ation'#10'p|font' +
    'Size=10;leading=12.0;endDots= .||<para align="right" fg="blue" siz' +
    'e="9" lindent="+5">Quick is fox page Quick to document paragraph<i' +
    'mg src="pygold.png" width="20" height="15" valign="-2"/> lazy fox ' +
    'page and un'#194#173'be'#194#173'liev'#194#173'able &amp; <font co' +
    'lor="navy" size="-2">&lt;tag&gt; &lt;tag&gt; in</font>document pag' +
    'e Typography Quick brown a <b>&amp; splitting document to lines &a' +
    'mp;</b> </para>'#10'}'#10'c|12|1|fox letters~3.14'#10'c|12|2|x'#10 +
    'c|13|0|97.5'#10'c|13|1|x'#10'c|13|2|x'#10'c|14|0|dog. jumps'#10'c|' +
    '14|1|x'#10'c|14|2|Typography is'#10'c|15|0|over lines~over'#10'f|1' +
    '5|1'#10'anchor|spot'#10'}'#10'c|15|2|letters'#10'c|16|0|64.8'#10'c' +
    '|16|1|a'#10'c|16|2|dog. the~no'#194#160'break'#10'f|17|0'#10'p|fon' +
    'tSize=15;leading=18.0||over paragraph jumps justification, letters' +
    ' letters an xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxx brown'#10'}'#10'f|17|1'#10'p|fontSize=10;leading=12.0;space' +
    'Before=12||&amp; justification, paragraph page hy'#194#173'phen'#194 +
    #173'ation lazy hy'#194#173'phen'#194#173'ation table international' +
    'isation Quick the to na'#195#175've is in document &amp; na'#195#175 +
    've paper the na'#195#175've of in an internationalisation'#10'p|fo' +
    'ntSize=10;leading=12.0;bulletIndent=4;bulletAnchor=start;leftInden' +
    't=20|12.5|<font face="Helvetica-Bold">hy'#194#173'phen'#194#173'at' +
    'ion</font> <b>words</b><a href="mailto:a@example.com" color="rgb(1' +
    '0,200,30)">un'#194#173'be'#194#173'liev'#194#173'able in</a>table ' +
    'Typography<a name="here"/> of &amp; of dog. paper a pageQuick lazy' +
    ' page justification, it a paper in an splitting<strike>na'#195#175 +
    've</strike> <u color="#336699" width="0.1*F" offset="-0.2*f" kind=' +
    '"double" gap="1">letters lazy paragraph words paper</u> '#10'}'#10 +
    'c|17|2|letters'#10'c|18|0|17.8'#10'c|18|1|internationalisation is'#10 +
    'c|18|2|over an~jumps'#10'f|19|0'#10'p|fontSize=8;leading=9.6;space' +
    'After=9;justifyBreaks=1||paper the<seq id="x"/>words table Typogra' +
    'phy table jumps '#226#130#172'5 over and overpage document to the ' +
    'no'#194#160'break letters <span backColor="red">un'#194#173'be'#194 +
    #173'liev'#194#173'able Quick reportlab letters lazy &lt;tag&gt; Ty' +
    'pography words</span> '#10'}'#10'f|19|1'#10'p|fontSize=10;leading=' +
    '12.0;firstLineIndent=12;splitLongWords=0||fox caf'#195#169' lazy u' +
    'n'#194#173'be'#194#173'liev'#194#173'able table table fox '#226#130 +
    #172'5 lazy the Typography brown in lazy &amp; na'#195#175've Typog' +
    'raphy the justification, paragraph words splitting letters hy'#194 +
    #173'phen'#194#173'ation reportlab'#10'p|fontSize=12;leading=14.399' +
    '999999999999;spaceBefore=12||no'#194#160'break Typography fox para' +
    'graph it &lt;tag&gt; splitting words to is table internationalisat' +
    'ion Typography and Quick brown to dog. paper <strong><em><super>le' +
    'tters paper a words over paragraph a</super> na'#195#175've</em></' +
    'strong> '#10'}'#10'f|19|2'#10'p|fontSize=12;leading=14.39999999999' +
    '9999||words words in an table<img src="pygold.png" width="20" heig' +
    'ht="15" valign="text-bottom"/> <link href="#here" underline="1" uc' +
    'olor="green">a page justification, fox</link><i>justification, caf' +
    #195#169' na'#195#175've letters lines brown</i> &lt;tag&gt; 3.14 d' +
    'og.<br/> <font color="rgb(10,200,30)" size="14">reportlab paper re' +
    'portlab document na'#195#175've 3.14</font> <b>'#226#130#172'5 int' +
    'ernationalisation jumps table Quick to an</b> '#10'p|fontSize=15;l' +
    'eading=18.0||document splitting over fox letters<unichar code="0x2' +
    '0ac"/> of hy'#194#173'phen'#194#173'ation fox dog. splitting no'#194 +
    #160'break over table<img src="pygold.png" width="20" height="15" v' +
    'align="3"/> '#10'p|fontSize=10;leading=12.0||the paragraph Typogra' +
    'phy fox &lt;tag&gt; &lt;tag&gt; &amp; a'#10'}'#10'f|20|0'#10'p|fon' +
    'tSize=10;leading=12.0;bulletIndent=4;bulletAnchor=middle;leftInden' +
    't=20|12.5|lazy no'#194#160'break table <link href="#here" underlin' +
    'e="1" ucolor="navy">internationalisation &lt;tag&gt; Typography li' +
    'nes</link> in and is paper to page the of<img src="pygold.png"/> '#10 +
    '}'#10'c|20|1|x'#10'c|20|2|x'#10'f|21|0'#10'p|fontSize=10;leading=1' +
    '2.0;underlineOffset=-0.3*L||lazy paper table document table xxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx lazy fox an' +
    #10'}'#10'f|21|1'#10'p|fontSize=12;leading=14.399999999999999||<sub' +
    ' rise="3" size="70%"><font color="red" size="-2">caf'#195#169' hy'#194 +
    #173'phen'#194#173'ation</font> brown</sub>'#10'}'#10'f|21|2'#10'p|' +
    'fontSize=10;leading=12.0||<strike>paragraph '#226#130#172'5 fox in' +
    ' Quick caf'#195#169' dog. splitting</strike> an table lines brown ' +
    'paper is brown justification, &lt;tag&gt; &lt;tag&gt;<br/> it page' +
    ' the splitting Quick to jumps splitting no'#194#160'break splittin' +
    'g of '#226#130#172'5 '#10'p|fontSize=12;leading=14.399999999999999' +
    ';alignment=justify;fontName=Helvetica;firstLineIndent=12||to paper' +
    ' na'#195#175've caf'#195#169' paragraph letters and Typography &am' +
    'p; &amp; &amp; words Typography in jumps na'#195#175've &lt;tag&gt' +
    '; is caf'#195#169' reportlab over in splitting of hy'#194#173'phen' +
    #194#173'ation and lazy letters to xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxx words the Quick reportlab &amp; parag' +
    'raph reportlab is table brown over the &lt;tag&gt; the splitting d' +
    'ocument an it fox of Typography fox &amp; page Quick page an and i' +
    'nternationalisation Quick na'#195#175've'#10'p|fontSize=12;leading' +
    '=14.399999999999999||&amp; caf'#195#169'document document is jumps' +
    ' is 3.14 fox &amp; splitting is table an caf'#195#169' page<greek>' +
    'abc</greek>of internationalisation document document lines<seq/> w' +
    'ords to over hy'#194#173'phen'#194#173'ation '#10'}'#10'c|22|0|3.1' +
    '4 internationalisation~3.14'#10'f|22|1'#10'img|40|40|proportional|' +
    'CENTER'#10'}'#10'c|22|2|&lt;tag&gt;'#10'c|23|0|over reportlab'#10'f' +
    '|23|1'#10'img|40|40|proportional|LEFT'#10'sp|0|40'#10'p|fontSize=1' +
    '0;leading=12.0;spaceAfter=9||paragraph it &lt;tag&gt; Typography i' +
    't<img src="pygold.png" width="9" height="7"/>justification, and ta' +
    'ble justification, paper <super><u>paper Typography '#226#130#172'5' +
    ' jumps letters to 3.14</u> '#226#130#172'5</super> <u><b>no'#194#160 +
    'break to document the reportlab</b> Quick</u> <u><sub rise="3" siz' +
    'e="70%">3.14 Typography fox na'#195#175've in words</sub> brown</u' +
    '> '#10'}'#10'f|23|2'#10'p|fontSize=15;leading=18.0;spaceBefore=12|' +
    '|paragraph letters &amp; brown '#226#130#172'5 paragraph 3.14 jump' +
    's of &lt;tag&gt; justification, the no'#194#160'break page Typogra' +
    'phy un'#194#173'be'#194#173'liev'#194#173'able WWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWW justification, an paragraph 3.14 paper page Typogra' +
    'phy internationalisation the'#10'p|fontSize=8;leading=9.6||<bullet' +
    ' color="red" indent="3">a<b>b</b></bullet><i><a href="https://exam' +
    'ple.com/a" color="red">words it it internationalisation</a> letter' +
    's</i> '#10'}'#10'c|24|0|paragraph'#10'f|24|1'#10'p|fontSize=15;lea' +
    'ding=18.0;alignment=justify;allowWidows=0||<font color="blue" size' +
    '="14"><sub rise="3" size="70%">in is na'#195#175've to</sub> Typog' +
    'raphy</font>na'#195#175've no'#194#160'break hy'#194#173'phen'#194 +
    #173'ation <strong><em>it is jumps fox a justification, of</em></st' +
    'rong> Quick &amp; is Typography Typography no'#194#160'break <b><s' +
    'pan backColor="red">'#226#130#172'5 brown reportlab it the is</spa' +
    'n> justification,</b> '#10'p|fontSize=8;leading=9.6||3.14 '#226#130 +
    #172'5 table brown hy'#194#173'phen'#194#173'ation in words the and' +
    ' &lt;tag&gt; paragraph '#226#130#172'5 to over lazy<img src="pygol' +
    'd.png" width="9" height="7"/> <link href="#here" underline="1" uco' +
    'lor="blue"><super>hy'#194#173'phen'#194#173'ation jumps it interna' +
    'tionalisation</super> in</link> <nobr><span backColor="blue">over ' +
    'document</span> justification,</nobr> <i>reportlab to of</i>paper ' +
    'lazy dog. reportlab reportlab no'#194#160'break words'#10'p|fontSi' +
    'ze=10;leading=12.0||and and an splitting<unichar code="0x20ac"/><u' +
    ' color="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="' +
    '1">to brown dog. letters paragraph it</u> '#10'}'#10'c|24|2|6.6'#10 +
    '}';
    Sum: '94a05f6325b5da257d883a338f7bc699'),
    (Name: 'table80'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|1|4|*|auto|repeatRows=1;shadow' +
    '=5 -5 grey white 4'#10'o|GRID|0,0,-1,-1|0.25|green|2||2|1|'#10'o|V' +
    'ALIGN|0,0,1,0|MIDDLE'#10'o|HREF|0,0,3,-1|https://example.com/t'#10 +
    'o|BOX|0,sl,3,sl|0|red|-1||2|1|1'#10'o|BACKGROUND|0,0,0,0|LINEARGRA' +
    'DIENT 0.1 0.2 0.9 1 1 red green'#10'o|LINEAFTER|0,0,-1,-1|0.5|navy' +
    '|1|4 2|-1|1|'#10'f|0|0'#10'p|fontSize=10;leading=12.0;alignment=ce' +
    'nter;underlineColor=red;strikeColor=red||&lt;tag&gt; reportlab caf' +
    #195#169'<onDraw name="dot" label="ab"/> '#10'}'#10'c|0|1|reportlab' +
    ' document'#10'f|0|2'#10'p|fontSize=8;leading=9.6;spaceBefore=5||<b' +
    'ullet color="red" indent="3">a<b>b</b></bullet>&lt;tag&gt; &lt;tag' +
    '&gt; <b>&lt;tag&gt; words</b><i>un'#194#173'be'#194#173'liev'#194#173 +
    'able internationalisation an table Quick to</i> '#10'}'#10'c|0|3|c' +
    'af'#195#169' a'#10'}'#10'p|fontSize=8;leading=9.6;allowWidows=0;ju' +
    'stifyBreaks=1;bulletIndent=0;bulletAnchor=middle;leftIndent=20|12.' +
    '5|page 3.14 to of';
    Sum: '3fd77d991c631d0604a722446e7b4fd5'),
    (Name: 'table82'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify;bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128 +
    #162'|Quick a and 3.14 caf'#195#169' Typography fox paper 3.14 na'#195 +
    #175've page dog. un'#194#173'be'#194#173'liev'#194#173'able intern' +
    'ationalisation splitting 3.14 internationalisation no'#194#160'bre' +
    'ak fox reportlab reportlab of<unichar code="0x20ac"/> brown paper ' +
    'na'#195#175've 3.14 a <font color="#336699" size="+3">over reportl' +
    'ab paragraph un'#194#173'be'#194#173'liev'#194#173'able internatio' +
    'nalisation no'#194#160'break</font> splitting to internationalisat' +
    'ion letters <font color="red" size="7"><a href="mailto:a@example.c' +
    'om" color="green">to the lazy 3.14 and Quick caf'#195#169'</a> caf' +
    #195#169'</font> '#10'table|5|3|auto|20 33.3 auto auto 33.3|splitIn' +
    'Row=20;spaceBefore=7'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|' +
    'VALIGN|0,0,-1,-1|MIDDLE'#10'o|ALIGN|0,1,0,-1|CENTER'#10'o|LINEABOV' +
    'E|0,4,1,4|0|None|-1||1|1|1'#10'o|LINEBEFORE|0,0,-1,-1|0.25|red|0|3' +
    '|1|2|2.5'#10'c|0|0|3.14 letters'#10'c|0|1|60.7'#10'c|0|2|of &lt;ta' +
    'g&gt;~reportlab'#10'c|1|0|document un'#194#173'be'#194#173'liev'#194 +
    #173'able'#10'f|1|1'#10'p|fontSize=15;leading=18.0||in Typography o' +
    'f page and Typography no'#194#160'break splitting WWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWW it &lt;tag&gt; 3.14 internationalisation no'#194 +
    #160'break the to the no'#194#160'break of justification, letters t' +
    'he justification, to hy'#194#173'phen'#194#173'ation an'#10'}'#10'f' +
    '|1|2'#10'p|fontSize=8;leading=9.6;backColor=navy||reportlab hy'#194 +
    #173'phen'#194#173'ation of paper '#226#130#172'5 is document is no' +
    #194#160'break Typography of in table fox words to na'#195#175've o' +
    'f table na'#195#175've lazy 3.14 fox letters page'#10'}'#10'c|2|0|' +
    'an words~it'#10'c|2|1|a~b~c~d'#10'c|2|2|words lines'#10'c|3|0|brow' +
    'n and'#10'f|3|1'#10'p|fontSize=10;leading=12.0||in in words paragr' +
    'aph the brown paper it '#10'}'#10'f|3|2'#10'table|2|2|auto|auto|sp' +
    'litInRow=20'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BACKGROUN' +
    'D|0,0,-1,-1|VERTICAL red blue'#10'o|LINEABOVE|1,0,1,-1|0.25|None|-' +
    '1||1|1|'#10'o|SPAN|0,1,-1,1'#10'o|SPAN|0,0,-1,0'#10'f|0|0'#10'anch' +
    'or|spot'#10'p|fontSize=12;leading=14.399999999999999||internationa' +
    'lisation &lt;tag&gt; un'#194#173'be'#194#173'liev'#194#173'able an' +
    ' un'#194#173'be'#194#173'liev'#194#173'able Quick &lt;tag&gt; an d' +
    'ocument Typography jumps of '#226#130#172'5 words reportlab '#226#130 +
    #172'5 dog. brown lazy lines words 3.14 Typography an justification' +
    ','#10'}'#10'f|0|1'#10'p|fontSize=10;leading=12.0||paragraph the '#226 +
    #130#172'5 lines and justification, 3.14 and 3.14 over paper the it' +
    ' of lazy jumps in Typography '#226#130#172'5 &lt;tag&gt; Typograph' +
    'y caf'#195#169' over letters in'#10'}'#10'c|1|0|jumps splitting'#10 +
    'c|1|1|Quick page~document'#10'}'#10'}'#10'c|4|0|42.0'#10'c|4|2|int' +
    'ernationalisation hy'#194#173'phen'#194#173'ation'#10'}';
    Sum: '0392fd96571fb0c082318c2e768b8e14'),
    (Name: 'table83'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|2|* auto|auto|'#10'o|ROWBACK' +
    'GROUNDS|0,0,-1,-1|yellow None'#10'o|FONTSIZE|0,1,1,3|14'#10'o|GRID' +
    '|1,0,1,2|0|green|-1||1|3|2.5'#10'o|LINEBELOW|0,0,0,1|0|None|-1|3|1' +
    '|2|'#10'o|LINEABOVE|0,0,1,1|0.5|None|1||2|1|2.5'#10'o|ALIGN|0,0,-1' +
    ',-1|LEFT'#10'o|BACKGROUND|0,0,1,4|rgb(10,200,30)'#10'o|SPAN|0,1,-1' +
    ',1'#10'c|0|1|no'#194#160'break'#10'f|1|0'#10'p|fontSize=12;leading' +
    '=14.399999999999999;autoLeading=max;borderColor=blue;borderWidth=1' +
    '.5||it an'#10'}'#10'f|1|1'#10'p|fontSize=15;leading=18.0||<bullet ' +
    'color="red" indent="3">a<b>b</b></bullet><i>and internationalisati' +
    'on</i> <u color="#336699" width="0.1*F" offset="-0.2*f" kind="doub' +
    'le" gap="1"><font face="Helvetica-Bold">brown jumps caf'#195#169' ' +
    '&amp; and paper justification,</font> in</u>'#10'}'#10'f|2|0'#10's' +
    'p|0|5'#10'p|fontSize=15;leading=18.0||'#226#130#172'5 brown un'#194 +
    #173'be'#194#173'liev'#194#173'able brown reportlab caf'#195#169' <' +
    'strong><em>dog. in Quick in a justification, justification,</em></' +
    'strong> '#10'p|fontSize=12;leading=14.399999999999999;borderPaddin' +
    'g=1 2 3 4||<u color="blue" width="0.1*F" offset="-0.2*f" kind="dou' +
    'ble" gap="1">over lazy words it internationalisation</u>table &amp' +
    '; fox Quick lines<img src="pygold.png"/> <strong><em>it no'#194#160 +
    'break lazy na'#195#175've 3.14</em></strong> <span backColor="navy' +
    '"><link href="#here" underline="1" ucolor="navy">over table table ' +
    'splitting un'#194#173'be'#194#173'liev'#194#173'able na'#195#175'v' +
    'e justification, hy'#194#173'phen'#194#173'ation</link> &amp;</spa' +
    'n> <a href="https://example.com/a" color="green"><strike>3.14 inte' +
    'rnationalisation internationalisation caf'#195#169' splitting</str' +
    'ike> &lt;tag&gt;</a> '#10'}'#10'c|2|1|a~b~c~d'#10'f|3|0'#10'p|font' +
    'Size=12;leading=14.399999999999999||&lt;tag&gt; justification, fox' +
    ' '#10'}'#10'c|3|1|64.2'#10'c|4|1|and and~3.14'#10'}'#10'p|fontSize' +
    '=10;leading=12.0;alignment=center||is no'#194#160'break a in dog. ' +
    'to fox &amp; ';
    Sum: '4a0ea98805d202eb6d985296f9a20200'),
    (Name: 'table84'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||<font co' +
    'lor="#336699" size="0.2in">brown 3.14</font>lines of to &amp; 3.14' +
    ' paperjumps document<img src="pygold.png" width="10%" height="50%"' +
    '/>reportlab is Quick caf'#195#169' hy'#194#173'phen'#194#173'ation' +
    ' Quick 3.14 hy'#194#173'phen'#194#173'ation brown '#226#130#172'5 ' +
    'lazy<greek>abc</greek> a over Typography a <strike>an Quick to tab' +
    'le &amp; splitting</strike> an justification, &amp; dog. <span bac' +
    'kColor="navy">&lt;tag&gt; lazy hy'#194#173'phen'#194#173'ation &lt' +
    ';tag&gt; to</span> '#10'table|1|2|auto|auto|repeatRows=1'#10'o|GRI' +
    'D|0,0,-1,-1|0.5|black|1||1|1|'#10'o|ROWBACKGROUNDS|1,-2,1,-1|blue'#10 +
    'o|VALIGN|0,0,0,0|MIDDLE'#10'o|GRID|0,0,1,0|3|rgb(10,200,30)|1|4 2|' +
    '-1|3|'#10'f|0|0'#10'p|fontSize=8;leading=9.6;rightIndent=10;spaceB' +
    'efore=12;textColor=rgb(10,200,30)||<i><u color="navy" width="0.1*F' +
    '" offset="-0.2*f" kind="double" gap="1">un'#194#173'be'#194#173'li' +
    'ev'#194#173'able is</u> words</i>'#10'}'#10'f|0|1'#10'p|fontSize=1' +
    '0;leading=12.0;fontName=Helvetica;spaceAfter=6;textColor=rgb(10,20' +
    '0,30);borderPadding=2 5||reportlab<img src="pygold.png" width="20"' +
    ' height="15" valign="baseline"/>fox paper in is over over un'#194#173 +
    'be'#194#173'liev'#194#173'able words a is justification, lazy tabl' +
    'e <sub rise="3" size="70%"><u color="green" width="0.1*F" offset="' +
    '-0.2*f" kind="double" gap="1">un'#194#173'be'#194#173'liev'#194#173 +
    'able Quick</u> justification,</sub> over it a brown brown of justi' +
    'fication, is <a href="#here" color="#336699"><i>to words internati' +
    'onalisation lines caf'#195#169' '#226#130#172'5 no'#194#160'break ' +
    'and</i> paper</a> <strike>lines internationalisation a a table</st' +
    'rike>splitting is in Quick caf'#195#169' an hy'#194#173'phen'#194#173 +
    'ation and <b>letters lines table lazy and caf'#195#169' splitting<' +
    '/b> <nobr>the &lt;tag&gt; Typography paper</nobr> fox caf'#195#169 +
    ' Quick '#226#130#172'5 brown caf'#195#169' '#10'}'#10'}';
    Sum: '4478dd6bab02cc93db67d50c52c1dddb'),
    (Name: 'table86'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=4;bulletAnchor=numeric;leftIndent=20|'#226#128#162'|a jumps le' +
    'tters to justification, '#226#130#172'5 '#226#130#172'5 internatio' +
    'nalisation justification, is jumps reportlab paper 3.14 it hy'#194 +
    #173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able' +
    ' jumps Typography the paper the &lt;tag&gt; is paper Quick reportl' +
    'ab dog. words justification, internationalisation of over splittin' +
    'g 3.14 Quick lazy '#226#130#172'5 jumps a'#10'table|1|2|auto|auto|' +
    'repeatRows=1;splitInRow=1'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|LINE' +
    'BEFORE|0,0,-1,-1|0.5|None|1||1|3|'#10'o|BACKGROUND|0,0,1,0|HORIZON' +
    'TAL2 yellow green'#10'o|LINEBELOW|0,0,-1,-1|1|blue|2||0|1|2.5'#10'o' +
    '|SPAN|0,0,-1,0'#10'c|0|0|a~b~c~d'#10'c|0|1|justification, over~int' +
    'ernationalisation'#10'}';
    Sum: 'd88478aa0c4962ae65b2fdfd215d3ce5'),
    (Name: 'table87'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|25|2|auto|auto|repeatRows=1;sp' +
    'litInRow=1'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|FONT|0,17,1,21|Time' +
    's-Roman|12|15'#10'o|BACKGROUND|0,5,1,15|green'#10'o|BACKGROUND|0,0' +
    ',-1,-1|LINEARGRADIENT 0.1 0.2 0.9 1 1 red #336699'#10'o|DESTINATIO' +
    'N|0,0,-1,-1|here'#10'o|BOX|0,13,0,21|0.25|#336699|2|3|2|3|2.5'#10'o' +
    '|COLBACKGROUNDS|0,0,-1,-1|navy'#10'o|ALIGN|0,0,-1,-1|DECIMAL'#10'c' +
    '|0|0|x'#10'c|0|1|words'#10'c|1|0|internationalisation'#10'c|1|1|x'#10 +
    'c|2|0|a~b~c~d'#10'c|2|1|x'#10'c|3|0|splitting dog.~words'#10'c|3|1' +
    '|justification, in'#10'c|4|0|a~b~c~d'#10'c|4|1|a~b~c~d'#10'f|5|0'#10 +
    'table|2|2|auto|25|repeatRows=1;splitInRow=1'#10'o|GRID|0,0,-1,-1|0' +
    '.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|SPAN|1,1,-1,1' +
    #10'c|0|0|92.4'#10'c|0|1|55.3'#10'c|1|0|x'#10'c|1|1|justification, ' +
    'over'#10'}'#10'p|fontSize=15;leading=18.0;spaceBefore=12;bulletInd' +
    'ent=4;bulletAnchor=start;leftIndent=20|'#226#128#162'|is table and' +
    ' Typography a the paper fox'#10'p|fontSize=15;leading=18.0||<i><fo' +
    'nt color="blue" size="0.2in">Typography justification, page docume' +
    'nt '#226#130#172'5 dog.</font> it</i> '#10'}'#10'f|5|1'#10'p|fontS' +
    'ize=8;leading=9.6||dog. &amp; &amp; Quick is paragraph it words do' +
    'g. caf'#195#169' no'#194#160'break letters of the abcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghij document 3.14 table to of lines to over &amp; letters doc' +
    'ument'#10'p|fontSize=12;leading=14.399999999999999||<u color="gree' +
    'n" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><b>document' +
    ' caf'#195#169' splitting lines Quick caf'#195#169'</b> is</u> <i><' +
    'b>&amp; paper in</b> no'#194#160'break</i><super>page</super> Typo' +
    'graphy caf'#195#169' &lt;tag&gt;Typography document<super>letters<' +
    '/super> Quick no'#194#160'break Typography oftolazy the<img src="p' +
    'ygold.png" width="20" height="15" valign="bottom"/> <strike><span ' +
    'backColor="blue">paragraph paragraph dog. internationalisation</sp' +
    'an> 3.14</strike> '#10'}'#10'c|6|0|page Typography~in'#10'c|6|1|77' +
    '.0'#10'c|7|0|67.3'#10'c|7|1|a~b~c~d'#10'c|8|1|of fox~the'#10'f|9|0' +
    #10'p|fontSize=10;leading=12.0;fontName=Helvetica||caf'#195#169' ta' +
    'ble page Quick paragraph it fox lazy splitting &lt;tag&gt; un'#194 +
    #173'be'#194#173'liev'#194#173'able it over no'#194#160'break fox o' +
    'f fox internationalisation letters un'#194#173'be'#194#173'liev'#194 +
    #173'able fox over document no'#194#160'break &lt;tag&gt;'#10'}'#10 +
    'c|9|1|caf'#195#169' hy'#194#173'phen'#194#173'ation'#10'c|10|0|a~b' +
    '~c~d'#10'c|10|1|a~b~c~d'#10'c|11|0|x'#10'c|11|1|to Quick~in'#10'f|' +
    '12|0'#10'p|fontSize=8;leading=9.6;spaceBefore=5||<i><link href="#h' +
    'ere" underline="1" ucolor="#336699">&amp; lines paper</link> in</i' +
    '><span backColor="blue">brown over un'#194#173'be'#194#173'liev'#194 +
    #173'able paper reportlab dog. splitting</span> of caf'#195#169'na'#195 +
    #175've &lt;tag&gt; caf'#195#169' Quick fox letters <sub rise="3" s' +
    'ize="70%">paper it lazy &lt;tag&gt; 3.14 Typography 3.14 &lt;tag&g' +
    't;</sub> '#10'indent|10|5'#10'}'#10'c|13|0|x'#10'c|13|1|a~b~c~d'#10 +
    'f|14|0'#10'table|2|2|30% *|auto|'#10'o|HREF|0,0,1,1|https://exampl' +
    'e.com/t'#10'o|ALIGN|0,0,-1,-1|DECIMAL'#10'o|SPAN|0,0,0,0'#10'o|SPA' +
    'N|0,1,0,1'#10'f|0|0'#10'p|fontSize=12;leading=14.399999999999999;r' +
    'ightIndent=15;backColor=rgb(10,200,30)||splitting reportlab'#10'p|' +
    'fontSize=10;leading=12.0;leftIndent=10||<super>paper and 3.14 an p' +
    'aper letters in</super>'#10'}'#10'f|0|1'#10'p|fontSize=10;leading=' +
    '12.0||brown page na'#195#175've the Typography page 3.14 caf'#195#169 +
    ' un'#194#173'be'#194#173'liev'#194#173'able reportlab dog. &amp; o' +
    'f fox paragraph an hy'#194#173'phen'#194#173'ation lines un'#194#173 +
    'be'#194#173'liev'#194#173'able lazy letters fox an reportlab 3.14'#10 +
    'p|fontSize=12;leading=14.399999999999999||&lt;tag&gt; Quick'#10'}'#10 +
    'f|1|0'#10'p|fontSize=8;leading=9.6||brown splitting'#10'}'#10'c|1|' +
    '1|68.8'#10'}'#10'p|fontSize=10;leading=12.0||<nobr><font color="na' +
    'vy" size="7">reportlab over letters Quick page fox</font> dog.</no' +
    'br> paper letters '#226#130#172'5 table fox lazy&alpha;&nbsp;&#65;' +
    '&#x42;&nosuch;<a href="pdf:other.pdf" color="blue">&amp; 3.14 &lt;' +
    'tag&gt; page</a> &amp; 3.14 letters jumps lines na'#195#175've jus' +
    'tification, <font color="green" size="14"><font color="red" size="' +
    '0.2in">reportlab '#226#130#172'5 is</font> letters</font>'#10'}'#10 +
    'c|14|1|a~b~c~d'#10'c|15|0|a~b~c~d'#10'c|15|1|x'#10'c|16|0|caf'#195 +
    #169' &lt;tag&gt;~&lt;tag&gt;'#10'c|16|1|fox letters'#10'c|17|0|na'#195 +
    #175've paragraph~jumps'#10'c|17|1|42.8'#10'f|18|0'#10'p|fontSize=1' +
    '0;leading=12.0||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW &amp; and'#10'}'#10 +
    'f|18|1'#10'p|fontSize=12;leading=14.399999999999999||<font face="H' +
    'elvetica-Bold">paper page reportlab caf'#195#169'</font> '#10'}'#10 +
    'c|19|0|x'#10'f|19|1'#10'p|fontSize=10;leading=12.0;underlineWidth=' +
    '2||in justification, reportlab paper over page un'#194#173'be'#194 +
    #173'liev'#194#173'able jumps dog. na'#195#175've lazy lazy page na' +
    #195#175've a an abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghij of Quick it justification' +
    ', brown reportlab words 3.14 &lt;tag&gt;'#10'p|fontSize=10;leading' +
    '=12.0||justification, and hy'#194#173'phen'#194#173'ation over '#10 +
    '}'#10'c|20|0|x'#10'c|20|1|a~b~c~d'#10'c|21|0|words'#10'f|21|1'#10'p' +
    '|fontSize=12;leading=14.399999999999999;bulletIndent=0;bulletAncho' +
    'r=end;leftIndent=20|'#226#128#162'|paragraph fox dog. reportlab an' +
    'd reportlab words abcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghij of'#10'}'#10'c|22|0|'#226 +
    #130#172'5 and'#10'f|22|1'#10'p|fontSize=8;leading=9.6;justifyBreak' +
    's=1;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162 +
    '|paper caf'#195#169' &lt;tag&gt; letters WWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWW lines &amp; an and &lt;tag&gt; the un'#194#173'be'#194#173 +
    'liev'#194#173'able &lt;tag&gt; table table letters and it words in' +
    'ternationalisation paper letters '#226#130#172'5 &lt;tag&gt; caf'#195 +
    #169' reportlab'#10'}'#10'c|23|0|x'#10'c|23|1|no'#194#160'break'#10 +
    'c|24|0|81.4'#10'f|24|1'#10'p|fontSize=8;leading=9.6;spaceShrinkage' +
    '=0.1||internationalisation table '#226#130#172'5 no'#194#160'break' +
    ' paragraph paper paragraph paper justification, dog. reportlab in ' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghij Quick and internationalisation brown docu' +
    'ment a un'#194#173'be'#194#173'liev'#194#173'able na'#195#175've T' +
    'ypography &amp; lazy it Quick'#10'}'#10'}'#10'p|fontSize=8;leading' +
    '=9.6||'#226#130#172'5 is &amp; '#226#130#172'5 reportlab lines&alp' +
    'ha;&nbsp;&#65;&#x42;&nosuch; ';
    Sum: 'error: ValueError'),
    (Name: 'table88'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;spaceShri' +
    'nkage=0||3.14letters lines justification, an brown 3.14 and lazy h' +
    'y'#194#173'phen'#194#173'ation no'#194#160'break to it paper<unich' +
    'ar name="greek small letter alpha"/> paragraph &lt;tag&gt; dog. li' +
    'nes &lt;tag&gt; 3.14 paper a 3.14is no'#194#160'break<seq id="x"/>' +
    ' <super>the of an &lt;tag&gt; and letters</super> document caf'#195 +
    #169' a document paper no'#194#160'break <span backColor="blue">an ' +
    'caf'#195#169' caf'#195#169' splitting</span>'#10'table|2|1|auto|25' +
    '|hAlign=LEFT'#10'o|ALIGN|0,0,0,-1|RIGHT'#10'o|VALIGN|0,sf,0,sf|BOT' +
    'TOM'#10'c|0|0|0.8'#10'c|1|0|na'#195#175've reportlab'#10'}';
    Sum: 'c4442c837b14ff3eae08aba664138d60'),
    (Name: 'table89'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||<para al' +
    'ign="right" fg="blue" size="9" lindent="+5">&lt;tag&gt; lines<seq ' +
    'id="x"/> <link href="#here" underline="1" ucolor="red">to fox '#226 +
    #130#172'5 of over splitting justification,</link><b>paper reportla' +
    'b splitting hy'#194#173'phen'#194#173'ation in splitting '#226#130 +
    #172'5 document</b><i>reportlab reportlab reportlab jumps an</i>Qui' +
    'ck document<a name="here"/> document &lt;tag&gt;<br/> <span backCo' +
    'lor="#336699">document caf'#195#169' hy'#194#173'phen'#194#173'ati' +
    'on internationalisation</span> <b>and is brown splitting words</b>' +
    ' <u><u>reportlab a paper justification, fox the</u> paragraph</u><' +
    '/para>'#10'table|1|1|auto|auto|repeatRows=1'#10'o|GRID|0,0,0,-1|0.' +
    '25|red|1||-1|2|'#10'o|BACKGROUND|0,0,0,0|VERTICAL2 red #336699'#10 +
    'o|BACKGROUND|0,0,0,0|red'#10'o|BACKGROUND|0,sl,0,sl|#336699'#10'o|' +
    'VALIGN|0,0,0,0|TOP'#10'o|VALIGN|0,0,0,0|BOTTOM'#10'o|DESTINATION|0' +
    ',0,-1,-1|here'#10'c|0|0|dog. internationalisation'#10'}';
    Sum: 'b591463a024c8d0b2414b546d30ffd04'),
    (Name: 'table90'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|9|1|50|auto|'#10'o|FONT|0,1,0,' +
    '4|Times-Roman|12|15'#10'o|BACKGROUND|0,0,-1,-1|HORIZONTAL2 yellow ' +
    'navy'#10'o|LINEABOVE|0,2,0,6|0|rgb(10,200,30)|0|4 2|1|1|2.5'#10'o|' +
    'BACKGROUND|0,3,0,-1|RADIALGRADIENT 0.5 0.5 0.7 height 0 white gree' +
    'n'#10'o|SPAN|0,8,-1,8'#10'f|0|0'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;autoLeading=max||<super>&lt;tag&gt; splitting reportlab' +
    ' fox no'#194#160'break dog.</super> '#10'}'#10'f|1|0'#10'p|fontSiz' +
    'e=10;leading=12.0;rightIndent=10;firstLineIndent=-8||<bullet color' +
    '="red" indent="3">a<b>b</b></bullet><strike><font face="Courier">j' +
    'umps &lt;tag&gt; lines reportlab</font> &lt;tag&gt;</strike><span ' +
    'backColor="green">&lt;tag&gt; paragraph</span> <sub rise="3" size=' +
    '"70%">page &lt;tag&gt; document table no'#194#160'break '#226#130#172 +
    '5 and</sub> Quick it Typography <super>it it lazy and a</super> le' +
    'tters justification, letters an dog. in '#226#130#172'5&alpha;&nbs' +
    'p;&#65;&#x42;&nosuch; '#10'p|fontSize=12;leading=14.39999999999999' +
    '9||<strike>hy'#194#173'phen'#194#173'ation &amp;</strike> <span ba' +
    'ckColor="red"><i>caf'#195#169' over an is</i> caf'#195#169'</span>' +
    ' <link href="#here" underline="1" ucolor="blue">an a</link><span b' +
    'ackColor="green">reportlab a brown paper</span>the in &lt;tag&gt; ' +
    #226#130#172'5<img src="pygold.png"/> <link href="#here" underline=' +
    '"1" ucolor="#336699">page splitting of na'#195#175've 3.14 the par' +
    'agraph</link> un'#194#173'be'#194#173'liev'#194#173'able hy'#194#173 +
    'phen'#194#173'ation dog. '#10'}'#10'f|2|0'#10'p|fontSize=10;leadin' +
    'g=12.0||brown and'#10'p|fontSize=15;leading=18.0||<nobr><strong><e' +
    'm>is</em></strong> jumps</nobr> <super>jumps document reportlab pa' +
    'per na'#195#175've splitting caf'#195#169' internationalisation</s' +
    'uper> '#10'table|2|2|* 30%|auto|splitInRow=20;shadow=5 -5 grey whi' +
    'te 4;spaceAfter=9'#10'o|BOX|0,0,1,1|1|red|0|3|0|1|2.5'#10'o|GRID|0' +
    ',0,-1,-1|0.25|blue|1||1|1|2.5'#10'o|BACKGROUND|1,1,1,1|RADIALGRADI' +
    'ENT 0.5 0.5 0.7 height 0 white green'#10'o|BOTTOMPADDING|0,1,1,1|1' +
    '.5'#10'o|GRID|0,0,-1,-1|3|blue|-1||1|2|2.5'#10'c|0|0|jumps caf'#195 +
    #169'~paper'#10'c|0|1|table words'#10'c|1|0|x'#10'c|1|1|page hy'#194 +
    #173'phen'#194#173'ation~document'#10'}'#10'}'#10'f|3|0'#10'list|bu' +
    'lletType=I;leftIndent=25;start=6'#10'item|7|'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;textColor=green||<bullet color="red" inden' +
    't="3">a<b>b</b></bullet>over justification, jumps &amp; paper in o' +
    'f words '#10'}'#10'p|fontSize=10;leading=12.0;spaceAfter=6||lazy b' +
    'rown no'#194#160'break'#10'item|7|'#10'p|fontSize=10;leading=12.0;' +
    'borderPadding=1 2 3 4||<bullet color="red" indent="3">a<b>b</b></b' +
    'ullet>reportlab jumps a table xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxx in brown'#10'p|fontSize=8;leading=9.6;tex' +
    'tColor=green||<super>paper and in Quick na'#195#175've is paragrap' +
    'h</super> '#10'p|fontSize=10;leading=12.0||<u><span backColor="gre' +
    'en">jumps document un'#194#173'be'#194#173'liev'#194#173'able na'#195 +
    #175've '#226#130#172'5</span> is</u><a href="https://example.com/a' +
    '" color="navy">letters</a> '#10'}'#10'item||'#10'p|fontSize=10;lea' +
    'ding=12.0;spaceBefore=12||dog. paragraph dog. page reportlab in'#10 +
    '}'#10'p|fontSize=12;leading=14.399999999999999;firstLineIndent=-8;' +
    'bulletIndent=0;bulletAnchor=start;leftIndent=20|'#226#128#162'|wor' +
    'ds fox '#226#130#172'5 to dog. brown to Typography un'#194#173'be'#194 +
    #173'liev'#194#173'able no'#194#160'break over lazy reportlab a bro' +
    'wn'#10'}'#10'p|fontSize=12;leading=14.399999999999999;spaceAfter=9' +
    ';bulletIndent=4;bulletAnchor=start;leftIndent=20|-|caf'#195#169' a' +
    'nd lines of in of WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW &amp; na'#195#175 +
    've'#10'p|fontSize=10;leading=12.0||paper hy'#194#173'phen'#194#173 +
    'ation is a 3.14 jumps document an'#10'}'#10'f|4|0'#10'p|fontSize=1' +
    '2;leading=14.399999999999999;spaceAfter=9;bulletIndent=0;bulletAnc' +
    'hor=start;leftIndent=20|-|a words it splitting Typography is inter' +
    'nationalisation dog. the &lt;tag&gt; &lt;tag&gt; '#226#130#172'5 h' +
    'y'#194#173'phen'#194#173'ation &lt;tag&gt; &amp; an reportlab is &' +
    'amp; the splitting paper it page un'#194#173'be'#194#173'liev'#194 +
    #173'able'#10'}'#10'c|5|0|x'#10'c|6|0|x'#10'f|7|0'#10'p|fontSize=10' +
    ';leading=12.0;leftIndent=10||<bullet color="red" indent="3">a<b>b<' +
    '/b></bullet>WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW fox justification,'#10 +
    'p|fontSize=10;leading=12.0||justification, to letters lines 3.14&a' +
    'lpha;&nbsp;&#65;&#x42;&nosuch; in justification, reportlab page wo' +
    'rds'#10'}'#10'f|8|0'#10'p|fontSize=15;leading=18.0;borderColor=nav' +
    'y;borderWidth=1.5;bulletIndent=4;bulletAnchor=middle;leftIndent=20' +
    '|-|<font face="Helvetica-Bold">lazy Quick lazy</font> '#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table91'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|5|1|auto|auto|splitInRow=1;sha' +
    'dow=5 -5 grey white 4'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o' +
    '|VALIGN|0,0,-1,-1|TOP'#10'o|LINEBELOW|0,2,0,4|0|#336699|1||1|1|2.5' +
    #10'o|LINEABOVE|0,0,0,0|0|None|-1|4 2|1|1|1'#10'o|BACKGROUND|0,sl,0' +
    ',sl|navy'#10'o|BOX|0,0,-1,-1|3|green|0|3|1|2|'#10'o|OUTLINE|0,0,-1' +
    ',-1|0.5|red|0|3|1|1|1'#10'o|SPAN|0,2,-1,4'#10'c|0|0|a~b~c~d'#10'c|' +
    '1|0|75.7'#10'c|2|0|to words'#10'f|3|0'#10'p|fontSize=8;leading=9.6' +
    ';fontName=Times-Roman;rightIndent=15||<i><strong><em>splitting to ' +
    'document Quick a</em></strong> internationalisation</i> <link href' +
    '="#here" underline="1" ucolor="blue">na'#195#175've to</link>split' +
    'ting paper table in '#10'p|fontSize=10;leading=12.0;fontName=Couri' +
    'er||to in fox over<seq id="x"/> &lt;tag&gt; of lines lazy na'#195#175 +
    've an wordsfox an na'#195#175've a splitting a tablesplitting an o' +
    'ver '#226#130#172'5 document letters and brown reportlab reportlab' +
    ' an justification, caf'#195#169'<img src="pygold.png" width="9" he' +
    'ight="7"/> '#10'}'#10'c|4|0|na'#195#175've'#10'}'#10'p|fontSize=12' +
    ';leading=14.399999999999999;bulletIndent=0;bulletAnchor=middle;lef' +
    'tIndent=20|-|<u color="blue" width="0.1*F" offset="-0.2*f" kind="d' +
    'ouble" gap="1">na'#195#175've lines</u>no'#194#160'break of report' +
    'lab to un'#194#173'be'#194#173'liev'#194#173'able paper paper';
    Sum: '8cf0660082d1bf3fe89bedb9aa438b1f'),
    (Name: 'table92'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||document' +
    ' lines reportlab 3.14 '#10'table|2|1|*|auto|'#10'o|GRID|0,0,-1,-1|' +
    '0.5|black|1||1|1|'#10'o|DESTINATION|0,0,-1,-1|here'#10'o|BACKGROUN' +
    'D|0,0,-1,-1|rgb(10,200,30)'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|GRID|0' +
    ',0,0,0|1|rgb(10,200,30)|0||1|1|'#10'f|0|0'#10'anchor|spot'#10'p|fo' +
    'ntSize=10;leading=12.0;leftIndent=10;textTransform=lowercase||line' +
    's fox over words jumps internationalisation of words'#10'p|fontSiz' +
    'e=15;leading=18.0;fontName=Courier||<sub rise="3" size="70%"><span' +
    ' backColor="blue">in the paragraph to reportlab</span> Quick</sub>' +
    'brown the letters a over jumps<a name="here"/><u><i>of in justific' +
    'ation, and fox Quick '#226#130#172'5 dog.</i> no'#194#160'break</u' +
    '><super>hy'#194#173'phen'#194#173'ation</super> over hy'#194#173'p' +
    'hen'#194#173'ation Quick is <u color="red" width="0.1*F" offset="-' +
    '0.2*f" kind="double" gap="1">fox Quick Typography reportlab 3.14 T' +
    'ypography and lazy</u> '#10'}'#10'c|1|0|50.0'#10'}'#10'p|fontSize=' +
    '10;leading=12.0;textColor=red;spaceShrinkage=0.1;underlineWidth=0.' +
    '05*F||lines lazy 3.14 hy'#194#173'phen'#194#173'ation ';
    Sum: '426e2d7fa0b72486734d57ff068e58c5'),
    (Name: 'table93'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=0;bulletAnchor=end;leftIndent=20|-|reportlab &amp; 3.14 &lt;ta' +
    'g&gt; jumps Typography no'#194#160'break is fox<strong><em><i>na'#195 +
    #175've un'#194#173'be'#194#173'liev'#194#173'able caf'#195#169' na' +
    #195#175've jumps</i> 3.14</em></strong><u>lazy lazy lines paper pa' +
    'per internationalisation an</u> <i>paper hy'#194#173'phen'#194#173 +
    'ation internationalisation hy'#194#173'phen'#194#173'ation page ov' +
    'er is jumps</i> letters paragraph document dog. documentis paper l' +
    'azy<seq/>Quick <i>no'#194#160'break Quick lines un'#194#173'be'#194 +
    #173'liev'#194#173'able</i>'#10'table|3|3|auto|auto|'#10'o|INNERGRI' +
    'D|1,1,2,-1|1|None|0||1|1|2.5'#10'o|BACKGROUND|0,0,-1,-1|#336699'#10 +
    'o|BACKGROUND|1,1,2,2|blue'#10'o|FONT|0,0,2,2|Times-Roman|12|15'#10 +
    'o|LINEABOVE|1,0,2,-1|0.25|None|1||0|1|'#10'o|BOX|0,0,-1,-1|0|rgb(1' +
    '0,200,30)|0|4 2|-1|2|2.5'#10'o|SPAN|2,2,-1,2'#10'o|SPAN|1,0,1,2'#10 +
    'c|0|0|x'#10'c|0|1|in over~a'#10'c|0|2|caf'#195#169#10'c|1|1|report' +
    'lab fox'#10'c|1|2|letters paper'#10'f|2|0'#10'p|fontSize=15;leadin' +
    'g=18.0||internationalisation justification, document lines words f' +
    'ox &lt;tag&gt; the'#10'p|fontSize=12;leading=14.399999999999999;al' +
    'ignment=left;splitLongWords=0||<bullet color="red" indent="3">a<b>' +
    'b</b></bullet>the <strike>no'#194#160'break dog. internationalisat' +
    'ion lines</strike>is letters dog. to paper and and jumps <i>in na'#195 +
    #175've is in caf'#195#169' and over dog.</i> <super>'#226#130#172'5' +
    ' the &lt;tag&gt; document</super> '#10'p|fontSize=10;leading=12.0;' +
    'spaceBefore=12;allowWidows=0;textTransform=uppercase||justificatio' +
    'n, Typography and document hy'#194#173'phen'#194#173'ation to fox ' +
    'of over is &amp; and brown reportlab paragraph letters internation' +
    'alisation na'#195#175've paragraph '#226#130#172'5 lines internati' +
    'onalisation over 3.14 letters'#10'}'#10'c|2|1|57.9'#10'c|2|2|an it' +
    #10'}'#10'p|fontSize=8;leading=9.6||<b><i>no'#194#160'break paragra' +
    'ph justification, caf'#195#169'</i> a</b>';
    Sum: 'error: LayoutError'),
    (Name: 'table95'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||<u color' +
    '="blue" width="0.1*F" offset="-0.2*f" kind="double" gap="1">to</u>' +
    ' <i>justification, in fox the</i> '#10'table|2|1|auto|auto|spaceBe' +
    'fore=7'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|GRID|0,0,-1,-1' +
    '|3|rgb(10,200,30)|0|3|1|3|'#10'o|BOTTOMPADDING|0,0,-1,-1|1.5'#10'o' +
    '|FONTNAME|0,0,0,0|Courier-Bold'#10'o|BACKGROUND|0,0,-1,-1|HORIZONT' +
    'AL2 yellow green'#10'o|GRID|0,1,0,1|0.5|blue|0|3|2|1|'#10'o|SPAN|0' +
    ',0,-1,1'#10'c|0|0|a~b~c~d'#10'f|1|0'#10'p|fontSize=15;leading=18.0' +
    '||lines words paragraph paper letters table<unichar code="0x20ac"/' +
    '> <u>Typography</u> <font face="Helvetica-Bold">words Typography j' +
    'umps 3.14 '#226#130#172'5 over</font> <u color="#336699" width="0.' +
    '1*F" offset="-0.2*f" kind="double" gap="1"><link href="#here" unde' +
    'rline="1" ucolor="red">to</link> paragraph</u> <sub rise="3" size=' +
    '"70%">brown internationalisation un'#194#173'be'#194#173'liev'#194 +
    #173'able</sub> <super><font color="rgb(10,200,30)" size="-2">is a ' +
    '3.14 an paper lines</font> hy'#194#173'phen'#194#173'ation</super>' +
    '<strong><em><sub rise="3" size="70%">Quick an</sub> un'#194#173'be' +
    #194#173'liev'#194#173'able</em></strong> '#10'p|fontSize=10;leadin' +
    'g=12.0;alignment=justify;spaceAfter=9;autoLeading=off;textColor=#3' +
    '36699;allowWidows=0||in reportlab paragraph Typography '#10'p|font' +
    'Size=15;leading=18.0;alignment=justify;spaceAfter=6;backColor=rgb(' +
    '10,200,30)||paragraph un'#194#173'be'#194#173'liev'#194#173'able c' +
    'af'#195#169' Quick in hy'#194#173'phen'#194#173'ation xxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx to 3.14'#10'}'#10 +
    '}';
    Sum: '1077155bdd790b59e6ae6c3d4cd2e67e'),
    (Name: 'table96'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=8;leading=9.6;alignment=l' +
    'eft||and caf'#195#169' splitting and'#10'table|3|3|auto auto 30%|a' +
    'uto|repeatRows=1;splitInRow=1'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|SPA' +
    'N|1,2,-1,2'#10'o|SPAN|0,1,0,2'#10'f|0|0'#10'p|fontSize=8;leading=9' +
    '.6||<sub rise="3" size="70%">reportlab over page caf'#195#169' and' +
    ' paragraph an</sub> '#10'}'#10'c|0|1|table'#10'f|0|2'#10'p|fontSiz' +
    'e=8;leading=9.6;justifyLastLine=3;bulletIndent=0;bulletAnchor=star' +
    't;leftIndent=20|-|table paragraph'#10'p|fontSize=15;leading=18.0;f' +
    'ontName=Helvetica-Bold;leftIndent=10;rightIndent=15;spaceAfter=9;s' +
    'plitLongWords=0;underlineOffset=-0.3*L;bulletIndent=4;bulletAnchor' +
    '=start;leftIndent=20|-|lines &amp; the fox page justification, lin' +
    'es lines paragraph paragraph reportlab page page of in a caf'#195#169 +
    ' document WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW table Quick lines caf'#195 +
    #169' justification, table &lt;tag&gt; paragraph page over na'#195#175 +
    've words it caf'#195#169' paragraph it paragraph brown dog. brown ' +
    'jumps fox caf'#195#169' brown na'#195#175've an dog. table paper 3' +
    '.14 an no'#194#160'break over letters brown 3.14 paper un'#194#173 +
    'be'#194#173'liev'#194#173'able it table letters &amp;'#10'p|fontSi' +
    'ze=10;leading=12.0||<strike>caf'#195#169'</strike> &amp; letters Q' +
    'uick un'#194#173'be'#194#173'liev'#194#173'able fox fox words repo' +
    'rtlab paragraph it document<greek>abc</greek> na'#195#175've dog. ' +
    'letters page over in an caf'#195#169' 3.14 Typography it Typograph' +
    'y paragraph brown &amp; paper '#10'}'#10'f|1|0'#10'p|fontSize=15;l' +
    'eading=18.0;alignment=right;textColor=blue||caf'#195#169' &amp; in' +
    ' over the '#10'p|fontSize=10;leading=12.0;alignment=center||letter' +
    's caf'#195#169' page splitting Quick it caf'#195#169' a it over le' +
    'tters no'#194#160'break the a paragraph to Typography jumps lines ' +
    'to jumps is internationalisation letters justification,'#10'}'#10'c' +
    '|1|1|x'#10'c|1|2|41.5'#10'f|2|0'#10'p|fontSize=15;leading=18.0||ta' +
    'ble words page document paper jumps brown '#10'}'#10'c|2|1|is'#10'c' +
    '|2|2|28.8'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table97'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;fontName=' +
    'Helvetica-Bold;leftIndent=25||letters the it 3.14'#10'table|9|2|au' +
    'to|auto|'#10'o|BOTTOMPADDING|0,0,1,-1|1.5'#10'c|0|0|un'#194#173'be' +
    #194#173'liev'#194#173'able'#10'c|0|1|x'#10'c|1|0|words to~table'#10 +
    'f|1|1'#10'p|fontSize=12;leading=14.399999999999999||<bullet color=' +
    '"red" indent="3">a<b>b</b></bullet>words internationalisation no'#194 +
    #160'break fox of un'#194#173'be'#194#173'liev'#194#173'able paper ' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghij it internationalisation it jumps &amp; br' +
    'own internationalisation words over no'#194#160'break internationa' +
    'lisation lazy Typography paper an caf'#195#169' splitting and'#10'}' +
    #10'f|2|0'#10'p|fontSize=8;leading=9.6;spaceAfter=6;borderColor=red' +
    ';borderWidth=1;borderRadius=3||lines of'#10'p|fontSize=15;leading=' +
    '18.0;allowWidows=0||letters an &lt;tag&gt; na'#195#175've &lt;tag&' +
    'gt; lines is dog.'#10'sp|0|5'#10'}'#10'c|2|1|caf'#195#169' 3.14~wo' +
    'rds'#10'c|3|0|internationalisation'#10'c|3|1|75.2'#10'f|4|0'#10'p|' +
    'fontSize=10;leading=12.0;alignment=right||un'#194#173'be'#194#173'l' +
    'iev'#194#173'able is Typography reportlab table splitting page un'#194 +
    #173'be'#194#173'liev'#194#173'able and to document Quick brown hy'#194 +
    #173'phen'#194#173'ation page Quick of '#226#130#172'5 un'#194#173'b' +
    'e'#194#173'liev'#194#173'able internationalisation caf'#195#169' j' +
    'umps paragraph Typography lazy'#10'}'#10'f|5|0'#10'sp|0|5'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999;alignment=center;autoLeading=' +
    'off;backColor=red||<i><i>and jumps table the brown of is justifica' +
    'tion,</i> jumps</i><i>over of Typography paragraph</i> '#10'sp|0|5' +
    #10'}'#10'c|5|1|x'#10'f|6|0'#10'p|fontSize=12;leading=14.3999999999' +
    '99999;alignment=center;allowWidows=0;bulletIndent=4;bulletAnchor=n' +
    'umeric;leftIndent=20|-|'#226#130#172'5 caf'#195#169' WWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWW'#10'}'#10'f|6|1'#10'p|fontSize=8;leading=9.6|' +
    '|&lt;tag&gt; and in <font color="#336699" size="14">a is Typograph' +
    'y paper a table to is</font>'#10'p|fontSize=12;leading=14.39999999' +
    '9999999;alignment=justify||paragraph na'#195#175've<br/>dog. is in' +
    'ternationalisation a ina over document na'#195#175've <strike>over' +
    ' to a dog. paper</strike>&lt;tag&gt; no'#194#160'break is Quick an' +
    'd justification, over Quick <sub rise="3" size="70%"><u>it lines f' +
    'ox is brown words</u> justification,</sub> '#10'}'#10'c|7|0|87.4'#10 +
    'c|7|1|x'#10'f|8|0'#10'p|fontSize=10;leading=12.0||&amp; '#226#130#172 +
    '5 to &amp; document <super>un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble splitting paragraph '#226#130#172'5 the</super>'#10'}'#10'f|8|' +
    '1'#10'p|fontSize=8;leading=9.6;fontName=Times-Roman||splitting na'#195 +
    #175've document Quick Typography<seq id="x"/> in fox of splitting ' +
    'is<img src="pygold.png" width="20" height="15" valign="middle"/> '#10 +
    'p|fontSize=10;leading=12.0;autoLeading=min;linkUnderline=1||justif' +
    'ication, reportlab<img src="pygold.png" width="20" height="15" val' +
    'ign="bottom"/> '#10'p|fontSize=10;leading=12.0||paragraph na'#195#175 +
    've fox of '#226#130#172'5 it Typography<i><span backColor="red">an' +
    ' internationalisation</span> lines</i><nobr>no'#194#160'break Quic' +
    'k paper an dog. jumps</nobr> <super>un'#194#173'be'#194#173'liev'#194 +
    #173'able letters table in lines justification, lines</super> Quick' +
    ' is of internationalisation<a name="here"/> '#10'}'#10'}'#10'p|fon' +
    'tSize=12;leading=14.399999999999999;borderColor=rgb(10,200,30);bor' +
    'derWidth=1.5;borderPadding=3||<strong><em>paragraph</em></strong> ' +
    'no'#194#160'break un'#194#173'be'#194#173'liev'#194#173'able table' +
    ' na'#195#175've it';
    Sum: '061822c4b2ff8c58dc807e9b123f7f89'),
    (Name: 'table99'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;firstLine' +
    'Indent=-8||reportlab hy'#194#173'phen'#194#173'ation '#226#130#172 +
    '5 dog. WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10'table|5|4|60|auto aut' +
    'o 20 20 auto|repeatRows=1;minRowHeights=30 10'#10'o|ROWBACKGROUNDS' +
    '|0,0,-1,-1|yellow None'#10'o|FONT|0,0,3,4|Times-Roman|12|15'#10'o|' +
    'LINEBEFORE|0,sf,2,sf|1|None|2|3|1|1|2.5'#10'o|LINEABOVE|0,0,-1,-1|' +
    '0.5|None|2||0|1|2.5'#10'o|FONTSIZE|0,sl,1,sl|14'#10'o|BOX|0,3,2,3|' +
    '0.25|None|1||0|2|2.5'#10'o|TOPPADDING|0,0,1,-1|8'#10'o|NOSPLIT|0,1' +
    ',0,1'#10'c|0|0|un'#194#173'be'#194#173'liev'#194#173'able document' +
    #10'c|0|1|na'#195#175've letters~is'#10'c|0|2|Typography lazy~brown' +
    #10'c|0|3|reportlab an~hy'#194#173'phen'#194#173'ation'#10'f|1|0'#10 +
    'table|2|2|auto 50|auto|'#10'o|ALIGN|0,-2,1,-1|CENTER'#10'o|DESTINA' +
    'TION|0,0,1,-1|here'#10'o|TEXTCOLOR|0,0,-1,-1|rgb(10,200,30)'#10'c|' +
    '0|0|caf'#195#169' un'#194#173'be'#194#173'liev'#194#173'able'#10'f' +
    '|0|1'#10'p|fontSize=15;leading=18.0;alignment=justify;bulletIndent' +
    '=4;bulletAnchor=start;leftIndent=20|12.5|caf'#195#169' &lt;tag&gt;' +
    ' '#226#130#172'5 lines '#226#130#172'5 document document un'#194#173 +
    'be'#194#173'liev'#194#173'able'#10'}'#10'c|1|0|70.1'#10'c|1|1|29.6' +
    #10'}'#10'p|fontSize=12;leading=14.399999999999999||it &lt;tag&gt; ' +
    'is jumps brown lazy brown an'#10'}'#10'c|1|1|a~b~c~d'#10'c|1|2|jum' +
    'ps the'#10'c|2|0|x'#10'c|2|1|a~b~c~d'#10'f|2|2'#10'p|fontSize=10;l' +
    'eading=12.0;fontName=Courier||paragraph caf'#195#169#10'p|fontSize' +
    '=10;leading=12.0||<strike><font color="#336699" size="7">&lt;tag&g' +
    't; no'#194#160'break paragraph of paragraph</font> Typography</str' +
    'ike> <font color="red" size="14"><link href="#here" underline="1" ' +
    'ucolor="red">lazy document brown</link> dog.</font> <span backColo' +
    'r="blue"><i>page</i> &amp;</span>it reportlab <nobr>justification,' +
    ' jumps and is to caf'#195#169'</nobr> <b>table to &lt;tag&gt;</b>&' +
    'amp; of '#226#130#172'5 fox brown<unichar name="greek small letter' +
    ' alpha"/> '#10'p|fontSize=15;leading=18.0||internationalisation &a' +
    'mp; Quick an brown splitting <link href="#here" underline="1" ucol' +
    'or="red">a splitting brown it internationalisation to un'#194#173'b' +
    'e'#194#173'liev'#194#173'able</link> is &amp; and table<onDraw nam' +
    'e="dot" label="ab"/> <strong><em><link href="#here" underline="1" ' +
    'ucolor="green">of the internationalisation caf'#195#169' jumps</li' +
    'nk> 3.14</em></strong> <u color="red" width="0.1*F" offset="-0.2*f' +
    '" kind="double" gap="1">brown letters document over it words</u>'#10 +
    '}'#10'f|2|3'#10'p|fontSize=12;leading=14.399999999999999;justifyLa' +
    'stLine=3||<strike><a href="#here" color="rgb(10,200,30)">lazy</a> ' +
    'reportlab</strike><span backColor="rgb(10,200,30)"><b>justificatio' +
    'n, a</b> is</span> <strong><em><super>&amp; reportlab an fox to</s' +
    'uper> the</em></strong> '#10'}'#10'c|3|0|to in~of'#10'c|3|1|a~b~c~' +
    'd'#10'c|3|2|Typography'#10'c|3|3|reportlab letters'#10'c|4|1|x'#10 +
    'c|4|2|over dog.~over'#10'c|4|3|hy'#194#173'phen'#194#173'ation'#10 +
    '}';
    Sum: 'error: LayoutError'),
    (Name: 'table100'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|2|2|auto auto|auto|repeatRows=' +
    '1;splitInRow=20;cornerRadii=0 0 12 4'#10'o|GRID|0,0,-1,-1|0.5|blac' +
    'k|1||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|LINEBEFORE|0,0,-1,-1' +
    '|1|None|-1||1|1|'#10'o|BOX|0,sl,0,sl|1|rgb(10,200,30)|-1||1|3|2.5'#10 +
    'c|0|0|of caf'#195#169#10'c|0|1|a~b~c~d'#10'c|1|0|brown'#10'c|1|1|i' +
    't letters'#10'}'#10'p|fontSize=10;leading=12.0;textTransform=lower' +
    'case||justification, a 3.14 over reportlab splitting lines ';
    Sum: '2727cef29465e2f5a6dff14920a28bc4'),
    (Name: 'table101'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|1|4|auto|auto|spaceAfter=9'#10 +
    'o|FONT|0,0,-1,-1|Times-Roman|12|15'#10'o|BACKGROUND|1,0,2,0|RADIAL' +
    'GRADIENT 0.5 0.5 0.7 height 0 white blue'#10'o|BOX|0,0,-1,-1|1|#33' +
    '6699|0||1|3|1'#10'o|LINEAFTER|0,0,-1,-1|0|#336699|2||0|3|'#10'c|0|' +
    '0|47.9'#10'c|0|1|a~b~c~d'#10'}'#10'p|fontSize=8;leading=9.6;rightI' +
    'ndent=10||lazy un'#194#173'be'#194#173'liev'#194#173'able lines wo' +
    'rds na'#195#175've &lt;tag&gt; 3.14 &lt;tag&gt;';
    Sum: '981b310c3ddc92ca339d1fdc7a9319aa'),
    (Name: 'table102'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|2|4|auto|auto|splitInRow=1;spl' +
    'itByRow=0'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|VALIGN|3,1,3,-1|MIDDLE'#10 +
    'o|GRID|2,1,3,-1|0|None|2|3|2|1|'#10'o|BOX|1,si,3,si|0.5|red|0|3|0|' +
    '1|'#10'o|LINEBELOW|1,si,2,si|1|red|-1||1|2|2.5'#10'o|LINEABOVE|0,0' +
    ',-1,-1|0|#336699|1|3|1|2|'#10'o|OUTLINE|0,0,1,1|0.25|None|2||1|1|2' +
    '.5'#10'o|ALIGN|0,0,-1,-1|DECIMAL'#10'f|0|0'#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;underlineOffset=-1;bulletIndent=4;bulletAnch' +
    'or=end;leftIndent=20|12.5|lazy paper no'#194#160'break '#226#130#172 +
    '5 Quick <span backColor="green"><i>an letters</i> document</span> ' +
    'hy'#194#173'phen'#194#173'ation<img src="pygold.png" width="9" hei' +
    'ght="7"/>'#10'}'#10'f|0|1'#10'p|fontSize=10;leading=12.0||splittin' +
    'g words 3.14 document it<seq id="x"/> <font color="green" size="-2' +
    '">and</font> internationalisation no'#194#160'break the<a name="he' +
    're"/>'#10'p|fontSize=10;leading=12.0;alignment=center||in &amp; pa' +
    'ragraph &lt;tag&gt; an the over internationalisation Quick lines d' +
    'og. splitting in 3.14 internationalisation table document over caf' +
    #195#169' hy'#194#173'phen'#194#173'ation letters document over and' +
    ' reportlab'#10'}'#10'c|0|2|x'#10'c|0|3|a~b~c~d'#10'f|1|0'#10'p|fon' +
    'tSize=8;leading=9.6;alignment=center;autoLeading=off||<super><i>re' +
    'portlab lines</i> an</super> <strike>to over it over brown</strike' +
    '> paper no'#194#160'break no'#194#160'break in of<onDraw name="dot' +
    '" label="ab"/> <span backColor="navy">dog. 3.14 Quick dog.</span>f' +
    'ox brown letters and it &lt;tag&gt; table letters Quick hy'#194#173 +
    'phen'#194#173'ation over 3.14 fox hy'#194#173'phen'#194#173'ation ' +
    'Quick '#226#130#172'5 table it lazy<span backColor="rgb(10,200,30)' +
    '"><sub rise="3" size="70%">justification, &lt;tag&gt;</sub> Typogr' +
    'aphy</span> a hy'#194#173'phen'#194#173'ation &lt;tag&gt; un'#194#173 +
    'be'#194#173'liev'#194#173'able <super>of lines lazy na'#195#175've' +
    ' lines</super> Typography reportlab Typography table paper hy'#194 +
    #173'phen'#194#173'ation document<seq id="x"/> na'#195#175've table' +
    ' a lines<img src="pygold.png" width="9" height="7"/> and Quick bro' +
    'wn<greek>abc</greek> '#10'p|fontSize=10;leading=12.0||is jumps bro' +
    'wn it 3.14 caf'#195#169' paper a '#10'}'#10'f|1|1'#10'sp|0|12'#10'i' +
    'ndent|10|5'#10'p|fontSize=8;leading=9.6||no'#194#160'break fox wor' +
    'ds it fox to is a<seq/> '#10'}'#10'c|1|2|reportlab words~a'#10'f|1' +
    '|3'#10'p|fontSize=15;leading=18.0;alignment=right;firstLineIndent=' +
    '-8||<u>dog. table fox and it lines</u> the lines is jumps document' +
    ' hy'#194#173'phen'#194#173'ation &lt;tag&gt;<onDraw name="dot" lab' +
    'el="ab"/> '#10'p|fontSize=12;leading=14.399999999999999;rightInden' +
    't=10;autoLeading=min||and &lt;tag&gt; table of internationalisatio' +
    'n of brown of'#10'p|fontSize=10;leading=12.0;autoLeading=min;allow' +
    'Orphans=1||<sub rise="3" size="70%">Quick justification, fox an a ' +
    'a is</sub> &amp;'#10'}'#10'}'#10'p|fontSize=8;leading=9.6;spaceBef' +
    'ore=5;textTransform=lowercase;underlineOffset=-0.3*L||<u color="re' +
    'd" width="0.1*F" offset="-0.2*f" kind="double" gap="1">page &amp; ' +
    'and</u> <nobr>&lt;tag&gt; to page paragraph</nobr>';
    Sum: 'error: ValueError'),
    (Name: 'table103'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|3|1|auto|auto|'#10'o|TEXTCOLOR' +
    '|0,0,0,2|blue'#10'o|GRID|0,0,0,0|0|green|1||0|3|2.5'#10'o|GRID|0,s' +
    'l,0,sl|0|navy|-1|3|2|3|'#10'o|INNERGRID|0,0,-1,-1|0.5|None|1||1|2|' +
    '2.5'#10'o|OUTLINE|0,0,-1,-1|0.5|None|0||2|1|1'#10'o|ROWBACKGROUNDS' +
    '|0,0,-1,-1|red green blue'#10'o|LINEBELOW|0,sf,0,sf|0.25|#336699|2' +
    '||-1|1|1'#10'c|0|0|splitting'#10'c|1|0|a~b~c~d'#10'c|2|0|lazy'#10'}';
    Sum: 'bf44abaae23e87197e092f0387fe0691'),
    (Name: 'table104'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;justifyBr' +
    'eaks=1||<u><b>and table dog. paragraph</b> paragraph</u> <u color=' +
    '"navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1"><nobr>l' +
    'ines hy'#194#173'phen'#194#173'ation table words paragraph</nobr> ' +
    'brown</u> na'#195#175've caf'#195#169' <a href="#here" color="blue' +
    '">splitting</a> <font face="Symbol"><i>caf'#195#169' of table Quic' +
    'k '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173'able</i> n' +
    'o'#194#160'break</font> <i>table page is '#226#130#172'5 fox lette' +
    'rs Typography over</i> and <link href="#here" underline="1" ucolor' +
    '="red">letters paragraph paragraph fox '#226#130#172'5</link> brow' +
    'n na'#195#175've lazy an to jumps and<i>a lazy no'#194#160'break l' +
    'azy a internationalisation</i>'#10'table|9|3|auto|auto|repeatRows=' +
    '1;splitInRow=1;cornerRadii=8 8 8 8'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10 +
    'o|ALIGN|0,0,-1,-1|RIGHT'#10'o|INNERGRID|1,2,1,-1|0.25|rgb(10,200,3' +
    '0)|-1|4 2|1|1|1'#10'o|LINEBEFORE|0,sl,2,sl|3|rgb(10,200,30)|0||0|1' +
    '|'#10'o|HREF|0,0,-1,-1|https://example.com/t'#10'o|BACKGROUND|1,3,' +
    '1,7|HORIZONTAL rgb(10,200,30) green navy'#10'o|FONT|0,0,-1,-1|Cour' +
    'ier|8'#10'o|BOX|0,0,2,-1|1|blue|1||1|2|1'#10'o|SPAN|1,8,1,8'#10'c|' +
    '0|0|78.8'#10'f|0|1'#10'p|fontSize=10;leading=12.0;alignment=center' +
    ';fontName=Courier;leftIndent=25;rightIndent=10;spaceBefore=12;spac' +
    'eAfter=9;justifyLastLine=3||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW just' +
    'ification,'#10'p|fontSize=15;leading=18.0;alignment=right;fontName' +
    '=Courier;rightIndent=10;textColor=red;endDots=.;underlineWidth=2;l' +
    'inkUnderline=1||<font face="Symbol">page internationalisation no'#194 +
    #160'break</font> hy'#194#173'phen'#194#173'ation na'#195#175've no' +
    #194#160'break internationalisation an justification, paper of<span' +
    ' backColor="rgb(10,200,30)">un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble paper &lt;tag&gt; no'#194#160'break internationalisation an fo' +
    'x</span> '#226#130#172'5 3.14 un'#194#173'be'#194#173'liev'#194#173 +
    'able paper <super>words</super><super>reportlab no'#194#160'break ' +
    'a is fox document hy'#194#173'phen'#194#173'ation un'#194#173'be'#194 +
    #173'liev'#194#173'able</super>'#10'}'#10'c|0|2|reportlab to~&lt;ta' +
    'g&gt;'#10'f|1|0'#10'p|fontSize=10;leading=12.0;alignment=right;und' +
    'erlineOffset=-0.3*L;linkUnderline=1||words and in justification, &' +
    'lt;tag&gt; brown internationalisation splitting WWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWW lines Typography over letters dog. lines page spli' +
    'tting in paragraph caf'#195#169' &amp; &amp; Quick words it in &lt' +
    ';tag&gt; and page document hy'#194#173'phen'#194#173'ation na'#195 +
    #175've and over to brown document is Quick lines na'#195#175've br' +
    'own &lt;tag&gt; paper &amp; to lines document to na'#195#175've Ty' +
    'pography internationalisation the reportlab document page caf'#195 +
    #169' table '#226#130#172'5 lines letters'#10'p|fontSize=10;leading' +
    '=12.0;alignment=center;fontName=Helvetica||paper table'#10'}'#10'c' +
    '|1|2|the page'#10'c|2|0|in'#10'c|2|1|x'#10'f|2|2'#10'p|fontSize=15' +
    ';leading=18.0;alignment=left;fontName=Courier;leftIndent=10;textCo' +
    'lor=red||dog.'#10'p|fontSize=8;leading=9.6;textColor=blue||<i>the ' +
    'brown caf'#195#169' justification, over un'#194#173'be'#194#173'li' +
    'ev'#194#173'able</i> <i>no'#194#160'break splitting over 3.14</i>'#226 +
    #130#172'5 brown the is &lt;tag&gt; of table un'#194#173'be'#194#173 +
    'liev'#194#173'able paragraph na'#195#175've the<br/> <font face="C' +
    'ourier">fox table the</font> brown brown fox of of words internati' +
    'onalisation reportlab&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'}'#10'c' +
    '|3|0|x'#10'c|3|1|56.3'#10'c|3|2|&lt;tag&gt; paragraph~jumps'#10'c|' +
    '4|0|x'#10'c|4|1|'#226#130#172'5 the'#10'c|4|2|15.7'#10'c|5|0|split' +
    'ting'#10'c|5|1|document internationalisation~of'#10'f|5|2'#10'p|fo' +
    'ntSize=10;leading=12.0||dog. of'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;alignment=right||<strike>no'#194#160'break fox to page ' +
    '&lt;tag&gt;</strike> hy'#194#173'phen'#194#173'ation page na'#195#175 +
    've lines splitting Typography it &amp; <b>table</b> caf'#195#169' ' +
    'paper fox it jumps brown paper jumps <i>un'#194#173'be'#194#173'li' +
    'ev'#194#173'able</i>splitting <sub rise="3" size="70%">na'#195#175 +
    've 3.14 jumps &lt;tag&gt;</sub>'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;alignment=right;firstLineIndent=12;bulletIndent=0;bulle' +
    'tAnchor=numeric;leftIndent=20|-|Typography in and '#226#130#172'5 ' +
    #226#130#172'5 &lt;tag&gt; caf'#195#169' jumps Typography paper &am' +
    'p; fox to Quick page Typography it reportlab is lines internationa' +
    'lisation it and in hy'#194#173'phen'#194#173'ation'#10'}'#10'c|6|0' +
    '|table letters~fox'#10'c|6|1|a fox'#10'f|6|2'#10'p|fontSize=15;lea' +
    'ding=18.0;alignment=left;firstLineIndent=-8||<u color="#336699" wi' +
    'dth="0.1*F" offset="-0.2*f" kind="double" gap="1">caf'#195#169' le' +
    'tters table splitting lines splitting</u> dog. 3.14 '#226#130#172'5' +
    ' Quick the<unichar code="0x20ac"/> '#10'p|fontSize=15;leading=18.0' +
    ';alignment=left;leftIndent=25;rightIndent=15;firstLineIndent=12;sp' +
    'aceBefore=5;textColor=blue;endDots=.;underlineWidth=2||paper xxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx na'#195#175 +
    've lines it and 3.14 &amp; internationalisation 3.14 document '#226 +
    #130#172'5 it'#10'p|fontSize=8;leading=9.6;fontName=Courier;splitLo' +
    'ngWords=0||<bullet color="red" indent="3">a<b>b</b></bullet>lines ' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx no'#194 +
    #160'break lazy in internationalisation Typography internationalisa' +
    'tion brown'#10'}'#10'c|7|0|23.7'#10'c|7|1|75.9'#10'c|7|2|internati' +
    'onalisation'#10'c|8|0|un'#194#173'be'#194#173'liev'#194#173'able'#10 +
    'c|8|1|x'#10'c|8|2|85.9'#10'}'#10'p|fontSize=12;leading=14.39999999' +
    '9999999||the an un'#194#173'be'#194#173'liev'#194#173'able jumps d' +
    'og. ';
    Sum: 'error: LayoutError'),
    (Name: 'table105'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|2|3|auto|auto|repeatRows=1'#10 +
    'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|ALIGN|0,sf,2,sf|LEFT'#10'o' +
    '|BACKGROUND|1,0,1,1|VERTICAL red blue'#10'o|BACKGROUND|1,1,1,1|RAD' +
    'IALGRADIENT 0.5 0.5 0.7 width 0 white blue'#10'o|LINEABOVE|1,0,1,1' +
    '|0|red|1||0|1|2.5'#10'o|GRID|0,0,1,-1|0.5|#336699|2||2|1|'#10'o|SP' +
    'AN|0,1,0,1'#10'o|SPAN|1,1,-1,1'#10'c|0|0|x'#10'f|0|2'#10'p|fontSiz' +
    'e=10;leading=12.0;allowOrphans=1||and lettersand an<u><u>jumps spl' +
    'itting words na'#195#175've</u> jumps</u> <strong><em>over a lines' +
    ' &amp; splitting brown an</em></strong> dog. internationalisation ' +
    'lazy jumps words and reportlab '#226#130#172'5fox to &lt;tag&gt; a' +
    'nd'#10'table|2|2|auto|auto|spaceBefore=7'#10'o|BACKGROUND|0,si,1,s' +
    'i|blue'#10'o|LINEAFTER|0,1,1,1|3|green|0|3|1|1|2.5'#10'o|SPAN|1,0,' +
    '-1,0'#10'f|0|0'#10'p|fontSize=15;leading=18.0;fontName=Courier||hy' +
    #194#173'phen'#194#173'ation &amp; brown <strong><em>paper splittin' +
    'g internationalisation hy'#194#173'phen'#194#173'ation is lazy the' +
    ' &amp;</em></strong><b>dog. a un'#194#173'be'#194#173'liev'#194#173 +
    'able of</b>un'#194#173'be'#194#173'liev'#194#173'able is lazy docu' +
    'ment na'#195#175've a brown <b>it a an &lt;tag&gt; paragraph in pa' +
    'ge</b>'#10'}'#10'c|0|1|a~b~c~d'#10'c|1|0|justification, a~no'#194#160 +
    'break'#10'}'#10'p|fontSize=8;leading=9.6;alignment=center;rightInd' +
    'ent=15||an letters'#10'}'#10'c|1|0|a~b~c~d'#10'c|1|1|lines lazy'#10 +
    'f|1|2'#10'p|fontSize=10;leading=12.0||paper &lt;tag&gt; paper itan' +
    'd brown the <i>it justification, splitting the lines letters</i> '#10 +
    'p|fontSize=10;leading=12.0||justification, it splitting brown no'#194 +
    #160'break reportlab '#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table106'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|3|3|25%|25|hAlign=RIGHT;rowSpl' +
    'itRange=2 -2;spaceBefore=7'#10'o|BOX|0,0,-1,-1|1|blue|0||1|2|2.5'#10 +
    'o|NOSPLIT|0,1,0,2'#10'c|0|0|fox'#10'c|0|1|a~b~c~d'#10'f|0|2'#10'p|' +
    'fontSize=15;leading=18.0;alignment=center;fontName=Times-Roman;fir' +
    'stLineIndent=12||to<unichar name="greek small letter alpha"/><u>ov' +
    'er over</u> and jumps jumps paper in over paper hy'#194#173'phen'#194 +
    #173'ation na'#195#175've '#10'table|2|2|auto 71.3|auto|repeatRows=' +
    '2;splitInRow=1;cornerRadii=0 0 12 4;longTableOptimize=0'#10'o|INNE' +
    'RGRID|0,0,0,1|0.25|None|1||-1|2|2.5'#10'o|BACKGROUND|1,0,1,1|VERTI' +
    'CAL red blue'#10'o|LEFTPADDING|0,0,-1,-1|2'#10'o|FONT|0,0,0,1|Cour' +
    'ier|8'#10'o|BOX|0,0,1,-1|1|rgb(10,200,30)|1||1|1|1'#10'o|SPAN|1,0,' +
    '-1,1'#10'f|0|0'#10'p|fontSize=10;leading=12.0;firstLineIndent=12;s' +
    'paceAfter=9;endDots=.;linkUnderline=1||brown words '#226#130#172'5' +
    ' lazy &amp; un'#194#173'be'#194#173'liev'#194#173'able letters &lt' +
    ';tag&gt; paragraph<nobr>lazy to paragraph page</nobr>it the caf'#195 +
    #169' paragraph na'#195#175've lazy brown <a href="https://example.' +
    'com/a" color="blue">justification,</a> letters fox an na'#195#175'v' +
    'e over page<sub rise="3" size="70%"><font face="times">lines docum' +
    'ent and justification, reportlab &amp; page</font> document</sub>s' +
    'plitting 3.14 table Quick &amp; document lazy of 3.14 reportlab ca' +
    'f'#195#169' '#226#130#172'5 page lazy<img src="pygold.png"/> <a hr' +
    'ef="#here" color="red">of Typography a letters</a>over Typographyo' +
    'ver Typography and Quick<i>a table letters words of an</i> '#10'p|' +
    'fontSize=8;leading=9.6||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW of to le' +
    'tters it in fox internationalisation is'#10'p|fontSize=15;leading=' +
    '18.0;alignment=right;fontName=Helvetica;spaceBefore=5;borderColor=' +
    'rgb(10,200,30);borderWidth=1.5;borderPadding=3;allowOrphans=1||a a' +
    ' lazy it it an a 3.14 it words words Quick reportlab jumps lines p' +
    'aper paragraph of 3.14 paper words paragraph paper na'#195#175've ' +
    'jumps un'#194#173'be'#194#173'liev'#194#173'able letters xxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx '#226#130#172'5' +
    ' dog. '#226#130#172'5 caf'#195#169' paragraph na'#195#175've repor' +
    'tlab is internationalisation 3.14 the the letters lines paper jump' +
    's Quick document in table justification, hy'#194#173'phen'#194#173 +
    'ation &amp; lines paragraph paragraph no'#194#160'break &lt;tag&gt' +
    '; caf'#195#169' is reportlab words splitting'#10'}'#10'f|0|1'#10'p' +
    '|fontSize=15;leading=18.0;textColor=rgb(10,200,30)||an the'#10'}'#10 +
    'c|1|0|a'#10'c|1|1|x'#10'}'#10'}'#10'f|1|0'#10'p|fontSize=15;leadin' +
    'g=18.0||<super>un'#194#173'be'#194#173'liev'#194#173'able na'#195#175 +
    've to is hy'#194#173'phen'#194#173'ation justification, document</' +
    'super> jumps justification, table a un'#194#173'be'#194#173'liev'#194 +
    #173'able splitting <u><b>paper it an Typography 3.14 splitting</b>' +
    ' hy'#194#173'phen'#194#173'ation</u> &lt;tag&gt; an <sub rise="3" ' +
    'size="70%">and</sub> <i>over hy'#194#173'phen'#194#173'ation inter' +
    'nationalisation the 3.14 it un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble &amp;</i> '#10'}'#10'c|1|1|fox Quick'#10'c|1|2|30.5'#10'f|2|0'#10 +
    'p|fontSize=8;leading=9.6;alignment=right||jumps letters and hy'#194 +
    #173'phen'#194#173'ation fox '#226#130#172'5 jumps jumps the '#10'}' +
    #10'f|2|1'#10'table|2|2|60|25|repeatRows=1'#10'o|BOTTOMPADDING|0,0,' +
    '1,0|1.5'#10'o|BOX|0,0,1,1|0.25|#336699|2|3|1|3|1'#10'o|BOX|0,1,0,1' +
    '|0.25|rgb(10,200,30)|2|4 2|0|1|'#10'o|COLBACKGROUNDS|0,0,-1,-1|yel' +
    'low None'#10'o|BOX|1,1,1,1|0.5|#336699|1||1|3|'#10'o|INNERGRID|0,0' +
    ',-1,-1|0|red|1||-1|1|1'#10'o|OUTLINE|0,0,-1,-1|0|rgb(10,200,30)|-1' +
    '||0|2|'#10'c|0|0|a~b~c~d'#10'c|0|1|x'#10'c|1|0|x'#10'f|1|1'#10'p|f' +
    'ontSize=10;leading=12.0||splitting it is is a abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij lazy jumps words'#10'}'#10'}'#10'}'#10'c|2|2|table table~is'#10 +
    '}'#10'p|fontSize=15;leading=18.0;spaceBefore=12;underlineWidth=2;b' +
    'ulletIndent=0;bulletAnchor=end;leftIndent=20|12.5|dog. of and abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij over';
    Sum: 'ae5ce750a2a80b1c034571a8c97f6c31'),
    (Name: 'table107'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162'|xxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx in the it table'#10 +
    'table|9|2|auto|auto|repeatRows=2'#10'o|VALIGN|0,7,1,8|BOTTOM'#10'o' +
    '|LINEAFTER|0,0,-1,-1|1|rgb(10,200,30)|-1|4 2|1|1|1'#10'o|LEFTPADDI' +
    'NG|0,1,1,-1|2'#10'o|GRID|0,0,1,6|0.25|None|0||2|3|2.5'#10'o|BACKGR' +
    'OUND|0,0,-1,-1|rgb(10,200,30)'#10'o|ALIGN|1,-2,1,-1|CENTER'#10'o|F' +
    'ONTSIZE|0,0,-1,-1|14'#10'o|SPAN|1,2,-1,3'#10'f|0|0'#10'p|fontSize=' +
    '12;leading=14.399999999999999;alignment=right;spaceAfter=6||fox in' +
    ' and jumps the un'#194#173'be'#194#173'liev'#194#173'able Quick '#10 +
    'indent|10|5'#10'}'#10'c|0|1|of letters'#10'c|1|0|in lazy'#10'c|1|1' +
    '|16.3'#10'c|2|1|a~b~c~d'#10'c|3|0|fox of'#10'c|3|1|paragraph'#10'f' +
    '|4|0'#10'rule|40|1|red|LEFT'#10'}'#10'c|4|1|it'#10'c|5|0|x'#10'f|5' +
    '|1'#10'pre|fontSize=10;leading=12.0;alignment=right;textTransform=' +
    'lowercase|line 0~  line 1~    line 2~      line 3~        line 4~ ' +
    '         line 5'#10'p|fontSize=10;leading=12.0||<strike><b>no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation paper un'#194#173'be'#194 +
    #173'liev'#194#173'able paragraph un'#194#173'be'#194#173'liev'#194 +
    #173'able</b> &lt;tag&gt;</strike> lines lazy paragraph table Quick' +
    ' Typography na'#195#175've reportlab internationalisation splittin' +
    'g un'#194#173'be'#194#173'liev'#194#173'able paragraph in fox brow' +
    'n is splitting lazy internationalisation dog. hy'#194#173'phen'#194 +
    #173'ation na'#195#175've<img src="pygold.png"/> '#10'}'#10'c|6|0|i' +
    'n of'#10'f|6|1'#10'p|fontSize=10;leading=12.0;spaceAfter=6||no'#194 +
    #160'break '#226#130#172'5'#10'}'#10'f|7|0'#10'p|fontSize=10;leadin' +
    'g=12.0;alignment=justify;bulletIndent=4;bulletAnchor=start;leftInd' +
    'ent=20|-|in 3.14 a over words Quick letters reportlab '#10'}'#10'f' +
    '|7|1'#10'p|fontSize=10;leading=12.0||internationalisation an parag' +
    'raph page to justification, jumps caf'#195#169#10'p|fontSize=15;le' +
    'ading=18.0||<i><i>it table no'#194#160'break an &lt;tag&gt; table ' +
    'to an</i> the</i> the jumps justification, '#226#130#172'5 &lt;tag' +
    '&gt; splitting the<b>na'#195#175've Typography lines caf'#195#169'<' +
    '/b> <i>justification, '#226#130#172'5 paper of words table</i>'#10 +
    'p|fontSize=10;leading=12.0;textColor=green;allowWidows=0;bulletInd' +
    'ent=0;bulletAnchor=middle;leftIndent=20|-|<nobr>document internati' +
    'onalisation</nobr> <super>lazy in to is of na'#195#175've over spl' +
    'itting</super> '#10'}'#10'c|8|0|x'#10'f|8|1'#10'p|fontSize=12;lead' +
    'ing=14.399999999999999;fontName=Times-Roman;rightIndent=15;spaceBe' +
    'fore=5;borderColor=red;borderWidth=1;borderRadius=3;allowWidows=0;' +
    'allowOrphans=1;underlineOffset=-1||to &amp; lazy and of over lazy ' +
    #10'}'#10'}';
    Sum: '67e83d32e80f5ba2d2e835503a99ed45'),
    (Name: 'table108'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|4|auto|auto|repeatRows=1;spl' +
    'itInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,' +
    '-1,-1|TOP'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|GRID|0,si,1,si|3|red' +
    '|1||2|2|'#10'o|COLBACKGROUNDS|0,1,2,4|blue'#10'o|FONT|0,0,-1,-1|Ti' +
    'mes-Roman|12|15'#10'c|0|0|x'#10'c|0|1|a~b~c~d'#10'f|0|2'#10'p|font' +
    'Size=10;leading=12.0;endDots= .;bulletIndent=4;bulletAnchor=end;le' +
    'ftIndent=20|'#226#128#162'|and of fox over paragraph over a Quick ' +
    '&lt;tag&gt; it splitting dog. a internationalisation WWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWW an paper words 3.14 lazy na'#195#175've to do' +
    'cument &lt;tag&gt; reportlab in'#10'}'#10'c|0|3|'#226#130#172'5 of' +
    #10'c|1|0|& words'#10'c|1|1|x'#10'c|1|2|x'#10'f|1|3'#10'indent|10|5' +
    #10'}'#10'c|2|0|jumps fox'#10'c|2|1|lines'#10'c|2|2|is to~hy'#194#173 +
    'phen'#194#173'ation'#10'c|2|3|x'#10'c|3|0|a~b~c~d'#10'c|3|1|53.6'#10 +
    'c|3|2|a~b~c~d'#10'c|3|3|paper'#10'f|4|0'#10'p|fontSize=10;leading=' +
    '12.0;leftIndent=10||words document caf'#195#169' it a fox internat' +
    'ionalisation letters xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxx'#10'p|fontSize=12;leading=14.399999999999999||an &' +
    'lt;tag&gt; the the no'#194#160'break internationalisation'#10'}'#10 +
    'c|4|2|a~b~c~d'#10'c|4|3|over'#10'}'#10'p|fontSize=12;leading=14.39' +
    '9999999999999;fontName=Courier||<i>un'#194#173'be'#194#173'liev'#194 +
    #173'able splitting brown hy'#194#173'phen'#194#173'ation na'#195#175 +
    've</i> ';
    Sum: 'd1957d67c0a325d67ed45e81b8c36658'),
    (Name: 'table109'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|3|auto|25|repeatRows=2;hAlig' +
    'n=RIGHT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|BACKGROUND|0,' +
    '0,-1,-1|blue'#10'o|ROWBACKGROUNDS|0,0,-1,-1|red green rgb(10,200,3' +
    '0)'#10'o|BOX|0,0,-1,-1|0.5|green|1||0|1|'#10'o|VALIGN|0,4,2,4|TOP'#10 +
    'c|0|0|letters'#10'f|0|1'#10'p|fontSize=12;leading=14.3999999999999' +
    '99;alignment=justify;fontName=Helvetica-Bold;rightIndent=15;autoLe' +
    'ading=min;borderColor=green;borderWidth=1.5;linkUnderline=1||<bull' +
    'et color="red" indent="3">a<b>b</b></bullet>it'#10'}'#10'c|0|2|42.' +
    '5'#10'c|1|0|document'#10'f|1|1'#10'p|fontSize=15;leading=18.0;bull' +
    'etIndent=4;bulletAnchor=middle;leftIndent=20|12.5|table jumps over' +
    ' of jumps'#10'}'#10'f|1|2'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;allowOrphans=1;bulletIndent=4;bulletAnchor=end;leftIndent=20|' +
    #226#128#162'|abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghij lazy page'#10'p|fontSize=10;' +
    'leading=12.0;alignment=right||na'#195#175've WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW over'#10'p|fontSize=12;leading=14.399999999999999;bac' +
    'kColor=blue;linkUnderline=1||<font face="Courier">'#226#130#172'5 ' +
    'a over paragraph lines dog. words of</font>'#10'}'#10'c|2|0|of the' +
    '~no'#194#160'break'#10'c|2|2|lazy'#10'c|3|0|un'#194#173'be'#194#173 +
    'liev'#194#173'able'#10'f|3|1'#10'p|fontSize=15;leading=18.0||and '#226 +
    #130#172'5 &amp; fox '#10'}'#10'f|3|2'#10'p|fontSize=10;leading=12.' +
    '0||<i><font face="times">'#226#130#172'5 paragraph table</font> do' +
    'cument</i> dog. lines &lt;tag&gt; of and un'#194#173'be'#194#173'l' +
    'iev'#194#173'able <span backColor="red"><u>&lt;tag&gt; the lines i' +
    'nternationalisation letters &lt;tag&gt; is paper</u> table</span>t' +
    'he words page a<span backColor="#336699"><b>internationalisation &' +
    'lt;tag&gt; dog. words dog. justification,</b> paragraph</span>'#10 +
    '}'#10'f|4|0'#10'p|fontSize=8;leading=9.6;alignment=justify;spaceAf' +
    'ter=6;bulletIndent=0;bulletAnchor=start;leftIndent=20|12.5|table W' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW '#226#130#172'5'#10'}'#10'c|4|1|a' +
    '~b~c~d'#10'f|4|2'#10'p|fontSize=12;leading=14.399999999999999||<su' +
    'per><span backColor="rgb(10,200,30)">table table</span> na'#195#175 +
    've</super>'#226#130#172'5 paper internationalisation '#226#130#172 +
    '5 &lt;tag&gt; '#226#130#172'5 Quick fox words '#10'}'#10'}'#10'p|f' +
    'ontSize=10;leading=12.0||un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e '#226#130#172'5 no'#194#160'break '#226#130#172'5';
    Sum: '39a8ad8dbdb1a9ddbe3f5cf74afdda65'),
    (Name: 'table110'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|5|1|auto|20 20 auto 33.3 auto|' +
    'repeatRows=1;splitInRow=20;splitByRow=0'#10'o|GRID|0,0,-1,-1|0.5|b' +
    'lack|1||1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|FONT|0,1,0,-1|Courie' +
    'r|8'#10'o|GRID|0,2,0,4|0.5|#336699|0||1|1|'#10'o|BOTTOMPADDING|0,0' +
    ',-1,-1|1.5'#10'o|FONT|0,1,0,2|Courier|8'#10'o|VALIGN|0,1,0,3|TOP'#10 +
    'c|0|0|lazy caf'#195#169'~justification,'#10'c|1|0|lines na'#195#175 +
    've~to'#10'c|2|0|x'#10'f|3|0'#10'p|fontSize=8;leading=9.6;spaceAfte' +
    'r=9||justification, <b><strong><em>paper internationalisation</em>' +
    '</strong> no'#194#160'break</b> '#10'p|fontSize=8;leading=9.6||jus' +
    'tification, &amp; na'#195#175've fox<img src="pygold.png" width="9' +
    '" height="7"/>'#10'}'#10'c|4|0|x'#10'}';
    Sum: 'f6f8eb83097e02b38e44db4404cec413'),
    (Name: 'table111'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;borderPad' +
    'ding=2 5||over Typography Typography Quick table fox reportlab '#10 +
    'table|25|1|auto|auto|repeatRows=1;hAlign=RIGHT'#10'o|GRID|0,0,-1,-' +
    '1|0.5|black|1||1|1|'#10'o|RIGHTPADDING|0,0,-1,-1|0'#10'o|RIGHTPADD' +
    'ING|0,0,-1,-1|0'#10'o|LINEBELOW|0,0,-1,-1|1|navy|0|3|0|1|1'#10'c|0' +
    '|0|78.3'#10'f|1|0'#10'p|fontSize=10;leading=12.0||justification, n' +
    'a'#195#175've'#10'p|fontSize=10;leading=12.0;alignment=justify||<b' +
    'ullet color="red" indent="3">a<b>b</b></bullet>fox lines is it no'#194 +
    #160'break caf'#195#169' paper paper'#10'p|fontSize=10;leading=12.0' +
    ';spaceAfter=9;splitLongWords=0||<bullet color="red" indent="3">a<b' +
    '>b</b></bullet><strike>in</strike> an <nobr>the</nobr> <font color' +
    '="rgb(10,200,30)" size="7"><strike>fox</strike> table</font> <stro' +
    'ng><em><b>lazy internationalisation</b> table</em></strong> <i>un'#194 +
    #173'be'#194#173'liev'#194#173'able na'#195#175've reportlab paragr' +
    'aph jumps the table lazy</i> <strong><em>jumps splitting &amp; '#226 +
    #130#172'5 no'#194#160'break letters splitting</em></strong> to doc' +
    'ument paper na'#195#175've table Quick'#10'}'#10'c|2|0|a~b~c~d'#10 +
    'c|3|0|'#226#130#172'5 reportlab'#10'c|4|0|x'#10'f|5|0'#10'anchor|s' +
    'pot'#10'p|fontSize=10;leading=12.0||brown in fox over &lt;tag&gt; ' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghij letters document brown'#10'p|fontSize=8;l' +
    'eading=9.6||Typography '#226#130#172'5<br/> '#10'}'#10'c|6|0|a~b~c' +
    '~d'#10'c|7|0|a~b~c~d'#10'f|8|0'#10'p|fontSize=12;leading=14.399999' +
    '999999999;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|is the t' +
    'able lines lazy page is table Typography is over justification, in' +
    'ternationalisation and an lines table '#226#130#172'5 &lt;tag&gt; ' +
    'it internationalisation brown paper over of'#10'}'#10'c|9|0|x'#10'c' +
    '|10|0|lazy'#10'c|11|0|a~b~c~d'#10'f|12|0'#10'p|fontSize=10;leading' +
    '=12.0;fontName=Courier||document words no'#194#160'break Quick Typ' +
    'ography 3.14 is 3.14 '#10'p|fontSize=12;leading=14.399999999999999' +
    ';rightIndent=10||no'#194#160'break words paragraph paper Quick lin' +
    'es<seq/> page the over in hy'#194#173'phen'#194#173'ation splittin' +
    'g un'#194#173'be'#194#173'liev'#194#173'able over&alpha;&nbsp;&#65' +
    ';&#x42;&nosuch;<b>document to document 3.14 hy'#194#173'phen'#194#173 +
    'ation</b>document it Typography is '#226#130#172'5 3.14 of hy'#194 +
    #173'phen'#194#173'ation<unichar code="0x20ac"/> '#10'p|fontSize=15' +
    ';leading=18.0||caf'#195#169' in abcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'}'#10 +
    'f|13|0'#10'p|fontSize=10;leading=12.0;spaceBefore=5;allowWidows=0;' +
    'bulletIndent=0;bulletAnchor=numeric;leftIndent=20|12.5|jumps jumps' +
    ' na'#195#175've '#10'}'#10'c|14|0|37.6'#10'c|15|0|a~b~c~d'#10'c|16' +
    '|0|no'#194#160'break Typography~an'#10'c|17|0|x'#10'c|18|0|paragra' +
    'ph'#10'c|19|0|a~b~c~d'#10'f|20|0'#10'table|2|2|auto|auto|splitInRo' +
    'w=1;minRowHeights=30 10'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|GRID|0,0,' +
    '-1,-1|1|rgb(10,200,30)|1|4 2|1|1|'#10'o|HREF|0,0,-1,-1|https://exa' +
    'mple.com/t'#10'o|LINEBELOW|0,0,1,1|0|None|2|4 2|2|1|'#10'o|SPAN|1,' +
    '1,-1,1'#10'f|0|0'#10'p|fontSize=12;leading=14.399999999999999||the' +
    ' hy'#194#173'phen'#194#173'ation<a href="pdf:other.pdf" color="rgb' +
    '(10,200,30)">page paragraph '#226#130#172'5 brown document</a> pap' +
    'er un'#194#173'be'#194#173'liev'#194#173'able in of <span backColo' +
    'r="green">letters &amp; internationalisation fox '#226#130#172'5 &' +
    'amp;</span> <sub rise="3" size="70%">in reportlab &lt;tag&gt; the<' +
    '/sub> <font color="blue" size="7"><strong><em>internationalisation' +
    ' internationalisation internationalisation splitting words dog. '#226 +
    #130#172'5 letters</em></strong> no'#194#160'break</font> '#10'p|fo' +
    'ntSize=10;leading=12.0;autoLeading=min;allowWidows=0||jumps it ini' +
    'nternationalisation internationalisation letters un'#194#173'be'#194 +
    #173'liev'#194#173'able splitting &lt;tag&gt; a table '#10'p|fontSi' +
    'ze=12;leading=14.399999999999999;textColor=green;borderColor=red;b' +
    'orderWidth=1;borderRadius=3||3.14 lazy '#10'}'#10'c|0|1|a~b~c~d'#10 +
    'c|1|0|the and'#10'f|1|1'#10'p|fontSize=10;leading=12.0;leftIndent=' +
    '25||<sub rise="3" size="70%"><a href="https://example.com/a" color' +
    '="navy">caf'#195#169' justification, an '#226#130#172'5 of '#226#130 +
    #172'5 it</a> paper</sub> '#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=4;bulletAnchor=end;leftIndent=20|'#226#128#162'|jumps <sub ris' +
    'e="3" size="70%">lines caf'#195#169' no'#194#160'break</sub> '#10'p' +
    '|fontSize=10;leading=12.0||no'#194#160'break caf'#195#169' table f' +
    'ox in of document Typography abcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'}'#10'}'#10 +
    '}'#10'f|21|0'#10'p|fontSize=10;leading=12.0;spaceAfter=9||dog. and' +
    ' lazy letters un'#194#173'be'#194#173'liev'#194#173'able a<br/> '#10 +
    '}'#10'c|22|0|a~b~c~d'#10'f|23|0'#10'anchor|spot'#10'}'#10'f|24|0'#10 +
    'p|fontSize=15;leading=18.0||reportlab letters un'#194#173'be'#194#173 +
    'liev'#194#173'able hy'#194#173'phen'#194#173'ation and '#226#130#172 +
    '5 &lt;tag&gt; fox and jumps table '#226#130#172'5 jumps of jumps j' +
    'umps the words reportlab lines na'#195#175've no'#194#160'break li' +
    'nes lines page'#10'}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table112'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=left;allowWidows=0;allowOrphans=1;justifyLastLine=3||splitting wo' +
    'rds un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5'#10 +
    'table|9|1|*|auto|hAlign=RIGHT;rowSplitRange=1 4;minRowHeights=30 1' +
    '0;spaceAfter=9'#10'o|BACKGROUND|0,2,0,4|navy'#10'o|BACKGROUND|0,1,' +
    '0,-1|HORIZONTAL2 yellow red'#10'o|LINEBEFORE|0,3,0,-1|0.5|None|1||' +
    '0|3|'#10'c|0|0|paper internationalisation~the'#10'f|1|0'#10'p|font' +
    'Size=15;leading=18.0;spaceAfter=6;allowWidows=0;linkUnderline=1||3' +
    '.14 it an page'#10'}'#10'c|2|0|27.6'#10'f|3|0'#10'p|fontSize=8;lea' +
    'ding=9.6||<super>no'#194#160'break jumps document Typography</supe' +
    'r><strike><link href="#here" underline="1" ucolor="red">and '#226#130 +
    #172'5 brown</link> an</strike> <u>reportlab 3.14 '#226#130#172'5</' +
    'u> '#10'}'#10'f|4|0'#10'table|2|2|*|auto|splitInRow=20'#10'o|VALIG' +
    'N|0,0,-1,-1|MIDDLE'#10'o|COLBACKGROUNDS|0,0,0,0|red'#10'o|RIGHTPAD' +
    'DING|1,1,1,1|0'#10'o|FONTNAME|0,0,-1,-1|Courier-Bold'#10'o|LINEBEL' +
    'OW|0,0,1,-1|0.5|rgb(10,200,30)|1||0|1|'#10'o|SPAN|0,1,0,1'#10'o|SP' +
    'AN|1,1,-1,1'#10'c|0|0|77.7'#10'c|0|1|92.1'#10'c|1|0|50.8'#10'c|1|1' +
    '|caf'#195#169#10'}'#10'p|fontSize=10;leading=12.0;fontName=Helveti' +
    'ca-Bold;leftIndent=25;textColor=red||Quick fox paragraph un'#194#173 +
    'be'#194#173'liev'#194#173'able to 3.14 fox over na'#195#175've spl' +
    'itting caf'#195#169' '#226#130#172'5 hy'#194#173'phen'#194#173'ati' +
    'on lazy hy'#194#173'phen'#194#173'ation Typography reportlab the s' +
    'plitting brown and Typography justification, page un'#194#173'be'#194 +
    #173'liev'#194#173'able'#10'p|fontSize=8;leading=9.6;spaceAfter=6;j' +
    'ustifyLastLine=3;underlineOffset=-1||<nobr>reportlab words 3.14 an' +
    ' in jumps</nobr> paper<onDraw name="dot" label="ab"/> <b>paper to ' +
    'letters paper</b> paragraph table <link href="#here" underline="1"' +
    ' ucolor="red">3.14 &amp; lines lines is</link> <font color="blue" ' +
    'size="+3">hy'#194#173'phen'#194#173'ation an and internationalisat' +
    'ion</font> caf'#195#169' '#226#130#172'5 paragraph pagena'#195#175 +
    've page '#226#130#172'5 splitting dog. no'#194#160'break justifica' +
    'tion, <link href="#here" underline="1" ucolor="blue"><sub rise="3"' +
    ' size="70%">to</sub> lazy</link><font color="#336699" size="0.2in"' +
    '><i>3.14 an it document page letters an</i> fox</font> caf'#195#169 +
    ' <i>&lt;tag&gt; justification, Quick</i> lines of splitting letter' +
    's table words fox justification,of document words a paragraph page' +
    '<unichar name="greek small letter alpha"/> the lazy&alpha;&nbsp;&#' +
    '65;&#x42;&nosuch; '#10'}'#10'c|5|0|59.7'#10'c|6|0|x'#10'f|7|0'#10'p' +
    '|fontSize=15;leading=18.0;alignment=center;allowWidows=0||'#226#130 +
    #172'5<sub rise="3" size="70%">page a internationalisation letters ' +
    'document lines</sub> <nobr><a href="https://example.com/a" color="' +
    '#336699">lines</a> '#226#130#172'5</nobr> to &lt;tag&gt; un'#194#173 +
    'be'#194#173'liev'#194#173'able <span backColor="green">is an na'#195 +
    #175've &lt;tag&gt;</span> paragraph Quick words splitting paragrap' +
    'h the Quick<greek>abc</greek> paragraph lines Typography '#226#130 +
    #172'5 &amp; justification, dog.<br/> '#10'p|fontSize=10;leading=12' +
    '.0||paper '#226#130#172'5 the of in fox paragraph hy'#194#173'phen' +
    #194#173'ation &lt;tag&gt; na'#195#175've '#10'}'#10'c|8|0|hy'#194#173 +
    'phen'#194#173'ation an~lazy'#10'}'#10'p|fontSize=15;leading=18.0;b' +
    'orderPadding=2 5||&lt;tag&gt; Typography in a';
    Sum: '38924858dd30e7033544f039f024c049'),
    (Name: 'table114'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||page no'#194 +
    #160'break the internationalisation brown splitting fox internation' +
    'alisation <i>it</i> page &lt;tag&gt; a '#226#130#172'5 justificati' +
    'on, brown <span backColor="#336699">splitting document words &amp;' +
    ' table over lazy an</span> <nobr>over 3.14 document</nobr> words r' +
    'eportlab reportlab &lt;tag&gt;<i>of reportlab un'#194#173'be'#194#173 +
    'liev'#194#173'able 3.14 dog. paragraph paper lines</i> na'#195#175 +
    've the paragraph '#10'table|9|4|auto auto 71.3 auto|auto|splitInRo' +
    'w=1;cornerRadii=8 8 8 8;longTableOptimize=0;spaceBefore=7'#10'o|GR' +
    'ID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONT|1,4,2,7|Helvetica-Bold'#10 +
    'o|BACKGROUND|1,1,1,2|VERTICAL red blue'#10'o|GRID|0,sf,3,sf|3|None' +
    '|-1||-1|1|'#10'o|HREF|1,1,3,2|https://example.com/t'#10'c|0|0|x'#10 +
    'f|0|1'#10'p|fontSize=10;leading=12.0||paragraph jumps dog. lazy la' +
    'zy '#10'p|fontSize=10;leading=12.0;alignment=center;autoLeading=mi' +
    'n;endDots= .||<bullet color="red" indent="3">a<b>b</b></bullet>hy'#194 +
    #173'phen'#194#173'ation abcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghij is'#10'}'#10'c|0|' +
    '2|29.0'#10'f|0|3'#10'p|fontSize=8;leading=9.6;underlineWidth=2;bul' +
    'letIndent=0;bulletAnchor=start;leftIndent=20|-|&lt;tag&gt; Typogra' +
    'phy &lt;tag&gt; internationalisation <strong><em><span backColor="' +
    'navy">table letters over to</span> table</em></strong>dog. justifi' +
    'cation, '#226#130#172'5 &lt;tag&gt; Typography reportlab Quick<seq' +
    ' id="x"/>splitting paper &lt;tag&gt; paragraph Typography and spli' +
    'tting letters<b>the letters an Typography to</b>'#10'p|fontSize=15' +
    ';leading=18.0;textColor=rgb(10,200,30);bulletIndent=4;bulletAnchor' +
    '=numeric;leftIndent=20|-|page xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxx page'#10'}'#10'f|1|0'#10'p|fontSize=10;le' +
    'ading=12.0;spaceBefore=5||<link href="#here" underline="1" ucolor=' +
    '"green">no'#194#160'break na'#195#175've no'#194#160'break paper T' +
    'ypography &lt;tag&gt; Typography it</link> '#10'p|fontSize=15;lead' +
    'ing=18.0;bulletIndent=4;bulletAnchor=start;leftIndent=20|-|over ta' +
    'ble WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW page hy'#194#173'phen'#194#173 +
    'ation '#226#130#172'5 it of an'#10'}'#10'f|1|1'#10'indent|10|5'#10 +
    'p|fontSize=15;leading=18.0;underlineOffset=-1||&lt;tag&gt; jumps c' +
    'af'#195#169' lazy of internationalisation <i><font color="#336699"' +
    ' size="7">jumps dog. un'#194#173'be'#194#173'liev'#194#173'able '#226 +
    #130#172'5 Typography &amp; over internationalisation</font> intern' +
    'ationalisation</i><a href="mailto:a@example.com" color="blue">jump' +
    's an no'#194#160'break</a>reportlab &lt;tag&gt; caf'#195#169'<gree' +
    'k>abc</greek>dog. and of page letters internationalisation table &' +
    'amp;&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'rule|50|2.5|rgb(10,200,3' +
    '0)|CENTER'#10'}'#10'c|1|2|a~b~c~d'#10'c|1|3|a~b~c~d'#10'c|2|1|x'#10 +
    'c|2|2|65.9'#10'c|2|3|a~b~c~d'#10'c|3|0|x'#10'f|3|2'#10'p|fontSize=' +
    '10;leading=12.0||<sub rise="3" size="70%">brown na'#195#175've</su' +
    'b>jumps words brown Quick 3.14 no'#194#160'break jumps paper <u co' +
    'lor="red" width="0.1*F" offset="-0.2*f" kind="double" gap="1">over' +
    ' un'#194#173'be'#194#173'liev'#194#173'able it fox an &lt;tag&gt; ' +
    'fox no'#194#160'break</u> hy'#194#173'phen'#194#173'ation lazy pap' +
    'er lazy letters document internationalisation a internationalisati' +
    'on jumps it page no'#194#160'break&alpha;&nbsp;&#65;&#x42;&nosuch;' +
    ' '#10'}'#10'f|3|3'#10'indent|10|5'#10'}'#10'c|4|0|Quick'#10'c|4|1|' +
    'a~b~c~d'#10'f|4|2'#10'p|fontSize=10;leading=12.0||paragraph dog. T' +
    'ypography '#10'p|fontSize=10;leading=12.0;strikeWidth=1;strikeOffs' +
    'et=2;strikeGap=2||internationalisation fox dog. is to justificatio' +
    'n, abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghij lines an'#10'}'#10'f|4|3'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;alignment=center||paper<i>splittin' +
    'g</i> <b><a href="#here" color="rgb(10,200,30)">an &amp; lazy inte' +
    'rnationalisation caf'#195#169' paragraph jumps</a> &lt;tag&gt;</b>' +
    ' <a href="mailto:a@example.com" color="rgb(10,200,30)">&amp; to re' +
    'portlab '#226#130#172'5 reportlab</a> internationalisation fox fox' +
    ' Typography<br/> <super>fox a jumps paper over fox</super> 3.14 un' +
    #194#173'be'#194#173'liev'#194#173'able to jumps reportlab<img src=' +
    '"pygold.png" width="9" height="7"/>'#10'}'#10'c|5|0|letters and~re' +
    'portlab'#10'f|5|1'#10'p|fontSize=10;leading=12.0;allowWidows=0||in' +
    ' Quick <a href="document:here" color="blue">&lt;tag&gt; in &lt;tag' +
    '&gt; in words 3.14 internationalisation words</a>&lt;tag&gt; na'#195 +
    #175've &lt;tag&gt; <strong><em>hy'#194#173'phen'#194#173'ation no'#194 +
    #160'break hy'#194#173'phen'#194#173'ation of and Quick '#226#130#172 +
    '5 jumps</em></strong> <span backColor="navy"><u color="navy" width' +
    '="0.1*F" offset="-0.2*f" kind="double" gap="1">paragraph to caf'#195 +
    #169' to an</u> over</span>'#10'}'#10'c|5|2|&'#10'c|6|1|lazy paper'#10 +
    'c|6|2|56.8'#10'c|6|3|x'#10'f|7|0'#10'p|fontSize=15;leading=18.0||b' +
    'rown&alpha;&nbsp;&#65;&#x42;&nosuch;itand Quick to table is it pag' +
    'e no'#194#160'break<img src="pygold.png"/>dog. words un'#194#173'b' +
    'e'#194#173'liev'#194#173'able in caf'#195#169' 3.14 words lines Qu' +
    'ick un'#194#173'be'#194#173'liev'#194#173'able na'#195#175've <fon' +
    't color="rgb(10,200,30)" size="-2">and internationalisation &amp; ' +
    '3.14 no'#194#160'break</font> '#10'}'#10'c|7|1|x'#10'c|7|2|brown i' +
    'n'#10'c|7|3|x'#10'c|8|0|table 3.14'#10'f|8|1'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;autoLeading=min||letters over fox justific' +
    'ation, no'#194#160'break lines '#226#130#172'5 lazy un'#194#173'be' +
    #194#173'liev'#194#173'able no'#194#160'break lazy caf'#195#169' li' +
    'nes the internationalisation '#226#130#172'5 justification, Quick ' +
    'page letters hy'#194#173'phen'#194#173'ation an the jumps internat' +
    'ionalisation'#10'anchor|spot'#10'p|fontSize=15;leading=18.0;underl' +
    'ineColor=green;strikeColor=red;bulletIndent=0;bulletAnchor=middle;' +
    'leftIndent=20|'#226#128#162'|Quick is paragraph jumps paper paragr' +
    'aph no'#194#160'break splitting paper letters isit brown no'#194#160 +
    'break 3.14 the words in brown Quick &amp; caf'#195#169' jumps is<u' +
    'nichar name="greek small letter alpha"/> lines 3.14 hy'#194#173'ph' +
    'en'#194#173'ation over 3.14'#10'}'#10'c|8|2|'#226#130#172'5 &~brow' +
    'n'#10'c|8|3|page it'#10'}';
    Sum: '10118241bc89f14e788674d84a4df6fd'),
    (Name: 'table115'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;endDots= ' +
    '.||paragraph Quick jumps justification,'#10'table|5|4|auto|20 20 3' +
    '3.3 33.3 20|repeatRows=2'#10'o|BACKGROUND|0,0,-1,-1|green'#10'o|OU' +
    'TLINE|2,0,3,4|1|rgb(10,200,30)|1|4 2|2|2|'#10'f|0|0'#10'p|fontSize' +
    '=12;leading=14.399999999999999||<a href="https://example.com/a" co' +
    'lor="green">Quick jumps it lines page internationalisation</a> '#10 +
    '}'#10'f|0|1'#10'p|fontSize=15;leading=18.0;fontName=Times-Roman||<' +
    'strong><em><i>Typography un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e no'#194#160'break the</i> letters</em></strong>'#10'p|fontSize=1' +
    '5;leading=18.0;spaceAfter=6||to Typography to paragraph WWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWW &amp; &amp; '#226#130#172'5 brown'#10'p|fo' +
    'ntSize=15;leading=18.0;alignment=justify;allowWidows=0;underlineOf' +
    'fset=-1||<strong><em>paragraph paragraph document brown lines the ' +
    'words</em></strong> over reportlab dog. in fox in no'#194#160'brea' +
    'k jumps words paper '#226#130#172'5<link href="#here" underline="1' +
    '" ucolor="blue">it it paper a in hy'#194#173'phen'#194#173'ation o' +
    'f</link> and<img src="pygold.png"/> <u>words words of fox Quick</u' +
    '> paragraph paragraph lines un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble no'#194#160'break<br/> <link href="#here" underline="1" ucolor' +
    '="green"><super>the</super> is</link> is lines justification,&alph' +
    'a;&nbsp;&#65;&#x42;&nosuch; <super>a page is '#226#130#172'5</supe' +
    'r>over document of na'#195#175've 3.14 document<i>brown</i> <b><st' +
    'rike>paper words 3.14</strike> lazy</b> it internationalisation na' +
    #195#175've Typography lazy<unichar code="0x20ac"/> <font color="gr' +
    'een" size="+3">letters un'#194#173'be'#194#173'liev'#194#173'able ' +
    'hy'#194#173'phen'#194#173'ation lazy table</font> '#10'}'#10'c|0|2' +
    '|a~b~c~d'#10'c|0|3|document'#10'c|1|0|table over~is'#10'f|1|1'#10'p' +
    '|fontSize=10;leading=12.0||document xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx internationalisation'#10'p|fontSize' +
    '=8;leading=9.6;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|'#226 +
    #128#162'|WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW lines is'#10'}'#10'f|1|' +
    '2'#10'p|fontSize=10;leading=12.0;alignment=justify;allowWidows=0||' +
    'page the internationalisation reportlab over reportlab page over<s' +
    'eq/>'#10'p|fontSize=15;leading=18.0||<bullet color="red" indent="3' +
    '">a<b>b</b></bullet><strong><em>caf'#195#169' &lt;tag&gt; document' +
    ' 3.14 lines over to</em></strong> '#10'}'#10'c|1|3|x'#10'f|2|0'#10 +
    'p|fontSize=10;leading=12.0;allowOrphans=1||<bullet color="red" ind' +
    'ent="3">a<b>b</b></bullet>caf'#195#169' words'#10'}'#10'c|2|1|a~b~' +
    'c~d'#10'c|2|2|3.14'#10'f|2|3'#10'p|fontSize=12;leading=14.39999999' +
    '9999999;textTransform=capitalize||table justification, justificati' +
    'on, splitting it lines &amp; letters un'#194#173'be'#194#173'liev'#194 +
    #173'able in splitting na'#195#175've hy'#194#173'phen'#194#173'ati' +
    'on na'#195#175've in '#10'}'#10'f|3|0'#10'table|2|2|auto|auto auto' +
    '|repeatRows=2;splitInRow=1;longTableOptimize=0;spaceAfter=9'#10'o|' +
    'VALIGN|0,0,-1,-1|TOP'#10'o|INNERGRID|0,0,-1,-1|3|green|2||0|1|'#10 +
    'o|FONT|0,1,1,1|Courier|8'#10'o|GRID|0,0,1,1|0|green|1|3|2|2|2.5'#10 +
    'o|LINEAFTER|1,sl,1,sl|1|None|1|3|2|1|'#10'c|0|0|x'#10'c|0|1|3.14 a' +
    'n~document'#10'c|1|0|a~b~c~d'#10'c|1|1|a~b~c~d'#10'}'#10'}'#10'c|3' +
    '|1|x'#10'f|3|2'#10'p|fontSize=10;leading=12.0;justifyLastLine=3||<' +
    'b><font face="Courier">na'#195#175've over hy'#194#173'phen'#194#173 +
    'ation</font> internationalisation</b> '#10'}'#10'c|4|0|77.7'#10'f|' +
    '4|1'#10'p|fontSize=12;leading=14.399999999999999;alignment=right;s' +
    'paceBefore=5;borderColor=red;borderWidth=1;borderRadius=3;underlin' +
    'eOffset=-0.3*L||<u><nobr>3.14 na'#195#175've an</nobr> in</u> <a h' +
    'ref="https://example.com/a" color="blue">table hy'#194#173'phen'#194 +
    #173'ation document a is</a>'#10'}'#10'c|4|2|x'#10'c|4|3|x'#10'}';
    Sum: 'e6bbf252d34fe167130b25d6d4c3cc05'),
    (Name: 'table116'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=8;leading=9.6;spaceBefore' +
    '=5||page na'#195#175've internationalisation it'#10'table|5|4|* 30' +
    '% auto 50|auto|'#10'o|ALIGN|0,0,-1,-1|CENTER'#10'o|BACKGROUND|0,0,' +
    '-1,-1|red'#10'o|INNERGRID|2,1,3,-1|3|#336699|2||0|3|1'#10'o|OUTLIN' +
    'E|0,0,-1,-1|3|None|1||1|1|1'#10'o|VALIGN|3,3,3,4|TOP'#10'o|BACKGRO' +
    'UND|0,0,-1,-1|VERTICAL red blue'#10'o|NOSPLIT|0,1,0,3'#10'c|0|0|x'#10 +
    'c|0|1|1.8'#10'c|0|2|x'#10'c|0|3|of'#10'c|1|0|na'#195#175've'#10'c|' +
    '1|1|fox'#10'f|1|2'#10'table|2|2|auto 50|auto|spaceAfter=9'#10'o|GR' +
    'ID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|INNERGRID|0,0,0,-1|0.5|None|0' +
    '||2|1|'#10'o|BACKGROUND|0,0,-1,-1|VERTICAL2 red navy'#10'o|GRID|0,' +
    '1,0,1|0.5|blue|-1||2|1|1'#10'o|FONT|0,0,0,0|Helvetica-Bold'#10'o|C' +
    'OLBACKGROUNDS|1,0,1,0|rgb(10,200,30)'#10'o|LINEBELOW|0,0,0,1|0.25|' +
    'rgb(10,200,30)|1||1|3|2.5'#10'o|GRID|1,0,1,-1|0.5|rgb(10,200,30)|1' +
    '||-1|3|2.5'#10'o|SPAN|1,1,-1,1'#10'f|0|1'#10'p|fontSize=10;leading' +
    '=12.0||dog. lines words lazy words of Typography words caf'#195#169 +
    ' &lt;tag&gt; &amp; 3.14 lazy an paragraph reportlab brown brown a ' +
    'the over jumps an table Typography'#10'p|fontSize=15;leading=18.0|' +
    '|in paper paper document reportlab jumps 3.14<br/> <span backColor' +
    '="blue">'#226#130#172'5 paper brown 3.14 internationalisation na'#195 +
    #175've</span> '#10'p|fontSize=10;leading=12.0;alignment=left;under' +
    'lineOffset=-1||to &lt;tag&gt; Quick and <super>in</super> <u>to do' +
    'cument Typography hy'#194#173'phen'#194#173'ation lazy internation' +
    'alisation reportlab</u> '#10'}'#10'c|1|0|a~b~c~d'#10'}'#10'}'#10'c' +
    '|1|3|na'#195#175've'#10'c|2|0|table paper~3.14'#10'c|2|1|13.9'#10'f' +
    '|2|2'#10'p|fontSize=15;leading=18.0||<para align="right" fg="blue"' +
    ' size="9" lindent="+5">to na'#195#175've caf'#195#169' fox of&alph' +
    'a;&nbsp;&#65;&#x42;&nosuch;</para>'#10'}'#10'c|2|3|x'#10'c|3|0|x'#10 +
    'c|3|1|79.5'#10'c|3|2|x'#10'f|3|3'#10'p|fontSize=12;leading=14.3999' +
    '99999999999||lazy caf'#195#169' document un'#194#173'be'#194#173'l' +
    'iev'#194#173'able 3.14 internationalisation is '#226#130#172'5 rep' +
    'ortlab'#10'}'#10'c|4|0|to'#10'c|4|1|33.1'#10'c|4|2|caf'#195#169#10 +
    'c|4|3|lines no'#194#160'break~Quick'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table117'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|4|auto auto * auto|auto|repe' +
    'atRows=1;splitInRow=20;hAlign=RIGHT;longTableOptimize=0'#10'o|VALI' +
    'GN|0,0,-1,-1|MIDDLE'#10'o|BACKGROUND|0,0,-1,-1|HORIZONTAL2 yellow ' +
    'rgb(10,200,30)'#10'o|RIGHTPADDING|1,0,3,2|0'#10'o|BACKGROUND|0,0,-' +
    '1,-1|LINEARGRADIENT 0.1 0.2 0.9 1 1 red rgb(10,200,30)'#10'o|HREF|' +
    '0,1,1,2|https://example.com/t'#10'o|GRID|0,0,-1,-1|1|rgb(10,200,30' +
    ')|-1|4 2|-1|1|1'#10'o|LINEBELOW|0,0,-1,-1|1|green|-1||-1|2|1'#10'o' +
    '|BOX|1,si,2,si|0.5|navy|0||1|1|2.5'#10'c|0|0|13.2'#10'f|0|1'#10'p|' +
    'fontSize=10;leading=12.0;fontName=Helvetica||<span backColor="gree' +
    'n"><u>table of &lt;tag&gt; paragraph an</u> an</span> reportlab <f' +
    'ont face="Helvetica-Bold">no'#194#160'break caf'#195#169' table it' +
    '</font><span backColor="blue"><u>'#226#130#172'5 jumps lines an th' +
    'e is</u> &amp;</span> 3.14 3.14 paper the to<a name="here"/>caf'#195 +
    #169' page it <i>un'#194#173'be'#194#173'liev'#194#173'able '#226#130 +
    #172'5 &lt;tag&gt; hy'#194#173'phen'#194#173'ation lines</i> '#10'}' +
    #10'f|0|2'#10'indent|10|5'#10'rule|40|1|red|LEFT'#10'p|fontSize=8;l' +
    'eading=9.6;spaceBefore=12;borderPadding=3||<i>Quick jumps</i> jump' +
    's paragraph internationalisation splitting fox no'#194#160'break u' +
    'n'#194#173'be'#194#173'liev'#194#173'able caf'#195#169' '#10'}'#10 +
    'c|0|3|it &'#10'c|1|1|a~b~c~d'#10'f|1|2'#10'p|fontSize=10;leading=1' +
    '2.0;alignment=justify;leftIndent=10;justifyBreaks=1||<i><b>Typogra' +
    'phy of Quick</b> the</i> <u>a</u> dog. internationalisation an ove' +
    'r internationalisation caf'#195#169' <b>lazy &amp; reportlab it</b' +
    '> '#10'}'#10'c|1|3|Quick jumps~fox'#10'c|2|0|13.2'#10'c|2|1|fox'#10 +
    'c|2|2|a~b~c~d'#10'c|2|3|reportlab the~paragraph'#10'c|3|0|a~b~c~d'#10 +
    'f|3|1'#10'p|fontSize=10;leading=12.0;textTransform=none||<link hre' +
    'f="#here" underline="1" ucolor="red">justification, over paragraph' +
    ' &lt;tag&gt; reportlab to justification, document</link>'#10'p|fon' +
    'tSize=8;leading=9.6;borderColor=navy;borderWidth=1.5;underlineWidt' +
    'h=0.05*F||words<unichar code="0x20ac"/>jumps fox lazy an caf'#195#169 +
    ' internationalisation of and'#10'}'#10'c|3|2|lazy paragraph'#10'f|' +
    '3|3'#10'p|fontSize=10;leading=12.0||<bullet color="red" indent="3"' +
    '>a<b>b</b></bullet>fox Typography no'#194#160'break justification,' +
    ' caf'#195#169' to 3.14 to un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le and brown brown Quick no'#194#160'break xxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx un'#194#173'be'#194#173'liev' +
    #194#173'able internationalisation brown words internationalisation' +
    ' and splitting to it is lazy'#10'p|fontSize=10;leading=12.0;rightI' +
    'ndent=15||caf'#195#169' in paper caf'#195#169' Quick in na'#195#175 +
    've WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW it lines to document reportla' +
    'b words no'#194#160'break jumps jumps of Typography is internation' +
    'alisation and 3.14 Typography a words'#10'p|fontSize=15;leading=18' +
    '.0;spaceAfter=9||<super>no'#194#160'break</super><sub rise="3" siz' +
    'e="70%"><nobr>of lines</nobr> table</sub> 3.14 no'#194#160'breakli' +
    'nes words 3.14 paper the paper Quick page <super>to the caf'#195#169 +
    ' splitting</super> no'#194#160'break no'#194#160'breakQuick a is<s' +
    'uper>&amp; caf'#195#169' caf'#195#169' &lt;tag&gt; document</super' +
    '>'#10'}'#10'c|4|0|splitting of~to'#10'c|4|1|60.7'#10'c|4|2|a~b~c~d' +
    #10'}';
    Sum: '174c670684f7905e5837c1d03d8e5494'),
    (Name: 'table118'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0||of 3.14 ' +
    'un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5 words p' +
    'aper of jumps in<super><i>&amp;</i> over</super> '#226#130#172'5 '#226 +
    #130#172'5 is letters<a name="here"/> <a href="document:here" color' +
    '="navy">letters paragraph paragraph</a> <font color="red" size="0.' +
    '2in">lazy letters a dog. the justification, justification, Typogra' +
    'phy</font> <font face="Symbol">to dog. &amp; document fox</font> <' +
    'nobr>dog. na'#195#175've table brown it</nobr> <sub rise="3" size=' +
    '"70%">caf'#195#169'</sub><link href="#here" underline="1" ucolor="' +
    '#336699">&amp; 3.14 dog. na'#195#175've</link> '#10'table|1|4|* * ' +
    'auto auto|auto|'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|COLBA' +
    'CKGROUNDS|1,0,1,-1|#336699'#10'o|INNERGRID|0,0,3,-1|0|blue|2|4 2|0' +
    '|1|'#10'c|0|0|26.7'#10'f|0|1'#10'p|fontSize=15;leading=18.0||to un' +
    #194#173'be'#194#173'liev'#194#173'able page splitting Typography <' +
    'i>in words table</i> <font face="times">reportlab the internationa' +
    'lisation over a it</font> the lines reportlab jumps <a href="#here' +
    '" color="blue">&amp; to &amp; lazy &amp; words dog. page</a> '#10'}' +
    #10'f|0|2'#10'p|fontSize=10;leading=12.0;alignment=left;leftIndent=' +
    '25;spaceAfter=9;borderColor=blue;borderWidth=1.5;linkUnderline=1||' +
    '<a href="mailto:a@example.com" color="rgb(10,200,30)">&amp; caf'#195 +
    #169' words it Quick</a> '#10'}'#10'c|0|3|'#226#130#172'5 of'#10'}';
    Sum: '5c5acdb0d432b16337fb381ca739f977'),
    (Name: 'table120'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|3|4|auto|auto|hAlign=LEFT'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|OUTLINE|1,1,1,1|0|None|1||' +
    '2|2|'#10'o|BACKGROUND|1,0,1,1|VERTICAL2 red blue'#10'o|LEFTPADDING' +
    '|0,1,0,2|2'#10'o|SPAN|0,2,0,2'#10'c|0|0|letters no'#194#160'break~' +
    'hy'#194#173'phen'#194#173'ation'#10'c|0|1|x'#10'c|0|2|a~b~c~d'#10'c' +
    '|0|3|a~b~c~d'#10'c|1|0|43.7'#10'c|1|1|a~b~c~d'#10'c|1|2|of to'#10'f' +
    '|1|3'#10'p|fontSize=12;leading=14.399999999999999;spaceBefore=5;au' +
    'toLeading=max;textColor=blue||page jumps '#226#130#172'5 no'#194#160 +
    'break fox over justification, and document is &amp; na'#195#175've' +
    ' &lt;tag&gt; fox lazy Quick 3.14 to abcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij lazy ' +
    'table page document lazy fox reportlab 3.14 it lines dog. page'#10 +
    '}'#10'f|2|0'#10'p|fontSize=8;leading=9.6||<para align="right" fg="' +
    'blue" size="9" lindent="+5"><span backColor="navy">in</span> <link' +
    ' href="#here" underline="1" ucolor="red">&amp; page jumps</link> <' +
    'span backColor="navy">hy'#194#173'phen'#194#173'ation an</span> pa' +
    'per 3.14 paper Typography an 3.14 brown '#226#130#172'5 <sub rise=' +
    '"3" size="70%"><b>over splitting is lines of lazy</b> fox</sub> no' +
    #194#160'break<unichar code="0x20ac"/> Typography table hy'#194#173 +
    'phen'#194#173'ation document dog. page </para>'#10'p|fontSize=8;le' +
    'ading=9.6||<u color="red" width="0.1*F" offset="-0.2*f" kind="doub' +
    'le" gap="1"><span backColor="rgb(10,200,30)">an</span> the</u> dog' +
    '. and justification, document fox <font face="Helvetica-Bold">docu' +
    'ment table page of</font> '#10'}'#10'f|2|1'#10'p|fontSize=8;leadin' +
    'g=9.6;textColor=rgb(10,200,30);borderColor=red;borderWidth=1;borde' +
    'rRadius=3;bulletIndent=0;bulletAnchor=middle;leftIndent=20|-|lazy<' +
    'greek>abc</greek> jumps paragraph brown<img src="pygold.png"/>'#10 +
    'p|fontSize=12;leading=14.399999999999999||Typography the un'#194#173 +
    'be'#194#173'liev'#194#173'able no'#194#160'break WWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWW a and hy'#194#173'phen'#194#173'ation of'#10'p|fo' +
    'ntSize=10;leading=12.0;autoLeading=off;bulletIndent=4;bulletAnchor' +
    '=end;leftIndent=20|-|lines in is words '#226#130#172'5 &lt;tag&gt;' +
    ' jumps it and and brown letters caf'#195#169' no'#194#160'break in' +
    'ternationalisation it paragraph reportlab of of lazy paper to un'#194 +
    #173'be'#194#173'liev'#194#173'able caf'#195#169#10'}'#10'c|2|2|a~b' +
    '~c~d'#10'c|2|3|&lt;tag&gt; words~words'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table121'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;alignment' +
    '=justify||of un'#194#173'be'#194#173'liev'#194#173'able is un'#194 +
    #173'be'#194#173'liev'#194#173'able'#10'table|9|1|71.3|auto|repeatR' +
    'ows=2;spaceBefore=7;spaceAfter=9'#10'o|GRID|0,0,-1,-1|0.5|black|1|' +
    '|1|1|'#10'o|FONT|0,0,-1,-1|Helvetica-Bold'#10'c|0|0|x'#10'f|1|0'#10 +
    'sp|0|5'#10'}'#10'c|2|0|48.4'#10'c|3|0|na'#195#175've caf'#195#169#10 +
    'c|4|0|fox it'#10'c|5|0|x'#10'f|6|0'#10'p|fontSize=15;leading=18.0|' +
    '|<para align="right" fg="blue" size="9" lindent="+5">to page justi' +
    'fication, page Quick reportlab dog. paragraph the an over brown an' +
    'd in of a &amp; an caf'#195#169' Typography letters caf'#195#169' ' +
    'letters fox &lt;tag&gt;</para>'#10'p|fontSize=10;leading=12.0;allo' +
    'wWidows=0||caf'#195#169' justification,'#10'p|fontSize=10;leading=' +
    '12.0;autoLeading=min||na'#195#175've hy'#194#173'phen'#194#173'ati' +
    'on of letters &lt;tag&gt;<super>caf'#195#169' it table Typography<' +
    '/super> <i><link href="#here" underline="1" ucolor="navy">internat' +
    'ionalisation lazy</link> paragraph</i>&lt;tag&gt; dog. and Quick f' +
    'ox '#226#130#172'5<a name="here"/>document the is is lazy &amp; is' +
    ' an na'#195#175've paper justification,<img src="pygold.png" width' +
    '="9" height="7"/> '#10'}'#10'f|7|0'#10'p|fontSize=12;leading=14.39' +
    '9999999999999||paper in<onDraw name="dot" label="ab"/> <i>'#226#130 +
    #172'5 '#226#130#172'5</i> 3.14 caf'#195#169' a table justification' +
    ', no'#194#160'break<a name="here"/>letters the na'#195#175've docu' +
    'ment 3.14 lines lines &amp; of paper an words table of words'#10'}' +
    #10'f|8|0'#10'anchor|spot'#10'}'#10'}'#10'p|fontSize=8;leading=9.6;' +
    'fontName=Courier||&amp; internationalisation abcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hij paragraph of';
    Sum: 'error: LayoutError'),
    (Name: 'table122'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=10;leading=12.0;backColor' +
    '=navy;borderColor=#336699;borderWidth=1.5;endDots=.||in the<br/> <' +
    'strike>dog.</strike> &amp; caf'#195#169' dog. page na'#195#175've ' +
    '&lt;tag&gt; document words '#10'table|25|2|*|auto|'#10'o|LINEABOVE' +
    '|0,14,1,21|1|navy|1||1|3|'#10'o|VALIGN|0,23,0,23|MIDDLE'#10'c|0|0|' +
    '11.1'#10'c|0|1|x'#10'c|1|0|jumps is'#10'f|2|0'#10'p|fontSize=8;lea' +
    'ding=9.6;borderPadding=1 2 3 4;underlineOffset=-1||<u color="rgb(1' +
    '0,200,30)" width="0.1*F" offset="-0.2*f" kind="double" gap="1">pag' +
    'e splitting the</u> caf'#195#169' &amp; of &amp; to of paragraph 3' +
    '.14 <strike><i>fox the lazy lines internationalisation the justifi' +
    'cation,</i> internationalisation</strike><u>'#226#130#172'5 justif' +
    'ication,</u> Typography lines no'#194#160'break paper a Quick of '#226 +
    #130#172'5<a href="pdf:other.pdf" color="red"><a href="https://exam' +
    'ple.com/a" color="navy">table 3.14 document</a> hy'#194#173'phen'#194 +
    #173'ation</a> '#10'}'#10'c|2|1|justification, in'#10'c|3|0|a~b~c~d' +
    #10'c|3|1|66.4'#10'f|4|0'#10'p|fontSize=15;leading=18.0;alignment=j' +
    'ustify;rightIndent=10;spaceAfter=9;allowWidows=0;allowOrphans=1;en' +
    'dDots= .;strikeWidth=1;strikeOffset=2;strikeGap=2||<link href="#he' +
    're" underline="1" ucolor="red"><nobr>3.14 to it hy'#194#173'phen'#194 +
    #173'ation &amp; reportlab paper</nobr> in</link> the international' +
    'isation &amp; na'#195#175've reportlab and to the and of&alpha;&nb' +
    'sp;&#65;&#x42;&nosuch;<link href="#here" underline="1" ucolor="#33' +
    '6699">na'#195#175've</link> it na'#195#175've '#226#130#172'5 un'#194 +
    #173'be'#194#173'liev'#194#173'able hy'#194#173'phen'#194#173'ation' +
    ' fox an Typography <i>and over table lazy document na'#195#175've ' +
    '&amp;</i> '#10'}'#10'c|4|1|a~b~c~d'#10'f|5|0'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;spaceAfter=6||paragraph no'#194#160'break ' +
    'Quick caf'#195#169' <font color="#336699" size="+3">words</font> d' +
    'og. brown the table lazy to Typography <span backColor="red">to &l' +
    't;tag&gt; lazy document</span><link href="#here" underline="1" uco' +
    'lor="blue">jumps na'#195#175've it page letters fox</link> <u>brow' +
    'n fox '#226#130#172'5 splitting a</u> '#10'}'#10'c|5|1|87.6'#10'c|' +
    '6|0|dog. of'#10'c|6|1|a~b~c~d'#10'f|7|0'#10'p|fontSize=15;leading=' +
    '18.0;linkUnderline=1||na'#195#175've 3.14'#10'}'#10'c|7|1|is over~' +
    'splitting'#10'f|8|0'#10'p|fontSize=10;leading=12.0||<para align="r' +
    'ight" fg="blue" size="9" lindent="+5">words WWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWW lines</para>'#10'}'#10'f|8|1'#10'p|fontSize=15;leading' +
    '=18.0||&amp; 3.14 an the it itof Quick words '#226#130#172'5 caf'#195 +
    #169' '#10'}'#10'c|9|0|lazy it~reportlab'#10'f|10|0'#10'p|fontSize=' +
    '10;leading=12.0;backColor=green;spaceShrinkage=0||<span backColor=' +
    '"green"><nobr>un'#194#173'be'#194#173'liev'#194#173'able and caf'#195 +
    #169' in of page</nobr> splitting</span> <a href="pdf:other.pdf" co' +
    'lor="blue">3.14 it brown</a> <i>paragraph document paragraph</i> <' +
    'strike>lazy na'#195#175've document</strike> a table no'#194#160'b' +
    'reak an hy'#194#173'phen'#194#173'ation in of <nobr>a over</nobr>3' +
    '.14 words of '#10'}'#10'c|10|1|Quick in~the'#10'c|11|0|lines split' +
    'ting~paragraph'#10'c|11|1|the paragraph'#10'c|12|0|Typography'#10'c' +
    '|12|1|36.8'#10'c|13|1|a~b~c~d'#10'f|14|0'#10'p|fontSize=12;leading' +
    '=14.399999999999999||<i>table Typography a justification, dog. wor' +
    'ds it to</i>'#10'}'#10'c|14|1|& of'#10'f|15|0'#10'p|fontSize=8;lea' +
    'ding=9.6||<u>of 3.14 3.14 no'#194#160'break table no'#194#160'brea' +
    'k</u> '#10'p|fontSize=10;leading=12.0||paragraph of paper justific' +
    'ation, letters &lt;tag&gt; of 3.14 splitting Typography paper the ' +
    'page Typography abcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghij justification, Quick Typo' +
    'graphy to it na'#195#175've table lazy &lt;tag&gt; internationalis' +
    'ation paragraph'#10'p|fontSize=8;leading=9.6;rightIndent=10;spaceB' +
    'efore=5||<b>&amp; it fox internationalisation</b> <font color="#33' +
    '6699" size="14">splitting caf'#195#169' dog. the over of</font> sp' +
    'litting it Typography lazy '#226#130#172'5 document is &lt;tag&gt;' +
    ' 3.14 &amp;<unichar name="greek small letter alpha"/> is<img src="' +
    'pygold.png"/>table page reportlab words a an internationalisation ' +
    'lines '#10'}'#10'c|15|1|reportlab fox'#10'f|16|0'#10'p|fontSize=8;' +
    'leading=9.6||justification, an a page jumps 3.14 over it xxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'}'#10'c|16' +
    '|1|x'#10'f|17|1'#10'p|fontSize=10;leading=12.0;spaceBefore=5||na'#195 +
    #175've to Typography jumps '#226#130#172'5 Quick caf'#195#169' Typ' +
    'ography '#10'}'#10'f|18|0'#10'p|fontSize=10;leading=12.0;bulletInd' +
    'ent=0;bulletAnchor=end;leftIndent=20|-|caf'#195#169'<img src="pygo' +
    'ld.png" width="9" height="7"/> &lt;tag&gt; over lines lines intern' +
    'ationalisation<unichar code="0x20ac"/> fox words jumps '#226#130#172 +
    '5 <font color="red" size="+3">brown no'#194#160'break un'#194#173'b' +
    'e'#194#173'liev'#194#173'able and it of na'#195#175've letters</fo' +
    'nt> fox &amp; is brown lazy paper<img src="pygold.png" width="9" h' +
    'eight="7"/> internationalisation un'#194#173'be'#194#173'liev'#194 +
    #173'able 3.14&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'}'#10'f|18|1'#10 +
    'p|fontSize=8;leading=9.6;alignment=justify;spaceAfter=9;allowWidow' +
    's=0||<strong><em>Typography fox justification, over un'#194#173'be' +
    #194#173'liev'#194#173'able &lt;tag&gt; Typography</em></strong> pa' +
    'ragraph Typography overand letters &amp; internationalisationhy'#194 +
    #173'phen'#194#173'ation page <u color="rgb(10,200,30)" width="0.1*' +
    'F" offset="-0.2*f" kind="double" gap="1">fox page</u>of letters re' +
    'portlab reportlab<img src="pygold.png"/> a in paragraph'#10'p|font' +
    'Size=15;leading=18.0;rightIndent=10||lines caf'#195#169#10'p|fontS' +
    'ize=15;leading=18.0||<b>letters table Typography no'#194#160'break' +
    '</b> '#10'}'#10'c|19|0|& jumps'#10'c|19|1|x'#10'f|20|0'#10'p|fontS' +
    'ize=10;leading=12.0||paragraph splitting &lt;tag&gt; Typography in' +
    'ternationalisation an the and over xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxx caf'#195#169' caf'#195#169' paper th' +
    'e words splitting &lt;tag&gt; fox un'#194#173'be'#194#173'liev'#194 +
    #173'able brown and no'#194#160'break justification, Quick na'#195#175 +
    've to'#10'}'#10'c|20|1|dog. no'#194#160'break'#10'c|21|0|lines'#10 +
    'c|21|1|no'#194#160'break in~na'#195#175've'#10'c|22|0|& is~&'#10'c' +
    '|22|1|fox'#10'c|23|0|3.14 &~and'#10'c|23|1|na'#195#175've'#10'c|24' +
    '|0|46.7'#10'c|24|1|x'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table123'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|2|30% *|auto|repeatRows=0 2;' +
    'splitInRow=1;rowSplitRange=2 -2'#10'o|LINEBEFORE|0,0,-1,-1|0.5|rgb' +
    '(10,200,30)|1||-1|1|1'#10'o|LEADING|0,0,0,-1|16'#10'o|GRID|0,0,1,-' +
    '1|1|rgb(10,200,30)|1||1|1|'#10'o|BACKGROUND|0,0,-1,-1|RADIALGRADIE' +
    'NT 0.5 0.5 0.7 min 0 white navy'#10'o|LINEBEFORE|1,si,1,si|3|None|' +
    '-1||2|1|'#10'o|LINEAFTER|0,0,-1,-1|1|None|1||2|3|'#10'o|FONT|0,1,1' +
    ',1|Courier|8'#10'c|0|0|15.6'#10'c|1|0|x'#10'c|1|1|words'#10'}'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=justify;fontName' +
    '=Helvetica-Bold;spaceBefore=5;bulletIndent=0;bulletAnchor=end;left' +
    'Indent=20|12.5|to splitting dog. it jumps ';
    Sum: '4b86782cff5ac49a7f477c7b1b91a546'),
    (Name: 'table124'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|3|3|auto 30% auto|auto|repeatR' +
    'ows=0 2;splitInRow=20'#10'c|0|0|20.1'#10'c|0|1|x'#10'f|0|2'#10'p|f' +
    'ontSize=15;leading=18.0;alignment=justify;rightIndent=10;autoLeadi' +
    'ng=max;underlineWidth=2;strikeWidth=1;strikeOffset=2;strikeGap=2;l' +
    'inkUnderline=1||hy'#194#173'phen'#194#173'ation fox hy'#194#173'ph' +
    'en'#194#173'ation Quick fox paper words hy'#194#173'phen'#194#173'a' +
    'tion it '#10'}'#10'c|1|0|internationalisation lazy'#10'f|1|1'#10'i' +
    'ndent|10|5'#10'table|2|2|auto 50|auto 20|spaceBefore=7'#10'o|GRID|' +
    '0,0,-1,-1|0.5|black|1||1|1|'#10'o|BOTTOMPADDING|1,0,1,1|1.5'#10'o|' +
    'ROWBACKGROUNDS|0,0,-1,-1|green'#10'o|BACKGROUND|0,0,-1,-1|VERTICAL' +
    ' red blue'#10'o|BACKGROUND|1,0,1,0|LINEARGRADIENT 0.1 0.2 0.9 1 1 ' +
    'red #336699'#10'o|BOX|0,0,0,1|0.5|#336699|2|4 2|1|2|'#10'o|OUTLINE' +
    '|1,-2,1,-1|1|blue|1|4 2|2|2|'#10'c|0|0|over is'#10'f|0|1'#10'p|fon' +
    'tSize=10;leading=12.0;rightIndent=10;textColor=rgb(10,200,30);allo' +
    'wWidows=0;spaceShrinkage=0.1||fox fox paragraph over lazy lazy fox' +
    ' page in brown reportlab page table a hy'#194#173'phen'#194#173'at' +
    'ion '#226#130#172'5 un'#194#173'be'#194#173'liev'#194#173'able jum' +
    'ps brown na'#195#175've is paragraph page jumps the table lazy no'#194 +
    #160'break un'#194#173'be'#194#173'liev'#194#173'able dog.'#10'}'#10 +
    '}'#10'p|fontSize=8;leading=9.6||an page &amp; &lt;tag&gt; '#226#130 +
    #172'5 Quick na'#195#175've &amp; an paragraph<br/> fox &amp; in br' +
    'own 3.14 table and justification, 3.14 and to <i>an the hy'#194#173 +
    'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able caf' +
    #195#169'</i> '#10'}'#10'c|1|2|82.4'#10'f|2|1'#10'p|fontSize=8;lead' +
    'ing=9.6;allowOrphans=1||to<img src="pygold.png"/> <b>over it the i' +
    't dog. Typography</b> <u color="green" width="0.1*F" offset="-0.2*' +
    'f" kind="double" gap="1">splitting &amp; justification, splitting ' +
    'Typography internationalisation</u> '#10'}'#10'c|2|2|a~b~c~d'#10'}' +
    #10'p|fontSize=12;leading=14.399999999999999||<bullet color="red" i' +
    'ndent="3">a<b>b</b></bullet>the Quick of abcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij ' +
    'splitting';
    Sum: 'error: LayoutError'),
    (Name: 'table126'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|3|4|30% auto auto auto|auto|'#10 +
    'o|INNERGRID|0,0,2,1|0|blue|0|3|1|1|'#10'o|TOPPADDING|0,0,-1,-1|8'#10 +
    'o|OUTLINE|2,1,3,-1|0.25|navy|-1|4 2|1|3|'#10'c|0|0|and dog.~of'#10 +
    'f|0|1'#10'p|fontSize=10;leading=12.0;alignment=justify;spaceAfter=' +
    '9;autoLeading=off||in na'#195#175've lazy lines of lines is hy'#194 +
    #173'phen'#194#173'ation paper to un'#194#173'be'#194#173'liev'#194 +
    #173'able paper brown fox na'#195#175've justification, paper justi' +
    'fication, no'#194#160'break paper of justification, fox abcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghij Typography over document &amp; caf'#195#169' over j' +
    'ustification,'#10'}'#10'c|0|2|x'#10'c|0|3|letters of~hy'#194#173'p' +
    'hen'#194#173'ation'#10'c|1|0|Quick'#10'c|1|1|words lines~Typograph' +
    'y'#10'c|1|2|a~b~c~d'#10'f|1|3'#10'p|fontSize=12;leading=14.3999999' +
    '99999999;spaceBefore=5||paper splitting '#226#130#172'5 caf'#195#169 +
    ' in brown splitting jumps'#10'}'#10'c|2|0|and'#10'f|2|1'#10'p|font' +
    'Size=12;leading=14.399999999999999||lazy Typography WWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWW'#10'p|fontSize=12;leading=14.399999999999999||' +
    '<i>lazy to justification, in paragraph Quick brown it</i>'#10'}'#10 +
    'f|2|2'#10'p|fontSize=12;leading=14.399999999999999||dog. lazy &lt;' +
    'tag&gt; <i>letters 3.14 an and in in</i> lines and paragraph dog. ' +
    'caf'#195#169' document table letters reportlab<a href="document:he' +
    're" color="red">hy'#194#173'phen'#194#173'ation '#226#130#172'5</a' +
    '> jumps inna'#195#175've reportlab page reportlab<br/> '#10'}'#10'c' +
    '|2|3|x'#10'}'#10'p|fontSize=15;leading=18.0||<strike>international' +
    'isation Quick &amp; 3.14 caf'#195#169' paper of Typography</strike' +
    '> ';
    Sum: 'error: LayoutError'),
    (Name: 'table127'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|1|3|25%|25|cornerRadii=0 0 12 ' +
    '4'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|LINEAFTER|1,0,1,0|0' +
    '|green|-1|4 2|1|1|2.5'#10'c|0|0|it to~a'#10'c|0|1|letters hy'#194#173 +
    'phen'#194#173'ation~to'#10'c|0|2|x'#10'}';
    Sum: '0880d8927de5dd3728a8b05bbba1f5cf'),
    (Name: 'table128'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|9|1|auto|auto|splitInRow=1;spa' +
    'ceAfter=9'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|TOPPADDING|0,1,0,-1|8'#10 +
    'o|GRID|0,si,0,si|3|None|1|3|-1|2|1'#10'o|COLBACKGROUNDS|0,6,0,7|ye' +
    'llow None'#10'o|LINEABOVE|0,0,-1,-1|0|#336699|0|3|1|2|2.5'#10'o|AL' +
    'IGN|0,5,0,-1|CENTER'#10'o|BOX|0,0,-1,-1|3|navy|2||0|1|'#10'o|SPAN|' +
    '0,3,-1,4'#10'o|SPAN|0,6,-1,8'#10'c|0|0|88.3'#10'c|1|0|the an~&'#10 +
    'c|2|0|a~b~c~d'#10'c|3|0|77.3'#10'c|4|0|a~b~c~d'#10'c|5|0|letters 3' +
    '.14'#10'c|6|0|internationalisation &lt;tag&gt;~&'#10'c|7|0|a~b~c~d' +
    #10'c|8|0|x'#10'}';
    Sum: 'bf9b2c2065975aa3490a3a6c840b3402'),
    (Name: 'table129'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|1|2|25%|auto|repeatRows=1'#10'o' +
    '|LINEAFTER|0,0,-1,-1|0.5|navy|-1||1|3|1'#10'o|FONTSIZE|1,0,1,0|14'#10 +
    'o|BACKGROUND|0,0,1,0|HORIZONTAL navy green navy'#10'o|VALIGN|1,0,1' +
    ',0|MIDDLE'#10'o|SPAN|0,0,0,0'#10'f|0|0'#10'p|fontSize=10;leading=1' +
    '2.0||<super>an over page jumps reportlab justification, no'#194#160 +
    'break</super> <a href="document:here" color="blue">letters paragra' +
    'ph '#226#130#172'5</a>table un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble un'#194#173'be'#194#173'liev'#194#173'able na'#195#175've line' +
    's Quick<span backColor="#336699"><super>reportlab justification, a' +
    'nd table in it</super> a</span><b>fox and an an</b>'#10'}'#10'c|0|' +
    '1|a~b~c~d'#10'}'#10'p|fontSize=10;leading=12.0||over a xxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx reportlab letter' +
    's';
    Sum: '6c2c9bc9a5845ad2ff2ca269eea7beb2'),
    (Name: 'table130'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|5|2|auto|auto 33.3 auto auto 2' +
    '0|repeatRows=1;splitInRow=20;splitByRow=0;spaceBefore=7'#10'o|VALI' +
    'GN|0,0,-1,-1|TOP'#10'o|INNERGRID|0,0,-1,-1|3|None|1|4 2|0|3|1'#10'o' +
    '|GRID|1,2,1,3|1|None|-1|4 2|1|2|1'#10'o|SPAN|0,4,-1,4'#10'o|SPAN|1' +
    ',1,-1,3'#10'c|0|1|3.14 no'#194#160'break'#10'f|1|0'#10'anchor|spot' +
    #10'}'#10'c|1|1|83.1'#10'f|2|0'#10'p|fontSize=15;leading=18.0;space' +
    'Shrinkage=0.1||<b>over table</b> reportlab an a &amp;'#10'}'#10'c|' +
    '3|0|no'#194#160'break'#10'c|3|1|x'#10'c|4|0|8.4'#10'c|4|1|a~b~c~d'#10 +
    '}';
    Sum: '88d17e9dca0d22fec4453e5846dc3fdc'),
    (Name: 'table131'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|1|4|auto 71.3 auto auto|auto|s' +
    'plitInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,' +
    '0,-1,-1|MIDDLE'#10'o|HREF|0,0,-1,-1|https://example.com/t'#10'f|0|' +
    '1'#10'p|fontSize=10;leading=12.0||splitting hy'#194#173'phen'#194#173 +
    'ation letters&alpha;&nbsp;&#65;&#x42;&nosuch; reportlab jumps inte' +
    'rnationalisation Typography <b><i>un'#194#173'be'#194#173'liev'#194 +
    #173'able document caf'#195#169' fox no'#194#160'break and to</i> p' +
    'aragraph</b>'#226#130#172'5 in na'#195#175've &lt;tag&gt; over in ' +
    'brown<unichar code="0x20ac"/> paragraph of the document fox'#10'ta' +
    'ble|2|2|auto|auto|splitInRow=1;cornerRadii=8 8 8 8'#10'o|VALIGN|0,' +
    '0,-1,-1|MIDDLE'#10'o|LINEBEFORE|0,0,-1,-1|1|None|1|3|-1|1|'#10'o|F' +
    'ONTSIZE|0,0,-1,-1|14'#10'o|BACKGROUND|0,sl,1,sl|red'#10'o|LINEBEFO' +
    'RE|0,0,0,1|0|green|2|4 2|-1|1|'#10'o|LINEBEFORE|0,0,1,-1|0.5|#3366' +
    '99|-1||-1|1|'#10'c|0|0|84.6'#10'c|0|1|x'#10'c|1|0|x'#10'c|1|1|a~b~' +
    'c~d'#10'}'#10'indent|10|5'#10'}'#10'c|0|2|reportlab caf'#195#169#10 +
    'f|0|3'#10'p|fontSize=12;leading=14.399999999999999;allowOrphans=1|' +
    '|and it'#10'}'#10'}';
    Sum: '342730192be598b94a20c2db6889d445'),
    (Name: 'table133'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|1|3|30% * 71.3|auto|repeatRows' +
    '=0 2'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|RIGHTPADDING|0,0' +
    ',-1,-1|0'#10'f|0|0'#10'p|fontSize=15;leading=18.0;spaceBefore=12||' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx it &l' +
    't;tag&gt;'#10'}'#10'c|0|1|x'#10'c|0|2|a~b~c~d'#10'}';
    Sum: 'f38a71dca4ce4b063555468c8e6dc39f'),
    (Name: 'table134'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;borderPadding=1 2 3 4||document to Quick paragraph na'#195#175 +
    've '#226#130#172'5 it 3.14 '#10'table|3|1|71.3|auto|repeatRows=1;s' +
    'plitInRow=20;hAlign=RIGHT;minRowHeights=30 10'#10'o|GRID|0,0,-1,-1' +
    '|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o|VALIGN|0,1,0,1' +
    '|BOTTOM'#10'o|ALIGN|0,si,0,si|LEFT'#10'o|DESTINATION|0,0,0,1|here'#10 +
    'o|BACKGROUND|0,0,-1,-1|HORIZONTAL2 yellow navy'#10'o|BACKGROUND|0,' +
    '0,-1,-1|#336699'#10'f|1|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;allowWidows=0||reportlab<seq id="x"/> dog. hy'#194#173'phen'#194 +
    #173'ation reportlab un'#194#173'be'#194#173'liev'#194#173'able lin' +
    'es '#226#130#172'5 jumps reportlab hy'#194#173'phen'#194#173'ation' +
    ' no'#194#160'break Typography internationalisation jumps words un'#194 +
    #173'be'#194#173'liev'#194#173'able to<br/> splitting lines &lt;tag' +
    '&gt; <strong><em>words letters Typography brown splitting no'#194#160 +
    'break reportlab &amp;</em></strong> '#10'}'#10'}';
    Sum: '919acf8c18e7c50e9af24289ebb9138f'),
    (Name: 'table135'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=15;leading=18.0;backColor' +
    '=#336699||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxx page lazy page na'#195#175've'#10'table|1|1|25%|auto|splitInR' +
    'ow=20;hAlign=LEFT'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VAL' +
    'IGN|0,0,-1,-1|MIDDLE'#10'c|0|0|no'#194#160'break lines~an'#10'}';
    Sum: 'a0ba79c82990db89b3b6a470d0e62d7e'),
    (Name: 'table137'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||paper do' +
    'cument of paragraph '#10'table|3|4|auto 50 * auto|auto|'#10'o|GRID' +
    '|0,0,-1,-1|0.5|black|1||1|1|'#10'o|OUTLINE|0,0,-1,-1|1|None|1||1|1' +
    '|2.5'#10'o|BOTTOMPADDING|0,0,-1,-1|1.5'#10'o|ROWBACKGROUNDS|0,-2,3' +
    ',-1|red green red'#10'o|BACKGROUND|0,0,-1,-1|LINEARGRADIENT 0.1 0.' +
    '2 0.9 1 1 red green'#10'o|GRID|0,1,3,1|0.5|#336699|1|3|2|3|2.5'#10 +
    'c|0|0|is words~to'#10'c|0|1|it '#226#130#172'5'#10'c|0|2|a reportl' +
    'ab'#10'f|0|3'#10'p|fontSize=10;leading=12.0;alignment=left;linkUnd' +
    'erline=1;bulletIndent=0;bulletAnchor=start;leftIndent=20|'#226#128 +
    #162'|<strike>jumps caf'#195#169' hy'#194#173'phen'#194#173'ation b' +
    'rown</strike> <strong><em>no'#194#160'break in paragraph</em></str' +
    'ong> un'#194#173'be'#194#173'liev'#194#173'able lines hy'#194#173'p' +
    'hen'#194#173'ation justification, table dog. and na'#195#175've an' +
    ' '#226#130#172'5 jumps <i>is of of fox na'#195#175've is paper</i>' +
    #10'}'#10'c|1|0|na'#195#175've page'#10'f|1|1'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;rightIndent=10;firstLineIndent=-8;autoLead' +
    'ing=off;borderColor=red;borderWidth=1;borderRadius=3;allowOrphans=' +
    '1;endDots=.;justifyLastLine=3;spaceShrinkage=0||Quick caf'#195#169 +
    '<seq id="x"/> '#226#130#172'5 and fox lazy un'#194#173'be'#194#173 +
    'liev'#194#173'able na'#195#175've lazy '#10'p|fontSize=10;leading=' +
    '12.0||caf'#195#169' an'#10'p|fontSize=12;leading=14.39999999999999' +
    '9||justification, lines a and in dog. splitting paragraph in brown' +
    ' &amp; hy'#194#173'phen'#194#173'ation to document reportlab &lt;t' +
    'ag&gt; 3.14 and xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxx lazy Typography hy'#194#173'phen'#194#173'ation to inte' +
    'rnationalisation dog. in'#10'}'#10'f|1|2'#10'p|fontSize=10;leading' +
    '=12.0;alignment=center;fontName=Helvetica-Bold;splitLongWords=0||&' +
    'lt;tag&gt; WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW internationalisation ' +
    'reportlab in'#10'p|fontSize=8;leading=9.6;alignment=left;linkUnder' +
    'line=1||internationalisation internationalisation the hy'#194#173'p' +
    'hen'#194#173'ation &amp; lines an over'#10'}'#10'f|1|3'#10'p|fontS' +
    'ize=12;leading=14.399999999999999||words page caf'#195#169' it in ' +
    'lazy Typography it<img src="pygold.png" width="9" height="7"/> '#10 +
    'p|fontSize=8;leading=9.6;fontName=Helvetica-Bold;allowWidows=0||re' +
    'portlab '#226#130#172'5'#10'p|fontSize=15;leading=18.0;alignment=c' +
    'enter;textColor=red;bulletIndent=0;bulletAnchor=middle;leftIndent=' +
    '20|12.5|Quick caf'#195#169' un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble hy'#194#173'phen'#194#173'ation words<img src="pygold.png"/> '#10 +
    '}'#10'c|2|0|and justification,'#10'f|2|1'#10'p|fontSize=10;leading' +
    '=12.0||<strong><em><strong><em>paragraph dog. lazy '#226#130#172'5' +
    '</em></strong> un'#194#173'be'#194#173'liev'#194#173'able</em></st' +
    'rong> '#10'p|fontSize=10;leading=12.0;backColor=navy;borderColor=b' +
    'lue;borderWidth=1.5||<i><font face="Helvetica-Bold">to paragraph &' +
    'lt;tag&gt; hy'#194#173'phen'#194#173'ation</font> document</i> hy'#194 +
    #173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able' +
    ' Typography splitting &lt;tag&gt; '#10'}'#10'c|2|2|a~b~c~d'#10'f|2' +
    '|3'#10'p|fontSize=12;leading=14.399999999999999||<strong><em>docum' +
    'ent it it page</em></strong> the the &amp; document words '#226#130 +
    #172'5 brown fox internationalisation to<unichar name="greek small ' +
    'letter alpha"/> <font face="Courier">in of &lt;tag&gt; dog. the an' +
    '</font><u>letters no'#194#160'break</u>document it over words '#10 +
    '}'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table138'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;alignment=justify||<strike>paragraph paragraph brown internat' +
    'ionalisation an Typography</strike> is internationalisation paragr' +
    'aph splitting document and<unichar code="0x20ac"/>a letters un'#194 +
    #173'be'#194#173'liev'#194#173'able a un'#194#173'be'#194#173'liev'#194 +
    #173'able<seq id="x"/> the Quick the fox lines na'#195#175've<br/> ' +
    '<sub rise="3" size="70%">paper to Typography &amp;</sub><a href="#' +
    'here" color="rgb(10,200,30)"><font face="times">paper</font> is</a' +
    '> Typography Quick documentQuick &amp; no'#194#160'break an report' +
    'lab<seq/> to reportlab na'#195#175've over in paper it '#226#130#172 +
    '5 splitting dog. fox '#10'table|25|2|auto|auto|'#10'o|LINEBEFORE|0' +
    ',0,-1,-1|1|rgb(10,200,30)|1|3|1|1|2.5'#10'o|HREF|0,0,-1,-1|https:/' +
    '/example.com/t'#10'c|0|0|x'#10'c|0|1|and'#10'c|1|0|a~b~c~d'#10'f|1' +
    '|1'#10'p|fontSize=10;leading=12.0;underlineOffset=-1||&amp; un'#194 +
    #173'be'#194#173'liev'#194#173'able &amp; no'#194#160'break in to o' +
    'ver letters Typography paragraph '#226#130#172'5 fox a reportlab t' +
    'o &amp; page '#226#130#172'5 an reportlab internationalisation dog' +
    '. Typography hy'#194#173'phen'#194#173'ation jumps'#10'p|fontSize=' +
    '15;leading=18.0;alignment=justify;leftIndent=25;firstLineIndent=-8' +
    ';backColor=#336699;borderPadding=1 2 3 4||reportlab'#10'}'#10'c|2|' +
    '0|jumps'#10'f|2|1'#10'p|fontSize=10;leading=12.0;firstLineIndent=1' +
    '2;spaceBefore=12;borderColor=blue;borderWidth=1.5;allowOrphans=1;s' +
    'trikeWidth=1;strikeOffset=2;strikeGap=2||<a href="mailto:a@example' +
    '.com" color="rgb(10,200,30)"><sub rise="3" size="70%">page hy'#194 +
    #173'phen'#194#173'ation</sub> a</a> na'#195#175've paper 3.14<gree' +
    'k>abc</greek>'#10'}'#10'c|3|1|a~b~c~d'#10'c|4|0|14.9'#10'c|4|1|doc' +
    'ument internationalisation'#10'f|5|0'#10'p|fontSize=15;leading=18.' +
    '0;underlineWidth=2||splitting na'#195#175've'#10'}'#10'c|5|1|x'#10 +
    'c|6|0|a~b~c~d'#10'c|6|1|and of~letters'#10'c|7|0|62.1'#10'f|7|1'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify||paper lazy in fox is' +
    ' a dog. paragraph na'#195#175've 3.14 of to lines paper un'#194#173 +
    'be'#194#173'liev'#194#173'able words lines no'#194#160'break split' +
    'ting and un'#194#173'be'#194#173'liev'#194#173'able abcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghij paragraph na'#195#175've internationalisation lines'#10 +
    '}'#10'c|8|0|an'#10'c|8|1|caf'#195#169' caf'#195#169'~an'#10'c|9|0|' +
    'it paragraph~document'#10'c|9|1|an '#226#130#172'5~it'#10'c|10|0|o' +
    'ver justification,~of'#10'c|10|1|a~b~c~d'#10'c|11|0|x'#10'c|11|1|5' +
    '8.6'#10'c|12|0|jumps letters'#10'c|12|1|4.4'#10'c|13|0|42.5'#10'c|' +
    '13|1|a~b~c~d'#10'c|14|0|document'#10'f|14|1'#10'p|fontSize=10;lead' +
    'ing=12.0;fontName=Times-Roman||letters Quick'#10'img|300|200|perce' +
    'ntage|RIGHT'#10'p|fontSize=8;leading=9.6;spaceShrinkage=0.1||the a' +
    'n justification, no'#194#160'break &lt;tag&gt; page &lt;tag&gt; 3.' +
    '14 justification, 3.14 abcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghij hy'#194#173'phen'#194 +
    #173'ation paragraph Typography no'#194#160'break a of Quick &amp; ' +
    'table hy'#194#173'phen'#194#173'ation it and caf'#195#169' jumps &' +
    'lt;tag&gt;'#10'}'#10'f|15|0'#10'p|fontSize=8;leading=9.6;alignment' +
    '=justify;leftIndent=25;spaceBefore=5;borderColor=green;borderWidth' +
    '=1.5;textTransform=capitalize;spaceShrinkage=0;underlineOffset=-0.' +
    '3*L||it lazy na'#195#175've<seq/>'#10'}'#10'c|15|1|x'#10'c|16|1|do' +
    'cument dog.~in'#10'f|17|1'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162 +
    '|letters 3.14 caf'#195#169#10'}'#10'f|18|0'#10'p|fontSize=8;leadin' +
    'g=9.6;alignment=justify;fontName=Courier;leftIndent=10;firstLineIn' +
    'dent=12||lazy dog. in it'#10'p|fontSize=15;leading=18.0;autoLeadin' +
    'g=min;borderPadding=3||<font color="navy" size="7">'#226#130#172'5' +
    ' is Typography words in hy'#194#173'phen'#194#173'ation</font> '#10 +
    '}'#10'c|18|1|over over~lines'#10'f|19|0'#10'p|fontSize=10;leading=' +
    '12.0||<super>of jumps '#226#130#172'5 hy'#194#173'phen'#194#173'at' +
    'ion Quick dog.</super>'#10'}'#10'c|19|1|10.8'#10'f|20|0'#10'p|font' +
    'Size=15;leading=18.0;fontName=Courier;leftIndent=25;spaceAfter=6;s' +
    'paceShrinkage=0||in &lt;tag&gt; fox document of no'#194#160'break ' +
    'table '#10'}'#10'c|20|1|na'#195#175've'#10'c|21|0|fox'#10'f|21|1'#10 +
    'p|fontSize=8;leading=9.6||jumps fox paragraph caf'#195#169' splitt' +
    'ing paragraph brown paper jumps paper '#10'}'#10'c|22|0|a~b~c~d'#10 +
    'f|22|1'#10'p|fontSize=8;leading=9.6;alignment=center;leftIndent=10' +
    ';firstLineIndent=-8;spaceAfter=9;textColor=blue;justifyLastLine=3;' +
    'spaceShrinkage=0.1||<b>Typography lazy document letters letters hy' +
    #194#173'phen'#194#173'ation table table</b> '#10'}'#10'f|23|0'#10'p' +
    '|fontSize=15;leading=18.0;alignment=justify;fontName=Helvetica-Bol' +
    'd;firstLineIndent=12;autoLeading=off;backColor=green||over &lt;tag' +
    '&gt; is &lt;tag&gt; &amp; an splitting na'#195#175've <font color=' +
    '"navy" size="0.2in"><b>lazy '#226#130#172'5</b> hy'#194#173'phen'#194 +
    #173'ation</font>lines<img src="pygold.png" width="20" height="15" ' +
    'valign="super"/>to<onDraw name="dot" label="ab"/> the page no'#194 +
    #160'break a fox <strong><em>and document</em></strong> <u>splittin' +
    'g a &amp;</u> <i>document splitting paragraph fox the it hy'#194#173 +
    'phen'#194#173'ation na'#195#175've</i> <font color="red" size="+3"' +
    '>dog. justification, hy'#194#173'phen'#194#173'ation paper interna' +
    'tionalisation reportlab splitting is</font>reportlab and to<br/> <' +
    'b>fox internationalisation an un'#194#173'be'#194#173'liev'#194#173 +
    'able Typography na'#195#175've</b> is Typography justification, ju' +
    'stification, paragraph internationalisation dog. hy'#194#173'phen'#194 +
    #173'ation '#226#130#172'5 over document reportlab<img src="pygold.' +
    'png" width="20" height="15" valign="-2"/>the &amp; of '#10'}'#10'c' +
    '|23|1|x'#10'c|24|0|page an'#10'c|24|1|11.2'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table139'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||document' +
    ' paper it 3.14 no'#194#160'break the lines internationalisation'#10 +
    'table|1|4|auto auto auto 50|auto|splitInRow=20;splitByRow=0;minRow' +
    'Heights=30 10'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|' +
    '0,0,-1,-1|TOP'#10'o|VALIGN|1,0,2,0|MIDDLE'#10'o|COLBACKGROUNDS|2,0' +
    ',3,0|yellow None'#10'o|OUTLINE|0,0,-1,-1|3|navy|1|3|0|1|'#10'f|0|0' +
    #10'p|fontSize=15;leading=18.0;linkUnderline=1||an is paragraph 3.1' +
    '4 the hy'#194#173'phen'#194#173'ation a &lt;tag&gt;&alpha;&nbsp;&#' +
    '65;&#x42;&nosuch; '#226#130#172'5 and Typography brown splitting p' +
    'age the no'#194#160'break<b>a</b> letters hy'#194#173'phen'#194#173 +
    'ation Typography<a name="here"/> '#226#130#172'5&alpha;&nbsp;&#65;' +
    '&#x42;&nosuch; an and over a dog. table brown<img src="pygold.png"' +
    ' width="20" height="15" valign="top"/>'#10'p|fontSize=15;leading=1' +
    '8.0;justifyBreaks=1||in page &amp; justification, &lt;tag&gt; abcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghij document dog. caf'#195#169' &amp; over splitt' +
    'ing paper and fox table letters table jumps letters over no'#194#160 +
    'break Quick jumps caf'#195#169' na'#195#175've'#10'table|2|2|60|au' +
    'to|'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|SPAN|1,1,-1,1'#10 +
    'c|0|1|an'#10'c|1|0|no'#194#160'break letters~words'#10'c|1|1|38.1'#10 +
    '}'#10'}'#10'c|0|1|x'#10'c|0|3|a~b~c~d'#10'}';
    Sum: 'error: ValueError'),
    (Name: 'table140'; Spec:
    'doc|400|250|30,30,20,20|0'#10'table|2|2|auto 71.3|auto|cornerRadii' +
    '=5 10;minRowHeights=30 10;spaceBefore=7'#10'o|GRID|0,0,-1,-1|0.5|b' +
    'lack|1||1|1|'#10'o|GRID|0,1,1,1|0|rgb(10,200,30)|1||2|1|1'#10'o|LI' +
    'NEAFTER|1,1,1,1|0.5|None|2||1|1|1'#10'o|ALIGN|0,0,-1,-1|CENTER'#10 +
    'o|LINEAFTER|1,1,1,1|1|rgb(10,200,30)|0||1|1|'#10'o|BOTTOMPADDING|0' +
    ',0,1,1|1.5'#10'o|SPAN|0,1,-1,1'#10'c|0|0|x'#10'c|0|1|75.6'#10'c|1|' +
    '0|caf'#195#169' brown'#10'c|1|1|a~b~c~d'#10'}';
    Sum: 'ef47d1792049f8cd0c6e036fdbb88712'),
    (Name: 'table141'; Spec:
    'doc|300|300|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;bulletIndent=0;bulletAnchor=middle;leftIndent=20|'#226#128#162 +
    '|paper of reportlab to'#10'table|1|1|50|auto|repeatRows=1;hAlign=L' +
    'EFT;cornerRadii=0 0 12 4'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10 +
    'o|BACKGROUND|0,0,-1,-1|HORIZONTAL rgb(10,200,30) green navy'#10'o|' +
    'LINEAFTER|0,0,-1,-1|0.25|red|0||2|3|'#10'o|BOX|0,0,0,0|0.5|blue|1|' +
    '4 2|-1|2|'#10'o|LINEAFTER|0,0,-1,-1|3|navy|0||1|1|1'#10'o|LINEABOV' +
    'E|0,0,0,0|3|navy|1|3|1|2|1'#10'c|0|0|66.1'#10'}'#10'p|fontSize=10;' +
    'leading=12.0;bulletIndent=0;bulletAnchor=numeric;leftIndent=20|12.' +
    '5|<sub rise="3" size="70%">&amp;</sub> the dog. lines Typography a' +
    'nd<seq id="x"/> ';
    Sum: '77ea69191fac43f204a443365e9c5cd0'),
    (Name: 'table142'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|3|auto auto auto|33.3 auto 2' +
    '0 33.3 auto|'#10'o|BACKGROUND|1,1,2,-1|#336699'#10'o|BACKGROUND|0,' +
    '0,-1,-1|HORIZONTAL2 yellow green'#10'o|SPAN|0,1,0,3'#10'o|SPAN|2,1' +
    ',-1,1'#10'c|0|0|brown and'#10'c|0|1|in words~document'#10'f|0|2'#10 +
    'p|fontSize=10;leading=12.0;fontName=Helvetica;firstLineIndent=-8||' +
    '<font color="navy" size="+3">internationalisation Typography paper' +
    ' it to</font>na'#195#175've lines it and justification, words line' +
    's internationalisation '#10'}'#10'c|1|0|a~b~c~d'#10'c|1|1|caf'#195 +
    #169' no'#194#160'break'#10'c|1|2|x'#10'c|2|0|lines un'#194#173'be'#194 +
    #173'liev'#194#173'able~letters'#10'f|2|1'#10'p|fontSize=10;leading' +
    '=12.0;alignment=right||table fox words the &lt;tag&gt; reportlab Q' +
    'uick lazy is<a name="here"/> '#10'}'#10'f|2|2'#10'p|fontSize=15;le' +
    'ading=18.0;alignment=justify||an WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    ' no'#194#160'break'#10'}'#10'f|3|0'#10'p|fontSize=15;leading=18.0;' +
    'fontName=Times-Roman;spaceBefore=12||<strong><em>an &amp; hy'#194#173 +
    'phen'#194#173'ation jumps</em></strong> '#10'}'#10'f|3|1'#10'p|fon' +
    'tSize=15;leading=18.0;spaceAfter=9||<u>and</u> a &lt;tag&gt; &lt;t' +
    'ag&gt; no'#194#160'break the words<img src="pygold.png"/> '#10'p|f' +
    'ontSize=10;leading=12.0;alignment=right;fontName=Courier;allowOrph' +
    'ans=1;justifyBreaks=1;strikeWidth=1;strikeOffset=2;strikeGap=2||do' +
    'cument fox abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghij no'#194#160'break &lt;tag&gt;'#10 +
    '}'#10'c|3|2|letters'#10'c|4|0|34.3'#10'c|4|1|a~b~c~d'#10'f|4|2'#10 +
    'p|fontSize=15;leading=18.0;alignment=justify;bulletIndent=4;bullet' +
    'Anchor=start;leftIndent=20|'#226#128#162'|words an na'#195#175've ' +
    'no'#194#160'break the reportlab letters splitting words &amp; repo' +
    'rtlab dog. lines lazy paragraph 3.14 justification, '#226#130#172'5' +
    ' in paper un'#194#173'be'#194#173'liev'#194#173'able na'#195#175'v' +
    'e &lt;tag&gt; is reportlab WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10's' +
    'p|0|12'#10'}'#10'}';
    Sum: 'cc1020c460cb1aa1ff8a5fa33ff3e14d'),
    (Name: 'table143'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|5|1|auto|33.3 33.3 auto 20 aut' +
    'o|splitInRow=1;hAlign=RIGHT;longTableOptimize=0'#10'o|GRID|0,0,-1,' +
    '-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|MIDDLE'#10'o|GRID|0,1,' +
    '0,3|0.5|None|0|4 2|0|1|2.5'#10'o|BACKGROUND|0,2,0,2|HORIZONTAL2 ye' +
    'llow red'#10'o|BACKGROUND|0,0,-1,-1|LINEARGRADIENT 0.1 0.2 0.9 1 1' +
    ' red navy'#10'c|0|0|a~b~c~d'#10'f|1|0'#10'p|fontSize=10;leading=12' +
    '.0||no'#194#160'break no'#194#160'break fox '#10'}'#10'f|2|0'#10'p' +
    '|fontSize=8;leading=9.6||reportlab WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WW &lt;tag&gt;'#10'}'#10'c|3|0|x'#10'c|4|0|x'#10'}'#10'p|fontSize=' +
    '15;leading=18.0;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|na' +
    #195#175've the justification,the 3.14 paper<seq/> ';
    Sum: '31ed9f15283624382b1388ed1e5849be'),
    (Name: 'table144'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|25|4|30% 71.3 50 *|auto|spaceA' +
    'fter=9'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONT|0,0,-1,-1' +
    '|Helvetica-Bold'#10'o|SPAN|1,19,2,24'#10'o|SPAN|0,4,0,4'#10'o|SPAN' +
    '|2,18,2,18'#10'c|0|0|splitting'#10'f|0|1'#10'p|fontSize=10;leading' +
    '=12.0;justifyLastLine=3;underlineWidth=2;bulletIndent=4;bulletAnch' +
    'or=end;leftIndent=20|'#226#128#162'|<strike><strong><em>lines</em>' +
    '</strong> of</strike><span backColor="navy"><b>is brown hy'#194#173 +
    'phen'#194#173'ation</b> un'#194#173'be'#194#173'liev'#194#173'able' +
    '</span> <sub rise="3" size="70%">lazy to hy'#194#173'phen'#194#173 +
    'ation Typography brown</sub> words over lines and &amp; itletters ' +
    'splitting &lt;tag&gt; paragraph paper lazy<img src="pygold.png"/> ' +
    'it Typography table &amp; un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le letters internationalisation '#10'}'#10'c|0|2|caf'#195#169' hy'#194 +
    #173'phen'#194#173'ation~of'#10'f|0|3'#10'p|fontSize=10;leading=12.' +
    '0;alignment=left||reportlab &amp;'#10'}'#10'c|1|0|document over~ov' +
    'er'#10'c|1|1|5.6'#10'c|1|3|in Typography~Quick'#10'c|2|0|caf'#195#169 +
    ' brown~jumps'#10'c|2|1|and fox'#10'c|2|2|16.0'#10'c|2|3|brown'#10'c' +
    '|3|0|&lt;tag&gt; the'#10'f|3|1'#10'p|fontSize=15;leading=18.0;font' +
    'Name=Courier||Quicksplitting brown lines dog. &lt;tag&gt; dog. is ' +
    'Typography<unichar code="0x20ac"/> &amp; 3.14 letters hy'#194#173'p' +
    'hen'#194#173'ation paper paper an lazy<onDraw name="dot" label="ab' +
    '"/> lazy table page reportlab Quick words &amp; in document hy'#194 +
    #173'phen'#194#173'ation jumps brown<a name="here"/> '#10'p|fontSiz' +
    'e=10;leading=12.0;allowOrphans=1||<b><font color="green" size="+3"' +
    '>to caf'#195#169' dog. fox &lt;tag&gt;</font> no'#194#160'break</b' +
    '>caf'#195#169' is table lines it it<img src="pygold.png"/> '#10'p|' +
    'fontSize=10;leading=12.0||an caf'#195#169' page justification, bro' +
    'wn table 3.14 no'#194#160'break '#10'}'#10'c|3|2|'#226#130#172'5 j' +
    'ustification,~3.14'#10'c|3|3|to lazy'#10'c|4|0|3.14 in'#10'c|4|1|&' +
    'lt;tag&gt; lazy~a'#10'f|4|2'#10'p|fontSize=10;leading=12.0;alignme' +
    'nt=left;borderPadding=3||&amp; reportlab and to no'#194#160'break ' +
    'paper reportlab jumps'#10'}'#10'c|4|3|'#226#130#172'5 and~in'#10'c' +
    '|5|0|98.4'#10'c|5|1|a~b~c~d'#10'f|5|2'#10'p|fontSize=8;leading=9.6' +
    '||to document of<img src="pygold.png" width="9" height="7"/> paper' +
    ' of fox na'#195#175've letters paper Typography &amp; '#10'p|fontS' +
    'ize=10;leading=12.0;alignment=left;spaceAfter=9;allowWidows=0;unde' +
    'rlineOffset=-0.3*L||to is dog. page an is to<seq id="x"/><u>over 3' +
    '.14 hy'#194#173'phen'#194#173'ation</u> lines of &amp; table no'#194 +
    #160'break<onDraw name="dot" label="ab"/> '#10'}'#10'f|5|3'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999||internationalisation words a' +
    'nd words hy'#194#173'phen'#194#173'ation an hy'#194#173'phen'#194#173 +
    'ation justification, and paper <strike>an splitting internationali' +
    'sation un'#194#173'be'#194#173'liev'#194#173'able document no'#194 +
    #160'break</strike>lazy table Quick un'#194#173'be'#194#173'liev'#194 +
    #173'able table lines the of dog. &amp; the a letters 3.14 it repor' +
    'tlab '#10'table|2|2|71.3 *|auto|splitInRow=1;minRowHeights=30 10'#10 +
    'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,0,-1,-1|TOP'#10'o' +
    '|VALIGN|0,0,-1,-1|TOP'#10'f|0|0'#10'indent|10|5'#10'}'#10'c|0|1|is' +
    ' internationalisation~letters'#10'c|1|0|in hy'#194#173'phen'#194#173 +
    'ation'#10'f|1|1'#10'p|fontSize=8;leading=9.6;alignment=center||<u>' +
    '<link href="#here" underline="1" ucolor="#336699">no'#194#160'brea' +
    'k caf'#195#169' jumps it justification, &amp; &lt;tag&gt;</link> u' +
    'n'#194#173'be'#194#173'liev'#194#173'able</u><sub rise="3" size="7' +
    '0%"><u color="red" width="0.1*F" offset="-0.2*f" kind="double" gap' +
    '="1">an in document the a</u> is</sub>it un'#194#173'be'#194#173'l' +
    'iev'#194#173'able<u color="navy" width="0.1*F" offset="-0.2*f" kin' +
    'd="double" gap="1"><a href="document:here" color="blue">is no'#194 +
    #160'break na'#195#175've &lt;tag&gt; brown</a> hy'#194#173'phen'#194 +
    #173'ation</u> <link href="#here" underline="1" ucolor="#336699">pa' +
    'ragraph</link><b><b>over fox splitting</b> words</b> <a href="http' +
    's://example.com/a" color="#336699">to an a it dog. and table</a> '#10 +
    '}'#10'}'#10'}'#10'c|6|0|a~b~c~d'#10'c|6|1|x'#10'f|6|2'#10'p|fontSi' +
    'ze=10;leading=12.0;fontName=Helvetica;leftIndent=10;underlineWidth' +
    '=2||<b>fox table na'#195#175've Quick of of</b> '#10'}'#10'f|6|3'#10 +
    'p|fontSize=15;leading=18.0||<strike><span backColor="navy">letters' +
    ' un'#194#173'be'#194#173'liev'#194#173'able</span> to</strike><i><' +
    'sub rise="3" size="70%">of</sub> Typography</i>table to &amp; no'#194 +
    #160'break &amp; table caf'#195#169' a brown and it &lt;tag&gt; bro' +
    'wn un'#194#173'be'#194#173'liev'#194#173'able jumps reportlab no'#194 +
    #160'break lazy lines and tablein reportlab '#10'}'#10'c|7|0|82.4'#10 +
    'c|7|1|a~b~c~d'#10'f|7|2'#10'p|fontSize=15;leading=18.0;justifyLast' +
    'Line=3||dog. a hy'#194#173'phen'#194#173'ation &lt;tag&gt; letters' +
    ' splitting jumps letters letters '#226#130#172'5 letters paragraph' +
    ' paragraph paper &amp; paragraph letters in reportlab paragraph th' +
    'e and letters hy'#194#173'phen'#194#173'ation paragraph'#10'}'#10'c' +
    '|7|3|words Quick~jumps'#10'c|8|0|a~b~c~d'#10'c|8|1|brown splitting' +
    #10'c|8|2|an justification,'#10'c|8|3|a~b~c~d'#10'f|9|0'#10'p|fontS' +
    'ize=12;leading=14.399999999999999||letters dog. Quick is document ' +
    'na'#195#175've splitting in'#10'}'#10'f|9|1'#10'p|fontSize=10;lead' +
    'ing=12.0||and 3.14 brown '#226#130#172'5 jumps jumps over &lt;tag&' +
    'gt; over'#10'p|fontSize=15;leading=18.0;textTransform=lowercase||p' +
    'aper words reportlab lines of dog. abcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij un'#194 +
    #173'be'#194#173'liev'#194#173'able '#226#130#172'5'#10'p|fontSize=' +
    '12;leading=14.399999999999999;leftIndent=10||is the jumps page and' +
    ' letters '#10'}'#10'c|9|2|x'#10'c|9|3|x'#10'c|10|0|x'#10'c|10|1|a~' +
    'b~c~d'#10'f|10|2'#10'rule|50|1|#336699|CENTER'#10'p|fontSize=10;le' +
    'ading=12.0;alignment=justify||of page '#226#130#172'5 and lines'#10 +
    '}'#10'c|10|3|internationalisation 3.14'#10'c|11|0|page paragraph'#10 +
    'c|11|1|a~b~c~d'#10'c|11|2|9.5'#10'c|11|3|hy'#194#173'phen'#194#173 +
    'ation words~an'#10'f|12|0'#10'p|fontSize=15;leading=18.0;linkUnder' +
    'line=1||&lt;tag&gt; caf'#195#169' over dog. dog. it is &lt;tag&gt;' +
    ' lines over <u color="navy" width="0.1*F" offset="-0.2*f" kind="do' +
    'uble" gap="1">Quick it document</u> words document to Quick a just' +
    'ification, jumps paragraph to Quick reportlab in<img src="pygold.p' +
    'ng" width="20" height="15" valign="bottom"/>'#10'}'#10'c|12|1|a'#10 +
    'c|12|2|45.2'#10'c|12|3|a~b~c~d'#10'c|13|0|76.9'#10'f|13|1'#10'p|fo' +
    'ntSize=15;leading=18.0;fontName=Courier||splitting hy'#194#173'phe' +
    'n'#194#173'ation 3.14 and page an un'#194#173'be'#194#173'liev'#194 +
    #173'able over na'#195#175've to letters a over and paragraph xxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx letters Ty' +
    'pography a caf'#195#169' reportlab caf'#195#169' Quick reportlab l' +
    'azy it'#10'p|fontSize=8;leading=9.6;alignment=justify;leftIndent=1' +
    '0;firstLineIndent=12;spaceAfter=6;autoLeading=max||<font face="Sym' +
    'bol">document words in</font> '#10'p|fontSize=15;leading=18.0;text' +
    'Color=blue;bulletIndent=4;bulletAnchor=end;leftIndent=20|12.5|<str' +
    'ong><em>fox</em></strong> hy'#194#173'phen'#194#173'ation the in j' +
    'umps Quick the wordscaf'#195#169'page &amp; to and justification, ' +
    'fox &lt;tag&gt;<strike>words of na'#195#175've lines reportlab int' +
    'ernationalisation</strike> <i>and</i> fox un'#194#173'be'#194#173'l' +
    'iev'#194#173'able and letters un'#194#173'be'#194#173'liev'#194#173 +
    'able to is brown<a name="here"/>'#10'}'#10'c|13|2|'#226#130#172'5 ' +
    '3.14~the'#10'c|13|3|58.5'#10'c|14|0|justification, reportlab'#10'c' +
    '|14|1|a~b~c~d'#10'c|14|2|41.6'#10'c|15|0|x'#10'c|15|1|the a'#10'c|' +
    '15|2|41.4'#10'c|15|3|15.7'#10'c|16|0|x'#10'c|16|1|splitting'#10'c|' +
    '16|3|caf'#195#169#10'f|17|0'#10'p|fontSize=10;leading=12.0;alignme' +
    'nt=right;firstLineIndent=12;spaceAfter=9;justifyBreaks=1||it Quick' +
    ' splitting Quick'#10'p|fontSize=12;leading=14.399999999999999||doc' +
    'ument splitting &lt;tag&gt; table no'#194#160'break lines paper 3.' +
    '14 justification, hy'#194#173'phen'#194#173'ation na'#195#175've p' +
    'aragraph internationalisation words justification, dog. un'#194#173 +
    'be'#194#173'liev'#194#173'able over Typography table &lt;tag&gt; u' +
    'n'#194#173'be'#194#173'liev'#194#173'able over 3.14 page splitting' +
    ' lines paragraph reportlab and letters it paper internationalisati' +
    'on no'#194#160'break splitting no'#194#160'break reportlab it dog.' +
    ' in hy'#194#173'phen'#194#173'ation to hy'#194#173'phen'#194#173'a' +
    'tion Typography caf'#195#169' internationalisation caf'#195#169' t' +
    'o 3.14 '#226#130#172'5 '#226#130#172'5 and in letters paper &lt;ta' +
    'g&gt; words paper a'#10'}'#10'c|17|1|a~b~c~d'#10'c|17|2|61.6'#10'c' +
    '|17|3|paragraph an~internationalisation'#10'c|18|0|a~b~c~d'#10'c|1' +
    '8|1|a paper~an'#10'c|18|2|98.6'#10'f|18|3'#10'p|fontSize=10;leadin' +
    'g=12.0;leftIndent=10;textColor=#336699||paragraph reportlab'#10'p|' +
    'fontSize=15;leading=18.0||paper a '#10'}'#10'c|19|0|a~b~c~d'#10'f|' +
    '19|1'#10'p|fontSize=12;leading=14.399999999999999||to hy'#194#173'p' +
    'hen'#194#173'ation table paragraph Quick to Quick brown'#10'}'#10'c' +
    '|19|2|a~b~c~d'#10'f|19|3'#10'p|fontSize=10;leading=12.0;spaceBefor' +
    'e=5||<b>a &lt;tag&gt; lazy no'#194#160'break</b><strong><em>dog. n' +
    'o'#194#160'break is caf'#195#169' in</em></strong> '#10'p|fontSize' +
    '=15;leading=18.0;spaceAfter=6;allowWidows=0||&lt;tag&gt; Typograph' +
    'y fox splitting lines un'#194#173'be'#194#173'liev'#194#173'able d' +
    'ocument '#10'}'#10'c|20|0|73.8'#10'c|20|1|internationalisation doc' +
    'ument'#10'c|20|2|jumps lazy'#10'c|20|3|42.1'#10'c|21|0|na'#195#175 +
    've fox~page'#10'c|21|1|a~b~c~d'#10'c|21|2|79.3'#10'f|21|3'#10'p|fo' +
    'ntSize=8;leading=9.6||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW na'#195#175 +
    've &amp;'#10'}'#10'f|22|0'#10'table|2|2|25%|auto|repeatRows=1'#10'o' +
    '|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|LINEBEFORE|0,sl,0,sl|0.5|N' +
    'one|0|4 2|-1|1|2.5'#10'o|LINEAFTER|0,0,1,0|3|navy|0||1|3|'#10'o|SP' +
    'AN|1,1,-1,1'#10'c|0|0|paragraph'#10'c|0|1|jumps'#10'c|1|0|x'#10'c|' +
    '1|1|a~b~c~d'#10'}'#10'}'#10'c|22|1|lines paragraph'#10'c|22|2|88.4' +
    #10'c|22|3|a~b~c~d'#10'c|23|0|82.9'#10'c|23|1|26.7'#10'c|23|2|x'#10 +
    'c|23|3|x'#10'c|24|0|no'#194#160'break'#10'f|24|1'#10'p|fontSize=10' +
    ';leading=12.0;endDots= .;bulletIndent=4;bulletAnchor=end;leftInden' +
    't=20|12.5|paragraph words <font face="times">page an lazy</font> T' +
    'ypography hy'#194#173'phen'#194#173'ation in '#226#130#172'5 docum' +
    'ent itlines dog. 3.14 reportlab na'#195#175've&alpha;&nbsp;&#65;&#' +
    'x42;&nosuch; <sub rise="3" size="70%">lines and table paragraph sp' +
    'litting it</sub> splitting an Quick lines splitting Typography no'#194 +
    #160'break '#10'}'#10'c|24|2|96.9'#10'c|24|3|fox'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table145'; Spec:
    'doc|300|300|30,30,20,20|0'#10'table|3|4|50 auto 30% auto|auto|corn' +
    'erRadii=8 8 8 8;longTableOptimize=0'#10'o|GRID|0,0,-1,-1|0.5|black' +
    '|1||1|1|'#10'o|BACKGROUND|3,1,3,1|#336699'#10'o|BACKGROUND|0,0,2,1' +
    '|RADIALGRADIENT 0.5 0.5 0.7 min 0 white red'#10'o|FONTSIZE|0,0,-1,' +
    '-1|14'#10'c|0|0|x'#10'c|0|1|68.3'#10'f|0|3'#10'p|fontSize=10;leadi' +
    'ng=12.0;justifyBreaks=1;underlineOffset=-1||xxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx page an'#10'p|fontSize=12;l' +
    'eading=14.399999999999999||3.14 hy'#194#173'phen'#194#173'ation ab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghij'#10'}'#10'c|1|0|internationalisation'#10'c|' +
    '1|1|x'#10'c|1|2|Typography'#10'c|1|3|x'#10'c|2|0|a~b~c~d'#10'c|2|1' +
    '|Quick na'#195#175've~and'#10'c|2|2|na'#195#175've of~in'#10'f|2|3' +
    #10'anchor|spot'#10'p|fontSize=12;leading=14.399999999999999;spaceA' +
    'fter=6||dog.jumps table words caf'#195#169' jumps letters hy'#194#173 +
    'phen'#194#173'ation an and in the an caf'#195#169' paragraph<greek' +
    '>abc</greek> of reportlab 3.14 document paper na'#195#175've table' +
    ' un'#194#173'be'#194#173'liev'#194#173'ableit paragraph over paper' +
    ' paper letters justification, '#10'p|fontSize=10;leading=12.0;just' +
    'ifyBreaks=1||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW in internationalisa' +
    'tion'#10'}'#10'}';
    Sum: '047944fde87b9fb4963b83e4d97a2962'),
    (Name: 'table146'; Spec:
    'doc|400|250|30,30,20,20|0'#10'p|fontSize=15;leading=18.0||<bullet ' +
    'color="red" indent="3">a<b>b</b></bullet>document and justificatio' +
    'n, paper &lt;tag&gt;<img src="pygold.png"/> '#10'table|5|1|50|33.3' +
    ' 33.3 auto auto 33.3|cornerRadii=5 10'#10'o|GRID|0,0,-1,-1|0.5|bla' +
    'ck|1||1|1|'#10'o|LINEABOVE|0,0,0,3|0.25|#336699|1||-1|1|'#10'o|ALI' +
    'GN|0,1,0,1|RIGHT'#10'o|SPAN|0,1,-1,2'#10'c|0|0|a~b~c~d'#10'f|1|0'#10 +
    'p|fontSize=10;leading=12.0;alignment=justify;leftIndent=25;rightIn' +
    'dent=15;spaceAfter=6;textColor=#336699;allowWidows=0;underlineWidt' +
    'h=2||over'#10'}'#10'f|2|0'#10'p|fontSize=15;leading=18.0||no'#194#160 +
    'break hy'#194#173'phen'#194#173'ation Typography of and a it lazy ' +
    'to Typography letters'#10'}'#10'f|3|0'#10'indent|10|5'#10'p|fontSi' +
    'ze=15;leading=18.0||is page in paragraph caf'#195#169' fox an over' +
    ' splitting an na'#195#175've words internationalisation un'#194#173 +
    'be'#194#173'liev'#194#173'able internationalisation paper to xxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx an is just' +
    'ification, it lazy is words na'#195#175've'#10'p|fontSize=10;leadi' +
    'ng=12.0;justifyLastLine=3;underlineOffset=-1||Quick the <super>a d' +
    'ocument page</super> <i>hy'#194#173'phen'#194#173'ation &lt;tag&gt' +
    '; brown</i>Typography Typography offox fox jumps justification, pa' +
    'ragraph and<b><span backColor="blue">words 3.14</span> brown</b> a' +
    ' &lt;tag&gt; words Typography lines justification, '#10'}'#10'c|4|' +
    '0|words &'#10'}';
    Sum: 'error: LayoutError'),
    (Name: 'table147'; Spec:
    'doc|500|400|30,30,20,20|0'#10'p|fontSize=12;leading=14.39999999999' +
    '9999;fontName=Times-Roman||of an caf'#195#169' page to un'#194#173 +
    'be'#194#173'liev'#194#173'able caf'#195#169' and no'#194#160'break' +
    ' 3.14 hy'#194#173'phen'#194#173'ation it jumps in<unichar code="0x' +
    '20ac"/> <u color="#336699" width="0.1*F" offset="-0.2*f" kind="dou' +
    'ble" gap="1"><super>and dog. the in &amp; page</super> table</u> <' +
    'i><u>no'#194#160'break jumps jumps fox &lt;tag&gt; no'#194#160'bre' +
    'ak</u> letters</i>and a in fox '#226#130#172'5 lines &lt;tag&gt;<o' +
    'nDraw name="dot" label="ab"/> <i><span backColor="rgb(10,200,30)">' +
    'paragraph a justification, words '#226#130#172'5 lazy '#226#130#172 +
    '5</span> document</i>'#10'table|5|1|*|auto|repeatRows=2;hAlign=LEF' +
    'T'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|FONT|0,0,-1,-1|Helv' +
    'etica-Bold'#10'o|LINEABOVE|0,2,0,-1|3|rgb(10,200,30)|1||2|1|'#10'o' +
    '|FONTSIZE|0,1,0,4|14'#10'o|FONTNAME|0,-2,0,-1|Courier-Bold'#10'o|L' +
    'INEABOVE|0,0,-1,-1|1|None|1|3|-1|1|1'#10'o|SPAN|0,1,-1,3'#10'c|0|0' +
    '|brown in'#10'c|1|0|is page'#10'c|2|0|jumps'#10'f|3|0'#10'p|fontSi' +
    'ze=10;leading=12.0||<para align="right" fg="blue" size="9" lindent' +
    '="+5">fox fox brown na'#195#175've paper document the hy'#194#173'p' +
    'hen'#194#173'ation&alpha;&nbsp;&#65;&#x42;&nosuch; </para>'#10'}'#10 +
    'f|4|0'#10'table|2|2|auto|25|splitInRow=20;hAlign=RIGHT;rowSplitRan' +
    'ge=1 4'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|LINEABOVE|0,0,' +
    '-1,-1|0|green|1||-1|3|'#10'o|COLBACKGROUNDS|0,0,0,-1|navy'#10'o|BO' +
    'X|0,0,-1,-1|0.5|red|1|4 2|2|1|2.5'#10'o|BACKGROUND|1,0,1,-1|HORIZO' +
    'NTAL2 yellow red'#10'o|SPAN|0,0,-1,0'#10'o|SPAN|0,1,0,1'#10'f|0|0'#10 +
    'p|fontSize=12;leading=14.399999999999999||<para align="right" fg="' +
    'blue" size="9" lindent="+5"><link href="#here" underline="1" ucolo' +
    'r="red"><font face="Symbol">no'#194#160'break of na'#195#175've un' +
    #194#173'be'#194#173'liev'#194#173'able</font> over</link> splittin' +
    'g the&amp; table reportlab over un'#194#173'be'#194#173'liev'#194#173 +
    'able hy'#194#173'phen'#194#173'ation justification,<seq/> lazy jum' +
    'ps of brown 3.14 no'#194#160'break paragraph over words paragraph ' +
    'the jumps hy'#194#173'phen'#194#173'ation page&alpha;&nbsp;&#65;&#' +
    'x42;&nosuch;</para>'#10'}'#10'f|0|1'#10'p|fontSize=12;leading=14.3' +
    '99999999999999;borderColor=red;borderWidth=1;borderRadius=3;border' +
    'Padding=2 5||Typography WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW to paper' +
    ' na'#195#175've jumps na'#195#175've no'#194#160'break splitting'#10 +
    '}'#10'c|1|0|a~b~c~d'#10'c|1|1|41.3'#10'}'#10'}'#10'}';
    Sum: 'f89e5cbbed0072da9a42cf3329585159'),
    (Name: 'table149'; Spec:
    'doc|500|400|30,30,20,20|0'#10'table|5|3|* * 30%|auto|splitInRow=20' +
    ';splitByRow=0;cornerRadii=8 8 8 8'#10'o|GRID|0,0,-1,-1|0.5|black|1' +
    '||1|1|'#10'o|VALIGN|1,2,2,4|BOTTOM'#10'o|TEXTCOLOR|0,0,2,4|navy'#10 +
    'o|BOX|0,2,0,3|0|None|1||2|1|'#10'o|VALIGN|2,3,2,4|TOP'#10'o|GRID|0' +
    ',0,1,-1|0|None|-1||2|1|1'#10'o|LINEAFTER|0,2,1,-1|0.25|navy|0|3|-1' +
    '|2|'#10'f|0|0'#10'p|fontSize=10;leading=12.0||words Typography of ' +
    'table &amp; is it a'#10'p|fontSize=10;leading=12.0;autoLeading=min' +
    ';allowWidows=0||<link href="#here" underline="1" ucolor="navy"><b>' +
    'no'#194#160'break to lazy internationalisation na'#195#175've and ' +
    'splitting</b> page</link> <font face="Symbol">'#226#130#172'5 jump' +
    's justification, letters document</font> lazy to lines reportlab c' +
    'af'#195#169'<unichar code="0x20ac"/>Typography to na'#195#175've h' +
    'y'#194#173'phen'#194#173'ation hy'#194#173'phen'#194#173'ation <li' +
    'nk href="#here" underline="1" ucolor="blue">page 3.14 un'#194#173'b' +
    'e'#194#173'liev'#194#173'able brown document lines a</link> '#10'p' +
    '|fontSize=8;leading=9.6;spaceAfter=6;justifyBreaks=1||words paper ' +
    'it '#10'}'#10'c|0|1|a~b~c~d'#10'c|0|2|internationalisation an'#10'c' +
    '|1|0|a~b~c~d'#10'f|1|1'#10'table|2|2|71.3 auto|auto|repeatRows=1;s' +
    'plitInRow=1'#10'o|GRID|0,0,-1,-1|0.5|black|1||1|1|'#10'o|VALIGN|0,' +
    '0,-1,-1|TOP'#10'o|SPAN|0,1,-1,1'#10'c|0|0|x'#10'c|0|1|0.8'#10'c|1|' +
    '0|87.0'#10'f|1|1'#10'p|fontSize=10;leading=12.0;alignment=justify;' +
    'spaceBefore=5;spaceAfter=6;textColor=navy;allowWidows=0;endDots= .' +
    ';underlineOffset=-1||<i>paragraph of table Typography lazy the pap' +
    'er</i>paper &lt;tag&gt; and dog. un'#194#173'be'#194#173'liev'#194 +
    #173'able letters words in caf'#195#169'<seq/>justification, to rep' +
    'ortlab hy'#194#173'phen'#194#173'ation &amp; &lt;tag&gt; lazy over' +
    ' a brown the caf'#195#169' jumps is over is splitting it'#10'}'#10 +
    '}'#10'}'#10'f|2|0'#10'p|fontSize=10;leading=12.0||lines &lt;tag&gt' +
    '; &amp; letters '#10'}'#10'c|2|1|x'#10'f|2|2'#10'p|fontSize=15;lea' +
    'ding=18.0;endDots=.||to jumps document document 3.14 page brown ju' +
    'stification,<unichar name="greek small letter alpha"/><font face="' +
    'Courier"><a href="mailto:a@example.com" color="navy">reportlab the' +
    '</a> it</font> &amp; &amp;lines table and na'#195#175've document ' +
    'lines hy'#194#173'phen'#194#173'ation<img src="pygold.png" width="' +
    '9" height="7"/> reportlab to no'#194#160'break un'#194#173'be'#194 +
    #173'liev'#194#173'able words words jumps no'#194#160'break a to un' +
    #194#173'be'#194#173'liev'#194#173'able paper lazy<u color="blue" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">is reportlab</u' +
    '> &amp; the Quick &lt;tag&gt;<br/> dog. to reportlab of &lt;tag&gt' +
    '; '#226#130#172'5 <sub rise="3" size="70%">letters &lt;tag&gt; par' +
    'agraph dog.</sub> a internationalisation Typography &lt;tag&gt; 3.' +
    '14 an<img src="pygold.png"/> the dog. &lt;tag&gt; caf'#195#169' an' +
    'd &lt;tag&gt; reportlab over lines paragraph lazy '#10'p|fontSize=' +
    '10;leading=12.0||letters internationalisation words &lt;tag&gt; to' +
    ' hy'#194#173'phen'#194#173'ation over '#226#130#172'5<img src="pyg' +
    'old.png" width="20" height="15" valign="bottom"/> '#10'indent|10|5' +
    #10'}'#10'f|3|0'#10'pre|fontSize=12;leading=14.399999999999999|line' +
    ' 0~  line 1~    line 2~      line 3~        line 4~          line ' +
    '5~            line 6'#10'}'#10'c|3|1|an'#10'c|3|2|x'#10'c|4|0|20.2' +
    #10'c|4|1|a dog.~&lt;tag&gt;'#10'c|4|2|2.2'#10'}';
    Sum: 'a694af7aabb72c087aec502676b4aa56'),
    (Name: 'toc0'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=12;leading=14;space' +
    'Before=4/fontSize=9;leading=11;leftIndent=12'#10'pb|'#10'h|0|is in' +
    '|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=' +
    '12.0;backColor=blue;endDots= .||<i>brown fox</i> over a over table' +
    ' it Quick lines<a href="pdf:other.pdf" color="red">dog.</a> <b>hy'#194 +
    #173'phen'#194#173'ation internationalisation</b> <strong><em>table' +
    ' it lazy in is over</em></strong> <b>letters Quick document paper ' +
    'an</b> ';
    Sum: '83adfaeaeb143a962624ce7d0533f35b'),
    (Name: 'toc1'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1||fontSize=10;leading=12'#10'p' +
    'b|'#10'h|1|na'#195#175've Quick &amp; caf'#195#169' Typography let' +
    'ters||'#10'p|fontSize=10;leading=12.0||a &amp; reportlab fox and&a' +
    'lpha;&nbsp;&#65;&#x42;&nosuch;'#10'h|0|lazy|fontSize=14;leading=17' +
    ';keepWithNext=1|k1'#10'p|fontSize=12;leading=14.399999999999999||Q' +
    'uick it internationalisation brown hy'#194#173'phen'#194#173'ation' +
    ' un'#194#173'be'#194#173'liev'#194#173'able page lazy document int' +
    'ernationalisation reportlab un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble paper paper and over &amp; Typography internationalisation it'#10 +
    'h|3|is||'#10'p|fontSize=10;leading=12.0||<super>and Typography bro' +
    'wn</super> '#10'h|1|the reportlab||k3'#10'p|fontSize=10;leading=12' +
    '.0;alignment=center;textColor=red;allowWidows=0||an an hy'#194#173 +
    'phen'#194#173'ation'#10'h|1|paragraph||k4'#10'p|fontSize=15;leadin' +
    'g=18.0||<link href="#here" underline="1" ucolor="rgb(10,200,30)"><' +
    'span backColor="green">&lt;tag&gt;</span> is</link> <u><nobr>in le' +
    'tters letters &amp; caf'#195#169' justification,</nobr> it</u>of T' +
    'ypography over a reportlab justification, brown brown an words '#226 +
    #130#172'5<img src="pygold.png" width="10%" height="50%"/> page and' +
    ' hy'#194#173'phen'#194#173'ation '#10'h|1|letters||k5'#10'p|fontSi' +
    'ze=12;leading=14.399999999999999;alignment=right||Quick &amp; word' +
    's<img src="pygold.png"/>paper lazy of words and and<link href="#he' +
    're" underline="1" ucolor="green">reportlab</link> no'#194#160'brea' +
    'k na'#195#175've is fox words lazy '#226#130#172'5table a letters ' +
    'of brown document the hy'#194#173'phen'#194#173'ation in<img src="' +
    'pygold.png"/> '#10'h|0|caf'#195#169'|fontSize=14;leading=17;keepWi' +
    'thNext=1|k6'#10'p|fontSize=8;leading=9.6;fontName=Helvetica||split' +
    'ting no'#194#160'break and of '#226#130#172'5 is and &amp; a lette' +
    'rs of &lt;tag&gt; table in 3.14 to of na'#195#175've '#226#130#172 +
    '5 to'#10'h|3|&lt;tag&gt; fox||k7'#10'p|fontSize=12;leading=14.3999' +
    '99999999999||is splitting paper a'#10'h|3|document is splitting ta' +
    'ble '#226#130#172'5 it||'#10'p|fontSize=8;leading=9.6;leftIndent=2' +
    '5;spaceBefore=12||&amp; un'#194#173'be'#194#173'liev'#194#173'able' +
    ' justification,'#10'h|1|of|fontSize=14;leading=17;keepWithNext=1|k' +
    '9'#10'p|fontSize=10;leading=12.0||<u color="rgb(10,200,30)" width=' +
    '"0.1*F" offset="-0.2*f" kind="double" gap="1">dog. it '#226#130#172 +
    '5</u> '#10'h|1|&lt;tag&gt;||k10'#10'p|fontSize=8;leading=9.6;autoL' +
    'eading=min||a in over jumps table is Quick a paper hy'#194#173'phe' +
    'n'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able Typogr' +
    'aphy a paper over hy'#194#173'phen'#194#173'ation document dog. un' +
    #194#173'be'#194#173'liev'#194#173'able document'#10'h|3|brown is||' +
    #10'p|fontSize=10;leading=12.0;borderColor=red;borderWidth=1;border' +
    'Radius=3||words the &amp; '#226#130#172'5 table a document dog. un' +
    #194#173'be'#194#173'liev'#194#173'able na'#195#175've fox caf'#195 +
    #169' table Quick table browndog. jumpslines Quick the dog. lazy'#10 +
    'h|2|lazy|fontSize=14;leading=17;keepWithNext=1|k12'#10'p|fontSize=' +
    '10;leading=12.0;alignment=justify;autoLeading=off||paper caf'#195#169 +
    ' justification, na'#195#175've Quick un'#194#173'be'#194#173'liev'#194 +
    #173'able table pagepaper '#226#130#172'5 paragraph no'#194#160'bre' +
    'ak &lt;tag&gt; brown na'#195#175've document page caf'#195#169' '#226 +
    #130#172'5 3.14 splitting hy'#194#173'phen'#194#173'ation an letter' +
    's is na'#195#175've '#10'h|1|Quick un'#194#173'be'#194#173'liev'#194 +
    #173'able||k13'#10'p|fontSize=12;leading=14.399999999999999||<bulle' +
    't color="red" indent="3">a<b>b</b></bullet>document dog. reportlab' +
    ' of'#10'h|3|is|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSi' +
    'ze=15;leading=18.0;rightIndent=15;spaceBefore=5;textColor=navy;jus' +
    'tifyBreaks=1||to of &amp; the jumps an lines jumps '#10'h|1|and fo' +
    'x over a over in|fontSize=14;leading=17;keepWithNext=1|'#10'p|font' +
    'Size=15;leading=18.0||words no'#194#160'break 3.14 it the '#226#130 +
    #172'5 lazy '#226#130#172'5 reportlab na'#195#175've jumps paragrap' +
    'h words xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xx the the internationalisation reportlab an to internationalisati' +
    'on'#10'h|2|table letters brown justification, of na'#195#175've|fo' +
    'ntSize=14;leading=17;keepWithNext=1|k16'#10'p|fontSize=10;leading=' +
    '12.0;alignment=justify;underlineOffset=-1||document table an no'#194 +
    #160'break table<span backColor="navy">lazy internationalisation it' +
    ' and table jumps page document</span> fox hy'#194#173'phen'#194#173 +
    'ation page over table internationalisation paragraph '#10'h|2|and ' +
    'Quick|fontSize=14;leading=17;keepWithNext=1|k17'#10'p|fontSize=10;' +
    'leading=12.0;fontName=Helvetica-Bold||<nobr>&amp; page caf'#195#169 +
    '</nobr> Quick letters reportlab lazy brown to justification, Quick' +
    ' <nobr>splitting words to is &lt;tag&gt; &amp; brown a</nobr> to u' +
    'n'#194#173'be'#194#173'liev'#194#173'able document 3.14<unichar co' +
    'de="0x20ac"/> '#10'h|0|Quick|fontSize=14;leading=17;keepWithNext=1' +
    '|'#10'p|fontSize=10;leading=12.0||table brown fox of hy'#194#173'p' +
    'hen'#194#173'ation<img src="pygold.png"/> '#10'h|1|caf'#195#169' '#226 +
    #130#172'5||k19'#10'p|fontSize=8;leading=9.6;autoLeading=max||<bull' +
    'et color="red" indent="3">a<b>b</b></bullet>splitting splitting Qu' +
    'ick'#10'h|2|the|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontS' +
    'ize=10;leading=12.0;alignment=right;spaceBefore=12||dog. un'#194#173 +
    'be'#194#173'liev'#194#173'able table and Quick a in '#10'h|2|dog.|' +
    '|k21'#10'p|fontSize=12;leading=14.399999999999999;strikeWidth=1;st' +
    'rikeOffset=2;strikeGap=2;bulletIndent=4;bulletAnchor=middle;leftIn' +
    'dent=20|-|page justification, reportlab lazy brown an Quick caf'#195 +
    #169' Quick table lazy it it dog. na'#195#175've internationalisati' +
    'on Typography splitting reportlab na'#195#175've'#10'h|0|Quick||k2' +
    '2'#10'p|fontSize=8;leading=9.6||&amp; splitting <a href="pdf:other' +
    '.pdf" color="red"><strong><em>letters</em></strong> un'#194#173'be' +
    #194#173'liev'#194#173'able</a> <nobr>a and na'#195#175've &lt;tag&' +
    'gt; no'#194#160'break in</nobr> paragraph a reportlab un'#194#173'b' +
    'e'#194#173'liev'#194#173'able the<br/>table document caf'#195#169' ' +
    'table splitting un'#194#173'be'#194#173'liev'#194#173'able over<im' +
    'g src="pygold.png" width="10%" height="50%"/> '#10'h|0|internation' +
    'alisation Typography|fontSize=14;leading=17;keepWithNext=1|'#10'p|' +
    'fontSize=12;leading=14.399999999999999;underlineOffset=-1||na'#195 +
    #175've brown Typography a internationalisation page the<onDraw nam' +
    'e="dot" label="ab"/> the Quick justification, page and lazy it <li' +
    'nk href="#here" underline="1" ucolor="rgb(10,200,30)">'#226#130#172 +
    '5 no'#194#160'break in</link> <font color="blue" size="14">paper d' +
    'ocument caf'#195#169'</font> '#10'h|3|an it document paragraph tab' +
    'le and|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;le' +
    'ading=12.0;fontName=Times-Roman;allowWidows=0||<para align="right"' +
    ' fg="blue" size="9" lindent="+5">WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    ' to the splitting</para>'#10'h|1|it|fontSize=14;leading=17;keepWit' +
    'hNext=1|'#10'p|fontSize=10;leading=12.0||paragraph reportlab fox';
    Sum: 'f56848f6edd052483165ee173b938301'),
    (Name: 'toc2'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1||fontSize=15;leading=18.0'#10 +
    'pb|'#10'h|2|of|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSi' +
    'ze=12;leading=14.399999999999999;autoLeading=min;textColor=rgb(10,' +
    '200,30);backColor=green||un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e jumps document and and of to dog.page<unichar code="0x20ac"/> th' +
    'e brown &amp; the a Quick paper paragraph it to Typography &amp; p' +
    'aper &lt;tag&gt; in '#10'h|3|Quick it|fontSize=14;leading=17;keepW' +
    'ithNext=1|k1'#10'p|fontSize=8;leading=9.6||na'#195#175've caf'#195 +
    #169' reportlab'#10'h|2|&lt;tag&gt; the||'#10'p|fontSize=15;leading' +
    '=18.0||xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'x justification, fox reportlab'#10'h|0|&amp; letters|fontSize=14;l' +
    'eading=17;keepWithNext=1|k3'#10'p|fontSize=15;leading=18.0||&lt;ta' +
    'g&gt; is Quick page';
    Sum: 'ea898ae184414b49c8acccb9f22d4541'),
    (Name: 'toc3'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12'#10'p' +
    'b|'#10'h|2|page|fontSize=14;leading=17;keepWithNext=1|k0'#10'p|fon' +
    'tSize=15;leading=18.0;bulletIndent=4;bulletAnchor=numeric;leftInde' +
    'nt=20|12.5|is &lt;tag&gt; document page<a name="here"/> na'#195#175 +
    've of hy'#194#173'phen'#194#173'ation it is of a<a name="here"/><a' +
    ' href="#here" color="green">lazy hy'#194#173'phen'#194#173'ation i' +
    's</a><b>hy'#194#173'phen'#194#173'ation &amp; Quick it &amp;</b> t' +
    'he fox it Typography caf'#195#169' no'#194#160'break fox '#10'h|3|' +
    'no'#194#160'break|fontSize=14;leading=17;keepWithNext=1|k1'#10'p|f' +
    'ontSize=8;leading=9.6||an un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le Quick caf'#195#169' table un'#194#173'be'#194#173'liev'#194#173 +
    'able in '#10'h|1|Quick page||'#10'p|fontSize=15;leading=18.0||jump' +
    's reportlab words jumps table it dog. &amp; Typography of over WWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW splitting Typography paragraph page' +
    ' table Quick letters paragraph and'#10'h|1|caf'#195#169' fox words' +
    ' caf'#195#169' fox justification,||'#10'p|fontSize=12;leading=14.3' +
    '99999999999999;spaceBefore=12||<span backColor="blue">paragraph in' +
    'ternationalisation over and &lt;tag&gt; an in</span><b>Quick</b> r' +
    'eportlab reportlab reportlab caf'#195#169' dog. no'#194#160'break ' +
    'to<i>'#226#130#172'5 3.14 the table dog. to</i> '#10'h|2|splitting' +
    ' Typography|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=' +
    '12;leading=14.399999999999999;alignment=center;spaceAfter=9||<nobr' +
    '>'#226#130#172'5 internationalisation internationalisation paragra' +
    'ph fox '#226#130#172'5 3.14</nobr> '#10'h|0|page un'#194#173'be'#194 +
    #173'liev'#194#173'able||k5'#10'p|fontSize=10;leading=12.0||<bullet' +
    ' color="red" indent="3">a<b>b</b></bullet>is reportlab internation' +
    'alisation'#10'h|0|to reportlab splitting document un'#194#173'be'#194 +
    #173'liev'#194#173'able hy'#194#173'phen'#194#173'ation|fontSize=14' +
    ';leading=17;keepWithNext=1|k6'#10'p|fontSize=15;leading=18.0;bulle' +
    'tIndent=4;bulletAnchor=end;leftIndent=20|12.5|and fox in words wor' +
    'ds Quick table splitting Quick Typography and fox lines caf'#195#169 +
    ' paragraph no'#194#160'break words over lazy lazy'#10'h|3|paper do' +
    'g.|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leadin' +
    'g=12.0;alignment=justify||no'#194#160'break to dog. xxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'h|1|jumps||k8'#10 +
    'p|fontSize=15;leading=18.0||and &lt;tag&gt; 3.14 to it page &lt;ta' +
    'g&gt; '#10'h|1|of of|fontSize=14;leading=17;keepWithNext=1|k9'#10'p' +
    '|fontSize=10;leading=12.0||<para align="right" fg="blue" size="9" ' +
    'lindent="+5">caf'#195#169'<b><i>letters is caf'#195#169' an words ' +
    'words na'#195#175've</i> fox</b></para>'#10'h|1|paper &lt;tag&gt;|' +
    '|k10'#10'p|fontSize=12;leading=14.399999999999999;alignment=justif' +
    'y;fontName=Times-Roman;bulletIndent=0;bulletAnchor=numeric;leftInd' +
    'ent=20|-|the <font color="rgb(10,200,30)" size="7">justification, ' +
    'fox lazy no'#194#160'break Typography na'#195#175've un'#194#173'b' +
    'e'#194#173'liev'#194#173'able letters</font> lazy un'#194#173'be'#194 +
    #173'liev'#194#173'able is an 3.14 no'#194#160'break '#226#130#172'5' +
    ' caf'#195#169' Quick un'#194#173'be'#194#173'liev'#194#173'able hy' +
    #194#173'phen'#194#173'ation Typography &amp; hy'#194#173'phen'#194 +
    #173'ation '#10'h|1|jumps document &amp; &lt;tag&gt; an 3.14|fontSi' +
    'ze=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;al' +
    'ignment=left;backColor=red;underlineOffset=-0.3*L;bulletIndent=0;b' +
    'ulletAnchor=start;leftIndent=20|'#226#128#162'|fox and '#226#130#172 +
    '5 lines na'#195#175've brown &lt;tag&gt; to brown a a paper justif' +
    'ication, 3.14 an reportlab na'#195#175've lazy table no'#194#160'b' +
    'reak'#10'h|3|words letters|fontSize=14;leading=17;keepWithNext=1|k' +
    '12'#10'p|fontSize=10;leading=12.0||hy'#194#173'phen'#194#173'ation' +
    ' Quick 3.14'#10'h|0|reportlab||k13'#10'p|fontSize=8;leading=9.6||<' +
    'u>jumps</u><strong><em>dog. internationalisation &amp; over docume' +
    'nt dog.</em></strong> of jumps splitting &amp; &lt;tag&gt; na'#195 +
    #175've un'#194#173'be'#194#173'liev'#194#173'able<seq/>paper lazy ' +
    'justification, '#226#130#172'5 lines reportlab is &lt;tag&gt; jump' +
    's<seq id="x"/> '#10'h|0|Quick fox reportlab 3.14 splitting in|font' +
    'Size=14;leading=17;keepWithNext=1|k14'#10'p|fontSize=15;leading=18' +
    '.0||page splitting brown'#10'h|0|brown no'#194#160'break|fontSize=' +
    '14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;autoL' +
    'eading=min;spaceShrinkage=0.1||page lazy xxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx of'#10'h|3|and|fontSize=14;lea' +
    'ding=17;keepWithNext=1|'#10'p|fontSize=8;leading=9.6||the the word' +
    's Typography '#226#130#172'5 dog. of fox<i>of lines lines internat' +
    'ionalisation fox un'#194#173'be'#194#173'liev'#194#173'able paragr' +
    'aph paragraph</i>splitting jumps a dog. paragraph<unichar name="gr' +
    'eek small letter alpha"/>'#10'h|1|lazy page|fontSize=14;leading=17' +
    ';keepWithNext=1|'#10'p|fontSize=10;leading=12.0;spaceAfter=6||no'#194 +
    #160'break un'#194#173'be'#194#173'liev'#194#173'able over table no' +
    #194#160'break &lt;tag&gt; letters un'#194#173'be'#194#173'liev'#194 +
    #173'able'#10'h|1|justification, of is na'#195#175've page of|fontS' +
    'ize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;l' +
    'eftIndent=25||<para align="right" fg="blue" size="9" lindent="+5">' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghij page an &amp;</para>'#10'h|0|of paper no'#194 +
    #160'break '#226#130#172'5 is and|fontSize=14;leading=17;keepWithNe' +
    'xt=1|k19'#10'p|fontSize=8;leading=9.6;alignment=justify;bulletInde' +
    'nt=4;bulletAnchor=start;leftIndent=20|'#226#128#162'|na'#195#175'v' +
    'e to letters Typography hy'#194#173'phen'#194#173'ation of Typogra' +
    'phy lazy page &amp; reportlab splitting xxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx na'#195#175've na'#195#175've s' +
    'plitting 3.14 reportlab '#226#130#172'5 splitting to'#10'h|2|&amp;' +
    '|fontSize=14;leading=17;keepWithNext=1|k20'#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;bulletIndent=4;bulletAnchor=numeric;leftInde' +
    'nt=20|12.5|dog. 3.14 letters page page &amp; lines na'#195#175've ' +
    'document document it letters paragraph over caf'#195#169' lines &a' +
    'mp; reportlab Typography reportlab'#10'h|2|jumps||'#10'p|fontSize=' +
    '15;leading=18.0;allowWidows=0;bulletIndent=4;bulletAnchor=middle;l' +
    'eftIndent=20|12.5|hy'#194#173'phen'#194#173'ation is paper caf'#195 +
    #169' caf'#195#169' brown brown of it un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab and the lines table letters lines over it lines' +
    #10'h|2|an|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=12' +
    ';leading=14.399999999999999;leftIndent=10;underlineWidth=2;bulletI' +
    'ndent=4;bulletAnchor=middle;leftIndent=20|12.5|3.14 xxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx fox over';
    Sum: '422d3295892358e71fecda5728fbd86e'),
    (Name: 'toc4'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12.0;fir' +
    'stLineIndent=12'#10'pb|'#10'h|3|the table||k0'#10'p|fontSize=15;le' +
    'ading=18.0;alignment=center;bulletIndent=4;bulletAnchor=end;leftIn' +
    'dent=20|-|to internationalisation Quick abcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij f' +
    'ox words page paper lines hy'#194#173'phen'#194#173'ation paper pa' +
    'per caf'#195#169' the '#226#130#172'5 paper in paragraph paragraph' +
    ' lines reportlab'#10'h|1|justification,||'#10'p|fontSize=10;leadin' +
    'g=12.0;bulletIndent=0;bulletAnchor=start;leftIndent=20|-|&amp; fox' +
    ' is fox the justification, and paragraph a lines hy'#194#173'phen'#194 +
    #173'ation paper letters document hy'#194#173'phen'#194#173'ation l' +
    'etters lines a an splitting xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxx'#10'h|3|justification, over paragraph fox &' +
    'amp; table||'#10'p|fontSize=10;leading=12.0;spaceAfter=9;bulletInd' +
    'ent=4;bulletAnchor=start;leftIndent=20|-|<link href="#here" underl' +
    'ine="1" ucolor="blue"><link href="#here" underline="1" ucolor="blu' +
    'e">Typography an lines no'#194#160'break document is lazy</link> &' +
    'lt;tag&gt;</link><sub rise="3" size="70%">na'#195#175've a jumps</' +
    'sub> reportlab paper splitting the na'#195#175've '#226#130#172'5 ' +
    'jumps table a '#226#130#172'5 letters fox lazy over letters'#10'h|' +
    '0|reportlab|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=' +
    '8;leading=9.6||reportlab Quick document caf'#195#169' justificatio' +
    'n,<onDraw name="dot" label="ab"/> hy'#194#173'phen'#194#173'ation ' +
    '&lt;tag&gt; letters<font face="Courier"><super>na'#195#175've jump' +
    's words</super> paper</font>jumps jumps jumps over Quick an Typogr' +
    'aphy &amp; paragraph to '#10'h|0|jumps jumps lazy fox splitting in' +
    '|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;leading=9' +
    '.6;strikeWidth=1;strikeOffset=2;strikeGap=2||in a paper';
    Sum: 'dd6b23b8c43912ae33d557a4590524fd'),
    (Name: 'toc5'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1|1|fontSize=10;leading=12'#10'h' +
    '|3|dog.|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=12;l' +
    'eading=14.399999999999999;leftIndent=25;allowOrphans=1||3.14 page ' +
    'jumps splitting in justification, splitting '#10'h|0|to Typography' +
    '||'#10'p|fontSize=10;leading=12.0;fontName=Times-Roman||<para alig' +
    'n="right" fg="blue" size="9" lindent="+5">the '#226#130#172'5 tabl' +
    'e jumps brown jumps page internationalisation letters splitting ju' +
    'stification, reportlab hy'#194#173'phen'#194#173'ation of fox lett' +
    'ers Typography in fox over</para>'#10'h|2|is dog. caf'#195#169' no' +
    #194#160'break &amp; it|fontSize=14;leading=17;keepWithNext=1|k2'#10 +
    'p|fontSize=10;leading=12.0||<a href="https://example.com/a" color=' +
    '"red"><super>&amp;</super> internationalisation</a> paragraph tabl' +
    'e hy'#194#173'phen'#194#173'ation is an and na'#195#175've &lt;tag' +
    '&gt;'#10'h|2|of||'#10'p|fontSize=8;leading=9.6||<i><a href="pdf:ot' +
    'her.pdf" color="#336699">fox Quick</a> fox</i> reportlab dog. lazy' +
    ' an table <b>un'#194#173'be'#194#173'liev'#194#173'able Typography' +
    ' a words jumps an</b> to na'#195#175've fox page caf'#195#169' and' +
    ' and document 3.14 fox lines jumps a<img src="pygold.png"/> '#10'h' +
    '|0|of|fontSize=14;leading=17;keepWithNext=1|k4'#10'p|fontSize=10;l' +
    'eading=12.0;spaceAfter=6||<b>3.14 justification,</b> 3.14 lazy and' +
    ' internationalisation un'#194#173'be'#194#173'liev'#194#173'able p' +
    'age lines hy'#194#173'phen'#194#173'ation '#226#130#172'5 3.14<u c' +
    'olor="rgb(10,200,30)" width="0.1*F" offset="-0.2*f" kind="double" ' +
    'gap="1">reportlab an splitting brown reportlab</u> <span backColor' +
    '="blue">Typography caf'#195#169' caf'#195#169' and over in a</span' +
    '> '#10'h|1|'#226#130#172'5 reportlab it is un'#194#173'be'#194#173 +
    'liev'#194#173'able over||k5'#10'p|fontSize=8;leading=9.6;alignment' +
    '=justify||internationalisation &lt;tag&gt; paper <b>words is lette' +
    'rs dog. is</b>an na'#195#175've lines justification, <strike>and h' +
    'y'#194#173'phen'#194#173'ation Typography lazy dog. &lt;tag&gt; 3.' +
    '14</strike> of over fox na'#195#175've paper lines '#10'h|3|the ov' +
    'er '#226#130#172'5 letters table lines||'#10'p|fontSize=10;leading' +
    '=12.0;firstLineIndent=12||<i>justification, Quick the paper words ' +
    'page lazy</i> <span backColor="blue">3.14</span> fox paragraph &am' +
    'p; paragraph jumps '#226#130#172'5to 3.14 a words un'#194#173'be'#194 +
    #173'liev'#194#173'able brown Typography Typography words &amp;'#10 +
    'h|3|lazy &lt;tag&gt; no'#194#160'break brown document is||'#10'p|f' +
    'ontSize=12;leading=14.399999999999999;endDots= .||<i>of &amp; of s' +
    'plitting and</i> '#10'h|2|brown and fox lazy un'#194#173'be'#194#173 +
    'liev'#194#173'able is|fontSize=14;leading=17;keepWithNext=1|'#10'p' +
    '|fontSize=12;leading=14.399999999999999;allowWidows=0;allowOrphans' +
    '=1||paragraph splitting<seq id="x"/> letters and wordsdocument a o' +
    'ver Typography the reportlab letters lazy<font color="green" size=' +
    '"-2">document lazy fox</font> of brown page splitting dog. paragra' +
    'ph<onDraw name="dot" label="ab"/> '#10'h|0|paragraph over|fontSize' +
    '=14;leading=17;keepWithNext=1|k9'#10'p|fontSize=8;leading=9.6;alig' +
    'nment=right;linkUnderline=1||the brown Quick an to of '#10'h|3|spl' +
    'itting caf'#195#169'||'#10'p|fontSize=12;leading=14.39999999999999' +
    '9||<bullet color="red" indent="3">a<b>b</b></bullet><strike>report' +
    'lab no'#194#160'break</strike> a words words and it &lt;tag&gt; <f' +
    'ont color="navy" size="7"><font color="green" size="+3">the</font>' +
    ' of</font> <a href="pdf:other.pdf" color="green">it Typography and' +
    ' caf'#195#169' to justification, &amp; page</a> <i>fox</i> fox caf' +
    #195#169' &lt;tag&gt; document internationalisation<img src="pygold' +
    '.png" width="10%" height="50%"/> '#10'h|2|it un'#194#173'be'#194#173 +
    'liev'#194#173'able||k11'#10'p|fontSize=10;leading=12.0;textTransfo' +
    'rm=uppercase||<font face="times">hy'#194#173'phen'#194#173'ation l' +
    'ines brown</font> <sub rise="3" size="70%">caf'#195#169' paper is<' +
    '/sub>splitting no'#194#160'break page un'#194#173'be'#194#173'liev' +
    #194#173'able an <nobr>letters over lazy</nobr> page hy'#194#173'ph' +
    'en'#194#173'ation paper to reportlab lazy letters is letters page<' +
    'onDraw name="dot" label="ab"/> '#10'h|2|'#226#130#172'5 brown|font' +
    'Size=14;leading=17;keepWithNext=1|k12'#10'p|fontSize=12;leading=14' +
    '.399999999999999||<u>table Quick un'#194#173'be'#194#173'liev'#194 +
    #173'able a</u> '#10'h|1|in lines justification, reportlab fox is||' +
    'k13'#10'p|fontSize=8;leading=9.6;textTransform=lowercase||letters ' +
    'jumps letters'#10'h|3|na'#195#175've jumps caf'#195#169' &amp; pap' +
    'er no'#194#160'break||'#10'p|fontSize=8;leading=9.6||<bullet color' +
    '="red" indent="3">a<b>b</b></bullet>justification, page document t' +
    'o lazy justification,<seq id="x"/> '#10'h|0|caf'#195#169'|fontSize' +
    '=14;leading=17;keepWithNext=1|k15'#10'p|fontSize=12;leading=14.399' +
    '999999999999||<strike><nobr>over of '#226#130#172'5 &lt;tag&gt; ta' +
    'ble it hy'#194#173'phen'#194#173'ation a</nobr> letters</strike> ';
    Sum: 'bd560d4a04c3ea0f02aac840c73d0686'),
    (Name: 'toc6'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|1|1|fontSize=10;leading=12.0;jus' +
    'tifyBreaks=1'#10'pb|'#10'h|2|lazy||k0'#10'p|fontSize=10;leading=12' +
    '.0||<bullet color="red" indent="3">a<b>b</b></bullet>international' +
    'isation &lt;tag&gt; and '#10'h|0|3.14 Quick||'#10'p|fontSize=15;le' +
    'ading=18.0;justifyBreaks=1||<span backColor="red">dog. reportlab</' +
    'span> Quick the a un'#194#173'be'#194#173'liev'#194#173'able table' +
    ' <b><a href="pdf:other.pdf" color="navy">dog. Typography</a> split' +
    'ting</b> <super><font face="times">a &lt;tag&gt; un'#194#173'be'#194 +
    #173'liev'#194#173'able 3.14 jumps</font> words</super> document no' +
    #194#160'break Typography table dog. to na'#195#175've &amp; over j' +
    'ustification, over '#10'h|3|internationalisation and|fontSize=14;l' +
    'eading=17;keepWithNext=1|k2'#10'p|fontSize=15;leading=18.0;spaceAf' +
    'ter=6||<u color="blue" width="0.1*F" offset="-0.2*f" kind="double"' +
    ' gap="1">lines &amp; caf'#195#169' is splitting</u> '#10'h|3|lines' +
    '|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=' +
    '12.0||the Quick hy'#194#173'phen'#194#173'ation an hy'#194#173'phe' +
    'n'#194#173'ation na'#195#175've splitting brown brown lazy abcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghij justification, is splitting splitting in documen' +
    't '#226#130#172'5 caf'#195#169' paragraph &lt;tag&gt;'#10'h|2|brow' +
    'n|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading' +
    '=12.0;spaceBefore=12;borderColor=red;borderWidth=1;borderRadius=3|' +
    '|in justification, paragraph WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW'#10 +
    'h|3|it 3.14 dog. &amp; over 3.14|fontSize=14;leading=17;keepWithNe' +
    'xt=1|k5'#10'p|fontSize=10;leading=12.0||to reportlab WWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWW an'#10'h|1|paper words|fontSize=14;leading=17' +
    ';keepWithNext=1|'#10'p|fontSize=8;leading=9.6||<font face="Helveti' +
    'ca-Bold">an</font> <font color="red" size="+3">letters paper parag' +
    'raph and a</font>'#10'h|2|3.14 brown|fontSize=14;leading=17;keepWi' +
    'thNext=1|k7'#10'p|fontSize=15;leading=18.0||<super>Quick letters &' +
    'amp; Typography</super> page<greek>abc</greek> <i>words fox fox is' +
    ' an</i> <b>letters un'#194#173'be'#194#173'liev'#194#173'able is p' +
    'aper and dog. brown</b> Quick in internationalisation caf'#195#169 +
    ' fox un'#194#173'be'#194#173'liev'#194#173'able<unichar code="0x20' +
    'ac"/> '#10'h|2|letters paper '#226#130#172'5 table page un'#194#173 +
    'be'#194#173'liev'#194#173'able||k8'#10'p|fontSize=12;leading=14.39' +
    '9999999999999||3.14 letters &lt;tag&gt; letters letters lazy caf'#195 +
    #169' in <font face="Symbol">lazy</font> <strong><em><strong><em>&a' +
    'mp; jumps justification, words 3.14 justification, Quick reportlab' +
    '</em></strong> dog.</em></strong> <font color="#336699" size="-2">' +
    'it</font> <i>splitting &lt;tag&gt; the reportlab letters</i>'#10'h' +
    '|2|jumps letters||'#10'p|fontSize=15;leading=18.0;autoLeading=max|' +
    '|letters 3.14 Typography to jumps<img src="pygold.png" width="20" ' +
    'height="15" valign="top"/> '#10'h|0|hy'#194#173'phen'#194#173'atio' +
    'n un'#194#173'be'#194#173'liev'#194#173'able||k10'#10'p|fontSize=1' +
    '5;leading=18.0||<bullet color="red" indent="3">a<b>b</b></bullet><' +
    'font face="times">paragraph</font><font color="blue" size="+3"><st' +
    'rike>page Typography justification, words '#226#130#172'5 in</stri' +
    'ke> paragraph</font> '#10'h|0|a|fontSize=14;leading=17;keepWithNex' +
    't=1|k11'#10'p|fontSize=12;leading=14.399999999999999;endDots= .||3' +
    '.14 page lazy internationalisation page it un'#194#173'be'#194#173 +
    'liev'#194#173'able page paper Typography justification, to &amp; n' +
    'o'#194#160'break internationalisation a it reportlab WWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWW over words'#10'h|0|lines||'#10'p|fontSize=10;' +
    'leading=12.0;alignment=justify;allowWidows=0;endDots=.;linkUnderli' +
    'ne=1||<bullet color="red" indent="3">a<b>b</b></bullet>&amp; fox a' +
    'nd splitting &amp; internationalisation fox paragraph lines &lt;ta' +
    'g&gt; justification, page it '#226#130#172'5 internationalisation ' +
    'letters caf'#195#169' lazy over an abcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'h|' +
    '0|is lines lazy document the reportlab|fontSize=14;leading=17;keep' +
    'WithNext=1|k13'#10'p|fontSize=10;leading=12.0;splitLongWords=0;str' +
    'ikeWidth=1;strikeOffset=2;strikeGap=2||document reportlab hy'#194#173 +
    'phen'#194#173'ation '#10'h|3|fox and fox &lt;tag&gt; lazy brown||k' +
    '14'#10'p|fontSize=8;leading=9.6||a WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WW an splitting';
    Sum: '73b1a0dd880baf565e3661bc0977a7bb'),
    (Name: 'toc7'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1||fontSize=12;leading=14;space' +
    'Before=4/fontSize=9;leading=11;leftIndent=12'#10'h|3|table||k0'#10 +
    'p|fontSize=12;leading=14.399999999999999;alignment=justify;underli' +
    'neColor=green;strikeColor=red||document brown no'#194#160'break Ty' +
    'pography paragraph dog. an &lt;tag&gt; lazy fox '#226#130#172'5 ju' +
    'stification, lines paper paper internationalisation is of in repor' +
    'tlab'#10'h|1|&lt;tag&gt;|fontSize=14;leading=17;keepWithNext=1|k1'#10 +
    'p|fontSize=8;leading=9.6;fontName=Courier||<nobr>of and words para' +
    'graph table the</nobr> '#10'h|3|of a an document caf'#195#169' in|' +
    'fontSize=14;leading=17;keepWithNext=1|k2'#10'p|fontSize=10;leading' +
    '=12.0;borderPadding=2 5||<strike><super>is Quick fox brown</super>' +
    ' reportlab</strike> '#10'h|0|of||'#10'p|fontSize=8;leading=9.6||<b' +
    'ullet color="red" indent="3">a<b>b</b></bullet>no'#194#160'break i' +
    't reportlab to over reportlab <b>na'#195#175've</b> lines hy'#194#173 +
    'phen'#194#173'ation and lazy to page page the<super>paper caf'#195 +
    #169' un'#194#173'be'#194#173'liev'#194#173'able '#226#130#172'5</s' +
    'uper>a un'#194#173'be'#194#173'liev'#194#173'able an '#10'h|3|is||' +
    'k4'#10'p|fontSize=8;leading=9.6;justifyLastLine=3||&lt;tag&gt; un'#194 +
    #173'be'#194#173'liev'#194#173'able na'#195#175've an '#226#130#172 +
    '5 lazy WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW 3.14 and table justificat' +
    'ion, na'#195#175've na'#195#175've of fox &lt;tag&gt; lines table ' +
    'paragraph justification, of'#10'h|2|dog. '#226#130#172'5 of the in' +
    ' in||k5'#10'p|fontSize=10;leading=12.0||brown page document hy'#194 +
    #173'phen'#194#173'ation internationalisation document na'#195#175'v' +
    'e words in reportlab reportlab internationalisation fox hy'#194#173 +
    'phen'#194#173'ation it caf'#195#169' lazy brown dog. Quick'#10'h|3' +
    '|no'#194#160'break|fontSize=14;leading=17;keepWithNext=1|'#10'p|fo' +
    'ntSize=10;leading=12.0;linkUnderline=1||to<strong><em>letters</em>' +
    '</strong>a table fox na'#195#175've'#10'h|3|caf'#195#169' page|fon' +
    'tSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;leading=9.6||' +
    'hy'#194#173'phen'#194#173'ation&alpha;&nbsp;&#65;&#x42;&nosuch;<fo' +
    'nt face="Helvetica-Bold">an dog. a brown over</font> paper <strong' +
    '><em>to</em></strong> '#226#130#172'5 caf'#195#169' Typography jus' +
    'tification, words Quick dog. brown<span backColor="navy">no'#194#160 +
    'break a document no'#194#160'break the</span> '#10'h|3|jumps over|' +
    '|'#10'p|fontSize=8;leading=9.6;alignment=justify;spaceAfter=9;bord' +
    'erColor=red;borderWidth=1;borderRadius=3||splitting jumps to jumps' +
    ' justification, lines no'#194#160'break paper table internationali' +
    'sation and internationalisation un'#194#173'be'#194#173'liev'#194#173 +
    'able paragraph lazy is justification, fox Typography the'#10'h|1|o' +
    'f||k9'#10'p|fontSize=15;leading=18.0;alignment=justify;autoLeading' +
    '=min||&amp;<seq id="x"/> <a href="https://example.com/a" color="rg' +
    'b(10,200,30)"><b>dog. Typography hy'#194#173'phen'#194#173'ation d' +
    'ocument and no'#194#160'break lazy</b> reportlab</a> <i>letters wo' +
    'rds &lt;tag&gt;</i> <i>dog. paragraph Typography splitting page fo' +
    'x</i> dog. a of Quick brown hy'#194#173'phen'#194#173'ation dog. d' +
    'ocument'#10'h|1|in and||k10'#10'p|fontSize=12;leading=14.399999999' +
    '999999;borderColor=#336699;borderWidth=1.5||document justification' +
    ', lazy'#10'h|0|in justification, un'#194#173'be'#194#173'liev'#194 +
    #173'able a document jumps||'#10'p|fontSize=15;leading=18.0;rightIn' +
    'dent=15;spaceBefore=12||'#226#130#172'5 in the abcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcde' +
    'fghij'#10'h|1|paragraph|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=12;leading=14.399999999999999;backColor=navy||<sub rise' +
    '="3" size="70%">words dog. of an</sub> '#10'h|3|page||k13'#10'p|fo' +
    'ntSize=10;leading=12.0;fontName=Times-Roman;spaceShrinkage=0.1;bul' +
    'letIndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|paper ov' +
    'er fox fox to caf'#195#169' over Quick page reportlab a words na'#195 +
    #175've document jumps internationalisation no'#194#160'break to la' +
    'zy lazy'#10'h|1|lazy over||'#10'p|fontSize=12;leading=14.399999999' +
    '999999||fox brown '#226#130#172'5<br/> table an Quick Typography i' +
    'nternationalisation &lt;tag&gt; lazy '#226#130#172'5 it &amp; in p' +
    'aragraph Quick to Typography fox<unichar name="greek small letter ' +
    'alpha"/>document letters a<seq id="x"/> '#10'h|2|it caf'#195#169' ' +
    'is of hy'#194#173'phen'#194#173'ation caf'#195#169'|fontSize=14;le' +
    'ading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;fontName=T' +
    'imes-Roman||it reportlab an paper Quick words brown<onDraw name="d' +
    'ot" label="ab"/>'#10'h|0|letters fox||'#10'p|fontSize=8;leading=9.' +
    '6;borderColor=red;borderWidth=1;borderRadius=3;justifyBreaks=1;bul' +
    'letIndent=4;bulletAnchor=end;leftIndent=20|12.5|no'#194#160'break ' +
    'of page no'#194#160'break Quick hy'#194#173'phen'#194#173'ation <b' +
    '><font face="Symbol">splitting justification,</font> Quick</b> <st' +
    'rong><em><sub rise="3" size="70%">document a</sub> un'#194#173'be'#194 +
    #173'liev'#194#173'able</em></strong>table Quick hy'#194#173'phen'#194 +
    #173'ation letters un'#194#173'be'#194#173'liev'#194#173'able and d' +
    'og. lines &amp; na'#195#175've '#10'h|1|over paper it internationa' +
    'lisation no'#194#160'break an||'#10'p|fontSize=8;leading=9.6;endDo' +
    'ts= .||paper to words splitting table table na'#195#175've no'#194 +
    #160'break '#10'h|3|na'#195#175've|fontSize=14;leading=17;keepWithN' +
    'ext=1|'#10'p|fontSize=10;leading=12.0;bulletIndent=0;bulletAnchor=' +
    'numeric;leftIndent=20|-|document Quick letters'#10'h|1|of|fontSize' +
    '=14;leading=17;keepWithNext=1|k19'#10'p|fontSize=10;leading=12.0||' +
    'a of hy'#194#173'phen'#194#173'ation paper an &amp; reportlab a Ty' +
    'pography in it justification, page dog. Typography the reportlab b' +
    'rown page dog.'#10'h|3|lines|fontSize=14;leading=17;keepWithNext=1' +
    '|'#10'p|fontSize=10;leading=12.0;firstLineIndent=12;spaceAfter=6||' +
    'Typography an of<br/> the of Quick lazy over un'#194#173'be'#194#173 +
    'liev'#194#173'able letters jumps<a name="here"/> 3.14 of reportlab' +
    ' dog. table fox hy'#194#173'phen'#194#173'ation over hy'#194#173'p' +
    'hen'#194#173'ation jumps letters the in Quick'#10'h|3|lines|fontSi' +
    'ze=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0||l' +
    'etters a words'#10'h|0|lazy|fontSize=14;leading=17;keepWithNext=1|' +
    #10'p|fontSize=10;leading=12.0;textColor=#336699||splitting dog. pa' +
    'per it and jumps a paper to hy'#194#173'phen'#194#173'ation paper ' +
    'is Quick words 3.14 words hy'#194#173'phen'#194#173'ation &lt;tag&' +
    'gt; table &lt;tag&gt;'#10'h|2|jumps of|fontSize=14;leading=17;keep' +
    'WithNext=1|k23'#10'p|fontSize=10;leading=12.0||no'#194#160'break t' +
    'he splitting words to &lt;tag&gt;'#10'h|3|in||k24'#10'p|fontSize=1' +
    '0;leading=12.0;spaceBefore=5||<a href="document:here" color="navy"' +
    '>brown caf'#195#169' of over</a> <a href="mailto:a@example.com" co' +
    'lor="green">jumps letters hy'#194#173'phen'#194#173'ation of fox n' +
    'o'#194#160'break</a> paragraph over page lazy reportlab na'#195#175 +
    've brown is a splitting<seq/> '#10'h|0|caf'#195#169' 3.14|fontSize' +
    '=14;leading=17;keepWithNext=1|k25'#10'p|fontSize=15;leading=18.0;a' +
    'lignment=justify;bulletIndent=4;bulletAnchor=end;leftIndent=20|-|t' +
    'able un'#194#173'be'#194#173'liev'#194#173'able an paper lines lin' +
    'es'#10'h|0|an the|fontSize=14;leading=17;keepWithNext=1|k26'#10'p|' +
    'fontSize=10;leading=12.0;alignment=center;fontName=Courier||page l' +
    'etters<onDraw name="dot" label="ab"/>jumps'#10'h|3|splitting||'#10 +
    'p|fontSize=10;leading=12.0||<bullet color="red" indent="3">a<b>b</' +
    'b></bullet>Typography in abcdefghijabcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghijabcdefghij 3.14';
    Sum: '7afc3f65b1062a8d4e5e2a5b30cefc2a'),
    (Name: 'toc8'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=12;leading=14;space' +
    'Before=4/fontSize=9;leading=11;leftIndent=12'#10'h|2|to||k0'#10'p|' +
    'fontSize=10;leading=12.0||hy'#194#173'phen'#194#173'ation caf'#195 +
    #169' it document brown '#226#130#172'5 table WWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWW table justification, the paragraph lazy a justificati' +
    'on, paragraph of letters in fox over'#10'h|3|splitting internation' +
    'alisation reportlab Typography letters over||'#10'p|fontSize=15;le' +
    'ading=18.0||brown an '#226#130#172'5 splitting words paper dog. 3.' +
    '14 it an fox paper &amp; table an Quick letters page &amp; WWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWWW of'#10'h|1|na'#195#175've brown jumps 3' +
    '.14 paragraph Quick|fontSize=14;leading=17;keepWithNext=1|'#10'p|f' +
    'ontSize=10;leading=12.0||over table 3.14 Typography Typography let' +
    'ters &lt;tag&gt; Quick un'#194#173'be'#194#173'liev'#194#173'able ' +
    'a document an words fox page in &lt;tag&gt; na'#195#175've splitti' +
    'ng '#226#130#172'5'#10'h|1|page justification, paragraph letters l' +
    'etters in|fontSize=14;leading=17;keepWithNext=1|k3'#10'p|fontSize=' +
    '15;leading=18.0||<para align="right" fg="blue" size="9" lindent="+' +
    '5">caf'#195#169' document na'#195#175've lines '#226#130#172'5 rep' +
    'ortlab fox reportlab &amp; brown to <sub rise="3" size="70%">no'#194 +
    #160'break the Quick splitting in table '#226#130#172'5</sub> Typog' +
    'raphy jumps paragraph splitting lines page brown </para>'#10'h|3|b' +
    'rown document internationalisation splitting page words||'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999;bulletIndent=4;bulletAnchor=m' +
    'iddle;leftIndent=20|'#226#128#162'|splitting in words WWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWW '#226#130#172'5 '#226#130#172'5 to table dog' +
    '. un'#194#173'be'#194#173'liev'#194#173'able justification, in is ' +
    'a paragraph fox of over splitting &lt;tag&gt; letters'#10'h|1|of &' +
    'lt;tag&gt;|fontSize=14;leading=17;keepWithNext=1|k5'#10'p|fontSize' +
    '=10;leading=12.0||<i>lines words</i>document '#10'h|2|na'#195#175'v' +
    'e na'#195#175've|fontSize=14;leading=17;keepWithNext=1|'#10'p|font' +
    'Size=8;leading=9.6;allowOrphans=1;justifyBreaks=1;underlineOffset=' +
    '-1||<bullet color="red" indent="3">a<b>b</b></bullet>page to words' +
    ' xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx in Q' +
    'uick fox Typography reportlab of Quick internationalisation paper ' +
    'to it un'#194#173'be'#194#173'liev'#194#173'able to &lt;tag&gt; ov' +
    'er table dog.'#10'h|1|words hy'#194#173'phen'#194#173'ation Quick ' +
    'justification, paragraph lazy|fontSize=14;leading=17;keepWithNext=' +
    '1|k7'#10'p|fontSize=10;leading=12.0;fontName=Courier||<para align=' +
    '"right" fg="blue" size="9" lindent="+5">and an letters WWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWW</para>'#10'h|1|dog.|fontSize=14;leading=17;' +
    'keepWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;fontN' +
    'ame=Helvetica||over hy'#194#173'phen'#194#173'ation &amp; hy'#194#173 +
    'phen'#194#173'ation table paper '#10'h|3|internationalisation||k9'#10 +
    'p|fontSize=10;leading=12.0||document table and lazy reportlab hy'#194 +
    #173'phen'#194#173'ation '#10'h|3|justification, hy'#194#173'phen'#194 +
    #173'ation paper lines splitting and||'#10'p|fontSize=10;leading=12' +
    '.0;fontName=Courier||<super>'#226#130#172'5 it Typography brown no' +
    #194#160'break brown</super> un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble no'#194#160'break justification, Quick dog. and<onDraw name="d' +
    'ot" label="ab"/> <i>brown it &lt;tag&gt; letters caf'#195#169'</i>' +
    'paper to to Quick table na'#195#175've it to<unichar name="greek s' +
    'mall letter alpha"/> '#10'h|1|fox a paper fox Typography an|fontSi' +
    'ze=14;leading=17;keepWithNext=1|k11'#10'p|fontSize=12;leading=14.3' +
    '99999999999999;bulletIndent=0;bulletAnchor=middle;leftIndent=20|-|' +
    'splitting paragraph is jumps to splitting fox brown internationali' +
    'sation page to<b>brown</b> lines a letters paper fox hy'#194#173'p' +
    'hen'#194#173'ation &amp; Typography '#10'h|0|brown and words to do' +
    'cument table||k12'#10'p|fontSize=15;leading=18.0;alignment=justify' +
    ';bulletIndent=0;bulletAnchor=start;leftIndent=20|'#226#128#162'|sp' +
    'litting un'#194#173'be'#194#173'liev'#194#173'able na'#195#175've ' +
    'table in hy'#194#173'phen'#194#173'ation to dog. an table Quick fo' +
    'x Typography internationalisation &lt;tag&gt; letters Quick un'#194 +
    #173'be'#194#173'liev'#194#173'able table table'#10'h|0|caf'#195#169 +
    ' un'#194#173'be'#194#173'liev'#194#173'able|fontSize=14;leading=17' +
    ';keepWithNext=1|'#10'p|fontSize=10;leading=12.0;fontName=Helvetica' +
    '-Bold;borderColor=red;borderWidth=1;borderRadius=3||<b>lines caf'#195 +
    #169' it un'#194#173'be'#194#173'liev'#194#173'able</b><super>na'#195 +
    #175've '#226#130#172'5 lazy jumps splitting letters</super> jumps ' +
    'page to Typography the reportlab fox Quick in <i>over is caf'#195#169 +
    ' brown letters caf'#195#169' it</i> '#10'h|3|letters||k14'#10'p|fo' +
    'ntSize=10;leading=12.0;firstLineIndent=12;spaceShrinkage=0;bulletI' +
    'ndent=4;bulletAnchor=start;leftIndent=20|-|page lazy &lt;tag&gt;'#10 +
    'h|0|it fox lines internationalisation paragraph page||k15'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999||no'#194#160'break in lazy of' +
    ' lazy to to lines &amp; fox<unichar name="greek small letter alpha' +
    '"/> na'#195#175've dog. caf'#195#169' no'#194#160'break &lt;tag&gt' +
    '; a document paper <a href="document:here" color="rgb(10,200,30)">' +
    '3.14 it lines '#226#130#172'5 hy'#194#173'phen'#194#173'ation over' +
    ' words</a> '#10'h|0|the it|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=10;leading=12.0;rightIndent=15;underlineOffset=-1||<b>t' +
    'o it lazy no'#194#160'break fox a paper</b>document justification,' +
    ' brown and &amp; <font color="navy" size="14">justification, to th' +
    'e to</font> <i>table it paragraph to</i> '#10'h|2|internationalisa' +
    'tion it it internationalisation na'#195#175've brown|fontSize=14;l' +
    'eading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;justifyBr' +
    'eaks=1||<super>letters and jumps reportlab lines to Typography</su' +
    'per> '#10'h|1|letters an a of fox &lt;tag&gt;|fontSize=14;leading=' +
    '17;keepWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999||t' +
    'able document '#226#130#172'5 document to dog. an<a name="here"/>'#10 +
    'h|2|document||k19'#10'p|fontSize=10;leading=12.0||<super><u color=' +
    '"navy" width="0.1*F" offset="-0.2*f" kind="double" gap="1">Typogra' +
    'phy over page no'#194#160'break</u> hy'#194#173'phen'#194#173'atio' +
    'n</super> na'#195#175've no'#194#160'break over&alpha;&nbsp;&#65;&' +
    '#x42;&nosuch; table lines to fox paragraph an un'#194#173'be'#194#173 +
    'liev'#194#173'able '#226#130#172'5 no'#194#160'break un'#194#173'b' +
    'e'#194#173'liev'#194#173'able 3.14 &lt;tag&gt; document reportlab ' +
    'no'#194#160'break '#10'h|1|na'#195#175've internationalisation let' +
    'ters &lt;tag&gt; is Typography||'#10'p|fontSize=15;leading=18.0;le' +
    'ftIndent=25;underlineColor=red;strikeColor=red||<i><a href="mailto' +
    ':a@example.com" color="navy">and hy'#194#173'phen'#194#173'ation 3' +
    '.14 na'#195#175've is Typography fox</a> un'#194#173'be'#194#173'l' +
    'iev'#194#173'able</i>'#10'h|1|hy'#194#173'phen'#194#173'ation lett' +
    'ers words dog. brown over||'#10'p|fontSize=12;leading=14.399999999' +
    '999999;alignment=left||<para align="right" fg="blue" size="9" lind' +
    'ent="+5"><font face="Symbol">an table page</font> <font color="blu' +
    'e" size="14">jumps table</font> internationalisation &amp; splitti' +
    'ng internationalisation of to Typography <nobr>reportlab it letter' +
    's letters words hy'#194#173'phen'#194#173'ation</nobr> <font color' +
    '="red" size="7">of 3.14</font> </para>'#10'h|2|is hy'#194#173'phen' +
    #194#173'ation over 3.14 lines of|fontSize=14;leading=17;keepWithNe' +
    'xt=1|'#10'p|fontSize=10;leading=12.0||paragraph na'#195#175've &am' +
    'p; splitting &amp; paragraph internationalisation '#10'h|2|fox &lt' +
    ';tag&gt; &lt;tag&gt; no'#194#160'break in na'#195#175've|fontSize=' +
    '14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0||<b>&' +
    'amp; document 3.14 splitting the 3.14 letters na'#195#175've</b> '#10 +
    'h|0|justification,||'#10'p|fontSize=10;leading=12.0;fontName=Helve' +
    'tica-Bold||splitting page justification, paragraph<onDraw name="do' +
    't" label="ab"/><span backColor="#336699">table in hy'#194#173'phen' +
    #194#173'ation lazy</span> of in &amp; paper and<b>lines na'#195#175 +
    've &amp; an lines</b><u color="blue" width="0.1*F" offset="-0.2*f"' +
    ' kind="double" gap="1">a over '#226#130#172'5 reportlab un'#194#173 +
    'be'#194#173'liev'#194#173'able Typography a</u> '#10'h|0|internati' +
    'onalisation justification, brown 3.14 &lt;tag&gt; &lt;tag&gt;||k25' +
    #10'p|fontSize=12;leading=14.399999999999999;fontName=Courier||in o' +
    'ver letters'#10'h|2|internationalisation na'#195#175've 3.14 Typog' +
    'raphy is no'#194#160'break|fontSize=14;leading=17;keepWithNext=1|k' +
    '26'#10'p|fontSize=12;leading=14.399999999999999;textColor=green;li' +
    'nkUnderline=1||abcdefghijabcdefghijabcdefghijabcdefghijabcdefghija' +
    'bcdefghijabcdefghijabcdefghijabcdefghij reportlab reportlab to jus' +
    'tification, justification, fox &amp; fox to justification, lazy a ' +
    'paper caf'#195#169' paper brown na'#195#175've a dog. document'#10 +
    'h|3|no'#194#160'break splitting paper brown no'#194#160'break is||' +
    'k27'#10'p|fontSize=8;leading=9.6;allowWidows=0||<font color="green' +
    '" size="0.2in">of table caf'#195#169' of</font> <font color="#3366' +
    '99" size="-2">fox Quick Quick hy'#194#173'phen'#194#173'ation inte' +
    'rnationalisation paragraph</font> <i>&amp; page</i> <nobr>paper un' +
    #194#173'be'#194#173'liev'#194#173'able document un'#194#173'be'#194 +
    #173'liev'#194#173'able fox reportlab</nobr> jumps in and it caf'#195 +
    #169' paper<img src="pygold.png" width="20" height="15" valign="3"/' +
    '> ';
    Sum: '167af053a1a7dc2245a03b0e5c84d792'),
    (Name: 'toc9'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12.0;bor' +
    'derColor=red;borderWidth=1;borderRadius=3'#10'h|2|brown brown hy'#194 +
    #173'phen'#194#173'ation internationalisation letters in||k0'#10'p|' +
    'fontSize=10;leading=12.0;spaceAfter=9||justification, reportlab ca' +
    'f'#195#169' Typography letters of Typography no'#194#160'break dog' +
    '. an 3.14 it &amp; lines paper is words caf'#195#169' abcdefghijab' +
    'cdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghij table 3.14'#10'h|3|no'#194#160'break||'#10'p|fontSize' +
    '=12;leading=14.399999999999999;fontName=Times-Roman||<para align="' +
    'right" fg="blue" size="9" lindent="+5">Typography over caf'#195#169 +
    '</para>'#10'h|0|justification, of|fontSize=14;leading=17;keepWithN' +
    'ext=1|'#10'p|fontSize=15;leading=18.0||<b>is over it an brown pape' +
    'r</b> '#10'h|1|internationalisation Typography|fontSize=14;leading' +
    '=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;alignment=left;' +
    'spaceBefore=5;justifyBreaks=1||dog. words over 3.14 &amp; internat' +
    'ionalisation na'#195#175've and over page internationalisation an ' +
    '&lt;tag&gt; it hy'#194#173'phen'#194#173'ation it an &amp; fox bro' +
    'wn'#10'h|0|a||k4'#10'p|fontSize=10;leading=12.0;borderColor=red;bo' +
    'rderWidth=1;borderRadius=3;allowWidows=0||<strong><em>dog. an Typo' +
    'graphy na'#195#175've &lt;tag&gt; paper lazy it</em></strong> <nob' +
    'r>a page</nobr> <b>&lt;tag&gt; &amp;</b> caf'#195#169' over lazy<o' +
    'nDraw name="dot" label="ab"/>and is in it<seq/> splitting Quick is' +
    ' reportlab jumps words fox dog. '#10'h|3|to words|fontSize=14;lead' +
    'ing=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;spaceBefore=' +
    '12||<bullet color="red" indent="3">a<b>b</b></bullet>table words c' +
    'af'#195#169' page na'#195#175've<img src="pygold.png" width="20" h' +
    'eight="15" valign="middle"/> no'#194#160'break<span backColor="gre' +
    'en">lines</span> letters hy'#194#173'phen'#194#173'ation letters d' +
    'ocument it is internationalisation<b>na'#195#175've table</b> <fon' +
    't face="times">it Typography page un'#194#173'be'#194#173'liev'#194 +
    #173'able an and</font> '#10'h|3|in &amp; na'#195#175've an 3.14 ju' +
    'stification,||'#10'p|fontSize=8;leading=9.6;alignment=justify||int' +
    'ernationalisation jumps the &amp; brown paragraph over hy'#194#173 +
    'phen'#194#173'ation it fox document caf'#195#169' paper un'#194#173 +
    'be'#194#173'liev'#194#173'able table WWWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWW to letters Quick page over'#10'h|1|document to 3.14 it report' +
    'lab letters||'#10'p|fontSize=15;leading=18.0;fontName=Helvetica-Bo' +
    'ld;spaceBefore=5||jumps<unichar name="greek small letter alpha"/> ' +
    'no'#194#160'break 3.14 '#226#130#172'5 fox justification, table pa' +
    'per na'#195#175've<unichar code="0x20ac"/> a dog.<greek>abc</greek' +
    '> <i><i>splitting page</i> '#226#130#172'5</i> 3.14 Typography of ' +
    'letters Quick Typography <sub rise="3" size="70%">document to</sub' +
    '> '#10'h|2|paragraph is to in it paper|fontSize=14;leading=17;keep' +
    'WithNext=1|k8'#10'p|fontSize=10;leading=12.0;spaceBefore=5;linkUnd' +
    'erline=1||a '#226#130#172'5 a '#10'h|0|is lines|fontSize=14;leadin' +
    'g=17;keepWithNext=1|'#10'p|fontSize=8;leading=9.6||page words spli' +
    'tting table words Typography jumps letters<u color="#336699" width' +
    '="0.1*F" offset="-0.2*f" kind="double" gap="1"><i>splitting paper ' +
    'un'#194#173'be'#194#173'liev'#194#173'able reportlab Typography</i' +
    '> in</u> <b>caf'#195#169' 3.14 jumps</b> paper dog. caf'#195#169' ' +
    'Quick '#10'h|2|jumps words paper na'#195#175've in &lt;tag&gt;||k1' +
    '0'#10'p|fontSize=8;leading=9.6;alignment=justify;fontName=Helvetic' +
    'a;backColor=blue||<b>caf'#195#169' page and</b> <b>table reportlab' +
    ' jumps reportlab Typography hy'#194#173'phen'#194#173'ation un'#194 +
    #173'be'#194#173'liev'#194#173'able 3.14</b> <sub rise="3" size="70' +
    '%">3.14 lazy '#226#130#172'5 the dog. reportlab splitting</sub> <u' +
    '>the fox na'#195#175've</u>'#10'h|2|Typography to &lt;tag&gt; un'#194 +
    #173'be'#194#173'liev'#194#173'able a splitting|fontSize=14;leading' +
    '=17;keepWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;a' +
    'lignment=right||reportlab words caf'#195#169' paper paragraph para' +
    'graph na'#195#175've hy'#194#173'phen'#194#173'ation over Quick re' +
    'portlab in an reportlab paper justification, table splitting 3.14 ' +
    'hy'#194#173'phen'#194#173'ation'#10'h|2|document|fontSize=14;leadi' +
    'ng=17;keepWithNext=1|k12'#10'p|fontSize=12;leading=14.399999999999' +
    '999;spaceAfter=6||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW 3.14 3.14 just' +
    'ification,'#10'h|2|&lt;tag&gt; in|fontSize=14;leading=17;keepWithN' +
    'ext=1|k13'#10'p|fontSize=15;leading=18.0||Typography dog. WWWWWWWW' +
    'WWWWWWWWWWWWWWWWWWWWWWWWW no'#194#160'break'#10'h|1|lines||k14'#10 +
    'p|fontSize=10;leading=12.0||an dog. reportlab paper '#10'h|1|jumps' +
    '|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;leading=9' +
    '.6||<strong><em>justification, reportlab lazy it &amp; letters of ' +
    'to</em></strong><i>caf'#195#169' splitting page &amp; letters fox ' +
    'splitting</i> <link href="#here" underline="1" ucolor="red"><link ' +
    'href="#here" underline="1" ucolor="blue">Typography a lazy justifi' +
    'cation, un'#194#173'be'#194#173'liev'#194#173'able</link> jumps</l' +
    'ink> '#10'h|0|hy'#194#173'phen'#194#173'ation jumps|fontSize=14;le' +
    'ading=17;keepWithNext=1|k16'#10'p|fontSize=10;leading=12.0||<a hre' +
    'f="document:here" color="rgb(10,200,30)"><i>no'#194#160'break dog.' +
    ' hy'#194#173'phen'#194#173'ation table &lt;tag&gt; in</i> justific' +
    'ation,</a> <i>letters caf'#195#169' un'#194#173'be'#194#173'liev'#194 +
    #173'able</i> <u>dog. over in the caf'#195#169'</u> <strike>to</str' +
    'ike>no'#194#160'break Typography 3.14 &lt;tag&gt; letters and page' +
    ' it '#10'h|3|letters|fontSize=14;leading=17;keepWithNext=1|'#10'p|' +
    'fontSize=10;leading=12.0;firstLineIndent=12||table 3.14 caf'#195#169 +
    ' reportlab Quick fox justification, a and the and &lt;tag&gt; page' +
    ' reportlab un'#194#173'be'#194#173'liev'#194#173'able justificatio' +
    'n, an it fox of'#10'h|3|letters lazy document no'#194#160'break th' +
    'e to||k18'#10'p|fontSize=10;leading=12.0;justifyBreaks=1||of<img s' +
    'rc="pygold.png"/> hy'#194#173'phen'#194#173'ation fox hy'#194#173'p' +
    'hen'#194#173'ation hy'#194#173'phen'#194#173'ation the table 3.14 ' +
    'Quick<img src="pygold.png" width="10%" height="50%"/> '#10'h|0|rep' +
    'ortlab an||k19'#10'p|fontSize=10;leading=12.0;bulletIndent=4;bulle' +
    'tAnchor=numeric;leftIndent=20|'#226#128#162'|of words 3.14 &amp; o' +
    'ver'#10'h|1|table||k20'#10'p|fontSize=12;leading=14.39999999999999' +
    '9||<a href="https://example.com/a" color="navy">letters document i' +
    'n brown fox brown</a>'#10'h|0|in letters|fontSize=14;leading=17;ke' +
    'epWithNext=1|k21'#10'p|fontSize=10;leading=12.0||<para align="righ' +
    't" fg="blue" size="9" lindent="+5"><super><font face="Helvetica-Bo' +
    'ld">lines over it</font> letters</super> dog. dog. document jumps ' +
    'over <a href="#here" color="rgb(10,200,30)">un'#194#173'be'#194#173 +
    'liev'#194#173'able caf'#195#169' document a a it over</a> <link hr' +
    'ef="#here" underline="1" ucolor="#336699"><i>the &lt;tag&gt; Quick' +
    ' splitting in paragraph</i> hy'#194#173'phen'#194#173'ation</link>' +
    ' </para>'#10'h|0|reportlab||'#10'p|fontSize=10;leading=12.0;bullet' +
    'Indent=4;bulletAnchor=numeric;leftIndent=20|-|fox over document la' +
    'zy is '#10'h|3|na'#195#175've|fontSize=14;leading=17;keepWithNext=' +
    '1|'#10'p|fontSize=8;leading=9.6||dog. internationalisation the xxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx internat' +
    'ionalisation a justification, brown in &amp; splitting a paragraph' +
    ' a &amp; is internationalisation &amp; document Typography Quick';
    Sum: '7aa06c535b3c3d40871f116d55d283e0'),
    (Name: 'toc10'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12'#10'p' +
    'b|'#10'h|2|caf'#195#169'||k0'#10'p|fontSize=12;leading=14.39999999' +
    '9999999||paragraph abcdefghijabcdefghijabcdefghijabcdefghijabcdefg' +
    'hijabcdefghijabcdefghijabcdefghijabcdefghij dog. Typography'#10'h|' +
    '1|lazy|fontSize=14;leading=17;keepWithNext=1|k1'#10'p|fontSize=8;l' +
    'eading=9.6;alignment=center;bulletIndent=0;bulletAnchor=middle;lef' +
    'tIndent=20|'#226#128#162'|internationalisation letters 3.14 &lt;ta' +
    'g&gt; '#226#130#172'5 fox table an hy'#194#173'phen'#194#173'ation' +
    ' brown &amp; page to it the lazy words over words WWWWWWWWWWWWWWWW' +
    'WWWWWWWWWWWWWWWWW internationalisation'#10'h|0|no'#194#160'break r' +
    'eportlab internationalisation dog. in splitting||'#10'p|fontSize=1' +
    '5;leading=18.0;spaceBefore=5;underlineColor=#336699;strikeColor=re' +
    'd||<u color="red" width="0.1*F" offset="-0.2*f" kind="double" gap=' +
    '"1"><span backColor="rgb(10,200,30)">splitting and splitting is na' +
    #195#175've &lt;tag&gt; Quick page</span> Typography</u> '#10'h|1|i' +
    'n|fontSize=14;leading=17;keepWithNext=1|k3'#10'p|fontSize=10;leadi' +
    'ng=12.0||<nobr>table un'#194#173'be'#194#173'liev'#194#173'able</n' +
    'obr> <span backColor="green">&amp; dog. lines to in fox paper</spa' +
    'n> <sub rise="3" size="70%"><super>hy'#194#173'phen'#194#173'ation' +
    ' internationalisation hy'#194#173'phen'#194#173'ation lazy na'#195 +
    #175've is</super> is</sub> <super>paragraph</super><font face="Hel' +
    'vetica-Bold"><font color="red" size="0.2in">letters</font> Typogra' +
    'phy</font> <u color="#336699" width="0.1*F" offset="-0.2*f" kind="' +
    'double" gap="1">na'#195#175've it</u> <b>a</b> '#10'h|1|no'#194#160 +
    'break over no'#194#160'break in na'#195#175've Quick|fontSize=14;l' +
    'eading=17;keepWithNext=1|k4'#10'p|fontSize=12;leading=14.399999999' +
    '999999;alignment=justify;bulletIndent=4;bulletAnchor=numeric;leftI' +
    'ndent=20|12.5|Quick<unichar code="0x20ac"/> splitting paper words ' +
    '3.14 internationalisation to it to justification, and splitting th' +
    'e words Typographylines lines paragraph over of dog. is jumps the ' +
    'over of'#10'h|1|&lt;tag&gt;||k5'#10'p|fontSize=10;leading=12.0;lef' +
    'tIndent=10||na'#195#175've Typography the'#10'h|1|letters paragrap' +
    'h is &lt;tag&gt; 3.14 3.14|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=15;leading=18.0||<link href="#here" underline="1" ucolo' +
    'r="blue">lines '#226#130#172'5 an over of</link><link href="#here"' +
    ' underline="1" ucolor="green">an dog.</link><span backColor="navy"' +
    '><font color="red" size="0.2in">Quick of un'#194#173'be'#194#173'l' +
    'iev'#194#173'able lines fox</font> splitting</span><sub rise="3" s' +
    'ize="70%"><font color="#336699" size="-2">table</font> an</sub> <s' +
    'trong><em><strike>in</strike> na'#195#175've</em></strong> un'#194 +
    #173'be'#194#173'liev'#194#173'able over letters justification, is ' +
    'lazy lines 3.14 Quick &lt;tag&gt; '#10'h|2|jumps no'#194#160'break' +
    ' lazy no'#194#160'break a dog.|fontSize=14;leading=17;keepWithNext' +
    '=1|'#10'p|fontSize=8;leading=9.6;rightIndent=10;endDots= .;bulletI' +
    'ndent=4;bulletAnchor=end;leftIndent=20|12.5|brownto Typography wor' +
    'ds an letters brown<font color="rgb(10,200,30)" size="14">document' +
    ' hy'#194#173'phen'#194#173'ation</font> <u><i>reportlab</i> fox</u' +
    '> <a href="pdf:other.pdf" color="navy">is un'#194#173'be'#194#173'l' +
    'iev'#194#173'able</a> <b><b>in</b> lazy</b>lazy<sub rise="3" size=' +
    '"70%">'#226#130#172'5</sub> <b><i>&lt;tag&gt; &lt;tag&gt; hy'#194#173 +
    'phen'#194#173'ation in dog. na'#195#175've</i> over</b> '#10'h|0|T' +
    'ypography over it and internationalisation paragraph||k8'#10'p|fon' +
    'tSize=12;leading=14.399999999999999||un'#194#173'be'#194#173'liev'#194 +
    #173'able to of table'#10'h|0|'#226#130#172'5|fontSize=14;leading=1' +
    '7;keepWithNext=1|k9'#10'p|fontSize=10;leading=12.0;bulletIndent=4;' +
    'bulletAnchor=middle;leftIndent=20|'#226#128#162'|justification, fo' +
    'x caf'#195#169#10'h|1|reportlab 3.14|fontSize=14;leading=17;keepWi' +
    'thNext=1|k10'#10'p|fontSize=12;leading=14.399999999999999||reportl' +
    'ab Quick is abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghij'#10'h|1|jumps '#226#130#172'5' +
    ' is Quick &lt;tag&gt; Quick||'#10'p|fontSize=8;leading=9.6;spaceAf' +
    'ter=9||reportlab lines a'#10'h|0|and Quick||'#10'p|fontSize=12;lea' +
    'ding=14.399999999999999;fontName=Helvetica;underlineColor=rgb(10,2' +
    '00,30);strikeColor=red||paragraph Quick an 3.14words Typography Qu' +
    'ick is and words hy'#194#173'phen'#194#173'ation lines 3.14 Typogr' +
    'aphy the caf'#195#169' it fox '#226#130#172'5 it brown hy'#194#173 +
    'phen'#194#173'ation justification, is page '#226#130#172'5 the '#10 +
    'h|2|and caf'#195#169'||'#10'p|fontSize=8;leading=9.6||an letters p' +
    'age page justification, the words <font face="times">'#226#130#172 +
    '5</font> <u><strong><em>reportlab un'#194#173'be'#194#173'liev'#194 +
    #173'able reportlab over to</em></strong> a</u> no'#194#160'break t' +
    'o an internationalisation in an and<img src="pygold.png" width="10' +
    '%" height="50%"/> '#10'h|2|an internationalisation na'#195#175've ' +
    'table and in|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize' +
    '=10;leading=12.0;leftIndent=25;spaceAfter=9||3.14 page jumps docum' +
    'ent lines<br/> '#10'h|2|dog. over||k15'#10'p|fontSize=15;leading=1' +
    '8.0;bulletIndent=4;bulletAnchor=middle;leftIndent=20|'#226#128#162 +
    '|an of lines'#10'h|1|the un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e paper hy'#194#173'phen'#194#173'ation jumps page||'#10'p|fontSiz' +
    'e=10;leading=12.0;fontName=Courier||<span backColor="rgb(10,200,30' +
    ')">reportlab it un'#194#173'be'#194#173'liev'#194#173'able &amp; l' +
    'etters the hy'#194#173'phen'#194#173'ation</span> over '#226#130#172 +
    '5 justification, splitting in lines<unichar code="0x20ac"/> <u col' +
    'or="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1">l' +
    'azy &amp; document</u> of internationalisation internationalisatio' +
    'n un'#194#173'be'#194#173'liev'#194#173'able internationalisation<' +
    'unichar code="0x20ac"/> '#10'h|1|paper|fontSize=14;leading=17;keep' +
    'WithNext=1|k17'#10'p|fontSize=12;leading=14.399999999999999;bullet' +
    'Indent=4;bulletAnchor=middle;leftIndent=20|-|letters justification' +
    ', hy'#194#173'phen'#194#173'ation'#10'h|2|letters table||k18'#10'p' +
    '|fontSize=12;leading=14.399999999999999||Typography '#226#130#172'5' +
    ' and';
    Sum: 'f9283a638137c9ef82ab5f55889d969e'),
    (Name: 'toc11'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1|1|fontSize=10;leading=12'#10'p' +
    'b|'#10'h|0|lines an||'#10'p|fontSize=15;leading=18.0;alignment=jus' +
    'tify;spaceAfter=9||words it na'#195#175've reportlab un'#194#173'b' +
    'e'#194#173'liev'#194#173'able words to paragraph dog. is paper doc' +
    'ument jumps internationalisation a Quick dog. internationalisation' +
    ' splitting words'#10'h|0|Quick na'#195#175've un'#194#173'be'#194#173 +
    'liev'#194#173'able and brown 3.14|fontSize=14;leading=17;keepWithN' +
    'ext=1|k1'#10'p|fontSize=12;leading=14.399999999999999||<para align' +
    '="right" fg="blue" size="9" lindent="+5">in page justification, pa' +
    'ge page a na'#195#175've an over over dog. an caf'#195#169' dog. a' +
    'n a is paragraph caf'#195#169' internationalisation</para>'#10'h|1' +
    '|to words splitting paper splitting brown||k2'#10'p|fontSize=10;le' +
    'ading=12.0;endDots=.||Typography hy'#194#173'phen'#194#173'ation h' +
    'y'#194#173'phen'#194#173'ation the 3.14 jumps a words'#10'h|1|line' +
    's|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading' +
    '=12.0||table Typography of caf'#195#169' caf'#195#169' 3.14<img sr' +
    'c="pygold.png" width="10%" height="50%"/> paper an and splitting r' +
    'eportlab paper<font color="navy" size="-2"><font color="green" siz' +
    'e="14">to splitting in the</font> is</font> '#226#130#172'5 words ' +
    'page the document '#226#130#172'5 is hy'#194#173'phen'#194#173'ati' +
    'on justification, '#10'h|0|Typography letters splitting Typography' +
    ' paper is|fontSize=14;leading=17;keepWithNext=1|k4'#10'p|fontSize=' +
    '8;leading=9.6;alignment=center;rightIndent=10||reportlab dog. pape' +
    'r an fox 3.14 internationalisation justification, <font face="Helv' +
    'etica-Bold">of internationalisation letters letters table letters ' +
    'words jumps</font> <sub rise="3" size="70%">brown fox</sub> <nobr>' +
    'over letters and caf'#195#169' splitting</nobr> '#10'h|2|the fox|f' +
    'ontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;leading=9.6' +
    ';backColor=red||<u>brown table document</u> '#10'h|1|letters inter' +
    'nationalisation of over table document|fontSize=14;leading=17;keep' +
    'WithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;alignment' +
    '=right||<font face="Courier">justification, document</font><u>lett' +
    'ers and dog. caf'#195#169' hy'#194#173'phen'#194#173'ation un'#194 +
    #173'be'#194#173'liev'#194#173'able</u> <link href="#here" underlin' +
    'e="1" ucolor="#336699"><strong><em>&lt;tag&gt; and '#226#130#172'5' +
    ' justification, lines</em></strong> a</link> fox un'#194#173'be'#194 +
    #173'liev'#194#173'able fox fox splitting of justification, words r' +
    'eportlab na'#195#175've&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'h|3|d' +
    'ocument &lt;tag&gt; words is paragraph is||k7'#10'p|fontSize=10;le' +
    'ading=12.0;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|xxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx letters just' +
    'ification, brown'#10'h|2|the|fontSize=14;leading=17;keepWithNext=1' +
    '|'#10'p|fontSize=10;leading=12.0||words Quick '#226#130#172'5 &amp' +
    '; over in letters it '#10'h|1|is is||'#10'p|fontSize=15;leading=18' +
    '.0;autoLeading=off||Typography a is document paper justification, ' +
    'brown in na'#195#175've dog. hy'#194#173'phen'#194#173'ation is 3.' +
    '14 Quick table brown to to words the abcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij'#10'h' +
    '|0|it Typography paper jumps over splitting|fontSize=14;leading=17' +
    ';keepWithNext=1|k10'#10'p|fontSize=10;leading=12.0||<super><i>spli' +
    'tting document jumps lines the jumps in</i> paper</super> reportla' +
    'b dog. justification, hy'#194#173'phen'#194#173'ation in<seq id="x' +
    '"/> <b>paper an justification, Typography &amp;</b> <nobr>Quick li' +
    'nes 3.14 &lt;tag&gt;</nobr> '#10'h|1|an and document table it inte' +
    'rnationalisation|fontSize=14;leading=17;keepWithNext=1|k11'#10'p|f' +
    'ontSize=15;leading=18.0;bulletIndent=4;bulletAnchor=start;leftInde' +
    'nt=20|'#226#128#162'|paragraph lines dog. letters no'#194#160'brea' +
    'k of 3.14 paper it&alpha;&nbsp;&#65;&#x42;&nosuch; <strike>paragra' +
    'ph lazy jumps is the</strike>letters is <strike><font face="Courie' +
    'r">Typography</font> un'#194#173'be'#194#173'liev'#194#173'able</s' +
    'trike>Quick lines caf'#195#169' Quick page reportlab '#10'h|1|line' +
    's splitting no'#194#160'break 3.14 splitting 3.14||'#10'p|fontSize' +
    '=10;leading=12.0;leftIndent=10||<sub rise="3" size="70%"><u>brown ' +
    'dog. caf'#195#169' splitting table</u> it</sub> '#10'h|0|reportlab' +
    ' document||'#10'p|fontSize=10;leading=12.0||xxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx hy'#194#173'phen'#194#173'a' +
    'tion and words'#10'h|1|lines|fontSize=14;leading=17;keepWithNext=1' +
    '|k14'#10'p|fontSize=12;leading=14.399999999999999;textColor=blue;b' +
    'ulletIndent=0;bulletAnchor=numeric;leftIndent=20|-|browna and Typo' +
    'graphy page &lt;tag&gt; words dog. page is no'#194#160'break a it ' +
    'an a &amp; table<sub rise="3" size="70%"><strong><em>international' +
    'isation the na'#195#175've table un'#194#173'be'#194#173'liev'#194 +
    #173'able</em></strong> and</sub>'#10'h|3|a|fontSize=14;leading=17;' +
    'keepWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;right' +
    'Indent=15||words caf'#195#169' a paper<u color="blue" width="0.1*F' +
    '" offset="-0.2*f" kind="double" gap="1">caf'#195#169' is</u>lines ' +
    'to Quick jumps <font face="times"><strike>words brown an dog. just' +
    'ification, na'#195#175've fox Typography</strike> &amp;</font> laz' +
    'y<onDraw name="dot" label="ab"/>hy'#194#173'phen'#194#173'ation to' +
    ' &amp; hy'#194#173'phen'#194#173'ation splitting<onDraw name="dot"' +
    ' label="ab"/>'#10'h|2|3.14|fontSize=14;leading=17;keepWithNext=1|k' +
    '16'#10'p|fontSize=12;leading=14.399999999999999;firstLineIndent=-8' +
    ';spaceAfter=9;underlineOffset=-1||<para align="right" fg="blue" si' +
    'ze="9" lindent="+5">reportlab in Quick WWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWWW</para>'#10'h|0|and lines lazy words is the|fontSize=14;lead' +
    'ing=17;keepWithNext=1|k17'#10'p|fontSize=15;leading=18.0;alignment' +
    '=center||<span backColor="#336699">hy'#194#173'phen'#194#173'ation' +
    ' the '#226#130#172'5 &amp; over page dog.</span>'#10'h|0|&lt;tag&g' +
    't; the lazy is an caf'#195#169'||k18'#10'p|fontSize=8;leading=9.6;' +
    'alignment=justify||Typography words page dog. and no'#194#160'brea' +
    'k un'#194#173'be'#194#173'liev'#194#173'able in Typography &lt;tag' +
    '&gt; to and reportlab an 3.14 to '#226#130#172'5 and na'#195#175'v' +
    'e na'#195#175've'#10'h|2|dog. an internationalisation the un'#194#173 +
    'be'#194#173'liev'#194#173'able no'#194#160'break||k19'#10'p|fontSi' +
    'ze=10;leading=12.0||<u color="blue" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1"><font color="blue" size="-2">letters of tabl' +
    'e table lines justification,</font> reportlab</u> wordspaper it fo' +
    'x words<img src="pygold.png" width="10%" height="50%"/> <u>un'#194 +
    #173'be'#194#173'liev'#194#173'able</u> no'#194#160'break an Quick ' +
    'in<greek>abc</greek> <strong><em>letters and is hy'#194#173'phen'#194 +
    #173'ation no'#194#160'break Typography Typography</em></strong>'#10 +
    'h|2|and the||k20'#10'p|fontSize=12;leading=14.399999999999999||int' +
    'ernationalisation dog. table paper dog. of words no'#194#160'break' +
    ' '#226#130#172'5 an caf'#195#169' lazy 3.14 table of caf'#195#169' ' +
    'na'#195#175've internationalisation page justification,'#10'h|2|an' +
    '||'#10'p|fontSize=10;leading=12.0;firstLineIndent=-8;bulletIndent=' +
    '0;bulletAnchor=middle;leftIndent=20|-|WWWWWWWWWWWWWWWWWWWWWWWWWWWW' +
    'WWWWW justification, reportlab 3.14'#10'h|3|reportlab||k22'#10'p|f' +
    'ontSize=10;leading=12.0;leftIndent=10||<strike><u>na'#195#175've u' +
    'n'#194#173'be'#194#173'liev'#194#173'able lines Typography lines</' +
    'u> internationalisation</strike>'#10'h|2|of||'#10'p|fontSize=8;lea' +
    'ding=9.6;firstLineIndent=-8||reportlab document internationalisati' +
    'on fox and letters<unichar code="0x20ac"/> is un'#194#173'be'#194#173 +
    'liev'#194#173'able an caf'#195#169' splitting &lt;tag&gt; an jumps' +
    ' <i>lazy paragraph is na'#195#175've table</i> jumps '#10'h|2|line' +
    's|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading' +
    '=12.0||document an paper dog. the lazy reportlab of reportlab is b' +
    'rown Quick paper to splitting paragraph and &lt;tag&gt; an hy'#194 +
    #173'phen'#194#173'ation'#10'h|1|un'#194#173'be'#194#173'liev'#194#173 +
    'able brown|fontSize=14;leading=17;keepWithNext=1|k25'#10'p|fontSiz' +
    'e=10;leading=12.0;firstLineIndent=-8||dog. &amp; internationalisat' +
    'ion hy'#194#173'phen'#194#173'ation dog. Quick dog.document lines ' +
    'an and<greek>abc</greek> <i>paragraph reportlab</i> letters na'#195 +
    #175've fox<img src="pygold.png"/> in lines <font face="Helvetica-B' +
    'old">words over words in no'#194#160'break fox</font>'#10'h|2|para' +
    'graph paragraph Typography an Quick 3.14||'#10'p|fontSize=8;leadin' +
    'g=9.6||<nobr>hy'#194#173'phen'#194#173'ation a document dog. dog.<' +
    '/nobr>';
    Sum: '1183fdb2595ca0d585dc952f5914d4b3'),
    (Name: 'toc12'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|1|1|fontSize=15;leading=18.0;ali' +
    'gnment=justify;textColor=navy'#10'pb|'#10'h|1|paragraph||k0'#10'p|' +
    'fontSize=10;leading=12.0;fontName=Helvetica||jumps '#226#130#172'5' +
    ' fox table paragraph lazy '#10'h|3|jumps justification,|fontSize=1' +
    '4;leading=17;keepWithNext=1|k1'#10'p|fontSize=15;leading=18.0||an ' +
    'lazy '#226#130#172'5 it the <nobr><i>words to caf'#195#169'</i> is' +
    '</nobr> it internationalisationthe un'#194#173'be'#194#173'liev'#194 +
    #173'able Quick is<seq id="x"/><b>jumps dog. table and 3.14</b> doc' +
    'ument un'#194#173'be'#194#173'liev'#194#173'able un'#194#173'be'#194 +
    #173'liev'#194#173'able un'#194#173'be'#194#173'liev'#194#173'able ' +
    'Quick brown caf'#195#169' splitting '#10'h|0|words|fontSize=14;lea' +
    'ding=17;keepWithNext=1|'#10'p|fontSize=15;leading=18.0;allowWidows' +
    '=0;underlineWidth=0.05*F||<b>na'#195#175've jumps reportlab Quick<' +
    '/b><link href="#here" underline="1" ucolor="navy">a hy'#194#173'ph' +
    'en'#194#173'ation words page un'#194#173'be'#194#173'liev'#194#173 +
    'able caf'#195#169' letters lazy</link> <strike>lines table paragra' +
    'ph over na'#195#175've an an is</strike>'#10'h|2|fox|fontSize=14;l' +
    'eading=17;keepWithNext=1|'#10'p|fontSize=15;leading=18.0;underline' +
    'Width=2||splitting in a reportlab fox na'#195#175've '#226#130#172 +
    '5<br/> 3.14 and it dog. it Quick jumps un'#194#173'be'#194#173'lie' +
    'v'#194#173'able <u>lines hy'#194#173'phen'#194#173'ation un'#194#173 +
    'be'#194#173'liev'#194#173'able paragraph</u> <link href="#here" un' +
    'derline="1" ucolor="green">a in no'#194#160'break hy'#194#173'phen' +
    #194#173'ation jumps &lt;tag&gt; jumps</link> '#10'h|2|brown of laz' +
    'y letters paper document|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=8;leading=9.6||page fox na'#195#175've caf'#195#169' &a' +
    'mp; Quick dog. paragraph document justification, lazy Quick page T' +
    'ypography page is &amp; Typography document a'#10'h|0|paper|fontSi' +
    'ze=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0;bu' +
    'lletIndent=0;bulletAnchor=middle;leftIndent=20|12.5|<a href="docum' +
    'ent:here" color="green">in justification, in internationalisation ' +
    'lines document</a>a Typography <link href="#here" underline="1" uc' +
    'olor="#336699">&lt;tag&gt; to the un'#194#173'be'#194#173'liev'#194 +
    #173'able jumps</link> and the paragraph Typography to words fox le' +
    'tters<seq/> '#10'h|3|an||k6'#10'p|fontSize=15;leading=18.0||a '#226 +
    #130#172'5 a'#10'h|2|dog. un'#194#173'be'#194#173'liev'#194#173'abl' +
    'e|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;leading=' +
    '9.6;alignment=left;spaceAfter=9||<bullet color="red" indent="3">a<' +
    'b>b</b></bullet>reportlab paragraph an table document of page it'#10 +
    'h|1|'#226#130#172'5|fontSize=14;leading=17;keepWithNext=1|'#10'p|f' +
    'ontSize=12;leading=14.399999999999999||'#226#130#172'5 fox &lt;tag' +
    '&gt;'#10'h|1|no'#194#160'break|fontSize=14;leading=17;keepWithNext' +
    '=1|k9'#10'p|fontSize=12;leading=14.399999999999999;allowWidows=0||' +
    'paragraph splitting na'#195#175've lazy paragraph &amp; paragraph ' +
    #226#130#172'5<unichar name="greek small letter alpha"/> '#10'h|0|t' +
    'able||'#10'p|fontSize=15;leading=18.0||<link href="#here" underlin' +
    'e="1" ucolor="green">un'#194#173'be'#194#173'liev'#194#173'able hy' +
    #194#173'phen'#194#173'ation</link> reportlab page brown is no'#194 +
    #160'break na'#195#175've &lt;tag&gt; paper paper paragraph paper j' +
    'ustification, splitting &lt;tag&gt; letters justification,a &amp; ' +
    'caf'#195#169' justification, page of '#226#130#172'5 '#10'h|0|lett' +
    'ers an||k11'#10'p|fontSize=8;leading=9.6||<b>internationalisation ' +
    'an</b> pagewords paragraph <u>over &lt;tag&gt; splitting internati' +
    'onalisation in in it</u> <nobr>of page in fox</nobr> <link href="#' +
    'here" underline="1" ucolor="blue">letters page and</link><i>&lt;ta' +
    'g&gt; fox jumps brown brown page &lt;tag&gt;</i> '#10'h|2|jumps wo' +
    'rds||k12'#10'p|fontSize=15;leading=18.0;spaceShrinkage=0.1||3.14 &' +
    'amp; jumps Quick 3.14 reportlab na'#195#175've table reportlab no'#194 +
    #160'break lines table it reportlab words abcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij ' +
    'justification, page justification, letters and'#10'h|1|brown fox||' +
    'k13'#10'p|fontSize=10;leading=12.0;firstLineIndent=-8||<link href=' +
    '"#here" underline="1" ucolor="rgb(10,200,30)"><i>hy'#194#173'phen'#194 +
    #173'ation Typography</i> the</link>splitting paper splitting is hy' +
    #194#173'phen'#194#173'ation paper words the splitting hy'#194#173'p' +
    'hen'#194#173'ation splitting un'#194#173'be'#194#173'liev'#194#173 +
    'able letters caf'#195#169' brown and to <span backColor="red"><nob' +
    'r>&amp;</nobr> table</span> '#10'h|2|a justification, paragraph li' +
    'nes words internationalisation|fontSize=14;leading=17;keepWithNext' +
    '=1|'#10'p|fontSize=10;leading=12.0;spaceBefore=5||Typography &amp;' +
    ' na'#195#175've words reportlab justification, 3.14 brown splittin' +
    'g un'#194#173'be'#194#173'liev'#194#173'able lines brown paper lin' +
    'es Typography in is hy'#194#173'phen'#194#173'ation 3.14 page'#10'h' +
    '|0|in over it Quick hy'#194#173'phen'#194#173'ation and||'#10'p|fo' +
    'ntSize=12;leading=14.399999999999999;alignment=justify;autoLeading' +
    '=max;backColor=green;spaceShrinkage=0;bulletIndent=4;bulletAnchor=' +
    'end;leftIndent=20|'#226#128#162'|the splitting caf'#195#169' paper' +
    ' paragraph na'#195#175've Typography paperthe words an caf'#195#169 +
    ' &lt;tag&gt; a lines<seq id="x"/> <strike>over</strike> 3.14 dog. ' +
    'no'#194#160'break 3.14'#10'h|2|lines|fontSize=14;leading=17;keepWi' +
    'thNext=1|'#10'p|fontSize=12;leading=14.399999999999999;fontName=He' +
    'lvetica;leftIndent=25||<super><strike>lazy &amp; '#226#130#172'5</' +
    'strike> Quick</super> '#10'h|2|na'#195#175've||k17'#10'p|fontSize=' +
    '10;leading=12.0;spaceAfter=9;bulletIndent=0;bulletAnchor=middle;le' +
    'ftIndent=20|12.5|a lines no'#194#160'break jumps a dog. page &amp;' +
    ' paragraph a letters brown caf'#195#169' <b>paragraph</b> caf'#195 +
    #169' it internationalisation internationalisation and hy'#194#173'p' +
    'hen'#194#173'ation '#10'h|0|hy'#194#173'phen'#194#173'ation hy'#194 +
    #173'phen'#194#173'ation||k18'#10'p|fontSize=8;leading=9.6||<u colo' +
    'r="#336699" width="0.1*F" offset="-0.2*f" kind="double" gap="1">ta' +
    'ble</u><nobr>words</nobr><strike><a href="#here" color="#336699">a' +
    'nd words 3.14 no'#194#160'break no'#194#160'break the</a> justific' +
    'ation,</strike>'#10'h|1|dog. words reportlab letters the internati' +
    'onalisation||'#10'p|fontSize=15;leading=18.0;textTransform=none;bu' +
    'lletIndent=4;bulletAnchor=middle;leftIndent=20|-|to an jumps jumps' +
    '<super>internationalisation &amp; of Quick &amp;</super> &amp; 3.1' +
    '4 paragraph page splitting &lt;tag&gt; hy'#194#173'phen'#194#173'a' +
    'tion is<seq/> fox 3.14 &amp; &lt;tag&gt; lazy splitting over split' +
    'ting '#10'h|3|words||k20'#10'p|fontSize=12;leading=14.399999999999' +
    '999;alignment=justify;allowWidows=0||un'#194#173'be'#194#173'liev'#194 +
    #173'able jumps fox page fox it document 3.14 lines dog. paragraph ' +
    'Quick an over splitting it splitting justification, no'#194#160'br' +
    'eak words'#10'h|0|Quick &lt;tag&gt; internationalisation &amp; and' +
    ' 3.14||'#10'p|fontSize=12;leading=14.399999999999999;alignment=jus' +
    'tify;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|' +
    '<link href="#here" underline="1" ucolor="#336699">Quick it the na'#195 +
    #175've table internationalisation over caf'#195#169'</link> caf'#195 +
    #169' lazy paper <i>caf'#195#169'</i> Typography the internationali' +
    'sation the an it &amp; is'#10'h|1|paper '#226#130#172'5 internatio' +
    'nalisation it internationalisation table||'#10'p|fontSize=10;leadi' +
    'ng=12.0;spaceBefore=5||caf'#195#169' an &lt;tag&gt;'#10'h|3|the Qu' +
    'ick letters an a internationalisation|fontSize=14;leading=17;keepW' +
    'ithNext=1|k23'#10'p|fontSize=10;leading=12.0;rightIndent=15||<bull' +
    'et color="red" indent="3">a<b>b</b></bullet>fox jumps Typography b' +
    'rown is caf'#195#169' internationalisation<br/>no'#194#160'break p' +
    'aper lines in to paragraph <link href="#here" underline="1" ucolor' +
    '="green"><strong><em>paper table '#226#130#172'5</em></strong> is<' +
    '/link> hy'#194#173'phen'#194#173'ation <sub rise="3" size="70%">br' +
    'own dog. &amp; &amp; '#226#130#172'5 page</sub> '#10'h|1|and inter' +
    'nationalisation||'#10'p|fontSize=10;leading=12.0||lazy justificati' +
    'on, to the un'#194#173'be'#194#173'liev'#194#173'able letters dog.' +
    ' &amp; words hy'#194#173'phen'#194#173'ation the table &amp; and i' +
    'nternationalisation in and abcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij na'#195#175've' +
    ' 3.14 and'#10'h|1|&amp; in lines table brown is||k25'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999;rightIndent=10||<link href="#here"' +
    ' underline="1" ucolor="green">dog. words lines 3.14 '#226#130#172'5' +
    ' &lt;tag&gt;</link> to justification, <nobr><u>letters na'#195#175 +
    've lazy</u> Typography</nobr> 3.14 lazy a Typography the na'#195#175 +
    've caf'#195#169' paper internationalisation &lt;tag&gt; brown<a na' +
    'me="here"/> '#10'h|3|paper letters|fontSize=14;leading=17;keepWith' +
    'Next=1|'#10'p|fontSize=10;leading=12.0;strikeWidth=1;strikeOffset=' +
    '2;strikeGap=2||internationalisation reportlab hy'#194#173'phen'#194 +
    #173'ation in jumps of lazy internationalisation an paper caf'#195#169 +
    ' and over internationalisation it table jumps brown page &amp;'#10 +
    'h|0|fox the '#226#130#172'5 dog. words over|fontSize=14;leading=17' +
    ';keepWithNext=1|k27'#10'p|fontSize=10;leading=12.0;firstLineIndent' +
    '=12||table fox &amp;';
    Sum: 'd16e30286c9426cfd70efbe431b9d1a7'),
    (Name: 'toc13'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1|1|fontSize=8;leading=9.6'#10'p' +
    'b|'#10'h|1|Quick hy'#194#173'phen'#194#173'ation 3.14 paper an a||' +
    'k0'#10'p|fontSize=12;leading=14.399999999999999;fontName=Helvetica' +
    '-Bold||document<br/> <u color="red" width="0.1*F" offset="-0.2*f" ' +
    'kind="double" gap="1">paper</u> letters paper and &amp; Quick Quic' +
    'k is '#10'h|1|the|fontSize=14;leading=17;keepWithNext=1|k1'#10'p|f' +
    'ontSize=15;leading=18.0;alignment=justify;textColor=red;allowOrpha' +
    'ns=1||&amp; lazy justification,'#10'h|1|internationalisation Typog' +
    'raphy|fontSize=14;leading=17;keepWithNext=1|k2'#10'p|fontSize=8;le' +
    'ading=9.6||over caf'#195#169' &amp; of justification, in&alpha;&nb' +
    'sp;&#65;&#x42;&nosuch; brown over it it lines&alpha;&nbsp;&#65;&#x' +
    '42;&nosuch; <i>no'#194#160'break the paragraph Quick</i>lines an d' +
    'ocument internationalisation internationalisation words over justi' +
    'fication,<img src="pygold.png" width="20" height="15" valign="-20%' +
    '"/> '#10'h|3|words|fontSize=14;leading=17;keepWithNext=1|k3'#10'p|' +
    'fontSize=15;leading=18.0||it WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW fox' +
    ' words'#10'h|2|jumps Quick||k4'#10'p|fontSize=10;leading=12.0;bull' +
    'etIndent=0;bulletAnchor=end;leftIndent=20|-|of &lt;tag&gt;is in le' +
    'tters <nobr><link href="#here" underline="1" ucolor="rgb(10,200,30' +
    ')">an and na'#195#175've</link> table</nobr> <a href="https://exam' +
    'ple.com/a" color="#336699">Quick internationalisation letters no'#194 +
    #160'break caf'#195#169'</a> <super>dog. reportlab brown is caf'#195 +
    #169' un'#194#173'be'#194#173'liev'#194#173'able</super>&lt;tag&gt;' +
    ' na'#195#175've &lt;tag&gt;'#10'h|0|words|fontSize=14;leading=17;k' +
    'eepWithNext=1|'#10'p|fontSize=15;leading=18.0||<bullet color="red"' +
    ' indent="3">a<b>b</b></bullet>is in splitting caf'#195#169' intern' +
    'ationalisation words '#10'h|1|&amp; page over words in is||k6'#10'p' +
    '|fontSize=15;leading=18.0;textTransform=none||abcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghij an jumps Typography'#10'h|0|paragraph||'#10'p|fontSize=10;lea' +
    'ding=12.0;firstLineIndent=-8||and to document letters dog. dog. wo' +
    'rds reportlab WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW lazy &amp; and &am' +
    'p; and Quick justification, of over paragraph Quick internationali' +
    'sation'#10'h|0|brown document fox reportlab letters jumps||k8'#10'p' +
    '|fontSize=10;leading=12.0;alignment=center;allowWidows=0||dog. &am' +
    'p; to Typography fox &amp;<b>of fox splitting paper no'#194#160'br' +
    'eak na'#195#175've</b> na'#195#175've&alpha;&nbsp;&#65;&#x42;&nosu' +
    'ch; <a href="pdf:other.pdf" color="#336699"><font face="Helvetica-' +
    'Bold">hy'#194#173'phen'#194#173'ation lines</font> &lt;tag&gt;</a>' +
    ' na'#195#175've table jumps document lines internationalisation do' +
    'g.<seq/> '#10'h|0|over|fontSize=14;leading=17;keepWithNext=1|k9'#10 +
    'p|fontSize=12;leading=14.399999999999999;borderColor=red;borderWid' +
    'th=1;borderRadius=3||<b><b>the</b> table</b> <font face="times">ov' +
    'er splitting brown un'#194#173'be'#194#173'liev'#194#173'able over' +
    ' brown table is</font> '#10'h|3|&lt;tag&gt; the no'#194#160'break ' +
    #226#130#172'5 to hy'#194#173'phen'#194#173'ation|fontSize=14;leadi' +
    'ng=17;keepWithNext=1|k10'#10'p|fontSize=12;leading=14.399999999999' +
    '999;spaceBefore=12||<b>paper in lazy '#226#130#172'5 reportlab spl' +
    'itting</b> <u><i>caf'#195#169' is</i> no'#194#160'break</u> un'#194 +
    #173'be'#194#173'liev'#194#173'able letters <u color="navy" width="' +
    '0.1*F" offset="-0.2*f" kind="double" gap="1"><u color="navy" width' +
    '="0.1*F" offset="-0.2*f" kind="double" gap="1">&lt;tag&gt; brown</' +
    'u> Typography</u> <u><nobr>no'#194#160'break paragraph a</nobr> do' +
    'cument</u>table<img src="pygold.png" width="20" height="15" valign' +
    '="baseline"/> caf'#195#169' page na'#195#175've page is ';
    Sum: '5ba93b59132428c690db2561fcc0df33'),
    (Name: 'toc14'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12'#10'p' +
    'b|'#10'h|3|to caf'#195#169' lazy a letters justification,|fontSize' +
    '=14;leading=17;keepWithNext=1|k0'#10'p|fontSize=15;leading=18.0;ba' +
    'ckColor=rgb(10,200,30)||fox document a &amp; fox fox caf'#195#169' ' +
    'splitting to fox '#226#130#172'5 jumps reportlab hy'#194#173'phen'#194 +
    #173'ation paragraph justification, lines &amp; na'#195#175've hy'#194 +
    #173'phen'#194#173'ation'#10'h|0|paragraph||'#10'p|fontSize=15;lead' +
    'ing=18.0;borderPadding=1 2 3 4||un'#194#173'be'#194#173'liev'#194#173 +
    'able lines words page<img src="pygold.png" width="20" height="15" ' +
    'valign="3"/><font color="red" size="14">paper &lt;tag&gt; an split' +
    'ting</font> <font color="green" size="0.2in"><sub rise="3" size="7' +
    '0%">hy'#194#173'phen'#194#173'ation caf'#195#169' lazy</sub> the</' +
    'font> &lt;tag&gt; page over reportlab Quick dog. '#226#130#172'5 r' +
    'eportlab &lt;tag&gt; is lines letters Typography document page '#10 +
    'h|3|hy'#194#173'phen'#194#173'ation to Quick Typography words '#226 +
    #130#172'5||'#10'p|fontSize=10;leading=12.0;bulletIndent=0;bulletAn' +
    'chor=middle;leftIndent=20|-|lazy Quick words justification,<unicha' +
    'r name="greek small letter alpha"/> '#10'h|1|and justification, pa' +
    'ge is page is|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999||the Typography lazy <nobr>paragra' +
    'ph paper it words of</nobr> <u>justification, a no'#194#160'break ' +
    'document lines no'#194#160'break</u> Typography brown paragraph 3.' +
    '14 Typography <u>Quick table Quick</u> '#10'h|2|page and|fontSize=' +
    '14;leading=17;keepWithNext=1|k4'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;alignment=justify||page no'#194#160'break over fox '#10 +
    'h|2|caf'#195#169'||k5'#10'p|fontSize=10;leading=12.0;endDots= .||t' +
    'o is table&alpha;&nbsp;&#65;&#x42;&nosuch; '#10'h|3|reportlab Quic' +
    'k||k6'#10'p|fontSize=8;leading=9.6||jumps document Quick paragraph' +
    ' <font color="green" size="14"><u>&lt;tag&gt; brown of paragraph u' +
    'n'#194#173'be'#194#173'liev'#194#173'able the Typography caf'#195#169 +
    '</u> fox</font> <link href="#here" underline="1" ucolor="red">line' +
    's splitting and 3.14 internationalisation</link> <font face="times' +
    '"><link href="#here" underline="1" ucolor="navy">paper reportlab n' +
    'o'#194#160'break lines no'#194#160'break words words paper</link> ' +
    'internationalisation</font> '#10'h|3|of|fontSize=14;leading=17;kee' +
    'pWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;alignmen' +
    't=justify;allowOrphans=1||na'#195#175've na'#195#175've table hy'#194 +
    #173'phen'#194#173'ation hy'#194#173'phen'#194#173'ation '#226#130#172 +
    '5 internationalisation jumps splitting the and brown document jump' +
    's &amp; paper letters the splitting 3.14'#10'h|1|fox dog. '#226#130 +
    #172'5 letters Quick reportlab|fontSize=14;leading=17;keepWithNext=' +
    '1|'#10'p|fontSize=10;leading=12.0||<para align="right" fg="blue" s' +
    'ize="9" lindent="+5"><font color="rgb(10,200,30)" size="0.2in">the' +
    ' hy'#194#173'phen'#194#173'ation Quick brown Typography document</' +
    'font> </para>'#10'h|3|of||k9'#10'p|fontSize=10;leading=12.0;underl' +
    'ineOffset=-1||splitting reportlab '#226#130#172'5 &lt;tag&gt; Typo' +
    'graphyit Typography a internationalisation <nobr>over</nobr><span ' +
    'backColor="navy">splitting no'#194#160'break paragraph caf'#195#169 +
    '</span> <strike><u>Quick internationalisation brown Quick</u> caf'#195 +
    #169'</strike>caf'#195#169' brown lines fox is reportlab is '#10'h|' +
    '2|brown is|fontSize=14;leading=17;keepWithNext=1|k10'#10'p|fontSiz' +
    'e=10;leading=12.0;spaceBefore=12;borderColor=red;borderWidth=1;bor' +
    'derRadius=3||<sub rise="3" size="70%">dog. paper</sub> <u><b>&lt;t' +
    'ag&gt; reportlab jumps na'#195#175've words an is brown</b> justif' +
    'ication,</u>and dog. table lines splitting document '#226#130#172'5' +
    ' and <strike><b>internationalisation in splitting it words over</b' +
    '> no'#194#160'break</strike> '#10'h|3|document the||k11'#10'p|font' +
    'Size=10;leading=12.0;spaceAfter=9||<a href="#here" color="blue"><s' +
    'ub rise="3" size="70%">un'#194#173'be'#194#173'liev'#194#173'able ' +
    'fox page '#226#130#172'5</sub> justification,</a> '#10'h|2|&amp; n' +
    'a'#195#175've|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSiz' +
    'e=12;leading=14.399999999999999||<bullet color="red" indent="3">a<' +
    'b>b</b></bullet>paragraph letters justification,'#10'h|1|a|fontSiz' +
    'e=14;leading=17;keepWithNext=1|'#10'p|fontSize=15;leading=18.0;ali' +
    'gnment=justify;borderColor=red;borderWidth=1;borderRadius=3||caf'#195 +
    #169' in &lt;tag&gt; '#10'h|3|no'#194#160'break is|fontSize=14;lead' +
    'ing=17;keepWithNext=1|'#10'p|fontSize=12;leading=14.39999999999999' +
    '9;linkUnderline=1||3.14 lazy brown'#10'h|1|letters '#226#130#172'5' +
    '|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=' +
    '12.0;spaceAfter=6||fox abcdefghijabcdefghijabcdefghijabcdefghijabc' +
    'defghijabcdefghijabcdefghijabcdefghijabcdefghij lines in';
    Sum: 'd6645e5098e39ae8ef80bdf54b719de3'),
    (Name: 'toc15'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1||fontSize=10;leading=12'#10'h' +
    '|2|the||'#10'p|fontSize=15;leading=18.0;spaceBefore=12||internatio' +
    'nalisation &amp;&lt;tag&gt; splitting no'#194#160'break a and an c' +
    'af'#195#169' '#10'h|2|hy'#194#173'phen'#194#173'ation paragraph||k' +
    '1'#10'p|fontSize=10;leading=12.0||table page fox no'#194#160'break' +
    ' &amp; un'#194#173'be'#194#173'liev'#194#173'able table words spli' +
    'tting un'#194#173'be'#194#173'liev'#194#173'able page internationa' +
    'lisation &amp; &amp; of document to paper lines to'#10'h|3|jumps p' +
    'aragraph justification, reportlab lazy of||'#10'p|fontSize=10;lead' +
    'ing=12.0;borderColor=red;borderWidth=1;borderRadius=3;bulletIndent' +
    '=0;bulletAnchor=end;leftIndent=20|'#226#128#162'|splitting Typogra' +
    'phy an words over over jumps brown un'#194#173'be'#194#173'liev'#194 +
    #173'able an caf'#195#169' to paper is Quick &amp; brown un'#194#173 +
    'be'#194#173'liev'#194#173'able in and'#10'h|2|in internationalisat' +
    'ion|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leadi' +
    'ng=12.0||internationalisation paragraph letters'#10'h|1|brown in u' +
    'n'#194#173'be'#194#173'liev'#194#173'able and the an|fontSize=14;l' +
    'eading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.0||<font co' +
    'lor="#336699" size="-2">3.14 no'#194#160'break table splitting</fo' +
    'nt> justification, is and over justification,reportlab is splittin' +
    'g splitting page Quick<unichar name="greek small letter alpha"/> n' +
    'a'#195#175've caf'#195#169' Typography an <span backColor="#336699' +
    '">document &lt;tag&gt; words document to</span> '#10'h|2|is||'#10'p' +
    '|fontSize=12;leading=14.399999999999999;alignment=right||table na'#195 +
    #175've is paragraph an letters justification, dog. the Typography ' +
    'over the justification, of &amp; paper words to na'#195#175've is'#10 +
    'h|3|internationalisation|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=15;leading=18.0;underlineWidth=2;underlineOffset=-1||<s' +
    'pan backColor="rgb(10,200,30)">'#226#130#172'5 of is to 3.14</span' +
    '> '#10'h|1|document table a jumps paper un'#194#173'be'#194#173'li' +
    'ev'#194#173'able||'#10'p|fontSize=15;leading=18.0;leftIndent=10;sp' +
    'aceAfter=6;textTransform=none||document un'#194#173'be'#194#173'li' +
    'ev'#194#173'able<onDraw name="dot" label="ab"/>internationalisatio' +
    'n in splitting '#10'h|3|justification, paragraph|fontSize=14;leadi' +
    'ng=17;keepWithNext=1|k8'#10'p|fontSize=10;leading=12.0;alignment=j' +
    'ustify;firstLineIndent=12||<bullet color="red" indent="3">a<b>b</b' +
    '></bullet>&lt;tag&gt; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxx caf'#195#169' to'#10'h|2|over table||'#10'p|fontS' +
    'ize=15;leading=18.0||<i><nobr>'#226#130#172'5 letters internationa' +
    'lisation paper table lazy brown '#226#130#172'5</nobr> lazy</i> '#10 +
    'h|0|brown|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=12' +
    ';leading=14.399999999999999;allowWidows=0||no'#194#160'break 3.14 ' +
    'in Typography and ofletters jumps letters &lt;tag&gt;<link href="#' +
    'here" underline="1" ucolor="rgb(10,200,30)"><b>paragraph '#226#130 +
    #172'5 over caf'#195#169' hy'#194#173'phen'#194#173'ation lines jus' +
    'tification,</b> no'#194#160'break</link> document page is it<unich' +
    'ar name="greek small letter alpha"/> '#10'h|2|page page na'#195#175 +
    've an caf'#195#169' Typography|fontSize=14;leading=17;keepWithNext' +
    '=1|'#10'p|fontSize=8;leading=9.6;underlineColor=navy;strikeColor=r' +
    'ed||reportlab no'#194#160'break hy'#194#173'phen'#194#173'ation ju' +
    'stification, paragraph to un'#194#173'be'#194#173'liev'#194#173'ab' +
    'le Typography &lt;tag&gt; brown lazy document &lt;tag&gt; &amp; &l' +
    't;tag&gt; abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghij caf'#195#169' no'#194#160'break' +
    ' lazy in splitting'#10'h|0|fox dog.|fontSize=14;leading=17;keepWit' +
    'hNext=1|k12'#10'p|fontSize=8;leading=9.6||it Typography it documen' +
    't it &lt;tag&gt; in a page of &lt;tag&gt; abcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij' +
    ' fox caf'#195#169' caf'#195#169' Typography un'#194#173'be'#194#173 +
    'liev'#194#173'able over of fox the'#10'h|2|Typography||k13'#10'p|f' +
    'ontSize=12;leading=14.399999999999999;alignment=justify||document ' +
    'in paper<greek>abc</greek> <i>paper</i><nobr><font color="green" s' +
    'ize="-2">page</font> and</nobr> <u color="#336699" width="0.1*F" o' +
    'ffset="-0.2*f" kind="double" gap="1">lazy</u> <nobr>&lt;tag&gt; wo' +
    'rds &lt;tag&gt; na'#195#175've document dog. in</nobr> <i>lines it' +
    ' dog. no'#194#160'break</i>un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble hy'#194#173'phen'#194#173'ation internationalisation page &lt;' +
    'tag&gt; na'#195#175've<img src="pygold.png" width="10%" height="50' +
    '%"/>'#10'h|0|the &amp;|fontSize=14;leading=17;keepWithNext=1|'#10'p' +
    '|fontSize=12;leading=14.399999999999999||page dog. reportlab an no' +
    #194#160'break page '#10'h|1|document||k15'#10'p|fontSize=10;leadin' +
    'g=12.0;endDots=.||<para align="right" fg="blue" size="9" lindent="' +
    '+5">an xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'x reportlab letters</para>'#10'h|0|3.14 Quick a table page no'#194 +
    #160'break||'#10'p|fontSize=10;leading=12.0||lines internationalisa' +
    'tion paper to paper and a na'#195#175've to dog. justification, in' +
    'ternationalisation brown fox no'#194#160'break table caf'#195#169' ' +
    '3.14 hy'#194#173'phen'#194#173'ation &lt;tag&gt;'#10'h|2|an|fontSi' +
    'ze=14;leading=17;keepWithNext=1|'#10'p|fontSize=15;leading=18.0;au' +
    'toLeading=off||document splitting document table of un'#194#173'be' +
    #194#173'liev'#194#173'able it to jumps '#226#130#172'5 &lt;tag&gt;' +
    ' to '#226#130#172'5 dog. paragraph '#226#130#172'5 hy'#194#173'phe' +
    'n'#194#173'ation justification, the abcdefghijabcdefghijabcdefghij' +
    'abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij caf'#195 +
    #169#10'h|3|brown Quick Quick paper justification, letters||'#10'p|' +
    'fontSize=12;leading=14.399999999999999||hy'#194#173'phen'#194#173'a' +
    'tion a brown'#10'h|1|Typography||k19'#10'p|fontSize=8;leading=9.6;' +
    'alignment=right;fontName=Helvetica;linkUnderline=1||<strike><nobr>' +
    'of it un'#194#173'be'#194#173'liev'#194#173'able internationalisat' +
    'ion lazy paragraph fox</nobr> internationalisation</strike>over no' +
    #194#160'break internationalisation page &lt;tag&gt;<seq/> <strike>' +
    '<super>it na'#195#175've &lt;tag&gt; hy'#194#173'phen'#194#173'ati' +
    'on</super> 3.14</strike><b>to words splitting na'#195#175've repor' +
    'tlab na'#195#175've Typography internationalisation</b> '#10'h|2|j' +
    'ustification,|fontSize=14;leading=17;keepWithNext=1|k20'#10'p|font' +
    'Size=10;leading=12.0;alignment=justify;fontName=Times-Roman;backCo' +
    'lor=rgb(10,200,30)||to Quick paper lazy &lt;tag&gt; paragraph dog.' +
    ' no'#194#160'break internationalisation paragraph to un'#194#173'b' +
    'e'#194#173'liev'#194#173'able and '#226#130#172'5 splitting over h' +
    'y'#194#173'phen'#194#173'ation words is &lt;tag&gt;'#10'h|1|Quick ' +
    'lines na'#195#175've &amp; paper hy'#194#173'phen'#194#173'ation|f' +
    'ontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12' +
    '.0||<para align="right" fg="blue" size="9" lindent="+5">'#226#130#172 +
    '5 abcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcd' +
    'efghijabcdefghijabcdefghij &lt;tag&gt; Quick</para>'#10'h|0|over l' +
    'azy||k22'#10'p|fontSize=10;leading=12.0;autoLeading=off;bulletInde' +
    'nt=0;bulletAnchor=middle;leftIndent=20|12.5|&amp; hy'#194#173'phen' +
    #194#173'ation hy'#194#173'phen'#194#173'ation document in<unichar ' +
    'code="0x20ac"/> <b>&amp; fox paper table</b>splitting a Quick and ' +
    '<a href="pdf:other.pdf" color="#336699"><super>3.14 reportlab un'#194 +
    #173'be'#194#173'liev'#194#173'able fox justification,</super> lazy' +
    '</a> &lt;tag&gt; fox it Typography '#10'h|2|&amp;||k23'#10'p|fontS' +
    'ize=8;leading=9.6||an brown un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble is words '#10'h|3|Quick in jumps page of un'#194#173'be'#194#173 +
    'liev'#194#173'able||'#10'p|fontSize=12;leading=14.399999999999999;' +
    'alignment=justify||an &lt;tag&gt; hy'#194#173'phen'#194#173'ation ' +
    'Typography '#226#130#172'5 no'#194#160'break Quick dog. &lt;tag&gt' +
    '; the letters a splitting justification, is 3.14 lazy to hy'#194#173 +
    'phen'#194#173'ation caf'#195#169#10'h|1|over|fontSize=14;leading=1' +
    '7;keepWithNext=1|k25'#10'p|fontSize=10;leading=12.0||'#226#130#172 +
    '5 words over of words it hy'#194#173'phen'#194#173'ation reportlab' +
    ' paragraph internationalisation is reportlab brown Quick words to ' +
    'brown Typography jumps lazy';
    Sum: '6db1d9a047550acdfbdacff9038f5285'),
    (Name: 'toc16'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|1||fontSize=15;leading=18.0;spac' +
    'eAfter=9;splitLongWords=0'#10'h|1|table|fontSize=14;leading=17;kee' +
    'pWithNext=1|k0'#10'p|fontSize=15;leading=18.0;firstLineIndent=-8||' +
    '<b>un'#194#173'be'#194#173'liev'#194#173'able Typography Quick pap' +
    'er fox</b> in words fox &lt;tag&gt; 3.14 reportlab lines <super>do' +
    'cument</super> <font color="blue" size="-2">justification, it para' +
    'graph 3.14</font><b>in letters and of</b> '#10'h|2|Typography|font' +
    'Size=14;leading=17;keepWithNext=1|k1'#10'p|fontSize=8;leading=9.6;' +
    'alignment=center;bulletIndent=0;bulletAnchor=end;leftIndent=20|'#226 +
    #128#162'|and lines reportlab 3.14 jumps brown words letters fox ov' +
    'er lazy &amp; document Quick document lines to the 3.14 dog. it &a' +
    'mp; na'#195#175've fox'#10'h|2|paper|fontSize=14;leading=17;keepWi' +
    'thNext=1|k2'#10'p|fontSize=10;leading=12.0;borderPadding=3;justify' +
    'LastLine=3||letters hy'#194#173'phen'#194#173'ation hy'#194#173'ph' +
    'en'#194#173'ation to Typography words hy'#194#173'phen'#194#173'at' +
    'ion a &lt;tag&gt; '#10'h|2|internationalisation||k3'#10'p|fontSize' +
    '=8;leading=9.6||<i>&lt;tag&gt; internationalisation</i> 3.14 page ' +
    'jumps 3.14<unichar code="0x20ac"/> &amp; &amp; a of and <sub rise=' +
    '"3" size="70%">internationalisation table is letters and fox</sub>' +
    ' <u>Quick &amp; internationalisation lines is na'#195#175've inter' +
    'nationalisation</u> '#10'h|0|fox hy'#194#173'phen'#194#173'ation a' +
    ' no'#194#160'break fox jumps||k4'#10'p|fontSize=12;leading=14.3999' +
    '99999999999;bulletIndent=4;bulletAnchor=numeric;leftIndent=20|-|pa' +
    'ge an of'#10'h|0|no'#194#160'break paragraph||k5'#10'p|fontSize=8;' +
    'leading=9.6||internationalisation page xxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx and'#10'h|2|&lt;tag&gt; of||k6'#10 +
    'p|fontSize=12;leading=14.399999999999999;spaceAfter=9;spaceShrinka' +
    'ge=0.1||WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW table reportlab the'#10'h' +
    '|2|hy'#194#173'phen'#194#173'ation lines|fontSize=14;leading=17;ke' +
    'epWithNext=1|'#10'p|fontSize=10;leading=12.0;allowWidows=0||of laz' +
    'y un'#194#173'be'#194#173'liev'#194#173'able is jumps caf'#195#169 +
    ' internationalisation un'#194#173'be'#194#173'liev'#194#173'able a' +
    ' no'#194#160'break paragraph no'#194#160'break document to na'#195 +
    #175've table in Typography lines the'#10'h|0|to||'#10'p|fontSize=1' +
    '0;leading=12.0||hy'#194#173'phen'#194#173'ation caf'#195#169' is l' +
    'etters 3.14<super>internationalisation hy'#194#173'phen'#194#173'a' +
    'tion to</super> document justification, over a brown reportlab<uni' +
    'char name="greek small letter alpha"/> <link href="#here" underlin' +
    'e="1" ucolor="navy">Typography it jumps the in to in</link> '#10'h' +
    '|3|letters &amp; fox jumps paper page||'#10'p|fontSize=10;leading=' +
    '12.0;allowWidows=0||lines caf'#195#169' abcdefghijabcdefghijabcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij &' +
    'lt;tag&gt;'#10'h|3|document jumps|fontSize=14;leading=17;keepWithN' +
    'ext=1|k10'#10'p|fontSize=15;leading=18.0||<sub rise="3" size="70%"' +
    '>a in na'#195#175've</sub>'#10'h|0|internationalisation||k11'#10'p' +
    '|fontSize=10;leading=12.0||abcdefghijabcdefghijabcdefghijabcdefghi' +
    'jabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij brown fox to'#10 +
    'h|2|no'#194#160'break lines hy'#194#173'phen'#194#173'ation the wo' +
    'rds Quick|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=8;' +
    'leading=9.6;firstLineIndent=12;autoLeading=max||<b>no'#194#160'bre' +
    'ak the caf'#195#169' &lt;tag&gt; is</b> '#10'h|2|justification, ju' +
    'mps|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=12;leadi' +
    'ng=14.399999999999999;spaceBefore=5;backColor=rgb(10,200,30)||hy'#194 +
    #173'phen'#194#173'ation caf'#195#169' &lt;tag&gt;'#10'h|2|brown||k' +
    '14'#10'p|fontSize=10;leading=12.0||in brown reportlab xxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'#10'h|3|the na'#195 +
    #175've is paper dog. is||k15'#10'p|fontSize=10;leading=12.0||&amp;' +
    ' letters it na'#195#175've letters paragraph document '#10'h|3|fox' +
    ' words||k16'#10'p|fontSize=10;leading=12.0;alignment=justify;space' +
    'Shrinkage=0||jumps the paper';
    Sum: 'cd5fa2f888bfe71989bfe3319864edad'),
    (Name: 'toc17'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|1||fontSize=12;leading=14;spaceB' +
    'efore=4/fontSize=9;leading=11;leftIndent=12'#10'pb|'#10'h|1|lines ' +
    'reportlab|fontSize=14;leading=17;keepWithNext=1|k0'#10'p|fontSize=' +
    '10;leading=12.0;textColor=green||Typography no'#194#160'break dog.' +
    ' lazy splitting of in lines it Typography document <i>jumps a no'#194 +
    #160'break Typography '#226#130#172'5 in reportlab</i> reportlab na' +
    #195#175've Typography hy'#194#173'phen'#194#173'ation is reportlab' +
    ' &lt;tag&gt; '#10'h|1|justification, 3.14 is paragraph Typography ' +
    'is||'#10'p|fontSize=15;leading=18.0;spaceAfter=9;endDots= .||inter' +
    'nationalisation the lazy'#10'h|3|un'#194#173'be'#194#173'liev'#194 +
    #173'able||k2'#10'p|fontSize=10;leading=12.0;bulletIndent=0;bulletA' +
    'nchor=start;leftIndent=20|-|un'#194#173'be'#194#173'liev'#194#173'a' +
    'ble and caf'#195#169#10'h|0|splitting brown|fontSize=14;leading=17' +
    ';keepWithNext=1|k3'#10'p|fontSize=10;leading=12.0;alignment=right;' +
    'spaceShrinkage=0.1||internationalisation abcdefghijabcdefghijabcde' +
    'fghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghij ' +
    'splitting un'#194#173'be'#194#173'liev'#194#173'able'#10'h|0|justi' +
    'fication, Quick|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontS' +
    'ize=10;leading=12.0||letters fox brown is the letters hy'#194#173'p' +
    'hen'#194#173'ation 3.14 fox and of no'#194#160'break &lt;tag&gt; l' +
    'azy paper 3.14 WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW reportlab an fox ' +
    'hy'#194#173'phen'#194#173'ation'#10'h|2|paper over '#226#130#172'5' +
    ' brown page to||'#10'p|fontSize=8;leading=9.6;leftIndent=25;spaceS' +
    'hrinkage=0.1||'#226#130#172'5 Typography no'#194#160'break un'#194 +
    #173'be'#194#173'liev'#194#173'able Typography justification, parag' +
    'raph na'#195#175've and lazy splitting no'#194#160'break na'#195#175 +
    've jumps un'#194#173'be'#194#173'liev'#194#173'able lines internat' +
    'ionalisation na'#195#175've and an'#10'h|0|the of to &lt;tag&gt; w' +
    'ords hy'#194#173'phen'#194#173'ation||'#10'p|fontSize=10;leading=1' +
    '2.0;rightIndent=10;textColor=navy||<span backColor="#336699"><b>ov' +
    'er paragraph in no'#194#160'break the caf'#195#169' lazy is</b> ta' +
    'ble</span>internationalisation Typography page paper words over Qu' +
    'ick reportlab<u>Typography Typography lazy letters</u> '#10'h|1|is' +
    ' page||'#10'p|fontSize=15;leading=18.0;spaceBefore=12||a to '#226#130 +
    #172'5 an no'#194#160'break Typography &lt;tag&gt; internationalisa' +
    'tion justification, &amp; brown no'#194#160'break a in dog. abcdef' +
    'ghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijabcdefghijab' +
    'cdefghijabcdefghij table hy'#194#173'phen'#194#173'ation it brown ' +
    'paper'#10'h|2|paragraph|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=15;leading=18.0||<link href="#here" underline="1" ucolo' +
    'r="green"><link href="#here" underline="1" ucolor="rgb(10,200,30)"' +
    '>internationalisation over '#226#130#172'5 to a page splitting</li' +
    'nk> caf'#195#169'</link> a table<unichar code="0x20ac"/> internati' +
    'onalisation Typography jumps document Quick<strike>letters lines f' +
    'ox to paper na'#195#175've lazy</strike> '#10'h|1|jumps|fontSize=1' +
    '4;leading=17;keepWithNext=1|k9'#10'p|fontSize=8;leading=9.6||'#226 +
    #130#172'5 Quick in';
    Sum: '3d551a9e830b2f9c15dc800d6ad9fac4'),
    (Name: 'toc18'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|0|1|fontSize=10;leading=12.0;spa' +
    'ceShrinkage=0'#10'h|3|in &lt;tag&gt;||k0'#10'p|fontSize=10;leading' +
    '=12.0||lines of caf'#195#169' in to &lt;tag&gt; reportlab no'#194#160 +
    'break reportlab an Quick table caf'#195#169' over paper and to '#226 +
    #130#172'5 brown WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW '#226#130#172'5'#10 +
    'h|2|&amp;||'#10'p|fontSize=10;leading=12.0;autoLeading=off||intern' +
    'ationalisation justification, lines'#10'h|1|'#226#130#172'5 docume' +
    'nt over no'#194#160'break document paper|fontSize=14;leading=17;ke' +
    'epWithNext=1|'#10'p|fontSize=12;leading=14.399999999999999;textCol' +
    'or=blue;splitLongWords=0;strikeWidth=1;strikeOffset=2;strikeGap=2|' +
    '|words lazy of to abcdefghijabcdefghijabcdefghijabcdefghijabcdefgh' +
    'ijabcdefghijabcdefghijabcdefghijabcdefghij an reportlab paper &lt;' +
    'tag&gt; of is is a internationalisation hy'#194#173'phen'#194#173'a' +
    'tion document fox justification, 3.14 the table'#10'h|3|of hy'#194 +
    #173'phen'#194#173'ation||'#10'p|fontSize=10;leading=12.0||lines na' +
    #195#175've lines justification, jumps no'#194#160'break<greek>abc<' +
    '/greek> a words &lt;tag&gt; letters it is hy'#194#173'phen'#194#173 +
    'ation Typography hy'#194#173'phen'#194#173'ation<link href="#here"' +
    ' underline="1" ucolor="navy">an words &lt;tag&gt; jumps un'#194#173 +
    'be'#194#173'liev'#194#173'able splitting lazy table</link> '#10'h|' +
    '1|&lt;tag&gt;|fontSize=14;leading=17;keepWithNext=1|k4'#10'p|fontS' +
    'ize=10;leading=12.0;fontName=Courier;leftIndent=25;bulletIndent=4;' +
    'bulletAnchor=end;leftIndent=20|12.5|<super>paper hy'#194#173'phen'#194 +
    #173'ation Typography page</super> '#10'h|3|&amp;|fontSize=14;leadi' +
    'ng=17;keepWithNext=1|k5'#10'p|fontSize=15;leading=18.0;spaceAfter=' +
    '6;bulletIndent=0;bulletAnchor=middle;leftIndent=20|12.5|<i>Quick n' +
    'o'#194#160'break internationalisation no'#194#160'break</i> fox in' +
    ' no'#194#160'break is <font face="Courier">words reportlab paper c' +
    'af'#195#169' words over no'#194#160'break</font>in<seq id="x"/> <s' +
    'uper>over Quick dog. lines</super> ';
    Sum: '857f2dbe70a7fb64e729666d002b06f9'),
    (Name: 'toc19'; Spec:
    'doc|300|250|30,30,20,20|0'#10'toc|-1||fontSize=12;leading=14.39999' +
    '9999999999;rightIndent=10;linkUnderline=1'#10'pb|'#10'h|3|of dog. ' +
    'page Typography fox reportlab|fontSize=14;leading=17;keepWithNext=' +
    '1|'#10'p|fontSize=12;leading=14.399999999999999||it hy'#194#173'ph' +
    'en'#194#173'ation dog. words '#226#130#172'5 hy'#194#173'phen'#194 +
    #173'ation page it it na'#195#175've hy'#194#173'phen'#194#173'atio' +
    'n over reportlab to splitting table words jumps jumps &amp;'#10'h|' +
    '3|brown it|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=1' +
    '5;leading=18.0;firstLineIndent=-8;strikeWidth=1;strikeOffset=2;str' +
    'ikeGap=2||<b><b>to of brown brown</b> lines</b> <u color="green" w' +
    'idth="0.1*F" offset="-0.2*f" kind="double" gap="1">page</u> <u>ove' +
    'r justification, 3.14 reportlab to in &amp;</u>paper Typography Ty' +
    'pography lazy Quick <font face="Symbol">un'#194#173'be'#194#173'li' +
    'ev'#194#173'able &lt;tag&gt; na'#195#175've</font> '#10'h|0|an caf' +
    #195#169'||k2'#10'p|fontSize=12;leading=14.399999999999999;autoLead' +
    'ing=off;splitLongWords=0||table no'#194#160'break xxxxxxxxxxxxxxxx' +
    'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx jumps'#10'h|1|caf'#195 +
    #169'||k3'#10'p|fontSize=12;leading=14.399999999999999||hy'#194#173 +
    'phen'#194#173'ation justification, lazy in jumps an reportlab spli' +
    'tting splitting is &lt;tag&gt; the an is jumps table reportlab '#226 +
    #130#172'5 fox of'#10'h|2|internationalisation an no'#194#160'break' +
    ' to splitting un'#194#173'be'#194#173'liev'#194#173'able|fontSize=' +
    '14;leading=17;keepWithNext=1|k4'#10'p|fontSize=15;leading=18.0||<n' +
    'obr><font color="green" size="0.2in">splitting is words</font> an<' +
    '/nobr> '#10'h|3|no'#194#160'break lines reportlab Quick dog. 3.14|' +
    'fontSize=14;leading=17;keepWithNext=1|k5'#10'p|fontSize=10;leading' +
    '=12.0;fontName=Helvetica||table Quick is to to paper<seq/> '#10'h|' +
    '3|no'#194#160'break words|fontSize=14;leading=17;keepWithNext=1|'#10 +
    'p|fontSize=12;leading=14.399999999999999||caf'#195#169' an justifi' +
    'cation,'#10'h|1|is document justification, &lt;tag&gt; paper Typog' +
    'raphy||'#10'p|fontSize=10;leading=12.0;spaceAfter=6||the caf'#195#169 +
    ' of <nobr>is an an</nobr>of a page caf'#195#169' '#226#130#172'5 n' +
    'o'#194#160'break an un'#194#173'be'#194#173'liev'#194#173'able<onD' +
    'raw name="dot" label="ab"/>3.14 in internationalisation an paper j' +
    'umps dog.<seq id="x"/>'#10'h|1|&lt;tag&gt; na'#195#175've of lette' +
    'rs internationalisation over|fontSize=14;leading=17;keepWithNext=1' +
    '|k8'#10'p|fontSize=8;leading=9.6;spaceAfter=9||Quick hy'#194#173'p' +
    'hen'#194#173'ation caf'#195#169' &amp; and reportlab &amp; the 3.1' +
    '4 to &amp; caf'#195#169' paper a splitting letters Typography na'#195 +
    #175've justification, the'#10'h|2|the paragraph a the jumps lines|' +
    '|k9'#10'p|fontSize=8;leading=9.6;firstLineIndent=-8;spaceBefore=5;' +
    'borderColor=rgb(10,200,30);borderWidth=1.5;borderPadding=3;justify' +
    'LastLine=3||<span backColor="red"><b>and no'#194#160'break &lt;tag' +
    '&gt; page paper jumps is letters</b> &amp;</span> '#10'h|3|un'#194 +
    #173'be'#194#173'liev'#194#173'able|fontSize=14;leading=17;keepWith' +
    'Next=1|k10'#10'p|fontSize=8;leading=9.6;leftIndent=10;borderColor=' +
    'blue;borderWidth=1.5||&amp; document dog. '#10'h|1|un'#194#173'be'#194 +
    #173'liev'#194#173'able|fontSize=14;leading=17;keepWithNext=1|k11'#10 +
    'p|fontSize=12;leading=14.399999999999999||dog. the and of it it Qu' +
    'ick <b><u>reportlab an over the document splitting fox</u> 3.14</b' +
    '><span backColor="navy">in a 3.14</span> <u color="#336699" width=' +
    '"0.1*F" offset="-0.2*f" kind="double" gap="1"><i>Typography no'#194 +
    #160'break reportlab table</i> Typography</u> '#10'h|2|table the|fo' +
    'ntSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=10;leading=12.' +
    '0;alignment=right;firstLineIndent=-8;borderColor=#336699;borderWid' +
    'th=1.5;endDots=.;underlineWidth=2||<para align="right" fg="blue" s' +
    'ize="9" lindent="+5">&amp; and reportlab</para>'#10'h|0|un'#194#173 +
    'be'#194#173'liev'#194#173'able words lazy table lines '#226#130#172 +
    '5|fontSize=14;leading=17;keepWithNext=1|'#10'p|fontSize=12;leading' +
    '=14.399999999999999;leftIndent=10||<super><b>of paragraph justific' +
    'ation, it 3.14 over over</b> Quick</super> '#226#130#172'5 table p' +
    'aper paper it page jumps letters<onDraw name="dot" label="ab"/> <b' +
    '>table it</b> over the it in caf'#195#169'<unichar name="greek sma' +
    'll letter alpha"/> '#10'h|2|lines 3.14 letters jumps a dog.|fontSi' +
    'ze=14;leading=17;keepWithNext=1|k14'#10'p|fontSize=12;leading=14.3' +
    '99999999999999;bulletIndent=0;bulletAnchor=middle;leftIndent=20|12' +
    '.5|<strike>lines and jumps hy'#194#173'phen'#194#173'ation 3.14 na' +
    #195#175've no'#194#160'break is</strike>'#10'h|2|the un'#194#173'b' +
    'e'#194#173'liev'#194#173'able||k15'#10'p|fontSize=10;leading=12.0;' +
    'alignment=justify;fontName=Times-Roman||<para align="right" fg="bl' +
    'ue" size="9" lindent="+5">hy'#194#173'phen'#194#173'ation over jus' +
    'tification, &lt;tag&gt; justification, splitting letters &amp; let' +
    'ters justification, na'#195#175've over un'#194#173'be'#194#173'li' +
    'ev'#194#173'able lazy in splitting paragraph letters international' +
    'isation &amp;</para>'#10'h|3|lines||'#10'p|fontSize=10;leading=12.' +
    '0;spaceShrinkage=0.1||<i>the &amp; letters fox document reportlab<' +
    '/i>'#10'h|1|over|fontSize=14;leading=17;keepWithNext=1|'#10'p|font' +
    'Size=8;leading=9.6;leftIndent=25;textTransform=lowercase||hy'#194#173 +
    'phen'#194#173'ation page words'#10'h|1|the fox in reportlab '#226#130 +
    #172'5 the|fontSize=14;leading=17;keepWithNext=1|k18'#10'p|fontSize' +
    '=10;leading=12.0||<font color="#336699" size="14">words '#226#130#172 +
    '5 brown it</font>'#10'h|3|to||'#10'p|fontSize=12;leading=14.399999' +
    '999999999;rightIndent=10||Quick hy'#194#173'phen'#194#173'ation in' +
    #10'h|2|internationalisation caf'#195#169' the lazy &lt;tag&gt; of|' +
    '|'#10'p|fontSize=12;leading=14.399999999999999;borderColor=red;bor' +
    'derWidth=1;borderRadius=3||<i><u>3.14 un'#194#173'be'#194#173'liev' +
    #194#173'able na'#195#175've Quick fox na'#195#175've paragraph</u>' +
    ' an</i> <super><i>the internationalisation of it '#226#130#172'5 o' +
    'f</i> '#226#130#172'5</super> <link href="#here" underline="1" uco' +
    'lor="#336699">Typography letters the</link>table fox reportlab '#226 +
    #130#172'5 justification, 3.14 hy'#194#173'phen'#194#173'ation&alph' +
    'a;&nbsp;&#65;&#x42;&nosuch;'#10'h|3|paragraph table||k21'#10'p|fon' +
    'tSize=10;leading=12.0||<bullet color="red" indent="3">a<b>b</b></b' +
    'ullet><super>over no'#194#160'break</super> is fox over an to word' +
    's in<onDraw name="dot" label="ab"/><font face="Symbol">splitting</' +
    'font> words an &amp; to jumps internationalisation justification, ' +
    'is it paragraph &lt;tag&gt; paragraph '#10'h|0|brown lines &amp; p' +
    'aper paragraph reportlab||k22'#10'p|fontSize=8;leading=9.6;alignme' +
    'nt=justify||a xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' +
    'xxxxxxxx un'#194#173'be'#194#173'liev'#194#173'able reportlab'#10'h' +
    '|3|words splitting dog. paper of &lt;tag&gt;||k23'#10'p|fontSize=1' +
    '0;leading=12.0||no'#194#160'break a jumps splitting letters caf'#195 +
    #169' letters Quick Quick WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW hy'#194 +
    #173'phen'#194#173'ation un'#194#173'be'#194#173'liev'#194#173'able' +
    ' lazy the words lines an to 3.14 is &amp;'#10'h|1|in splitting no'#194 +
    #160'break no'#194#160'break fox to||k24'#10'p|fontSize=10;leading=' +
    '12.0;borderPadding=2 5;bulletIndent=0;bulletAnchor=numeric;leftInd' +
    'ent=20|-|<span backColor="rgb(10,200,30)">page &amp;</span> no'#194 +
    #160'break justification, a into to un'#194#173'be'#194#173'liev'#194 +
    #173'able <i>lines &lt;tag&gt; justification, page letters internat' +
    'ionalisation &lt;tag&gt; letters</i> no'#194#160'break 3.14 over<i' +
    'mg src="pygold.png" width="10%" height="50%"/>'#10'h|2|the|fontSiz' +
    'e=14;leading=17;keepWithNext=1|'#10'p|fontSize=12;leading=14.39999' +
    '9999999999;bulletIndent=0;bulletAnchor=end;leftIndent=20|-|lazy in' +
    'ternationalisation brown '#10'h|2|no'#194#160'break|fontSize=14;le' +
    'ading=17;keepWithNext=1|k26'#10'p|fontSize=12;leading=14.399999999' +
    '999999;splitLongWords=0||letters 3.14 3.14';
    Sum: '36363e7b27de053e0aafa054e2641058'));
