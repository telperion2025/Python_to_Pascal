program test_PdfWriter;

{ Draws what src/reportlab_goldens.py draws with reportlab 5.2.0 and
  compares the files, byte for byte. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyStr, TestKit, PdfBasics,
  PdfColors, PdfObjects, PdfFonts, PdfPictures, PdfPageSizes, PdfCanvas;

{$I pdfwriter_goldens.inc}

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

{ streams are written with zlib there and with paszlib here, which may
  pack differently: the compressed ones are compared unpacked }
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

{ ---- the rows ---- }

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
    else
      Check(False, 'unknown row ' + F[0]);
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

begin
  PdfObjects.ProducerName := 'ReportLab PDF Library - (opensource)';
  PdfObjects.HeaderRemark :=
    'ReportLab Generated PDF document (opensource)';
  PdfObjects.IdRemark :=
    'ReportLab generated PDF document -- digest (opensource)';
  RegisterFonts;
  CheckFiles;
  CheckRows;
  TestFinish;
end.
