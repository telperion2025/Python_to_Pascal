unit PdfPageSizes;

{ PdfPageSizes - the sizes of paper, and inches and centimetres in points,
  the unit of length of a PDF file.

    X := 2 * PdfPageSizes.CM;
    Canvas.SetPageSize(PdfPageSizes.Landscape(PdfPageSizes.A4));

  Translated from lib/pagesizes.py and lib/units.py of the package
  reportlab 5.2.0 (BSD; see NOTICE.md and LICENSE-reportlab.txt). A part of
  PdfWriter; see PdfCanvas.pas. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  TPageSize = record
    Width, Height: Double;
  end;

const
  { lengths in points }
  INCH = 72.0;
  CM = 28.346456692913385;
  MM = 2.834645669291339;
  PICA = 12.0;

const
  A0: TPageSize = (Width: 2383.937007874016; Height: 3370.393700787402);
  A1: TPageSize = (Width: 1683.7795275590554; Height: 2383.937007874016);
  A2: TPageSize = (Width: 1190.5511811023623; Height: 1683.7795275590554);
  A3: TPageSize = (Width: 841.8897637795277; Height: 1190.5511811023623);
  A4: TPageSize = (Width: 595.2755905511812; Height: 841.8897637795277);
  A5: TPageSize = (Width: 419.52755905511816; Height: 595.2755905511812);
  A6: TPageSize = (Width: 297.6377952755906; Height: 419.52755905511816);
  A7: TPageSize = (Width: 209.76377952755908; Height: 297.6377952755906);
  A8: TPageSize = (Width: 147.40157480314963; Height: 209.76377952755908);
  A9: TPageSize = (Width: 104.88188976377954; Height: 147.40157480314963);
  A10: TPageSize = (Width: 73.70078740157481; Height: 104.88188976377954);
  B0: TPageSize = (Width: 2834.645669291339; Height: 4008.188976377953);
  B1: TPageSize = (Width: 2004.0944881889766; Height: 2834.645669291339);
  B2: TPageSize = (Width: 1417.3228346456694; Height: 2004.0944881889766);
  B3: TPageSize = (Width: 1000.6299212598426; Height: 1417.3228346456694);
  B4: TPageSize = (Width: 708.6614173228347; Height: 1000.6299212598426);
  B5: TPageSize = (Width: 498.8976377952756; Height: 708.6614173228347);
  B6: TPageSize = (Width: 354.33070866141736; Height: 498.8976377952756);
  B7: TPageSize = (Width: 249.4488188976378; Height: 354.33070866141736);
  B8: TPageSize = (Width: 175.74803149606302; Height: 249.4488188976378);
  B9: TPageSize = (Width: 124.7244094488189; Height: 175.74803149606302);
  B10: TPageSize = (Width: 87.87401574803151; Height: 124.7244094488189);
  C0: TPageSize = (Width: 2599.3700787401576; Height: 3676.5354330708665);
  C1: TPageSize = (Width: 1836.8503937007877; Height: 2599.3700787401576);
  C2: TPageSize = (Width: 1298.2677165354332; Height: 1836.8503937007877);
  C3: TPageSize = (Width: 918.4251968503938; Height: 1298.2677165354332);
  C4: TPageSize = (Width: 649.1338582677166; Height: 918.4251968503938);
  C5: TPageSize = (Width: 459.2125984251969; Height: 649.1338582677166);
  C6: TPageSize = (Width: 323.1496062992126; Height: 459.2125984251969);
  C7: TPageSize = (Width: 229.60629921259846; Height: 323.1496062992126);
  C8: TPageSize = (Width: 161.5748031496063; Height: 229.60629921259846);
  C9: TPageSize = (Width: 113.38582677165356; Height: 161.5748031496063);
  C10: TPageSize = (Width: 79.37007874015748; Height: 113.38582677165356);
  LETTER: TPageSize = (Width: 612.0; Height: 792.0);
  LEGAL: TPageSize = (Width: 612.0; Height: 1008.0);
  ELEVENSEVENTEEN: TPageSize = (Width: 792.0; Height: 1224.0);
  JUNIOR_LEGAL: TPageSize = (Width: 360.0; Height: 576.0);
  HALF_LETTER: TPageSize = (Width: 396.0; Height: 576.0);
  GOV_LETTER: TPageSize = (Width: 576.0; Height: 756.0);
  GOV_LEGAL: TPageSize = (Width: 612.0; Height: 936.0);
  TABLOID: TPageSize = (Width: 792.0; Height: 1224.0);
  LEDGER: TPageSize = (Width: 1224.0; Height: 792.0);

function PageSize(Width, Height: Double): TPageSize;
{ the size with this name, such as 'A4' or 'letter' }
function SizeByName(const Name: string): TPageSize;
{ the longer side across, or up }
function Landscape(const Size: TPageSize): TPageSize;
function Portrait(const Size: TPageSize): TPageSize;
{ '2.5cm', '1in', '10mm', '3pica', '12pt' or '12' }
function ToLength(const Text: string): Double;

implementation

type
  TNamedSize = record
    Name: string;
    Size: ^TPageSize;
  end;

const
  SIZES: array[0..41] of TNamedSize = (
    (Name: 'A0'; Size: @A0),
    (Name: 'A1'; Size: @A1),
    (Name: 'A2'; Size: @A2),
    (Name: 'A3'; Size: @A3),
    (Name: 'A4'; Size: @A4),
    (Name: 'A5'; Size: @A5),
    (Name: 'A6'; Size: @A6),
    (Name: 'A7'; Size: @A7),
    (Name: 'A8'; Size: @A8),
    (Name: 'A9'; Size: @A9),
    (Name: 'A10'; Size: @A10),
    (Name: 'B0'; Size: @B0),
    (Name: 'B1'; Size: @B1),
    (Name: 'B2'; Size: @B2),
    (Name: 'B3'; Size: @B3),
    (Name: 'B4'; Size: @B4),
    (Name: 'B5'; Size: @B5),
    (Name: 'B6'; Size: @B6),
    (Name: 'B7'; Size: @B7),
    (Name: 'B8'; Size: @B8),
    (Name: 'B9'; Size: @B9),
    (Name: 'B10'; Size: @B10),
    (Name: 'C0'; Size: @C0),
    (Name: 'C1'; Size: @C1),
    (Name: 'C2'; Size: @C2),
    (Name: 'C3'; Size: @C3),
    (Name: 'C4'; Size: @C4),
    (Name: 'C5'; Size: @C5),
    (Name: 'C6'; Size: @C6),
    (Name: 'C7'; Size: @C7),
    (Name: 'C8'; Size: @C8),
    (Name: 'C9'; Size: @C9),
    (Name: 'C10'; Size: @C10),
    (Name: 'LETTER'; Size: @LETTER),
    (Name: 'LEGAL'; Size: @LEGAL),
    (Name: 'ELEVENSEVENTEEN'; Size: @ELEVENSEVENTEEN),
    (Name: 'JUNIOR_LEGAL'; Size: @JUNIOR_LEGAL),
    (Name: 'HALF_LETTER'; Size: @HALF_LETTER),
    (Name: 'GOV_LETTER'; Size: @GOV_LETTER),
    (Name: 'GOV_LEGAL'; Size: @GOV_LEGAL),
    (Name: 'TABLOID'; Size: @TABLOID),
    (Name: 'LEDGER'; Size: @LEDGER));

function PageSize(Width, Height: Double): TPageSize;
begin
  Result.Width := Width;
  Result.Height := Height;
end;

function SizeByName(const Name: string): TPageSize;
var
  I: Integer;
begin
  for I := 0 to High(SIZES) do
    if SameText(SIZES[I].Name, Name) then
      Exit(SIZES[I].Size^);
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('unknown page size ''' + Name + '''');
end;

function Landscape(const Size: TPageSize): TPageSize;
begin
  if Size.Width < Size.Height then
    Result := PageSize(Size.Height, Size.Width)
  else
    Result := Size;
end;

function Portrait(const Size: TPageSize): TPageSize;
begin
  if Size.Width >= Size.Height then
    Result := PageSize(Size.Height, Size.Width)
  else
    Result := Size;
end;

function ToLength(const Text: string): Double;
const
  NAMES: array[0..5] of string = ('cm', 'in', 'pt', 'i', 'mm', 'pica');
  FACTORS: array[0..5] of Double = (CM, INCH, 1, INCH, MM, PICA);
var
  I, N: Integer;
begin
  N := Length(Text);
  for I := 0 to High(NAMES) do
    if System.Copy(Text, N - Length(NAMES[I]) + 1, Length(NAMES[I])) =
      NAMES[I] then
    begin
      if TryStrToFloat(Trim(System.Copy(Text, 1, N - Length(NAMES[I]))),
        Result, InvariantFloatSettings) then
      begin
        Result := Result * FACTORS[I];
        Exit;
      end;
      N := -1;
      Break;
    end;
  if (N < 0) or not TryStrToFloat(Trim(Text), Result,
    InvariantFloatSettings) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Can''t convert ''' + Text +
      ''' to length');
end;

end.
