program test_ElemTree;

{ Console test runner for ElemTree. Expected values from real
  CPython 3.12 xml.etree.ElementTree (probed 2026-12-11).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, ElemTree;

var
  R, E1, E2: TElement;
  All: TElementArray;
  EMsg: string;
  Caught: Boolean;
  Names, Vals: TStringArray;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function TagsOf(const A: TElementArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + A[I].Tag;
  end;
end;

begin
  { parse + structure }
  R := ParseXmlString('<root a="1" b="2">text<child x="9">inner<sub/>tail1</child>mid<empty/>tail2<?pi data?><!-- comment --><child>second</child></root>');
  CheckStr('root', R.Tag, 'root tag golden');
  CheckStr('text', R.Text, 'root text golden');
  CheckInt(3, R.Len, 'root len golden');
  CheckStr('1', R.AttribGet('a'), 'attrib golden');
  R.AttribKeys(Names);
  CheckStrArray(['a', 'b'], Names, 'attrib order golden');
  CheckStr('inner', R.ChildAt(0).Text, 'child text golden');
  CheckStr('mid', R.ChildAt(0).Tail, 'child tail golden');
  CheckStr('sub', R.ChildAt(0).ChildAt(0).Tag, 'nested tag golden');
  CheckStr('tail1', R.ChildAt(0).ChildAt(0).Tail, 'nested tail golden');
  CheckStr('tail2', R.ChildAt(1).Tail, 'empty tail golden');
  CheckInt(0, R.ChildAt(2).Len, 'second child len golden');

  { find family }
  CheckStr('inner', R.FindPath('child').Text, 'find golden');
  All := R.FindAllPath('child');
  CheckInt(2, Length(All), 'findall count golden');
  CheckStr('second', All[1].Text, 'findall second golden');
  CheckStr('sub', R.FindPath('child/sub').Tag, 'find nested golden');
  CheckInt(1, Length(R.FindAllPath('.//sub')), 'find desc golden');
  CheckStr('inner', R.FindPath('child[@x=''9'']').Text,
    'find attr eq golden');
  CheckStr('inner', R.FindPath('child[@x]').Text,
    'find attr exists golden');
  CheckInt(3, Length(R.FindAllPath('*')), 'find wildcard golden');
  Check(R.FindPath('.') = R, 'find dot self golden');
  CheckStr('inner', R.FindPath('./child').Text, 'find dot-slash golden');
  Check(R.FindPath('nope') = nil, 'find missing nil golden');
  CheckInt(0, Length(R.FindAllPath('nope')), 'findall missing golden');
  CheckStr('inner', R.FindText('child'), 'findtext golden');
  CheckStr('D', R.FindText('nope', 'D'), 'findtext default golden');
  Check(R.FindPath('child[@x=''8'']') = nil,
    'find attr mismatch golden');

  ResetCatch;
  try R.FindPath('child[text()=''second'']');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('invalid predicate', EMsg, 'text() predicate msg golden');
  ResetCatch;
  try R.FindPath('/child');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cannot use absolute path on element', EMsg,
    'absolute path msg golden');

  { position + child predicates }
  R.Free;
  R := ParseXmlString('<r><a>one</a><a>two</a><b x="1"><c>deep</c></b><b x="2"/></r>');
  CheckStr('two', R.FindPath('a[2]').Text, 'position pred golden');
  CheckStr('1', R.FindPath('b[c]').AttribGet('x'),
    'child-exists pred golden');
  All := R.IterAll();
  CheckStr('r,a,a,b,c,b', TagsOf(All), 'iter all golden');
  All := R.IterAll('a');
  CheckInt(2, Length(All), 'iter tag count golden');
  R.Free;

  { build + serialize }
  E1 := NewElementAttribs('new', ['k'], ['v']);
  E2 := NewSubElement(E1, 'kid');
  E2.Text := 't';
  CheckStr('<new k="v"><kid>t</kid></new>',
    ElementToString(E1), 'build tostring golden');
  Check(E1.RemoveChild(E2), 'remove child golden');
  CheckStr('<new k="v" />', ElementToString(E1),
    'after remove tostring golden');
  E2.Free;
  E1.AttribSet('k2', 'v2');
  CheckStr('v2', E1.AttribGet('k2'), 'attrib set golden');
  E1.InsertChild(99, NewElement('z'));
  CheckStr('z', E1.ChildAt(-1).Tag, 'insert clamp golden');
  E1.Free;

  { short_empty_elements=False }
  R := ParseXmlString('<a><b/></a>');
  CheckStr('<a><b></b></a>',
    ElementToString(R, 'unicode', False), 'not short empty golden');
  CheckStr('<a><b /></a>', ElementToString(R),
    'short empty golden');
  R.Free;

  { serialization of the big example }
  R := ParseXmlString('<root a="1" b="2">text<child x="9">inner<sub/>tail1</child>mid<empty/>tail2<?pi data?><!-- comment --><child>second</child></root>');
  CheckStr('<root a="1" b="2">text<child x="9">inner<sub />tail1</child>mid<empty />tail2<child>second</child></root>',
    ElementToString(R), 'roundtrip tostring golden');
  R.Free;

  { entities, CDATA, attr entities }
  R := ParseXmlString('<a>&amp;&lt;&#65;&#x42;</a>');
  CheckStr('&<AB', R.Text, 'entity refs golden');
  R.Free;
  R := ParseXmlString('<a><![CDATA[x<&]]></a>');
  CheckStr('x<&', R.Text, 'cdata golden');
  CheckStr('<a>x&lt;&amp;</a>', ElementToString(R),
    'cdata reserialize golden');
  R.Free;
  R := ParseXmlString('<a x="&quot;q&quot;"/>');
  CheckStr('"q"', R.AttribGet('x'), 'attr entities golden');
  R.Free;
  R := ParseXmlString('<r><a/>tail&amp;&lt;</r>');
  CheckStr('tail&<', R.ChildAt(0).Tail, 'tail entity golden');
  R.Free;

  { namespaces }
  ResetNamespaces;
  R := ParseXmlString('<root xmlns="http://ex.com/ns" xmlns:p="http://ex.com/p"><p:item>1</p:item><item>2</item></root>');
  CheckStr('{http://ex.com/ns}root', R.Tag, 'ns root tag golden');
  R.AttribKeys(Names);
  CheckInt(0, Length(Names), 'ns xmlns not attrib golden');
  CheckStr('2', R.FindPath('{http://ex.com/ns}item').Text,
    'ns find expanded golden');
  CheckStr('1', R.FindPathNs('p:item', ['p'], ['http://ex.com/p']).Text,
    'ns find prefix golden');
  CheckStr('<ns0:root xmlns:ns0="http://ex.com/ns" xmlns:ns1="http://ex.com/p"><ns1:item>1</ns1:item><ns0:item>2</ns0:item></ns0:root>',
    ElementToString(R), 'ns tostring golden');
  RegisterNamespace('p', 'http://ex.com/p');
  CheckStr('<ns0:root xmlns:ns0="http://ex.com/ns" xmlns:p="http://ex.com/p"><p:item>1</p:item><ns0:item>2</ns0:item></ns0:root>',
    ElementToString(R), 'ns tostring registered golden');
  ResetCatch;
  try RegisterNamespace('ns0', 'http://x/');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Prefix format reserved for internal use', EMsg,
    'register ns0 msg golden');
  R.Free;
  ResetNamespaces;

  { us-ascii + declaration }
  R := ParseXmlString('<a>café</a>');
  CheckStr('<a>caf&#233;</a>', ElementToString(R, 'us-ascii'),
    'us-ascii escape golden');
  CheckStr('<a>café</a>', ElementToString(R, 'utf-8'),
    'utf-8 passthrough golden');
  CheckStr('<?xml version=''1.0'' encoding=''utf-8''?>' + #10 + '<a>x</a>',
    ElementToString(ParseXmlString('<a>x</a>'), 'utf-8', True, True),
    'xml declaration golden');
  R.Free;

  { parse errors (expat-style positions) }
  ResetCatch;
  try ParseXmlString('<a></b>');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EParseError:mismatched tag: line 1, column 5', EMsg,
    'mismatched tag msg golden');
  ResetCatch;
  try ParseXmlString('hello');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('syntax error: line 1, column 0', EMsg, 'junk msg golden');
  ResetCatch;
  try ParseXmlString('<a/><b/>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('junk after document element: line 1, column 4', EMsg,
    'two roots msg golden');
  ResetCatch;
  try ParseXmlString('<a>&nope;</a>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('undefined entity: line 1, column 3', EMsg,
    'undefined entity msg golden');
  ResetCatch;
  try ParseXmlString('<a><b>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('no element found: line 1, column 6', EMsg,
    'unclosed msg golden');
  ResetCatch;
  try ParseXmlString('<a x=1/>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('not well-formed (invalid token): line 1, column 5', EMsg,
    'bad attr msg golden');
  ResetCatch;
  try ParseXmlString('<a x="1" x="2"/>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('duplicate attribute: line 1, column 9', EMsg,
    'dup attr msg golden');
  ResetCatch;
  try ParseXmlString('');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('no element found: line 1, column 0', EMsg,
    'empty input msg golden');
  ResetCatch;
  try ParseXmlString('<a>x & y</a>');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('not well-formed (invalid token): line 1, column 6', EMsg,
    'bare amp msg golden');

  { declaration + doctype tolerated }
  R := ParseXmlString('<?xml version="1.0"?><a/>');
  CheckStr('a', R.Tag, 'decl parse golden');
  R.Free;
  R := ParseXmlString('<!DOCTYPE a><a/>');
  CheckStr('a', R.Tag, 'doctype parse golden');
  R.Free;

  { remove missing raises }
  R := ParseXmlString('<a><b/></a>');
  ResetCatch;
  try R.RemoveChild(NewElement('q'));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('list.remove(x): x not in list', EMsg,
    'remove missing msg golden');
  R.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
