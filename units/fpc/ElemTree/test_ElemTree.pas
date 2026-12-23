program test_ElemTree;

{ Console test runner for ElemTree. The steps and their answers are those
  of real CPython 3.12's pure-Python xml.etree.ElementTree
  (src/elementtree_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, StringX, Warnings, TestKit,
  ServerKit, Expat, ElemTree;

{$I elemtree_goldens.inc}

type
  { a target with every method, which records its calls }
  TLogTarget = class(TXmlTarget)
  public
    Log: TStringList;
    function Methods: TTargetMethods; override;
    function Start(const ATag: string;
      const Attrib: TStringArray): TElement; override;
    function EndTag(const ATag: string): TElement; override;
    procedure Data(const S: string); override;
    function Comment(const AText: TXmlStr): TElement; override;
    function PI(const Target: string; const AText: TXmlStr): TElement;
      override;
    procedure StartNs(const Prefix, Uri: string); override;
    procedure EndNs(const Prefix: string); override;
    procedure Doctype(const Name: string; const PubId: TXmlStr;
      const System: string); override;
    function Close: TElement; override;
  end;

  THooks = class
    procedure ShowWarning(const Rec: TWarningRecord);
  end;

var
  Names: TStringList;
  Pull: TXMLPullParser;
  TmpDir: string;
  Hooks: THooks;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
end;

function RX(const S: TXmlStr): string;
begin
  if S.Has then
    Result := PythonReprStr(S.S)
  else
    Result := 'None';
end;

function PairsRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  I := 0;
  while I < High(A) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + '(' + R(A[I]) + ', ' + R(A[I + 1]) + ')';
    Inc(I, 2);
  end;
  Result := '[' + Result + ']';
end;

function TLogTarget.Methods: TTargetMethods;
begin
  Result := [tmStart, tmEnd, tmData, tmComment, tmPI, tmStartNs, tmEndNs,
    tmDoctype, tmClose];
end;

function TLogTarget.Start(const ATag: string;
  const Attrib: TStringArray): TElement;
begin
  Log.Add('start ' + R(ATag) + ' ' + PairsRepr(Attrib));
  Result := nil;
end;

function TLogTarget.EndTag(const ATag: string): TElement;
begin
  Log.Add('end ' + R(ATag));
  Result := nil;
end;

procedure TLogTarget.Data(const S: string);
begin
  Log.Add('data ' + R(S));
end;

function TLogTarget.Comment(const AText: TXmlStr): TElement;
begin
  Log.Add('comment ' + RX(AText));
  Result := nil;
end;

function TLogTarget.PI(const Target: string;
  const AText: TXmlStr): TElement;
begin
  Log.Add('pi ' + R(Target) + ' ' + RX(AText));
  Result := nil;
end;

procedure TLogTarget.StartNs(const Prefix, Uri: string);
begin
  Log.Add('start_ns ' + R(Prefix) + ' ' + R(Uri));
end;

procedure TLogTarget.EndNs(const Prefix: string);
begin
  Log.Add('end_ns ' + R(Prefix));
end;

procedure TLogTarget.Doctype(const Name: string; const PubId: TXmlStr;
  const System: string);
begin
  Log.Add('doctype ' + R(Name) + ' ' + RX(PubId) + ' ' + R(System));
end;

function TLogTarget.Close: TElement;
begin
  Log.Add('close');
  Result := nil;
end;

procedure THooks.ShowWarning(const Rec: TWarningRecord);
begin
  KitPrint('warn: ' + Rec.CategoryName + ': ' + Rec.Message);
end;

function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if System.Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := System.Copy(E.ClassName, 8, MaxInt)
  else
    Result := E.ClassName;
end;

function ErrorText(E: Exception): string;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
  if E is EParseError then
    Result := Result + Format(' (code=%d position=(%d, %d))',
      [EParseError(E).Code, EParseError(E).Line, EParseError(E).Column]);
end;

{ ---- the named elements ---- }

procedure Keep(const Name: string; E: TElement);
var
  I: Integer;
begin
  { E is a reference that the table now holds }
  I := Names.IndexOf(Name);
  if I >= 0 then
  begin
    TElement(Names.Objects[I]).Release;
    Names.Delete(I);
  end;
  if E <> nil then
    Names.AddObject(Name, E);
end;

procedure KeepBorrowed(const Name: string; E: TElement);
begin
  if E <> nil then
    E.AddRef;
  Keep(Name, E);
end;

function El(const Name: string): TElement;
var
  I: Integer;
begin
  I := Names.IndexOf(Name);
  if I < 0 then
    raise Exception.Create('no element ' + Name);
  Result := TElement(Names.Objects[I]);
end;

procedure Drop;
var
  I: Integer;
begin
  FreeAndNil(Pull);
  for I := Names.Count - 1 downto 0 do
    TElement(Names.Objects[I]).Release;
  Names.Clear;
end;

function TagRepr(E: TElement): string;
begin
  if E = nil then
    Exit('None');
  case E.Kind of
    ekComment: Result := 'Comment';
    ekPI: Result := 'PI';
    ekNone: Result := 'None';
  else
    Result := R(E.Tag);
  end;
end;

procedure DescInto(E: TElement; Depth: Integer; var S: string);
var
  Pad: string;
  Ks, Vs: TStringArray;
  A: TStringArray;
  I: Integer;
begin
  Pad := StringOfChar(' ', 2 * Depth);
  E.AttribItems(Ks, Vs);
  A := nil;
  SetLength(A, 2 * Length(Ks));
  for I := 0 to High(Ks) do
  begin
    A[2 * I] := Ks[I];
    A[2 * I + 1] := Vs[I];
  end;
  if S <> '' then
    S := S + #10;
  S := S + Pad + TagRepr(E) + ' ' + PairsRepr(A) + ' ' + RX(E.TextValue) +
    ' ' + RX(E.TailValue);
  for I := 0 to E.Len - 1 do
    DescInto(E[I], Depth + 1, S);
end;

function Desc(E: TElement): string;
begin
  Result := '';
  DescInto(E, 0, Result);
end;

function Tags(const Es: TElementArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Es) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + TagRepr(Es[I]);
  end;
  Result := '[' + Result + ']';
end;

function Attrs(const S: string): TStringArray;
var
  Parts: TStringArray;
  P: string;
  K: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Parts := S.Split([',']);
  for P in Parts do
  begin
    K := Pos('=', P);
    SetLength(Result, Length(Result) + 2);
    Result[High(Result) - 1] := Copy(P, 1, K - 1);
    Result[High(Result)] := Copy(P, K + 1, MaxInt);
  end;
end;

function Decl(const S: string): TXmlDeclaration;
begin
  if S = '0' then
    Result := xdNo
  else if S = '1' then
    Result := xdYes
  else
    Result := xdDefault;
end;

function SliceBound(const S: string; None: Int64): Int64;
begin
  if S = '' then
    Result := None
  else
    Result := StrToInt64(S);
end;

function Elements(const A: TStringArray; From: Integer): TElementArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) - From);
  for I := From to High(A) do
    Result[I - From] := El(A[I]);
end;

{ ---- the verbs ---- }

function DoXml(const A: TStringArray; Bytes: Boolean): string;
var
  E: TElement;
begin
  Keep(A[0], nil);
  if Bytes then
    E := XMLBytes(KitArg(A, 1))
  else
    E := XML(KitArg(A, 1));
  Keep(A[0], E);
  Result := Desc(E);
end;

function DoFromList(const A: TStringArray): string;
var
  Parts: TStringArray;
  E: TElement;
begin
  Parts := Copy(A, 1, MaxInt);
  E := FromStringList(Parts);
  Keep(A[0], E);
  Result := Desc(E);
end;

function DoTarget(const Text: string): string;
var
  T: TLogTarget;
  P: TXMLParser;
  Res: string;
  I: Integer;
begin
  T := TLogTarget.Create;
  T.Log := TStringList.Create;
  P := TXMLParser.Create(T);
  try
    try
      P.Feed(Text);
      P.Close;
      Res := 'None';
    except
      on E: Exception do
        Res := ErrorText(E);
    end;
    Result := '';
    for I := 0 to T.Log.Count - 1 do
      Result := Result + T.Log[I] + #10;
    Result := Result + Res;
  finally
    P.Free;
    T.Log.Free;
    T.Free;
  end;
end;

function DoBuilder(const A: TStringArray): string;
var
  B: TTreeBuilder;
  P: TXMLParser;
  E: TElement;
begin
  B := TTreeBuilder.Create(nil, nil, nil, A[1] = '1', A[2] = '1');
  P := TXMLParser.Create(B);
  try
    P.Feed(A[3]);
    E := P.Close;
    Keep(A[0], E);
    Result := Desc(E);
  finally
    P.Free;
    B.Free;
  end;
end;

function DoEntity(const Defs, Text: string): string;
var
  P: TXMLParser;
  D: TStringArray;
  I: Integer;
  E: TElement;
begin
  P := TXMLParser.Create;
  try
    D := Attrs(Defs);
    I := 0;
    while I < High(D) do
    begin
      P.SetEntity(D[I], D[I + 1]);
      Inc(I, 2);
    end;
    P.Feed(Text);
    E := P.Close;
    try
      Result := Desc(E);
    finally
      E.Release;
    end;
  finally
    P.Free;
  end;
end;

function DoFeeds(const A: TStringArray): string;
var
  P: TXMLParser;
  S: string;
  E: TElement;
begin
  P := TXMLParser.Create;
  try
    for S in A do
      P.Feed(S);
    E := P.Close;
    try
      Result := Desc(E);
    finally
      E.Release;
    end;
  finally
    P.Free;
  end;
end;

function DoFeedClosed: string;
var
  P: TXMLParser;
begin
  P := TXMLParser.Create;
  try
    P.Feed('<a/>');
    P.Close.Release;
    P.Feed('<b/>');
    Result := '';
  finally
    P.Free;
  end;
end;

function EventText(const Ev: TEtEvent): string;
begin
  if Ev.Event = 'start-ns' then
    Result := Ev.Event + ' (' + R(Ev.Prefix) + ', ' + R(Ev.Uri) + ')'
  else if Ev.Event = 'end-ns' then
    Result := Ev.Event + ' None'
  else
    Result := Ev.Event + ' ' + TagRepr(Ev.Elem);
end;

function EventList(const S: string): TStringArray;
begin
  if S = '' then
    Result := nil
  else
    Result := S.Split([',']);
end;

procedure WriteFileBytes(const Path, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

function ReadFileBytes(const Path: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmOpenRead);
  try
    Result := '';
    SetLength(Result, F.Size);
    if F.Size > 0 then
      F.ReadBuffer(Result[1], F.Size);
  finally
    F.Free;
  end;
end;

function DoIterParse(const Events, Data: string): string;
var
  Path: string;
  It: TIterParse;
  Ev: TEtEvent;
  Lines: string;
begin
  Path := TmpDir + 'it.xml';
  WriteFileBytes(Path, Data);
  Lines := '';
  It := TIterParse.Create(Path, EventList(Events));
  try
    try
      while It.Next(Ev) do
        Lines := Lines + EventText(Ev) + #10;
    except
      on E: Exception do
        Lines := Lines + ErrorText(E) + #10;
    end;
    Result := Lines + 'root ' + TagRepr(It.Root);
  finally
    It.Free;
  end;
end;

function DoPRead: string;
var
  Ev: TEtEvent;
begin
  Result := '';
  try
    while Pull.ReadEvent(Ev) do
    begin
      if Result <> '' then
        Result := Result + #10;
      Result := Result + EventText(Ev);
    end;
  except
    on E: Exception do
    begin
      if Result <> '' then
        Result := Result + #10;
      Result := Result + ErrorText(E);
    end;
  end;
end;

function DoXmlId(const A: TStringArray): string;
var
  Ids: TStringArray;
  Els: TElementArray;
  E: TElement;
  I: Integer;
begin
  E := XMLID(A[1], Ids, Els);
  Keep(A[0], E);
  Result := '';
  for I := 0 to High(Ids) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(Ids[I]) + ', ' + R(TagRepr(Els[I])) + ')';
  end;
  Result := '[' + Result + ']';
end;

function ToStringStep(const A: TStringArray; List: Boolean): string;
var
  Enc: string;
  L: TStringArray;
  I: Integer;
  Res: string;
begin
  Enc := KitArg(A, 1);
  if List then
  begin
    L := ToStringList(El(A[0]), Enc, KitArg(A, 2), Decl(KitArg(A, 3)),
      KitArg(A, 4), KitArg(A, 5, '1') = '1');
    Result := '';
    for I := 0 to High(L) do
    begin
      if I > 0 then
        Result := Result + ', ';
      if Enc = 'unicode' then
        Result := Result + R(L[I])
      else
        Result := Result + PythonReprBytes(L[I]);
    end;
    Result := '[' + Result + ']';
  end
  else
  begin
    Res := ToString(El(A[0]), Enc, KitArg(A, 2), Decl(KitArg(A, 3)),
      KitArg(A, 4), KitArg(A, 5, '1') = '1');
    if Enc = 'unicode' then
      Result := R(Res)
    else
      Result := PythonReprBytes(Res);
  end;
end;

function DoWriteFile(const A: TStringArray): string;
var
  Tree: TElementTree;
  Path: string;
  Data: RawByteString;
begin
  Path := TmpDir + 'out.xml';
  Tree := TElementTree.Create(El(A[0]));
  try
    Tree.Write(Path, KitArg(A, 1), Decl(KitArg(A, 3)), '', KitArg(A, 2));
  finally
    Tree.Free;
  end;
  Data := ReadFileBytes(Path);
  {$IFDEF WINDOWS}
  { write(file name) opens the file in text mode, newline None, as
    CPython does: on Windows the newlines are os.linesep, CR LF; the
    goldens were recorded where it is LF }
  Data := StringReplace(Data, #13#10, #10, [rfReplaceAll]);
  {$ENDIF}
  Result := PythonReprBytes(Data);
end;

function DoWriteText(const A: TStringArray): string;
var
  Tree: TElementTree;
  S: TStringIO;
begin
  S := TStringIO.Create;
  Tree := TElementTree.Create(El(A[0]));
  try
    Tree.Write(S, KitArg(A, 1, 'unicode'));
    Result := R(S.GetValue);
  finally
    Tree.Free;
    S.Free;
  end;
end;

function DoDump(const Name: string): string;
var
  S: TStringIO;
begin
  S := TStringIO.Create;
  try
    Dump(El(Name), S);
    Result := R(S.GetValue);
  finally
    S.Free;
  end;
end;

function DoParseFile(const A: TStringArray): string;
var
  Path: string;
  Tree: TElementTree;
  E: TElement;
begin
  Path := TmpDir + 'in.xml';
  WriteFileBytes(Path, A[1]);
  Tree := Parse(Path);
  try
    E := Tree.GetRoot;
    KeepBorrowed(A[0], E);
    Result := Desc(E);
  finally
    Tree.Free;
  end;
end;

function OptionsOf(const S: string): TC14NOptions;
var
  Parts: TStringArray;
  P, K, V: string;
  I: Integer;
begin
  Result := C14NOptions;
  if S = '' then
    Exit;
  Parts := S.Split([',']);
  for P in Parts do
  begin
    I := Pos('=', P);
    if I > 0 then
    begin
      K := Copy(P, 1, I - 1);
      V := Copy(P, I + 1, MaxInt);
    end
    else
    begin
      K := P;
      V := '';
    end;
    if K = 'wc' then
      Result.WithComments := True
    else if K = 'st' then
      Result.StripText := True
    else if K = 'rp' then
      Result.RewritePrefixes := True
    else if K = 'qt' then
      Result.QNameAwareTags := V.Split([';'])
    else if K = 'qa' then
      Result.QNameAwareAttrs := V.Split([';'])
    else if K = 'ea' then
      Result.ExcludeAttrs := V.Split([';'])
    else if K = 'et' then
      Result.ExcludeTags := V.Split([';']);
  end;
end;

function DoC14NFile(const Opts, Data: string): string;
var
  Path: string;
  Out_: TStringIO;
  R0: string;
begin
  Path := TmpDir + 'c14n.xml';
  WriteFileBytes(Path, Data);
  Out_ := TStringIO.Create;
  try
    R0 := CanonicalizeFile(Path, OptionsOf(Opts), Out_);
    if R0 <> '' then
      raise Exception.Create('canonicalize gave text with out');
    Result := '(None, ' + R(Out_.GetValue) + ')';
  finally
    Out_.Free;
  end;
end;

function TreeOf(const Name: string): TElementTree;
begin
  Result := TElementTree.Create(El(Name));
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  E: TElement;
  T: TElementTree;
  Ks, Vs: TStringArray;
  Ns: TStringArray;
  I: Integer;
  Major, Minor, Micro: Integer;
begin
  Result := '';
  if Verb = '' then
    Drop
  else if Verb = 'version' then
  begin
    VersionInfo(Major, Minor, Micro);
    Result := KitBool(True);
  end
  else if Verb = 'xml' then
    Result := DoXml(A, False)
  else if Verb = 'xmlb' then
    Result := DoXml(A, True)
  else if Verb = 'fromlist' then
    Result := DoFromList(A)
  else if Verb = 'new' then
  begin
    if KitArg(A, 1) = '' then
      E := TElement.CreateNone
    else
      E := TElement.Create(A[1], Attrs(KitArg(A, 2)));
    Keep(A[0], E);
  end
  else if Verb = 'sub' then
    KeepBorrowed(A[0], SubElement(El(A[1]), A[2], Attrs(KitArg(A, 3))))
  else if Verb = 'comment' then
  begin
    if Length(A) > 1 then
      Keep(A[0], Comment(A[1]))
    else
      Keep(A[0], Comment);
  end
  else if Verb = 'pi' then
  begin
    if Length(A) > 2 then
      Keep(A[0], PI(A[1], A[2]))
    else
      Keep(A[0], ProcessingInstruction(A[1]));
  end
  else if Verb = 'child' then
  begin
    E := El(A[1])[StrToInt(A[2])];
    KeepBorrowed(A[0], E);
    Result := TagRepr(E);
  end
  else if Verb = 'show' then
    Result := Desc(El(A[0]))
  else if Verb = 'copy' then
    Keep(A[0], El(A[1]).Copy)
  else if Verb = 'deepcopy' then
    Keep(A[0], El(A[1]).DeepCopy)
  else if Verb = 'append' then
    El(A[0]).Append(El(A[1]))
  else if Verb = 'extend' then
    El(A[0]).Extend(Elements(A, 1))
  else if Verb = 'insert' then
    El(A[0]).Insert(StrToInt(A[1]), El(A[2]))
  else if Verb = 'remove' then
    El(A[0]).Remove(El(A[1]))
  else if Verb = 'len' then
    Result := IntToStr(El(A[0]).Len)
  else if Verb = 'item' then
    Result := TagRepr(El(A[0])[StrToInt(A[1])])
  else if Verb = 'setitem' then
    El(A[0])[StrToInt(A[1])] := El(A[2])
  else if Verb = 'delitem' then
    El(A[0]).Delete(StrToInt(A[1]))
  else if Verb = 'getslice' then
    Result := Tags(El(A[0]).GetSlice(SliceBound(KitArg(A, 1), -MaxInt - 1),
      SliceBound(KitArg(A, 2), MaxInt)))
  else if Verb = 'setslice' then
    El(A[0]).SetSlice(SliceBound(A[1], -MaxInt - 1),
      SliceBound(A[2], MaxInt), Elements(A, 3))
  else if Verb = 'delslice' then
    El(A[0]).DeleteSlice(SliceBound(KitArg(A, 1), -MaxInt - 1),
      SliceBound(KitArg(A, 2), MaxInt))
  else if Verb = 'clear' then
    El(A[0]).Clear
  else if Verb = 'get' then
  begin
    if Length(A) > 2 then
      Result := R(El(A[0]).Get(A[1], A[2]))
    else
      Result := RX(El(A[0]).GetValue(A[1]));
  end
  else if Verb = 'set' then
    El(A[0]).SetAttr(A[1], A[2])
  else if Verb = 'delattr' then
    El(A[0]).AttribDelete(A[1])
  else if Verb = 'keys' then
    Result := KitStrList(El(A[0]).Keys)
  else if Verb = 'items' then
  begin
    El(A[0]).AttribItems(Ks, Vs);
    Ns := nil;
    SetLength(Ns, 2 * Length(Ks));
    for I := 0 to High(Ks) do
    begin
      Ns[2 * I] := Ks[I];
      Ns[2 * I + 1] := Vs[I];
    end;
    Result := PairsRepr(Ns);
  end
  else if Verb = 'text' then
  begin
    if Length(A) > 1 then
    begin
      if A[1] = '' then
        El(A[0]).HasText := False
      else
        El(A[0]).Text := A[1];
    end
    else
      Result := RX(El(A[0]).TextValue);
  end
  else if Verb = 'tail' then
  begin
    if Length(A) > 1 then
    begin
      if A[1] = '' then
        El(A[0]).HasTail := False
      else
        El(A[0]).Tail := A[1];
    end
    else
      Result := RX(El(A[0]).TailValue);
  end
  else if Verb = 'tag' then
    El(A[0]).Tag := A[1]
  else if Verb = 'iter' then
  begin
    if (Length(A) > 1) and (A[1] <> '') then
      Result := Tags(El(A[0]).Iter(A[1]))
    else
      Result := Tags(El(A[0]).Iter);
  end
  else if Verb = 'itertext' then
    Result := KitStrList(El(A[0]).IterText)
  else if Verb = 'find' then
    Result := TagRepr(El(A[0]).Find(A[1], Attrs(KitArg(A, 2))))
  else if Verb = 'findall' then
    Result := Tags(El(A[0]).FindAll(A[1], Attrs(KitArg(A, 2))))
  else if Verb = 'iterfind' then
    Result := Tags(El(A[0]).IterFind(A[1], Attrs(KitArg(A, 2))))
  else if Verb = 'findtext' then
  begin
    if Length(A) > 2 then
      Result := RX(El(A[0]).FindTextValue(A[1], XmlStrOf(A[2]), []))
    else
      Result := RX(El(A[0]).FindTextValue(A[1], XmlStrNone, []));
  end
  else if (Verb = 'treefind') or (Verb = 'treefindall') or
    (Verb = 'treefindtext') then
  begin
    T := TreeOf(A[0]);
    try
      if Verb = 'treefind' then
        Result := TagRepr(T.Find(A[1]))
      else if Verb = 'treefindall' then
        Result := Tags(T.FindAll(A[1]))
      else
        Result := RX(T.FindTextValue(A[1], XmlStrNone, []));
    finally
      T.Free;
    end;
  end
  else if Verb = 'tostring' then
    Result := ToStringStep(A, False)
  else if Verb = 'tostringlist' then
    Result := ToStringStep(A, True)
  else if Verb = 'writefile' then
    Result := DoWriteFile(A)
  else if Verb = 'writetext' then
    Result := DoWriteText(A)
  else if Verb = 'dump' then
    Result := DoDump(A[0])
  else if Verb = 'indent' then
    Indent(El(A[0]), KitArg(A, 1, '  '), StrToInt(KitArg(A, 2, '0')))
  else if Verb = 'regns' then
    RegisterNamespace(A[0], A[1])
  else if Verb = 'qname' then
    Result := QName(A[0], KitArg(A, 1))
  else if Verb = 'parsefile' then
    Result := DoParseFile(A)
  else if Verb = 'xmlid' then
    Result := DoXmlId(A)
  else if Verb = 'builder' then
    Result := DoBuilder(A)
  else if Verb = 'target' then
    Result := DoTarget(KitArg(A, 0))
  else if Verb = 'entity' then
    Result := DoEntity(A[0], A[1])
  else if Verb = 'feeds' then
    Result := DoFeeds(A)
  else if Verb = 'feedclosed' then
    Result := DoFeedClosed
  else if Verb = 'iterparse' then
    Result := DoIterParse(KitArg(A, 0), KitArg(A, 1))
  else if Verb = 'c14n' then
    Result := R(Canonicalize(KitArg(A, 1), OptionsOf(A[0])))
  else if Verb = 'c14nfile' then
    Result := DoC14NFile(A[0], A[1])
  else if Verb = 'pull' then
  begin
    FreeAndNil(Pull);
    if KitArg(A, 0) = '' then
      Pull := TXMLPullParser.Create
    else
      Pull := TXMLPullParser.Create(EventList(A[0]));
  end
  else if Verb = 'pfeed' then
    Pull.Feed(A[0])
  else if Verb = 'pfeedb' then
    Pull.FeedBytes(A[0])
  else if Verb = 'pread' then
    Result := DoPRead
  else if Verb = 'pclose' then
    Pull.Close
  else if Verb = 'pflush' then
    Pull.Flush
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

begin
  Names := TStringList.Create;
  Hooks := THooks.Create;
  TmpDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'test_elemtree_' + IntToStr(GetProcessID) + PathDelim;
  ForceDirectories(TmpDir);
  DefaultWarnings.SimpleFilter(waAlways);
  DefaultWarnings.OnShowWarning := @Hooks.ShowWarning;
  try
    KitRun(STEPS, @Step, @ErrorText);
  finally
    Drop;
    Names.Free;
    Hooks.Free;
    DeleteFile(TmpDir + 'in.xml');
    DeleteFile(TmpDir + 'out.xml');
    DeleteFile(TmpDir + 'it.xml');
    DeleteFile(TmpDir + 'c14n.xml');
    RemoveDir(TmpDir);
  end;
  Halt(TestFinish);
end.
