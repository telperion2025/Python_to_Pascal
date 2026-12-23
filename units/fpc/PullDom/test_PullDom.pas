program test_PullDom;

{ Console test runner for PullDom. The steps and their answers are those
  of real CPython 3.12 (src/pulldom_goldens.py): an event is shown as
  TOKEN:what, with the toxml() of its node when the event is taken, and
  consecutive CHARACTERS events as one. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, StringX, TestKit, ServerKit,
  Expat, Sax, Minidom, PullDom;

{$I pulldom_goldens.inc}

function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
end;

function ErrorText(E: Exception): string;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
end;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
end;

function Show(Node: TDomNode): string;
begin
  if Node.NodeType = DOCUMENT_NODE then
    Result := '#document'
  else
    Result := Node.ToXml;
end;

function OptInt(const S: string): Integer;
begin
  if S = '-' then
    Result := 0
  else
    Result := StrToInt(S);
end;

{ the events of a stream, as Runner.events shows them }
function Events(St: TDOMEventStream; const Expand: string;
  HasExpand: Boolean): string;
var
  Tokens, Whats: TStringList;
  Ev: TPullEvent;
  I: Integer;
begin
  Tokens := TStringList.Create;
  Whats := TStringList.Create;
  try
    try
      while St.Next(Ev) do
      begin
        if (Ev.Token = EVT_CHARACTERS) and (Tokens.Count > 0) and
          (Tokens[Tokens.Count - 1] = EVT_CHARACTERS) then
        begin
          Whats[Whats.Count - 1] := Whats[Whats.Count - 1] +
            TText(Ev.Node).Data;
          Continue;
        end;
        if Ev.Token = EVT_CHARACTERS then
        begin
          Tokens.Add(Ev.Token);
          Whats.Add(TText(Ev.Node).Data);
          Continue;
        end;
        if HasExpand and (Ev.Token = EVT_START_ELEMENT) and
          (TElement(Ev.Node).TagName = Expand) then
        begin
          St.ExpandNode(Ev.Node);
          Tokens.Add('EXPANDED');
          Whats.Add(Show(Ev.Node));
          Continue;
        end;
        Tokens.Add(Ev.Token);
        Whats.Add(Show(Ev.Node));
      end;
    except
      on E: Exception do
      begin
        Tokens.Add('!');
        Whats.Add(ErrorText(E));
      end;
    end;
    Result := '';
    for I := 0 to Tokens.Count - 1 do
    begin
      if I > 0 then
        Result := Result + ' ';
      if Tokens[I] = '!' then
        Result := Result + '! ' + Whats[I]
      else
        Result := Result + Tokens[I] + ':' + R(Whats[I]);
    end;
  finally
    Whats.Free;
    Tokens.Free;
  end;
end;

function DoEvents(const A: TStringArray): string;
var
  St: TDOMEventStream;
begin
  St := PullDom.ParseString(KitArg(A, 0));
  try
    Result := Events(St, KitArg(A, 1, '-'), KitArg(A, 1, '-') <> '-');
  finally
    St.Free;
  end;
end;

function DoFile(const A: TStringArray): string;
var
  Path, Data, First, Second, Ex: string;
  F: TFileStream;
  St: TDOMEventStream;
  B: TIOBase;
  Bs: Integer;
begin
  Path := GetTempFileName('', 'pulldom');
  Data := A[0];
  F := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  try
    Bs := OptInt(KitArg(A, 1, '-'));
    Ex := KitArg(A, 2, '-');
    St := PullDom.Parse(Path, nil, Bs);
    try
      First := Events(St, Ex, Ex <> '-');
    finally
      St.Free;
    end;
    B := OpenBinary(Path, 'rb');
    try
      St := PullDom.Parse(B, nil, Bs);
      try
        Second := Events(St, Ex, Ex <> '-');
      finally
        St.Free;
      end;
    finally
      B.Free;
    end;
    if First = Second then
      Result := First + ' / same'
    else
      Result := First + ' / ' + Second;
  finally
    DeleteFile(Path);
  end;
end;

function DoBytes(const A: TStringArray): string;
var
  B: TBytesIO;
  St: TDOMEventStream;
begin
  B := TBytesIO.Create(BytesOf(A[0]));
  try
    St := PullDom.Parse(B, nil, OptInt(KitArg(A, 1, '-')));
    try
      Result := Events(St, '', False);
    finally
      St.Free;
    end;
  finally
    B.Free;
  end;
end;

function DoParser(const A: TStringArray): string;
var
  P: TXMLReader;
  St: TDOMEventStream;
begin
  P := MakeParser;
  try
    St := PullDom.ParseString(A[0], P);
    try
      Result := Events(St, '', False);
    finally
      St.Free;
    end;
  finally
    P.Free;
  end;
end;

function DoSax2Dom(const A: TStringArray): string;
var
  H: TSAX2DOM;
  P: TXMLReader;
begin
  H := TSAX2DOM.Create;
  P := MakeParser;
  try
    P.SetFeature(feature_namespaces, KitArg(A, 1, '1') = '1');
    P.SetContentHandler(H);
    try
      Sax.ParseStringBytes(A[0], H);
    except
      on E: Exception do
        Exit(ErrorText(E));
    end;
    if H.Document <> nil then
      Result := H.Document.ToXml
    else
      Result := 'None';
  finally
    P.Free;
    H.Free;
  end;
end;

function DoPull(const A: TStringArray): string;
var
  St: TDOMEventStream;
  Last: TDomNode;
  Ev: TPullEvent;
  I: Integer;
  Rest: string;
begin
  St := PullDom.ParseString(A[0]);
  try
    Last := nil;
    Result := '';
    for I := 1 to StrToInt(A[1]) do
    begin
      if not St.GetEvent(Ev) then
      begin
        Result := Result + 'None ';
        Break;
      end;
      Result := Result + Ev.Token + ' ';
      if Ev.Token = EVT_START_ELEMENT then
        Last := Ev.Node;
    end;
    if Last <> nil then
    begin
      St.ExpandNode(Last);
      Result := Result + Last.ToXml + ' ';
    end;
    Rest := '';
    while St.Next(Ev) do
    begin
      if Rest <> '' then
        Rest := Rest + ',';
      Rest := Rest + Ev.Token;
    end;
    Result := Result + 'rest=' + Rest;
  finally
    St.Free;
  end;
end;

function DoHandler(const A: TStringArray): string;
var
  H: TPullDOM;
  P: TXMLReader;
  Cell: TPullCell;
begin
  H := TPullDOM.Create;
  P := MakeParser;
  try
    P.SetFeature(feature_namespaces, KitArg(A, 1, '1') = '1');
    P.SetContentHandler(H);
    try
      TIncrementalParser(P).Feed(A[0]);
      TIncrementalParser(P).Close;
    except
      on E: Exception do
        Exit(ErrorText(E));
    end;
    Result := '';
    Cell := H.FirstEvent.Next;
    while Cell <> nil do
    begin
      if Result <> '' then
        Result := Result + ' ';
      Result := Result + Cell.Event.Token + ':';
      if Cell.Event.Node <> nil then
        Result := Result + R(Show(Cell.Event.Node))
      else
        Result := Result + 'None';
      Cell := Cell.Next;
    end;
  finally
    P.Free;
    H.Free;
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
begin
  Result := '';
  if Verb = '' then
  else if Verb = 'events' then
    Result := DoEvents(A)
  else if Verb = 'file' then
    Result := DoFile(A)
  else if Verb = 'bytes' then
    Result := DoBytes(A)
  else if Verb = 'parser' then
    Result := DoParser(A)
  else if Verb = 'sax2dom' then
    Result := DoSax2Dom(A)
  else if Verb = 'pull' then
    Result := DoPull(A)
  else if Verb = 'handler' then
    Result := DoHandler(A)
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

begin
  KitRun(STEPS, @Step, @ErrorText);
  Halt(TestFinish);
end.
