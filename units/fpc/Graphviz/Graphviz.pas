unit Graphviz;

{ Graphviz - graphs in the DOT language, and pictures of them by the programs
  of Graphviz. Port of the package graphviz 0.21 by Sebastian Bank (MIT
  license, see NOTICE.md).

    G := TDigraph.Create('My_Network');
    G.Node('core', 'Core switch', ['shape', 'box']);
    G.Edge('core', 'access1', '1G');
    G.Render('network.gv', 'svg');

  Node, Edge and the others write lines of DOT; Source is the whole text.
  Render and Pipe run the program dot (or another engine), which has to be
  installed.

  Differences from graphviz:
  - Attributes are given as names and values that follow each other,
    ['shape', 'box', 'color', 'red'], and written in this order. The Python
    package sorts those that it gets as keywords.
  - A string without a label or a comment is '', so an empty label has to be
    given among the attributes: ['label', ''].
  - NoHtml and Escape mark a text with a character in front that is not
    written, where Python has a class of strings.
  Not here: view, unflatten, the switches renderer and formatter, Jupyter. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Subprocess, Shutil;

type
  { dot failed; the message is what it wrote }
  EGraphvizError = class(Exception);
  { graphviz.ExecutableNotFound }
  EGraphvizNotFound = class(EGraphvizError);

  { the statements that Attr sets something for; agPlain is a statement of
    its own, as rank=same }
  TAttrTarget = (agPlain, agGraph, agNode, agEdge);

  { graphviz.Source: DOT that exists already }
  TDotSource = class
  private
    FText: string;
    FEngine: string;
  protected
    function GetSource: string; virtual;
  public
    constructor Create(const Text: string; const AEngine: string = 'dot');
    { graphviz.Source.from_file }
    constructor FromFile(const FileName: string;
      const AEngine: string = 'dot');
    procedure Save(const FileName: string);
    { writes the source to FileName and the picture beside it, as
      FileName.Format, whose name is returned. With Cleanup the source is
      deleted }
    function Render(const FileName: string; const Format: string = 'pdf';
      Cleanup: Boolean = False): string;
    { the picture itself }
    function Pipe(const Format: string = 'svg'): string;
    property Source: string read GetSource;
    { dot, neato, fdp, sfdp, circo, twopi, osage or patchwork }
    property Engine: string read FEngine write FEngine;
  end;

  { what TGraph and TDigraph have in common }
  TDot = class(TDotSource)
  private
    FName, FComment: string;
    FStrict: Boolean;
    FBody: TStringArray;
    function Text(IsSubgraph: Boolean): string;
  protected
    function GetSource: string; override;
    class function Directed: Boolean; virtual; abstract;
  public
    { a strict graph draws several edges between two nodes as one }
    constructor Create(const AName: string = ''; const AComment: string = '';
      const AEngine: string = 'dot'; AStrict: Boolean = False);
    procedure Node(const Name: string; const ALabel: string = '');
    procedure Node(const Name, ALabel: string;
      const Attributes: array of string);
    { the ends may be written as node:port:compass }
    procedure Edge(const Tail, Head: string; const ALabel: string = '');
    procedure Edge(const Tail, Head, ALabel: string;
      const Attributes: array of string);
    { tails and heads that follow each other }
    procedure Edges(const Ends: array of string);
    procedure Attr(Target: TAttrTarget; const Attributes: array of string);
    { adds a copy of what Graph holds now; one whose name begins with
      cluster is drawn in a box }
    procedure Subgraph(Graph: TDot);
    procedure Clear;
    { lines of DOT, each with its end }
    property Body: TStringArray read FBody write FBody;
    property Name: string read FName write FName;
    property Comment: string read FComment write FComment;
  end;

  TGraph = class(TDot)
  protected
    class function Directed: Boolean; override;
  end;

  TDigraph = class(TDot)
  protected
    class function Directed: Boolean; override;
  end;

{ a name or a value as DOT has it, in quotes if they are needed }
function Quote(const Text: string): string;
{ the end of an edge: node:port:compass }
function QuoteEdge(const Text: string): string;
{ <...> is text and not HTML }
function NoHtml(const Text: string): string;
{ the same, and backslashes stand for themselves }
function Escape(const Text: string): string;
{ whether the program dot is installed }
function GraphvizFound: Boolean;

implementation

const
  { stands before a text that is not HTML }
  PLAIN = #1;

function NoHtml(const Text: string): string;
begin
  Result := PLAIN + Text;
end;

function Escape(const Text: string): string;
begin
  Result := NoHtml(Text.Replace('\', '\\'));
end;

{ letters, digits and _, or a number }
function IsValidId(const S: string): Boolean;
var
  I, Digits, Dots: Integer;
begin
  if S = '' then
    Exit(False);
  if S[1] in ['a'..'z', 'A'..'Z', '_'] then
  begin
    for I := 2 to Length(S) do
      if not (S[I] in ['a'..'z', 'A'..'Z', '_', '0'..'9']) then
        Exit(False);
    Exit(True);
  end;
  Digits := 0;
  Dots := 0;
  for I := 1 + Ord(S[1] = '-') to Length(S) do
    case S[I] of
      '0'..'9': Inc(Digits);
      '.': Inc(Dots);
    else
      Exit(False);
    end;
  Result := (Digits > 0) and (Dots <= 1);
end;

function IsKeyword(const S: string): Boolean;
begin
  case LowerCase(S) of
    'node', 'edge', 'graph', 'digraph', 'subgraph', 'strict': Result := True;
  else
    Result := False;
  end;
end;

function Quote(const Text: string): string;
var
  S: string;
  I, Slashes: Integer;
begin
  S := Text;
  if (S <> '') and (S[1] = PLAIN) then
    Delete(S, 1, 1)
  else if (Length(S) >= 2) and (S[1] = '<') and (S[Length(S)] = '>') then
    Exit(S);
  if IsValidId(S) and not IsKeyword(S) then
    Exit(S);
  Result := '"';
  Slashes := 0;
  for I := 1 to Length(S) do
  begin
    { \" is the same as " }
    if (S[I] = '"') and not Odd(Slashes) then
      Result := Result + '\';
    if S[I] = '\' then
      Inc(Slashes)
    else
      Slashes := 0;
    Result := Result + S[I];
  end;
  Result := Result + '"';
end;

function QuoteEdge(const Text: string): string;
var
  S, Port: string;
  P: SizeInt;
begin
  P := Pos(':', Text);
  if P = 0 then
    Exit(Quote(Text));
  Result := Quote(System.Copy(Text, 1, P - 1));
  S := System.Copy(Text, P + 1, MaxInt);
  if S = '' then
    Exit;
  P := Pos(':', S);
  if P = 0 then
    P := Length(S) + 1;
  Port := Quote(System.Copy(S, 1, P - 1));
  Result := Result + ':' + Port;
  S := System.Copy(S, P + 1, MaxInt);
  if S <> '' then
    Result := Result + ':' + S;
end;

{ name=value name=value }
function AttributeText(const ALabel: string;
  const Attributes: array of string): string;
var
  I: Integer;
begin
  if Odd(Length(Attributes)) then
    raise EPyValueError.Create('attributes are names and values: one is '
      + 'missing');
  Result := '';
  if ALabel <> '' then
    Result := 'label=' + Quote(ALabel);
  for I := 0 to Length(Attributes) div 2 - 1 do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + Quote(Attributes[2 * I]) + '=';
    Result := Result + Quote(Attributes[2 * I + 1]);
  end;
end;

{ the same in brackets, if there are any }
function AttributeList(const ALabel: string;
  const Attributes: array of string): string;
begin
  Result := AttributeText(ALabel, Attributes);
  if Result <> '' then
    Result := ' [' + Result + ']';
end;

{ ---- Pictures ---- }

constructor TDotSource.Create(const Text: string; const AEngine: string);
begin
  inherited Create;
  FText := Text;
  { as graphviz does }
  if (FText <> '') and (FText[Length(FText)] <> #10) then
    FText := FText + #10;
  FEngine := AEngine;
end;

function ReadAll(const FileName: string): string;
var
  F: THandle;
begin
  Result := '';
  F := FileOpen(FileName, fmOpenRead or fmShareDenyNone);
  if F = THandle(-1) then
    raise EGraphvizError.CreateFmt('cannot read %s', [FileName]);
  try
    SetLength(Result, FileSeek(F, Int64(0), fsFromEnd));
    FileSeek(F, Int64(0), fsFromBeginning);
    if Result <> '' then
      SetLength(Result, FileRead(F, Result[1], Length(Result)));
  finally
    FileClose(F);
  end;
end;

constructor TDotSource.FromFile(const FileName, AEngine: string);
begin
  Create(ReadAll(FileName), AEngine);
end;

function TDotSource.GetSource: string;
begin
  Result := FText;
end;

procedure TDotSource.Save(const FileName: string);
var
  F: THandle;
  Text: string;
begin
  Text := Source;
  F := FileCreate(FileName);
  if F = THandle(-1) then
    raise EGraphvizError.CreateFmt('cannot write %s', [FileName]);
  try
    if (Text <> '') and (FileWrite(F, Text[1], Length(Text)) <> Length(Text))
      then
      raise EGraphvizError.CreateFmt('cannot write %s', [FileName]);
  finally
    FileClose(F);
  end;
end;

function GraphvizFound: Boolean;
begin
  Result := Shutil.Which('dot') <> '';
end;

{ runs dot and returns what it writes }
function RunDot(const Arguments: array of string; const Input: string;
  HasInput: Boolean): string;
var
  Command: TStringArray;
  Options: TRunOptions;
  Done: TCompletedProcess;
  Program_: string;
  I: Integer;
begin
  Program_ := Shutil.Which('dot');
  if Program_ = '' then
    raise EGraphvizNotFound.Create('the program dot of Graphviz was not '
      + 'found in the PATH');
  Command := nil;
  SetLength(Command, Length(Arguments) + 1);
  Command[0] := Program_;
  for I := 0 to High(Arguments) do
    Command[I + 1] := Arguments[I];
  Options := Subprocess.RunOptions;
  Options.CaptureOutput := True;
  Options.Input := Input;
  Options.HasInput := HasInput;
  Done := Subprocess.Run(Subprocess.ArgsOf(Command), Options);
  try
    if Done.ReturnCode <> 0 then
      raise EGraphvizError.Create(Trim(Done.Stderr));
    Result := Done.Stdout;
  finally
    Done.Free;
  end;
end;

{ letters, digits, : and _, so that nothing else reaches the command }
procedure CheckWord(const S, What: string);
var
  C: Char;
begin
  for C in S do
    if not (C in ['a'..'z', 'A'..'Z', '0'..'9', ':', '_', '.']) then
      raise EPyValueError.CreateFmt('unknown %s: %s', [What, S]);
  if S = '' then
    raise EPyValueError.CreateFmt('the %s is missing', [What]);
end;

function TDotSource.Render(const FileName, Format: string; Cleanup: Boolean):
  string;
begin
  CheckWord(Format, 'format');
  CheckWord(FEngine, 'engine');
  Save(FileName);
  Result := FileName + '.' + Format;
  RunDot(['-K' + FEngine, '-T' + Format, '-o' + Result, FileName], '', False);
  if Cleanup then
    DeleteFile(FileName);
end;

function TDotSource.Pipe(const Format: string): string;
begin
  CheckWord(Format, 'format');
  CheckWord(FEngine, 'engine');
  Result := RunDot(['-K' + FEngine, '-T' + Format], Source, True);
end;

{ ---- Writing DOT ---- }

constructor TDot.Create(const AName, AComment, AEngine: string;
  AStrict: Boolean);
begin
  inherited Create('', AEngine);
  FName := AName;
  FComment := AComment;
  FStrict := AStrict;
end;

procedure TDot.Clear;
begin
  FBody := nil;
end;

procedure AddLine(var Body: TStringArray; const Line: string);
begin
  System.Insert(#9 + Line + #10, Body, Length(Body));
end;

procedure TDot.Node(const Name, ALabel: string);
begin
  Node(Name, ALabel, []);
end;

procedure TDot.Node(const Name, ALabel: string;
  const Attributes: array of string);
begin
  AddLine(FBody, Quote(Name) + AttributeList(ALabel, Attributes));
end;

procedure TDot.Edge(const Tail, Head, ALabel: string);
begin
  Edge(Tail, Head, ALabel, []);
end;

procedure TDot.Edge(const Tail, Head, ALabel: string;
  const Attributes: array of string);
var
  Line: string;
begin
  Line := QuoteEdge(Tail);
  if Directed then
    Line := Line + ' -> '
  else
    Line := Line + ' -- ';
  Line := Line + QuoteEdge(Head);
  AddLine(FBody, Line + AttributeList(ALabel, Attributes));
end;

procedure TDot.Edges(const Ends: array of string);
var
  I: Integer;
begin
  if Odd(Length(Ends)) then
    raise EPyValueError.Create('an edge has two ends: one is missing');
  for I := 0 to Length(Ends) div 2 - 1 do
    Edge(Ends[2 * I], Ends[2 * I + 1]);
end;

procedure TDot.Attr(Target: TAttrTarget; const Attributes: array of string);
const
  TARGETS: array[TAttrTarget] of string = ('', 'graph', 'node', 'edge');
begin
  if Length(Attributes) = 0 then
    Exit;
  if Target = agPlain then
    AddLine(FBody, AttributeText('', Attributes))
  else
    AddLine(FBody, TARGETS[Target] + AttributeList('', Attributes));
end;

procedure TDot.Subgraph(Graph: TDot);
var
  Line: string;
begin
  if Graph.Directed <> Directed then
    raise EPyValueError.Create('a graph and its subgraph must be of one '
      + 'kind');
  if Graph.FStrict then
    raise EPyValueError.Create('subgraphs cannot be strict');
  for Line in Graph.Text(True).TrimRight([#10]).Split([#10]) do
    AddLine(FBody, Line);
end;

function TDot.Text(IsSubgraph: Boolean): string;
var
  Head: string;
begin
  Head := '';
  if FName <> '' then
    Head := Quote(FName) + ' ';
  if IsSubgraph then
  begin
    if FName <> '' then
      Head := 'subgraph ' + Head;
  end
  else if Directed then
    Head := 'digraph ' + Head
  else
    Head := 'graph ' + Head;
  if FStrict then
    Head := 'strict ' + Head;
  Result := '';
  if FComment <> '' then
    Result := '// ' + FComment + #10;
  Result := Result + Head + '{'#10 + string.Join('', FBody) + '}'#10;
end;

function TDot.GetSource: string;
begin
  Result := Text(False);
end;

class function TGraph.Directed: Boolean;
begin
  Result := False;
end;

class function TDigraph.Directed: Boolean;
begin
  Result := True;
end;

end.
