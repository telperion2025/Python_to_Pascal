unit HtmlEntities;

{ HtmlEntities - Free Pascal port of Python's html.entities module.

  GENERATED FILE: produced by src/html_entities.py from CPython 3.12.13
  Lib/html/entities.py. Do not edit by hand.

  name2codepoint, codepoint2name and entitydefs are dictionaries in Python.
  Here they are functions that are False where Python has a KeyError, and
  ENTITY_NAMES with ENTITY_CODES has their items in the same order. Html5 is
  the dictionary html5, whose table is in HtmlTables: its keys have the
  semicolon, and some names are there without it as well. Texts are
  UTF-8. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

const
  ENTITY_COUNT = 252;
  ENTITY_NAMES: array[0..ENTITY_COUNT - 1] of string = (
    'AElig', 'Aacute', 'Acirc', 'Agrave', 'Alpha', 'Aring', 'Atilde', 'Auml',
    'Beta', 'Ccedil', 'Chi', 'Dagger', 'Delta', 'ETH', 'Eacute', 'Ecirc',
    'Egrave', 'Epsilon', 'Eta', 'Euml', 'Gamma', 'Iacute', 'Icirc', 'Igrave',
    'Iota', 'Iuml', 'Kappa', 'Lambda', 'Mu', 'Ntilde', 'Nu', 'OElig',
    'Oacute', 'Ocirc', 'Ograve', 'Omega', 'Omicron', 'Oslash', 'Otilde',
    'Ouml', 'Phi', 'Pi', 'Prime', 'Psi', 'Rho', 'Scaron', 'Sigma', 'THORN',
    'Tau', 'Theta', 'Uacute', 'Ucirc', 'Ugrave', 'Upsilon', 'Uuml', 'Xi',
    'Yacute', 'Yuml', 'Zeta', 'aacute', 'acirc', 'acute', 'aelig', 'agrave',
    'alefsym', 'alpha', 'amp', 'and', 'ang', 'aring', 'asymp', 'atilde',
    'auml', 'bdquo', 'beta', 'brvbar', 'bull', 'cap', 'ccedil', 'cedil',
    'cent', 'chi', 'circ', 'clubs', 'cong', 'copy', 'crarr', 'cup', 'curren',
    'dArr', 'dagger', 'darr', 'deg', 'delta', 'diams', 'divide', 'eacute',
    'ecirc', 'egrave', 'empty', 'emsp', 'ensp', 'epsilon', 'equiv', 'eta',
    'eth', 'euml', 'euro', 'exist', 'fnof', 'forall', 'frac12', 'frac14',
    'frac34', 'frasl', 'gamma', 'ge', 'gt', 'hArr', 'harr', 'hearts',
    'hellip', 'iacute', 'icirc', 'iexcl', 'igrave', 'image', 'infin', 'int',
    'iota', 'iquest', 'isin', 'iuml', 'kappa', 'lArr', 'lambda', 'lang',
    'laquo', 'larr', 'lceil', 'ldquo', 'le', 'lfloor', 'lowast', 'loz', 'lrm',
    'lsaquo', 'lsquo', 'lt', 'macr', 'mdash', 'micro', 'middot', 'minus',
    'mu', 'nabla', 'nbsp', 'ndash', 'ne', 'ni', 'not', 'notin', 'nsub',
    'ntilde', 'nu', 'oacute', 'ocirc', 'oelig', 'ograve', 'oline', 'omega',
    'omicron', 'oplus', 'or', 'ordf', 'ordm', 'oslash', 'otilde', 'otimes',
    'ouml', 'para', 'part', 'permil', 'perp', 'phi', 'pi', 'piv', 'plusmn',
    'pound', 'prime', 'prod', 'prop', 'psi', 'quot', 'rArr', 'radic', 'rang',
    'raquo', 'rarr', 'rceil', 'rdquo', 'real', 'reg', 'rfloor', 'rho', 'rlm',
    'rsaquo', 'rsquo', 'sbquo', 'scaron', 'sdot', 'sect', 'shy', 'sigma',
    'sigmaf', 'sim', 'spades', 'sub', 'sube', 'sum', 'sup', 'sup1', 'sup2',
    'sup3', 'supe', 'szlig', 'tau', 'there4', 'theta', 'thetasym', 'thinsp',
    'thorn', 'tilde', 'times', 'trade', 'uArr', 'uacute', 'uarr', 'ucirc',
    'ugrave', 'uml', 'upsih', 'upsilon', 'uuml', 'weierp', 'xi', 'yacute',
    'yen', 'yuml', 'zeta', 'zwj', 'zwnj'
  );
  ENTITY_CODES: array[0..ENTITY_COUNT - 1] of Integer = (
    198, 193, 194, 192, 913, 197, 195, 196, 914, 199, 935, 8225, 916, 208,
    201, 202, 200, 917, 919, 203, 915, 205, 206, 204, 921, 207, 922, 923, 924,
    209, 925, 338, 211, 212, 210, 937, 927, 216, 213, 214, 934, 928, 8243,
    936, 929, 352, 931, 222, 932, 920, 218, 219, 217, 933, 220, 926, 221, 376,
    918, 225, 226, 180, 230, 224, 8501, 945, 38, 8743, 8736, 229, 8776, 227,
    228, 8222, 946, 166, 8226, 8745, 231, 184, 162, 967, 710, 9827, 8773, 169,
    8629, 8746, 164, 8659, 8224, 8595, 176, 948, 9830, 247, 233, 234, 232,
    8709, 8195, 8194, 949, 8801, 951, 240, 235, 8364, 8707, 402, 8704, 189,
    188, 190, 8260, 947, 8805, 62, 8660, 8596, 9829, 8230, 237, 238, 161, 236,
    8465, 8734, 8747, 953, 191, 8712, 239, 954, 8656, 955, 9001, 171, 8592,
    8968, 8220, 8804, 8970, 8727, 9674, 8206, 8249, 8216, 60, 175, 8212, 181,
    183, 8722, 956, 8711, 160, 8211, 8800, 8715, 172, 8713, 8836, 241, 957,
    243, 244, 339, 242, 8254, 969, 959, 8853, 8744, 170, 186, 248, 245, 8855,
    246, 182, 8706, 8240, 8869, 966, 960, 982, 177, 163, 8242, 8719, 8733,
    968, 34, 8658, 8730, 9002, 187, 8594, 8969, 8221, 8476, 174, 8971, 961,
    8207, 8250, 8217, 8218, 353, 8901, 167, 173, 963, 962, 8764, 9824, 8834,
    8838, 8721, 8835, 185, 178, 179, 8839, 223, 964, 8756, 952, 977, 8201,
    254, 732, 215, 8482, 8657, 250, 8593, 251, 249, 168, 978, 965, 252, 8472,
    958, 253, 165, 255, 950, 8205, 8204
  );

{ the character that a name of HTML 4 stands for, as in 'amp' }
function Name2Codepoint(const Name: string; out Codepoint: Integer): Boolean;
{ the name of a character }
function Codepoint2Name(Codepoint: Integer; out Name: string): Boolean;
{ the same as Name2Codepoint, with the character as a text }
function EntityDefs(const Name: string; out Text: string): Boolean;
{ the text for a name of HTML 5, as in 'amp;' }
function Html5(const Name: string; out Text: string): Boolean;

implementation

uses
  HtmlTables;

{ chr() }
function CharText(Codepoint: Integer): string;
begin
  if Codepoint < $80 then
    Result := Chr(Codepoint)
  else if Codepoint < $800 then
    Result := Chr($C0 or (Codepoint shr 6)) +
      Chr($80 or (Codepoint and $3F))
  else if Codepoint < $10000 then
    Result := Chr($E0 or (Codepoint shr 12)) +
      Chr($80 or ((Codepoint shr 6) and $3F)) +
      Chr($80 or (Codepoint and $3F))
  else
    Result := Chr($F0 or (Codepoint shr 18)) +
      Chr($80 or ((Codepoint shr 12) and $3F)) +
      Chr($80 or ((Codepoint shr 6) and $3F)) +
      Chr($80 or (Codepoint and $3F));
end;

function Name2Codepoint(const Name: string; out Codepoint: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to ENTITY_COUNT - 1 do
    if ENTITY_NAMES[I] = Name then
    begin
      Codepoint := ENTITY_CODES[I];
      Exit(True);
    end;
  Codepoint := 0;
  Result := False;
end;

function Codepoint2Name(Codepoint: Integer; out Name: string): Boolean;
var
  I: Integer;
begin
  { no character has two names }
  for I := 0 to ENTITY_COUNT - 1 do
    if ENTITY_CODES[I] = Codepoint then
    begin
      Name := ENTITY_NAMES[I];
      Exit(True);
    end;
  Name := '';
  Result := False;
end;

function EntityDefs(const Name: string; out Text: string): Boolean;
var
  Codepoint: Integer;
begin
  Text := '';
  Result := Name2Codepoint(Name, Codepoint);
  if Result then
    Text := CharText(Codepoint);
end;

function Html5(const Name: string; out Text: string): Boolean;
var
  Lo, Hi, Mid, I: Integer;
begin
  Text := '';
  { the names are sorted by their bytes }
  Lo := 0;
  Hi := HTML5_COUNT;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if HTML5_NAMES[Mid] < Name then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := (Lo < HTML5_COUNT) and (HTML5_NAMES[Lo] = Name);
  if Result then
    for I := HTML5_STARTS[Lo] to HTML5_STARTS[Lo + 1] - 1 do
      Text := Text + CharText(HTML5_CPS[I]);
end;

end.
