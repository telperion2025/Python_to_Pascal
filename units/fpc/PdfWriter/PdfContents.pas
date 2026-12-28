unit PdfContents;

{ PdfContents - a table of contents that finds its page numbers by itself.

    type
      TReport = class(TSimpleDoc)
      protected
        procedure AfterFlowable(F: TFlowable); override;
      end;

    procedure TReport.AfterFlowable(F: TFlowable);
    begin
      if F is THeading then
      begin
        Canvas.BookmarkPage(THeading(F).Key);
        Notify('TOCEntry', 0, THeading(F).Title, Page,
          THeading(F).Key);
      end;
    end;
    ...
    Story.Add(TTableOfContents.Create);
    ...
    Doc.MultiBuild(Story);

  THeading here is a paragraph class of your own, which knows its title and
  a name for the link. MultiBuild builds the document until the page
  numbers do not change any more.

  Translated from platypus/tableofcontents.py of the package reportlab
  5.2.0 (BSD; see NOTICE.md and LICENSE-reportlab.txt). A part of
  PdfWriter; see PdfCanvas.pas.

  Adaptations:
  - The styles of the levels belong to each table of contents, where the
    ones that reportlab makes itself are shared by all.
  - An entry is found again by its number, not by a text with the page,
    the level and the key.

  Not here: SimpleIndex and the tag <index>. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfFonts, PdfColors,
  PdfCanvas, PdfStyles, PdfLayout, PdfParagraphs, PdfTables;

type
  TContentsEntry = record
    Level: Integer;
    Text: string;
    Page: Integer;
    { the bookmark; '' without a link }
    Key: string;
  end;
  TContentsEntries = array of TContentsEntry;

  { how a page number is written }
  TPageFormat = function(Page: Integer): string;

  TTableOfContents = class(TIndexingFlowable)
  private
    FEntries, FLast: TContentsEntries;
    FTable: TTable;
    FOwnStyle: TTableStyle;
    FAvailW: Double;
    procedure DrawEnd(C: TPdfCanvas; const Kind, Name, ALabel: string;
      X, Y: Double);
    function Shown: TContentsEntries;
  public
    { for each level; more are made when they are needed, each one
      centimetre further in }
    LevelStyles: array of TParagraphStyle;
    { from this level on there are dots before the page number; below 0
      never }
    DotsMinLevel: Integer;
    PageFormat: TPageFormat;
    { the kind of the notifications that count here }
    NotifyKind: string;
    { instead of the default one; the caller frees it }
    TableStyle: TTableStyle;
    constructor Create;
    destructor Destroy; override;
    function LevelStyle(Level: Integer): TParagraphStyle;
    procedure AddEntry(Level: Integer; const Text: string; Page: Integer;
      const Key: string = '');
    procedure ClearEntries;
    procedure Notify(const Kind: string; Level: Integer;
      const Text: string; PageNumber: Integer; const Key: string);
      override;
    function IsSatisfied: Boolean; override;
    procedure BeforeBuild; override;
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    procedure DrawOn(C: TPdfCanvas; X, Y: Double; Rest: Double = 0);
      override;
    property Entries: TContentsEntries read FEntries;
  end;

{ write the page number at the right end of the line that ends at X, Y.
  Dot fills the gap. }
procedure DrawPageNumber(C: TPdfCanvas; const Style: TParagraphStyle;
  const Page, Key: string; AvailWidth, X, Y: Double;
  const Dot: string = ' . ');

implementation

const
  CM = 28.346456692913385;

procedure DrawPageNumber(C: TPdfCanvas; const Style: TParagraphStyle;
  const Page, Key: string; AvailWidth, X, Y: Double; const Dot: string);
var
  Size, W, DotW, Left: Double;
  I, N: Integer;
  S: string;
  T: TPdfText;
begin
  Size := Style.FontSize;
  W := PdfFonts.StringWidth(Page, Style.FontName, Size);
  { smaller if there is no room }
  while (W > AvailWidth - X) and (Size >= 1) do
  begin
    Size := Double(0.9) * Size;
    W := PdfFonts.StringWidth(Page, Style.FontName, Size);
  end;
  N := 0;
  DotW := 0;
  S := '';
  if Dot <> '' then
  begin
    DotW := PdfFonts.StringWidth(Dot, Style.FontName, Size);
    N := Trunc((AvailWidth - X - W) / DotW);
    for I := 1 to N do
      S := S + Dot;
  end;
  T := C.BeginText(AvailWidth - N * DotW - W, Y);
  try
    T.SetFont(Style.FontName, Size);
    T.SetFillColor(Style.TextColor);
    T.TextLine(S + Page);
    C.DrawText(T);
  finally
    T.Free;
  end;
  if Key = '' then
    Exit;
  Left := AvailWidth - W;
  C.LinkRect('', Key, [Left, Y, Left + W, Y + Style.Leading], True, 0,
    PdfColors.NoColor, []);
end;

{ ---- TTableOfContents ---- }

constructor TTableOfContents.Create;
begin
  inherited Create;
  DotsMinLevel := 1;
  NotifyKind := 'TOCEntry';
  SetLength(LevelStyles, 1);
  LevelStyles[0] := PdfStyles.DefaultParagraphStyle;
  LevelStyles[0].Name := 'Level 0';
  LevelStyles[0].FontSize := 10;
  LevelStyles[0].Leading := 11;
  LevelStyles[0].LeftIndent := 0.5 * Double(CM);
  FOwnStyle := TTableStyle.Create;
  FOwnStyle.Add('VALIGN', 0, 0, -1, -1, 'TOP');
  FOwnStyle.Add('RIGHTPADDING', 0, 0, -1, -1, 0);
  FOwnStyle.Add('LEFTPADDING', 0, 0, -1, -1, 0);
end;

destructor TTableOfContents.Destroy;
begin
  FOwnStyle.Free;
  inherited Destroy;
end;

function TTableOfContents.LevelStyle(Level: Integer): TParagraphStyle;
var
  N: Integer;
begin
  if (Level < 0) or (Length(LevelStyles) = 0) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('no style for the level');
  while High(LevelStyles) < Level do
  begin
    N := Length(LevelStyles);
    SetLength(LevelStyles, N + 1);
    LevelStyles[N] := LevelStyles[N - 1];
    LevelStyles[N].Name := LevelStyles[N].Name + '-' + IntToStr(N) +
      '-indented';
    LevelStyles[N].FirstLineIndent := LevelStyles[N].FirstLineIndent +
      Double(CM);
    LevelStyles[N].LeftIndent := LevelStyles[N].LeftIndent + Double(CM);
  end;
  Result := LevelStyles[Level];
end;

procedure TTableOfContents.AddEntry(Level: Integer; const Text: string;
  Page: Integer; const Key: string);
var
  E: TContentsEntry;
begin
  E.Level := Level;
  E.Text := Text;
  E.Page := Page;
  E.Key := Key;
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := E;
end;

procedure TTableOfContents.ClearEntries;
begin
  FEntries := nil;
end;

procedure TTableOfContents.Notify(const Kind: string; Level: Integer;
  const Text: string; PageNumber: Integer; const Key: string);
begin
  if Kind = NotifyKind then
    AddEntry(Level, Text, PageNumber, Key);
end;

function TTableOfContents.IsSatisfied: Boolean;
var
  I: Integer;
begin
  Result := Length(FEntries) = Length(FLast);
  if Result then
    for I := 0 to High(FEntries) do
      Result := Result and (FEntries[I].Level = FLast[I].Level) and
        (FEntries[I].Text = FLast[I].Text) and
        (FEntries[I].Page = FLast[I].Page) and
        (FEntries[I].Key = FLast[I].Key);
end;

procedure TTableOfContents.BeforeBuild;
begin
  FLast := FEntries;
  ClearEntries;
end;

{ what the last build has found }
function TTableOfContents.Shown: TContentsEntries;
begin
  Result := FLast;
  if Length(Result) > 0 then
    Exit;
  SetLength(Result, 1);
  Result[0].Level := 0;
  Result[0].Text := 'Placeholder for table of contents';
  Result[0].Page := 0;
  Result[0].Key := '';
end;

procedure TTableOfContents.DrawEnd(C: TPdfCanvas; const Kind, Name,
  ALabel: string; X, Y: Double);
var
  L: TContentsEntries;
  I: Integer;
  Page, Dot: string;
begin
  if Kind <> 'onDraw' then
    Exit;
  L := Shown;
  I := StrToInt(ALabel);
  if PageFormat <> nil then
    Page := PageFormat(L[I].Page)
  else
    Page := IntToStr(L[I].Page);
  Dot := '';
  if (DotsMinLevel >= 0) and (L[I].Level >= DotsMinLevel) then
    Dot := ' . ';
  DrawPageNumber(C, LevelStyle(L[I].Level), Page, L[I].Key, FAvailW, X,
    Y, Dot);
end;

procedure TTableOfContents.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
var
  L: TContentsEntries;
  I, N, Row: Integer;
  S: TParagraphStyle;
  Text: string;
begin
  FAvailW := AvailWidth;
  Canvas.SetNamedCallback('drawTOCEntryEnd', @DrawEnd);
  L := Shown;
  N := Length(L);
  for I := 0 to High(L) do
    if LevelStyle(L[I].Level).SpaceBefore <> 0 then
      Inc(N);
  FTable := TTable.Create(N, 1);
  Keep(FTable);
  Row := 0;
  for I := 0 to High(L) do
  begin
    S := LevelStyle(L[I].Level);
    Text := L[I].Text;
    if L[I].Key <> '' then
      Text := '<a href="#' + L[I].Key + '">' + Text + '</a>';
    Text := Text + '<onDraw name="drawTOCEntryEnd" label="' +
      IntToStr(I) + '"/>';
    if S.SpaceBefore <> 0 then
    begin
      FTable.Put(Row, 0, TSpacer.Create(1, S.SpaceBefore));
      Inc(Row);
    end;
    FTable.Put(Row, 0, TParagraph.Create(Text, S));
    Inc(Row);
  end;
  FTable.SetColWidths([AvailWidth]);
  if TableStyle <> nil then
    FTable.SetStyle(TableStyle)
  else
    FTable.SetStyle(FOwnStyle);
  FTable.WrapOn(Canvas, AvailWidth, AvailHeight, W, H);
  Width := W;
  Height := H;
end;

function TTableOfContents.Split(AvailWidth, AvailHeight: Double):
  TFlowables;
begin
  Result := FTable.SplitOn(Canvas, AvailWidth, AvailHeight);
end;

procedure TTableOfContents.DrawOn(C: TPdfCanvas; X, Y, Rest: Double);
begin
  FTable.DrawOn(C, X, Y, Rest);
end;

end.
