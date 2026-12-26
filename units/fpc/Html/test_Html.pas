program test_Html;

{ Console test runner for Html. Expected values from real
  CPython 3.12 html.escape/html.unescape output on 2026-12-11.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Md5, PyErrors, Html, HtmlTables, HtmlEntities;

var
  PassCount, FailCount, I: Integer;
  Text: string;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

{ the tables of html.entities; the digests come from CPython 3.12.13 }
procedure TestEntities;
var
  I, Code: Integer;
  Lines, Name, Text: string;
begin
  Lines := '';
  for I := 0 to ENTITY_COUNT - 1 do
  begin
    if I > 0 then
      Lines := Lines + #10;
    Check(HtmlEntities.Name2Codepoint(ENTITY_NAMES[I], Code) and
      HtmlEntities.EntityDefs(ENTITY_NAMES[I], Text) and
      HtmlEntities.Codepoint2Name(ENTITY_CODES[I], Name),
      ENTITY_NAMES[I] + ' is there');
    Lines := Lines + Format('%s %d %s %s', [ENTITY_NAMES[I], Code, Text,
      Name]);
  end;
  CheckStr('f537ed51693ccbbd690ffcc8cfd6fb1a',
    Md5.MD5Print(Md5.MD5String(Lines)), 'all names of HTML 4');
  Lines := '';
  for I := 0 to HTML5_COUNT - 1 do
  begin
    if I > 0 then
      Lines := Lines + #10;
    Check(HtmlEntities.Html5(HTML5_NAMES[I], Text), HTML5_NAMES[I]);
    Lines := Lines + HTML5_NAMES[I] + ' ' + Text;
  end;
  CheckStr('593a0f1c40bbccaf0f0cb4462eb3ba39',
    Md5.MD5Print(Md5.MD5String(Lines)), 'all names of HTML 5');
  { a KeyError in Python }
  Check(not HtmlEntities.Name2Codepoint('AMP', Code), 'AMP');
  Check(not HtmlEntities.EntityDefs('amp;', Text), 'amp;');
  Check(not HtmlEntities.Codepoint2Name(65, Name), 'the letter A');
  Check(not HtmlEntities.Html5('zzz;', Text), 'zzz;');
  Check(not HtmlEntities.Html5('', Text), 'no name');
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('&lt;a href=&quot;x&quot;&gt;&amp;&#x27;&lt;/a&gt;', HtmlEscape('<a href="x">&''</a>', true), 'escape case 0 golden');
  CheckStr('&lt;a href="x"&gt;&amp;''&lt;/a&gt;', HtmlEscape('<a href="x">&''</a>', false), 'escape case 1 golden');
  CheckStr('plain', HtmlEscape('plain', true), 'escape case 2 golden');
  CheckStr('&amp;lt;already&amp;gt;', HtmlEscape('&lt;already&gt;', true), 'escape case 3 golden');
  CheckStr('&quot;quoted&quot; &#x27;single&#x27;', HtmlEscape('"quoted" ''single''', true), 'escape case 4 golden');
  CheckStr('"quoted" ''single''', HtmlEscape('"quoted" ''single''', false), 'escape case 5 golden');
  CheckStr('', HtmlEscape('', true), 'escape case 6 golden');
  CheckStr('a &amp; b &lt; c &gt; d', HtmlEscape('a & b < c > d', true), 'escape case 7 golden');
  CheckStr('h' + Chr(195) + Chr(169) + 'llo &lt;w' + Chr(195) + Chr(182) + 'rld&gt;', HtmlEscape('h' + Chr(195) + Chr(169) + 'llo <w' + Chr(195) + Chr(182) + 'rld>', true), 'escape case 8 golden');
  CheckStr('<a> & A B &unknown; ' + Chr(194) + Chr(172) + 'it;', HtmlUnescape('&lt;a&gt; &amp; &#65; &#x42; &unknown; &notit;'), 'unescape case 0 golden');
  CheckStr('&', HtmlUnescape('&amp;'), 'unescape case 1 golden');
  CheckStr('&', HtmlUnescape('&amp'), 'unescape case 2 golden');
  CheckStr('&x', HtmlUnescape('&ampx'), 'unescape case 3 golden');
  CheckStr('&', HtmlUnescape('&AMP;'), 'unescape case 4 golden');
  CheckStr('&Amp;', HtmlUnescape('&Amp;'), 'unescape case 5 golden');
  CheckStr('A', HtmlUnescape('&#65;'), 'unescape case 6 golden');
  CheckStr('A', HtmlUnescape('&#65'), 'unescape case 7 golden');
  CheckStr('A', HtmlUnescape('&#x41;'), 'unescape case 8 golden');
  CheckStr('A', HtmlUnescape('&#X41'), 'unescape case 9 golden');
  CheckStr('AZ', HtmlUnescape('&#x41Z'), 'unescape case 10 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), HtmlUnescape('&#0;'), 'unescape case 11 golden');
  CheckStr(Chr(13), HtmlUnescape('&#13;'), 'unescape case 12 golden');
  CheckStr(Chr(226) + Chr(130) + Chr(172), HtmlUnescape('&#128;'), 'unescape case 13 golden');
  CheckStr(Chr(194) + Chr(129), HtmlUnescape('&#129;'), 'unescape case 14 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), HtmlUnescape('&#xD800;'), 'unescape case 15 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), HtmlUnescape('&#x110000;'), 'unescape case 16 golden');
  CheckStr('', HtmlUnescape('&#1;'), 'unescape case 17 golden');
  CheckStr('', HtmlUnescape('&#11;'), 'unescape case 18 golden');
  CheckStr('', HtmlUnescape('&#xFDD0;'), 'unescape case 19 golden');
  CheckStr('', HtmlUnescape('&#xFFFE;'), 'unescape case 20 golden');
  CheckStr('', HtmlUnescape('&#x7F;'), 'unescape case 21 golden');
  CheckStr(Chr(197) + Chr(184), HtmlUnescape('&#x9F;'), 'unescape case 22 golden');
  CheckStr(Chr(239) + Chr(191) + Chr(189), HtmlUnescape('&#99999999999999999999;'), 'unescape case 23 golden');
  CheckStr('&#x;', HtmlUnescape('&#x;'), 'unescape case 24 golden');
  CheckStr(Chr(226) + Chr(136) + Chr(137), HtmlUnescape('&notin;'), 'unescape case 25 golden');
  CheckStr(Chr(194) + Chr(172), HtmlUnescape('&not'), 'unescape case 26 golden');
  CheckStr(Chr(194) + Chr(189), HtmlUnescape('&frac12;'), 'unescape case 27 golden');
  CheckStr(Chr(226) + Chr(137) + Chr(130) + Chr(204) + Chr(184), HtmlUnescape('&NotEqualTilde;'), 'unescape case 28 golden');
  CheckStr('&unknown;', HtmlUnescape('&unknown;'), 'unescape case 29 golden');
  CheckStr('&;', HtmlUnescape('&;'), 'unescape case 30 golden');
  CheckStr('& ', HtmlUnescape('& '), 'unescape case 31 golden');
  CheckStr('a & b', HtmlUnescape('a & b'), 'unescape case 32 golden');
  CheckStr('&', HtmlUnescape('&'), 'unescape case 33 golden');
  CheckStr(Chr(240) + Chr(159) + Chr(152) + Chr(128), HtmlUnescape('&#x1F600;'), 'unescape case 34 golden');
  CheckStr(Chr(240) + Chr(159) + Chr(152) + Chr(128), HtmlUnescape('&#128512;'), 'unescape case 35 golden');
  CheckStr('<', HtmlUnescape('&lt'), 'unescape case 36 golden');
  CheckStr(Chr(194) + Chr(169), HtmlUnescape('&copy'), 'unescape case 37 golden');
  CheckStr(Chr(194) + Chr(169), HtmlUnescape('&copy;'), 'unescape case 38 golden');
  CheckStr(Chr(194) + Chr(174), HtmlUnescape('&reg'), 'unescape case 39 golden');
  CheckStr(Chr(195) + Chr(169), HtmlUnescape('&eacute;'), 'unescape case 40 golden');
  CheckStr('&#;', HtmlUnescape('&#;'), 'unescape case 41 golden');
  CheckStr('&#xZZ;', HtmlUnescape('&#xZZ;'), 'unescape case 42 golden');
  CheckStr(Chr(12) + 'a;', HtmlUnescape('&#12a;'), 'unescape case 43 golden');
  CheckStr('x &thy; y ' + Chr(226) + Chr(129) + Chr(159) + Chr(226) + Chr(128) + Chr(138) + ' z', HtmlUnescape('x &thy; y &ThickSpace; z'), 'unescape case 44 golden');
  CheckStr('&am', HtmlUnescape('&am'), 'unescape case 45 golden');
  CheckStr('&a', HtmlUnescape('&a'), 'unescape case 46 golden');
  CheckStr('&aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa', HtmlUnescape('&aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'), 'unescape case 47 golden');
  CheckStr('tab' + Chr(9) + '&after', HtmlUnescape('tab' + Chr(9) + '&after'), 'unescape case 48 golden');
  CheckStr('multi' + Chr(10) + 'line & text', HtmlUnescape('multi' + Chr(10) + 'line &amp; text'), 'unescape case 49 golden');
  CheckStr('a<b> & "q" ''x''', HtmlUnescape(HtmlEscape('a<b> & "q" ''x''')), 'round trip golden');

  { a name has at most 32 characters, whatever their bytes }
  Text := '';
  for I := 1 to 31 do
    Text := Text + #$C3#$A9;
  CheckStr('&' + Text + ';&', Html.HtmlUnescape('&' + Text + ';&amp;'),
    'long name golden');
  CheckStr(#$C2#$AC + Copy(Text, 1, 56) + ';', Html.HtmlUnescape('&not' +
    Copy(Text, 1, 56) + ';'), 'prefix of a long name golden');
  Text := '';
  try
    Html.HtmlUnescape('&#' + StringOfChar('0', 4301) + ';');
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  CheckStr('Exceeds the limit (4300 digits) for integer string conversion: ' +
    'value has 4301 digits; use sys.set_int_max_str_digits() to increase ' +
    'the limit', Text, 'too many digits golden');

  TestEntities;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
