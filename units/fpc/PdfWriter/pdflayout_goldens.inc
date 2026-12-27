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

  STORIES: array[0..201] of TGoldStory = (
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
    Sum: '7e54934bc62c26348ca83c9c577b1e64'));
