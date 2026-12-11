unit HtmlParser;

{ HtmlParser - Free Pascal port of Python's html.parser
  (subset).

  Translated from CPython Lib/html/parser.py documented
  behaviour (3.12 branch, SHA 40533a4), probed from real
  CPython 3.12 on 2026-12-11: the HTMLParser event model
  (start/end/startend tags, data, comments, declarations,
  processing instructions, entity/charref callbacks when
  convert_charrefs is off), script/style CDATA mode,
  getpos()/get_starttag_text(), incremental feed(), and
  the forgiving error behaviour (incomplete constructs at
  EOF are dropped or emitted as data exactly as probed).

  Also provides THtmlTreeBuilder, a naive DOM builder over
  the event stream (no HTML5 optional-end-tag inference;
  void elements are not pushed). Entity decoding reuses
  the Html unit's html.unescape equivalent.

  Adaptations: bogus <!...> markup becomes a comment node
  (HTML5-style) rather than CPython's split behaviour in
  rare paths; incomplete character references at EOF follow
  html.unescape rather than CPython's empty-data quirk. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  THTMLParser = class
  private
    FSrc: string;
    FCursor: Integer; { 1-based }
    FFinal: Boolean;
    FCDataTag: string;
    FConvertCharrefs: Boolean;
    FStartTagText: string;
    FHandlerOffset: Integer; { 0-based offset of current construct }
    FCacheOffset: Integer;
    FCacheLine: Integer;
    FCacheCol: Integer;
    function LineColAt(Offset0: Integer;
      out LineNo, ColNo: Integer): Boolean;
    procedure SetHandlerPos(Offset0: Integer);
    procedure ParseAvailable;
    function FindFrom(const Needle: string;
      Start1: Integer): Integer;
    procedure EmitData(const S: string);
    procedure ParseTextRun;
    procedure ParseCDataRest;
    function ScanToGreater(Start1: Integer;
      out EndPos: Integer): Boolean;
  public
    constructor Create(ConvertCharrefs: Boolean = True);
    procedure Feed(const S: string);
    procedure Close;
    procedure Reset;
    function GetPosLine: Integer;
    function GetPosCol: Integer;
    function GetStartTagText: string;
    procedure SetConvertCharrefs(V: Boolean);
    function GetConvertCharrefs: Boolean;
    { handlers to override }
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); virtual;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); virtual;
    procedure HandleEndTag(const Tag: string); virtual;
    procedure HandleData(const Data: string); virtual;
    procedure HandleComment(const Data: string); virtual;
    procedure HandleDecl(const Data: string); virtual;
    procedure HandlePi(const Data: string); virtual;
    procedure HandleEntityRef(const Name: string); virtual;
    procedure HandleCharRef(const Name: string); virtual;
    procedure UnknownDecl(const Data: string); virtual;
  end;

  THtmlNodeKind = (hnElement, hnText, hnComment, hnDoctype);

  THtmlNode = class;

  THtmlNodeArray = array of THtmlNode;

  THtmlNode = class
  private
    FChildren: array of THtmlNode;
    FAttrNames: TStringArray;
    FAttrValues: TStringArray;
    FAttrHas: array of Boolean;
  public
    Kind: THtmlNodeKind;
    Tag: string;
    Text: string;
    constructor Create(AKind: THtmlNodeKind;
      const ATag: string);
    destructor Destroy; override;
    procedure AddChild(Node: THtmlNode);
    function ChildCount: Integer;
    function ChildAt(Index: Integer): THtmlNode;
    function AttrGet(const Name: string;
      const Default: string = ''): string;
    function AttrHas(const Name: string): Boolean;
    procedure AttribKeys(out Names: TStringArray);
    function FindFirst(const TagName: string): THtmlNode;
    function FindAll(const TagName: string): THtmlNodeArray;
    function TextContent: string;
  end;

  THtmlTreeBuilder = class(THTMLParser)
  private
    FRoot: THtmlNode;
    FStack: array of THtmlNode;
    function TopNode: THtmlNode;
    procedure AppendNode(Node: THtmlNode);
  public
    constructor Create;
    destructor Destroy; override;
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleEndTag(const Tag: string); override;
    procedure HandleData(const Data: string); override;
    procedure HandleComment(const Data: string); override;
    procedure HandleDecl(const Data: string); override;
    property RootNode: THtmlNode read FRoot;
  end;

function ParseHtmlDocument(const S: string): THtmlNode;

implementation

uses
  Html;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function IsSpaceCh(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = Chr(9)) or (C = Chr(10)) or
    (C = Chr(11)) or (C = Chr(12)) or (C = Chr(13));
end;

function IsAsciiLetter(C: Char): Boolean;
begin
  Result := ((C >= 'A') and (C <= 'Z')) or
    ((C >= 'a') and (C <= 'z'));
end;

procedure AppendStrToArray(var Arr: TStringArray;
  const S: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := S;
end;

{ ---- HTMLParser ---- }

constructor THTMLParser.Create(
  ConvertCharrefs: Boolean = True);
begin
  inherited Create;
  FSrc := '';
  FCursor := 1;
  FFinal := False;
  FCDataTag := '';
  FConvertCharrefs := ConvertCharrefs;
  FStartTagText := '';
  FHandlerOffset := 0;
  FCacheOffset := 0;
  FCacheLine := 1;
  FCacheCol := 0;
end;

procedure THTMLParser.Reset;
begin
  FSrc := '';
  FCursor := 1;
  FFinal := False;
  FCDataTag := '';
  FStartTagText := '';
  FHandlerOffset := 0;
  FCacheOffset := 0;
  FCacheLine := 1;
  FCacheCol := 0;
end;

procedure THTMLParser.SetConvertCharrefs(V: Boolean);
begin
  FConvertCharrefs := V;
end;

function THTMLParser.GetConvertCharrefs: Boolean;
begin
  Result := FConvertCharrefs;
end;

function THTMLParser.LineColAt(Offset0: Integer;
  out LineNo, ColNo: Integer): Boolean;
var
  I: Integer;
begin
  Result := True;
  if Offset0 < FCacheOffset then
  begin
    FCacheOffset := 0;
    FCacheLine := 1;
    FCacheCol := 0;
  end;
  I := FCacheOffset;
  while I < Offset0 do
  begin
    if (I < Length(FSrc)) and (FSrc[I + 1] = #10) then
    begin
      Inc(FCacheLine);
      FCacheCol := 0;
    end
    else
      Inc(FCacheCol);
    Inc(I);
  end;
  FCacheOffset := Offset0;
  LineNo := FCacheLine;
  ColNo := FCacheCol;
end;

procedure THTMLParser.SetHandlerPos(Offset0: Integer);
begin
  FHandlerOffset := Offset0;
  LineColAt(Offset0, FCacheLine, FCacheCol);
end;

function THTMLParser.GetPosLine: Integer;
var
  L, C: Integer;
begin
  LineColAt(FHandlerOffset, L, C);
  Result := L;
end;

function THTMLParser.GetPosCol: Integer;
var
  L, C: Integer;
begin
  LineColAt(FHandlerOffset, L, C);
  Result := C;
end;

function THTMLParser.GetStartTagText: string;
begin
  Result := FStartTagText;
end;

procedure THTMLParser.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
end;

procedure THTMLParser.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  HandleStartTag(Tag, AttrNames, AttrValues, AttrHasValues);
  HandleEndTag(Tag);
end;

procedure THTMLParser.HandleEndTag(const Tag: string);
begin
end;

procedure THTMLParser.HandleData(const Data: string);
begin
end;

procedure THTMLParser.HandleComment(const Data: string);
begin
end;

procedure THTMLParser.HandleDecl(const Data: string);
begin
end;

procedure THTMLParser.HandlePi(const Data: string);
begin
end;

procedure THTMLParser.HandleEntityRef(const Name: string);
begin
end;

procedure THTMLParser.HandleCharRef(const Name: string);
begin
end;

procedure THTMLParser.UnknownDecl(const Data: string);
begin
end;

procedure THTMLParser.EmitData(const S: string);
begin
  if S = '' then
    Exit;
  HandleData(S);
end;

function THTMLParser.FindFrom(const Needle: string;
  Start1: Integer): Integer;
begin
  if Start1 < 1 then
    Start1 := 1;
  if Start1 > Length(FSrc) then
    Exit(0);
  Result := Pos(Needle, Copy(FSrc, Start1,
    Length(FSrc) - Start1 + 1));
  if Result > 0 then
    Result := Result + Start1 - 1;
end;

function THTMLParser.ScanToGreater(Start1: Integer;
  out EndPos: Integer): Boolean;
{ find '>' respecting quotes; EndPos = 1-based index of '>' }
var
  I: Integer;
  Q: Char;
begin
  Result := False;
  EndPos := 0;
  Q := #0;
  I := Start1;
  while I <= Length(FSrc) do
  begin
    if Q <> #0 then
    begin
      if FSrc[I] = Q then
        Q := #0;
    end
    else if (FSrc[I] = '"') or (FSrc[I] = '''') then
      Q := FSrc[I]
    else if FSrc[I] = '>' then
    begin
      EndPos := I;
      Exit(True);
    end;
    Inc(I);
  end;
end;

procedure THTMLParser.ParseCDataRest;
var
  CloseTag: string;
  Found, EndPos, SearchFrom: Integer;
  DataPart: string;
begin
  CloseTag := '</' + FCDataTag;
  Found := 0;
  SearchFrom := FCursor;
  while True do
  begin
    Found := Pos(CloseTag, LowerAsciiStr(
      Copy(FSrc, SearchFrom, Length(FSrc) - SearchFrom + 1)));
    if Found = 0 then
      Break;
    Found := Found + SearchFrom - 1;
    { next char after tag name must be ws, '/' or '>' }
    EndPos := Found + Length(CloseTag);
    if EndPos > Length(FSrc) then
    begin
      Found := 0;
      Break;
    end;
    if IsSpaceCh(FSrc[EndPos]) or (FSrc[EndPos] = '>') or
      (FSrc[EndPos] = '/') then
      Break;
    SearchFrom := Found + 1;
    Found := 0;
  end;
  if Found = 0 then
  begin
    if FFinal then
    begin
      SetHandlerPos(FCursor - 1);
      EmitData(Copy(FSrc, FCursor, Length(FSrc) - FCursor + 1));
      FCursor := Length(FSrc) + 1;
      FCDataTag := '';
    end;
    Exit;
  end;
  SetHandlerPos(FCursor - 1);
  DataPart := Copy(FSrc, FCursor, Found - FCursor);
  if DataPart <> '' then
    HandleData(DataPart);
  FCursor := Found;
  FCDataTag := '';
end;

procedure THTMLParser.ParseTextRun;
{ cursor at text (not '<', not in cdata) }
var
  SegStart, I, RefStart, SemiPos, NameEnd: Integer;
  RawRun, NamePart: string;
  IsCharRef: Boolean;
begin
  SegStart := FCursor;
  if FConvertCharrefs then
  begin
    I := FCursor;
    while I <= Length(FSrc) do
    begin
      if FSrc[I] = '<' then
        Break;
      if FSrc[I] = '&' then
      begin
        { look ahead: valid entity/charref completes at ';' before
          '<'; invalid char means literal '&'; running out of
          buffer mid-candidate means wait for more input }
        SemiPos := I + 1;
        while (SemiPos <= Length(FSrc)) and
          (FSrc[SemiPos] <> ';') and (FSrc[SemiPos] <> '<') and
          (SemiPos - I < 34) do
        begin
          if not (IsAsciiLetter(FSrc[SemiPos]) or
            ((FSrc[SemiPos] >= '0') and
             (FSrc[SemiPos] <= '9')) or
            (FSrc[SemiPos] = '#') or
            (FSrc[SemiPos] = '-')) then
            Break;
          Inc(SemiPos);
        end;
        if (SemiPos <= Length(FSrc)) and
          (FSrc[SemiPos] = ';') then
        begin
          I := SemiPos + 1;
          Continue;
        end;
        if (SemiPos > Length(FSrc)) and not FFinal then
        begin
          if I > SegStart then
          begin
            SetHandlerPos(SegStart - 1);
            EmitData(HtmlUnescape(
              Copy(FSrc, SegStart, I - SegStart)));
            FCursor := I;
          end;
          Exit;
        end;
        { literal '&' or invalid reference: move past it }
        Inc(I);
        Continue;
      end;
      Inc(I);
    end;
    RawRun := Copy(FSrc, SegStart, I - SegStart);
    if RawRun <> '' then
    begin
      SetHandlerPos(SegStart - 1);
      EmitData(HtmlUnescape(RawRun));
    end;
    FCursor := I;
    Exit;
  end;
  { convert_charrefs = False: split at entity/char refs }
  I := FCursor;
  while I <= Length(FSrc) do
  begin
    if FSrc[I] = '<' then
      Break;
    if FSrc[I] = '&' then
    begin
      RefStart := I;
      SemiPos := I + 1;
      IsCharRef := False;
      NameEnd := SemiPos;
      if (SemiPos <= Length(FSrc)) and (FSrc[SemiPos] = '#') then
      begin
        IsCharRef := True;
        Inc(SemiPos);
        if (SemiPos <= Length(FSrc)) and
          ((FSrc[SemiPos] = 'x') or (FSrc[SemiPos] = 'X')) then
          Inc(SemiPos);
        NameEnd := SemiPos;
        while (NameEnd <= Length(FSrc)) and
          (((FSrc[NameEnd] >= '0') and (FSrc[NameEnd] <= '9')) or
           ((FSrc[NameEnd] >= 'a') and (FSrc[NameEnd] <= 'f')) or
           ((FSrc[NameEnd] >= 'A') and (FSrc[NameEnd] <= 'F'))) do
          Inc(NameEnd);
        if NameEnd = SemiPos then
        begin
          Inc(I);
          Continue;
        end;
      end
      else
      begin
        if (SemiPos > Length(FSrc)) or
          not IsAsciiLetter(FSrc[SemiPos]) then
        begin
          Inc(I);
          Continue;
        end;
        NameEnd := SemiPos;
        while (NameEnd <= Length(FSrc)) and
          (IsAsciiLetter(FSrc[NameEnd]) or
           ((FSrc[NameEnd] >= '0') and
            (FSrc[NameEnd] <= '9')) or
           (FSrc[NameEnd] = '-') or
           (FSrc[NameEnd] = '.')) do
          Inc(NameEnd);
      end;
      { semicolon optional (legacy refs); at buffer end defer
        unless final; at EOF an unterminated reference is
        literal data (CPython behaviour) }
      if NameEnd > Length(FSrc) then
      begin
        if not FFinal then
        begin
          if RefStart > SegStart then
          begin
            SetHandlerPos(SegStart - 1);
            EmitData(Copy(FSrc, SegStart, RefStart - SegStart));
          end;
          FCursor := RefStart;
          Exit;
        end;
        Inc(I);
        Continue;
      end;
      if RefStart > SegStart then
      begin
        SetHandlerPos(SegStart - 1);
        EmitData(Copy(FSrc, SegStart, RefStart - SegStart));
      end;
      SetHandlerPos(RefStart - 1);
      if IsCharRef then
        HandleCharRef(Copy(FSrc, RefStart + 2,
          NameEnd - RefStart - 2))
      else
        HandleEntityRef(Copy(FSrc, RefStart + 1,
          NameEnd - RefStart - 1));
      I := NameEnd;
      if (I <= Length(FSrc)) and (FSrc[I] = ';') then
        Inc(I);
      SegStart := I;
      Continue;
    end;
    Inc(I);
  end;
  if I > SegStart then
  begin
    SetHandlerPos(SegStart - 1);
    EmitData(Copy(FSrc, SegStart, I - SegStart));
  end;
  FCursor := I;
end;

procedure THTMLParser.ParseAvailable;
var
  TagStart, GtPos, NameStart, NameEnd, J, K: Integer;
  TagName, BName, Seg: string;
  IsSelfClose: Boolean;
  AttrNames, AttrValues: TStringArray;
  AttrHas: array of Boolean;
  Ch: Char;
  VarClose, GT, Depth, ScanI, AStart, VStart: Integer;
  QC: Char;
  VU: string;
begin
  while FCursor <= Length(FSrc) do
  begin
    if FCDataTag <> '' then
    begin
      ParseCDataRest;
      if FCDataTag <> '' then
        Break;
      Continue;
    end;
    if FSrc[FCursor] <> '<' then
    begin
      ParseTextRun;
      { ParseTextRun may stop early waiting for more input }
      if (FCursor <= Length(FSrc)) and
        (FSrc[FCursor] = '&') and not FFinal then
        Break;
      Continue;
    end;
    { at '<' }
    TagStart := FCursor - 1;
    if FCursor + 1 > Length(FSrc) then
    begin
      if FFinal then
      begin
        SetHandlerPos(TagStart);
        EmitData('<');
        FCursor := Length(FSrc) + 1;
      end;
      Break;
    end;
    Ch := FSrc[FCursor + 1];
    if Ch = '!' then
    begin
      if (Copy(FSrc, FCursor, 4) = '<!--') then
      begin
        VarClose := FindFrom('-->', FCursor + 4);
        if VarClose = 0 then
        begin
          if FFinal then
          begin
            SetHandlerPos(TagStart);
            HandleComment(Copy(FSrc, FCursor + 4,
              Length(FSrc) - FCursor - 3));
            FCursor := Length(FSrc) + 1;
          end;
          Break;
        end;
        SetHandlerPos(TagStart);
        HandleComment(Copy(FSrc, FCursor + 4,
          VarClose - FCursor - 4));
        FCursor := VarClose + 3;
        Continue;
      end;
      if (Copy(FSrc, FCursor, 9) = '<![CDATA[') then
      begin
        VarClose := FindFrom(']]>', FCursor + 9);
        if VarClose = 0 then
        begin
          if not FFinal then
            Break;
          SetHandlerPos(TagStart);
          EmitData(Copy(FSrc, FCursor,
            Length(FSrc) - FCursor + 1));
          FCursor := Length(FSrc) + 1;
          Continue;
        end;
        SetHandlerPos(TagStart);
        UnknownDecl(Copy(FSrc, FCursor + 3,
          VarClose - FCursor - 3));
        FCursor := VarClose + 3;
        Continue;
      end;
      { DOCTYPE or other <!...> declaration: scan to '>' with
        internal-subset bracket tracking }
      GT := 0;
      Depth := 0;
      ScanI := FCursor + 2;
      while ScanI <= Length(FSrc) do
      begin
        if FSrc[ScanI] = '[' then
          Inc(Depth)
        else if FSrc[ScanI] = ']' then
          Dec(Depth)
        else if (FSrc[ScanI] = '>') and (Depth <= 0) then
        begin
          GT := ScanI;
          Break;
        end;
        Inc(ScanI);
      end;
      if GT = 0 then
      begin
        if FFinal then
        begin
          SetHandlerPos(TagStart);
          HandleComment(Copy(FSrc, FCursor + 2,
            Length(FSrc) - FCursor - 1));
          FCursor := Length(FSrc) + 1;
        end;
        Break;
      end;
      SetHandlerPos(TagStart);
      if (Length(FSrc) >= FCursor + 8) and
        (LowerAsciiStr(Copy(FSrc, FCursor, 9)) = '<!doctype') then
        HandleDecl(Copy(FSrc, FCursor + 2, GT - FCursor - 2))
      else
        HandleComment(Copy(FSrc, FCursor + 2, GT - FCursor - 2));
      FCursor := GT + 1;
      Continue;
    end;
    if Ch = '?' then
    begin
      if not ScanToGreater(FCursor + 2, GtPos) then
      begin
        if FFinal then
        begin
          SetHandlerPos(TagStart);
          HandlePi(Copy(FSrc, FCursor + 2,
            Length(FSrc) - FCursor - 1));
          FCursor := Length(FSrc) + 1;
        end;
        Break;
      end;
      SetHandlerPos(TagStart);
      HandlePi(Copy(FSrc, FCursor + 2, GtPos - FCursor - 2));
      FCursor := GtPos + 1;
      Continue;
    end;
    if Ch = '/' then
    begin
      { end tag }
      if (FCursor + 2 <= Length(FSrc)) and
        (FSrc[FCursor + 2] = '>') then
      begin
        FCursor := FCursor + 3;
        Continue;
      end;
      if (FCursor + 2 > Length(FSrc)) then
      begin
        if FFinal then
        begin
          SetHandlerPos(TagStart);
          EmitData('<');
          FCursor := Length(FSrc) + 1;
        end;
        Break;
      end;
      if not IsAsciiLetter(FSrc[FCursor + 2]) then
      begin
        SetHandlerPos(TagStart);
        EmitData('<');
        Inc(FCursor);
        Continue;
      end;
      if not ScanToGreater(FCursor + 2, GtPos) then
      begin
        if FFinal then
          FCursor := Length(FSrc) + 1;
        Break;
      end;
      NameStart := FCursor + 2;
      NameEnd := NameStart;
      while (NameEnd <= GtPos) and
        (not IsSpaceCh(FSrc[NameEnd])) and
        (FSrc[NameEnd] <> '>') and (FSrc[NameEnd] <> '/') do
        Inc(NameEnd);
      TagName := LowerAsciiStr(
        Copy(FSrc, NameStart, NameEnd - NameStart));
      SetHandlerPos(TagStart);
      HandleEndTag(TagName);
      FCursor := GtPos + 1;
      Continue;
    end;
    if not IsAsciiLetter(Ch) then
    begin
      SetHandlerPos(TagStart);
      EmitData('<');
      Inc(FCursor);
      Continue;
    end;
    { start tag }
    if not ScanToGreater(FCursor + 1, GtPos) then
    begin
      if FFinal then
        FCursor := Length(FSrc) + 1;
      Break;
    end;
    Seg := Copy(FSrc, FCursor, GtPos - FCursor + 1);
    FStartTagText := Seg;
    IsSelfClose := (Length(Seg) >= 2) and
      (Seg[Length(Seg) - 1] = '/');
    { tag name }
    NameStart := FCursor + 1;
    NameEnd := NameStart;
    while (NameEnd <= GtPos) and
      (not IsSpaceCh(FSrc[NameEnd])) and
      (FSrc[NameEnd] <> '/') and (FSrc[NameEnd] <> '>') do
      Inc(NameEnd);
    TagName := LowerAsciiStr(
      Copy(FSrc, NameStart, NameEnd - NameStart));
    { attributes }
    AttrNames := nil;
    AttrValues := nil;
    AttrHas := nil;
    J := NameEnd;
    while J < GtPos do
    begin
      while (J < GtPos) and IsSpaceCh(FSrc[J]) do
        Inc(J);
      if J >= GtPos then
        Break;
      if FSrc[J] = '/' then
      begin
        Inc(J);
        Continue;
      end;
      AStart := J;
      while (J < GtPos) and (not IsSpaceCh(FSrc[J])) and
        (FSrc[J] <> '=') and (FSrc[J] <> '/') and
        (FSrc[J] <> '>') do
        Inc(J);
      if J = AStart then
      begin
        Inc(J);
        Continue;
      end;
      BName := LowerAsciiStr(Copy(FSrc, AStart, J - AStart));
      while (J < GtPos) and IsSpaceCh(FSrc[J]) do
        Inc(J);
      SetLength(AttrNames, Length(AttrNames) + 1);
      SetLength(AttrValues, Length(AttrValues) + 1);
      SetLength(AttrHas, Length(AttrHas) + 1);
      AttrNames[High(AttrNames)] := BName;
      AttrHas[High(AttrHas)] := False;
      AttrValues[High(AttrValues)] := '';
      if (J < GtPos) and (FSrc[J] = '=') then
      begin
        Inc(J);
        while (J < GtPos) and IsSpaceCh(FSrc[J]) do
          Inc(J);
        AttrHas[High(AttrHas)] := True;
        if (J < GtPos) and ((FSrc[J] = '"') or
          (FSrc[J] = '''')) then
        begin
          QC := FSrc[J];
          Inc(J);
          VStart := J;
          while (J < GtPos) and (FSrc[J] <> QC) do
            Inc(J);
          AttrValues[High(AttrValues)] := HtmlUnescape(
            Copy(FSrc, VStart, J - VStart));
          if J < GtPos then
            Inc(J);
        end
        else
        begin
          VStart := J;
          while (J < GtPos) and (not IsSpaceCh(FSrc[J])) do
            Inc(J);
          VU := Copy(FSrc, VStart, J - VStart);
          if IsSelfClose and (J >= GtPos - 1) and
            (Length(VU) > 0) and (VU[Length(VU)] = '/') then
            VU := Copy(VU, 1, Length(VU) - 1);
          AttrValues[High(AttrValues)] := HtmlUnescape(VU);
        end;
      end;
    end;
    SetHandlerPos(TagStart);
    FCursor := GtPos + 1;
    if IsSelfClose then
      HandleStartEndTag(TagName, AttrNames, AttrValues, AttrHas)
    else
    begin
      HandleStartTag(TagName, AttrNames, AttrValues, AttrHas);
      if (TagName = 'script') or (TagName = 'style') then
        FCDataTag := TagName;
    end;
  end;
end;

procedure THTMLParser.Feed(const S: string);
begin
  FSrc := FSrc + S;
  ParseAvailable;
end;

procedure THTMLParser.Close;
begin
  FFinal := True;
  ParseAvailable;
end;

{ ---- tree builder ---- }

constructor THtmlNode.Create(AKind: THtmlNodeKind;
  const ATag: string);
begin
  inherited Create;
  Kind := AKind;
  Tag := ATag;
  Text := '';
  FChildren := nil;
  FAttrNames := nil;
  FAttrValues := nil;
  FAttrHas := nil;
end;

destructor THtmlNode.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FChildren) do
    FChildren[I].Free;
  inherited Destroy;
end;

procedure THtmlNode.AddChild(Node: THtmlNode);
begin
  SetLength(FChildren, Length(FChildren) + 1);
  FChildren[High(FChildren)] := Node;
end;

function THtmlNode.ChildCount: Integer;
begin
  Result := Length(FChildren);
end;

function THtmlNode.ChildAt(Index: Integer): THtmlNode;
var
  Idx: Integer;
begin
  Idx := Index;
  if Idx < 0 then
    Idx := Idx + Length(FChildren);
  if (Idx < 0) or (Idx > High(FChildren)) then
    raise Exception.Create('list index out of range');
  Result := FChildren[Idx];
end;

function THtmlNode.AttrGet(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
  LowerName: string;
begin
  Result := Default;
  LowerName := LowerAsciiStr(Name);
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = LowerName then
      Exit(FAttrValues[I]);
end;

function THtmlNode.AttrHas(const Name: string): Boolean;
var
  I: Integer;
  LowerName: string;
begin
  Result := False;
  LowerName := LowerAsciiStr(Name);
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = LowerName then
      Exit(True);
end;

procedure THtmlNode.AttribKeys(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FAttrNames));
  for I := 0 to High(FAttrNames) do
    Names[I] := FAttrNames[I];
end;

function THtmlNode.FindFirst(const TagName: string): THtmlNode;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FChildren) do
  begin
    if (FChildren[I].Kind = hnElement) and
      (FChildren[I].Tag = LowerAsciiStr(TagName)) then
      Exit(FChildren[I]);
    Result := FChildren[I].FindFirst(TagName);
    if Result <> nil then
      Exit;
  end;
end;

function THtmlNode.FindAll(const TagName: string): THtmlNodeArray;
var
  I: Integer;
  LowerTag: string;
  ChildMatches: THtmlNodeArray;
begin
  Result := nil;
  LowerTag := LowerAsciiStr(TagName);
  for I := 0 to High(FChildren) do
  begin
    if (FChildren[I].Kind = hnElement) and
      (FChildren[I].Tag = LowerTag) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FChildren[I];
    end;
    ChildMatches := FChildren[I].FindAll(TagName);
    SetLength(Result, Length(Result) + Length(ChildMatches));
    if Length(ChildMatches) > 0 then
      Move(ChildMatches[0], Result[Length(Result) - Length(ChildMatches)],
        Length(ChildMatches) * SizeOf(THtmlNode));
  end;
end;

function THtmlNode.TextContent: string;
var
  I: Integer;
begin
  Result := '';
  if Kind = hnText then
    Exit(Text);
  for I := 0 to High(FChildren) do
    Result := Result + FChildren[I].TextContent;
end;

constructor THtmlTreeBuilder.Create;
begin
  inherited Create(True);
  FRoot := THtmlNode.Create(hnElement, '#document');
  FStack := nil;
  SetLength(FStack, 1);
  FStack[0] := FRoot;
end;

destructor THtmlTreeBuilder.Destroy;
begin
  { root ownership passes to caller via RootNode after Parse;
    if still owned here it is freed by caller convention:
    ParseHtmlDocument frees the builder without freeing root }
  inherited Destroy;
end;

function THtmlTreeBuilder.TopNode: THtmlNode;
begin
  Result := FStack[High(FStack)];
end;

procedure THtmlTreeBuilder.AppendNode(Node: THtmlNode);
begin
  TopNode.AddChild(Node);
end;

function CopyAttrs(Node: THtmlNode;
  const Names, Values: TStringArray;
  const HasValues: array of Boolean): THtmlNode;
var
  I: Integer;
begin
  Result := Node;
  SetLength(Result.FAttrNames, Length(Names));
  SetLength(Result.FAttrValues, Length(Values));
  SetLength(Result.FAttrHas, Length(HasValues));
  for I := 0 to High(Names) do
  begin
    Result.FAttrNames[I] := Names[I];
    if I <= High(Values) then
      Result.FAttrValues[I] := Values[I]
    else
      Result.FAttrValues[I] := '';
    if I <= High(HasValues) then
      Result.FAttrHas[I] := HasValues[I]
    else
      Result.FAttrHas[I] := False;
  end;
end;

function IsVoidTag(const Tag: string): Boolean;
begin
  Result := (Tag = 'area') or (Tag = 'base') or
    (Tag = 'br') or (Tag = 'col') or (Tag = 'embed') or
    (Tag = 'hr') or (Tag = 'img') or (Tag = 'input') or
    (Tag = 'link') or (Tag = 'meta') or (Tag = 'param') or
    (Tag = 'source') or (Tag = 'track') or (Tag = 'wbr');
end;

procedure THtmlTreeBuilder.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnElement, Tag);
  CopyAttrs(Node, AttrNames, AttrValues, AttrHasValues);
  AppendNode(Node);
  if not IsVoidTag(Tag) then
  begin
    SetLength(FStack, Length(FStack) + 1);
    FStack[High(FStack)] := Node;
  end;
end;

procedure THtmlTreeBuilder.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnElement, Tag);
  CopyAttrs(Node, AttrNames, AttrValues, AttrHasValues);
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleEndTag(const Tag: string);
var
  I: Integer;
begin
  for I := High(FStack) downto 1 do
    if FStack[I].Tag = Tag then
    begin
      SetLength(FStack, I);
      Exit;
    end;
end;

procedure THtmlTreeBuilder.HandleData(const Data: string);
var
  Node: THtmlNode;
  Parent: THtmlNode;
begin
  if Data = '' then
    Exit;
  Parent := TopNode;
  if (Parent.ChildCount > 0) and
    (Parent.ChildAt(-1).Kind = hnText) then
  begin
    Parent.ChildAt(-1).Text :=
      Parent.ChildAt(-1).Text + Data;
    Exit;
  end;
  Node := THtmlNode.Create(hnText, '');
  Node.Text := Data;
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleComment(const Data: string);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnComment, '');
  Node.Text := Data;
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleDecl(const Data: string);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnDoctype, '');
  Node.Text := Data;
  AppendNode(Node);
end;

function ParseHtmlDocument(const S: string): THtmlNode;
var
  Builder: THtmlTreeBuilder;
begin
  Builder := THtmlTreeBuilder.Create;
  try
    Builder.Feed(S);
    Builder.Close;
    Result := Builder.FRoot;
    Builder.FRoot := nil;
  finally
    Builder.Free;
  end;
end;

end.
