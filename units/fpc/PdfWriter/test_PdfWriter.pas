program test_PdfWriter;

{ Draws what src/reportlab_goldens.py draws with reportlab 5.2.0 and
  compares the files, byte for byte. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyStr, Json, TestKit, PdfBasics,
  PdfColors, PdfObjects, PdfFonts, PdfPictures, PdfPageSizes, PdfCanvas,
  PdfStyles, PdfLayout, PdfParagraphs, PdfTables,
  PdfContents;

{$I pdfwriter_goldens.inc}
{$I pdflayout_goldens.inc}

function Bytes(const Hex: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Hex) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + System.Copy(Hex, 2 * I - 1, 2)));
end;

function HexText(const S: string): string;
begin
  Result := PdfBasics.HexOf(S);
end;

function Num(const S: string): Double;
begin
  Result := StrToFloat(S, InvariantFloatSettings);
end;

{ ---- the files ---- }

{ the files are those of reportlab, byte for byte, the compressed one too }
procedure CheckFile(const Name, Actual: string);
var
  I, P, N: Integer;
  Expected: string;

  function Around(const S: string): string;
  begin
    Result := System.Copy(S, P - 60, 130);
  end;

begin
  for I := 0 to High(FILES) do
    if FILES[I].Name = Name then
    begin
      Expected := FILES[I].Data;
      if Expected = Actual then
      begin
        Check(True, 'file ' + Name);
        Exit;
      end;
      N := Length(Expected);
      if Length(Actual) < N then
        N := Length(Actual);
      P := 1;
      while (P <= N) and (Expected[P] = Actual[P]) do
        Inc(P);
      CheckStr(Around(Expected), Around(Actual), 'file ' + Name +
        ' at ' + IntToStr(P));
      Exit;
    end;
  Check(False, 'no golden file ' + Name);
end;

procedure WriteFile(const Name, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

type
  TDraw = procedure(C: TPdfCanvas);

procedure RunFile(const Name: string; Draw: TDraw;
  const Options: TCanvasOptions);
var
  C: TPdfCanvas;
begin
  C := TPdfCanvas.Create('', Options);
  try
    Draw(C);
    CheckFile(Name, C.GetPdfData);
  finally
    C.Free;
  end;
end;

procedure DrawEmpty(C: TPdfCanvas);
begin
  C.ShowPage;
end;

procedure DrawTexts(C: TPdfCanvas);
const
  ALIGNED: array[0..4] of string = ('1.25', '100', '(33)', 'abc',
    '12.5%');
var
  I: Integer;
begin
  C.SetTitle('A title with (brackets)');
  C.SetAuthor('Grüße €');
  C.SetSubject('Ελληνικά');
  C.SetKeywords(['one', 'two']);
  C.SetCreator('test');
  C.DrawString(20, 380, 'Hello, World (1\2)');
  C.SetFont('Times-Roman', 14);
  C.DrawString(20, 360, 'Grüße, 5 € α β ☎ ✈ end');
  C.SetFont('Courier-Bold', 9.5, 11);
  C.DrawRightString(280, 340, 'right side');
  C.DrawCentredString(150, 320, 'in the middle', 2, 1.5, 2);
  C.DrawRightString(280, 300, 'a b c', -1, 0.5, 3);
  C.SetFontSize(12);
  for I := 0 to 4 do
    C.DrawAlignedString(150, 280 - 14 * I, ALIGNED[I]);
  C.SetFont('Symbol', 12);
  C.DrawString(20, 200, 'αβγ');
  C.SetFont('ZapfDingbats', 12);
  C.DrawString(20, 180, '✁✂');
end;

var
  TextX, TextY: Double;

procedure DrawTextObject(C: TPdfCanvas);
var
  T: TPdfText;
begin
  T := C.BeginText(30, 350);
  try
    T.SetFont('Helvetica-Oblique', 11);
    T.TextLine('first line');
    T.SetFillColor(clRed);
    T.TextLines('  three'#10'       lines (x)'#10'    here  ');
    T.MoveCursor(10, 5);
    T.MoveCursor(3, 4.5);
    T.TextOut('some ');
    T.SetRise(4);
    T.SetRise(-3);
    T.TextOut('raised');
    T.SetRise(0);
    T.SetCharSpace(1);
    T.SetWordSpace(2.25);
    T.SetHorizScale(90);
    T.SetLeading(20);
    T.TextLines(['with', '', 'a list']);
    T.SetFillGray(0.5);
    T.SetStrokeColorRGB(0, 0.25, 1);
    T.SetTextRenderMode(1);
    T.SetTextTransform(1, 0.2, -0.2, 1, 40, 100);
    T.TextLine('turned');
    T.SetFillColorCMYK(0.1, 0.2, 0.3, 0.4);
    T.SetFillColor(PdfColors.Rgb(1, 0, 0, 0.5));
    T.SetTextRenderMode(0);
    T.SetXPos(12);
    T.TextOut('done');
    C.DrawText(T);
    TextX := T.X;
    TextY := T.Y;
  finally
    T.Free;
  end;
end;

procedure DrawShapes(C: TPdfCanvas);
var
  P: TPdfPath;
begin
  C.Line(10, 10, 100, 100.5);
  C.Lines([1, 2, 3, 4, 5, 6, 7, 8]);
  C.Grid([10, 20, 30], [40, 50, 60, 70]);
  C.Cross(50, 60, 10, 2);
  C.Bezier(1, 2, 3, 4, 5, 6, 7, 8);
  C.SetLineWidth(0.3);
  C.SetLineCap(1);
  C.SetLineJoin(2);
  C.SetMiterLimit(5);
  C.SetDash([3, 1.5], 2);
  C.Arc(10, 10, 60, 40, 20, 200);
  C.SetDash([]);
  C.Rect(100, 100, 50, 60);
  C.SetStrokeColor('blue');
  C.SetFillColor('#ff8000');
  C.Rect(100, 200, 50, 60, False, True);
  C.Ellipse(10, 200, 60, 260, True, True);
  C.Wedge(60, 200, 100, 240, 30, 300, True, True);
  C.Circle(200, 300, 25.5);
  C.RoundRect(200, 100, 60, 70, 10, True, True);
  C.RoundRect(200, 200, 60, 70, [1, 0, 3, 4]);
  P := C.BeginPath;
  try
    P.MoveTo(10, 300);
    P.LineTo(50, 350);
    P.CurveTo(60, 360, 70, 300, 80, 310);
    P.ArcTo(80, 300, 100, 320, 0, -90);
    P.Close;
    P.Rect(1, 2, 3, 4);
    P.Circle(20, 30, 4);
    C.DrawPath(P, False, True, fmNonZero);
    C.SaveState;
    C.ClipPath(P, False);
    C.RestoreState;
    C.SetFillMode(fmNonZero);
    C.Rect(1, 1, 5, 5, True, True);
    C.DrawPath(P, False, False);
  finally
    P.Free;
  end;
end;

procedure DrawStates(C: TPdfCanvas);
begin
  C.Translate(10, 20);
  C.Translate(5, 5);
  C.Rotate(30);
  C.Scale(2, 0.5);
  C.Rect(0, 0, 10, 10);
  C.Skew(10, 20);
  C.SaveState;
  C.SetFillColorCMYK(0.1, 0, 0.5, 0.25, 0.5);
  C.SetFillAlpha(0.5);
  C.SetStrokeAlpha(0.25);
  C.SetStrokeColorCMYK(0, 1, 0, 0);
  C.SetBlendMode('Multiply');
  C.SetStrokeOverprint(True);
  C.SetFillOverprint(True);
  C.SetOverprintMask(True);
  C.Rect(0, 0, 10, 10, True, True);
  C.RestoreState;
  C.SetFillAlpha(0.5);
  C.SetFillGray(0.25);
  C.SetStrokeGray(0.75, 0.1);
  C.ResetTransforms;
  C.Rect(0, 0, 5, 5);
  C.ShowPage;
  C.SetFillColor(PdfColors.CmykSep(0.8, 0.1, 0, 0, 'MY BLUE', 0.5));
  C.SetStrokeColor(PdfColors.PCmyk(10, 20, 30, 40, 50));
  C.Rect(1, 2, 3, 4, True, True);
  C.SetFillColor(PdfColors.Rgb(0.1, 0.2, 0.3, 0.4), 0.9);
end;

procedure DrawGradients(C: TPdfCanvas);
begin
  C.LinearGradient(10, 10, 200, 300, [clRed, clYellow], []);
  C.LinearGradient(10, 10, 200, 300, [clRed, clYellow, clBlue], [],
    False);
  C.RadialGradient(100, 100, 50, [clRed, clWhite, clBlue],
    [0.1, 0.8, 0.5]);
  C.RadialGradient(100, 100, 50, [PdfColors.Cmyk(1, 0, 0, 0),
    PdfColors.Cmyk(0, 0, 1, 0)], [0, 1]);
  C.LinearGradient(0, 0, 1, 1, [clRed], []);
end;

procedure DrawLinks(C: TPdfCanvas);
begin
  C.BookmarkPage('start');
  C.AddOutlineEntry('Start (here)', 'start', 0, False);
  C.AddOutlineEntry('Übung', 'sub', 1, True);
  C.AddOutlineEntry('deep', 'deep', 2);
  C.AddOutlineEntry('Second', 'second', 0);
  C.Translate(10, 20);
  C.BookmarkHorizontal('sub', 5, 7);
  C.BookmarkHorizontalAbsolute('deep', 200);
  C.LinkAbsolute('to second', 'second', [1, 2, 30, 40]);
  C.LinkRect('rel', 'second', [1, 2, 30, 40], True, 2, clGreen, [3, 2]);
  C.LinkURL('http://example.com/a(b)', [5, 5, 50, 60]);
  C.LinkURL('other.pdf', [5, 5, 50, 60], True, 1, clRed, [], 'GoToR');
  C.TextAnnotation('a note', [10, 10, 20, 20], True);
  C.FreeTextAnnotation('free', '/Helv 12 Tf', [10, 10, 20, 20]);
  C.HighlightAnnotation('high', [10, 10, 20, 20], PdfColors.Rgb(1, 1, 0));
  C.ShowOutline;
  C.ShowPage;
  C.BookmarkPage('second', 'FitR', 1, 2, 3, 4);
  C.BookmarkPage('h', 'FitH', PDF_AUTO, 22);
  C.BookmarkPage('v', 'FitV', 21);
  C.BookmarkPage('x', 'XYZ', 21, 5, PDF_AUTO, PDF_AUTO, 2);
  C.Line(1, 2, 3, 4);
  C.LinkAbsolute('whole page', 'start', []);
  C.LinkAbsolute('h', 'h', [1, 2, 3, 4]);
  C.LinkAbsolute('v', 'v', [1, 2, 3, 4]);
  C.LinkAbsolute('x', 'x', [1, 2, 3, 4]);
end;

procedure DrawPages(C: TPdfCanvas);
begin
  C.SetViewerPreference('HideToolbar', 'true');
  C.SetViewerPreference('PrintScaling', 'None');
  C.AddPageLabel(2, 'ARABIC', 1, 'p-');
  C.AddPageLabel(0, 'ROMAN_LOWER');
  C.AddPageLabel(1, '', 0, 'cover');
  C.DrawString(10, 10, '1');
  C.SetPageTransition('Split', 2, 90, 'V', 'O');
  C.ShowPage;
  C.SetPageTransition('Blinds');
  C.SetPageRotation(90);
  C.SetPageDuration(4);
  C.DrawString(10, 10, '2');
  C.ShowPage;
  C.SetPageTransition;
  C.SetPageSize(500, 200.5);
  C.SetBox('crop', [1, 2, 3, 4]);
  C.SetBox('trimBox', [5, 6, 7, 8.5]);
  C.DrawString(10, 10, '3');
  C.AddPostScriptCommand('%hi', 0);
  C.AddPostScriptCommand('%hi', 1);
  C.AddPostScriptCommand('%ho', 2);
  C.ShowFullScreen;
end;

procedure DrawForms(C: TPdfCanvas);
begin
  C.DrawString(10, 10, 'before');
  C.BeginForm('Stamp', 0, 0, 100, 50);
  C.SetFont('Times-Bold', 20);
  C.DrawString(5, 5, 'stamp');
  C.BeginForm('Inner form');
  C.Rect(1, 1, 2, 2);
  C.EndForm;
  C.DoForm('Inner form');
  C.EndForm;
  C.SaveState;
  C.Translate(20, 200);
  C.DoForm('Stamp');
  C.RestoreState;
  C.ShowPage;
  C.DoForm('Stamp');
end;

procedure DrawTopDown(C: TPdfCanvas);
var
  T: TPdfText;
begin
  C.DrawString(10, 10, 'top');
  T := C.BeginText(20, 30);
  try
    T.TextLines('a'#10'b');
    T.SetTextTransform(1, 2, 3, 4, 5, 6);
    T.TextLine('c');
    C.DrawText(T);
  finally
    T.Free;
  end;
  C.Rect(5, 5, 10, 10);
end;

procedure DrawMarks(C: TPdfCanvas);
begin
  C.DrawString(10, 10, 'marks');
  C.LinkAbsolute('x', 'x', [1, 2, 3, 4]);
  C.BookmarkPage('x');
end;

procedure DrawEnforce(C: TPdfCanvas);
begin
  C.SetFillColor(PdfColors.Cmyk(0.1, 0.2, 0.3, 0.4));
  C.Rect(1, 2, 3, 4, True, True);
end;

procedure DrawTrueType(C: TPdfCanvas);
var
  T: TPdfText;
begin
  C.SetFont('PyGold', 18);
  C.DrawString(20, 300, 'AB Áe €α');
  C.DrawRightString(280, 280, 'Á BA-𝄞');
  C.SetFont('Helvetica', 10);
  C.DrawString(20, 260, 'AB');
  T := C.BeginText(20, 200);
  try
    T.SetFont('PyGold', 10);
    T.TextLine('BAZ');
    T.SetFont('Helvetica', 10);
    T.TextLine('and');
    C.DrawText(T);
  finally
    T.Free;
  end;
end;

procedure DrawCompressed(C: TPdfCanvas);
var
  I: Integer;
  Pic: TPdfPicture;
begin
  C.SetFont('PyGold', 18);
  for I := 0 to 29 do
    C.DrawString(20, 380 - 12 * I, 'AB Áe ' + IntToStr(I));
  Pic := TPdfPicture.CreateFromData(Bytes(PNG_RGB));
  try
    C.DrawImage(Pic, 10, 10);
  finally
    Pic.Free;
  end;
end;

procedure DrawPictures(C: TPdfCanvas);
const
  ANCHORS: array[0..8] of string = ('sw', 's', 'se', 'w', 'c', 'e', 'nw',
    'n', 'ne');
var
  I: Integer;
  Pic: TPdfPicture;
  Data, Name: string;
begin
  for I := 0 to 2 do
  begin
    case I of
      0: Data := JPEG_L;
      1: Data := JPEG_RGB;
    else
      Data := JPEG_CMYK;
    end;
    Name := 'pygold' + IntToStr(I) + '.jpg';
    WriteFile(Name, Bytes(Data));
    C.DrawImage(Name, 10 + 50 * I, 300, 40, 30);
    DeleteFile(Name);
  end;
  WriteFile('pygold.png', Bytes(PNG_RGB));
  C.DrawImageMasked('pygold.png', 10, 10, PDF_AUTO, PDF_AUTO,
    [0, 10, 20, 30, 40, 250]);
  C.DrawImage('pygold.png', 10, 10, PDF_AUTO, PDF_AUTO, 'auto');
  DeleteFile('pygold.png');
  Pic := TPdfPicture.CreateFromData(Bytes(PNG_ALPHA));
  try
    C.DrawImage(Pic, 10, 200, PDF_AUTO, PDF_AUTO, 'auto');
    C.DrawImage(Pic, 50, 200);
    C.DrawImage(Pic, 50, 200, 100, 20, 'auto', True, 'ne');
    for I := 0 to 8 do
    begin
      C.DrawImage(Pic, 100, 100, 50, 60 + I, '', True, ANCHORS[I]);
      C.DrawImage(Pic, 100, 100, -50, 60 + I, '', False, ANCHORS[I],
        True);
    end;
  finally
    Pic.Free;
  end;
end;

procedure CheckFiles;
var
  Plain, O: TCanvasOptions;
begin
  Plain := PdfCanvas.DefaultCanvasOptions;
  Plain.PageSize := PdfPageSizes.PageSize(300, 400);
  Plain.Compression := False;
  Plain.Invariant := True;
  RunFile('empty', @DrawEmpty, Plain);
  RunFile('text', @DrawTexts, Plain);
  RunFile('textobject', @DrawTextObject, Plain);
  RunFile('shapes', @DrawShapes, Plain);
  RunFile('states', @DrawStates, Plain);
  RunFile('gradients', @DrawGradients, Plain);
  O := Plain;
  O.Lang := 'en-GB';
  RunFile('links', @DrawLinks, O);
  RunFile('pages', @DrawPages, Plain);
  RunFile('forms', @DrawForms, Plain);
  O := Plain;
  O.BottomUp := False;
  RunFile('topdown', @DrawTopDown, O);
  O := Plain;
  O.HasCropMarks := True;
  RunFile('cropmarks', @DrawMarks, O);
  O := Plain;
  O.EnforceColorSpace := csCmyk;
  RunFile('enforce', @DrawEnforce, O);
  RunFile('truetype', @DrawTrueType, Plain);
  O := Plain;
  O.Compression := True;
  RunFile('compressed', @DrawCompressed, O);
  RunFile('pictures', @DrawPictures, Plain);
end;

{ ---- whole documents ---- }

type
  { a paragraph for the table of contents }
  THeading = class(TParagraph)
  public
    Level: Integer;
    Title, Key: string;
  end;

  TTestDoc = class(TSimpleDoc)
  protected
    procedure AfterFlowable(F: TFlowable); override;
  end;

  { builds the documents of src/reportlab_layout_goldens.py }
  TStoryReader = class
  private
    FLines: TStringArray;
    FAt: Integer;
    FMulti: Boolean;
    procedure OnPage(C: TPdfCanvas; Doc: TDocTemplate);
    procedure Dot(C: TPdfCanvas; const Kind, Name, ALabel: string;
      X, Y: Double);
    function Make(const F: TStringArray): TFlowable;
    function Block: TFlowables;
    function MakeList(const F: TStringArray): TFlowable;
    function MakeTable(const F: TStringArray): TFlowable;
    procedure SetDocument(Doc: TDocTemplate; const F: TStringArray);
    procedure AddTemplate(Doc: TDocTemplate; const F: TStringArray);
  public
    constructor Create(const Spec: string);
    function Build: string;
  end;

procedure TTestDoc.AfterFlowable(F: TFlowable);
var
  H: THeading;
begin
  if not (F is THeading) then
    Exit;
  H := THeading(F);
  if H.Key <> '' then
    Canvas.BookmarkPage(H.Key);
  Notify('TOCEntry', H.Level, H.Title, Page, H.Key);
end;

function PageWithP(Page: Integer): string;
begin
  Result := 'p. ' + IntToStr(Page);
end;

constructor TStoryReader.Create(const Spec: string);
begin
  inherited Create;
  FLines := PyStr.Split(Spec, #10);
end;

procedure TStoryReader.Dot(C: TPdfCanvas; const Kind, Name,
  ALabel: string; X, Y: Double);
begin
  if (Kind = 'onDraw') and (Name = 'dot') then
    C.Circle(X, Y, Length(ALabel));
end;

procedure TStoryReader.OnPage(C: TPdfCanvas; Doc: TDocTemplate);
begin
  if Doc.Page > 40 then
    raise Exception.Create('too many pages');
  C.SetNamedCallback('dot', @Dot);
  if Doc.Page = 1 then
    C.BookmarkPage('here');
  C.DrawString(5, 5, 'Page ' + IntToStr(Doc.Page));
end;

procedure Unknown(const S: string);
begin
  raise Exception.Create('the test does not know ' + S);
end;

function PStyle(const Spec: string): TParagraphStyle;
var
  L, P: TStringArray;
  I, J: Integer;
  K, V: string;
  D: array of Double;
begin
  Result := PdfStyles.DefaultParagraphStyle;
  L := PyStr.Split(Spec, ';');
  for I := 0 to High(L) do
  begin
    J := Pos('=', L[I]);
    if J = 0 then
      Continue;
    K := System.Copy(L[I], 1, J - 1);
    V := System.Copy(L[I], J + 1, MaxInt);
    case K of
      'fontName': Result.FontName := V;
      'fontSize': Result.FontSize := Num(V);
      'leading': Result.Leading := Num(V);
      'alignment': Result.Alignment := PdfStyles.ParseAlign(V);
      'leftIndent': Result.LeftIndent := Num(V);
      'rightIndent': Result.RightIndent := Num(V);
      'firstLineIndent': Result.FirstLineIndent := Num(V);
      'spaceBefore': Result.SpaceBefore := Num(V);
      'spaceAfter': Result.SpaceAfter := Num(V);
      'autoLeading': Result.AutoLeading := V;
      'textColor': Result.TextColor := PdfColors.ToColor(V);
      'backColor': Result.BackColor := PdfColors.ToColor(V);
      'borderColor': Result.BorderColor := PdfColors.ToColor(V);
      'borderWidth': Result.BorderWidth := Num(V);
      'borderRadius': Result.BorderRadius := Num(V);
      'borderPadding':
        begin
          P := PyStr.Split(V, ' ');
          D := nil;
          SetLength(D, Length(P));
          for J := 0 to High(P) do
            D[J] := Num(P[J]);
          Result.BorderPadding := PdfStyles.Padding(D);
        end;
      'allowWidows': Result.AllowWidows := V = '1';
      'allowOrphans': Result.AllowOrphans := V = '1';
      'textTransform': Result.TextTransform := V;
      'endDots': Result.EndDots := V;
      'splitLongWords': Result.SplitLongWords := V = '1';
      'justifyLastLine': Result.JustifyLastLine := StrToInt(V);
      'justifyBreaks': Result.JustifyBreaks := V = '1';
      'spaceShrinkage': Result.SpaceShrinkage := Num(V);
      'underlineWidth': Result.UnderlineWidth := V;
      'underlineOffset': Result.UnderlineOffset := V;
      'underlineColor': Result.UnderlineColor := PdfColors.ToColor(V);
      'strikeColor': Result.StrikeColor := PdfColors.ToColor(V);
      'strikeWidth': Result.StrikeWidth := V;
      'strikeOffset': Result.StrikeOffset := V;
      'strikeGap': Result.StrikeGap := V;
      'linkUnderline': Result.LinkUnderline := V = '1';
      'bulletIndent': Result.BulletIndent := Num(V);
      'bulletAnchor': Result.BulletAnchor := V;
      'keepWithNext': Result.KeepWithNext := V = '1';
      'pageBreakBefore': Result.PageBreakBefore := V = '1';
      'frameBreakBefore': Result.FrameBreakBefore := V = '1';
    else
      Unknown(K);
    end;
  end;
end;

function LStyle(const Spec: string): TListStyle;
var
  L: TStringArray;
  I, J: Integer;
  K, V: string;
begin
  Result := PdfStyles.DefaultListStyle;
  L := PyStr.Split(Spec, ';');
  for I := 0 to High(L) do
  begin
    J := Pos('=', L[I]);
    if J = 0 then
      Continue;
    K := System.Copy(L[I], 1, J - 1);
    V := System.Copy(L[I], J + 1, MaxInt);
    case K of
      'leftIndent': Result.LeftIndent := Num(V);
      'rightIndent': Result.RightIndent := Num(V);
      'bulletAlign': Result.BulletAlign := V;
      'bulletType': Result.BulletType := V;
      'bulletColor': Result.BulletColor := PdfColors.ToColor(V);
      'bulletFontSize': Result.BulletFontSize := Num(V);
      'bulletOffsetY': Result.BulletOffsetY := Num(V);
      'bulletFormat': Result.BulletFormat := V;
      'bulletDir': Result.BulletRight := V = 'rtl';
      'bulletDedent':
        if V = 'auto' then
          Result.BulletDedent := PDF_AUTO
        else
          Result.BulletDedent := Num(V);
      'start': Result.Start := PyStr.Split(V, ' ');
      'spaceBefore': Result.SpaceBefore := Num(V);
      'spaceAfter': Result.SpaceAfter := Num(V);
    else
      Unknown(K);
    end;
  end;
end;

function NumOrAuto(const S: string): Double;
begin
  Result := PDF_AUTO;
  if S <> '' then
    Result := Num(S);
end;

function TStoryReader.Block: TFlowables;
var
  F: TStringArray;
begin
  Result := nil;
  while FAt < Length(FLines) do
  begin
    F := PyStr.Split(FLines[FAt], '|');
    Inc(FAt);
    if F[0] = '}' then
      Break;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Make(F);
  end;
end;

function TStoryReader.MakeList(const F: TStringArray): TFlowable;
var
  L: TListFlowable;
  G: TStringArray;
  It: TListItem;
begin
  L := TListFlowable.Create(LStyle(F[1]));
  Result := L;
  while FAt < Length(FLines) do
  begin
    G := PyStr.Split(FLines[FAt], '|');
    Inc(FAt);
    if G[0] = '}' then
      Break;
    if G[0] <> 'item' then
    begin
      L.Add(Make(G));
      Continue;
    end;
    It := L.AddItem(Block);
    It.Value := G[1];
    It.HasStyle := G[2] <> '';
    if It.HasStyle then
      It.Style := LStyle(G[2]);
  end;
end;

function NumList(const S: string): TDoubles;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  P := PyStr.Split(S, ' ');
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    if P[I] = 'auto' then
      Result[I] := PDF_AUTO
    else
      Result[I] := Num(P[I]);
end;

function ColorOrNone(const S: string): TPdfColor;
begin
  if S = 'None' then
    Result := PdfColors.NoColor
  else
    Result := PdfColors.ToColor(S);
end;

function ColorList(const P: TStringArray; First: Integer):
  TPdfColorArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(P) - First);
  for I := First to High(P) do
    Result[I - First] := ColorOrNone(P[I]);
end;

{ one order for the style of a table }
procedure TableOrder(T: TTableOrders; const F: TStringArray);
var
  P: TStringArray;
  C0, R0, C1, R1: Integer;
  Op: string;
  Space: Double;
  N: TDoubles;

  function Row(const S: string): Integer;
  begin
    case S of
      'sf': Result := ROW_SPLIT_FIRST;
      'sl': Result := ROW_SPLIT_LAST;
      'si': Result := ROW_IN_SPLIT_START;
      'se': Result := ROW_IN_SPLIT_END;
    else
      Result := StrToInt(S);
    end;
  end;

begin
  Op := F[1];
  P := PyStr.Split(F[2], ',');
  C0 := StrToInt(P[0]);
  R0 := Row(P[1]);
  C1 := StrToInt(P[2]);
  R1 := Row(P[3]);
  case Op of
    'SPAN', 'NOSPLIT':
      T.Add(Op, C0, R0, C1, R1);
    'FONT':
      if Length(F) = 4 then
        T.Add(Op, C0, R0, C1, R1, F[3])
      else if Length(F) = 5 then
        T.Add(Op, C0, R0, C1, R1, F[3], Num(F[4]))
      else
        T.Add(Op, C0, R0, C1, R1, F[3], Num(F[4]), Num(F[5]));
    'FONTNAME', 'ALIGN', 'VALIGN', 'HREF', 'DESTINATION':
      T.Add(Op, C0, R0, C1, R1, F[3]);
    'TEXTCOLOR':
      T.Add(Op, C0, R0, C1, R1, ColorOrNone(F[3]));
    'ROWBACKGROUNDS', 'COLBACKGROUNDS':
      T.Add(Op, C0, R0, C1, R1, ColorList(PyStr.Split(F[3], ' '), 0));
    'BACKGROUND':
      begin
        P := PyStr.Split(F[3], ' ');
        if P[0] = 'LINEARGRADIENT' then
          T.AddLinearGradient(C0, R0, C1, R1, Num(P[1]), Num(P[2]),
            Num(P[3]), Num(P[4]), ColorList(P, 6), P[5] = '1')
        else if P[0] = 'RADIALGRADIENT' then
          T.AddRadialGradient(C0, R0, C1, R1, Num(P[1]), Num(P[2]),
            Num(P[3]), P[4], ColorList(P, 6), P[5] = '1')
        else if Length(P) > 1 then
          T.Add(Op, C0, R0, C1, R1, P[0], ColorList(P, 1))
        else
          T.Add(Op, C0, R0, C1, R1, ColorOrNone(P[0]));
      end;
    'LEADING', 'FONTSIZE', 'LEFTPADDING', 'RIGHTPADDING', 'TOPPADDING',
    'BOTTOMPADDING':
      T.Add(Op, C0, R0, C1, R1, Num(F[3]));
  else
    N := NumList(F[6]);
    Space := NumOrAuto(F[9]);
    if N = nil then
      T.Add(Op, C0, R0, C1, R1, Num(F[3]), ColorOrNone(F[4]),
        StrToInt(F[5]), StrToInt(F[7]), StrToInt(F[8]), Space)
    else
      T.AddDashed(Op, C0, R0, C1, R1, Num(F[3]), ColorOrNone(F[4]), N,
        StrToInt(F[5]), StrToInt(F[7]), StrToInt(F[8]), Space);
  end;
end;

function TStoryReader.MakeTable(const F: TStringArray): TFlowable;
var
  T: TTable;
  S: TTableStyle;
  G, P: TStringArray;
  I, J: Integer;
  K, V: string;
  N: TDoubles;
begin
  T := TTable.Create(StrToInt(F[1]), StrToInt(F[2]));
  Result := T;
  P := PyStr.Split(F[3], ' ');
  case Length(P) of
    1: T.SetColWidths([P[0]]);
    2: T.SetColWidths([P[0], P[1]]);
    3: T.SetColWidths([P[0], P[1], P[2]]);
  else
    T.SetColWidths([P[0], P[1], P[2], P[3]]);
  end;
  T.SetRowHeights(NumList(F[4]));
  P := PyStr.Split(F[5], ';');
  for I := 0 to High(P) do
  begin
    J := Pos('=', P[I]);
    if J = 0 then
      Continue;
    K := System.Copy(P[I], 1, J - 1);
    V := System.Copy(P[I], J + 1, MaxInt);
    case K of
      'repeatRows':
        if Pos(' ', V) > 0 then
        begin
          G := PyStr.Split(V, ' ');
          SetLength(T.RepeatRowList, Length(G));
          for J := 0 to High(G) do
            T.RepeatRowList[J] := StrToInt(G[J]);
        end
        else
          T.RepeatRows := StrToInt(V);
      'splitInRow': T.SplitInRow := Num(V);
      'splitByRow': T.SplitByRow := V = '1';
      'hAlign': T.HAlign := PdfStyles.ParseAlign(V);
      'cornerRadii': T.SetCornerRadii(NumList(V));
      'minRowHeights': T.MinRowHeights := NumList(V);
      'longTableOptimize': T.LongTable := V = '1';
      'spaceBefore': T.SpaceBefore := Num(V);
      'spaceAfter': T.SpaceAfter := Num(V);
      'rowSplitRange':
        begin
          N := NumList(V);
          T.SetRowSplitRange(Round(N[0]), Round(N[1]));
        end;
      'shadow':
        begin
          G := PyStr.Split(V, ' ');
          T.SetShadow(Num(G[0]), Num(G[1]), ColorOrNone(G[2]),
            ColorOrNone(G[3]), StrToInt(G[4]));
        end;
    else
      Unknown(K);
    end;
  end;
  S := TTableStyle.Create;
  try
    while FAt < Length(FLines) do
    begin
      G := PyStr.Split(FLines[FAt], '|');
      Inc(FAt);
      if G[0] = '}' then
        Break;
      case G[0] of
        'o': TableOrder(S, G);
        'c': T[StrToInt(G[1]), StrToInt(G[2])] :=
          StringReplace(G[3], '~', #10, [rfReplaceAll]);
      else
        T.Put(StrToInt(G[1]), StrToInt(G[2]), Block);
      end;
    end;
    T.SetStyle(S);
  finally
    S.Free;
  end;
end;

function TStoryReader.Make(const F: TStringArray): TFlowable;
const
  KINDS: array[0..2] of string = ('direct', 'percentage',
    'proportional');
  MODES: array[TOverflowMode] of string = ('error', 'overflow', 'shrink',
    'truncate');
var
  R: TRule;
  I: Integer;
  M: TOverflowMode;
  Inside: TFlowables;
  H: THeading;
  C: TTableOfContents;
  P: TStringArray;
begin
  Result := nil;
  case F[0] of
    'h':
      begin
        H := THeading.Create(F[2], PStyle(F[3]));
        H.Level := StrToInt(F[1]);
        H.Title := F[2];
        H.Key := F[4];
        Result := H;
      end;
    'toc':
      begin
        C := TTableOfContents.Create;
        C.DotsMinLevel := StrToInt(F[1]);
        if F[2] <> '' then
          C.PageFormat := @PageWithP;
        P := PyStr.Split(F[3], '/');
        SetLength(C.LevelStyles, Length(P));
        for I := 0 to High(P) do
          C.LevelStyles[I] := PStyle(P[I]);
        FMulti := True;
        Result := C;
      end;
    'p': Result := TParagraph.Create(F[3], PStyle(F[1]), F[2]);
    'pre': Result := TPreformatted.Create(StringReplace(F[2], '~', #10,
      [rfReplaceAll]), PStyle(F[1]));
    'sp': Result := TSpacer.Create(Num(F[1]), Num(F[2]));
    'pb': Result := TPageBreak.Create(F[1]);
    'pbne': Result := TPageBreakIfNotEmpty.Create(F[1]);
    'cond': Result := TCondPageBreak.Create(Num(F[1]));
    'nat': Result := TNotAtTopPageBreak.Create;
    'rule':
      begin
        R := TRule.Create(0, Num(F[2]));
        if F[1][Length(F[1])] = '%' then
          R.Percent := Num(System.Copy(F[1], 1, Length(F[1]) - 1))
        else
          R.Width := Num(F[1]);
        R.Color := PdfColors.ToColor(F[3]);
        R.HAlign := PdfStyles.ParseAlign(F[4]);
        Result := R;
      end;
    'anchor': Result := TAnchor.Create(F[1]);
    'indent': Result := TIndenter.Create(Num(F[1]), Num(F[2]));
    'fb': Result := TFrameBreak.Create(F[1]);
    'nf': Result := TNextFrame.Create(F[1]);
    'npt': Result := TNextPageTemplate.Create(PyStr.Split(F[1], ','));
    'img':
      for I := 0 to High(KINDS) do
        if KINDS[I] = F[3] then
        begin
          Result := TPictureFlowable.CreateFrom(
            TPdfPicture.CreateFromData(Bytes(STORY_PNG)),
            NumOrAuto(F[1]), NumOrAuto(F[2]), TPictureKind(I));
          Result.HAlign := PdfStyles.ParseAlign(F[4]);
        end;
    'kt': Result := TKeepTogether.Create(Block);
    'kif':
      begin
        Inside := Block;
        for M := Low(M) to High(M) do
          if MODES[M] = F[3] then
            Result := TKeepInFrame.Create(Num(F[1]), Num(F[2]), Inside,
              M);
      end;
    'list': Result := MakeList(F);
    'table': Result := MakeTable(F);
  end;
  if Result = nil then
    Unknown(F[0]);
end;

procedure TStoryReader.SetDocument(Doc: TDocTemplate;
  const F: TStringArray);
var
  M: TStringArray;
begin
  Doc.Options.PageSize := PdfPageSizes.PageSize(Num(F[1]), Num(F[2]));
  Doc.Options.Compression := False;
  Doc.Options.Invariant := True;
  M := PyStr.Split(F[3], ',');
  Doc.LeftMargin := Num(M[0]);
  Doc.RightMargin := Num(M[1]);
  Doc.TopMargin := Num(M[2]);
  Doc.BottomMargin := Num(M[3]);
  Doc.ShowBoundary := F[4] = '1';
  Doc.Title := 'T';
  Doc.Author := 'A';
end;

procedure TStoryReader.AddTemplate(Doc: TDocTemplate;
  const F: TStringArray);
var
  L, N: TStringArray;
  I: Integer;
  Frames: array of TFrame;
  T: TPageTemplate;
begin
  L := PyStr.Split(F[3], ';');
  Frames := nil;
  SetLength(Frames, Length(L));
  for I := 0 to High(L) do
  begin
    N := PyStr.Split(L[I], ',');
    Frames[I] := TFrame.Create(Num(N[0]), Num(N[1]), Num(N[2]),
      Num(N[3]), N[4]);
  end;
  T := Doc.AddPageTemplate(TPageTemplate.Create(F[1], Frames));
  T.AutoNext := F[2];
  T.OnPage := @OnPage;
end;

function TStoryReader.Build: string;
var
  Doc: TDocTemplate;
  Simple: TSimpleDoc;
  Story: TStory;
  L: TFlowables;
  I: Integer;
begin
  PdfStyles.Sequencer.Clear;
  Doc := nil;
  Story := TStory.Create;
  try
    FAt := 1;
    if (Length(FLines) > 1) and (System.Copy(FLines[1], 1, 4) = 'tpl|')
      then
      Doc := TDocTemplate.Create
    else
    begin
      Simple := TTestDoc.Create;
      Simple.OnFirstPage := @OnPage;
      Simple.OnLaterPages := @OnPage;
      Doc := Simple;
    end;
    SetDocument(Doc, PyStr.Split(FLines[0], '|'));
    while (FAt < Length(FLines)) and
      (System.Copy(FLines[FAt], 1, 4) = 'tpl|') do
    begin
      AddTemplate(Doc, PyStr.Split(FLines[FAt], '|'));
      Inc(FAt);
    end;
    L := Block;
    for I := 0 to High(L) do
      Story.Add(L[I]);
    if FMulti then
      Doc.MultiBuild(Story)
    else
      Doc.Build(Story);
    Result := Doc.Data;
  finally
    Story.Free;
    Doc.Free;
  end;
end;

procedure CheckStories;
var
  I: Integer;
  R: TStoryReader;
  Actual, Dir: string;
begin
  Dir := GetEnvironmentVariable('PDFWRITER_DUMP');
  WriteFile('pygold.png', Bytes(STORY_PNG));
  try
    for I := 0 to High(STORIES) do
    begin
      { with a name as argument only this one }
      if (ParamCount > 0) and (ParamStr(1) <> STORIES[I].Name) then
        Continue;
      R := TStoryReader.Create(STORIES[I].Spec);
      try
        try
          Actual := R.Build;
          if Dir <> '' then
            WriteFile(Dir + '/' + STORIES[I].Name + '.pas.pdf', Actual);
          Actual := PdfBasics.Md5Hex(Actual);
        except
          on E: EPyError do
          begin
            Actual := E.ClassName;
            if Actual = 'ELayoutError' then
              Actual := 'error: LayoutError'
            else
              Actual := 'error: ' + System.Copy(Actual, 4, MaxInt);
            if Dir <> '' then
              WriteFile(Dir + '/' + STORIES[I].Name + '.pas.pdf',
                Actual + #10 + E.Message);
          end;
        end;
        CheckStr(STORIES[I].Sum, Actual, 'document ' + STORIES[I].Name);
      finally
        R.Free;
      end;
    end;
  finally
    DeleteFile('pygold.png');
  end;
end;

{ ---- the rows ---- }

{ one byte of the packed pixels is wrong }
procedure CheckDamagedPng;
var
  Data, Msg: string;
begin
  Data := Bytes(PNG_RGB);
  { the first block after the name and the head of zlib }
  Data[Pos('IDAT', Data) + 6] := #7;
  Msg := '';
  try
    TPdfPicture.CreateFromData(Data).Free;
  except
    on E: EPdfError do
      Msg := E.Message;
  end;
  CheckStr('Error -3 while decompressing data: invalid block type', Msg,
    'a damaged PNG file');
end;

procedure CheckPng(const F: TStringArray);
var
  Pic: TPdfPicture;
begin
  Pic := TPdfPicture.CreateFromData(Bytes(F[2]));
  try
    CheckStr(F[3] + 'x' + F[4], IntToStr(Pic.Width) + 'x' +
      IntToStr(Pic.Height), 'png size ' + F[1]);
    CheckStr(F[5], Pic.Mode, 'png mode ' + F[1]);
    CheckStr(F[6], HexText(Pic.Pixels), 'png pixels ' + F[1]);
    CheckStr(F[7], HexText(Pic.Alpha), 'png alpha ' + F[1]);
  finally
    Pic.Free;
  end;
end;

var
  Counters: TSequencer;
  Sheet: TStyleSheet;

function SampleColor(I: Integer): TPdfColor;
begin
  case I of
    0: Result := PdfColors.Rgb(0.2, 0.4, 0.6);
    1: Result := PdfColors.Rgb(1, 0, 0, 0.5);
    2: Result := PdfColors.Rgb(0.3, 0.3, 0.3);
    3: Result := PdfColors.Cmyk(0.1, 0.2, 0.3, 0.4);
    4: Result := PdfColors.Cmyk(0, 1, 0, 0, 'Hot', 0.7);
    5: Result := PdfColors.PCmyk(100, 65, 0, 30);
    6: Result := PdfColors.PCmyk(10, 20, 30, 40, 50, 'S');
    7: Result := PdfColors.CmykSep(0, 0.5, 1, 0, 'Gold', 0.5);
  else
    Result := PdfColors.PCmykSep(0, 50, 100, 0, 'Gold');
  end;
end;

function RuleOf(const Name: string): TColorSpaceRule;
begin
  case Name of
    'RGB': Result := csRgb;
    'CMYK': Result := csCmyk;
    'SEP': Result := csSep;
    'SEP_BLACK': Result := csSepBlack;
  else
    Result := csSepCmyk;
  end;
end;

{ one result as a text; the rows with several numbers give them with tabs
  in between }
function SmallResult(const F: TStringArray): string;
var
  C, D: TPdfColor;
  Many: TPdfColorArray;
  X, Y, Z, W: Double;
  S: TParagraphStyle;
  P: TPageSize;
  I: Integer;

  function Join4(const Texts: array of string): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 0 to High(Texts) do
    begin
      if K > 0 then
        Result := Result + #9;
      Result := Result + Texts[K];
    end;
  end;

  function N(V: Double): string;
  begin
    Result := Json.PythonFloatRepr(V);
  end;

begin
  Result := '';
  C := PdfColors.NoColor;
  D := C;
  case F[0] of
    'repr', 'hexval', 'bw', 'alpha', 'whiter', 'blacker', 'mix', 'dist',
    'same', 'cdist', 'fader', 'enforce':
      C := SampleColor(StrToInt(F[1]));
  end;
  case F[0] of
    'mix', 'dist', 'same', 'cdist': D := SampleColor(StrToInt(F[2]));
  end;
  case F[0] of
    'color': Result := PdfColors.ColorRepr(PdfColors.ToColor(F[1]));
    'hex': Result := PdfColors.ColorRepr(
      PdfColors.HexColor(StrToInt64(F[1]), F[2] = '1'));
    'repr': Result := PdfColors.ColorRepr(C);
    'hexval': Result := PdfColors.HexVal(C) + #9 + PdfColors.HexValA(C);
    'bw': Result := PdfColors.ColorRepr(PdfColors.BlackAndWhite(C));
    'alpha': Result := PdfColors.ColorRepr(PdfColors.WithAlpha(C, 0.25));
    'whiter': Result := PdfColors.ColorRepr(PdfColors.Whiter(C, 0.3));
    'blacker': Result := PdfColors.ColorRepr(PdfColors.Blacker(C, 0.3));
    'mix': Result := PdfColors.ColorRepr(
      PdfColors.LinearlyInterpolated(C, D, 1, 5, 2));
    'dist': Result := N(PdfColors.ColorDistance(C, D));
    'cdist': Result := N(PdfColors.CmykDistance(C, D));
    'same': Result := IntToStr(Ord(PdfColors.SameColor(C, D)));
    'fader':
      begin
        Many := PdfColors.Fader(C, 4, F[2] = '1');
        for I := 0 to High(Many) do
        begin
          if I > 0 then
            Result := Result + '/';
          Result := Result + PdfColors.ColorRepr(Many[I]);
        end;
      end;
    'enforce': Result := PdfColors.ColorRepr(
      PdfColors.Enforce(RuleOf(F[2]), C));
    'rgb2cmyk':
      begin
        PdfColors.RgbToCmyk(Num(F[1]), Num(F[2]), Num(F[3]), X, Y, Z, W);
        Result := Join4([N(X), N(Y), N(Z), N(W)]);
      end;
    'hsl2rgb':
      begin
        PdfColors.HslToRgb(Num(F[1]), Num(F[2]), Num(F[3]), X, Y, Z);
        Result := Join4([N(X), N(Y), N(Z)]);
      end;
    'cmyk2rgb':
      begin
        PdfColors.CmykToRgb(Num(F[1]), Num(F[2]), Num(F[3]), Num(F[4]),
          X, Y, Z);
        Result := Join4([N(X), N(Y), N(Z)]);
      end;
    'describe': Result := PdfColors.Describe(
      PdfColors.Rgb(Num(F[1]), Num(F[2]), Num(F[3])));
    'size':
      begin
        P := PdfPageSizes.SizeByName(F[1]);
        if F[2] = 'landscape' then
          P := PdfPageSizes.Landscape(P)
        else
          P := PdfPageSizes.Portrait(P);
        Result := N(P.Width) + #9 + N(P.Height);
      end;
    'length': Result := N(PdfPageSizes.ToLength(F[1]));
    'number': Result := PdfStyles.FormatNumber(F[1], StrToInt(F[2]));
    'sheet':
      begin
        S := Sheet[F[1]];
        Result := Join4([S.Name, S.FontName, N(S.FontSize), N(S.Leading),
          N(S.LeftIndent), N(S.FirstLineIndent),
          IntToStr(Ord(S.Alignment = alCenter)),
          N(S.SpaceBefore), N(S.SpaceAfter), N(S.BulletIndent),
          N(S.BulletFontSize)]);
      end;
  end;
end;

{ the counters go on from row to row }
function CounterResult(const Op, A: string): string;
var
  V: TStringArray;
begin
  Result := '';
  V := PyStr.Split(A, ',');
  case Op of
    'n': Result := IntToStr(Counters.Next(A));
    't': Result := IntToStr(Counters.This(A));
    'N': Result := Counters.NextText(A);
    'T': Result := Counters.ThisText(A);
    'd': Counters.SetDefaultCounter(A);
    'f': Counters.SetFormat(V[0], V[1]);
    'c': Counters.Chain(V[0], V[1]);
    'r':
      if Length(V) > 1 then
        Counters.Reset(V[0], StrToInt(V[1]))
      else
        Counters.Reset(A);
    'F': Result := Counters.Format(A);
  end;
end;

procedure CheckSmall(const F: TStringArray);
var
  Got, Want, What: string;
  I, First: Integer;
begin
  case F[0] of
    'color', 'repr', 'hexval', 'bw', 'alpha', 'whiter', 'blacker',
    'length', 'sheet': First := 2;
    'hex', 'mix', 'dist', 'cdist', 'same', 'fader', 'enforce', 'size',
    'number': First := 3;
    'rgb2cmyk', 'hsl2rgb', 'describe': First := 4;
    'cmyk2rgb': First := 5;
  else
    Check(False, 'unknown row ' + F[0]);
    Exit;
  end;
  What := '';
  for I := 0 to First - 1 do
    What := What + F[I] + ' ';
  Want := '';
  for I := First to High(F) do
  begin
    if I > First then
      Want := Want + #9;
    Want := Want + F[I];
  end;
  try
    Got := SmallResult(F);
  except
    on E: Exception do
    begin
      { the kinds of the errors are not all the same }
      Got := 'error';
      if PyStr.StartsWith(Want, 'error: ') then
        Want := 'error';
    end;
  end;
  { an int or a float there }
  Want := PyStr.Replace(Want, 'alpha=1.0)', 'alpha=1)');
  CheckStr(Want, Got, What);
end;

procedure CheckNames(const Expected: string);
var
  L: TStringList;
  Names: TStringArray;
  I: Integer;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := True;
    L.UseLocale := False;
    Names := PdfColors.ColorNames;
    for I := 0 to High(Names) do
      L.Add(Names[I]);
    L.Sort;
    L.Delimiter := ' ';
    CheckStr(Expected, L.DelimitedText, 'the names of the colours');
  finally
    L.Free;
  end;
end;

procedure CheckRows;
var
  I: Integer;
  F: TStringArray;
begin
  for I := 0 to High(ROWS) do
  begin
    F := PyStr.Split(ROWS[I], #9);
    case F[0] of
      'fontwidth':
        CheckNear(Num(F[2]), PdfFonts.StringWidth('AB e€α𝄞Z-',
          'Fmt' + F[1], 10), 'width with cmap ' + F[1], 1E-9);
      'png': CheckPng(F);
      'textat':
        begin
          CheckNear(Num(F[1]), TextX, 'x of the text', 1E-9);
          CheckNear(Num(F[2]), TextY, 'y of the text', 1E-9);
        end;
      'names': CheckNames(F[1]);
      'seq': CheckStr(F[3], CounterResult(F[1], F[2]),
        'counter ' + F[1] + ' ' + F[2]);
    else
      CheckSmall(F);
    end;
  end;
end;

procedure RegisterFonts;
begin
  PdfFonts.RegisterFont(TTrueTypeFont.CreateFromData('PyGold',
    Bytes(FONT_HEX)));
  PdfFonts.RegisterFont(TTrueTypeFont.CreateFromData('Fmt0',
    Bytes(FONT_HEX_0)));
  PdfFonts.RegisterFont(TTrueTypeFont.CreateFromData('Fmt4',
    Bytes(FONT_HEX_4)));
  PdfFonts.RegisterFont(TTrueTypeFont.CreateFromData('Fmt6',
    Bytes(FONT_HEX_6)));
  PdfFonts.RegisterFont(TTrueTypeFont.CreateFromData('Fmt12',
    Bytes(FONT_HEX_12)));
end;

{ The names of the pictures are in the files, so they cannot change; a
  folder of its own lets several of these tests run at the same time. }
var
  Before, Folder: string;

begin
  CheckDamagedPng;
  Before := GetCurrentDir;
  Folder := GetTempFileName(GetTempDir, 'pdfwriter');
  DeleteFile(Folder);
  Check(CreateDir(Folder) and SetCurrentDir(Folder), 'a folder');
  PdfObjects.ProducerName := 'ReportLab PDF Library - (opensource)';
  PdfObjects.HeaderRemark :=
    'ReportLab Generated PDF document (opensource)';
  PdfObjects.IdRemark :=
    'ReportLab generated PDF document -- digest (opensource)';
  RegisterFonts;
  CheckFiles;
  Counters := TSequencer.Create;
  Sheet := TStyleSheet.CreateSample;
  CheckRows;
  Sheet.Free;
  Counters.Free;
  CheckStories;
  SetCurrentDir(Before);
  Check(RemoveDir(Folder), 'the folder is empty again');
  Halt(TestFinish);
end.
