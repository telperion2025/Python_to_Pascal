program test_SoupX;

{ Compares SoupX with what Beautiful Soup makes of the same pages
  (soupx_goldens.inc) and checks searching and changing. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, PyErrors, TestKit, SoupX;

{$I soupx_goldens.inc}

const
  { the page of the documentation of Beautiful Soup }
  DORMOUSE = 0;
  RACES =
    '<table><thead><tr><th></th>' +
    '<th data-title="&lt;strong&gt;ALICANTE - CAPE TOWN">LEG 1</th>' +
    '<th>TOTAL</th></tr></thead><tbody>' +
    '<tr class="ranking-item"><td class="ranking-position">3</td>' +
    '<td class="ranking-avatar"><img src="..."></td>' +
    '<td class="ranking-team"> Dongfeng Race Team</td>' +
    '<td class="ranking-number">2</td>' +
    '<td class="ranking-number" data-title="<b>x</b>"><a href="/en">8</a>' +
    '<div class="status-dot"></div></td></tr></tbody></table>';

function Numbers(Soup: TBeautifulSoup; const Found: TSoupNodeList): string;
var
  Node, Tag: TSoupNode;
  N: Integer;
begin
  Result := '';
  for Node in Found do
  begin
    N := 0;
    for Tag in Soup.FindAll(SoupX.AnyValue) do
    begin
      if Tag = Node then
        Break;
      Inc(N);
    end;
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + IntToStr(N);
  end;
end;

procedure TestPages;
var
  I, J: Integer;
  Soup: TBeautifulSoup;
  What, Got: string;
begin
  for I := 0 to High(SOUP_GOLDENS) do
  begin
    What := 'page ' + IntToStr(I);
    Soup := SoupX.Parse(SOUP_GOLDENS[I].Page);
    try
      with SOUP_GOLDENS[I] do
      begin
        TestKit.CheckStr(Plain, Soup.Decode, What + ' decode');
        TestKit.CheckStr(Html, Soup.Decode(sfHtml), What + ' html');
        TestKit.CheckStr(Html5, Soup.Decode(sfHtml5), What + ' html5');
        TestKit.CheckStr(Raw, Soup.Decode(sfNone), What + ' raw');
        TestKit.CheckStr(Pretty, Soup.Prettify, What + ' prettify');
        TestKit.CheckStr(Text, Soup.GetText, What + ' text');
        TestKit.CheckStr(Strings, Soup.GetText('|', True),
          What + ' stripped');
      end;
      for J := 0 to High(SOUP_SELECTORS) do
      begin
        try
          Got := Numbers(Soup, Soup.Select(SOUP_SELECTORS[J]));
        except
          on ESoupSelectorError do
            Got := 'error';
        end;
        TestKit.CheckStr(SOUP_SELECTED[I, J], Got,
          What + ' select ' + SOUP_SELECTORS[J]);
      end;
    finally
      Soup.Free;
    end;
  end;
end;

function HasClassButNoId(Node: TSoupNode): Boolean;
begin
  Result := Node.HasAttr('class') and not Node.HasAttr('id');
end;

procedure TestFind;
var
  Soup: TBeautifulSoup;
  P, A: TSoupNode;
begin
  Soup := SoupX.Parse(SOUP_GOLDENS[DORMOUSE].Page);
  try
    TestKit.CheckStr('<title>The Dormouse''s story</title>',
      Soup.Tag('title').Decode, 'soup.title');
    TestKit.CheckStr('title', Soup.Tag('title').Name, 'name');
    TestKit.CheckStr('head', Soup.Tag('title').Parent.Name, 'parent');
    TestKit.CheckStr('The Dormouse''s story', Soup.Tag('title').OnlyString,
      'string');
    TestKit.CheckStr('The Dormouse''s story', Soup.Tag('p').OnlyString,
      'string goes down');
    TestKit.Check(Soup.Tag('html').OnlyText = nil, 'no only string');
    TestKit.CheckStr('title', Soup.Tag('p')['class'], 'class');
    TestKit.Check(Soup.Tag('table') = nil, 'nothing');
    TestKit.CheckInt(3, Length(Soup.FindAll('a')), 'find_all a');
    TestKit.CheckInt(2, Length(Soup.FindAll('a', [], 2)), 'limit');
    TestKit.CheckInt(0, Length(Soup.FindAll('title', [], 0, False)),
      'not recursive');
    TestKit.CheckInt(1, Length(Soup.FindAll('html', [], 0, False)),
      'recursive=False');
    TestKit.CheckStr('0 1 2 3 4 6 7 8', Numbers(Soup,
      Soup.FindAll(SoupX.OneOf(['html', 'head', 'title', 'body', 'p', 'a']),
      [], 8)), 'list and limit');
    TestKit.CheckStr('3 5', Numbers(Soup,
      Soup.FindAll(SoupX.Matching('^b'))), 'pattern');
    TestKit.CheckStr('0 2', Numbers(Soup,
      Soup.FindAll(SoupX.Matching('t'), [], 2)), 'pattern inside');
    TestKit.CheckStr('4 6 10', Numbers(Soup, Soup.FindAll(@HasClassButNoId)),
      'function');
    TestKit.CheckStr('4', Numbers(Soup,
      Soup.FindAll(@HasClassButNoId, 1)), 'function with limit');
    TestKit.CheckStr('4', Numbers(Soup, Soup.FindAll('p',
      [SoupX.CssClass('title')])), 'class');
    TestKit.CheckStr('8', Numbers(Soup, Soup.FindAll(SoupX.Everything,
      [SoupX.Id('link2')])), 'id');
    TestKit.CheckStr('7 8 9', Numbers(Soup, Soup.FindAll(SoupX.Everything,
      [SoupX.Attr('id', SoupX.AnyValue)])), 'id=True');
    TestKit.CheckStr('4 6 10', Numbers(Soup, Soup.FindAll('p',
      [SoupX.Attr('id', SoupX.Missing)])), 'id=None');
    TestKit.CheckStr('7', Numbers(Soup, Soup.FindAll(SoupX.Everything,
      [SoupX.Attr('href', SoupX.Matching('elsie')), SoupX.Id('link1')])),
      'two attributes');
    TestKit.CheckStr('9', Numbers(Soup, Soup.FindAll('a',
      [SoupX.CssClass('sister big')])), 'whole class');
    TestKit.CheckStr('', Numbers(Soup, Soup.FindAll('a',
      [SoupX.CssClass('big sister')])), 'whole class in another order');
    TestKit.CheckStr('4 9', Numbers(Soup, Soup.FindAll(SoupX.Everything,
      [SoupX.CssClass(SoupX.OneOf(['title', 'big']))])), 'one of');
    TestKit.CheckStr('7', Numbers(Soup, Soup.FindAll('a', [], 'Elsie')),
      'string');
    TestKit.CheckInt(1, Length(Soup.FindAllText('Elsie')), 'text');
    TestKit.CheckInt(3, Length(Soup.FindAllText(
      SoupX.OneOf(['Tillie', 'Elsie', 'Lacie']))), 'texts');
    TestKit.CheckInt(2, Length(Soup.FindAllText(
      SoupX.Matching('Dormouse'))), 'text pattern');
    TestKit.CheckInt(1, Length(Soup.FindAllText(
      SoupX.Matching('Dormouse'), 1)), 'text limit');

    A := Soup.FindText('Lacie');
    TestKit.Check(A.Kind = skText, 'a text');
    TestKit.CheckStr('8', Numbers(Soup, A.FindParents('a')), 'parents');
    TestKit.CheckStr('6', Numbers(Soup, A.FindParents('p')), 'parents p');
    TestKit.Check(A.FindParent('p', [SoupX.CssClass('title')]) = nil,
      'no such parent');
    TestKit.CheckStr('body', A.FindParent(SoupX.OneOf(['html', 'body'])).Name,
      'nearest parent');
    TestKit.CheckInt(5, Length(A.Parents), 'all parents');
    A := Soup.Tag('a');
    TestKit.CheckStr('8 9', Numbers(Soup, A.FindNextSiblings('a')),
      'next siblings');
    TestKit.CheckStr(',' + #10, A.NextSibling.Text, 'next sibling');
    TestKit.CheckStr('link2', A.FindNextSibling('a')['id'], 'find next');
    TestKit.CheckStr('link3', A.FindNextSibling('a',
      [SoupX.CssClass('big')])['id'], 'find next with class');
    A := Soup.Find(SoupX.Everything, [SoupX.Id('link3')]);
    TestKit.CheckStr('8 7', Numbers(Soup, A.FindPreviousSiblings('a')),
      'previous siblings');
    TestKit.CheckStr('link2', A.FindPreviousSibling('a')['id'],
      'find previous sibling');
    TestKit.Check(Soup.Tag('html').FindPreviousSibling('p') = nil,
      'no previous');
    P := Soup.Find('p', [SoupX.CssClass('story')]);
    TestKit.CheckStr('4', Numbers(Soup, P.FindAllPrevious('p')),
      'all previous');
    TestKit.CheckStr('title', P.FindPrevious('title').Name, 'previous');
    TestKit.CheckStr('...', P.FindNext('p').OnlyString, 'next');
    TestKit.CheckStr('7 8 9 10', Numbers(Soup,
      P.FindAllNext(SoupX.AnyValue)), 'all next');
    TestKit.CheckStr('Elsie', P.Contents[1].NextElement.Text, 'next element');
    TestKit.Check(P.Contents[2].PreviousElement = P.Contents[1].Contents[0],
      'previous element');
    TestKit.Check(P.PreviousElement.PreviousElement.Text =
      'The Dormouse''s story', 'previous element goes down');
    TestKit.CheckInt(1, Soup.Tag('html').SourceLine, 'line of html');
    TestKit.CheckInt(3, Soup.Tag('p').SourceLine, 'line');
    TestKit.CheckInt(17, Soup.Tag('b').SourcePos, 'column');

    TestKit.Check(A.Matches('p > .big'), 'matches');
    TestKit.Check(not A.Matches('p'), 'does not match');
    TestKit.CheckStr('story', A.Closest('p, body')['class'], 'closest');
    TestKit.Check(A.Closest('table') = nil, 'closest: nothing');
    TestKit.Check(Soup.SelectOne('.big') = A, 'select_one');
    TestKit.Check(Soup.SelectOne('.small') = nil, 'select_one: nothing');
    TestKit.CheckInt(2, Length(Soup.Select('a', 2)), 'select with limit');
    TestKit.CheckStr('7 8 9', Numbers(Soup, P.Select(':scope > a')),
      'scope');
    TestKit.CheckStr('7 8 9', Numbers(Soup, P.Select('body a')),
      'names outside of the scope');
  finally
    Soup.Free;
  end;
end;

procedure TestAttributes;
var
  Soup: TBeautifulSoup;
  Tag: TSoupNode;
  Raised: Boolean;
begin
  Soup := SoupX.Parse('<a class="x y" id="1" href="u">t</a>');
  try
    Tag := Soup.Tag('a');
    TestKit.CheckStrArray(['x', 'y'], Tag.GetAttrList('class'), 'words');
    TestKit.CheckStrArray(['1'], Tag.GetAttrList('id'), 'one value');
    TestKit.CheckInt(0, Length(Tag.GetAttrList('rel')), 'no value');
    TestKit.CheckStr('-', Tag.GetAttr('rel', '-'), 'default');
    TestKit.CheckInt(3, Length(Tag.Attrs), 'attributes');
    Raised := False;
    try
      Tag['rel'];
    except
      on E: EPyKeyError do
        Raised := True;
    end;
    TestKit.Check(Raised, 'KeyError');
    Tag['id'] := 'a&"b"';
    Tag['class'] := 'p q';
    Tag['new'] := '';
    TestKit.CheckStr('<a class="p q" href="u" id=''a&amp;"b"'' new="">t</a>',
      Tag.Decode, 'changed');
    TestKit.Check(Tag.Matches('.q'), 'class set as one text');
    Tag.SetAttrList('class', ['k', 'l']);
    Tag.DeleteAttr('id');
    Tag.DeleteAttr('id');
    Tag.DeleteAttr('new');
    Tag.Name := 'b';
    TestKit.CheckStr('<b class="k l" href="u">t</b>', Soup.Decode,
      'attributes deleted');
  finally
    Soup.Free;
  end;
end;

procedure TestChange;
var
  Soup, Other: TBeautifulSoup;
  A, I, N: TSoupNode;
  List: TSoupNodeList;
  Raised: Boolean;
begin
  Soup := SoupX.Parse('<a href="u">I linked to <i>example.com</i></a>');
  try
    A := Soup.Tag('a');
    I := A.Tag('i').Extract;
    TestKit.CheckStr('<a href="u">I linked to </a>', Soup.Decode, 'extract');
    TestKit.Check(I.Parent = nil, 'no parent');
    TestKit.CheckStr('<i>example.com</i>', I.Decode, 'still there');
    A.Append(I);
    A.Append('!');
    TestKit.CheckStr('<a href="u">I linked to <i>example.com</i>!</a>',
      Soup.Decode, 'append');
    A.Insert(1, 'but <did> ');
    TestKit.CheckStr('<a href="u">I linked to but &lt;did&gt; ' +
      '<i>example.com</i>!</a>', Soup.Decode, 'insert');
    TestKit.CheckInt(4, A.ContentCount, 'four contents');
    A.Smooth;
    TestKit.CheckInt(3, A.ContentCount, 'smooth');
    TestKit.CheckInt(1, A.IndexOf(I), 'index');
    A.Insert(0, I);
    TestKit.CheckStr('<i>example.com</i>I linked to but &lt;did&gt; !',
      A.DecodeContents, 'moved to the start');
    A.Insert(2, I);
    TestKit.CheckStr('I linked to but &lt;did&gt; <i>example.com</i>!',
      A.DecodeContents, 'moved to the end');
    N := Soup.NewTag('b', ['id', 'n', 'class', 'c'], 'new');
    I.ReplaceWith(N);
    TestKit.CheckStr('I linked to but &lt;did&gt; ' +
      '<b class="c" id="n">new</b>!', A.DecodeContents, 'replace');
    N.InsertBefore(Soup.NewTag('br'));
    N.InsertAfter(Soup.NewString(' note ', skComment));
    TestKit.CheckStr('I linked to but &lt;did&gt; ' +
      '<br/><b class="c" id="n">new</b><!-- note -->!', A.DecodeContents,
      'before and after');
    N.Wrap(Soup.NewTag('div'));
    TestKit.CheckStr('<div><b class="c" id="n">new</b></div>',
      A.Tag('div').Decode, 'wrap');
    N.Append(I);
    N.Unwrap;
    TestKit.CheckStr('<div>new<i>example.com</i></div>', A.Tag('div').Decode,
      'unwrap');
    N := A.Clone;
    A.Clear;
    TestKit.CheckStr('<a href="u"></a>', Soup.Decode, 'clear');
    A.SetString('x > y');
    TestKit.CheckStr('<a href="u">x &gt; y</a>', Soup.Decode, 'string');
    TestKit.CheckStr('div', N.Tag('div').Name, 'the copy is there');
    A.ReplaceWith('plain');
    TestKit.CheckStr('plain', Soup.Decode, 'replaced by a text');

    Other := SoupX.Parse('<p>1</p><p>2</p>');
    try
      List := Other.FindAll('p');
      Soup.Append(List[1]);
      TestKit.CheckStr('plain<p>2</p>', Soup.Decode, 'from another page');
      TestKit.CheckStr('<p>1</p>', Other.Decode, 'gone there');
      Soup.Append(Other);
      TestKit.CheckStr('plain<p>2</p><p>1</p>', Soup.Decode, 'whole page');
    finally
      Other.Free;
    end;
    TestKit.CheckStr('plain<p>2</p><p>1</p>', Soup.Decode,
      'nodes stay when their first page is gone');
    List[0].Decompose;
    TestKit.Check(List[0].Decomposed and (Length(Soup.FindAll('p')) = 1),
      'decompose');

    N := Soup.Tag('p');
    Raised := False;
    try
      N.Append(N);
    except
      on E: EPyValueError do
        Raised := E.Message = 'Cannot insert a tag into itself.';
    end;
    TestKit.Check(Raised, 'into itself');
    Raised := False;
    try
      N.ReplaceWith(Soup);
    except
      on E: EPyValueError do
        Raised := E.Message = 'Cannot replace a Tag with its parent.';
    end;
    TestKit.Check(Raised, 'replace with parent');
    N.Extract;
    Raised := False;
    try
      N.ReplaceWith('x');
    except
      on E: EPyValueError do
        Raised := True;
    end;
    TestKit.Check(Raised, 'replace without parent');
  finally
    Soup.Free;
  end;
end;

{ the recipe of the Modern Python Cookbook that reads the results of a
  sailing race }
procedure TestRaces;
var
  Soup: TBeautifulSoup;
  Tag, Row, Cell: TSoupNode;
  Legs, Teams: string;
begin
  Soup := SoupX.Parse(RACES);
  try
    Legs := '';
    for Tag in Soup.Tag('table').Tag('thead').Tag('tr').FindAll('th') do
      Legs := Legs + '(' + Tag.OnlyString + ',' +
        Tag.GetAttr('data-title', 'None') + ')';
    TestKit.CheckStr('(,None)(LEG 1,<strong>ALICANTE - CAPE TOWN)' +
      '(TOTAL,None)', Legs, 'legs');
    Teams := '';
    for Row in Soup.Tag('table').Tag('tbody').FindAll('tr') do
      for Cell in Row.FindAll('td') do
        if Cell['class'] = 'ranking-team' then
          Teams := Teams + 'name:' + Cell.OnlyString
        else if Cell['class'] = 'ranking-number' then
          if Cell.OnlyText = nil then
            Teams := Teams + ';None'
          else
            Teams := Teams + ';' + Cell.OnlyString;
    TestKit.CheckStr('name: Dongfeng Race Team;2;None', Teams, 'teams');
  finally
    Soup.Free;
  end;
end;

procedure TestEscape;
begin
  TestKit.CheckStr('\31 23', SoupX.CssEscape('123'), 'digits');
  TestKit.CheckStr('-\31 b', SoupX.CssEscape('-1b'), 'dash and digit');
  TestKit.CheckStr('\-', SoupX.CssEscape('-'), 'dash');
  TestKit.CheckStr('a\.b\:c', SoupX.CssEscape('a.b:c'), 'signs');
  TestKit.CheckStr('\1f \a é', SoupX.CssEscape(#31#10'é'), 'controls');
end;

begin
  TestPages;
  TestFind;
  TestAttributes;
  TestChange;
  TestRaces;
  TestEscape;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
