unit PdfStyles;

{ PdfStyles - the looks of paragraphs and lists, and counters that number
  chapters and figures.

    Sheet := TStyleSheet.CreateSample;
    S := Sheet['Normal'];
    S.Name := 'Quote';
    S.LeftIndent := 20;
    Sheet.Add(S);

  Translated from lib/styles.py and lib/sequencer.py of the package
  reportlab 5.2.0 (BSD; see NOTICE.md and LICENSE-reportlab.txt). A part of
  PdfWriter; see PdfCanvas.pas.

  Adaptation: a style is a record. To base one on another, copy it and
  change what differs; that is what the argument parent does. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfColors, PdfFonts;

type
  TTextAlign = (alLeft, alCenter, alRight, alJustify);

  { top, right, bottom, left }
  TPdfPadding = array[0..3] of Double;

  { ParagraphStyle. Measures of underlines are texts: '2', '0.5mm', or
    '-0.125*F' for a part of the size of the font. }
  TParagraphStyle = record
    Name: string;
    FontName: string;
    FontSize, Leading: Double;
    LeftIndent, RightIndent, FirstLineIndent: Double;
    Alignment: TTextAlign;
    SpaceBefore, SpaceAfter: Double;
    BulletFontName: string;
    BulletFontSize, BulletIndent, BulletOffsetY: Double;
    { NoColor: that of the text }
    BulletColor: TPdfColor;
    { start, middle, end or numeric }
    BulletAnchor: string;
    BulletText: string;
    TextColor, BackColor: TPdfColor;
    BorderWidth: Double;
    BorderPadding: TPdfPadding;
    BorderColor: TPdfColor;
    BorderRadius: Double;
    { may the last line stand alone on a page; may the first one? }
    AllowWidows, AllowOrphans: Boolean;
    { '', uppercase, lowercase, capitalize or none }
    TextTransform: string;
    { fills the rest of the last line, such as ' .' }
    EndDots: string;
    SplitLongWords: Boolean;
    { justify the last line too if it has more words than this; 0 never }
    JustifyLastLine: Integer;
    { justify lines that end with br }
    JustifyBreaks: Boolean;
    { by how much the blanks may shrink so that one more word fits }
    SpaceShrinkage: Double;
    { '' and off: all lines are as high as Leading; min: as high as their
      letters; max: as the higher one }
    AutoLeading: string;
    UnderlineWidth, UnderlineOffset, UnderlineGap: string;
    StrikeWidth, StrikeOffset, StrikeGap: string;
    LinkUnderline: Boolean;
    { NoColor: that of the text }
    UnderlineColor, StrikeColor: TPdfColor;
    KeepWithNext, PageBreakBefore, FrameBreakBefore: Boolean;
  end;

  { ListStyle }
  TListStyle = record
    Name: string;
    LeftIndent, RightIndent: Double;
    { left, right, center, or numeric with what the numbers are aligned
      at }
    BulletAlign: string;
    { 1, a, A, i or I for numbers; bullet for signs }
    BulletType: string;
    BulletColor: TPdfColor;
    BulletFontName: string;
    BulletFontSize, BulletOffsetY: Double;
    { PDF_AUTO finds the place by itself }
    BulletDedent: Double;
    { the bullets stand at the right }
    BulletRight: Boolean;
    { such as '%s.' }
    BulletFormat: string;
    { the first number, or the sign: bulletchar, circle, square, disc,
      diamond, diamondwx, rarrowhead, sparkle, squarelrs, blackstar or any
      text. Several are for lists inside of each other. }
    Start: TStringArray;
    { PDF_AUTO is not given }
    SpaceBefore, SpaceAfter: Double;
  end;

  { StyleSheet1 }
  TStyleSheet = class
  private
    FStyles: array of TParagraphStyle;
    FAliases: TStringArray;
    function GetStyle(const Name: string): TParagraphStyle;
    function IndexOf(const Name: string): Integer;
  public
    constructor Create;
    { getSampleStyleSheet(): Normal, BodyText, Italic, Heading1 to
      Heading6, Title, Bullet, Definition and Code }
    constructor CreateSample;
    procedure Add(const Style: TParagraphStyle; const Alias: string = '');
    { change one that is there }
    procedure Replace(const Style: TParagraphStyle);
    function Has(const Name: string): Boolean;
    function Names: TStringArray;
    property Styles[const Name: string]: TParagraphStyle read GetStyle;
      default;
  end;

  TPdfCounter = class
  private
    FValue: Integer;
    FFormat: Char;
    FResets: TFPList;
  public
    constructor Create;
    destructor Destroy; override;
    function Next: Integer;
    function Text: string;
    property Value: Integer read FValue write FValue;
  end;

  { counters by name; one that is not there yet begins at 0. The name ''
    is the default one. }
  TSequencer = class
  private
    FCounters: TStringList;
    FDefault: string;
    function Counter(const Name: string): TPdfCounter;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    { count and give the new number }
    function Next(const Name: string = ''): Integer;
    function NextText(const Name: string = ''): string;
    function This(const Name: string = ''): Integer;
    function ThisText(const Name: string = ''): string;
    procedure SetDefaultCounter(const Name: string = '');
    { 1, a, A, i or I }
    procedure SetFormat(const Name, Fmt: string);
    procedure Reset(const Name: string = ''; Base: Integer = 0);
    { whenever Parent counts, Child begins again }
    procedure Chain(const Parent, Child: string);
    { 'Figure %(Chapter)s.%(Figure+)s': the + counts first }
    function Format(const Template: string): string;
  end;

{ Helvetica 10, lines of 12 points }
function DefaultParagraphStyle: TParagraphStyle;
function DefaultListStyle: TListStyle;
{ the styles UnorderedList and OrderedList of the sample sheet are the
  same as this one }
function ParseAlign(const Text: string): TTextAlign;
{ one, two, three or four values as in CSS }
function Padding(const V: array of Double): TPdfPadding;
{ a number as 1, a, A, i or I }
function FormatNumber(const Kind: string; Value: Integer): string;
{ the one that the <seq> tags of paragraphs count with }
function Sequencer: TSequencer;

implementation

procedure Bad(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(Text);
end;

function Padding(const V: array of Double): TPdfPadding;
var
  I: Integer;
begin
  if (Length(V) < 1) or (Length(V) > 4) then
    Bad('normalizeTRBL needs between 1 and 4 values but got ' +
      IntToStr(Length(V)) + '.');
  for I := 0 to 3 do
    if I <= High(V) then
      Result[I] := V[I]
    else if I >= 2 then
      Result[I] := Result[I - 2]
    else
      Result[I] := V[0];
end;

function DefaultParagraphStyle: TParagraphStyle;
begin
  Result.Name := '';
  Result.FontName := 'Helvetica';
  Result.FontSize := 10;
  Result.Leading := 12;
  Result.LeftIndent := 0;
  Result.RightIndent := 0;
  Result.FirstLineIndent := 0;
  Result.Alignment := alLeft;
  Result.SpaceBefore := 0;
  Result.SpaceAfter := 0;
  Result.BulletFontName := 'Helvetica';
  Result.BulletFontSize := 10;
  Result.BulletIndent := 0;
  Result.BulletOffsetY := 0;
  Result.BulletColor := PdfColors.NoColor;
  Result.BulletAnchor := 'start';
  Result.BulletText := '';
  Result.TextColor := PdfColors.clBlack;
  Result.BackColor := PdfColors.NoColor;
  Result.BorderWidth := 0;
  Result.BorderPadding := Padding([0]);
  Result.BorderColor := PdfColors.NoColor;
  Result.BorderRadius := 0;
  Result.AllowWidows := True;
  Result.AllowOrphans := False;
  Result.TextTransform := '';
  Result.EndDots := '';
  Result.SplitLongWords := True;
  Result.JustifyLastLine := 0;
  Result.JustifyBreaks := False;
  Result.SpaceShrinkage := Double(0.05);
  Result.AutoLeading := '';
  Result.UnderlineWidth := '';
  Result.UnderlineOffset := '-0.125*F';
  Result.UnderlineGap := '1';
  Result.StrikeWidth := '';
  Result.StrikeOffset := '0.25*F';
  Result.StrikeGap := '1';
  Result.LinkUnderline := False;
  Result.UnderlineColor := PdfColors.NoColor;
  Result.StrikeColor := PdfColors.NoColor;
  Result.KeepWithNext := False;
  Result.PageBreakBefore := False;
  Result.FrameBreakBefore := False;
end;

function DefaultListStyle: TListStyle;
begin
  Result.Name := '';
  Result.LeftIndent := 18;
  Result.RightIndent := 0;
  Result.BulletAlign := 'left';
  Result.BulletType := '1';
  Result.BulletColor := PdfColors.clBlack;
  Result.BulletFontName := 'Helvetica';
  Result.BulletFontSize := 12;
  Result.BulletOffsetY := 0;
  Result.BulletDedent := PDF_AUTO;
  Result.BulletRight := False;
  Result.BulletFormat := '';
  Result.Start := nil;
  Result.SpaceBefore := PDF_AUTO;
  Result.SpaceAfter := PDF_AUTO;
end;

function ParseAlign(const Text: string): TTextAlign;
begin
  Result := alLeft;
  case LowerCase(Text) of
    'left': ;
    'right': Result := alRight;
    'centre', 'center': Result := alCenter;
    'justify': Result := alJustify;
  else
    Bad('''' + Text + ''' is illegal value for alignment');
  end;
end;

function FormatNumber(const Kind: string; Value: Integer): string;
const
  ROMAN: array[0..12] of string = ('M', 'CM', 'D', 'CD', 'C', 'XC', 'L',
    'XL', 'X', 'IX', 'V', 'IV', 'I');
  WORTH: array[0..12] of Integer = (1000, 900, 500, 400, 100, 90, 50, 40,
    10, 9, 5, 4, 1);
var
  I, N: Integer;
begin
  Result := '';
  if (Kind = 'I') or (Kind = 'i') then
  begin
    if (Value < 0) or (Value > 3999) then
      Bad('illegal value');
    N := Value;
    for I := 0 to High(WORTH) do
      while N >= WORTH[I] do
      begin
        Result := Result + ROMAN[I];
        Dec(N, WORTH[I]);
      end;
    if Kind = 'i' then
      Result := LowerCase(Result);
  end
  else if (Kind = 'A') or (Kind = 'a') then
  begin
    { after 26 it begins again }
    N := (Value - 1) mod 26;
    if N < 0 then
      Inc(N, 26);
    Result := Chr(Ord(Kind[1]) + N);
  end
  else if Kind = '1' then
    Result := IntToStr(Value)
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + Kind + '''');
end;

{ ---- TStyleSheet ---- }

constructor TStyleSheet.Create;
begin
  inherited Create;
end;

constructor TStyleSheet.CreateSample;
var
  Normal, S: TParagraphStyle;

  procedure Heading(const Name, Alias, Font: string; Size, Leading, Before,
    After: Double);
  begin
    S := Normal;
    S.Name := Name;
    S.FontName := Font;
    S.FontSize := Size;
    S.Leading := Leading;
    S.SpaceBefore := Before;
    S.SpaceAfter := After;
    if Name = 'Title' then
      S.Alignment := alCenter;
    Add(S, Alias);
  end;

const
  BOLD = 'Helvetica-Bold';
  BOLD_ITALIC = 'Helvetica-BoldOblique';
begin
  Create;
  Normal := DefaultParagraphStyle;
  Normal.Name := 'Normal';
  Add(Normal);
  S := Normal;
  S.Name := 'BodyText';
  S.SpaceBefore := 6;
  Add(S);
  S.Name := 'Italic';
  S.FontName := 'Helvetica-Oblique';
  Add(S);
  Heading('Heading1', 'h1', BOLD, 18, 22, 0, 6);
  Heading('Title', 'title', BOLD, 18, 22, 0, 6);
  Heading('Heading2', 'h2', BOLD, 14, 18, 12, 6);
  Heading('Heading3', 'h3', BOLD_ITALIC, 12, 14, 12, 6);
  Heading('Heading4', 'h4', BOLD_ITALIC, 10, 12, 10, 4);
  Heading('Heading5', 'h5', BOLD, 9, Double(10.8), 8, 4);
  Heading('Heading6', 'h6', BOLD, 7, Double(8.4), 6, 2);
  S := Normal;
  S.Name := 'Bullet';
  S.SpaceBefore := 3;
  Add(S, 'bu');
  S := Normal;
  S.Name := 'Definition';
  S.LeftIndent := 36;
  S.SpaceBefore := 6;
  S.BulletFontName := BOLD_ITALIC;
  Add(S, 'df');
  S := Normal;
  S.Name := 'Code';
  S.FontName := 'Courier';
  S.FontSize := 8;
  S.Leading := Double(8.8);
  S.LeftIndent := 36;
  Add(S);
end;

function TStyleSheet.IndexOf(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FStyles) do
    if (Name <> '') and (FAliases[I] = Name) then
      Exit(I);
  for I := 0 to High(FStyles) do
    if FStyles[I].Name = Name then
      Exit(I);
  Result := -1;
end;

function TStyleSheet.GetStyle(const Name: string): TParagraphStyle;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('Style ''' + Name +
      ''' not found in stylesheet');
  Result := FStyles[I];
end;

procedure TStyleSheet.Add(const Style: TParagraphStyle;
  const Alias: string);
var
  N: Integer;
begin
  if Has(Style.Name) or ((Alias <> '') and Has(Alias)) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('Style ''' + Style.Name +
      ''' already defined in stylesheet');
  N := Length(FStyles);
  SetLength(FStyles, N + 1);
  SetLength(FAliases, N + 1);
  FStyles[N] := Style;
  FAliases[N] := Alias;
end;

procedure TStyleSheet.Replace(const Style: TParagraphStyle);
var
  I: Integer;
begin
  I := IndexOf(Style.Name);
  if I < 0 then
    Add(Style)
  else
    FStyles[I] := Style;
end;

function TStyleSheet.Has(const Name: string): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TStyleSheet.Names: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FStyles));
  for I := 0 to High(FStyles) do
    Result[I] := FStyles[I].Name;
end;

{ ---- counters ---- }

constructor TPdfCounter.Create;
begin
  inherited Create;
  FFormat := '1';
  FResets := TFPList.Create;
end;

destructor TPdfCounter.Destroy;
begin
  FResets.Free;
  inherited Destroy;
end;

function TPdfCounter.Next: Integer;
var
  I: Integer;
begin
  Inc(FValue);
  for I := 0 to FResets.Count - 1 do
    TPdfCounter(FResets[I]).Value := 0;
  Result := FValue;
end;

function TPdfCounter.Text: string;
begin
  Result := FormatNumber(FFormat, FValue);
end;

constructor TSequencer.Create;
begin
  inherited Create;
  FCounters := TStringList.Create;
  FCounters.CaseSensitive := True;
end;

destructor TSequencer.Destroy;
begin
  Clear;
  FCounters.Free;
  inherited Destroy;
end;

procedure TSequencer.Clear;
var
  I: Integer;
begin
  for I := 0 to FCounters.Count - 1 do
    FCounters.Objects[I].Free;
  FCounters.Clear;
  FDefault := '';
end;

function TSequencer.Counter(const Name: string): TPdfCounter;
var
  I: Integer;
  Key: string;
begin
  Key := Name;
  if Key = '' then
    Key := FDefault;
  I := FCounters.IndexOf(Key);
  if I < 0 then
    I := FCounters.AddObject(Key, TPdfCounter.Create);
  Result := TPdfCounter(FCounters.Objects[I]);
end;

function TSequencer.Next(const Name: string): Integer;
begin
  Result := Counter(Name).Next;
end;

function TSequencer.NextText(const Name: string): string;
begin
  Counter(Name).Next;
  Result := Counter(Name).Text;
end;

function TSequencer.This(const Name: string): Integer;
begin
  Result := Counter(Name).Value;
end;

function TSequencer.ThisText(const Name: string): string;
begin
  Result := Counter(Name).Text;
end;

procedure TSequencer.SetDefaultCounter(const Name: string);
begin
  FDefault := Name;
end;

procedure TSequencer.SetFormat(const Name, Fmt: string);
begin
  { an unknown one is an error now, not later }
  FormatNumber(Fmt, 1);
  Counter(Name).FFormat := Fmt[1];
end;

procedure TSequencer.Reset(const Name: string; Base: Integer);
begin
  Counter(Name).Value := Base;
end;

procedure TSequencer.Chain(const Parent, Child: string);
var
  P, C: TPdfCounter;
begin
  P := Counter(Parent);
  C := Counter(Child);
  if P.FResets.IndexOf(C) < 0 then
    P.FResets.Add(C);
end;

function TSequencer.Format(const Template: string): string;
var
  I, J: Integer;
  Key: string;
begin
  Result := '';
  I := 1;
  while I <= Length(Template) do
  begin
    if Template[I] <> '%' then
    begin
      Result := Result + Template[I];
      Inc(I);
      Continue;
    end;
    if System.Copy(Template, I + 1, 1) = '%' then
    begin
      Result := Result + '%';
      Inc(I, 2);
      Continue;
    end;
    J := Pos(')s', Template, I);
    if (J = 0) or (System.Copy(Template, I + 1, 1) <> '(') then
      Bad('unsupported format in the template ''' + Template + '''');
    Key := System.Copy(Template, I + 2, J - I - 2);
    if (Key <> '') and (Key[Length(Key)] = '+') then
      Result := Result + NextText(System.Copy(Key, 1, Length(Key) - 1))
    else
      Result := Result + ThisText(Key);
    I := J + 2;
  end;
end;

var
  TheSequencer: TSequencer;

function Sequencer: TSequencer;
begin
  if TheSequencer = nil then
    TheSequencer := TSequencer.Create;
  Result := TheSequencer;
end;

finalization
  TheSequencer.Free;
end.
