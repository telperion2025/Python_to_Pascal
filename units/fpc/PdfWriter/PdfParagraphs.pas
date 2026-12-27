unit PdfParagraphs;

{ PdfParagraphs - paragraphs of a text with marks in it, broken into lines
  and pages.

    P := TParagraph.Create('This is <b>bold</b>, <i>italic</i>, ' +
      '<font color="red" size="14">red</font> and ' +
      '<a href="https://example.com">a link</a>.', Sheet['Normal']);

  The marks: b, strong, i, em, u, strike, a, link, sup, super, sub, font,
  span, br, img, nobr, greek, unichar, bullet, para, onDraw, seq,
  seqdefault, seqreset, seqchain and seqformat. &lt; is <, &amp; is &, and
  all the names of HTML are known. Marks that are not known are left out.
  The user guide of ReportLab tells the attributes.

  Translated from platypus/paraparser.py and platypus/paragraph.py of the
  package reportlab 5.2.0 (BSD; see NOTICE.md and LICENSE-reportlab.txt).
  A part of PdfWriter; see PdfCanvas.pas.

  Adaptations:
  - The error in a text is an EPyValueError when the paragraph is made.
  - <img> draws a JPEG file by its name, so that it is stored once.

  Not here: hyphenation with dictionaries, at hyphens and in addresses (a
  soft hyphen in a word works), the line breaking for Chinese, Japanese
  and Korean, writing from right to left, shaped letters, <index>, and the
  attribute style of <span>. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes, PyErrors, PdfBasics, PdfColors,
  PdfFonts, PdfPictures, PdfCanvas, PdfStyles, PdfLayout;

type
  { a number, or a part of something }
  TParaMeasure = record
    Value: Double;
    Percent: Boolean;
  end;

  { a line below or through letters }
  TTextLine = record
    Id, Repeats: Integer;
    Under: Boolean;
    Color: TPdfColor;
    Width, Offset, Gap: string;
    Rise: Double;
  end;
  TTextLines = array of TTextLine;

  TTextLink = record
    Id: Integer;
    Target: string;
  end;
  TTextLinks = array of TTextLink;

  { something between letters: cbDefn }
  TParaObject = class
  public
    { img, anchor or onDraw }
    Kind, Name, ALabel, Source: string;
    { nil for a JPEG file }
    Picture: TPdfPicture;
    Width, Height, VShift: TParaMeasure;
    { a word such as middle, or '' for the number VShift }
    VAlign: string;
    destructor Destroy; override;
    { above and below the line of the letters }
    procedure VRange(H, FontSize: Double; out Low, High: Double);
  end;

  TFragKind = (fkNone, fkText, fkImage, fkAppend, fkBreak);

  { ParaFrag: letters that look the same }
  TParaFrag = class
  public
    Tag, Text: string;
    FontName: string;
    Bold, Italic, Greek, NoBreak, LineBreak, IsBullet: Boolean;
    FontSize, Rise: Double;
    TextColor, BackColor: TPdfColor;
    Lines: TTextLines;
    Links: TTextLinks;
    Obj: TParaObject;
    Kind: TFragKind;
    { what the marks around it say; '' is not said }
    LineColor: array[Boolean] of TPdfColor;
    HasLineColor, HasLineWidth, HasLineOffset, HasLineGap:
      array[Boolean] of Boolean;
    LineWidth, LineOffset, LineGap, LineKind: array[Boolean] of string;
    SupRise, SupSize, Closing, Anchor: string;
    { the caller frees it }
    function Clone: TParaFrag;
  end;
  TParaFrags = array of TParaFrag;

  { how a piece of a word came about }
  TWordFlag = (wfSpace, wfInjected, wfSplit, wfHead, wfHyphen, wfLast,
    wfSoft);
  TWordFlags = set of TWordFlag;

  TWordPart = record
    Frag: TParaFrag;
    Text: string;
    { where soft hyphens were, in bytes }
    Soft: TIntArray;
    IsSoft: Boolean;
  end;

  TFragWord = class
  public
    Width: Double;
    { if above 0, the width is a part of the line }
    Percent: Double;
    Flags: TWordFlags;
    { the shortest first part of a word with soft hyphens }
    Shortest: Double;
    Parts: array of TWordPart;
  end;

  { a word of a paragraph that looks the same everywhere }
  TPlainWord = record
    Text: string;
    Split, IsEnd, IsSoft: Boolean;
    Soft: TIntArray;
    Shortest: Double;
  end;
  TPlainWords = array of TPlainWord;

  TParaLine = record
    { the room that is left }
    Extra: Double;
    { of a plain paragraph }
    Words: TPlainWords;
    { of the others }
    Count, First: Integer;
    LineBreak: Boolean;
    Frags: TParaFrags;
    FontSize, Ascent, Descent, MaxWidth: Double;
  end;

  TParagraph = class(TFlowable)
  private
    FPool: TFPList;
    FStyle: TParagraphStyle;
    FFrags, FBulletFrags: TParaFrags;
    FPlain: TPlainWords;
    FWords: array of TFragWord;
    FHasPlain, FHasWords, FHasLines, FSimple, FJustifyLast: Boolean;
    FLines: array of TParaLine;
    FAscent, FDescent, FWidest: Double;
    FBullet: string;
    function KeepObj(O: TObject): TObject;
    function CloneFrag(F: TParaFrag): TParaFrag;
    function NewWord(AWidth: Double; Flags: TWordFlags): TFragWord;
    function IsPlain: Boolean;
    function HasBullet: Boolean;
    procedure MakeLines(const Widths: array of Double);
    procedure MakePlainLines(const Widths: array of Double);
    procedure MakeFragLines(const Widths: array of Double);
    procedure MakeWords(L: TFPList; MaxWidth: Double);
    procedure RejoinWords(L: TFPList; MaxWidth: Double);
    function Rejoin(W: TFPList): TFragWord;
    function HyphenateWord(W: TFragWord; NewWidth, MaxWidth: Double;
      out A, B: TFragWord): Boolean;
    procedure SplitWord(W: TFragWord; MaxWidth: Double;
      const Widths: array of Double; LineNo: Integer; L: TFPList;
      At: Integer);
    function AutoLead: string;
    procedure Transform;
    function PieceOf(First, Stop: Integer; const S: TParagraphStyle;
      const Bullet: string): TParagraph;
    function DrawBullet(Offset, Y: Double): Double;
    procedure DrawPlain(T: TPdfText; Offset, Y: Double);
  protected
    function StyleSpaceBefore: Double; override;
    function StyleSpaceAfter: Double; override;
    function StyleKeepWithNext: Boolean; override;
    function LineCount: Integer; override;
    function IsJustified: Boolean; override;
    function BreakBefore: TBreakBefore; override;
  public
    { Bullet stands before the first line }
    constructor Create(const Text: string; const AStyle: TParagraphStyle;
      const Bullet: string = '');
    { still without words, for the pieces that Split makes }
    constructor CreatePiece(const AStyle: TParagraphStyle;
      const Bullet: string);
    destructor Destroy; override;
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    procedure Draw; override;
    function MinWidth: Double; override;
    function Identity: string; override;
    { without the marks }
    function PlainText: string;
    { after Wrap: how wide each of the lines is }
    function LineWidths: TDoubles;
    { and how many there are }
    property Lines: Integer read LineCount;
    { the style, with what a <para> tag changed }
    property Style: TParagraphStyle read FStyle;
  end;

{ cleanBlockQuotedText(): all blanks and new lines become one blank }
function CleanText(const Text: string; const Joiner: string = ' '):
  string;

implementation

uses
  PyStr, Html, HtmlParser, UnicodeDataX, Json;

const
  FUZZ = 1E-6;
  SOFT_HYPHEN = #$C2#$AD;
  NO_BREAK_SPACE = #$C2#$A0;
  { _wsc, without the ASCII ones }
  WIDE_BLANKS: array[0..18] of string = (#$C2#$85, #$E1#$9A#$80,
    #$E2#$80#$80, #$E2#$80#$81, #$E2#$80#$82, #$E2#$80#$83, #$E2#$80#$84,
    #$E2#$80#$85, #$E2#$80#$86, #$E2#$80#$87, #$E2#$80#$88, #$E2#$80#$89,
    #$E2#$80#$8A, #$E2#$80#$8B, #$E2#$80#$A8, #$E2#$80#$A9, #$E2#$80#$AF,
    #$E2#$81#$9F, #$E3#$80#$80);
  BLANKS = [#9..#13, #28..#32];
  { string.whitespace }
  PLAIN_BLANKS = [#9..#13, ' '];
  { _SHYWordHS, and the head of a word that was cut at a soft hyphen }
  SOFT_REST = [wfSoft, wfSplit, wfSpace];
  SOFT_HEAD = [wfSoft, wfSplit, wfHead, wfHyphen];

{ ---- blanks ---- }

{ how many bytes the blank at I has; 0 if there is none }
function BlankAt(const S: string; I: Integer): Integer;
var
  K: Integer;
begin
  if I > Length(S) then
    Exit(0);
  if S[I] < #128 then
    Exit(Ord(S[I] in BLANKS));
  for K := 0 to High(WIDE_BLANKS) do
    if System.Copy(S, I, Length(WIDE_BLANKS[K])) = WIDE_BLANKS[K] then
      Exit(Length(WIDE_BLANKS[K]));
  Result := 0;
end;

function CharAt(const S: string; I: Integer): string;
var
  N: Integer;
begin
  case S[I] of
    #0..#$BF: N := 1;
    #$C0..#$DF: N := 2;
    #$E0..#$EF: N := 3;
  else
    N := 4;
  end;
  Result := System.Copy(S, I, N);
end;

{ where the blanks at the end begin }
function TrailStart(const S: string): Integer;
var
  I, N: Integer;
begin
  I := 1;
  Result := 1;
  while I <= Length(S) do
  begin
    N := BlankAt(S, I);
    if N = 0 then
    begin
      Inc(I, Length(CharAt(S, I)));
      Result := I;
    end
    else
      Inc(I, N);
  end;
end;

function LeftTrim(const S: string): string;
var
  I, N: Integer;
begin
  I := 1;
  repeat
    N := BlankAt(S, I);
    Inc(I, N);
  until N = 0;
  Result := System.Copy(S, I, MaxInt);
end;

function BothTrim(const S: string): string;
begin
  Result := LeftTrim(System.Copy(S, 1, TrailStart(S) - 1));
end;

procedure AddText(var L: TStringArray; const S: string);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)] := S;
end;

{ split(): a no-break space does not part words. With one in the text,
  blanks at the ends give empty words. }
function Words(const S: string): TStringArray;
var
  I, From, N: Integer;
begin
  if Pos(NO_BREAK_SPACE, S) = 0 then
    Exit(PyStr.Split(S));
  Result := nil;
  I := 1;
  From := 1;
  while I <= Length(S) do
  begin
    N := BlankAt(S, I);
    if N = 0 then
    begin
      Inc(I, Length(CharAt(S, I)));
      Continue;
    end;
    AddText(Result, System.Copy(S, From, I - From));
    repeat
      Inc(I, N);
      N := BlankAt(S, I);
    until N = 0;
    From := I;
  end;
  AddText(Result, System.Copy(S, From, MaxInt));
end;

function CleanText(const Text, Joiner: string): string;
var
  L, W: TStringArray;
  I, K: Integer;
  Line: string;
begin
  Result := '';
  L := PyStr.Split(Text, #10);
  for I := 0 to High(L) do
  begin
    W := Words(BothTrim(L[I]));
    Line := '';
    for K := 0 to High(W) do
      if W[K] <> '' then
      begin
        if Line <> '' then
          Line := Line + ' ';
        Line := Line + W[K];
      end;
    if Line = '' then
      Continue;
    if Result <> '' then
      Result := Result + Joiner;
    Result := Result + Line;
  end;
end;

function CountOf(const Sub, S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := Pos(Sub, S);
  while I > 0 do
  begin
    Inc(Result);
    I := Pos(Sub, S, I + Length(Sub));
  end;
end;

function WidthOf(const S: string; F: TParaFrag): Double;
begin
  Result := PdfFonts.StringWidth(S, F.FontName, F.FontSize);
end;

{ ---- numbers in marks ---- }

procedure Bad(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(Msg);
end;

{ _convnum(): with a sign it is relative }
function ConvNum(const S: string; Factor: Double; AllowRelative: Boolean;
  out Relative: Boolean): Double;
begin
  Relative := AllowRelative and (S <> '') and (S[1] in ['+', '-']);
  if not TryStrToFloat(Trim(S), Result,
    PyTypes.InvariantFloatSettings) then
    Bad('could not convert string to float: ''' + S + '''');
  Result := Result * Factor;
end;

{ _num() }
function Num(const S: string; AllowRelative: Boolean;
  out Relative: Boolean): Double;
const
  UNITS: array[0..5] of string = ('cm', 'mm', 'in', 'pt', 'pica', 'i');
  INCH = 72.0;
  FACTORS: array[0..5] of Double = (INCH / 2.54, INCH / 2.54 * 0.1, INCH,
    1, 12, INCH);
var
  T: string;
  I: Integer;
begin
  T := TrimRight(S);
  for I := 0 to High(UNITS) do
    if (Length(T) >= Length(UNITS[I])) and
      (System.Copy(T, Length(T) - Length(UNITS[I]) + 1, MaxInt) =
      UNITS[I]) then
      Exit(ConvNum(TrimLeft(System.Copy(T, 1, Length(T) -
        Length(UNITS[I]))), FACTORS[I], AllowRelative, Relative));
  Result := ConvNum(S, 1, AllowRelative, Relative);
end;

function PlainNum(const S: string): Double;
var
  Rel: Boolean;
begin
  Result := Num(S, False, Rel);
end;

{ _numpct() }
function NumPct(const S: string; AllowRelative: Boolean;
  out Relative: Boolean): TParaMeasure;
begin
  Result.Percent := (S <> '') and (S[Length(S)] = '%');
  if Result.Percent then
  begin
    Result.Value := ConvNum(System.Copy(S, 1, Length(S) - 1), 1,
      AllowRelative, Relative);
    if Relative then
      Bad('bad number ''' + S + '''');
  end
  else
    Result.Value := Num(S, AllowRelative, Relative);
end;

function Resolve(const M: TParaMeasure; Whole: Double): Double;
begin
  Result := M.Value;
  if M.Percent then
    Result := Whole * M.Value * Double(0.01);
end;

function ParseBool(const S: string): Boolean;
var
  T: string;
begin
  T := LowerCase(S);
  Result := (T = 'true') or (T = '1') or (T = 'yes');
  if not Result and (T <> 'false') and (T <> '0') and (T <> 'no') then
    Bad('cannot convert ''' + T + ''' to bool value');
end;

{ '0.5*F' gives 0.5 and F }
function PartOfFont(const S: string; out Factor: Double;
  out Which: Char): Boolean;
var
  T: string;
begin
  Result := False;
  T := Trim(S);
  Which := #0;
  Factor := 0;
  if (T = '') or not (T[Length(T)] in ['P', 'L', 'f', 'F']) then
    Exit;
  Which := T[Length(T)];
  T := TrimRight(System.Copy(T, 1, Length(T) - 1));
  if (T = '') or (T[Length(T)] <> '*') then
    Exit;
  T := System.Copy(T, 1, Length(T) - 1);
  if not TryStrToFloat(Trim(T), Factor,
    PyTypes.InvariantFloatSettings) then
    Bad('could not convert string to float: ''' + T + '''');
  Result := True;
end;

{ _usConv(): L is the size of the letters of the line, F the largest and
  f the first one under the line }
function LineMeasure(const S: string; L, F, First, Default: Double):
  Double;
var
  Factor: Double;
  Which: Char;
begin
  if Trim(S) = '' then
    Exit(Default);
  if not PartOfFont(S, Factor, Which) then
    Exit(PlainNum(Trim(S)));
  case Which of
    'L': Result := Factor * L;
    'F': Result := Factor * F;
    'f': Result := Factor * First;
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''P''');
  end;
end;

{ ---- frags ---- }

destructor TParaObject.Destroy;
begin
  Picture.Free;
  inherited Destroy;
end;

procedure TParaObject.VRange(H, FontSize: Double; out Low, High: Double);
begin
  if VAlign = 'baseline' then
    Low := 0
  else if (VAlign = 'text-top') or (VAlign = 'top') then
    Low := FontSize - H
  else if VAlign = 'middle' then
    Low := FontSize - (Double(1.2) * FontSize + H) * 0.5
  else if (VAlign = 'text-bottom') or (VAlign = 'bottom') then
    Low := FontSize - Double(1.2) * FontSize
  else if VAlign = 'super' then
    Low := 0.5 * FontSize
  else if VAlign = 'sub' then
    Low := -0.5 * FontSize
  else
    Low := Resolve(VShift, FontSize);
  High := Low + H;
end;

function TParaFrag.Clone: TParaFrag;
var
  B: Boolean;
begin
  Result := TParaFrag.Create;
  Result.Tag := Tag;
  Result.Text := Text;
  Result.FontName := FontName;
  Result.Bold := Bold;
  Result.Italic := Italic;
  Result.Greek := Greek;
  Result.NoBreak := NoBreak;
  Result.LineBreak := LineBreak;
  Result.IsBullet := IsBullet;
  Result.FontSize := FontSize;
  Result.Rise := Rise;
  Result.TextColor := TextColor;
  Result.BackColor := BackColor;
  Result.Lines := Lines;
  Result.Links := Links;
  Result.Obj := Obj;
  Result.Kind := Kind;
  for B := False to True do
  begin
    Result.LineColor[B] := LineColor[B];
    Result.HasLineColor[B] := HasLineColor[B];
    Result.HasLineWidth[B] := HasLineWidth[B];
    Result.HasLineOffset[B] := HasLineOffset[B];
    Result.HasLineGap[B] := HasLineGap[B];
    Result.LineWidth[B] := LineWidth[B];
    Result.LineOffset[B] := LineOffset[B];
    Result.LineGap[B] := LineGap[B];
    Result.LineKind[B] := LineKind[B];
  end;
  Result.SupRise := SupRise;
  Result.SupSize := SupSize;
  Result.Closing := Closing;
  Result.Anchor := Anchor;
end;

function SameLines(const A, B: TTextLines): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
    Result := Result and (A[I].Id = B[I].Id) and
      (A[I].Under = B[I].Under);
end;

function SameLinks(const A, B: TTextLinks): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
    Result := Result and (A[I].Id = B[I].Id) and
      (A[I].Target = B[I].Target);
end;

{ sameFrag() }
function SameLook(A, B: TParaFrag): Boolean;
begin
  Result := (A.Obj = nil) and (B.Obj = nil) and not A.LineBreak and
    not B.LineBreak and (A.FontName = B.FontName) and
    (A.FontSize = B.FontSize) and
    PdfColors.SameColor(A.TextColor, B.TextColor) and
    (A.Rise = B.Rise) and SameLines(A.Lines, B.Lines) and
    SameLinks(A.Links, B.Links) and
    PdfColors.SameColor(A.BackColor, B.BackColor) and
    (A.NoBreak = B.NoBreak);
end;

{ ---- the parser ---- }

type
  TParaParser = class(THTMLParser)
  private
    FPara: TParagraph;
    FStack, FOut, FBullets: TParaFrags;
    FHasBullet: Boolean;
    FLinkCount, FLineCount: Integer;
    FSeq: TSequencer;
    FNames, FValues: TStringArray;
    function Top: TParaFrag;
    procedure Error(const Msg: string);
    function Push(const Tag: string): TParaFrag;
    function PopTag(const Tag: string): TParaFrag;
    procedure NewLine(Under: Boolean);
    function HasAttr(const Name: string; out Value: string): Boolean;
    function Attr(const Name: string): string;
    procedure BadAttr(const Name: string);
    procedure FontAttrs(F: TParaFrag; Family, Links, Styles: Boolean;
      out Target: string; out Underline: Boolean);
    procedure LineAttrs(F: TParaFrag; Under: Boolean; const Tag: string);
    function LineValue(const Tag, Name, S: string): string;
    procedure StartLink(const Tag: string);
    procedure StartAnchor;
    procedure StartImage;
    procedure EndImage;
    procedure StartRaised(const Tag: string);
    procedure StartUnichar;
    procedure StartSeq;
    procedure StyleAttrs(var S: TParagraphStyle; Bullet: Boolean);
    function FirstFrag(Bullet: Boolean): TParaFrag;
    procedure NewObject(F: TParaFrag; const Kind: string);
  public
    constructor Create(Para: TParagraph);
    procedure Parse(const Text: string);
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleEndTag(const Tag: string); override;
    procedure HandleData(const Data: string); override;
    procedure HandleEntityRef(const Name: string); override;
    procedure HandleCharRef(const Name: string); override;
  end;

constructor TParaParser.Create(Para: TParagraph);
begin
  inherited Create(False);
  FPara := Para;
  FSeq := PdfStyles.Sequencer;
end;

procedure TParaParser.Error(const Msg: string);
begin
  Bad('paraparser: syntax error: ' + Msg);
end;

function TParaParser.Top: TParaFrag;
begin
  if Length(FStack) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('list index out of range');
  Result := FStack[High(FStack)];
end;

function TParaParser.Push(const Tag: string): TParaFrag;
begin
  Result := FPara.CloneFrag(Top);
  Result.Tag := Tag;
  SetLength(FStack, Length(FStack) + 1);
  FStack[High(FStack)] := Result;
end;

function TParaParser.PopTag(const Tag: string): TParaFrag;
begin
  Result := Top;
  SetLength(FStack, High(FStack));
  if Result.Tag <> Tag then
    Bad('Parse error: saw </' + Tag + '> instead of expected </' +
      Result.Tag + '>');
end;

procedure TParaParser.NewLine(Under: Boolean);
var
  F: TParaFrag;
  L: TTextLine;
  S: TParagraphStyle;
begin
  F := Top;
  S := FPara.FStyle;
  L.Id := FLineCount;
  Inc(FLineCount);
  L.Under := Under;
  if Under then
  begin
    L.Color := S.UnderlineColor;
    L.Width := S.UnderlineWidth;
    L.Offset := S.UnderlineOffset;
    L.Gap := S.UnderlineGap;
  end
  else
  begin
    L.Color := S.StrikeColor;
    L.Width := S.StrikeWidth;
    L.Offset := S.StrikeOffset;
    L.Gap := S.StrikeGap;
  end;
  if F.HasLineColor[Under] then
    L.Color := F.LineColor[Under];
  if F.HasLineWidth[Under] then
    L.Width := F.LineWidth[Under];
  if F.HasLineOffset[Under] then
    L.Offset := F.LineOffset[Under];
  if F.HasLineGap[Under] then
    L.Gap := F.LineGap[Under];
  L.Rise := F.Rise;
  if (F.LineKind[Under] = '') or (F.LineKind[Under] = 'single') then
    L.Repeats := 1
  else if F.LineKind[Under] = 'double' then
    L.Repeats := 2
  else if F.LineKind[Under] = 'triple' then
    L.Repeats := 3
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + F.LineKind[Under] + '''');
  F.Lines := System.Copy(F.Lines);
  SetLength(F.Lines, Length(F.Lines) + 1);
  F.Lines[High(F.Lines)] := L;
end;

function TParaParser.HasAttr(const Name: string; out Value: string):
  Boolean;
var
  I: Integer;
begin
  Value := '';
  Result := False;
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
    begin
      Value := FValues[I];
      Result := True;
    end;
end;

function TParaParser.Attr(const Name: string): string;
begin
  HasAttr(Name, Result);
end;

procedure TParaParser.BadAttr(const Name: string);
begin
  Error('invalid attribute name ' + Name);
end;

{ _CheckUS }
function TParaParser.LineValue(const Tag, Name, S: string): string;
var
  Factor: Double;
  Which: Char;
begin
  Result := Trim(S);
  if Result = '' then
    Exit;
  try
    if PartOfFont(Result, Factor, Which) then
    begin
      if Which = 'P' then
        Result := Json.PythonFloatRepr(FStack[0].FontSize * Factor);
    end
    else
      PlainNum(Result);
  except
    on EPyError do
      Bad('<' + Tag + '> invalid value ''' + S + ''' for attribute ' +
        Name);
  end;
end;

{ the attributes of font, span, link and a }
procedure TParaParser.FontAttrs(F: TParaFrag; Family, Links,
  Styles: Boolean; out Target: string; out Underline: Boolean);
var
  I: Integer;
  N, V: string;
  Rel: Boolean;
  Size: Double;
begin
  Target := '';
  Underline := FPara.FStyle.LinkUnderline;
  Size := F.FontSize;
  for I := 0 to High(FNames) do
  begin
    N := FNames[I];
    V := FValues[I];
    if (N = 'size') or (N = 'fontsize') then
    begin
      F.FontSize := Num(V, True, Rel);
      if Rel then
        F.FontSize := F.FontSize + Size;
    end
    else if (N = 'face') or (N = 'name') or (N = 'fontname') then
    begin
      if Family then
        PdfFonts.FontFamily(V, F.FontName, F.Bold, F.Italic)
      else
        F.FontName := V;
    end
    else if (N = 'fg') or (N = 'color') or (N = 'textcolor') then
      F.TextColor := PdfColors.ToColor(V)
    else if (N = 'backcolor') or (N = 'bgcolor') then
      F.BackColor := PdfColors.ToColor(V)
    else if Styles and (N = 'style') then
    begin
      if F.Tag = 'span' then
        Bad('findSpanStyle not implemented in this parser');
    end
    else if not Links then
      BadAttr(N)
    else if (N = 'dest') or (N = 'destination') or (N = 'target') or
      (N = 'href') or (N = 'link') then
      Target := V
    else if (N = 'ucolor') or (N = 'underlinecolor') then
    begin
      F.LineColor[True] := PdfColors.ToColor(V);
      F.HasLineColor[True] := True;
    end
    else if (N = 'uoffset') or (N = 'underlineoffset') then
    begin
      F.LineOffset[True] := LineValue('link', 'underlineOffset', V);
      F.HasLineOffset[True] := True;
    end
    else if (N = 'uwidth') or (N = 'underlinewidth') then
    begin
      F.LineWidth[True] := LineValue('link', 'underlineWidth', V);
      F.HasLineWidth[True] := True;
    end
    else if (N = 'ugap') or (N = 'underlinegap') then
    begin
      F.LineGap[True] := LineValue('link', 'underlineGap', V);
      F.HasLineGap[True] := True;
    end
    else if N = 'underline' then
      Underline := ParseBool(V)
    else if (N = 'ukind') or (N = 'underlinekind') then
      F.LineKind[True] := V
    else
      BadAttr(N);
  end;
end;

{ the attributes of u and strike }
procedure TParaParser.LineAttrs(F: TParaFrag; Under: Boolean;
  const Tag: string);
var
  I: Integer;
  N, V: string;
begin
  for I := 0 to High(FNames) do
  begin
    N := FNames[I];
    V := FValues[I];
    if N = 'color' then
    begin
      F.LineColor[Under] := PdfColors.ToColor(V);
      F.HasLineColor[Under] := True;
    end
    else if N = 'width' then
    begin
      F.LineWidth[Under] := LineValue(Tag, Tag + 'Width', V);
      F.HasLineWidth[Under] := True;
    end
    else if N = 'offset' then
    begin
      F.LineOffset[Under] := LineValue(Tag, Tag + 'Offset', V);
      F.HasLineOffset[Under] := True;
    end
    else if N = 'gap' then
    begin
      F.LineGap[Under] := LineValue(Tag, Tag + 'Gap', V);
      F.HasLineGap[Under] := True;
    end
    else if N = 'kind' then
      F.LineKind[Under] := V
    else
      BadAttr(N);
  end;
end;

procedure TParaParser.StartLink(const Tag: string);
var
  F: TParaFrag;
  L: TTextLink;
  Under: Boolean;
begin
  F := Push(Tag);
  FontAttrs(F, False, True, False, L.Target, Under);
  L.Target := PyStr.Strip(L.Target);
  L.Id := FLinkCount;
  Inc(FLinkCount);
  F.Links := System.Copy(F.Links);
  SetLength(F.Links, Length(F.Links) + 1);
  F.Links[High(F.Links)] := L;
  if Under then
    NewLine(True);
end;

procedure TParaParser.StartAnchor;
var
  F: TParaFrag;
  I: Integer;
  Name: string;
begin
  for I := 0 to High(FNames) do
    if FNames[I] <> 'name' then
      BadAttr(FNames[I]);
  Name := PyStr.Strip(Attr('name'));
  if Name = '' then
    Error('<a name="..."/> anchor variant requires non-blank name');
  F := Push('a');
  F.Closing := 'anchor';
  F.Anchor := Attr('name');
end;

procedure TParaParser.NewObject(F: TParaFrag; const Kind: string);
begin
  F.Obj := TParaObject(FPara.KeepObj(TParaObject.Create));
  F.Obj.Kind := Kind;
end;

procedure TParaParser.StartImage;
var
  F: TParaFrag;
  O: TParaObject;
  Rel: Boolean;
  I: Integer;
  N, V: string;
  Pic: TPdfPicture;
const
  PLACES: array[0..7] of string = ('baseline', 'sub', 'super', 'top',
    'text-top', 'middle', 'bottom', 'text-bottom');

  { _valignpc }
  procedure VAlign;
  var
    K: Integer;
  begin
    V := LowerCase(V);
    O.VAlign := '';
    for K := 0 to High(PLACES) do
      if PLACES[K] = V then
        O.VAlign := V;
    if O.VAlign <> '' then
      Exit;
    O.VShift.Percent := (V <> '') and (V[Length(V)] = '%');
    if O.VShift.Percent then
      O.VShift.Value := ConvNum(System.Copy(V, 1, Length(V) - 1), 1,
        True, Rel)
    else
      O.VShift.Value := Num(V, True, Rel);
  end;

begin
  if Attr('src') = '' then
    Error('<img> needs src attribute');
  F := Push('img');
  F.Closing := 'img';
  O := TParaObject(FPara.KeepObj(TParaObject.Create));
  O.Kind := 'img';
  O.VAlign := 'bottom';
  O.Source := Attr('src');
  Pic := TPdfPicture.CreateFromFile(O.Source);
  O.Width.Value := Pic.Width;
  O.Height.Value := Pic.Height;
  if Pic.Jpeg = '' then
    O.Picture := Pic
  else
    Pic.Free;
  for I := 0 to High(FNames) do
  begin
    N := FNames[I];
    V := FValues[I];
    if N = 'width' then
      O.Width := NumPct(V, False, Rel)
    else if N = 'height' then
      O.Height := NumPct(V, False, Rel)
    else if N = 'valign' then
      VAlign
    else if N <> 'src' then
      BadAttr(N);
  end;
  { it counts from the end of the mark on: until then there must be no
    text }
  F.Anchor := IntToStr(FPara.FPool.IndexOf(O));
end;

procedure TParaParser.EndImage;
var
  F: TParaFrag;
begin
  F := Top;
  if F.Closing = '' then
    Bad('Parser failure in <img/>');
  F.Obj := TParaObject(FPara.FPool[StrToInt(F.Anchor)]);
  F.Closing := '';
  F.Anchor := '';
  HandleData('');
  PopTag('img');
end;

{ super and sub }
procedure TParaParser.StartRaised(const Tag: string);
var
  F: TParaFrag;
  I: Integer;
  Rise: Double;

  { fontSizeNormalize() }
  function Normal(const S: string; Default: Double): Double;
  var
    M: TParaMeasure;
    Rel: Boolean;
  begin
    if S = '' then
      Exit(Default);
    M := NumPct(S, True, Rel);
    Result := Resolve(M, F.FontSize);
    if Rel then
      Result := Result + F.FontSize;
  end;

begin
  F := Push(Tag);
  for I := 0 to High(FNames) do
    if FNames[I] = 'rise' then
      F.SupRise := FValues[I]
    else if FNames[I] = 'size' then
      F.SupSize := FValues[I]
    else
      BadAttr(FNames[I]);
  try
    Rise := Normal(F.SupRise, F.FontSize * 0.5);
    if Tag = 'super' then
      F.Rise := F.Rise + Rise
    else
      F.Rise := F.Rise - Rise;
    F.FontSize := Normal(F.SupSize, F.FontSize - Min(Double(2),
      Double(0.2) * F.FontSize));
  except
    on E: EPyError do
      Bad('<sup|sub> invalid value: ' + E.Message);
  end;
end;

procedure TParaParser.StartUnichar;
var
  V: string;
  Code: Integer;
  F: TParaFrag;
begin
  if HasAttr('name', V) then
  begin
    if Attr('code') <> '' then
      Error('<unichar/> invalid with both name and code attributes');
    try
      V := UnicodeDataX.Lookup(V);
    except
      on EPyError do
        Error('<unichar/> invalid name attribute'#10'"' + V + '"');
    end;
    HandleData(V);
  end
  else if HasAttr('code', V) then
  begin
    V := LowerCase(PyStr.Strip(V));
    if System.Copy(V, 1, 2) = '0x' then
      V := '$' + System.Copy(V, 3, MaxInt)
    else if System.Copy(V, 1, 2) = '0b' then
      V := '%' + System.Copy(V, 3, MaxInt)
    else if System.Copy(V, 1, 2) = '0o' then
      V := '&' + System.Copy(V, 3, MaxInt);
    if not TryStrToInt(V, Code) or (Code < 0) or (Code > $10FFFF) then
      Error('<unichar/> invalid code attribute ''' + Attr('code') +
        '''');
    HandleData(PyStr.FromCodePoints([Code]));
  end
  else if Length(FNames) > 0 then
    Error('<unichar/> invalid attribute ' + FNames[0]);
  F := Push('unichar');
  F.Closing := 'unichar';
end;

procedure TParaParser.StartSeq;
var
  V, Id, S: string;
begin
  if HasAttr('template', V) then
  begin
    HandleData(FSeq.Format(V));
    Exit;
  end;
  Id := Attr('id');
  V := Attr('inc');
  if V = '' then
    S := FSeq.NextText(Id)
  else
  begin
    S := FSeq.ThisText(Id);
    if LowerCase(V) <> 'no' then
      FSeq.Reset(Id, FSeq.This + StrToInt(V));
  end;
  HandleData(S);
end;

{ the attributes of para and bullet }
procedure TParaParser.StyleAttrs(var S: TParagraphStyle;
  Bullet: Boolean);
var
  I: Integer;
  N, V: string;
  D: Double;

  procedure Take(var Field: Double);
  var
    Rel: Boolean;
  begin
    D := Num(V, True, Rel);
    if Rel then
      D := D + Field;
    Field := D;
  end;

  function BulletAttr: Boolean;
  begin
    Result := True;
    if N = 'bulletfontname' then
      S.BulletFontName := V
    else if N = 'bulletfontsize' then
      Take(S.BulletFontSize)
    else if N = 'bulletoffsety' then
      Take(S.BulletOffsetY)
    else if N = 'bulletindent' then
      Take(S.BulletIndent)
    else if N = 'bulletcolor' then
      S.BulletColor := PdfColors.ToColor(V)
    else if N = 'bulletanchor' then
    begin
      S.BulletAnchor := LowerCase(V);
      if (S.BulletAnchor <> 'start') and (S.BulletAnchor <> 'middle') and
        (S.BulletAnchor <> 'end') and (S.BulletAnchor <> 'numeric') then
        Bad('illegal bullet anchor ''' + S.BulletAnchor + '''');
    end
    else
      Result := False;
  end;

  procedure ParaAttr;
  var
    Pad: Double;
    K: Integer;
  begin
    if (N = 'font') or (N = 'face') or (N = 'fontname') then
      S.FontName := V
    else if (N = 'size') or (N = 'fontsize') then
      Take(S.FontSize)
    else if N = 'leading' then
      Take(S.Leading)
    else if N = 'autoleading' then
    begin
      S.AutoLeading := LowerCase(V);
      if (S.AutoLeading <> '') and (S.AutoLeading <> 'min') and
        (S.AutoLeading <> 'max') and (S.AutoLeading <> 'off') then
        Bad('Invalid autoLeading=''' + S.AutoLeading + '''');
    end
    else if (N = 'lindent') or (N = 'leftindent') then
      Take(S.LeftIndent)
    else if (N = 'rindent') or (N = 'rightindent') then
      Take(S.RightIndent)
    else if (N = 'findent') or (N = 'firstlineindent') then
      Take(S.FirstLineIndent)
    else if (N = 'align') or (N = 'alignment') then
      S.Alignment := PdfStyles.ParseAlign(V)
    else if (N = 'spaceb') or (N = 'spacebefore') then
      Take(S.SpaceBefore)
    else if (N = 'spacea') or (N = 'spaceafter') then
      Take(S.SpaceAfter)
    else if (N = 'color') or (N = 'fg') or (N = 'textcolor') then
      S.TextColor := PdfColors.ToColor(V)
    else if (N = 'backcolor') or (N = 'bgcolor') or (N = 'bg') then
      S.BackColor := PdfColors.ToColor(V)
    else if N = 'justifybreaks' then
      S.JustifyBreaks := ParseBool(V)
    else if N = 'justifylastline' then
    begin
      if not TryStrToInt(Trim(V), S.JustifyLastLine) then
        Bad('cannot convert ''' + V + ''' to int');
    end
    else if N = 'allowwidows' then
      S.AllowWidows := ParseBool(V)
    else if N = 'alloworphans' then
      S.AllowOrphans := ParseBool(V)
    else if N = 'splitlongwords' then
      S.SplitLongWords := ParseBool(V)
    else if N = 'borderwidth' then
      Take(S.BorderWidth)
    else if N = 'borderpadding' then
    begin
      Pad := S.BorderPadding[0];
      Take(Pad);
      for K := 0 to 3 do
        S.BorderPadding[K] := Pad;
    end
    else if N = 'bordercolor' then
      S.BorderColor := PdfColors.ToColor(V)
    else if N = 'borderradius' then
      Take(S.BorderRadius)
    else if N = 'texttransform' then
    begin
      S.TextTransform := LowerCase(Trim(V));
      if (S.TextTransform <> '') and (S.TextTransform <> 'uppercase') and
        (S.TextTransform <> 'lowercase') and
        (S.TextTransform <> 'capitalize') and
        (S.TextTransform <> 'none') then
        Bad('cannot convert textTransform=''' + S.TextTransform + '''');
    end
    else if N = 'enddots' then
      S.EndDots := V
    else if N = 'underlinewidth' then
      S.UnderlineWidth := LineValue('para', 'underlineWidth', V)
    else if N = 'underlinecolor' then
      S.UnderlineColor := PdfColors.ToColor(V)
    else if N = 'underlineoffset' then
      S.UnderlineOffset := LineValue('para', 'underlineOffset', V)
    else if N = 'underlinegap' then
      S.UnderlineGap := LineValue('para', 'underlineGap', V)
    else if N = 'strikewidth' then
      S.StrikeWidth := LineValue('para', 'strikeWidth', V)
    else if N = 'strikecolor' then
      S.StrikeColor := PdfColors.ToColor(V)
    else if N = 'strikeoffset' then
      S.StrikeOffset := LineValue('para', 'strikeOffset', V)
    else if N = 'strikegap' then
      S.StrikeGap := LineValue('para', 'strikeGap', V)
    else if N = 'spaceshrinkage' then
      Take(S.SpaceShrinkage)
    else
      BadAttr(N);
  end;

begin
  for I := 0 to High(FNames) do
  begin
    N := FNames[I];
    V := FValues[I];
    if Bullet then
    begin
      { the short names are those of the bullet here }
      if (N = 'font') or (N = 'face') then
        N := 'bulletfontname'
      else if (N = 'size') or (N = 'fontsize') then
        N := 'bulletfontsize'
      else if N = 'offsety' then
        N := 'bulletoffsety'
      else if N = 'indent' then
        N := 'bulletindent'
      else if (N = 'color') or (N = 'fg') then
        N := 'bulletcolor'
      else if N = 'anchor' then
        N := 'bulletanchor';
      if not BulletAttr then
        BadAttr(N);
      Continue;
    end;
    if N = 'bfont' then
      N := 'bulletfontname'
    else if N = 'bfontsize' then
      N := 'bulletfontsize'
    else if N = 'boffsety' then
      N := 'bulletoffsety'
    else if N = 'bindent' then
      N := 'bulletindent'
    else if N = 'bcolor' then
      N := 'bulletcolor'
    else if N = 'banchor' then
      N := 'bulletanchor';
    if not BulletAttr then
      ParaAttr;
  end;
end;

{ _initial_frag }
function TParaParser.FirstFrag(Bullet: Boolean): TParaFrag;
var
  S: TParagraphStyle;
begin
  StyleAttrs(FPara.FStyle, Bullet);
  S := FPara.FStyle;
  Result := TParaFrag(FPara.KeepObj(TParaFrag.Create));
  Result.BackColor := PdfColors.NoColor;
  if Bullet then
  begin
    PdfFonts.FontFamily(S.BulletFontName, Result.FontName, Result.Bold,
      Result.Italic);
    Result.FontSize := S.BulletFontSize;
    Result.TextColor := S.BulletColor;
    if Result.TextColor.Kind = ckNone then
      Result.TextColor := S.TextColor;
  end
  else
  begin
    PdfFonts.FontFamily(S.FontName, Result.FontName, Result.Bold,
      Result.Italic);
    Result.FontSize := S.FontSize;
    Result.TextColor := S.TextColor;
  end;
  FLinkCount := 0;
  FLineCount := 0;
end;

procedure TParaParser.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  F: TParaFrag;
  Link, V: string;
  Under: Boolean;
  I: Integer;
  Order: TStringArray;
begin
  FNames := AttrNames;
  FValues := AttrValues;
  if (Tag = 'b') or (Tag = 'strong') then
    Push(Tag).Bold := True
  else if (Tag = 'i') or (Tag = 'em') then
    Push(Tag).Italic := True
  else if (Tag = 'u') or (Tag = 'strike') then
  begin
    F := Push(Tag);
    if Tag = 'u' then
      LineAttrs(F, True, 'underline')
    else
      LineAttrs(F, False, 'strike');
    NewLine(Tag = 'u');
  end
  else if Tag = 'link' then
    StartLink(Tag)
  else if Tag = 'a' then
  begin
    if HasAttr('name', V) then
      StartAnchor
    else
      StartLink(Tag);
  end
  else if Tag = 'img' then
    StartImage
  else if (Tag = 'super') or (Tag = 'sup') then
    StartRaised('super')
  else if Tag = 'sub' then
    StartRaised('sub')
  else if Tag = 'nobr' then
  begin
    if Length(FNames) > 0 then
      BadAttr(FNames[0]);
    Push(Tag).NoBreak := True;
  end
  else if Tag = 'greek' then
    Push(Tag).Greek := True
  else if Tag = 'unichar' then
    StartUnichar
  else if (Tag = 'font') or (Tag = 'span') then
  begin
    F := Push(Tag);
    FontAttrs(F, True, False, True, Link, Under);
  end
  else if Tag = 'br' then
  begin
    F := Push(Tag);
    F.Closing := 'br';
    F.LineBreak := True;
  end
  else if Tag = 'para' then
  begin
    F := FirstFrag(False);
    F.Tag := 'para';
    FStack := nil;
    SetLength(FStack, 1);
    FStack[0] := F;
  end
  else if Tag = 'bullet' then
  begin
    if FHasBullet then
      Error('only one <bullet> tag allowed');
    FHasBullet := True;
    F := FirstFrag(True);
    F.IsBullet := True;
    F.Tag := 'bullet';
    SetLength(FStack, Length(FStack) + 1);
    FStack[High(FStack)] := F;
  end
  else if Tag = 'seqdefault' then
    FSeq.SetDefaultCounter(Attr('id'))
  else if Tag = 'seqreset' then
    FSeq.Reset(Attr('id'), StrToIntDef(Trim(Attr('base')), 0))
  else if Tag = 'seqchain' then
  begin
    Order := PyStr.Split(Attr('order'));
    for I := 0 to High(Order) - 1 do
      FSeq.Chain(Order[I], Order[I + 1]);
  end
  else if Tag = 'seqformat' then
  begin
    if not HasAttr('value', V) then
      V := '1';
    FSeq.SetFormat(Attr('id'), V);
  end
  else if Tag = 'seq' then
    StartSeq
  else if Tag = 'ondraw' then
  begin
    if not HasAttr('name', V) then
      Error('<onDraw> needs at least a name attribute');
    F := Push(Tag);
    NewObject(F, 'onDraw');
    F.Obj.Name := V;
    F.Obj.ALabel := Attr('label');
    HandleData('');
    PopTag(Tag);
  end;
end;

procedure TParaParser.HandleEndTag(const Tag: string);
const
  SIMPLE: array[0..15] of string = ('b', 'strong', 'i', 'em', 'u',
    'strike', 'link', 'super', 'sub', 'nobr', 'greek', 'unichar', 'font',
    'span', 'para', 'bullet');
var
  F: TParaFrag;
  I: Integer;
begin
  if Tag = 'sup' then
    PopTag('super')
  else if Tag = 'img' then
    EndImage
  else if Tag = 'br' then
  begin
    F := Top;
    if not ((F.Closing = 'br') and F.LineBreak) then
      Bad('Parser failure in <br/>');
    F.Closing := '';
    HandleData('');
    PopTag('br');
  end
  else if Tag = 'a' then
  begin
    F := Top;
    if F.Closing <> '' then
    begin
      if not ((F.Closing = 'anchor') and (F.Anchor <> '')) then
        Bad('Parser failure in <a/>');
      NewObject(F, 'anchor');
      F.Obj.ALabel := 'anchor';
      F.Obj.Name := F.Anchor;
      F.Closing := '';
      F.Anchor := '';
      HandleData('');
    end;
    PopTag('a');
  end
  else
    for I := 0 to High(SIMPLE) do
      if SIMPLE[I] = Tag then
        PopTag(Tag);
end;

procedure TParaParser.HandleData(const Data: string);
var
  F: TParaFrag;
  S: string;
begin
  S := Data;
  F := FPara.CloneFrag(Top);
  if F.Obj <> nil then
  begin
    if S <> '' then
      Error('Only empty <' + F.Obj.Kind + '> tag allowed');
  end
  else if F.Closing <> '' then
  begin
    if S <> '' then
      Error('No content allowed in ' + F.Closing + ' tag');
    Exit;
  end
  else if F.Greek then
  begin
    F.FontName := 'symbol';
    S := PdfFonts.SymbolText(S);
  end;
  F.FontName := PdfFonts.FamilyFont(F.FontName, F.Bold, F.Italic);
  F.Text := S;
  if F.IsBullet then
  begin
    F.IsBullet := False;
    SetLength(FBullets, Length(FBullets) + 1);
    FBullets[High(FBullets)] := F;
  end
  else
  begin
    SetLength(FOut, Length(FOut) + 1);
    FOut[High(FOut)] := F;
  end;
end;

procedure TParaParser.HandleEntityRef(const Name: string);
var
  S: string;
begin
  { these two are other signs in Adobe's fonts }
  if Name = 'lang' then
    S := #$E2#$8C#$A9
  else if Name = 'rang' then
    S := #$E2#$8C#$AA
  else
  begin
    S := Html.HtmlUnescape('&' + Name + ';');
    { a longer name of which only the beginning is known }
    if (S <> '') and (S[Length(S)] = ';') and (Name <> 'semi') then
      S := '&' + Name + ';';
  end;
  HandleData(S);
end;

procedure TParaParser.HandleCharRef(const Name: string);
var
  Code: Integer;
  S: string;
begin
  S := Name;
  if (S <> '') and (S[1] in ['x', 'X']) then
    S := '$' + System.Copy(S, 2, MaxInt);
  if TryStrToInt(S, Code) then
    HandleData(PyStr.FromCodePoints([Code]));
end;

procedure TParaParser.Parse(const Text: string);
var
  S, T: string;
begin
  S := Text;
  T := TrimLeft(System.Copy(TrimLeft(S), 2, MaxInt));
  if not ((S <> '') and (S[1] = '<') and
    (System.Copy(T, 1, 4) = 'para') and
    ((System.Copy(T, 5, 1) = '>') or (System.Copy(T, 5, 2) = '/>') or
    ((Length(T) > 4) and (T[5] in BLANKS)))) then
    S := '<para>' + S + '</para>';
  try
    Feed(S);
  except
    on E: EPyError do
    begin
      E.Message := E.Message + #10'paragraph text ''' + S +
        ''' caused exception';
      raise;
    end;
  end;
  if Length(FStack) > 0 then
    Error('parse ended with ' + IntToStr(Length(FStack)) +
      ' unclosed tags');
  FPara.FFrags := FOut;
  FPara.FBulletFrags := FBullets;
end;

{ ---- TParagraph ---- }

constructor TParagraph.Create(const Text: string;
  const AStyle: TParagraphStyle; const Bullet: string);
var
  P: TParaParser;
begin
  CreatePiece(AStyle, Bullet);
  P := TParaParser.Create(Self);
  try
    P.Parse(CleanText(Text));
  finally
    P.Free;
  end;
  Transform;
end;

constructor TParagraph.CreatePiece(const AStyle: TParagraphStyle;
  const Bullet: string);
begin
  inherited Create;
  FPool := TFPList.Create;
  FStyle := AStyle;
  FBullet := Bullet;
  if FBullet = '' then
    FBullet := AStyle.BulletText;
end;

destructor TParagraph.Destroy;
var
  I: Integer;
begin
  if FPool <> nil then
    for I := 0 to FPool.Count - 1 do
      TObject(FPool[I]).Free;
  FPool.Free;
  inherited Destroy;
end;

function TParagraph.KeepObj(O: TObject): TObject;
begin
  FPool.Add(O);
  Result := O;
end;

function TParagraph.CloneFrag(F: TParaFrag): TParaFrag;
begin
  Result := TParaFrag(KeepObj(F.Clone));
end;

function TParagraph.NewWord(AWidth: Double; Flags: TWordFlags): TFragWord;
begin
  Result := TFragWord(KeepObj(TFragWord.Create));
  Result.Width := AWidth;
  Result.Flags := Flags;
end;

function TParagraph.StyleSpaceBefore: Double;
begin
  Result := FStyle.SpaceBefore;
end;

function TParagraph.StyleSpaceAfter: Double;
begin
  Result := FStyle.SpaceAfter;
end;

function TParagraph.StyleKeepWithNext: Boolean;
begin
  Result := FStyle.KeepWithNext;
end;

function TParagraph.LineCount: Integer;
begin
  Result := -1;
  if FHasLines then
    Result := Length(FLines);
end;

function TParagraph.IsJustified: Boolean;
begin
  Result := FStyle.Alignment = alJustify;
end;

function TParagraph.BreakBefore: TBreakBefore;
begin
  Result := bbNone;
  if FStyle.PageBreakBefore then
    Result := bbPage
  else if FStyle.FrameBreakBefore then
    Result := bbFrame;
end;

function TParagraph.Identity: string;
begin
  Result := '<TParagraph>' + PyStr.Slice(PlainText, 0, 30);
end;

function TParagraph.AutoLead: string;
begin
  Result := FStyle.AutoLeading;
  if Result = 'off' then
    Result := '';
  if (Result <> '') and (Result <> 'min') and (Result <> 'max') then
    Bad('invalid autoLeading value ''' + Result + '''');
end;

function TParagraph.HasBullet: Boolean;
begin
  Result := (FBullet <> '') or (Length(FBulletFrags) > 0);
end;

{ textTransformFrags() }
procedure TParagraph.Transform;
var
  Kind, S: string;
  I, K: Integer;
  AtStart: Boolean;
begin
  Kind := LowerCase(FStyle.TextTransform);
  if (Kind = '') or (Kind = 'none') then
    Exit;
  if (Kind <> 'lowercase') and (Kind <> 'uppercase') and
    (Kind <> 'capitalize') then
    Bad('ParaStyle.textTransform value ''' + FStyle.TextTransform +
      ''' is invalid');
  AtStart := True;
  for I := 0 to High(FFrags) do
  begin
    S := FFrags[I].Text;
    if S = '' then
      Continue;
    if Kind = 'lowercase' then
      S := PyStr.Lower(S)
    else if Kind = 'uppercase' then
      S := PyStr.Upper(S)
    else if AtStart or (S[1] = ' ') then
      S := PyStr.Title(S)
    else
    begin
      { the first word goes on from the one before }
      K := Pos(' ', S);
      if K > 0 then
        S := System.Copy(S, 1, K - 1) +
          PyStr.Title(System.Copy(S, K, MaxInt));
    end;
    AtStart := S[Length(S)] = ' ';
    FFrags[I].Text := S;
  end;
end;

{ ---- the lines of a plain paragraph ---- }

function TParagraph.IsPlain: Boolean;
begin
  Result := not FHasWords and (Length(FFrags) = 1) and
    (FStyle.EndDots = '') and (FFrags[0].Obj = nil) and
    (FFrags[0].BackColor.Kind = ckNone);
end;

function PlainWord(const S: string): TPlainWord;
begin
  Result := Default(TPlainWord);
  Result.Text := S;
end;

{ _SHYStr: the text without its soft hyphens, and where they were }
procedure TakeSoft(const S: string; out Text: string;
  out Soft: TIntArray);
var
  L: TStringArray;
  I: Integer;
begin
  L := PyStr.Split(S, SOFT_HYPHEN);
  Text := '';
  Soft := nil;
  SetLength(Soft, High(L));
  for I := 0 to High(L) do
  begin
    Text := Text + L[I];
    if I < High(L) then
      Soft[I] := Length(Text);
  end;
end;

{ __shysplit__ }
function SplitSoft(var W: TPlainWord; const FontName: string; FontSize,
  Base, Limit: Double; out A, B: TPlainWord): Boolean;
var
  I, K: Integer;
  Head: string;
  Wide: Double;
begin
  Result := False;
  A := PlainWord('');
  B := PlainWord('');
  W.Shortest := MaxInt;
  for I := High(W.Soft) downto 0 do
  begin
    Head := System.Copy(W.Text, 1, W.Soft[I]);
    Wide := PdfFonts.StringWidth(Head, FontName, FontSize);
    if I = 0 then
      W.Shortest := Wide;
    if Base + Wide > Limit then
      Continue;
    A.Text := Head + '-';
    A.IsSoft := True;
    A.Soft := System.Copy(W.Soft, 0, I);
    B.Text := System.Copy(W.Text, W.Soft[I] + 1, MaxInt);
    B.IsSoft := True;
    B.Soft := System.Copy(W.Soft, I + 1, MaxInt);
    for K := 0 to High(B.Soft) do
      Dec(B.Soft[K], W.Soft[I]);
    Exit(True);
  end;
end;

{ _splitWord(): a word that is too long is cut anywhere }
function CutWord(const S: string; LineWidth: Double;
  const Widths: array of Double; LineNo: Integer; const FontName: string;
  FontSize: Double): TPlainWords;
var
  I: Integer;
  MaxWidth, NextWidth, Wide, NewWidth: Double;
  C, Text: string;

  procedure Add;
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := PlainWord(Text);
    Result[High(Result)].Split := True;
  end;

begin
  Result := nil;
  Text := '';
  MaxWidth := Widths[Min(High(Widths), LineNo)];
  NextWidth := Widths[Min(High(Widths), LineNo + 1)];
  I := 1;
  while I <= Length(S) do
  begin
    C := CharAt(S, I);
    Inc(I, Length(C));
    Wide := PdfFonts.StringWidth(C, FontName, FontSize);
    NewWidth := LineWidth + Wide;
    if (NewWidth > MaxWidth) and ((Text <> '') or (Wide <= NextWidth)) then
    begin
      Add;
      Inc(LineNo);
      MaxWidth := Widths[Min(High(Widths), LineNo)];
      NewWidth := Wide;
      Text := '';
    end;
    Text := Text + C;
    LineWidth := NewWidth;
  end;
  Add;
  Result[High(Result)].IsEnd := True;
end;

procedure TParagraph.MakePlainLines(const Widths: array of Double);
var
  F: TParaFrag;
  Todo, Line: TPlainWords;
  Texts: TStringArray;
  I, LineNo: Integer;
  Space, Hyphen, Current, Wide, NewWidth, Limit, MaxWidth, NextMax: Double;
  Forced, Gone, Some: Boolean;
  W, A, B: TPlainWord;
  Head: string;

  procedure Put(const L: TPlainWords);
  var
    K, N: Integer;
  begin
    N := Length(Todo);
    SetLength(Todo, N + Length(L));
    for K := N - 1 downto 0 do
      Todo[K + Length(L)] := Todo[K];
    for K := 0 to High(L) do
      Todo[K] := L[K];
  end;

  procedure PutPair;
  var
    L: TPlainWords;
  begin
    L := nil;
    SetLength(L, 2);
    L[0] := A;
    L[1] := B;
    Put(L);
  end;

  procedure Take;
  var
    K: Integer;
  begin
    W := Todo[0];
    for K := 1 to High(Todo) do
      Todo[K - 1] := Todo[K];
    SetLength(Todo, High(Todo));
  end;

  procedure AddWord;
  begin
    SetLength(Line, Length(Line) + 1);
    Line[High(Line)] := W;
  end;

  procedure EndLine(Width: Double);
  begin
    if Width > FWidest then
      FWidest := Width;
    SetLength(FLines, Length(FLines) + 1);
    FLines[High(FLines)] := Default(TParaLine);
    FLines[High(FLines)].Extra := MaxWidth - Width;
    FLines[High(FLines)].Words := Line;
    Line := nil;
  end;

begin
  F := FFrags[0];
  PdfFonts.GetAscentDescent(F.FontName, F.FontSize, FAscent, FDescent);
  Todo := nil;
  Line := nil;
  if FHasPlain then
  begin
    Todo := System.Copy(FPlain);
    Some := False;
    for I := 0 to High(Todo) do
      Some := Some or (BothTrim(Todo[I].Text) <> '');
    if not Some then
      Exit;
  end
  else
  begin
    Texts := Words(BothTrim(F.Text));
    if BothTrim(F.Text) = '' then
      Exit;
    SetLength(Todo, Length(Texts));
    for I := 0 to High(Texts) do
      Todo[I] := PlainWord(Texts[I]);
  end;
  LineNo := 0;
  MaxWidth := Widths[0];
  Space := WidthOf(' ', F);
  Hyphen := WidthOf('-', F);
  Current := -Space;
  Forced := False;
  while Length(Todo) > 0 do
  begin
    Take;
    Gone := False;
    if (W.Text = '') and W.Split then
      Forced := True
    else if Pos(SOFT_HYPHEN, W.Text) > 0 then
    begin
      TakeSoft(W.Text, Head, W.Soft);
      W.Text := Head;
      W.IsSoft := True;
      W.Split := False;
      W.IsEnd := False;
    end;
    Wide := WidthOf(W.Text, F);
    NewWidth := Current + Space + Wide;
    Limit := MaxWidth + FStyle.SpaceShrinkage * Space * Length(Line);
    if (NewWidth > Limit) and not Forced then
    begin
      if W.IsSoft then
      begin
        if SplitSoft(W, F.FontName, F.FontSize,
          Current + Space + Hyphen - Double(1E-8), Limit, A, B) then
        begin
          PutPair;
          Forced := True;
          Continue;
        end;
        if Length(Line) > 0 then
        begin
          { a part of it may fit into the next line }
          NextMax := Widths[Min(High(Widths), LineNo)];
          if (W.Shortest + Hyphen + Double(1E-8) <= NextMax) and
            SplitSoft(W, F.FontName, F.FontSize, Hyphen - Double(1E-8),
            NextMax, A, B) then
          begin
            A := W;
            Put([A]);
            Forced := True;
            Gone := True;
            NewWidth := Current;
          end;
        end;
      end;
      if FStyle.SplitLongWords and not (W.Split or Forced) then
        if Wide > Widths[Min(LineNo, High(Widths))] then
        begin
          Put(CutWord(W.Text, Current + Space, Widths, LineNo,
            F.FontName, F.FontSize));
          Forced := True;
          Continue;
        end;
    end;
    if (NewWidth <= Limit) or (Length(Line) = 0) or Forced then
    begin
      if not Gone and (W.Text <> '') then
        AddWord;
      if Forced then
      begin
        Forced := False;
        EndLine(NewWidth);
        Current := -Space;
        Inc(LineNo);
        MaxWidth := Widths[Min(High(Widths), LineNo)];
      end
      else
        Current := NewWidth;
    end
    else
    begin
      EndLine(Current);
      AddWord;
      Current := Wide;
      Inc(LineNo);
      MaxWidth := Widths[Min(High(Widths), LineNo)];
    end;
  end;
  if Length(Line) > 0 then
    EndLine(Current);
end;

{ ---- words of several looks ---- }

procedure AddPart(W: TFragWord; F: TParaFrag; const S: string);
begin
  SetLength(W.Parts, Length(W.Parts) + 1);
  W.Parts[High(W.Parts)] := Default(TWordPart);
  W.Parts[High(W.Parts)].Frag := F;
  W.Parts[High(W.Parts)].Text := S;
end;

procedure AddWholePart(W: TFragWord; const P: TWordPart);
begin
  SetLength(W.Parts, Length(W.Parts) + 1);
  W.Parts[High(W.Parts)] := P;
end;

{ _rejoinSplitFragWords }
function TParagraph.Rejoin(W: TFPList): TFragWord;
var
  I, K, N, Old: Integer;
  Whole: Double;
  Piece: TFragWord;
  P: TWordPart;
  Last: TWordFlags;
begin
  Result := NewWord(0, []);
  Whole := 0;
  for I := 0 to W.Count - 1 do
  begin
    Piece := TFragWord(W[I]);
    Whole := Whole + Piece.Width;
    for K := 0 to High(Piece.Parts) do
    begin
      P := Piece.Parts[K];
      if (wfHyphen in Piece.Flags) and (K = High(Piece.Parts)) then
      begin
        { without the hyphen that was added }
        Whole := Whole - (WidthOf(System.Copy(P.Text, Length(P.Text), 1),
          P.Frag) + Double(1E-8));
        while (P.Text <> '') and (P.Text[Length(P.Text)] = '-') do
          SetLength(P.Text, Length(P.Text) - 1);
      end;
      N := High(Result.Parts);
      if (N >= 0) and (Result.Parts[N].Frag = P.Frag) then
      begin
        Old := Length(Result.Parts[N].Soft);
        SetLength(Result.Parts[N].Soft, Old + Length(P.Soft));
        for N := 0 to High(P.Soft) do
          Result.Parts[High(Result.Parts)].Soft[Old + N] := P.Soft[N] +
            Length(Result.Parts[High(Result.Parts)].Text);
        N := High(Result.Parts);
        Result.Parts[N].IsSoft := Result.Parts[N].IsSoft or P.IsSoft;
        Result.Parts[N].Text := Result.Parts[N].Text + P.Text;
      end
      else
      begin
        P.Soft := System.Copy(P.Soft);
        AddWholePart(Result, P);
      end;
    end;
  end;
  Result.Width := Whole;
  { _reconstructSplitFrags }
  Last := TFragWord(W[W.Count - 1]).Flags;
  if wfSoft in Last then
  begin
    if wfSpace in Last then
      Result.Flags := SOFT_REST
    else
      Result.Flags := [wfSoft];
  end
  else if wfLast in Last then
    Result.Flags := [wfSplit, wfSpace, wfLast]
  else if wfSpace in Last then
    Result.Flags := [wfSpace];
end;

{ _getFragWords() of words that were broken into lines before }
procedure TParagraph.RejoinWords(L: TFPList; MaxWidth: Double);
var
  W: TFPList;
  I: Integer;
  F: TFragWord;
begin
  W := TFPList.Create;
  try
    for I := 0 to High(FWords) do
    begin
      F := FWords[I];
      if wfInjected in F.Flags then
        Continue;
      if F.Percent > 0 then
        F.Width := MaxWidth * F.Percent * Double(0.01);
      if wfSplit in F.Flags then
      begin
        W.Add(F);
        if wfSpace in F.Flags then
        begin
          L.Add(Rejoin(W));
          W.Clear;
        end;
      end
      else
      begin
        if W.Count > 0 then
        begin
          L.Add(Rejoin(W));
          W.Clear;
        end;
        L.Add(F);
      end;
    end;
    if W.Count > 0 then
      L.Add(Rejoin(W));
  finally
    W.Free;
  end;
end;

{ _getFragWords() }
procedure TParagraph.MakeWords(L: TFPList; MaxWidth: Double);
var
  W: TFragWord;
  Soft, Strip, WithSpace: Boolean;
  I, K, N: Integer;
  F: TParaFrag;
  Text: string;
  S: TStringArray;
  Wide: Double;

  procedure Finish(Flags: TWordFlags);
  begin
    W.Flags := Flags;
    L.Add(W);
    W := NewWord(0, []);
    Soft := False;
  end;

  procedure AddTextPart(const Piece: string);
  var
    P: TWordPart;
  begin
    P := Default(TWordPart);
    P.Frag := F;
    P.Text := Piece;
    if Pos(SOFT_HYPHEN, Piece) > 0 then
    begin
      TakeSoft(Piece, P.Text, P.Soft);
      P.IsSoft := True;
      Soft := True;
    end;
    AddWholePart(W, P);
    W.Width := W.Width + WidthOf(P.Text, F);
  end;

  function LastHasSpace: Boolean;
  begin
    Result := (L.Count > 0) and
      (wfSpace in TFragWord(L[L.Count - 1]).Flags);
  end;

begin
  if FHasWords then
  begin
    RejoinWords(L, MaxWidth);
    Exit;
  end;
  W := NewWord(0, []);
  Soft := False;
  Strip := True;
  for I := 0 to High(FFrags) do
  begin
    F := FFrags[I];
    Text := F.Text;
    if Text <> '' then
    begin
      F.Kind := fkText;
      if Strip then
      begin
        Text := LeftTrim(Text);
        if Text = '' then
          Continue;
        Strip := False;
      end;
      S := Words(Text);
      if (Text[1] in PLAIN_BLANKS) or (Length(S) = 0) then
      begin
        if Length(W.Parts) > 0 then
        begin
          if Soft then
            Finish([wfSoft])
          else
            Finish([]);
          WithSpace := False;
        end
        else
          WithSpace := LastHasSpace;
        if not WithSpace then
        begin
          { an empty word that has the space }
          SetLength(S, Length(S) + 1);
          for K := High(S) downto 1 do
            S[K] := S[K - 1];
          S[0] := '';
        end
        else if Length(S) = 0 then
          Continue;
      end;
      N := High(S);
      for K := 0 to N - 1 do
      begin
        AddTextPart(S[K]);
        if Soft then
          Finish(SOFT_REST)
        else
          Finish([wfSpace]);
      end;
      AddTextPart(S[N]);
      if Text[Length(Text)] in PLAIN_BLANKS then
        if Soft then
          Finish([wfSoft])
        else
          Finish([wfSpace]);
    end
    else if F.Obj <> nil then
    begin
      Wide := Resolve(F.Obj.Width, MaxWidth);
      if F.Obj.Width.Value <> 0 then
      begin
        if Length(W.Parts) > 0 then
          Finish([]);
        F.Kind := fkImage;
        AddPart(W, F, '');
        W.Width := Wide;
        if F.Obj.Width.Percent then
          W.Percent := F.Obj.Width.Value;
        Finish([]);
        Strip := False;
      end
      else
      begin
        F.Kind := fkAppend;
        if (Length(W.Parts) = 0) and LastHasSpace then
          AddPart(TFragWord(L[L.Count - 1]), F, '')
        else
          AddPart(W, F, '');
      end;
    end
    else if F.LineBreak then
    begin
      if Length(W.Parts) > 0 then
        Finish([]);
      F.Kind := fkBreak;
      AddPart(W, F, '');
      Finish([]);
      Strip := True;
    end;
  end;
  if Length(W.Parts) > 0 then
    if Soft then
      Finish([wfSoft])
    else
      Finish([]);
  if (L.Count = 0) and (Length(FFrags) > 0) then
  begin
    FFrags[0].Kind := fkText;
    AddPart(W, FFrags[0], '');
    Finish([]);
  end;
end;

{ shyphenate(): cut at a soft hyphen }
function TParagraph.HyphenateWord(W: TFragWord; NewWidth,
  MaxWidth: Double; out A, B: TFragWord): Boolean;
var
  I, J, At, AtSoft, K: Integer;
  Base, Base0, Bw, Left, Hyphen, BestLeft, BestHyphen: Double;
  TooFar, Known: Boolean;
  P, Q: TWordPart;
begin
  Result := False;
  A := nil;
  B := nil;
  W.Shortest := MaxInt;
  if W.Width = 0 then
    Exit;
  At := -1;
  AtSoft := 0;
  BestLeft := 0;
  BestHyphen := 0;
  TooFar := False;
  Known := False;
  Base := NewWidth - W.Width;
  Base0 := Base;
  for I := 0 to High(W.Parts) do
  begin
    P := W.Parts[I];
    if P.IsSoft then
    begin
      Hyphen := WidthOf('-', P.Frag);
      Bw := Base + Hyphen;
      for J := 0 to High(P.Soft) do
      begin
        Left := Bw + WidthOf(System.Copy(P.Text, 1, P.Soft[J]), P.Frag);
        if not Known then
          W.Shortest := Left - Base0;
        Known := True;
        TooFar := Left > MaxWidth;
        if TooFar then
          Break;
        At := I;
        AtSoft := J;
        BestLeft := Left;
        BestHyphen := Hyphen;
      end;
      Base := Base + WidthOf(P.Text, P.Frag);
    end
    else
    begin
      Base := Base + WidthOf(P.Text, P.Frag);
      TooFar := Base > MaxWidth;
    end;
    if TooFar and Known then
      Break;
  end;
  if At < 0 then
    Exit;
  P := W.Parts[At];
  J := P.Soft[AtSoft];
  A := NewWord(BestLeft - Base0, SOFT_HEAD);
  for I := 0 to At - 1 do
    AddWholePart(A, W.Parts[I]);
  Q := P;
  Q.Text := System.Copy(P.Text, 1, J) + '-';
  Q.Soft := System.Copy(P.Soft, 0, AtSoft + 1);
  AddWholePart(A, Q);
  B := NewWord(W.Width - A.Width + BestHyphen, SOFT_REST);
  Q.Text := System.Copy(P.Text, J + 1, MaxInt);
  if Q.Text <> '' then
  begin
    Q.Soft := System.Copy(P.Soft, AtSoft + 1, MaxInt);
    for K := 0 to High(Q.Soft) do
      Dec(Q.Soft[K], J);
    AddWholePart(B, Q);
  end;
  for I := At + 1 to High(W.Parts) do
    AddWholePart(B, W.Parts[I]);
  Result := True;
end;

{ _splitFragWord() }
procedure TParagraph.SplitWord(W: TFragWord; MaxWidth: Double;
  const Widths: array of Double; LineNo: Integer; L: TFPList;
  At: Integer);
var
  Piece: TFragWord;
  LineWidth, NewWidth, WordWidth, NextMax: Double;
  Text: string;
  F: TParaFrag;
  I, K: Integer;
  C: string;

  procedure Put(G: TParaFrag; Wide: Double);
  var
    TooLong: Boolean;
  begin
    NewWidth := LineWidth + Wide;
    TooLong := (NewWidth > MaxWidth) and ((WordWidth <> 0) or
      (Wide <= NextMax));
    if (G <> F) or TooLong then
    begin
      F := CloneFrag(F);
      F.Text := Text;
      AddPart(Piece, F, Text);
      if TooLong then
      begin
        Piece.Width := WordWidth;
        L.Insert(At, Piece);
        Inc(At);
        Inc(LineNo);
        MaxWidth := NextMax;
        NextMax := Widths[Min(High(Widths), LineNo + 1)];
        Piece := NewWord(0, [wfSplit]);
        NewWidth := Wide;
        WordWidth := 0;
      end;
      Text := '';
      F := G;
    end;
    WordWidth := WordWidth + Wide;
    Text := Text + C;
    LineWidth := NewWidth;
  end;

begin
  NextMax := Widths[Min(High(Widths), LineNo + 1)];
  Piece := NewWord(0, [wfSplit]);
  LineWidth := 0;
  WordWidth := 0;
  Text := '';
  F := W.Parts[0].Frag;
  for I := 0 to High(W.Parts) do
  begin
    C := '';
    if W.Parts[I].Frag.Obj <> nil then
      Put(W.Parts[I].Frag, W.Parts[I].Frag.Obj.Width.Value)
    else if W.Parts[I].Text = '' then
      Put(W.Parts[I].Frag, 0)
    else
    begin
      K := 1;
      while K <= Length(W.Parts[I].Text) do
      begin
        C := CharAt(W.Parts[I].Text, K);
        Inc(K, Length(C));
        Put(W.Parts[I].Frag, WidthOf(C, W.Parts[I].Frag));
      end;
    end;
  end;
  AddPart(Piece, F, Text);
  Piece.Width := WordWidth;
  if wfSpace in W.Flags then
    Piece.Flags := [wfSplit, wfSpace]
  else
    Piece.Flags := [wfSplit, wfHead];
  L.Insert(At, Piece);
end;

procedure TParagraph.MakeFragLines(const Widths: array of Double);
var
  Todo, Done: TFPList;
  At, N, LineNo, First, I: Integer;
  W, A, B: TFragWord;
  F, G: TParaFrag;
  Line: TParaFrags;
  Space, Current, NewWidth, Limit, MaxWidth, Shrink: Double;
  FontName: string;
  FontSize, MaxSize, MaxAscent, MinDescent, Asc, Desc: Double;
  Breaks, Bounds: Boolean;

  procedure Put(X: TParaFrag);
  begin
    SetLength(Line, Length(Line) + 1);
    Line[High(Line)] := X;
  end;

  { the end of a line that is put between two pieces of a word }
  function Injected: TFragWord;
  var
    X: TParaFrag;
  begin
    X := CloneFrag(F);
    X.Kind := fkBreak;
    X.Text := '';
    Result := NewWord(0, [wfInjected]);
    AddPart(Result, X, '');
  end;

  procedure Back;
  begin
    Done.Delete(Done.Count - 1);
  end;

  procedure Extent(X: TParaFrag; Size: Double);
  begin
    if Bounds and (X.Kind = fkImage) then
      X.Obj.VRange(Resolve(X.Obj.Height, Size), Size, Desc, Asc)
    else
      PdfFonts.GetAscentDescent(X.FontName, Size, Asc, Desc);
  end;

  procedure Grow;
  begin
    MaxSize := Max(MaxSize, FontSize);
    MaxAscent := Max(MaxAscent, Asc);
    MinDescent := Min(MinDescent, Desc);
  end;

  procedure EndLine(IsBreak: Boolean);
  var
    L: TParaLine;
  begin
    if Current > FWidest then
      FWidest := Current;
    L := Default(TParaLine);
    L.Extra := MaxWidth - Current;
    L.Count := N;
    L.LineBreak := IsBreak;
    L.Frags := Line;
    L.FontSize := MaxSize;
    L.Ascent := MaxAscent;
    L.Descent := MinDescent;
    L.MaxWidth := MaxWidth;
    L.First := First;
    SetLength(FLines, Length(FLines) + 1);
    FLines[High(FLines)] := L;
    Line := nil;
  end;

  procedure OtherParts(var HasText: Boolean);
  var
    K: Integer;
  begin
    for K := 1 to High(W.Parts) do
    begin
      G := CloneFrag(W.Parts[K].Frag);
      G.Text := W.Parts[K].Text;
      if G.Text <> '' then
        HasText := True;
      Put(G);
      FontSize := G.FontSize;
      Extent(G, FontSize);
      Grow;
    end;
  end;

  { True if the word was cut, and its pieces are to be done now }
  function Shorten: Boolean;
  var
    NextMax: Double;
  begin
    Result := True;
    if wfSoft in W.Flags then
    begin
      if HyphenateWord(W, NewWidth, Limit, A, B) then
      begin
        Todo.Insert(At, B);
        Todo.Insert(At, Injected);
        Todo.Insert(At, A);
        Back;
        Exit;
      end;
      if Done.Count > 1 then
      begin
        NextMax := Widths[Min(High(Widths), LineNo)];
        if (W.Shortest + Double(1E-8) <= NextMax) and
          HyphenateWord(W, W.Width, NextMax, A, B) then
        begin
          Todo.Insert(At, W);
          Todo.Insert(At, Injected);
          Back;
          Exit;
        end;
      end;
    end;
    if FStyle.SplitLongWords and not (wfSplit in W.Flags) and
      (W.Width > Widths[Min(LineNo, High(Widths))]) then
    begin
      SplitWord(W, MaxWidth - Space - Current, Widths, LineNo, Todo, At);
      Todo.Insert(At + 1, Injected);
      Back;
      Exit;
    end;
    Result := False;
  end;

var
  HasText: Boolean;
begin
  Bounds := AutoLead <> '';
  Todo := TFPList.Create;
  Done := TFPList.Create;
  try
    LineNo := 0;
    MaxWidth := Widths[0];
    MakeWords(Todo, MaxWidth);
    Line := nil;
    At := 0;
    First := 0;
    N := 0;
    Space := 0;
    Current := 0;
    MaxSize := 0;
    MaxAscent := 0;
    MinDescent := 0;
    G := nil;
    while At < Todo.Count do
    begin
      W := TFragWord(Todo[At]);
      Inc(At);
      Done.Add(W);
      F := W.Parts[High(W.Parts)].Frag;
      FontName := F.FontName;
      FontSize := F.FontSize;
      if Length(Line) = 0 then
      begin
        N := 0;
        Space := 0;
        Current := 0;
        MaxSize := FontSize;
        PdfFonts.GetAscentDescent(FontName, FontSize, MaxAscent,
          MinDescent);
      end;
      F := W.Parts[0].Frag;
      NewWidth := Current;
      if W.Width > 0 then
        NewWidth := Current + Space + W.Width;
      Breaks := F.Kind = fkBreak;
      Limit := MaxWidth;
      if FStyle.SpaceShrinkage <> 0 then
      begin
        Shrink := Space;
        for I := 0 to High(Line) do
          if (Line[I].Kind = fkText) and (Pos(' ', Line[I].Text) > 0) then
            Shrink := Shrink + CountOf(' ', Line[I].Text) *
              WidthOf(' ', Line[I]);
        Limit := Limit + Shrink * FStyle.SpaceShrinkage;
      end;
      if not Breaks and (NewWidth > Limit) and not (wfHead in W.Flags) and
        (F.Obj = nil) and Shorten then
        Continue;
      if not (((NewWidth > Limit) and (N > 0)) or Breaks) then
      begin
        if W.Parts[0].Text <> '' then
          Inc(N);
        FontSize := F.FontSize;
        Extent(F, FontSize);
        Grow;
        if Length(Line) = 0 then
        begin
          G := CloneFrag(F);
          G.Text := W.Parts[0].Text;
          Put(G);
        end
        else if not SameLook(G, F) then
        begin
          if Space <> 0 then
            for I := High(Line) downto 0 do
              if Line[I].Kind = fkText then
              begin
                if (Line[I].Text = '') or
                  (Line[I].Text[Length(Line[I].Text)] <> ' ') then
                  Line[I].Text := Line[I].Text + ' ';
                Break;
              end;
          G := CloneFrag(F);
          G.Text := W.Parts[0].Text;
          Put(G);
        end
        else
        begin
          if (Space <> 0) and ((G.Text = '') or
            (G.Text[Length(G.Text)] <> ' ')) then
            G.Text := G.Text + ' ';
          G.Text := G.Text + W.Parts[0].Text;
        end;
        Space := 0;
        if wfSpace in W.Flags then
          Space := PdfFonts.StringWidth(' ', FontName, FontSize);
        HasText := False;
        OtherParts(HasText);
        if (W.Parts[0].Text = '') and HasText then
          Inc(N);
        Current := NewWidth;
        Continue;
      end;
      if Breaks then
      begin
        G := CloneFrag(F);
        Put(G);
      end;
      EndLine(Breaks and not FStyle.JustifyBreaks and
        not (wfInjected in W.Flags));
      First := Done.Count - 1;
      Inc(LineNo);
      MaxWidth := Widths[Min(High(Widths), LineNo)];
      if Breaks then
        Continue;
      Space := 0;
      if wfSpace in W.Flags then
        Space := PdfFonts.StringWidth(' ', FontName, FontSize);
      Current := W.Width;
      N := 1;
      G := CloneFrag(F);
      MaxSize := G.FontSize;
      { reportlab forgets the height of a picture here }
      if not (Bounds and (G.Kind = fkImage)) then
        PdfFonts.GetAscentDescent(G.FontName, MaxSize, MaxAscent,
          MinDescent);
      G.Text := W.Parts[0].Text;
      Put(G);
      HasText := False;
      OtherParts(HasText);
    end;
    if Length(Line) > 0 then
      EndLine(False);
    FHasWords := True;
    FWords := nil;
    SetLength(FWords, Done.Count);
    for I := 0 to Done.Count - 1 do
      FWords[I] := TFragWord(Done[I]);
  finally
    Todo.Free;
    Done.Free;
  end;
end;

procedure TParagraph.MakeLines(const Widths: array of Double);
begin
  FLines := nil;
  FWidest := 0;
  FHasLines := True;
  FSimple := True;
  if IsPlain then
    MakePlainLines(Widths)
  else if FHasWords or (Length(FFrags) > 0) then
  begin
    FSimple := False;
    MakeFragLines(Widths);
  end;
end;

procedure TParagraph.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
var
  First, Later, Wide, Need, Leading: Double;
  I: Integer;
  Auto: string;
begin
  W := 0;
  H := MaxInt;
  if AvailWidth < FUZZ then
    Exit;
  Width := AvailWidth;
  First := AvailWidth - (FStyle.LeftIndent + FStyle.FirstLineIndent) -
    FStyle.RightIndent;
  Later := AvailWidth - FStyle.LeftIndent - FStyle.RightIndent;
  { _handleBulletWidth }
  if HasBullet then
  begin
    Wide := 0;
    if Length(FBulletFrags) > 0 then
      for I := 0 to High(FBulletFrags) do
        Wide := Wide + WidthOf(FBulletFrags[I].Text, FBulletFrags[I])
    else
      Wide := PdfFonts.StringWidth(FBullet, FStyle.BulletFontName,
        FStyle.BulletFontSize);
    Need := FStyle.BulletIndent + Wide + Double(0.6) * FStyle.BulletFontSize;
    Wide := FStyle.LeftIndent + FStyle.FirstLineIndent;
    if Need > Wide then
      First := First - (Need - Wide);
  end;
  MakeLines([First, Later]);
  Auto := AutoLead;
  Leading := FStyle.Leading;
  H := 0;
  if FSimple then
  begin
    if Auto = 'max' then
      Leading := Max(Leading, FAscent - FDescent)
    else if Auto = 'min' then
      Leading := FAscent - FDescent;
    H := Length(FLines) * Leading;
  end
  else if Auto = '' then
    H := Length(FLines) * Leading
  else
    for I := 0 to High(FLines) do
      if Auto = 'max' then
        H := H + Max(FLines[I].Ascent - FLines[I].Descent, Leading)
      else
        H := H + (FLines[I].Ascent - FLines[I].Descent);
  Height := H;
  W := Width;
end;

function TParagraph.MinWidth: Double;
var
  L: TFPList;
  I: Integer;
  S: TStringArray;
begin
  Result := 0;
  if not FHasWords and (Length(FFrags) = 1) then
  begin
    if FHasPlain then
      for I := 0 to High(FPlain) do
        Result := Max(Result, WidthOf(FPlain[I].Text, FFrags[0]))
    else
    begin
      S := PyStr.Split(FFrags[0].Text, ' ');
      for I := 0 to High(S) do
        Result := Max(Result, WidthOf(S[I], FFrags[0]));
    end;
    Exit;
  end;
  L := TFPList.Create;
  try
    MakeWords(L, 0);
    for I := 0 to L.Count - 1 do
      Result := Max(Result, TFragWord(L[I]).Width);
  finally
    L.Free;
  end;
end;

function TParagraph.PlainText: string;
var
  I, K: Integer;
begin
  Result := '';
  if FHasWords then
    for I := 0 to High(FWords) do
    begin
      for K := 0 to High(FWords[I].Parts) do
        Result := Result + FWords[I].Parts[K].Text;
      if wfSpace in FWords[I].Flags then
        Result := Result + ' ';
    end
  else if FHasPlain then
    for I := 0 to High(FPlain) do
    begin
      if I > 0 then
        Result := Result + ' ';
      Result := Result + FPlain[I].Text;
    end
  else
    for I := 0 to High(FFrags) do
      Result := Result + FFrags[I].Text;
end;

function TParagraph.LineWidths: TDoubles;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FLines));
  for I := 0 to High(FLines) do
    Result[I] := Width - FLines[I].Extra;
end;

{ ---- two pieces on two pages ---- }

function TParagraph.PieceOf(First, Stop: Integer;
  const S: TParagraphStyle; const Bullet: string): TParagraph;
var
  P: TParagraph;
  I, K, Last: Integer;
  F: TParaFrag;
  W: TPlainWord;
  Joined: string;
  Open: Boolean;

  procedure Put(const X: TPlainWord);
  begin
    SetLength(P.FPlain, Length(P.FPlain) + 1);
    P.FPlain[High(P.FPlain)] := X;
  end;

  procedure Close;
  begin
    if Open then
      Put(PlainWord(Joined));
    Joined := '';
    Open := False;
  end;

begin
  P := TParagraph.CreatePiece(S, Bullet);
  Result := P;
  Keep(P);
  if FSimple then
  begin
    { _split_blParaSimple }
    F := TParaFrag(P.KeepObj(FFrags[0].Clone));
    F.Text := '';
    SetLength(P.FFrags, 1);
    P.FFrags[0] := F;
    P.FHasPlain := True;
    Joined := '';
    Open := False;
    for I := First to Stop - 1 do
      for K := 0 to High(FLines[I].Words) do
      begin
        W := FLines[I].Words[K];
        if W.Split then
        begin
          { together again }
          Joined := Joined + W.Text;
          Open := True;
          if W.IsEnd then
            Close;
        end
        else
        begin
          Close;
          Put(W);
        end;
      end;
    Close;
    Exit;
  end;
  { _split_blParaProcessed }
  P.FHasWords := True;
  Last := Length(FWords);
  if Stop < Length(FLines) then
    Last := FLines[Stop].First;
  while (Last > FLines[First].First) and
    (wfInjected in FWords[Last - 1].Flags) do
    Dec(Last);
  SetLength(P.FWords, Last - FLines[First].First);
  for I := 0 to High(P.FWords) do
    P.FWords[I] := FWords[FLines[First].First + I];
  if (Length(P.FWords) > 0) and
    (wfHyphen in P.FWords[High(P.FWords)].Flags) then
    if wfSoft in P.FWords[High(P.FWords)].Flags then
      P.FWords[High(P.FWords)].Flags := SOFT_REST
    else
      P.FWords[High(P.FWords)].Flags := [wfSplit, wfSpace, wfLast];
end;

function TParagraph.Split(AvailWidth, AvailHeight: Double): TFlowables;
var
  W, H, Leading, High1, Next: Double;
  Auto: string;
  S, N, I: Integer;
  S1, S2: TParagraphStyle;
  P1: TParagraph;
begin
  Result := nil;
  if (not FHasWords and (Length(FFrags) = 0)) or (AvailWidth < FUZZ) or
    (AvailHeight < FUZZ) then
    Exit;
  if not FHasLines then
    Wrap(AvailWidth, AvailHeight, W, H);
  Auto := AutoLead;
  Leading := FStyle.Leading;
  S := 0;
  High1 := 0;
  if not FSimple and (Auto <> '') then
  begin
    for I := 0 to High(FLines) do
    begin
      Next := FLines[I].Ascent - FLines[I].Descent;
      if Auto = 'max' then
        Next := Max(Next, Leading);
      if High1 + Next > AvailHeight + Double(1E-8) then
        Break;
      High1 := High1 + Next;
      S := I + 1;
    end;
  end
  else
  begin
    if Auto = 'max' then
      Leading := Max(Leading, Double(1.2) * FStyle.FontSize)
    else if Auto = 'min' then
      Leading := Double(1.2) * FStyle.FontSize;
    S := Trunc(Min(AvailHeight / Leading, Double(MaxInt)));
    High1 := S * Leading;
  end;
  if (not FStyle.AllowOrphans and (S <= 1)) or (S = 0) then
  begin
    FHasLines := False;
    Exit;
  end;
  N := Length(FLines);
  if N <= S then
  begin
    SetLength(Result, 1);
    Result[0] := Self;
    Exit;
  end;
  if not FStyle.AllowWidows and (N = S + 1) then
    if (FStyle.AllowOrphans and (N = 3)) or (N > 3) then
      Dec(S)
    else
    begin
      FHasLines := False;
      Exit;
    end;
  S1 := FStyle;
  S1.EndDots := '';
  S2 := FStyle;
  S2.FirstLineIndent := 0;
  P1 := PieceOf(0, S, S1, FBullet);
  P1.FBulletFrags := FBulletFrags;
  P1.FJustifyLast := not (not FSimple and FLines[S - 1].LineBreak);
  P1.FLines := System.Copy(FLines, 0, S);
  P1.FSimple := FSimple;
  P1.FHasLines := True;
  P1.Height := High1;
  P1.Width := AvailWidth;
  SetLength(Result, 2);
  Result[0] := P1;
  Result[1] := PieceOf(S, N, S2, '');
end;

{ ---- drawing ---- }

{ _drawBullet() }
function TParagraph.DrawBullet(Offset, Y: Double): Double;
var
  Wide: Double;
  T: TPdfText;
  I, K: Integer;
  S: string;
  Numeric: Boolean;
begin
  Wide := 0;
  Numeric := FStyle.BulletAnchor = 'numeric';
  if FStyle.BulletAnchor <> 'start' then
    if Length(FBulletFrags) = 0 then
    begin
      S := FBullet;
      K := 0;
      if Numeric then
        K := Pos('.', S);
      if K > 0 then
        S := System.Copy(S, 1, K - 1);
      Wide := PdfFonts.StringWidth(S, FStyle.BulletFontName,
        FStyle.BulletFontSize);
      if K > 0 then
        Wide := Wide + 0.5 * PdfFonts.StringWidth('.',
          FStyle.BulletFontName, FStyle.BulletFontSize);
    end
    else
      for I := 0 to High(FBulletFrags) do
      begin
        S := FBulletFrags[I].Text;
        K := 0;
        if Numeric then
          K := Pos('.', S);
        if K > 0 then
        begin
          S := System.Copy(S, 1, K - 1);
          Wide := Wide + 0.5 * WidthOf('.', FBulletFrags[I]);
        end;
        Wide := Wide + WidthOf(S, FBulletFrags[I]);
        if K > 0 then
          Break;
      end;
  if FStyle.BulletAnchor = 'middle' then
    Wide := Wide * 0.5;
  T := Canvas.BeginText(FStyle.BulletIndent - Wide,
    Y + FStyle.BulletOffsetY);
  try
    T.SetFont(FStyle.BulletFontName, FStyle.BulletFontSize);
    if FStyle.BulletColor.Kind = ckNone then
      T.SetFillColor(FStyle.TextColor)
    else
      T.SetFillColor(FStyle.BulletColor);
    if Length(FBulletFrags) = 0 then
      T.TextOut(FBullet)
    else
      for I := 0 to High(FBulletFrags) do
      begin
        T.SetFont(FBulletFrags[I].FontName, FBulletFrags[I].FontSize);
        T.SetFillColor(FBulletFrags[I].TextColor);
        T.TextOut(FBulletFrags[I].Text);
      end;
    Canvas.DrawText(T);
    Result := Max(Offset, T.X + FStyle.BulletFontSize * Double(0.6) -
      FStyle.LeftIndent);
  finally
    T.Free;
  end;
end;

procedure MoveX(T: TPdfText; Dx: Double);
begin
  if Abs(Dx) > 1E-6 then
    T.SetXPos(Dx);
end;

{ _doLink() }
procedure PutLink(C: TPdfCanvas; const Link: string; X1, Y1, X2,
  Y2: Double);
var
  K, I: Integer;
  Scheme, Kind, Target: string;
  Good: Boolean;
begin
  if Link = '' then
    Exit;
  if Link[1] = '#' then
  begin
    C.LinkRect('', System.Copy(Link, 2, MaxInt), [X1, Y1, X2, Y2], True,
      0, PdfColors.NoColor, []);
    Exit;
  end;
  K := Pos(':', Link);
  Scheme := '';
  if K > 0 then
    Scheme := PyStr.Lower(System.Copy(Link, 1, K - 1));
  Target := Link;
  Kind := 'URI';
  if Scheme = 'document' then
  begin
    C.LinkRect('', System.Copy(Link, K + 1, MaxInt), [X1, Y1, X2, Y2],
      True, 0, PdfColors.NoColor, []);
    Exit;
  end;
  Good := (Length(Scheme) > 1) and (Scheme[1] in ['a'..'z']);
  for I := 1 to Length(Scheme) do
    Good := Good and (Scheme[I] in ['a'..'z', '0'..'9', '-', '+']);
  if Good and (Scheme = 'pdf') then
  begin
    Kind := 'GoToR';
    Target := System.Copy(Link, K + 1, MaxInt);
  end;
  C.LinkURL(Target, [X1, Y1, X2, Y2], True, 0, Kind);
end;

{ the lines below or through a piece of text; L, F and First are sizes of
  letters }
procedure PutTextLine(C: TPdfCanvas; const D: TTextLine; X1, X2, Y0, L, F,
  First, Usual: Double; const TextColor: TPdfColor);
var
  Wide, Gap, Dy, Y: Double;
  Color: TPdfColor;
  Offset: string;
  I: Integer;
begin
  Wide := LineMeasure(D.Width, L, F, First, Usual);
  Gap := LineMeasure(D.Gap, L, F, First, 1);
  Dy := Gap + Wide;
  if not D.Under then
    Dy := -Dy;
  Offset := D.Offset;
  if Offset = '' then
    if D.Under then
      Offset := '-0.125*L'
    else
      Offset := '0.25*L';
  Y := Y0 + D.Rise + LineMeasure(Offset, L, F, First, 0);
  Color := D.Color;
  if Color.Kind = ckNone then
    Color := TextColor;
  for I := 1 to D.Repeats do
  begin
    if Wide <> C.LineWidth then
      C.SetLineWidth(Wide);
    if not PdfColors.SameColor(Color, C.StrokeColor) then
      C.SetStrokeColor(Color);
    C.Line(X1, Y, X2, Y);
    Y := Y - Dy;
  end;
end;

procedure TParagraph.DrawPlain(T: TPdfText; Offset, Y: Double);
var
  F: TParaFrag;
  I, K, Blanks: Integer;
  Text: string;
  Extra, M, Usual, X, Wide, LinkY: Double;
  Last, Simple: Boolean;
  Leading: Double;
begin
  F := FFrags[0];
  Usual := Canvas.LineWidth;
  Leading := FStyle.Leading;
  for I := 0 to High(FLines) do
  begin
    if I > 0 then
      Offset := 0;
    Extra := FLines[I].Extra;
    Text := '';
    for K := 0 to High(FLines[I].Words) do
    begin
      if K > 0 then
        Text := Text + ' ';
      Text := Text + FLines[I].Words[K].Text;
    end;
    Last := not FJustifyLast and (I = High(FLines)) and
      not ((FStyle.JustifyLastLine > 0) and
      (Length(FLines[I].Words) > FStyle.JustifyLastLine));
    if FStyle.Alignment = alJustify then
      Simple := (Abs(Extra) <= 1E-8) or (Last and (Extra > -1E-8))
    else
      Simple := Extra > -1E-8;
    Blanks := 0;
    if not Simple then
    begin
      Blanks := Length(FLines[I].Words) + CountOf(NO_BREAK_SPACE, Text) -
        1;
      Simple := Blanks <= 0;
    end;
    M := Offset;
    if Simple and (FStyle.Alignment = alCenter) then
      M := Offset + 0.5 * Extra
    else if Simple and (FStyle.Alignment = alRight) then
      M := Offset + Extra;
    if FStyle.Alignment in [alLeft, alJustify] then
      MoveX(T, M);
    if not Simple then
      T.SetWordSpace(Extra / Blanks);
    if FStyle.Alignment in [alCenter, alRight] then
      MoveX(T, M);
    T.TextRaw(Text, True);
    if not Simple then
      T.SetWordSpace(0);
    MoveX(T, -M);
    if (Length(F.Lines) = 0) and (Length(F.Links) = 0) then
      Continue;
    { reportlab forgets the indent for the lines after the first one }
    X := M;
    if I = 0 then
      X := M + FStyle.LeftIndent;
    Wide := PdfFonts.StringWidth(Text, F.FontName, F.FontSize);
    if (FStyle.Alignment = alJustify) and not Last then
      Extra := FLines[I].Extra
    else
      Extra := 0;
    for K := 0 to High(F.Lines) do
      PutTextLine(Canvas, F.Lines[K], X, X + Wide + Extra, Y - I * Leading,
        F.FontSize, F.FontSize, F.FontSize, Usual, F.TextColor);
    X := M + FStyle.LeftIndent;
    LinkY := Y - I * Leading - F.FontSize / 8;
    for K := 0 to High(F.Links) do
      PutLink(Canvas, F.Links[K].Target, X, LinkY, X + Wide,
        LinkY + Leading);
  end;
end;

type
  { a line of text of which the end is still to come }
  TOpenLine = record
    Def: TTextLine;
    FontSize, Largest, X1, X2: Double;
    Color: TPdfColor;
    Open: Boolean;
  end;

  TOpenLink = record
    Def: TTextLink;
    X1, X2, Low, High: Double;
    Open: Boolean;
  end;

  TColorBox = record
    X1, X2: Double;
    Color: TPdfColor;
  end;

  { draws the lines of a paragraph with several looks: XtraState }
  TLineDrawer = class
  private
    FCanvas: TPdfCanvas;
    FText: TPdfText;
    FStyle: TParagraphStyle;
    FAuto: string;
    FY, FUsual, FWordSpace, FWidth: Double;
    FHasFont, FHasLeading, FHasBase: Boolean;
    FBase, FOldLeading, FRise, FFirstSize: Double;
    FOffset, FDotsX: Double;
    FHasDotsX: Boolean;
    FColor: TPdfColor;
    FLines: array of TOpenLine;
    FLinks: array of TOpenLink;
    FBoxes: array of TColorBox;
    procedure PutFrags(X: Double; const L: TParaLine; Last: Boolean;
      Align: TTextAlign);
    procedure PutObject(F: TParaFrag; var X: Double; Y: Double;
      Blanks: Integer; Leading: Double);
    procedure PutDots(X, XS, MaxWidth: Double);
    procedure AddBox(X1, X2: Double; const Color: TPdfColor);
    procedure CloseLines(const Now: TTextLines; X: Double);
    procedure CloseLinks(const Now: TTextLinks; X: Double);
  public
    procedure DrawLine(Offset: Double; const L: TParaLine; Last: Boolean;
      Align: TTextAlign);
    { the lines, links and backgrounds }
    procedure AfterLine;
  end;

procedure TLineDrawer.AddBox(X1, X2: Double; const Color: TPdfColor);
begin
  SetLength(FBoxes, Length(FBoxes) + 1);
  FBoxes[High(FBoxes)].X1 := X1;
  FBoxes[High(FBoxes)].X2 := X2;
  FBoxes[High(FBoxes)].Color := Color;
end;

procedure TLineDrawer.CloseLines(const Now: TTextLines; X: Double);
var
  I, K: Integer;
  There: Boolean;
begin
  for I := 0 to High(FLines) do
    if FLines[I].Open then
    begin
      There := False;
      for K := 0 to High(Now) do
        There := There or ((Now[K].Id = FLines[I].Def.Id) and
          (Now[K].Under = FLines[I].Def.Under));
      if There then
        Continue;
      FLines[I].Open := False;
      FLines[I].X2 := X;
    end;
end;

procedure TLineDrawer.CloseLinks(const Now: TTextLinks; X: Double);
var
  I, K: Integer;
  There: Boolean;
begin
  for I := 0 to High(FLinks) do
    if FLinks[I].Open then
    begin
      There := False;
      for K := 0 to High(Now) do
        There := There or (Now[K].Id = FLinks[I].Def.Id);
      if There then
        Continue;
      FLinks[I].Open := False;
      FLinks[I].X2 := X;
    end;
end;

procedure TLineDrawer.PutObject(F: TParaFrag; var X: Double; Y: Double;
  Blanks: Integer; Leading: Double);
var
  Size, W, H, Low, High, XS: Double;
begin
  if F.Obj.Kind = 'anchor' then
    FCanvas.BookmarkHorizontal(F.Obj.Name, X, Y + Leading)
  else if F.Obj.Kind <> 'img' then
    FCanvas.CallNamed(F.Obj.Kind, F.Obj.Name, F.Obj.ALabel, X, Y)
  else
  begin
    Size := FStyle.FontSize;
    if FHasFont then
      Size := FText.FontSize;
    W := Resolve(F.Obj.Width, FWidth);
    H := Resolve(F.Obj.Height, Size);
    F.Obj.VRange(H, Size, Low, High);
    XS := X + Blanks * FWordSpace;
    if F.Obj.Picture <> nil then
      FCanvas.DrawImage(F.Obj.Picture, XS, Y + Low, W, H, 'auto')
    else
      FCanvas.DrawImage(F.Obj.Source, XS, Y + Low, W, H, 'auto');
    X := X + W;
    XS := XS + W;
    MoveX(FText, XS - FText.StartX);
  end;
end;

{ _do_dots_frag() }
procedure TLineDrawer.PutDots(X, XS, MaxWidth: Double);
var
  Wide: Double;
  N, I: Integer;
  S: string;
begin
  Wide := PdfFonts.StringWidth(FStyle.EndDots, FStyle.FontName,
    FStyle.FontSize);
  if XS + Wide > MaxWidth then
    Exit;
  if not FHasFont or (FText.FontName <> FStyle.FontName) or
    (FText.FontSize <> FStyle.FontSize) then
    FText.SetFont(FStyle.FontName, FStyle.FontSize);
  FHasFont := True;
  if FHasDotsX then
    MaxWidth := MaxWidth + FDotsX
  else
    MaxWidth := MaxWidth + FText.StartX;
  FText.SetTextOrigin(0, FY);
  MoveX(FText, XS - X);
  N := Trunc((MaxWidth - XS) / Wide);
  MoveX(FText, MaxWidth - Wide * N);
  if not PdfColors.SameColor(FColor, FStyle.TextColor) then
    FText.SetFillColor(FStyle.TextColor);
  if FStyle.BackColor.Kind <> ckNone then
    AddBox(X, MaxWidth, FStyle.BackColor);
  S := '';
  for I := 1 to N do
    S := S + FStyle.EndDots;
  FText.TextRaw(S, True);
end;

{ _putFragLine() }
procedure TLineDrawer.PutFrags(X: Double; const L: TParaLine;
  Last: Boolean; Align: TTextAlign);
var
  X0, Leading, Asc, Desc, Y, YNow, XS, EndX, Low, High: Double;
  I, K, N, N1, Blanks: Integer;
  F: TParaFrag;
  Links: TTextLinks;
  Lines: TTextLines;
  Back: TPdfColor;
  BackX: Double;
  Before: string;
begin
  X0 := FText.StartX;
  Leading := FStyle.Leading;
  X := X + FStyle.LeftIndent;
  Asc := 0;
  Desc := 0;
  YNow := FY;
  if FAuto <> '' then
  begin
    Asc := L.Ascent;
    Desc := -L.Descent;
    if FAuto = 'max' then
    begin
      Asc := Max(Double(5 / 6) * Leading, Asc);
      Desc := Max(Double(1 / 6) * Leading, Desc);
    end;
    Leading := Asc + Desc;
  end;
  if not FHasLeading or (FText.Leading <> Leading) then
    FText.SetLeading(Leading);
  FHasLeading := True;
  if FAuto <> '' then
  begin
    if FHasBase then
    begin
      Y := FBase - Asc;
      if FOldLeading <> Leading then
        YNow := YNow + (Leading - FOldLeading);
      if Abs(Y - YNow) > 1E-8 then
      begin
        YNow := Y;
        FText.SetTextOrigin(X0, YNow);
        FY := YNow;
      end;
    end;
    FHasBase := True;
    FBase := YNow - Desc;
    FOldLeading := Leading;
  end;
  Blanks := 0;
  Lines := nil;
  Links := nil;
  Back := PdfColors.NoColor;
  BackX := 0;
  N := System.High(L.Frags);
  for I := 0 to N do
  begin
    F := L.Frags[I];
    if F.Obj <> nil then
    begin
      PutObject(F, X, YNow, Blanks, Leading);
      if I = N then
      begin
        if not FHasFont then
          FText.SetFont(FStyle.FontName, FStyle.FontSize);
        FHasFont := True;
        FText.TextRaw('', True);
      end;
      Continue;
    end;
    XS := X + Blanks * FWordSpace;
    EndX := XS;
    if I > 0 then
    begin
      Before := L.Frags[I - 1].Text;
      Before := System.Copy(Before, TrailStart(Before), MaxInt);
      if Before <> '' then
        EndX := XS - PdfFonts.StringWidth(Before, FText.FontName,
          FText.FontSize);
    end;
    if not FHasFont or (FText.FontName <> F.FontName) or
      (FText.FontSize <> F.FontSize) then
      FText.SetFontOnly(F.FontName, F.FontSize);
    FHasFont := True;
    if not PdfColors.SameColor(FColor, F.TextColor) then
    begin
      FColor := F.TextColor;
      FText.SetFillColor(FColor);
    end;
    if FRise <> F.Rise then
    begin
      FRise := F.Rise;
      FText.SetRise(FRise);
    end;
    if not SameLines(Lines, F.Lines) then
      CloseLines(F.Lines, EndX);
    if not SameLinks(Links, F.Links) then
      CloseLinks(F.Links, EndX);
    FText.TextRaw(F.Text, I = N);
    if not SameLines(Lines, F.Lines) then
      for K := 0 to System.High(F.Lines) do
      begin
        if (K <= System.High(Lines)) and (Lines[K].Id = F.Lines[K].Id) and
          (Lines[K].Under = F.Lines[K].Under) then
          Continue;
        { one that comes back on the same line takes the old place }
        N1 := 0;
        while (N1 < Length(FLines)) and
          ((FLines[N1].Def.Id <> F.Lines[K].Id) or
          (FLines[N1].Def.Under <> F.Lines[K].Under)) do
          Inc(N1);
        if N1 = Length(FLines) then
          SetLength(FLines, N1 + 1);
        FLines[N1].Def := F.Lines[K];
        FLines[N1].FontSize := F.FontSize;
        FLines[N1].Largest := F.FontSize;
        FLines[N1].Color := F.TextColor;
        FLines[N1].X1 := XS;
        FLines[N1].Open := True;
      end;
    Lines := F.Lines;
    for K := 0 to System.High(FLines) do
      if FLines[K].Open then
        FLines[K].Largest := Max(FLines[K].Largest, F.FontSize);
    Low := F.Rise - Double(0.2) * F.FontSize;
    High := F.Rise + F.FontSize;
    if not SameLinks(Links, F.Links) then
      for K := 0 to System.High(F.Links) do
      begin
        if (K <= System.High(Links)) and
          (Links[K].Id = F.Links[K].Id) then
          Continue;
        N1 := 0;
        while (N1 < Length(FLinks)) and
          (FLinks[N1].Def.Id <> F.Links[K].Id) do
          Inc(N1);
        if N1 = Length(FLinks) then
          SetLength(FLinks, N1 + 1);
        FLinks[N1].Def := F.Links[K];
        FLinks[N1].X1 := X;
        FLinks[N1].Low := Low;
        FLinks[N1].High := High;
        FLinks[N1].Open := True;
      end;
    Links := F.Links;
    for K := 0 to System.High(FLinks) do
      if FLinks[K].Open then
      begin
        FLinks[K].Low := Min(FLinks[K].Low, Low);
        FLinks[K].High := Max(FLinks[K].High, High);
      end;
    if Back.Kind <> ckNone then
    begin
      if (F.BackColor.Kind = ckNone) or
        not PdfColors.SameColor(F.BackColor, Back) or
        not PdfColors.SameColor(FColor, Back) then
      begin
        AddBox(BackX, EndX, Back);
        Back := F.BackColor;
        BackX := XS;
      end;
    end
    else if F.BackColor.Kind <> ckNone then
    begin
      Back := F.BackColor;
      BackX := XS;
    end;
    X := X + PdfFonts.StringWidth(F.Text, F.FontName, F.FontSize);
    Blanks := Blanks + CountOf(' ', F.Text) +
      CountOf(NO_BREAK_SPACE, F.Text);
  end;
  XS := X + (Blanks - 1) * FWordSpace;
  if Last and (FStyle.EndDots <> '') and (Align <> alRight) then
    PutDots(X, XS, L.MaxWidth);
  CloseLines(nil, XS);
  CloseLinks(nil, XS);
  if Back.Kind <> ckNone then
    AddBox(BackX, XS, Back);
  if FText.StartX <> X0 then
    MoveX(FText, X0 - FText.StartX);
end;

procedure TLineDrawer.DrawLine(Offset: Double; const L: TParaLine;
  Last: Boolean; Align: TTextAlign);
var
  Simple: Boolean;
  I, Blanks: Integer;
  M: Double;
begin
  FOffset := Offset;
  if Align = alJustify then
    Simple := L.LineBreak or (Abs(L.Extra) <= 1E-8) or
      (Last and (L.Extra > -1E-8))
  else
    Simple := L.Extra > -1E-8;
  Blanks := 0;
  if not Simple then
  begin
    Blanks := L.Count - 1;
    for I := 0 to High(L.Frags) do
      if L.Frags[I].Obj = nil then
        Blanks := Blanks + CountOf(NO_BREAK_SPACE, L.Frags[I].Text);
    Simple := Blanks <= 0;
  end;
  FHasDotsX := Align = alCenter;
  FDotsX := Offset + FText.StartX;
  M := Offset;
  if Simple and (Align = alCenter) then
    M := Offset + 0.5 * L.Extra
  else if Simple and (Align = alRight) then
    M := Offset + L.Extra;
  if Simple or (Align in [alLeft, alJustify]) then
    MoveX(FText, M);
  FWordSpace := 0;
  if not Simple then
  begin
    FWordSpace := L.Extra / Blanks;
    FText.SetWordSpace(FWordSpace);
  end;
  PutFrags(M, L, Last, Align);
  if not Simple then
    FText.SetWordSpace(0);
  FWordSpace := 0;
  MoveX(FText, -M);
end;

{ _do_post_text() }
procedure TLineDrawer.AfterLine;
var
  Leading, Y: Double;
  I, K: Integer;
  L: TOpenLine;
begin
  Leading := FStyle.Leading;
  if FAuto = 'max' then
    Leading := Max(Leading, Double(1.2) * FFirstSize)
  else if FAuto = 'min' then
    Leading := Double(1.2) * FFirstSize;
  Y := FY + FFirstSize - Leading;
  for I := 0 to High(FBoxes) do
  begin
    FCanvas.SetFillColor(FBoxes[I].Color);
    FCanvas.Rect(FBoxes[I].X1, Y, FBoxes[I].X2 - FBoxes[I].X1, Leading,
      False, True);
  end;
  FBoxes := nil;
  for I := 0 to High(FLinks) do
    PutLink(FCanvas, FLinks[I].Def.Target, FLinks[I].X1,
      FY + FLinks[I].Low, FLinks[I].X2, FY + FLinks[I].High);
  FLinks := nil;
  { in the order of their numbers }
  for I := 1 to High(FLines) do
  begin
    L := FLines[I];
    K := I - 1;
    while (K >= 0) and (FLines[K].Def.Id > L.Def.Id) do
    begin
      FLines[K + 1] := FLines[K];
      Dec(K);
    end;
    FLines[K + 1] := L;
  end;
  for I := 0 to High(FLines) do
    PutTextLine(FCanvas, FLines[I].Def, FLines[I].X1, FLines[I].X2, FY,
      FFirstSize, FLines[I].Largest, FLines[I].FontSize, FUsual,
      FLines[I].Color);
  FLines := nil;
  FY := FY - Leading;
end;

procedure TParagraph.Draw;
var
  C: TPdfCanvas;
  T: TPdfText;
  D: TLineDrawer;
  Offset, Y, Leading, X0, Y0, W, H: Double;
  Border, Fill, Last: Boolean;
  I: Integer;
  F: TParaFrag;
  Auto: string;
begin
  C := Canvas;
  Border := (FStyle.BorderColor.Kind <> ckNone) and
    (FStyle.BorderWidth <> 0);
  Fill := FStyle.BackColor.Kind <> ckNone;
  if Border or Fill then
  begin
    C.SaveState;
    if Border then
    begin
      C.SetStrokeColor(FStyle.BorderColor);
      C.SetLineWidth(FStyle.BorderWidth);
    end;
    if Fill then
      C.SetFillColor(FStyle.BackColor);
    X0 := FStyle.LeftIndent - FStyle.BorderPadding[3];
    Y0 := -FStyle.BorderPadding[2];
    W := Width - (FStyle.LeftIndent + FStyle.RightIndent) +
      FStyle.BorderPadding[3] + FStyle.BorderPadding[1];
    H := Height + FStyle.BorderPadding[0] + FStyle.BorderPadding[2];
    if Border and (FStyle.BorderRadius <> 0) then
      C.RoundRect(X0, Y0, W, H, FStyle.BorderRadius, Border, Fill)
    else
      C.Rect(X0, Y0, W, H, Border, Fill);
    C.RestoreState;
  end;
  if Length(FLines) = 0 then
    Exit;
  Auto := AutoLead;
  C.SaveState;
  Offset := FStyle.FirstLineIndent;
  if FSimple then
  begin
    F := FFrags[0];
    Y := Height - F.FontSize;
    if HasBullet then
      Offset := DrawBullet(Offset, Y);
    C.SetFillColor(F.TextColor);
    T := C.BeginText(FStyle.LeftIndent, Y);
    try
      Leading := FStyle.Leading;
      if Auto = 'max' then
        Leading := Max(Leading, FAscent - FDescent)
      else if Auto = 'min' then
        Leading := FAscent - FDescent;
      T.SetFont(F.FontName, F.FontSize, Leading);
      DrawPlain(T, Offset, Y);
      C.DrawText(T);
    finally
      T.Free;
    end;
    C.RestoreState;
    Exit;
  end;
  Y := Height - FLines[0].FontSize;
  if HasBullet then
    Offset := DrawBullet(Offset, Y);
  T := C.BeginText(FStyle.LeftIndent, Y);
  D := TLineDrawer.Create;
  try
    D.FCanvas := C;
    D.FText := T;
    D.FStyle := FStyle;
    D.FAuto := Auto;
    D.FY := Y;
    D.FUsual := C.LineWidth;
    D.FWidth := Width;
    D.FFirstSize := FLines[0].FontSize;
    D.FColor := PdfColors.NoColor;
    for I := 0 to High(FLines) do
    begin
      if I > 0 then
        Offset := 0;
      Last := not FJustifyLast and (I = High(FLines)) and
        not ((FStyle.JustifyLastLine > 0) and
        (FLines[I].Count > FStyle.JustifyLastLine));
      D.DrawLine(Offset, FLines[I], Last, FStyle.Alignment);
      D.AfterLine;
    end;
    C.DrawText(T);
  finally
    D.Free;
    T.Free;
  end;
  C.RestoreState;
end;

end.
