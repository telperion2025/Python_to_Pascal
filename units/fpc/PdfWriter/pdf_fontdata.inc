{ from reportlab 5.2.0, written by src/reportlab_fontdata.py }

const
  { the names of the glyphs of the codes 0 to 255; - is none }
  VEC_WINANSI =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'exclam quotedbl numbersign dollar percent ampersand quotesingle ' +
    'parenleft parenright asterisk plus comma hyphen period slash zero one ' +
    'two three four five six seven eight nine colon semicolon less equal ' +
    'greater question at A B C D E F G H I J K L M N O P Q R S T U V W X Y ' +
    'Z bracketleft backslash bracketright asciicircum underscore grave a b ' +
    'c d e f g h i j k l m n o p q r s t u v w x y z braceleft bar ' +
    'braceright asciitilde bullet Euro bullet quotesinglbase florin ' +
    'quotedblbase ellipsis dagger daggerdbl circumflex perthousand Scaron ' +
    'guilsinglleft OE bullet Zcaron bullet bullet quoteleft quoteright ' +
    'quotedblleft quotedblright bullet endash emdash tilde trademark ' +
    'scaron guilsinglright oe bullet zcaron Ydieresis space exclamdown ' +
    'cent sterling currency yen brokenbar section dieresis copyright ' +
    'ordfeminine guillemotleft logicalnot hyphen registered macron degree ' +
    'plusminus twosuperior threesuperior acute mu paragraph periodcentered ' +
    'cedilla onesuperior ordmasculine guillemotright onequarter onehalf ' +
    'threequarters questiondown Agrave Aacute Acircumflex Atilde Adieresis ' +
    'Aring AE Ccedilla Egrave Eacute Ecircumflex Edieresis Igrave Iacute ' +
    'Icircumflex Idieresis Eth Ntilde Ograve Oacute Ocircumflex Otilde ' +
    'Odieresis multiply Oslash Ugrave Uacute Ucircumflex Udieresis Yacute ' +
    'Thorn germandbls agrave aacute acircumflex atilde adieresis aring ae ' +
    'ccedilla egrave eacute ecircumflex edieresis igrave iacute ' +
    'icircumflex idieresis eth ntilde ograve oacute ocircumflex otilde ' +
    'odieresis divide oslash ugrave uacute ucircumflex udieresis yacute ' +
    'thorn ydieresis';

  VEC_MACROMAN =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'exclam quotedbl numbersign dollar percent ampersand quotesingle ' +
    'parenleft parenright asterisk plus comma hyphen period slash zero one ' +
    'two three four five six seven eight nine colon semicolon less equal ' +
    'greater question at A B C D E F G H I J K L M N O P Q R S T U V W X Y ' +
    'Z bracketleft backslash bracketright asciicircum underscore grave a b ' +
    'c d e f g h i j k l m n o p q r s t u v w x y z braceleft bar ' +
    'braceright asciitilde - Adieresis Aring Ccedilla Eacute Ntilde ' +
    'Odieresis Udieresis aacute agrave acircumflex adieresis atilde aring ' +
    'ccedilla eacute egrave ecircumflex edieresis iacute igrave ' +
    'icircumflex idieresis ntilde oacute ograve ocircumflex odieresis ' +
    'otilde uacute ugrave ucircumflex udieresis dagger degree cent ' +
    'sterling section bullet paragraph germandbls registered copyright ' +
    'trademark acute dieresis - AE Oslash - plusminus - - yen mu - - - - - ' +
    'ordfeminine ordmasculine - ae oslash questiondown exclamdown ' +
    'logicalnot - florin - - guillemotleft guillemotright ellipsis space ' +
    'Agrave Atilde Otilde OE oe endash emdash quotedblleft quotedblright ' +
    'quoteleft quoteright divide - ydieresis Ydieresis fraction currency ' +
    'guilsinglleft guilsinglright fi fl daggerdbl periodcentered ' +
    'quotesinglbase quotedblbase perthousand Acircumflex Ecircumflex ' +
    'Aacute Edieresis Egrave Iacute Icircumflex Idieresis Igrave Oacute ' +
    'Ocircumflex - Ograve Uacute Ucircumflex Ugrave dotlessi circumflex ' +
    'tilde macron breve dotaccent ring cedilla hungarumlaut ogonek caron';

  VEC_STANDARD =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'exclam quotedbl numbersign dollar percent ampersand quoteright ' +
    'parenleft parenright asterisk plus comma hyphen period slash zero one ' +
    'two three four five six seven eight nine colon semicolon less equal ' +
    'greater question at A B C D E F G H I J K L M N O P Q R S T U V W X Y ' +
    'Z bracketleft backslash bracketright asciicircum underscore quoteleft ' +
    'a b c d e f g h i j k l m n o p q r s t u v w x y z braceleft bar ' +
    'braceright asciitilde - - - - - - - - - - - - - - - - - - - - - - - - ' +
    '- - - - - - - - - - exclamdown cent sterling fraction yen florin ' +
    'section currency quotesingle quotedblleft guillemotleft guilsinglleft ' +
    'guilsinglright fi fl - endash dagger daggerdbl periodcentered - ' +
    'paragraph bullet quotesinglbase quotedblbase quotedblright ' +
    'guillemotright ellipsis perthousand - questiondown - grave acute ' +
    'circumflex tilde macron breve dotaccent dieresis - ring cedilla - ' +
    'hungarumlaut ogonek caron emdash - - - - - - - - - - - - - - - - AE - ' +
    'ordfeminine - - - - Lslash Oslash OE ordmasculine - - - - - ae - - - ' +
    'dotlessi - - lslash oslash oe germandbls - - - -';

  VEC_SYMBOL =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'exclam universal numbersign existential percent ampersand suchthat ' +
    'parenleft parenright asteriskmath plus comma minus period slash zero ' +
    'one two three four five six seven eight nine colon semicolon less ' +
    'equal greater question congruent Alpha Beta Chi Delta Epsilon Phi ' +
    'Gamma Eta Iota theta1 Kappa Lambda Mu Nu Omicron Pi Theta Rho Sigma ' +
    'Tau Upsilon sigma1 Omega Xi Psi Zeta bracketleft therefore ' +
    'bracketright perpendicular underscore radicalex alpha beta chi delta ' +
    'epsilon phi gamma eta iota phi1 kappa lambda mu nu omicron pi theta ' +
    'rho sigma tau upsilon omega1 omega xi psi zeta braceleft bar ' +
    'braceright similar - - - - - - - - - - - - - - - - - - - - - - - - - ' +
    '- - - - - - - - Euro Upsilon1 minute lessequal fraction infinity ' +
    'florin club diamond heart spade arrowboth arrowleft arrowup ' +
    'arrowright arrowdown degree plusminus second greaterequal multiply ' +
    'proportional partialdiff bullet divide notequal equivalence ' +
    'approxequal ellipsis arrowvertex arrowhorizex carriagereturn aleph ' +
    'Ifraktur Rfraktur weierstrass circlemultiply circleplus emptyset ' +
    'intersection union propersuperset reflexsuperset notsubset ' +
    'propersubset reflexsubset element notelement angle gradient ' +
    'registerserif copyrightserif trademarkserif product radical dotmath ' +
    'logicalnot logicaland logicalor arrowdblboth arrowdblleft arrowdblup ' +
    'arrowdblright arrowdbldown lozenge angleleft registersans ' +
    'copyrightsans trademarksans summation parenlefttp parenleftex ' +
    'parenleftbt bracketlefttp bracketleftex bracketleftbt bracelefttp ' +
    'braceleftmid braceleftbt braceex - angleright integral integraltp ' +
    'integralex integralbt parenrighttp parenrightex parenrightbt ' +
    'bracketrighttp bracketrightex bracketrightbt bracerighttp ' +
    'bracerightmid bracerightbt -';

  VEC_ZAPFDINGBATS =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'a1 a2 a202 a3 a4 a5 a119 a118 a117 a11 a12 a13 a14 a15 a16 a105 a17 ' +
    'a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a6 a7 a8 a9 a10 a29 a30 ' +
    'a31 a32 a33 a34 a35 a36 a37 a38 a39 a40 a41 a42 a43 a44 a45 a46 a47 ' +
    'a48 a49 a50 a51 a52 a53 a54 a55 a56 a57 a58 a59 a60 a61 a62 a63 a64 ' +
    'a65 a66 a67 a68 a69 a70 a71 a72 a73 a74 a203 a75 a204 a76 a77 a78 a79 ' +
    'a81 a82 a83 a84 a97 a98 a99 a100 - a89 a90 a93 a94 a91 a92 a205 a85 ' +
    'a206 a86 a87 a88 a95 a96 - - - - - - - - - - - - - - - - - - - a101 ' +
    'a102 a103 a104 a106 a107 a108 a112 a111 a110 a109 a120 a121 a122 a123 ' +
    'a124 a125 a126 a127 a128 a129 a130 a131 a132 a133 a134 a135 a136 a137 ' +
    'a138 a139 a140 a141 a142 a143 a144 a145 a146 a147 a148 a149 a150 a151 ' +
    'a152 a153 a154 a155 a156 a157 a158 a159 a160 a161 a163 a164 a196 a165 ' +
    'a192 a166 a167 a168 a169 a170 a171 a172 a173 a162 a174 a175 a176 a177 ' +
    'a178 a179 a193 a180 a199 a181 a200 a182 - a201 a183 a184 a197 a185 ' +
    'a194 a198 a186 a195 a187 a188 a189 a190 a191 -';

  VEC_PDFDOC =
    '- - - - - - - - - - - - - - - - - - - - - - - - breve caron ' +
    'circumflex dotaccent hungarumlaut ogonek ring tilde space exclam ' +
    'quotedbl numbersign dollar percent ampersand quotesingle parenleft ' +
    'parenright asterisk plus comma hyphen period slash zero one two three ' +
    'four five six seven eight nine colon semicolon less equal greater ' +
    'question at A B C D E F G H I J K L M N O P Q R S T U V W X Y Z ' +
    'bracketleft backslash bracketright asciicircum underscore grave a b c ' +
    'd e f g h i j k l m n o p q r s t u v w x y z braceleft bar ' +
    'braceright asciitilde - bullet dagger daggerdbl ellipsis emdash ' +
    'endash florin fraction guilsinglleft guilsinglright minus perthousand ' +
    'quotedblbase quotedblleft quotedblright quoteleft quoteright ' +
    'quotesinglbase trademark fi fl Lslash OE Scaron Ydieresis Zcaron ' +
    'dotlessi lslash oe scaron zcaron - Euro exclamdown cent sterling ' +
    'currency yen brokenbar section dieresis copyright ordfeminine ' +
    'guillemotleft logicalnot - registered macron degree plusminus ' +
    'twosuperior threesuperior acute mu paragraph periodcentered cedilla ' +
    'onesuperior ordmasculine guillemotright onequarter onehalf ' +
    'threequarters questiondown Agrave Aacute Acircumflex Atilde Adieresis ' +
    'Aring AE Ccedilla Egrave Eacute Ecircumflex Edieresis Igrave Iacute ' +
    'Icircumflex Idieresis Eth Ntilde Ograve Oacute Ocircumflex Otilde ' +
    'Odieresis multiply Oslash Ugrave Uacute Ucircumflex Udieresis Yacute ' +
    'Thorn germandbls agrave aacute acircumflex atilde adieresis aring ae ' +
    'ccedilla egrave eacute ecircumflex edieresis igrave iacute ' +
    'icircumflex idieresis eth ntilde ograve oacute ocircumflex otilde ' +
    'odieresis divide oslash ugrave uacute ucircumflex udieresis yacute ' +
    'thorn ydieresis';

  VEC_MACEXPERT =
    '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - space ' +
    'exclamsmall Hungarumlautsmall centoldstyle dollaroldstyle ' +
    'dollarsuperior ampersandsmall Acutesmall parenleftsuperior ' +
    'parenrightsuperior twodotenleader onedotenleader comma hyphen period ' +
    'fraction zerooldstyle oneoldstyle twooldstyle threeoldstyle ' +
    'fouroldstyle fiveoldstyle sixoldstyle sevenoldstyle eightoldstyle ' +
    'nineoldstyle colon semicolon - threequartersemdash - questionsmall - ' +
    '- - - Ethsmall - - onequarter onehalf threequarters oneeighth ' +
    'threeeighths fiveeighths seveneighths onethird twothirds - - - - - - ' +
    'ff fi fl ffi ffl parenleftinferior - parenrightinferior ' +
    'Circumflexsmall hypheninferior Gravesmall Asmall Bsmall Csmall Dsmall ' +
    'Esmall Fsmall Gsmall Hsmall Ismall Jsmall Ksmall Lsmall Msmall Nsmall ' +
    'Osmall Psmall Qsmall Rsmall Ssmall Tsmall Usmall Vsmall Wsmall Xsmall ' +
    'Ysmall Zsmall colonmonetary onefitted rupiah Tildesmall - - asuperior ' +
    'centsuperior - - - - Aacutesmall Agravesmall Acircumflexsmall ' +
    'Adieresissmall Atildesmall Aringsmall Ccedillasmall Eacutesmall ' +
    'Egravesmall Ecircumflexsmall Edieresissmall Iacutesmall Igravesmall ' +
    'Icircumflexsmall Idieresissmall Ntildesmall Oacutesmall Ogravesmall ' +
    'Ocircumflexsmall Odieresissmall Otildesmall Uacutesmall Ugravesmall ' +
    'Ucircumflexsmall Udieresissmall - eightsuperior fourinferior ' +
    'threeinferior sixinferior eightinferior seveninferior Scaronsmall - ' +
    'centinferior twoinferior - Dieresissmall - Caronsmall osuperior ' +
    'fiveinferior - commainferior periodinferior Yacutesmall - ' +
    'dollarinferior - - Thornsmall - nineinferior zeroinferior Zcaronsmall ' +
    'AEsmall Oslashsmall questiondownsmall oneinferior Lslashsmall - - - - ' +
    '- - Cedillasmall - - - - - OEsmall figuredash hyphensuperior - - - - ' +
    'exclamdownsmall - Ydieresissmall - onesuperior twosuperior ' +
    'threesuperior foursuperior fivesuperior sixsuperior sevensuperior ' +
    'ninesuperior zerosuperior - esuperior rsuperior tsuperior - - ' +
    'isuperior ssuperior dsuperior - - - - - lsuperior Ogoneksmall ' +
    'Brevesmall Macronsmall bsuperior nsuperior msuperior commasuperior ' +
    'periodsuperior Dotaccentsmall Ringsmall - - - -';

  { the characters an encoding can write: character, code; in hex }
  MAP_WINANSI =
    '002020002121002222002323002424002525002626002727002828002929002A2A' +
    '002B2B002C2C002D2D002E2E002F2F003030003131003232003333003434003535' +
    '003636003737003838003939003A3A003B3B003C3C003D3D003E3E003F3F004040' +
    '004141004242004343004444004545004646004747004848004949004A4A004B4B' +
    '004C4C004D4D004E4E004F4F005050005151005252005353005454005555005656' +
    '005757005858005959005A5A005B5B005C5C005D5D005E5E005F5F006060006161' +
    '006262006363006464006565006666006767006868006969006A6A006B6B006C6C' +
    '006D6D006E6E006F6F007070007171007272007373007474007575007676007777' +
    '007878007979007A7A007B7B007C7C007D7D007E7E00A02000A1A100A2A200A3A3' +
    '00A4A400A5A500A6A600A7A700A8A800A9A900AAAA00ABAB00ACAC00ADAD00AEAE' +
    '00AFAF00B0B000B1B100B2B200B3B300B4B400B5B500B6B600B7B700B8B800B9B9' +
    '00BABA00BBBB00BCBC00BDBD00BEBE00BFBF00C0C000C1C100C2C200C3C300C4C4' +
    '00C5C500C6C600C7C700C8C800C9C900CACA00CBCB00CCCC00CDCD00CECE00CFCF' +
    '00D0D000D1D100D2D200D3D300D4D400D5D500D6D600D7D700D8D800D9D900DADA' +
    '00DBDB00DCDC00DDDD00DEDE00DFDF00E0E000E1E100E2E200E3E300E4E400E5E5' +
    '00E6E600E7E700E8E800E9E900EAEA00EBEB00ECEC00EDED00EEEE00EFEF00F0F0' +
    '00F1F100F2F200F3F300F4F400F5F500F6F600F7F700F8F800F9F900FAFA00FBFB' +
    '00FCFC00FDFD00FEFE00FFFF01528C01539C01608A01619A01789F017D8E017E9E' +
    '01928302C68802DC98201396201497201891201992201A82201C93201D94201E84' +
    '20208620218720227F20268520308920398B203A9B20AC80212299';

  MAP_MACROMAN =
    '002121002222002323002424002525002626002727002828002929002A2A002B2B' +
    '002C2C002D2D002E2E002F2F003030003131003232003333003434003535003636' +
    '003737003838003939003A3A003B3B003C3C003D3D003E3E003F3F004040004141' +
    '004242004343004444004545004646004747004848004949004A4A004B4B004C4C' +
    '004D4D004E4E004F4F005050005151005252005353005454005555005656005757' +
    '005858005959005A5A005B5B005C5C005D5D005E5E005F5F006060006161006262' +
    '006363006464006565006666006767006868006969006A6A006B6B006C6C006D6D' +
    '006E6E006F6F007070007171007272007373007474007575007676007777007878' +
    '007979007A7A007B7B007C7C007D7D007E7E00A1C100A2A200A3A300A4DB00A5B4' +
    '00A7A400A8AC00A9A900AABB00ABC700ACC200AEA800AFF800B0A100B1B100B4AB' +
    '00B5B500B6A600B7E100B8FC00BABC00BBC800BFC000C0CB00C1E700C2E500C3CC' +
    '00C48000C58100C6AE00C78200C8E900C98300CAE600CBE800CCED00CDEA00CEEB' +
    '00CFEC00D18400D2F100D3EE00D4EF00D5CD00D68500D8AF00D9F400DAF200DBF3' +
    '00DC8600DFA700E08800E18700E28900E38B00E48A00E58C00E6BE00E78D00E88F' +
    '00E98E00EA9000EB9100EC9300ED9200EE9400EF9500F19600F29800F39700F499' +
    '00F59B00F69A00F7D600F8BF00F99D00FA9C00FB9E00FC9F00FFD80131F50152CE' +
    '0153CF0178D90192C402C6F602C7FF02D8F902D9FA02DAFB02DBFE02DCF702DDFD' +
    '2013D02014D12018D42019D5201AE2201CD2201DD3201EE32020A02021E02022A5' +
    '2026C92030E42039DC203ADD2044DA2122AAFB01DEFB02DF';

  MAP_STANDARD =
    '0020200021210022220023230024240025250026260027A9002828002929002A2A' +
    '002B2B002C2C002D2D002E2E002F2F003030003131003232003333003434003535' +
    '003636003737003838003939003A3A003B3B003C3C003D3D003E3E003F3F004040' +
    '004141004242004343004444004545004646004747004848004949004A4A004B4B' +
    '004C4C004D4D004E4E004F4F005050005151005252005353005454005555005656' +
    '005757005858005959005A5A005B5B005C5C005D5D005E5E005F5F0060C1006161' +
    '006262006363006464006565006666006767006868006969006A6A006B6B006C6C' +
    '006D6D006E6E006F6F007070007171007272007373007474007575007676007777' +
    '007878007979007A7A007B7B007C7C007D7D007E7E00A1A100A2A200A3A300A4A8' +
    '00A5A500A7A700A8C800AAE300ABAB00AFC500B4C200B6B600B7B400B8CB00BAEB' +
    '00BBBB00BFBF00C6E100D8E900DFFB00E6F100F8F90131F50141E80142F80152EA' +
    '0153FA0192A602C6C302C7CF02D8C602D9C702DACA02DBCE02DCC402DDCD2013B1' +
    '2014D0201860201927201AB8201CAA201DBA201EB92020B22021B32022B72026BC' +
    '2030BD2039AC203AAD2044A4FB01AEFB02AF';

  MAP_SYMBOL =
    '002020002121002323002525002626002828002929002B2B002C2C002E2E002F2F' +
    '003030003131003232003333003434003535003636003737003838003939003A3A' +
    '003B3B003C3C003D3D003E3E003F3F005B5B005D5D005F5F007B7B007C7C007D7D' +
    '00ACD800B0B000B1B100B56D00D7B400F7B80192A6039141039242039347039444' +
    '03954503965A039748039851039949039A4B039B4C039C4D039D4E039E58039F4F' +
    '03A05003A15203A35303A45403A55503A64603A74303A85903A95703B16103B262' +
    '03B36703B46403B56503B67A03B76803B87103B96903BA6B03BB6C03BC6D03BD6E' +
    '03BE7803BF6F03C07003C17203C25603C37303C47403C57503C66603C76303C879' +
    '03C97703D14A03D2A103D56A03D6762022B72026BC2032A22033B22044A420ACA0' +
    '2111C12118C3211CC22126572135C02190AC2191AD2192AE2193AF2194AB21B5BF' +
    '21D0DC21D1DD21D2DE21D3DF21D4DB2200222202B62203242205C62206442207D1' +
    '2208CE2209CF220B27220FD52211E522122D22172A221AD6221DB5221EA52220D0' +
    '2227D92228DA2229C7222AC8222BF222345C223C7E2245402248BB2260B92261BA' +
    '2264A32265B32282CC2283C92284CB2286CD2287CA2295C52297C422A55E22C5D7' +
    '2320F32321F52329E1232AF125CAE02660AA2663A72665A92666A8F6D9D3F6DAD2' +
    'F6DBD4F8E560F8E6BDF8E7BEF8E8E2F8E9E3F8EAE4F8EBE6F8ECE7F8EDE8F8EEE9' +
    'F8EFEAF8F0EBF8F1ECF8F2EDF8F3EEF8F4EFF8F5F4F8F6F6F8F7F7F8F8F8F8F9F9' +
    'F8FAFAF8FBFBF8FCFCF8FDFDF8FEFE';

  MAP_ZAPFDINGBATS =
    '0020202192D52194D62195D72460AC2461AD2462AE2463AF2464B02465B12466B2' +
    '2467B32468B42469B525A06E25B27325BC7425C67525CF6C25D777260548260E25' +
    '261B2A261E2B2660AB2663A82665AA2666A9270121270222270323270424270626' +
    '270727270828270929270C2C270D2D270E2E270F2F271030271131271232271333' +
    '271434271535271636271737271838271939271A3A271B3B271C3C271D3D271E3E' +
    '271F3F272040272141272242272343272444272545272646272747272949272A4A' +
    '272B4B272C4C272D4D272E4E272F4F273050273151273252273353273454273555' +
    '273656273757273858273959273A5A273B5B273C5C273D5D273E5E273F5F274060' +
    '274161274262274363274464274565274666274767274868274969274A6A274B6B' +
    '274D6D274F6F275070275171275272275676275878275979275A7A275B7B275C7C' +
    '275D7D275E7E2761A12762A22763A32764A42765A52766A62767A7276880276981' +
    '276A82276B83276C84276D85276E86276F8727708827718927728A27738B27748C' +
    '27758D2776B62777B72778B82779B9277ABA277BBB277CBC277DBD277EBE277FBF' +
    '2780C02781C12782C22783C32784C42785C52786C62787C72788C82789C9278ACA' +
    '278BCB278CCC278DCD278ECE278FCF2790D02791D12792D22793D32794D42798D8' +
    '2799D9279ADA279BDB279CDC279DDD279EDE279FDF27A0E027A1E127A2E227A3E3' +
    '27A4E427A5E527A6E627A7E727A8E827A9E927AAEA27ABEB27ACEC27ADED27AEEE' +
    '27AFEF27B1F127B2F227B3F327B4F427B5F527B6F627B7F727B8F827B9F927BAFA' +
    '27BBFB27BCFC27BDFD27BEFE';

  MAP_PDFDOC =
    '000000000101000202000303000404000505000606000707000808000909000A0A' +
    '000B0B000C0C000D0D000E0E000F0F001010001111001212001313001414001515' +
    '001616001717002020002121002222002323002424002525002626002727002828' +
    '002929002A2A002B2B002C2C002D2D002E2E002F2F003030003131003232003333' +
    '003434003535003636003737003838003939003A3A003B3B003C3C003D3D003E3E' +
    '003F3F004040004141004242004343004444004545004646004747004848004949' +
    '004A4A004B4B004C4C004D4D004E4E004F4F005050005151005252005353005454' +
    '005555005656005757005858005959005A5A005B5B005C5C005D5D005E5E005F5F' +
    '006060006161006262006363006464006565006666006767006868006969006A6A' +
    '006B6B006C6C006D6D006E6E006F6F007070007171007272007373007474007575' +
    '007676007777007878007979007A7A007B7B007C7C007D7D007E7E007F7F009F9F' +
    '00A1A100A2A200A3A300A4A400A5A500A6A600A7A700A8A800A9A900AAAA00ABAB' +
    '00ACAC00ADAD00AEAE00AFAF00B0B000B1B100B2B200B3B300B4B400B5B500B6B6' +
    '00B7B700B8B800B9B900BABA00BBBB00BCBC00BDBD00BEBE00BFBF00C0C000C1C1' +
    '00C2C200C3C300C4C400C5C500C6C600C7C700C8C800C9C900CACA00CBCB00CCCC' +
    '00CDCD00CECE00CFCF00D0D000D1D100D2D200D3D300D4D400D5D500D6D600D7D7' +
    '00D8D800D9D900DADA00DBDB00DCDC00DDDD00DEDE00DFDF00E0E000E1E100E2E2' +
    '00E3E300E4E400E5E500E6E600E7E700E8E800E9E900EAEA00EBEB00ECEC00EDED' +
    '00EEEE00EFEF00F0F000F1F100F2F200F3F300F4F400F5F500F6F600F7F700F8F8' +
    '00F9F900FAFA00FBFB00FCFC00FDFD00FEFE00FFFF01319A01419501429B015296' +
    '01539C01609701619D017898017D99017E9E01928602C61A02C71902D81802D91B' +
    '02DA1E02DB1D02DC1F02DD1C20138520148420188F201990201A91201C8D201D8E' +
    '201E8C20208120218220228020268320308B203988203A8920448720ACA0212292' +
    '22128AFB0193FB0294';

  MAP_MACEXPERT =
    '002020002C2C002D2D002E2E003A3A003B3B00B2DB00B3DC00B9DA00BC4700BD48' +
    '00BE492012D020242B20252A20442F2070E22074DD2075DE2076DF2077E02078A1' +
    '2079E1207D28207E29207FF62080BC2081C12082AA2083A32084A22085B02086A4' +
    '2087A62088A52089BB208D5B208E5D20A17B21534E21544F215B4A215C4B215D4C' +
    '215E4DF6DC7CF6DD7DF6DE3DF6DFA9F6E082F6E1B2F6E2F8F6E3B6F6E425F6E55F' +
    'F6E6D1F6E7B3F6E8F9F6E981F6EAF5F6EBEBF6ECE4F6EDE9F6EEF1F6EFF7F6F0AF' +
    'F6F1E5F6F2EAF6F3E6F6F4F3F6F5AEF6F65EF6F7FAF6F822F6F9C2F6FACFF6FBF2' +
    'F6FCFBF6FDA7F6FE7EF6FFBDF72121F72424F72626F73030F73131F73232F73333' +
    'F73434F73535F73636F73737F73838F73939F73F3FF76060F76161F76262F76363' +
    'F76464F76565F76666F76767F76868F76969F76A6AF76B6BF76C6CF76D6DF76E6E' +
    'F76F6FF77070F77171F77272F77373F77474F77575F77676F77777F77878F77979' +
    'F77A7AF7A1D6F7A223F7A8ACF7AFF4F7B427F7B8C9F7BFC0F7E088F7E187F7E289' +
    'F7E38BF7E48AF7E58CF7E6BEF7E78DF7E88FF7E98EF7EA90F7EB91F7EC93F7ED92' +
    'F7EE94F7EF95F7F044F7F196F7F298F7F397F7F499F7F59BF7F69AF7F8BFF7F99D' +
    'F7FA9CF7FB9EF7FC9FF7FDB4F7FEB9F7FFD8FB0056FB0157FB0258FB0359FB045A';

  { the widths of the glyphs }
  WID_COURIER =
    'A 600 AE 600 Aacute 600 Acircumflex 600 Adieresis 600 Agrave 600 ' +
    'Aring 600 Atilde 600 B 600 C 600 Ccedilla 600 D 600 E 600 Eacute 600 ' +
    'Ecircumflex 600 Edieresis 600 Egrave 600 Eth 600 Euro 600 F 600 G 600 ' +
    'H 600 I 600 Iacute 600 Icircumflex 600 Idieresis 600 Igrave 600 J 600 ' +
    'K 600 L 600 Lslash 600 M 600 N 600 Ntilde 600 O 600 OE 600 Oacute 600 ' +
    'Ocircumflex 600 Odieresis 600 Ograve 600 Oslash 600 Otilde 600 P 600 ' +
    'Q 600 R 600 S 600 Scaron 600 T 600 Thorn 600 U 600 Uacute 600 ' +
    'Ucircumflex 600 Udieresis 600 Ugrave 600 V 600 W 600 X 600 Y 600 ' +
    'Yacute 600 Ydieresis 600 Z 600 Zcaron 600 a 600 aacute 600 ' +
    'acircumflex 600 acute 600 adieresis 600 ae 600 agrave 600 ' +
    'ampersand 600 aring 600 asciicircum 600 asciitilde 600 asterisk 600 ' +
    'at 600 atilde 600 b 600 backslash 600 bar 600 braceleft 600 ' +
    'braceright 600 bracketleft 600 bracketright 600 breve 600 ' +
    'brokenbar 600 bullet 600 c 600 caron 600 ccedilla 600 cedilla 600 ' +
    'cent 600 circumflex 600 colon 600 comma 600 copyright 600 ' +
    'currency 600 d 600 dagger 600 daggerdbl 600 degree 600 dieresis 600 ' +
    'divide 600 dollar 600 dotaccent 600 dotlessi 600 e 600 eacute 600 ' +
    'ecircumflex 600 edieresis 600 egrave 600 eight 600 ellipsis 600 ' +
    'emdash 600 endash 600 equal 600 eth 600 exclam 600 exclamdown 600 ' +
    'f 600 fi 600 five 600 fl 600 florin 600 four 600 fraction 600 g 600 ' +
    'germandbls 600 grave 600 greater 600 guillemotleft 600 ' +
    'guillemotright 600 guilsinglleft 600 guilsinglright 600 h 600 ' +
    'hungarumlaut 600 hyphen 600 i 600 iacute 600 icircumflex 600 ' +
    'idieresis 600 igrave 600 j 600 k 600 l 600 less 600 logicalnot 600 ' +
    'lslash 600 m 600 macron 600 minus 600 mu 600 multiply 600 n 600 ' +
    'nine 600 ntilde 600 numbersign 600 o 600 oacute 600 ocircumflex 600 ' +
    'odieresis 600 oe 600 ogonek 600 ograve 600 one 600 onehalf 600 ' +
    'onequarter 600 onesuperior 600 ordfeminine 600 ordmasculine 600 ' +
    'oslash 600 otilde 600 p 600 paragraph 600 parenleft 600 ' +
    'parenright 600 percent 600 period 600 periodcentered 600 ' +
    'perthousand 600 plus 600 plusminus 600 q 600 question 600 ' +
    'questiondown 600 quotedbl 600 quotedblbase 600 quotedblleft 600 ' +
    'quotedblright 600 quoteleft 600 quoteright 600 quotesinglbase 600 ' +
    'quotesingle 600 r 600 registered 600 ring 600 s 600 scaron 600 ' +
    'section 600 semicolon 600 seven 600 six 600 slash 600 space 600 ' +
    'sterling 600 t 600 thorn 600 three 600 threequarters 600 ' +
    'threesuperior 600 tilde 600 trademark 600 two 600 twosuperior 600 ' +
    'u 600 uacute 600 ucircumflex 600 udieresis 600 ugrave 600 ' +
    'underscore 600 v 600 w 600 x 600 y 600 yacute 600 ydieresis 600 ' +
    'yen 600 z 600 zcaron 600 zero 600';

  WID_HELVETICA =
    'A 667 AE 1000 Aacute 667 Acircumflex 667 Adieresis 667 Agrave 667 ' +
    'Aring 667 Atilde 667 B 667 C 722 Ccedilla 722 D 722 E 667 Eacute 667 ' +
    'Ecircumflex 667 Edieresis 667 Egrave 667 Eth 722 Euro 556 F 611 G 778 ' +
    'H 722 I 278 Iacute 278 Icircumflex 278 Idieresis 278 Igrave 278 J 500 ' +
    'K 667 L 556 Lslash 556 M 833 N 722 Ntilde 722 O 778 OE 1000 ' +
    'Oacute 778 Ocircumflex 778 Odieresis 778 Ograve 778 Oslash 778 ' +
    'Otilde 778 P 667 Q 778 R 722 S 667 Scaron 667 T 611 Thorn 667 U 722 ' +
    'Uacute 722 Ucircumflex 722 Udieresis 722 Ugrave 722 V 667 W 944 X 667 ' +
    'Y 667 Yacute 667 Ydieresis 667 Z 611 Zcaron 611 a 556 aacute 556 ' +
    'acircumflex 556 acute 333 adieresis 556 ae 889 agrave 556 ' +
    'ampersand 667 aring 556 asciicircum 469 asciitilde 584 asterisk 389 ' +
    'at 1015 atilde 556 b 556 backslash 278 bar 260 braceleft 334 ' +
    'braceright 334 bracketleft 278 bracketright 278 breve 333 ' +
    'brokenbar 260 bullet 350 c 500 caron 333 ccedilla 500 cedilla 333 ' +
    'cent 556 circumflex 333 colon 278 comma 278 copyright 737 ' +
    'currency 556 d 556 dagger 556 daggerdbl 556 degree 400 dieresis 333 ' +
    'divide 584 dollar 556 dotaccent 333 dotlessi 278 e 556 eacute 556 ' +
    'ecircumflex 556 edieresis 556 egrave 556 eight 556 ellipsis 1000 ' +
    'emdash 1000 endash 556 equal 584 eth 556 exclam 278 exclamdown 333 ' +
    'f 278 fi 500 five 556 fl 500 florin 556 four 556 fraction 167 g 556 ' +
    'germandbls 611 grave 333 greater 584 guillemotleft 556 ' +
    'guillemotright 556 guilsinglleft 333 guilsinglright 333 h 556 ' +
    'hungarumlaut 333 hyphen 333 i 222 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 222 k 500 l 222 less 584 logicalnot 584 ' +
    'lslash 222 m 833 macron 333 minus 584 mu 556 multiply 584 n 556 ' +
    'nine 556 ntilde 556 numbersign 556 o 556 oacute 556 ocircumflex 556 ' +
    'odieresis 556 oe 944 ogonek 333 ograve 556 one 556 onehalf 834 ' +
    'onequarter 834 onesuperior 333 ordfeminine 370 ordmasculine 365 ' +
    'oslash 611 otilde 556 p 556 paragraph 537 parenleft 333 ' +
    'parenright 333 percent 889 period 278 periodcentered 278 ' +
    'perthousand 1000 plus 584 plusminus 584 q 556 question 556 ' +
    'questiondown 611 quotedbl 355 quotedblbase 333 quotedblleft 333 ' +
    'quotedblright 333 quoteleft 222 quoteright 222 quotesinglbase 222 ' +
    'quotesingle 191 r 333 registered 737 ring 333 s 500 scaron 500 ' +
    'section 556 semicolon 278 seven 556 six 556 slash 278 space 278 ' +
    'sterling 556 t 278 thorn 556 three 556 threequarters 834 ' +
    'threesuperior 333 tilde 333 trademark 1000 two 556 twosuperior 333 ' +
    'u 556 uacute 556 ucircumflex 556 udieresis 556 ugrave 556 ' +
    'underscore 556 v 500 w 722 x 500 y 500 yacute 500 ydieresis 500 ' +
    'yen 556 z 500 zcaron 500 zero 556';

  WID_HELVETICA_BOLD =
    'A 722 AE 1000 Aacute 722 Acircumflex 722 Adieresis 722 Agrave 722 ' +
    'Aring 722 Atilde 722 B 722 C 722 Ccedilla 722 D 722 E 667 Eacute 667 ' +
    'Ecircumflex 667 Edieresis 667 Egrave 667 Eth 722 Euro 556 F 611 G 778 ' +
    'H 722 I 278 Iacute 278 Icircumflex 278 Idieresis 278 Igrave 278 J 556 ' +
    'K 722 L 611 Lslash 611 M 833 N 722 Ntilde 722 O 778 OE 1000 ' +
    'Oacute 778 Ocircumflex 778 Odieresis 778 Ograve 778 Oslash 778 ' +
    'Otilde 778 P 667 Q 778 R 722 S 667 Scaron 667 T 611 Thorn 667 U 722 ' +
    'Uacute 722 Ucircumflex 722 Udieresis 722 Ugrave 722 V 667 W 944 X 667 ' +
    'Y 667 Yacute 667 Ydieresis 667 Z 611 Zcaron 611 a 556 aacute 556 ' +
    'acircumflex 556 acute 333 adieresis 556 ae 889 agrave 556 ' +
    'ampersand 722 aring 556 asciicircum 584 asciitilde 584 asterisk 389 ' +
    'at 975 atilde 556 b 611 backslash 278 bar 280 braceleft 389 ' +
    'braceright 389 bracketleft 333 bracketright 333 breve 333 ' +
    'brokenbar 280 bullet 350 c 556 caron 333 ccedilla 556 cedilla 333 ' +
    'cent 556 circumflex 333 colon 333 comma 278 copyright 737 ' +
    'currency 556 d 611 dagger 556 daggerdbl 556 degree 400 dieresis 333 ' +
    'divide 584 dollar 556 dotaccent 333 dotlessi 278 e 556 eacute 556 ' +
    'ecircumflex 556 edieresis 556 egrave 556 eight 556 ellipsis 1000 ' +
    'emdash 1000 endash 556 equal 584 eth 611 exclam 333 exclamdown 333 ' +
    'f 333 fi 611 five 556 fl 611 florin 556 four 556 fraction 167 g 611 ' +
    'germandbls 611 grave 333 greater 584 guillemotleft 556 ' +
    'guillemotright 556 guilsinglleft 333 guilsinglright 333 h 611 ' +
    'hungarumlaut 333 hyphen 333 i 278 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 278 k 556 l 278 less 584 logicalnot 584 ' +
    'lslash 278 m 889 macron 333 minus 584 mu 611 multiply 584 n 611 ' +
    'nine 556 ntilde 611 numbersign 556 o 611 oacute 611 ocircumflex 611 ' +
    'odieresis 611 oe 944 ogonek 333 ograve 611 one 556 onehalf 834 ' +
    'onequarter 834 onesuperior 333 ordfeminine 370 ordmasculine 365 ' +
    'oslash 611 otilde 611 p 611 paragraph 556 parenleft 333 ' +
    'parenright 333 percent 889 period 278 periodcentered 278 ' +
    'perthousand 1000 plus 584 plusminus 584 q 611 question 611 ' +
    'questiondown 611 quotedbl 474 quotedblbase 500 quotedblleft 500 ' +
    'quotedblright 500 quoteleft 278 quoteright 278 quotesinglbase 278 ' +
    'quotesingle 238 r 389 registered 737 ring 333 s 556 scaron 556 ' +
    'section 556 semicolon 333 seven 556 six 556 slash 278 space 278 ' +
    'sterling 556 t 333 thorn 611 three 556 threequarters 834 ' +
    'threesuperior 333 tilde 333 trademark 1000 two 556 twosuperior 333 ' +
    'u 611 uacute 611 ucircumflex 611 udieresis 611 ugrave 611 ' +
    'underscore 556 v 556 w 778 x 556 y 556 yacute 556 ydieresis 556 ' +
    'yen 556 z 500 zcaron 500 zero 556';

  WID_TIMES_ROMAN =
    'A 722 AE 889 Aacute 722 Acircumflex 722 Adieresis 722 Agrave 722 ' +
    'Aring 722 Atilde 722 B 667 C 667 Ccedilla 667 D 722 E 611 Eacute 611 ' +
    'Ecircumflex 611 Edieresis 611 Egrave 611 Eth 722 Euro 500 F 556 G 722 ' +
    'H 722 I 333 Iacute 333 Icircumflex 333 Idieresis 333 Igrave 333 J 389 ' +
    'K 722 L 611 Lslash 611 M 889 N 722 Ntilde 722 O 722 OE 889 Oacute 722 ' +
    'Ocircumflex 722 Odieresis 722 Ograve 722 Oslash 722 Otilde 722 P 556 ' +
    'Q 722 R 667 S 556 Scaron 556 T 611 Thorn 556 U 722 Uacute 722 ' +
    'Ucircumflex 722 Udieresis 722 Ugrave 722 V 722 W 944 X 722 Y 722 ' +
    'Yacute 722 Ydieresis 722 Z 611 Zcaron 611 a 444 aacute 444 ' +
    'acircumflex 444 acute 333 adieresis 444 ae 667 agrave 444 ' +
    'ampersand 778 aring 444 asciicircum 469 asciitilde 541 asterisk 500 ' +
    'at 921 atilde 444 b 500 backslash 278 bar 200 braceleft 480 ' +
    'braceright 480 bracketleft 333 bracketright 333 breve 333 ' +
    'brokenbar 200 bullet 350 c 444 caron 333 ccedilla 444 cedilla 333 ' +
    'cent 500 circumflex 333 colon 278 comma 250 copyright 760 ' +
    'currency 500 d 500 dagger 500 daggerdbl 500 degree 400 dieresis 333 ' +
    'divide 564 dollar 500 dotaccent 333 dotlessi 278 e 444 eacute 444 ' +
    'ecircumflex 444 edieresis 444 egrave 444 eight 500 ellipsis 1000 ' +
    'emdash 1000 endash 500 equal 564 eth 500 exclam 333 exclamdown 333 ' +
    'f 333 fi 556 five 500 fl 556 florin 500 four 500 fraction 167 g 500 ' +
    'germandbls 500 grave 333 greater 564 guillemotleft 500 ' +
    'guillemotright 500 guilsinglleft 333 guilsinglright 333 h 500 ' +
    'hungarumlaut 333 hyphen 333 i 278 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 278 k 500 l 278 less 564 logicalnot 564 ' +
    'lslash 278 m 778 macron 333 minus 564 mu 500 multiply 564 n 500 ' +
    'nine 500 ntilde 500 numbersign 500 o 500 oacute 500 ocircumflex 500 ' +
    'odieresis 500 oe 722 ogonek 333 ograve 500 one 500 onehalf 750 ' +
    'onequarter 750 onesuperior 300 ordfeminine 276 ordmasculine 310 ' +
    'oslash 500 otilde 500 p 500 paragraph 453 parenleft 333 ' +
    'parenright 333 percent 833 period 250 periodcentered 250 ' +
    'perthousand 1000 plus 564 plusminus 564 q 500 question 444 ' +
    'questiondown 444 quotedbl 408 quotedblbase 444 quotedblleft 444 ' +
    'quotedblright 444 quoteleft 333 quoteright 333 quotesinglbase 333 ' +
    'quotesingle 180 r 333 registered 760 ring 333 s 389 scaron 389 ' +
    'section 500 semicolon 278 seven 500 six 500 slash 278 space 250 ' +
    'sterling 500 t 278 thorn 500 three 500 threequarters 750 ' +
    'threesuperior 300 tilde 333 trademark 980 two 500 twosuperior 300 ' +
    'u 500 uacute 500 ucircumflex 500 udieresis 500 ugrave 500 ' +
    'underscore 500 v 500 w 722 x 500 y 500 yacute 500 ydieresis 500 ' +
    'yen 500 z 444 zcaron 444 zero 500';

  WID_TIMES_BOLD =
    'A 722 AE 1000 Aacute 722 Acircumflex 722 Adieresis 722 Agrave 722 ' +
    'Aring 722 Atilde 722 B 667 C 722 Ccedilla 722 D 722 E 667 Eacute 667 ' +
    'Ecircumflex 667 Edieresis 667 Egrave 667 Eth 722 Euro 500 F 611 G 778 ' +
    'H 778 I 389 Iacute 389 Icircumflex 389 Idieresis 389 Igrave 389 J 500 ' +
    'K 778 L 667 Lslash 667 M 944 N 722 Ntilde 722 O 778 OE 1000 ' +
    'Oacute 778 Ocircumflex 778 Odieresis 778 Ograve 778 Oslash 778 ' +
    'Otilde 778 P 611 Q 778 R 722 S 556 Scaron 556 T 667 Thorn 611 U 722 ' +
    'Uacute 722 Ucircumflex 722 Udieresis 722 Ugrave 722 V 722 W 1000 ' +
    'X 722 Y 722 Yacute 722 Ydieresis 722 Z 667 Zcaron 667 a 500 ' +
    'aacute 500 acircumflex 500 acute 333 adieresis 500 ae 722 agrave 500 ' +
    'ampersand 833 aring 500 asciicircum 581 asciitilde 520 asterisk 500 ' +
    'at 930 atilde 500 b 556 backslash 278 bar 220 braceleft 394 ' +
    'braceright 394 bracketleft 333 bracketright 333 breve 333 ' +
    'brokenbar 220 bullet 350 c 444 caron 333 ccedilla 444 cedilla 333 ' +
    'cent 500 circumflex 333 colon 333 comma 250 copyright 747 ' +
    'currency 500 d 556 dagger 500 daggerdbl 500 degree 400 dieresis 333 ' +
    'divide 570 dollar 500 dotaccent 333 dotlessi 278 e 444 eacute 444 ' +
    'ecircumflex 444 edieresis 444 egrave 444 eight 500 ellipsis 1000 ' +
    'emdash 1000 endash 500 equal 570 eth 500 exclam 333 exclamdown 333 ' +
    'f 333 fi 556 five 500 fl 556 florin 500 four 500 fraction 167 g 500 ' +
    'germandbls 556 grave 333 greater 570 guillemotleft 500 ' +
    'guillemotright 500 guilsinglleft 333 guilsinglright 333 h 556 ' +
    'hungarumlaut 333 hyphen 333 i 278 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 333 k 556 l 278 less 570 logicalnot 570 ' +
    'lslash 278 m 833 macron 333 minus 570 mu 556 multiply 570 n 556 ' +
    'nine 500 ntilde 556 numbersign 500 o 500 oacute 500 ocircumflex 500 ' +
    'odieresis 500 oe 722 ogonek 333 ograve 500 one 500 onehalf 750 ' +
    'onequarter 750 onesuperior 300 ordfeminine 300 ordmasculine 330 ' +
    'oslash 500 otilde 500 p 556 paragraph 540 parenleft 333 ' +
    'parenright 333 percent 1000 period 250 periodcentered 250 ' +
    'perthousand 1000 plus 570 plusminus 570 q 556 question 500 ' +
    'questiondown 500 quotedbl 555 quotedblbase 500 quotedblleft 500 ' +
    'quotedblright 500 quoteleft 333 quoteright 333 quotesinglbase 333 ' +
    'quotesingle 278 r 444 registered 747 ring 333 s 389 scaron 389 ' +
    'section 500 semicolon 333 seven 500 six 500 slash 278 space 250 ' +
    'sterling 500 t 333 thorn 556 three 500 threequarters 750 ' +
    'threesuperior 300 tilde 333 trademark 1000 two 500 twosuperior 300 ' +
    'u 556 uacute 556 ucircumflex 556 udieresis 556 ugrave 556 ' +
    'underscore 500 v 500 w 722 x 500 y 500 yacute 500 ydieresis 500 ' +
    'yen 500 z 444 zcaron 444 zero 500';

  WID_TIMES_ITALIC =
    'A 611 AE 889 Aacute 611 Acircumflex 611 Adieresis 611 Agrave 611 ' +
    'Aring 611 Atilde 611 B 611 C 667 Ccedilla 667 D 722 E 611 Eacute 611 ' +
    'Ecircumflex 611 Edieresis 611 Egrave 611 Eth 722 Euro 500 F 611 G 722 ' +
    'H 722 I 333 Iacute 333 Icircumflex 333 Idieresis 333 Igrave 333 J 444 ' +
    'K 667 L 556 Lslash 556 M 833 N 667 Ntilde 667 O 722 OE 944 Oacute 722 ' +
    'Ocircumflex 722 Odieresis 722 Ograve 722 Oslash 722 Otilde 722 P 611 ' +
    'Q 722 R 611 S 500 Scaron 500 T 556 Thorn 611 U 722 Uacute 722 ' +
    'Ucircumflex 722 Udieresis 722 Ugrave 722 V 611 W 833 X 611 Y 556 ' +
    'Yacute 556 Ydieresis 556 Z 556 Zcaron 556 a 500 aacute 500 ' +
    'acircumflex 500 acute 333 adieresis 500 ae 667 agrave 500 ' +
    'ampersand 778 aring 500 asciicircum 422 asciitilde 541 asterisk 500 ' +
    'at 920 atilde 500 b 500 backslash 278 bar 275 braceleft 400 ' +
    'braceright 400 bracketleft 389 bracketright 389 breve 333 ' +
    'brokenbar 275 bullet 350 c 444 caron 333 ccedilla 444 cedilla 333 ' +
    'cent 500 circumflex 333 colon 333 comma 250 copyright 760 ' +
    'currency 500 d 500 dagger 500 daggerdbl 500 degree 400 dieresis 333 ' +
    'divide 675 dollar 500 dotaccent 333 dotlessi 278 e 444 eacute 444 ' +
    'ecircumflex 444 edieresis 444 egrave 444 eight 500 ellipsis 889 ' +
    'emdash 889 endash 500 equal 675 eth 500 exclam 333 exclamdown 389 ' +
    'f 278 fi 500 five 500 fl 500 florin 500 four 500 fraction 167 g 500 ' +
    'germandbls 500 grave 333 greater 675 guillemotleft 500 ' +
    'guillemotright 500 guilsinglleft 333 guilsinglright 333 h 500 ' +
    'hungarumlaut 333 hyphen 333 i 278 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 278 k 444 l 278 less 675 logicalnot 675 ' +
    'lslash 278 m 722 macron 333 minus 675 mu 500 multiply 675 n 500 ' +
    'nine 500 ntilde 500 numbersign 500 o 500 oacute 500 ocircumflex 500 ' +
    'odieresis 500 oe 667 ogonek 333 ograve 500 one 500 onehalf 750 ' +
    'onequarter 750 onesuperior 300 ordfeminine 276 ordmasculine 310 ' +
    'oslash 500 otilde 500 p 500 paragraph 523 parenleft 333 ' +
    'parenright 333 percent 833 period 250 periodcentered 250 ' +
    'perthousand 1000 plus 675 plusminus 675 q 500 question 500 ' +
    'questiondown 500 quotedbl 420 quotedblbase 556 quotedblleft 556 ' +
    'quotedblright 556 quoteleft 333 quoteright 333 quotesinglbase 333 ' +
    'quotesingle 214 r 389 registered 760 ring 333 s 389 scaron 389 ' +
    'section 500 semicolon 333 seven 500 six 500 slash 278 space 250 ' +
    'sterling 500 t 278 thorn 500 three 500 threequarters 750 ' +
    'threesuperior 300 tilde 333 trademark 980 two 500 twosuperior 300 ' +
    'u 500 uacute 500 ucircumflex 500 udieresis 500 ugrave 500 ' +
    'underscore 500 v 444 w 667 x 444 y 444 yacute 444 ydieresis 444 ' +
    'yen 500 z 389 zcaron 389 zero 500';

  WID_TIMES_BOLDITALIC =
    'A 667 AE 944 Aacute 667 Acircumflex 667 Adieresis 667 Agrave 667 ' +
    'Aring 667 Atilde 667 B 667 C 667 Ccedilla 667 D 722 E 667 Eacute 667 ' +
    'Ecircumflex 667 Edieresis 667 Egrave 667 Eth 722 Euro 500 F 667 G 722 ' +
    'H 778 I 389 Iacute 389 Icircumflex 389 Idieresis 389 Igrave 389 J 500 ' +
    'K 667 L 611 Lslash 611 M 889 N 722 Ntilde 722 O 722 OE 944 Oacute 722 ' +
    'Ocircumflex 722 Odieresis 722 Ograve 722 Oslash 722 Otilde 722 P 611 ' +
    'Q 722 R 667 S 556 Scaron 556 T 611 Thorn 611 U 722 Uacute 722 ' +
    'Ucircumflex 722 Udieresis 722 Ugrave 722 V 667 W 889 X 667 Y 611 ' +
    'Yacute 611 Ydieresis 611 Z 611 Zcaron 611 a 500 aacute 500 ' +
    'acircumflex 500 acute 333 adieresis 500 ae 722 agrave 500 ' +
    'ampersand 778 aring 500 asciicircum 570 asciitilde 570 asterisk 500 ' +
    'at 832 atilde 500 b 500 backslash 278 bar 220 braceleft 348 ' +
    'braceright 348 bracketleft 333 bracketright 333 breve 333 ' +
    'brokenbar 220 bullet 350 c 444 caron 333 ccedilla 444 cedilla 333 ' +
    'cent 500 circumflex 333 colon 333 comma 250 copyright 747 ' +
    'currency 500 d 500 dagger 500 daggerdbl 500 degree 400 dieresis 333 ' +
    'divide 570 dollar 500 dotaccent 333 dotlessi 278 e 444 eacute 444 ' +
    'ecircumflex 444 edieresis 444 egrave 444 eight 500 ellipsis 1000 ' +
    'emdash 1000 endash 500 equal 570 eth 500 exclam 389 exclamdown 389 ' +
    'f 333 fi 556 five 500 fl 556 florin 500 four 500 fraction 167 g 500 ' +
    'germandbls 500 grave 333 greater 570 guillemotleft 500 ' +
    'guillemotright 500 guilsinglleft 333 guilsinglright 333 h 556 ' +
    'hungarumlaut 333 hyphen 333 i 278 iacute 278 icircumflex 278 ' +
    'idieresis 278 igrave 278 j 278 k 500 l 278 less 570 logicalnot 606 ' +
    'lslash 278 m 778 macron 333 minus 606 mu 576 multiply 570 n 556 ' +
    'nine 500 ntilde 556 numbersign 500 o 500 oacute 500 ocircumflex 500 ' +
    'odieresis 500 oe 722 ogonek 333 ograve 500 one 500 onehalf 750 ' +
    'onequarter 750 onesuperior 300 ordfeminine 266 ordmasculine 300 ' +
    'oslash 500 otilde 500 p 500 paragraph 500 parenleft 333 ' +
    'parenright 333 percent 833 period 250 periodcentered 250 ' +
    'perthousand 1000 plus 570 plusminus 570 q 500 question 500 ' +
    'questiondown 500 quotedbl 555 quotedblbase 500 quotedblleft 500 ' +
    'quotedblright 500 quoteleft 333 quoteright 333 quotesinglbase 333 ' +
    'quotesingle 278 r 389 registered 747 ring 333 s 389 scaron 389 ' +
    'section 500 semicolon 333 seven 500 six 500 slash 278 space 250 ' +
    'sterling 500 t 278 thorn 500 three 500 threequarters 750 ' +
    'threesuperior 300 tilde 333 trademark 1000 two 500 twosuperior 300 ' +
    'u 556 uacute 556 ucircumflex 556 udieresis 556 ugrave 556 ' +
    'underscore 500 v 444 w 667 x 500 y 444 yacute 444 ydieresis 444 ' +
    'yen 500 z 389 zcaron 389 zero 500';

  WID_SYMBOL =
    'Alpha 722 Beta 667 Chi 722 Delta 612 Epsilon 611 Eta 722 Euro 750 ' +
    'Gamma 603 Ifraktur 686 Iota 333 Kappa 722 Lambda 686 Mu 889 Nu 722 ' +
    'Omega 768 Omicron 722 Phi 763 Pi 768 Psi 795 Rfraktur 795 Rho 556 ' +
    'Sigma 592 Tau 611 Theta 741 Upsilon 690 Upsilon1 620 Xi 645 Zeta 611 ' +
    'aleph 823 alpha 631 ampersand 778 angle 768 angleleft 329 ' +
    'angleright 329 apple 790 approxequal 549 arrowboth 1042 ' +
    'arrowdblboth 1042 arrowdbldown 603 arrowdblleft 987 arrowdblright 987 ' +
    'arrowdblup 603 arrowdown 603 arrowhorizex 1000 arrowleft 987 ' +
    'arrowright 987 arrowup 603 arrowvertex 603 asteriskmath 500 bar 200 ' +
    'beta 549 braceex 494 braceleft 480 braceleftbt 494 braceleftmid 494 ' +
    'bracelefttp 494 braceright 480 bracerightbt 494 bracerightmid 494 ' +
    'bracerighttp 494 bracketleft 333 bracketleftbt 384 bracketleftex 384 ' +
    'bracketlefttp 384 bracketright 333 bracketrightbt 384 ' +
    'bracketrightex 384 bracketrighttp 384 bullet 460 carriagereturn 658 ' +
    'chi 549 circlemultiply 768 circleplus 768 club 753 colon 278 ' +
    'comma 250 congruent 549 copyrightsans 790 copyrightserif 790 ' +
    'degree 400 delta 494 diamond 753 divide 549 dotmath 250 eight 500 ' +
    'element 713 ellipsis 1000 emptyset 823 epsilon 439 equal 549 ' +
    'equivalence 549 eta 603 exclam 333 existential 549 five 500 ' +
    'florin 500 four 500 fraction 167 gamma 411 gradient 713 greater 549 ' +
    'greaterequal 549 heart 753 infinity 713 integral 274 integralbt 686 ' +
    'integralex 686 integraltp 686 intersection 768 iota 329 kappa 549 ' +
    'lambda 549 less 549 lessequal 549 logicaland 603 logicalnot 713 ' +
    'logicalor 603 lozenge 494 minus 549 minute 247 mu 576 multiply 549 ' +
    'nine 500 notelement 713 notequal 549 notsubset 713 nu 521 ' +
    'numbersign 500 omega 686 omega1 713 omicron 549 one 500 parenleft 333 ' +
    'parenleftbt 384 parenleftex 384 parenlefttp 384 parenright 333 ' +
    'parenrightbt 384 parenrightex 384 parenrighttp 384 partialdiff 494 ' +
    'percent 833 period 250 perpendicular 658 phi 521 phi1 603 pi 549 ' +
    'plus 549 plusminus 549 product 823 propersubset 713 ' +
    'propersuperset 713 proportional 713 psi 686 question 444 radical 549 ' +
    'radicalex 500 reflexsubset 713 reflexsuperset 713 registersans 790 ' +
    'registerserif 790 rho 549 second 411 semicolon 278 seven 500 ' +
    'sigma 603 sigma1 439 similar 549 six 500 slash 278 space 250 ' +
    'spade 753 suchthat 439 summation 713 tau 439 therefore 863 theta 521 ' +
    'theta1 631 three 500 trademarksans 786 trademarkserif 890 two 500 ' +
    'underscore 500 union 768 universal 713 upsilon 576 weierstrass 987 ' +
    'xi 493 zero 500 zeta 494';

  WID_ZAPFDINGBATS =
    'a1 974 a10 692 a100 668 a101 732 a102 544 a103 544 a104 910 a105 911 ' +
    'a106 667 a107 760 a108 760 a109 626 a11 960 a110 694 a111 595 ' +
    'a112 776 a117 690 a118 791 a119 790 a12 939 a120 788 a121 788 ' +
    'a122 788 a123 788 a124 788 a125 788 a126 788 a127 788 a128 788 ' +
    'a129 788 a13 549 a130 788 a131 788 a132 788 a133 788 a134 788 ' +
    'a135 788 a136 788 a137 788 a138 788 a139 788 a14 855 a140 788 ' +
    'a141 788 a142 788 a143 788 a144 788 a145 788 a146 788 a147 788 ' +
    'a148 788 a149 788 a15 911 a150 788 a151 788 a152 788 a153 788 ' +
    'a154 788 a155 788 a156 788 a157 788 a158 788 a159 788 a16 933 ' +
    'a160 894 a161 838 a162 924 a163 1016 a164 458 a165 924 a166 918 ' +
    'a167 927 a168 928 a169 928 a17 945 a170 834 a171 873 a172 828 ' +
    'a173 924 a174 917 a175 930 a176 931 a177 463 a178 883 a179 836 ' +
    'a18 974 a180 867 a181 696 a182 874 a183 760 a184 946 a185 865 ' +
    'a186 967 a187 831 a188 873 a189 927 a19 755 a190 970 a191 918 ' +
    'a192 748 a193 836 a194 771 a195 888 a196 748 a197 771 a198 888 ' +
    'a199 867 a2 961 a20 846 a200 696 a201 874 a202 974 a203 762 a204 759 ' +
    'a205 509 a206 410 a21 762 a22 761 a23 571 a24 677 a25 763 a26 760 ' +
    'a27 759 a28 754 a29 786 a3 980 a30 788 a31 788 a32 790 a33 793 ' +
    'a34 794 a35 816 a36 823 a37 789 a38 841 a39 823 a4 719 a40 833 ' +
    'a41 816 a42 831 a43 923 a44 744 a45 723 a46 749 a47 790 a48 792 ' +
    'a49 695 a5 789 a50 776 a51 768 a52 792 a53 759 a54 707 a55 708 ' +
    'a56 682 a57 701 a58 826 a59 815 a6 494 a60 789 a61 789 a62 707 ' +
    'a63 687 a64 696 a65 689 a66 786 a67 787 a68 713 a69 791 a7 552 ' +
    'a70 785 a71 791 a72 873 a73 761 a74 762 a75 759 a76 892 a77 892 ' +
    'a78 788 a79 784 a8 537 a81 438 a82 138 a83 277 a84 415 a85 509 ' +
    'a86 410 a87 234 a88 234 a89 390 a9 577 a90 390 a91 276 a92 276 ' +
    'a93 317 a94 317 a95 334 a96 334 a97 392 a98 392 a99 668 space 278';

type
  TFaceData = record
    Name, Family: string;
    Bold, Italic, Ascent, Descent: Integer;
    Widths: string;
  end;

const
  FACES: array[0..13] of TFaceData = (
    (Name: 'Courier'; Family: 'Courier';
      Bold: 0; Italic: 0; Ascent: 629; Descent: -157;
      Widths: WID_COURIER),
    (Name: 'Courier-Bold'; Family: 'Courier';
      Bold: 1; Italic: 0; Ascent: 626; Descent: -142;
      Widths: WID_COURIER),
    (Name: 'Courier-Oblique'; Family: 'Courier';
      Bold: 0; Italic: 1; Ascent: 629; Descent: -157;
      Widths: WID_COURIER),
    (Name: 'Courier-BoldOblique'; Family: 'Courier';
      Bold: 1; Italic: 1; Ascent: 626; Descent: -142;
      Widths: WID_COURIER),
    (Name: 'Helvetica'; Family: 'Helvetica';
      Bold: 0; Italic: 0; Ascent: 718; Descent: -207;
      Widths: WID_HELVETICA),
    (Name: 'Helvetica-Bold'; Family: 'Helvetica';
      Bold: 1; Italic: 0; Ascent: 718; Descent: -207;
      Widths: WID_HELVETICA_BOLD),
    (Name: 'Helvetica-Oblique'; Family: 'Helvetica';
      Bold: 0; Italic: 1; Ascent: 718; Descent: -207;
      Widths: WID_HELVETICA),
    (Name: 'Helvetica-BoldOblique'; Family: 'Helvetica';
      Bold: 1; Italic: 1; Ascent: 718; Descent: -207;
      Widths: WID_HELVETICA_BOLD),
    (Name: 'Times-Roman'; Family: 'Times-Roman';
      Bold: 0; Italic: 0; Ascent: 683; Descent: -217;
      Widths: WID_TIMES_ROMAN),
    (Name: 'Times-Bold'; Family: 'Times-Roman';
      Bold: 1; Italic: 0; Ascent: 676; Descent: -205;
      Widths: WID_TIMES_BOLD),
    (Name: 'Times-Italic'; Family: 'Times-Roman';
      Bold: 0; Italic: 1; Ascent: 683; Descent: -205;
      Widths: WID_TIMES_ITALIC),
    (Name: 'Times-BoldItalic'; Family: 'Times-Roman';
      Bold: 1; Italic: 1; Ascent: 699; Descent: -205;
      Widths: WID_TIMES_BOLDITALIC),
    (Name: 'Symbol'; Family: 'Symbol';
      Bold: 0; Italic: 0; Ascent: 0; Descent: 0;
      Widths: WID_SYMBOL),
    (Name: 'ZapfDingbats'; Family: 'ZapfDingbats';
      Bold: 0; Italic: 0; Ascent: 0; Descent: 0;
      Widths: WID_ZAPFDINGBATS));
