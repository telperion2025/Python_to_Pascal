program test_WordX;

{ Does what src/docx_goldens.py does with python-docx 1.2.0 and compares
  the results and the parts of the saved files.

  With the number of a script and a folder it writes the parts of that one:
      test_WordX 12 /tmp/parts }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyStr, PyIO, HashLib, ZipFileX,
  Shutil, TestKit, WordXml, WordImages, WordPackage, WordX;

{$I word_goldens.inc}

var
  Doc: TWordDocument;
  Box: TWordContainer;
  Para: TWordParagraph;
  Run: TWordRun;
  Table: TWordTable;
  Cell: TWordCell;
  Row: TWordRow;
  Column: TWordColumn;
  Section: TWordSection;
  Header: TWordHeaderFooter;
  Style: TWordStyle;
  Latent: TWordLatentStyle;
  Tab: TWordTabStop;
  Shape: TWordInlineShape;
  Comment: TWordComment;
  Link: TWordHyperlink;
  Font: TWordFont;
  Look: TWordParagraphFormat;
  Color: TWordColor;
  { of the row }
  F: TStringArray;
  OutFolder: string = '';
  Saved: Integer = 0;

function Esc(const S: string): string;
begin
  Result := PyStr.Replace(S, '\', '\\');
  Result := PyStr.Replace(Result, #10, '\n');
  Result := PyStr.Replace(Result, #9, '\t');
  Result := PyStr.Replace(Result, #13, '\r');
end;

function Unesc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '\') and (I < Length(S)) then
    begin
      Inc(I);
      case S[I] of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r': Result := Result + #13;
      else
        Result := Result + S[I];
      end;
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

function Bytes(const Hex: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Hex) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + System.Copy(Hex, 2 * I - 1, 2)));
end;

function Named(const Name: string; const List: array of string): string;
var
  I: Integer;
begin
  for I := 0 to High(List) div 2 do
    if List[2 * I] = Name then
      Exit(List[2 * I + 1]);
  raise Exception.Create('no golden data ' + Name);
end;

{ ---- the properties ---- }

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function FlagText(V: TWordFlag): string;
const
  TEXTS: array[TWordFlag] of string = ('none', 'False', 'True');
begin
  Result := TEXTS[V];
end;

function FlagOf(const S: string): TWordFlag;
begin
  case S of
    'True': Result := wfOn;
    'False': Result := wfOff;
  else
    Result := wfInherit;
  end;
end;

function NumText(V: Int64): string;
begin
  if V = WORD_NONE then
    Result := 'none'
  else
    Result := IntToStr(V);
end;

function NumOf(const S: string): Int64;
begin
  if S = 'none' then
    Result := WORD_NONE
  else
    Result := StrToInt64(S);
end;

function StyleText(S: TWordStyle): string;
begin
  if S = nil then
    Result := 'none'
  else
    Result := 'style:' + Esc(S.Name);
end;

function StyleOf(const S: string): TWordStyle;
begin
  Result := nil;
  if S <> '' then
    Result := Doc.Styles[S];
end;

function DateText(T: TDateTime): string;
begin
  if T = 0 then
    Result := 'none'
  else
    Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', T);
end;

function DateOf(const S: string): TDateTime;

  function Part(At, Len: Integer): Integer;
  begin
    Result := StrToInt(System.Copy(S, At, Len));
  end;

begin
  Result := EncodeDate(Part(1, 4), Part(6, 2), Part(9, 2)) +
    EncodeTime(Part(12, 2), Part(15, 2), Part(18, 2), 0);
end;

{ sets the property to S if Writing, and gives what it is then }
function Prop(const Kind, Name: string; Writing: Boolean; const S: string):
  string;
var
  P: TWordCoreProperties;
  L: TWordLatentStyles;
  D: Double;
begin
  Result := '?';
  case Kind + '.' + Name of
    'font.bold':
    begin
      if Writing then
        Font.Bold := FlagOf(S);
      Result := FlagText(Font.Bold);
    end;
    'font.italic':
    begin
      if Writing then
        Font.Italic := FlagOf(S);
      Result := FlagText(Font.Italic);
    end;
    'font.all_caps':
    begin
      if Writing then
        Font.AllCaps := FlagOf(S);
      Result := FlagText(Font.AllCaps);
    end;
    'font.small_caps':
    begin
      if Writing then
        Font.SmallCaps := FlagOf(S);
      Result := FlagText(Font.SmallCaps);
    end;
    'font.strike':
    begin
      if Writing then
        Font.Strike := FlagOf(S);
      Result := FlagText(Font.Strike);
    end;
    'font.double_strike':
    begin
      if Writing then
        Font.DoubleStrike := FlagOf(S);
      Result := FlagText(Font.DoubleStrike);
    end;
    'font.outline':
    begin
      if Writing then
        Font.Outline := FlagOf(S);
      Result := FlagText(Font.Outline);
    end;
    'font.shadow':
    begin
      if Writing then
        Font.Shadow := FlagOf(S);
      Result := FlagText(Font.Shadow);
    end;
    'font.emboss':
    begin
      if Writing then
        Font.Emboss := FlagOf(S);
      Result := FlagText(Font.Emboss);
    end;
    'font.imprint':
    begin
      if Writing then
        Font.Imprint := FlagOf(S);
      Result := FlagText(Font.Imprint);
    end;
    'font.no_proof':
    begin
      if Writing then
        Font.NoProof := FlagOf(S);
      Result := FlagText(Font.NoProof);
    end;
    'font.snap_to_grid':
    begin
      if Writing then
        Font.SnapToGrid := FlagOf(S);
      Result := FlagText(Font.SnapToGrid);
    end;
    'font.hidden':
    begin
      if Writing then
        Font.Hidden := FlagOf(S);
      Result := FlagText(Font.Hidden);
    end;
    'font.web_hidden':
    begin
      if Writing then
        Font.WebHidden := FlagOf(S);
      Result := FlagText(Font.WebHidden);
    end;
    'font.rtl':
    begin
      if Writing then
        Font.RightToLeft := FlagOf(S);
      Result := FlagText(Font.RightToLeft);
    end;
    'font.complex_script':
    begin
      if Writing then
        Font.ComplexScript := FlagOf(S);
      Result := FlagText(Font.ComplexScript);
    end;
    'font.cs_bold':
    begin
      if Writing then
        Font.ComplexBold := FlagOf(S);
      Result := FlagText(Font.ComplexBold);
    end;
    'font.cs_italic':
    begin
      if Writing then
        Font.ComplexItalic := FlagOf(S);
      Result := FlagText(Font.ComplexItalic);
    end;
    'font.spec_vanish':
    begin
      if Writing then
        Font.SpecVanish := FlagOf(S);
      Result := FlagText(Font.SpecVanish);
    end;
    'font.math':
    begin
      if Writing then
        Font.Math := FlagOf(S);
      Result := FlagText(Font.Math);
    end;
    'font.subscript':
    begin
      if Writing then
        Font.Subscript := FlagOf(S);
      Result := FlagText(Font.Subscript);
    end;
    'font.superscript':
    begin
      if Writing then
        Font.Superscript := FlagOf(S);
      Result := FlagText(Font.Superscript);
    end;
    'font.name':
    begin
      if Writing then
        Font.Name := S;
      Result := Esc(Font.Name);
    end;
    'font.size':
    begin
      if Writing then
        Font.Size := NumOf(S);
      Result := NumText(Font.Size);
    end;
    'font.underline':
    begin
      if Writing then
        Font.Underline := TWordUnderline(StrToInt(S));
      Result := IntToStr(Ord(Font.Underline));
    end;
    'font.highlight_color':
    begin
      if Writing then
        Font.Highlight := TWordHighlight(StrToInt(S));
      Result := IntToStr(Ord(Font.Highlight));
    end;
    'color.rgb':
    begin
      if Writing then
        if S = 'none' then
          Color.Rgb := WORD_NONE
        else
          Color.Rgb := StrToInt('$' + S);
      if Color.Rgb = WORD_NONE then
        Result := 'none'
      else
        Result := IntToHex(Color.Rgb, 6);
    end;
    'color.theme_color':
    begin
      if Writing then
        Color.Theme := TWordThemeColor(StrToInt(S));
      Result := IntToStr(Ord(Color.Theme));
    end;
    'color.type':
      Result := IntToStr(Ord(Color.Kind));
    'format.keep_with_next':
    begin
      if Writing then
        Look.KeepWithNext := FlagOf(S);
      Result := FlagText(Look.KeepWithNext);
    end;
    'format.keep_together':
    begin
      if Writing then
        Look.KeepTogether := FlagOf(S);
      Result := FlagText(Look.KeepTogether);
    end;
    'format.page_break_before':
    begin
      if Writing then
        Look.PageBreakBefore := FlagOf(S);
      Result := FlagText(Look.PageBreakBefore);
    end;
    'format.widow_control':
    begin
      if Writing then
        Look.WidowControl := FlagOf(S);
      Result := FlagText(Look.WidowControl);
    end;
    'format.left_indent':
    begin
      if Writing then
        Look.LeftIndent := NumOf(S);
      Result := NumText(Look.LeftIndent);
    end;
    'format.right_indent':
    begin
      if Writing then
        Look.RightIndent := NumOf(S);
      Result := NumText(Look.RightIndent);
    end;
    'format.first_line_indent':
    begin
      if Writing then
        Look.FirstLineIndent := NumOf(S);
      Result := NumText(Look.FirstLineIndent);
    end;
    'format.space_before':
    begin
      if Writing then
        Look.SpaceBefore := NumOf(S);
      Result := NumText(Look.SpaceBefore);
    end;
    'format.space_after':
    begin
      if Writing then
        Look.SpaceAfter := NumOf(S);
      Result := NumText(Look.SpaceAfter);
    end;
    'format.line_height':
    begin
      if Writing then
        Look.LineHeight := NumOf(S);
      Result := NumText(Look.LineHeight);
    end;
    'format.alignment':
    begin
      if Writing then
        Look.Alignment := TWordAlignment(StrToInt(S));
      Result := IntToStr(Ord(Look.Alignment));
    end;
    'format.line_spacing_rule':
    begin
      if Writing then
        Look.LineSpacingRule := TWordLineRule(StrToInt(S));
      Result := IntToStr(Ord(Look.LineSpacingRule));
    end;
    'format.line_spacing':
    begin
      if Writing then
        if S = 'none' then
          Look.LineHeight := WORD_NONE
        else
        begin
          D := StrToFloat(S, PyTypes.InvariantFloatSettings);
          Look.LineSpacing := D;
        end;
      if Look.LineSpacing = 0 then
        Result := 'none'
      else
        Result := FloatToStrF(Look.LineSpacing, ffFixed, 15, 6,
          PyTypes.InvariantFloatSettings);
    end;
    'run.text':
    begin
      if Writing then
        Run.Text := S;
      Result := Esc(Run.Text);
    end;
    'run.bold':
    begin
      if Writing then
        Run.Bold := FlagOf(S);
      Result := FlagText(Run.Bold);
    end;
    'run.italic':
    begin
      if Writing then
        Run.Italic := FlagOf(S);
      Result := FlagText(Run.Italic);
    end;
    'run.underline':
    begin
      if Writing then
        Run.Underline := TWordUnderline(StrToInt(S));
      Result := IntToStr(Ord(Run.Underline));
    end;
    'run.style':
    begin
      if Writing then
        Run.StyleName := S;
      Result := StyleText(Run.Style);
    end;
    'para.text':
    begin
      if Writing then
        Para.Text := S;
      Result := Esc(Para.Text);
    end;
    'para.alignment':
    begin
      if Writing then
        Para.Alignment := TWordAlignment(StrToInt(S));
      Result := IntToStr(Ord(Para.Alignment));
    end;
    'para.style':
    begin
      if Writing then
        Para.StyleName := S;
      Result := StyleText(Para.Style);
    end;
    'table.alignment':
    begin
      if Writing then
        Table.Alignment := TWordAlignment(StrToInt(S));
      Result := IntToStr(Ord(Table.Alignment));
    end;
    'table.autofit':
    begin
      if Writing then
        Table.AutoFit := S = 'True';
      Result := BoolText(Table.AutoFit);
    end;
    'table.table_direction':
    begin
      if Writing then
        Table.Direction := TWordDirection(StrToInt(S));
      Result := IntToStr(Ord(Table.Direction));
    end;
    'table.style':
    begin
      if Writing then
        Table.StyleName := S;
      Result := StyleText(Table.Style);
    end;
    'cell.text':
    begin
      if Writing then
        Cell.Text := S;
      Result := Esc(Cell.Text);
    end;
    'cell.vertical_alignment':
    begin
      if Writing then
        Cell.VerticalAlignment := TWordCellAlignment(StrToInt(S));
      Result := IntToStr(Ord(Cell.VerticalAlignment));
    end;
    'cell.width':
    begin
      if Writing then
        Cell.Width := NumOf(S);
      Result := NumText(Cell.Width);
    end;
    'cell.grid_span':
      Result := NumText(Cell.GridSpan);
    'row.height':
    begin
      if Writing then
        Row.Height := NumOf(S);
      Result := NumText(Row.Height);
    end;
    'row.height_rule':
    begin
      if Writing then
        Row.HeightRule := TWordHeightRule(StrToInt(S));
      Result := IntToStr(Ord(Row.HeightRule));
    end;
    'row.grid_cols_before':
      Result := NumText(Row.GridColumnsBefore);
    'row.grid_cols_after':
      Result := NumText(Row.GridColumnsAfter);
    'column.width':
    begin
      if Writing then
        Column.Width := NumOf(S);
      Result := NumText(Column.Width);
    end;
    'section.page_width':
    begin
      if Writing then
        Section.PageWidth := NumOf(S);
      Result := NumText(Section.PageWidth);
    end;
    'section.page_height':
    begin
      if Writing then
        Section.PageHeight := NumOf(S);
      Result := NumText(Section.PageHeight);
    end;
    'section.top_margin':
    begin
      if Writing then
        Section.TopMargin := NumOf(S);
      Result := NumText(Section.TopMargin);
    end;
    'section.right_margin':
    begin
      if Writing then
        Section.RightMargin := NumOf(S);
      Result := NumText(Section.RightMargin);
    end;
    'section.bottom_margin':
    begin
      if Writing then
        Section.BottomMargin := NumOf(S);
      Result := NumText(Section.BottomMargin);
    end;
    'section.left_margin':
    begin
      if Writing then
        Section.LeftMargin := NumOf(S);
      Result := NumText(Section.LeftMargin);
    end;
    'section.header_distance':
    begin
      if Writing then
        Section.HeaderDistance := NumOf(S);
      Result := NumText(Section.HeaderDistance);
    end;
    'section.footer_distance':
    begin
      if Writing then
        Section.FooterDistance := NumOf(S);
      Result := NumText(Section.FooterDistance);
    end;
    'section.gutter':
    begin
      if Writing then
        Section.Gutter := NumOf(S);
      Result := NumText(Section.Gutter);
    end;
    'section.orientation':
    begin
      if Writing then
        Section.Orientation := TWordOrientation(StrToInt(S));
      Result := IntToStr(Ord(Section.Orientation));
    end;
    'section.start_type':
    begin
      if Writing then
        Section.StartType := TWordSectionStart(StrToInt(S));
      Result := IntToStr(Ord(Section.StartType));
    end;
    'section.different_first_page_header_footer':
    begin
      if Writing then
        Section.DifferentFirstPage := S = 'True';
      Result := BoolText(Section.DifferentFirstPage);
    end;
    'header.is_linked_to_previous':
    begin
      if Writing then
        Header.IsLinkedToPrevious := S = 'True';
      Result := BoolText(Header.IsLinkedToPrevious);
    end;
    'style.name':
    begin
      if Writing then
        Style.Name := S;
      Result := Esc(Style.Name);
    end;
    'style.style_id':
    begin
      if Writing then
        Style.StyleId := S;
      Result := Esc(Style.StyleId);
    end;
    'style.base_style':
    begin
      if Writing then
        Style.BaseStyle := StyleOf(S);
      Result := StyleText(Style.BaseStyle);
    end;
    'style.next_paragraph_style':
    begin
      if Writing then
        Style.NextStyle := StyleOf(S);
      Result := StyleText(Style.NextStyle);
    end;
    'style.hidden':
    begin
      if Writing then
        Style.Hidden := S = 'True';
      Result := BoolText(Style.Hidden);
    end;
    'latent.hidden':
    begin
      if Writing then
        Latent.Hidden := FlagOf(S);
      Result := FlagText(Latent.Hidden);
    end;
    'style.unhide_when_used':
    begin
      if Writing then
        Style.UnhideWhenUsed := S = 'True';
      Result := BoolText(Style.UnhideWhenUsed);
    end;
    'latent.unhide_when_used':
    begin
      if Writing then
        Latent.UnhideWhenUsed := FlagOf(S);
      Result := FlagText(Latent.UnhideWhenUsed);
    end;
    'style.quick_style':
    begin
      if Writing then
        Style.QuickStyle := S = 'True';
      Result := BoolText(Style.QuickStyle);
    end;
    'latent.quick_style':
    begin
      if Writing then
        Latent.QuickStyle := FlagOf(S);
      Result := FlagText(Latent.QuickStyle);
    end;
    'style.locked':
    begin
      if Writing then
        Style.Locked := S = 'True';
      Result := BoolText(Style.Locked);
    end;
    'latent.locked':
    begin
      if Writing then
        Latent.Locked := FlagOf(S);
      Result := FlagText(Latent.Locked);
    end;
    'style.priority':
    begin
      if Writing then
        Style.Priority := NumOf(S);
      Result := NumText(Style.Priority);
    end;
    'style.type':
      Result := IntToStr(Ord(Style.Kind));
    'style.builtin':
      Result := BoolText(Style.BuiltIn);
    'latent.name':
      Result := Esc(Latent.Name);
    'latent.priority':
    begin
      if Writing then
        Latent.Priority := NumOf(S);
      Result := NumText(Latent.Priority);
    end;
    'latents.default_to_hidden':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.DefaultToHidden := S = 'True';
      Result := BoolText(L.DefaultToHidden);
    end;
    'latents.default_to_locked':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.DefaultToLocked := S = 'True';
      Result := BoolText(L.DefaultToLocked);
    end;
    'latents.default_to_quick_style':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.DefaultToQuickStyle := S = 'True';
      Result := BoolText(L.DefaultToQuickStyle);
    end;
    'latents.default_to_unhide_when_used':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.DefaultToUnhideWhenUsed := S = 'True';
      Result := BoolText(L.DefaultToUnhideWhenUsed);
    end;
    'latents.default_priority':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.DefaultPriority := NumOf(S);
      Result := NumText(L.DefaultPriority);
    end;
    'latents.load_count':
    begin
      L := Doc.Styles.LatentStyles;
      if Writing then
        L.LoadCount := NumOf(S);
      Result := NumText(L.LoadCount);
    end;
    'tab.position':
    begin
      if Writing then
        Tab.Position := NumOf(S);
      Result := NumText(Tab.Position);
    end;
    'tab.alignment':
    begin
      if Writing then
        Tab.Alignment := TWordTabAlignment(StrToInt(S));
      Result := IntToStr(Ord(Tab.Alignment));
    end;
    'tab.leader':
    begin
      if Writing then
        Tab.Leader := TWordTabLeader(StrToInt(S));
      Result := IntToStr(Ord(Tab.Leader));
    end;
    'shape.width':
    begin
      if Writing then
        Shape.Width := NumOf(S);
      Result := NumText(Shape.Width);
    end;
    'shape.height':
    begin
      if Writing then
        Shape.Height := NumOf(S);
      Result := NumText(Shape.Height);
    end;
    'shape.type':
      Result := IntToStr(Ord(Shape.Kind));
    'comment.author':
    begin
      if Writing then
        Comment.Author := S;
      Result := Esc(Comment.Author);
    end;
    'comment.initials':
    begin
      if Writing then
        Comment.Initials := S;
      Result := Esc(Comment.Initials);
    end;
    'comment.comment_id':
      Result := NumText(Comment.Id);
    'comment.timestamp':
      Result := DateText(Comment.Time);
    'comment.text':
      Result := Esc(Comment.Text);
    'settings.odd_and_even_pages_header_footer':
    begin
      if Writing then
        Doc.OddAndEvenHeaders := S = 'True';
      Result := BoolText(Doc.OddAndEvenHeaders);
    end;
    'props.author':
    begin
      P := Doc.Properties;
      if Writing then
        P.Author := S;
      Result := Esc(P.Author);
    end;
    'props.category':
    begin
      P := Doc.Properties;
      if Writing then
        P.Category := S;
      Result := Esc(P.Category);
    end;
    'props.comments':
    begin
      P := Doc.Properties;
      if Writing then
        P.Comments := S;
      Result := Esc(P.Comments);
    end;
    'props.content_status':
    begin
      P := Doc.Properties;
      if Writing then
        P.ContentStatus := S;
      Result := Esc(P.ContentStatus);
    end;
    'props.identifier':
    begin
      P := Doc.Properties;
      if Writing then
        P.Identifier := S;
      Result := Esc(P.Identifier);
    end;
    'props.keywords':
    begin
      P := Doc.Properties;
      if Writing then
        P.Keywords := S;
      Result := Esc(P.Keywords);
    end;
    'props.language':
    begin
      P := Doc.Properties;
      if Writing then
        P.Language := S;
      Result := Esc(P.Language);
    end;
    'props.last_modified_by':
    begin
      P := Doc.Properties;
      if Writing then
        P.LastModifiedBy := S;
      Result := Esc(P.LastModifiedBy);
    end;
    'props.subject':
    begin
      P := Doc.Properties;
      if Writing then
        P.Subject := S;
      Result := Esc(P.Subject);
    end;
    'props.title':
    begin
      P := Doc.Properties;
      if Writing then
        P.Title := S;
      Result := Esc(P.Title);
    end;
    'props.version':
    begin
      P := Doc.Properties;
      if Writing then
        P.Version := S;
      Result := Esc(P.Version);
    end;
    'props.created':
    begin
      P := Doc.Properties;
      if Writing then
        P.Created := DateOf(S);
      Result := DateText(P.Created);
    end;
    'props.last_printed':
    begin
      P := Doc.Properties;
      if Writing then
        P.LastPrinted := DateOf(S);
      Result := DateText(P.LastPrinted);
    end;
    'props.modified':
    begin
      P := Doc.Properties;
      if Writing then
        P.Modified := DateOf(S);
      Result := DateText(P.Modified);
    end;
    'props.revision':
    begin
      P := Doc.Properties;
      if Writing then
        P.Revision := NumOf(S);
      Result := NumText(P.Revision);
    end;
    'link.address':
      Result := Esc(Link.Address);
    'link.fragment':
      Result := Esc(Link.Fragment);
    'link.url':
      Result := Esc(Link.Url);
    'link.text':
      Result := Esc(Link.Text);
    'link.contains_page_break':
      Result := BoolText(Link.ContainsPageBreak);
  else
    raise Exception.Create('no property ' + Kind + '.' + Name);
  end;
end;

{ is there an object of this kind? }
function Has(const Kind: string): Boolean;
begin
  case Kind of
    'para': Result := Para <> nil;
    'run': Result := Run <> nil;
    'table': Result := Table <> nil;
    'cell': Result := Cell <> nil;
    'row': Result := Row <> nil;
    'column': Result := Column <> nil;
    'section': Result := Section <> nil;
    'header': Result := Header <> nil;
    'style': Result := Style <> nil;
    'latent': Result := Latent <> nil;
    'tab': Result := Tab <> nil;
    'shape': Result := Shape <> nil;
    'comment': Result := Comment <> nil;
    'link': Result := Link <> nil;
    'font': Result := Font <> nil;
    'format': Result := Look <> nil;
    'color': Result := Color <> nil;
  else
    Result := True;
  end;
end;

{ ---- the operations ---- }

procedure Start(ADoc: TWordDocument);
begin
  FreeAndNil(Doc);
  Doc := ADoc;
  Box := Doc.Body;
  Para := nil;
  Run := nil;
  Table := nil;
  Cell := nil;
  Row := nil;
  Column := nil;
  Section := nil;
  Header := nil;
  Style := nil;
  Latent := nil;
  Tab := nil;
  Shape := nil;
  Comment := nil;
  Link := nil;
  Font := nil;
  Look := nil;
  Color := nil;
end;

function Num(I: Integer): Integer;
begin
  Result := StrToInt(F[I]);
end;

procedure SetBody(const Name: string);
var
  Body, Top, N, Next: TWordNode;
  Text, Id: string;
begin
  Text := Bytes(Named(Name, PIECES));
  if System.Pos('LINK', Text) > 0 then
  begin
    Id := Doc.Part.Relations.RelateToAddress(REL_HYPERLINK,
      'http://a.b/c?d=1&e');
    Text := PyStr.Replace(Text, 'LINK', Id);
  end;
  Body := Doc.Body.Element;
  Top := Body.Tree.Parse('<w:body ' +
    WordXml.Declarations(['w', 'r', 'wp', 'a', 'pic']) + '>' + Text +
    '</w:body>');
  Body.ClearExcept('w:sectPr');
  N := Top.FirstElement;
  while N <> nil do
  begin
    Next := N.NextElement;
    Body.InsertInOrder(N, 'w:sectPr');
    N := Next;
  end;
end;

procedure Choose(const Name: string);
begin
  case Name of
    'body': Box := Doc.Body;
    'cell': Box := Cell;
    'comment': Box := Comment;
    'header': Box := Header;
  end;
end;

function Pick(const Kind: string; I: Integer): string;
var
  N: Integer;

  function Good(Count: Integer): Boolean;
  begin
    N := Count;
    Result := I < Count;
  end;

begin
  N := 0;
  case Kind of
    'para':
      if Good(Length(Box.Paragraphs)) then
        Para := Box.Paragraphs[I];
    'table':
      if Good(Length(Box.Tables)) then
        Table := Box.Tables[I];
    'run':
      if Good(Length(Para.Runs)) then
        Run := Para.Runs[I];
    'linkrun':
      if Good(Length(Link.Runs)) then
        Run := Link.Runs[I];
    'link':
      if Good(Length(Para.Hyperlinks)) then
        Link := Para.Hyperlinks[I];
    'row':
      if Good(Length(Table.Rows)) then
        Row := Table.Rows[I];
    'column':
      if Good(Length(Table.Columns)) then
        Column := Table.Columns[I];
    'section':
      if Good(Length(Doc.Sections)) then
        Section := Doc.Sections[I];
    'shape':
      if Good(Length(Doc.InlineShapes)) then
        Shape := Doc.InlineShapes[I];
    'comment':
      if Good(Length(Doc.Comments)) then
        Comment := Doc.Comments[I];
    'tab':
      if Good(Look.TabStops.Count) then
        Tab := Look.TabStops[I];
  end;
  if I < N then
    Result := IntToStr(N)
  else
    Result := 'none';
end;

procedure TakeLook(const Kind, Source: string);
begin
  if Kind = 'format' then
    Look := Style.ParagraphFormat
  else if Source = 'run' then
    Font := Run.Font
  else
    Font := Style.Font;
end;

function CellNumbers(const List: TWordCells): string;
var
  L: TWordNodes;
  I, J: Integer;
begin
  Result := '';
  L := Table.Element.Descendants('w:tc');
  for I := 0 to High(List) do
  begin
    J := 0;
    while L[J] <> List[I].Element do
      Inc(J);
    if I > 0 then
      Result := Result + ' ';
    Result := Result + IntToStr(J);
  end;
end;

{ the text of what a box or a paragraph has }
function Outline(const List: TWordObjects): string;
var
  I: Integer;
  T: TWordTable;
begin
  Result := '';
  for I := 0 to High(List) do
    if List[I] is TWordTable then
    begin
      T := TWordTable(List[I]);
      Result := Result + Format('[%d %d]', [Length(T.Rows),
        Length(T.Columns)]);
    end
    else if List[I] is TWordParagraph then
      Result := Result + '(' + Esc(TWordParagraph(List[I]).Text) + ')'
    else if List[I] is TWordRun then
      Result := Result + '(' + Esc(TWordRun(List[I]).Text) + ')'
    else
      Result := Result + '(' + Esc(TWordHyperlink(List[I]).Text) + ')';
end;

function RunItems: string;
var
  L: TWordRunItems;
  I: Integer;
begin
  Result := '';
  L := Run.Items;
  for I := 0 to High(L) do
    if L[I].Drawing <> nil then
      Result := Result + 'drawing:' + BoolText(L[I].Drawing.HasPicture) +
        ' '
    else if L[I].PageBreak <> nil then
      Result := Result + 'break '
    else
      Result := Result + '(' + Esc(L[I].Text) + ') ';
  Result := Result + BoolText(Run.ContainsPageBreak);
end;

function ImageText: string;
var
  L: TWordRunItems;
  I: Integer;
  P: TWordImage;
begin
  L := Run.Items;
  for I := 0 to High(L) do
    if L[I].Drawing <> nil then
    begin
      P := L[I].Drawing.Image;
      Exit(Format('%s %d %d %d %d', [P.ContentType, P.Width, P.Height,
        P.HorizontalDpi, P.VerticalDpi]));
    end;
  raise EPyIndexError.Create('list index out of range');
end;

function FragmentText(P: TWordParagraph): string;
var
  L: TWordObjects;
  I: Integer;
begin
  if P = nil then
    Exit(' none');
  Result := P.Text + '|' + P.StyleName;
  L := P.Items;
  for I := 0 to High(L) do
    if L[I] is TWordRun then
      Result := Result + '|' + TWordRun(L[I]).Text
    else
      Result := Result + '|' + TWordHyperlink(L[I]).Text;
  Result := ' ' + Esc(Result);
end;

function Fragments(I: Integer): string;
var
  B: TWordPageBreak;
begin
  Result := BoolText(Para.ContainsPageBreak) + ' ' +
    IntToStr(Length(Para.PageBreaks));
  if I > High(Para.PageBreaks) then
    raise EPyIndexError.Create('list index out of range');
  B := Para.PageBreaks[I];
  Result := Result + FragmentText(B.PrecedingFragment);
  Result := Result + FragmentText(B.FollowingFragment);
end;

function StyleList: string;
var
  L: TWordStyleList;
  I: Integer;
begin
  Result := '';
  L := Doc.Styles.Items;
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + L[I].Name + ':' + IntToStr(Ord(L[I].Kind));
  end;
end;

procedure WritePart(const Name, Data: string);
var
  S: TFileStream;
  Path: string;
begin
  Path := OutFolder + '/' + IntToStr(Saved) + '/' + Name;
  ForceDirectories(ExtractFileDir(Path));
  S := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      S.WriteBuffer(Data[1], Length(Data));
  finally
    S.Free;
  end;
end;

{ the names of the parts, with the beginnings of their MD5 sums }
function SavedParts: string;
var
  Z: TZipFile;
  L: TStringArray;
  I: Integer;
  Data: RawByteString;
  H: THashState;
begin
  Result := '';
  Z := TZipFile.CreateFromBytes(PyIO.BytesOf(Doc.SaveData));
  try
    Z.NameList(L);
    for I := 0 to High(L) do
    begin
      Data := PyIO.BytesToRaw(Z.Read(L[I]));
      if OutFolder <> '' then
        WritePart(L[I], Data);
      H := HashLib.Md5(PyIO.BytesOf(Data));
      if I > 0 then
        Result := Result + ' ';
      Result := Result + L[I] + '=' +
        System.Copy(H.HexDigest, 1, 12);
      H.Free;
    end;
  finally
    Z.Free;
  end;
  Inc(Saved);
end;

{ the text of a file as it is written again }
function Parsed(const Hex: string): string;
var
  X: TWordXml;
begin
  Result := 'error';
  X := nil;
  try
    try
      X := TWordXml.Create(Bytes(Hex));
      Result := Esc(X.Root.Xml);
    except
      on E: EWordXmlError do ;
    end;
  finally
    X.Free;
  end;
end;

function Execute: string;
var
  I: Integer;
  D: TWordDocument;
  C: TWordComment;
begin
  Result := 'ok';
  case F[0] of
    'set':
      if Has(F[1]) then
        Result := Prop(F[1], F[2], True, F[3])
      else
        Result := 'nothing';
    'get':
      if Has(F[1]) then
      begin
        Result := '';
        for I := 2 to High(F) - 1 do
        begin
          if I > 2 then
            Result := Result + ' ';
          Result := Result + Prop(F[1], F[I], False, '');
        end;
      end
      else
        Result := 'nothing';
    'load':
      begin
        D := TWordDocument.CreateFromData(Bytes(Named(F[1], PACKAGES)));
        Start(D);
      end;
    'reopen':
      begin
        D := TWordDocument.CreateFromData(Doc.SaveData);
        Start(D);
      end;
    'xml': SetBody(F[1]);
    'box': Choose(F[1]);
    'para': Para := Box.AddParagraph(F[1], F[2]);
    'before': Para := Para.InsertParagraphBefore(F[1], F[2]);
    'heading': Para := Doc.AddHeading(F[1], Num(2));
    'pagebreak': Para := Doc.AddPageBreak;
    'run': Run := Para.AddRun(F[1], F[2]);
    'addtext': Run.AddText(F[1]);
    'addtab': Run.AddTab;
    'break': Run.AddBreak(TWordBreak(Num(1)));
    'clear':
      if F[1] = 'body' then
        Doc.Body.Clear
      else if F[1] = 'para' then
        Para.Clear
      else
        Run.Clear;
    'picture':
      begin
        Shape := Run.AddPictureData(Bytes(Named(F[1], PICTURES)), Num(2),
          Num(3));
        Result := Format('%d %d', [Shape.Width, Shape.Height]);
      end;
    'table': Table := Doc.AddTable(Num(1), Num(2), F[3]);
    'boxtable':
      if Box is TWordCell then
        Table := TWordCell(Box).AddTable(Num(1), Num(2))
      else if Box is TWordBody then
        Table := TWordBody(Box).AddTable(Num(1), Num(2), Num(3))
      else if Box is TWordComment then
        Table := TWordComment(Box).AddTable(Num(1), Num(2), Num(3))
      else
        Table := TWordHeaderFooter(Box).AddTable(Num(1), Num(2), Num(3));
    'pick': Result := Pick(F[1], Num(2));
    'look':
      begin
        if F[1] = 'color' then
        begin
          if F[2] = 'run' then
            Color := Run.Font.Color
          else
            Color := Style.Font.Color;
        end
        else
          TakeLook(F[1], F[2]);
      end;
    'pformat': Look := Para.Format;
    'cell':
      begin
        Cell := Table.Cell(Num(1), Num(2));
        Result := Esc(Cell.Text);
      end;
    'merge':
      Cell := Table.Cell(Num(1), Num(2)).Merge(
        Table.Cell(Num(3), Num(4)));
    'cells':
      case F[1] of
        'row': Result := CellNumbers(Table.RowCells(Num(2)));
        'column': Result := CellNumbers(Table.ColumnCells(Num(2)));
      else
        if Num(2) >= Length(Table.Rows) then
          raise EPyIndexError.Create('list index out of range');
        Result := CellNumbers(Table.Rows[Num(2)].Cells);
      end;
    'addrow':
      begin
        Row := Table.AddRow;
        Result := IntToStr(Row.Index);
      end;
    'addcolumn':
      begin
        Column := Table.AddColumn(Num(1));
        Result := IntToStr(Column.Index);
      end;
    'section': Section := Doc.AddSection(TWordSectionStart(Num(1)));
    'header':
      begin
        case Num(1) of
          0: Header := Section.Header;
          1: Header := Section.Footer;
          2: Header := Section.FirstPageHeader;
          3: Header := Section.FirstPageFooter;
          4: Header := Section.EvenPageHeader;
          5: Header := Section.EvenPageFooter;
        end;
        Result := BoolText(Header.IsLinkedToPrevious);
      end;
    'comment':
      Comment := Doc.AddComment([Para.Runs[Num(1)], Para.Runs[Num(2)]],
        F[3], F[4], F[5]);
    'commentby':
      begin
        C := Doc.CommentById(Num(1));
        if C = nil then
          Result := 'none'
        else
          Result := Esc(C.Text);
      end;
    'style': Style := Doc.Styles[F[1]];
    'addstyle':
      Style := Doc.Styles.Add(F[1], TWordStyleKind(Num(2)),
        F[3] = 'True');
    'delstyle':
      begin
        Style.Delete;
        Style := nil;
        Font := nil;
        Color := nil;
        Look := nil;
      end;
    'hasstyle': Result := BoolText(Doc.Styles.Has(F[1]));
    'default':
      if Doc.Styles.DefaultOf(TWordStyleKind(Num(1))) = nil then
        Result := 'none'
      else
        Result := Doc.Styles.DefaultOf(TWordStyleKind(Num(1))).Name;
    'styles': Result := StyleList;
    'latent': Latent := Doc.Styles.LatentStyles[F[1]];
    'addlatent': Latent := Doc.Styles.LatentStyles.Add(F[1]);
    'dellatent':
      begin
        Latent.Delete;
        Latent := nil;
      end;
    'addstop':
      begin
        Tab := Look.TabStops.Add(StrToInt64(F[1]),
          TWordTabAlignment(Num(2)), TWordTabLeader(Num(3)));
        Result := IntToStr(Look.TabStops.Count);
      end;
    'delstop':
      begin
        Look.TabStops.Delete(Num(1));
        Tab := nil;
      end;
    'clearstops':
      begin
        Look.TabStops.Clear;
        Tab := nil;
      end;
    'items':
      case F[1] of
        'box': Result := Outline(Box.Items);
        'para': Result := Outline(Para.Items);
        'header': Result := Outline(Header.Items);
        'section': Result := Outline(Section.Items);
      end;
    'runitems': Result := RunItems;
    'image': Result := ImageText;
    'fragments': Result := Fragments(Num(1));
    'save': Result := SavedParts;
    'parse': Result := Parsed(F[1]);
  else
    raise Exception.Create('no operation ' + F[0]);
  end;
end;

{ an error as python-docx has it }
function ErrorText(E: Exception): string;
var
  Kind: string;
begin
  if E is EWordSpanError then
    Kind := 'InvalidSpanError'
  else if E is EWordXmlError then
    Kind := 'InvalidXmlError'
  else if E is EWordImageError then
    Exit('image error')
  else if E is EWordFileError then
    Exit('file error')
  else if E is EPyValueError then
    Kind := 'ValueError'
  else if E is EPyKeyError then
    Kind := 'KeyError'
  else if E is EPyIndexError then
    Kind := 'IndexError'
  else
    Kind := E.ClassName;
  Result := Kind + ': ' + Esc(E.Message);
end;

procedure RunRows;
var
  I, J, Number: Integer;
  Text, Expected: string;
  Failed: Boolean;
begin
  Number := -1;
  Failed := False;
  for I := 0 to High(ROWS) do
  begin
    F := PyStr.Split(ROWS[I], #9);
    if F[0] = 'new' then
    begin
      if Number >= 0 then
        Check(not Failed, 'script ' + IntToStr(Number));
      Number := Num(1);
      Failed := False;
      if (ParamCount < 2) or (ParamStr(1) = F[1]) then
        Start(TWordDocument.Create)
      else
        Failed := True;
      if ParamCount > 1 then
        OutFolder := ParamStr(2);
      Continue;
    end;
    { after an error the rest of a script tells nothing }
    if Failed then
      Continue;
    for J := 0 to High(F) - 1 do
      F[J] := Unesc(F[J]);
    Expected := F[High(F)];
    if (System.Pos('ImageError: ', Expected) > 0) or
      (System.Pos('EndOfFileError: ', Expected) > 0) then
      Expected := 'image error';
    try
      Text := Execute;
    except
      on E: Exception do
        Text := ErrorText(E);
    end;
    if (F[0] = 'load') and (Text = 'file error') then
      Failed := (System.Pos('Error', Expected) = 0) and
        (System.Pos('BadZipFile', Expected) = 0)
    else
      Failed := Text <> Expected;
    if Failed then
      CheckStr(Expected, Text, 'script ' + IntToStr(Number) + ' row ' +
        IntToStr(I) + ' ' + PyStr.Replace(ROWS[I], #9, '|'));
    { which does not depend on the row before }
    if F[0] = 'parse' then
      Failed := False;
  end;
  Check(not Failed, 'script ' + IntToStr(Number));
end;

procedure CheckFailure(const FileName: string);
var
  Text: string;
begin
  Text := 'no error';
  try
    TWordDocument.Create(FileName).Free;
  except
    on E: Exception do
      Text := ErrorText(E);
  end;
  CheckStr('file error', Text, 'opening ' + FileName);
end;

{ files, and what python-docx has in another form }
procedure CheckFiles;
var
  Folder: string;
  D: TWordDocument;
  P: TWordParagraph;
  Z: TZipFile;
  S: TWordInlineShape;
begin
  Folder := GetTempFileName('', 'wordx');
  DeleteFile(Folder);
  CreateDir(Folder);
  OutFolder := Folder;
  Saved := 0;
  WritePart('p.png', Bytes(Named('a.png', PICTURES)));
  D := TWordDocument.Create;
  try
    D.AddHeading('Title', 0);
    S := D.AddPicture(Folder + '/0/p.png', WordX.Cm(1));
    CheckInt64(WordX.Cm(1), S.Width, 'width of the picture');
    CheckStr('0/p.png', '0/' + S.Part.Package.PartForImage(
      WordImages.LoadImage(Folder + '/0/p.png')).Image.FileName, 'name');
    P := D.AddParagraph('text');
    P.AddRun('bold').Bold := True;
    P.AddRun('lined').Underline := True;
    P.AddRun('not').Underline := False;
    Check(D.Paragraphs[2] = P, 'always the same object');
    Check(P.Document = D, 'the document of a paragraph');
    D.AddComment([], 'about nothing');
    D.Save(Folder + '/a.docx');
  finally
    D.Free;
  end;
  D := TWordDocument.Create(Folder + '/a.docx');
  try
    CheckInt(3, Length(D.Paragraphs), 'paragraphs');
    CheckStr('textboldlinednot', D.Paragraphs[2].Text, 'text');
    Check(D.Paragraphs[2].Runs[0].Bold = wfInherit, 'not bold');
    Check(D.Paragraphs[2].Runs[1].Bold = wfOn, 'bold');
    Check(D.Paragraphs[2].Runs[2].Underline = ulSingle, 'underlined');
    Check(D.Paragraphs[2].Runs[3].Underline = ulNone, 'not underlined');
    CheckStr('about nothing', D.Comments[0].Text, 'comment');
  finally
    D.Free;
  end;
  { the parts in a folder }
  Z := TZipFile.Create(Folder + '/a.docx');
  try
    Z.ExtractAll(Folder + '/x');
  finally
    Z.Free;
  end;
  D := TWordDocument.Create(Folder + '/x');
  try
    CheckStr('Title', D.Paragraphs[0].Text, 'from a folder');
  finally
    D.Free;
  end;
  CheckFailure(Folder + '/none.docx');
  CheckFailure(Folder + '/0/p.png');
  Shutil.RmTree(Folder);
end;

procedure CheckLengths;
begin
  CheckInt64(914400, WordX.Inches(1), 'Inches');
  CheckInt64(457199, WordX.Inches(0.4999999), 'Inches, cut off');
  CheckInt64(914400, WordX.Cm(2.54), 'Cm');
  CheckInt64(914400, WordX.Mm(25.4), 'Mm');
  CheckInt64(152400, WordX.Pt(12), 'Pt');
  CheckInt64(152400, WordX.Twips(240), 'Twips');
  CheckNear(0.5, WordX.ToInches(457200), 'ToInches', 0);
  CheckNear(1.27, WordX.ToCm(457200), 'ToCm', 0);
  CheckNear(12.7, WordX.ToMm(457200), 'ToMm', 0);
  CheckNear(36, WordX.ToPt(457200), 'ToPt', 0);
end;

begin
  WordX.FixedTime := EncodeDate(2026, 12, 27) + EncodeTime(12, 34, 56, 0);
  CheckLengths;
  RunRows;
  FreeAndNil(Doc);
  CheckFiles;
  Halt(TestFinish);
end.
