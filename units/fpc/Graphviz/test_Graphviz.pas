program test_Graphviz;

{ Console test runner for Graphviz. The text is compared with the package
  graphviz 0.21 (src/graphviz_goldens.py). Pictures are drawn only if the
  program dot is installed.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, Graphviz;

{$I graphviz_goldens.inc}

var
  F: TStringArray;

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  for J := 1 to Length(F[I]) div 2 do
    Result := Result + Chr(StrToInt('$' + System.Copy(F[I], 2 * J, 2)));
end;

procedure DoNetwork;
var
  G: TDigraph;
  Name: string;
begin
  G := TDigraph.Create('', 'My Network');
  for Name in TStringArray.Create('core', 'distribution', 'access1',
    'access2') do
    G.Node(Name);
  G.Edge('core', 'distribution');
  G.Edge('distribution', 'access1');
  G.Edge('distribution', 'access2');
  TestKit.CheckStr(B(1), G.Source, 'a network');
  G.Clear;
  TestKit.CheckStr('// My Network'#10'digraph {'#10'}'#10, G.Source, 'Clear');
  G.Free;
end;

procedure DoAll;
var
  G, S: TGraph;
begin
  G := TGraph.Create('cluster test', '', 'dot', True);
  G.Attr(agNode, ['shape', 'box']);
  G.Attr(agGraph, ['size', '50 30', 'rankdir', 'LR']);
  G.Attr(agPlain, ['rank', 'same']);
  G.Attr(agEdge, ['color', '#ff0000']);
  G.Attr(agEdge, []);
  G.Node('a', 'A label', ['shape', 'box', 'fontsize', '10']);
  G.Node('b', '', ['label', '']);
  G.Edge('a:p:n', 'b', '2x10G', ['style', 'dashed']);
  G.Edges(['a', 'b', 'b', 'r6-edge']);
  S := TGraph.Create('cluster_0', 'inside');
  S.Node('c', Graphviz.NoHtml('<c>'));
  G.Subgraph(S);
  S.Free;
  S := TGraph.Create;
  S.Attr(agPlain, ['rank', 'same']);
  S.Node('d');
  G.Subgraph(S);
  S.Free;
  TestKit.CheckStr(B(1), G.Source, 'every statement');
  G.Free;
end;

procedure RunGoldens;
var
  I: Integer;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    case F[0] of
      'quote':
        begin
          TestKit.CheckStr(B(2), Graphviz.Quote(B(1)), 'Quote ' + B(1));
          TestKit.CheckStr(B(3), Graphviz.Quote(Graphviz.NoHtml(B(1))),
            'NoHtml ' + B(1));
          TestKit.CheckStr(B(4), Graphviz.Quote(Graphviz.Escape(B(1))),
            'Escape ' + B(1));
        end;
      'edge': TestKit.CheckStr(B(2), Graphviz.QuoteEdge(B(1)),
        'QuoteEdge ' + B(1));
      'network': DoNetwork;
      'all': DoAll;
    end;
  end;
end;

{ the message of what goes wrong }
function ErrorOf(Which: Integer): string;
var
  G, Other: TDot;
begin
  Result := '';
  G := TDigraph.Create;
  Other := TGraph.Create('', '', 'dot', True);
  try
    try
      case Which of
        0: G.Node('a', '', ['shape']);
        1: G.Edges(['a', 'b', 'c']);
        2: G.Subgraph(Other);
        3: Other.Subgraph(Other);
        4: G.Pipe('svg -o /tmp/x');
        5: G.Pipe('');
        6:
          begin
            G.Engine := 'a b';
            G.Pipe;
          end;
        7: TDotSource.FromFile('/no/such/file.gv').Free;
      end;
    except
      on E: Exception do
        Result := E.Message;
    end;
  finally
    G.Free;
    Other.Free;
  end;
end;

procedure TestErrors;
const
  EXPECTED: array[0..7] of string = (
    'attributes are names and values: one is missing',
    'an edge has two ends: one is missing',
    'a graph and its subgraph must be of one kind',
    'subgraphs cannot be strict',
    'unknown format: svg -o /tmp/x',
    'the format is missing',
    'unknown engine: a b',
    'cannot read /no/such/file.gv');
var
  I: Integer;
begin
  for I := 0 to High(EXPECTED) do
    TestKit.CheckStr(EXPECTED[I], ErrorOf(I), 'error ' + IntToStr(I));
end;

procedure TestPictures;
var
  G: TDigraph;
  S: TDotSource;
  Name, Picture, Got: string;
begin
  G := TDigraph.Create('My_Network');
  G.Edge('Client', 'r6-edge');
  Name := GetTempFileName('', 'gv');
  G.Save(Name);
  S := TDotSource.FromFile(Name);
  TestKit.CheckStr(G.Source, S.Source, 'Save and FromFile');
  S.Free;
  S := TDotSource.Create('graph { a }');
  TestKit.CheckStr('graph { a }'#10, S.Source, 'a line has an end');
  S.Free;
  if Graphviz.GraphvizFound then
  begin
    Got := G.Pipe;
    TestKit.Check(Pos('<svg', Got) > 0, 'Pipe');
    TestKit.Check(Pos('r6&#45;edge', Got) > 0, 'its nodes');
    G.Engine := 'neato';
    Picture := G.Render(Name, 'png');
    TestKit.CheckStr(Name + '.png', Picture, 'Render');
    TestKit.CheckBool(True, FileExists(Picture), 'the picture');
    TestKit.CheckBool(True, FileExists(Name), 'the source');
    G.Render(Name, 'png', True);
    TestKit.CheckBool(False, FileExists(Name), 'Cleanup');
    DeleteFile(Picture);
    S := TDotSource.Create('nonsense');
    Got := '';
    try
      S.Pipe;
    except
      on E: EGraphvizError do
        Got := E.Message;
    end;
    TestKit.Check(Pos('syntax error', Got) > 0, 'the words of dot');
    S.Free;
  end
  else
  begin
    WriteLn('  dot is not installed: pictures are left out');
    Got := '';
    try
      G.Pipe;
    except
      on E: EGraphvizNotFound do
        Got := E.Message;
    end;
    TestKit.Check(Got <> '', 'dot is missing');
    DeleteFile(Name);
  end;
  G.Free;
end;

begin
  RunGoldens;
  TestErrors;
  TestPictures;
  Halt(TestKit.TestFinish);
end.
