unit WordImages;

{ WordImages - what a Word document has to know about a picture: its kind,
  its size and its resolution.

  A part of WordX; see there. Reads the headers of PNG, JPEG (JFIF and
  Exif), GIF, BMP and TIFF.

  Translated from the folder image of the package python-docx 1.2.0 (MIT;
  see NOTICE.md and LICENSE-python-docx.txt). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyErrors;

type
  { UnrecognizedImageError, InvalidImageStreamError and
    UnexpectedEndOfFileError }
  EWordImageError = class(EPyValueError);

  TWordImage = record
    Data: RawByteString;
    FileName: string;
    { such as image/png }
    ContentType: string;
    { in pixels }
    Width, Height: Integer;
    { dots per inch }
    HorizontalDpi, VerticalDpi: Integer;
  end;

function ReadImage(const Data: RawByteString; const FileName: string = ''):
  TWordImage;
function LoadImage(const FileName: string): TWordImage;
{ the size in the document, in units of 1/914400 inch }
function NaturalWidth(const Image: TWordImage): Int64;
function NaturalHeight(const Image: TWordImage): Int64;
{ of the name, without the dot }
function ImageExtension(const Image: TWordImage): string;

implementation

type
  TReader = record
    Data: RawByteString;
    Big: Boolean;
  end;

function ByteAt(const R: TReader; At: Int64): Integer;
begin
  if (At < 0) or (At >= Length(R.Data)) then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('unexpected end of file');
  Result := Ord(R.Data[At + 1]);
end;

function ShortAt(const R: TReader; At: Int64): Integer;
begin
  if R.Big then
    Result := ByteAt(R, At) shl 8 or ByteAt(R, At + 1)
  else
    Result := ByteAt(R, At + 1) shl 8 or ByteAt(R, At);
end;

function LongAt(const R: TReader; At: Int64): Int64;
begin
  if R.Big then
    Result := Int64(ShortAt(R, At)) shl 16 or ShortAt(R, At + 2)
  else
    Result := Int64(ShortAt(R, At + 2)) shl 16 or ShortAt(R, At);
end;

function Whole(V: Double): Integer;
begin
  Result := Round(V);
end;

procedure SetSize(var Image: TWordImage; W, H: Int64);
begin
  if (W > High(Integer)) or (H > High(Integer)) then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('the picture is too large');
  Image.Width := W;
  Image.Height := H;
end;

{ ---- the kinds ---- }

procedure ReadPng(const R: TReader; var Image: TWordImage);
var
  At, Size, HeaderAt, DotsAt: Int64;
  Kind: string;

  function Dpi(PerUnit: Int64): Integer;
  begin
    Result := 72;
    if (ByteAt(R, DotsAt + 8) = 1) and (PerUnit <> 0) then
      Result := Whole(PerUnit * Double(0.0254));
  end;

begin
  At := 8;
  HeaderAt := 0;
  DotsAt := 0;
  repeat
    Size := LongAt(R, At);
    ByteAt(R, At + 7);
    Kind := System.Copy(R.Data, At + 5, 4);
    if (Kind = 'IHDR') and (HeaderAt = 0) then
      HeaderAt := At + 8;
    if (Kind = 'pHYs') and (DotsAt = 0) then
      DotsAt := At + 8;
    At := At + 12 + Size;
  until Kind = 'IEND';
  if HeaderAt = 0 then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('no IHDR chunk in PNG image');
  SetSize(Image, LongAt(R, HeaderAt), LongAt(R, HeaderAt + 4));
  Image.HorizontalDpi := 72;
  Image.VerticalDpi := 72;
  if DotsAt > 0 then
  begin
    Image.HorizontalDpi := Dpi(LongAt(R, DotsAt));
    Image.VerticalDpi := Dpi(LongAt(R, DotsAt + 4));
  end;
  Image.ContentType := 'image/png';
end;

procedure ReadGif(const R: TReader; var Image: TWordImage);
begin
  SetSize(Image, ShortAt(R, 6), ShortAt(R, 8));
  Image.HorizontalDpi := 72;
  Image.VerticalDpi := 72;
  Image.ContentType := 'image/gif';
end;

procedure ReadBmp(const R: TReader; var Image: TWordImage);

  function Dpi(PerMeter: Int64): Integer;
  begin
    if PerMeter = 0 then
      Result := 96
    else
      Result := Whole(PerMeter * Double(0.0254));
  end;

begin
  SetSize(Image, LongAt(R, $12), LongAt(R, $16));
  Image.HorizontalDpi := Dpi(LongAt(R, $26));
  Image.VerticalDpi := Dpi(LongAt(R, $2A));
  Image.ContentType := 'image/bmp';
end;

procedure ReadTiff(const Data: RawByteString; var Image: TWordImage);
const
  TAG_WIDTH = $0100;
  TAG_HEIGHT = $0101;
  TAG_X_RESOLUTION = $011A;
  TAG_Y_RESOLUTION = $011B;
  TAG_UNIT = $0128;
var
  R: TReader;
  First: Int64;
  I, Tag, Kind, Dots: Integer;
  Value: Double;
  W, H: Int64;
  X, Y: Double;
  HasX, HasY, HasSize: Boolean;

  function Dpi(Has: Boolean; Resolution: Double): Integer;
  begin
    if not Has or (Dots = 1) then
      Result := 72
    else if Dots = 2 then
      Result := Whole(Resolution)
    else
      Result := Whole(Resolution * Double(2.54));
  end;

begin
  R.Data := Data;
  R.Big := System.Copy(Data, 1, 2) = 'MM';
  First := LongAt(R, 4);
  W := -1;
  H := -1;
  X := 0;
  Y := 0;
  HasX := False;
  HasY := False;
  Dots := 2;
  for I := 0 to ShortAt(R, First) - 1 do
  begin
    Tag := ShortAt(R, First + 2 + I * 12);
    Kind := ShortAt(R, First + 4 + I * 12);
    Value := -1;
    { only one value each is understood }
    if LongAt(R, First + 6 + I * 12) = 1 then
      case Kind of
        3: Value := ShortAt(R, First + 10 + I * 12);
        4: Value := LongAt(R, First + 10 + I * 12);
        5:
          begin
            Value := LongAt(R, LongAt(R, First + 10 + I * 12) + 4);
            if Value = 0 then
              { DOWNPORT: raise -> error code }
              raise EWordImageError.Create('division by zero');
            Value := LongAt(R, LongAt(R, First + 10 + I * 12)) / Value;
          end;
      end;
    case Tag of
      TAG_WIDTH: W := Trunc(Value);
      TAG_HEIGHT: H := Trunc(Value);
      TAG_X_RESOLUTION:
        begin
          X := Value;
          HasX := True;
        end;
      TAG_Y_RESOLUTION:
        begin
          Y := Value;
          HasY := True;
        end;
      TAG_UNIT: Dots := Trunc(Value);
    end;
  end;
  HasSize := (W >= 0) and (H >= 0);
  { the picture of an Exif block need not say its size }
  if HasSize then
    SetSize(Image, W, H)
  else
    SetSize(Image, 0, 0);
  Image.HorizontalDpi := Dpi(HasX, X);
  Image.VerticalDpi := Dpi(HasY, Y);
  Image.ContentType := 'image/tiff';
end;

procedure ReadJpeg(const R: TReader; Exif: Boolean;
  var Image: TWordImage);
const
  MARK_SOS = $DA;
  MARK_EOI = $D9;
  MARK_APP0 = $E0;
  MARK_APP1 = $E1;
var
  At, Size: Int64;
  Code: Integer;
  HasSize, HasDots: Boolean;
  Inner: TWordImage;

  procedure FindMark;
  begin
    repeat
      while ByteAt(R, At) <> $FF do
        Inc(At);
      while ByteAt(R, At) = $FF do
        Inc(At);
    until ByteAt(R, At) <> 0;
    Code := ByteAt(R, At);
    Inc(At);
  end;

  function Dpi(Density: Integer): Integer;
  begin
    case ByteAt(R, At + 9) of
      1: Result := Density;
      2: Result := Whole(Density * Double(2.54));
    else
      Result := 72;
    end;
  end;

begin
  At := 0;
  HasSize := False;
  HasDots := False;
  repeat
    FindMark;
    case Code of
      $01, $D0..$D9: Size := 0;
    else
      Size := ShortAt(R, At);
    end;
    case Code of
      MARK_APP0:
        begin
          ByteAt(R, At + 13);
          if not Exif and not HasDots then
          begin
            Image.HorizontalDpi := Dpi(ShortAt(R, At + 10));
            Image.VerticalDpi := Dpi(ShortAt(R, At + 12));
            HasDots := True;
          end;
        end;
      MARK_APP1:
        if Exif and not HasDots then
        begin
          Image.HorizontalDpi := 72;
          Image.VerticalDpi := 72;
          if System.Copy(R.Data, At + 3, 6) = 'Exif'#0#0 then
          begin
            Inner := Default(TWordImage);
            ReadTiff(System.Copy(R.Data, At + 9, Size - 8), Inner);
            Image.HorizontalDpi := Inner.HorizontalDpi;
            Image.VerticalDpi := Inner.VerticalDpi;
          end;
          HasDots := True;
        end;
      $C0..$C3, $C5..$C7, $C9..$CB, $CD..$CF:
        if not HasSize then
        begin
          SetSize(Image, ShortAt(R, At + 5), ShortAt(R, At + 3));
          HasSize := True;
        end;
    end;
    At := At + Size;
  until (Code = MARK_SOS) or (Code = MARK_EOI);
  if not HasSize then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create(
      'no start of frame (SOFn) marker in image');
  if not HasDots then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('no APP0 or APP1 marker in image');
  Image.ContentType := 'image/jpeg';
end;

{ ---- the functions ---- }

function ReadImage(const Data: RawByteString; const FileName: string):
  TWordImage;
var
  R: TReader;
  Usual: string;

  function Begins(Offset: Integer; const Mark: string): Boolean;
  begin
    Result := System.Copy(Data, Offset + 1, Length(Mark)) = Mark;
  end;

begin
  Result := Default(TWordImage);
  Result.Data := Data;
  Result.FileName := FileName;
  R.Data := Data;
  R.Big := True;
  Usual := '';
  if Begins(0, #$89'PNG'#13#10#26#10) then
  begin
    ReadPng(R, Result);
    Usual := 'png';
  end
  else if Begins(6, 'JFIF') then
  begin
    ReadJpeg(R, False, Result);
    Usual := 'jpg';
  end
  else if Begins(6, 'Exif') then
  begin
    ReadJpeg(R, True, Result);
    Usual := 'jpg';
  end
  else if Begins(0, 'GIF87a') or Begins(0, 'GIF89a') then
  begin
    R.Big := False;
    ReadGif(R, Result);
    Usual := 'gif';
  end
  else if Begins(0, 'MM'#0'*') or Begins(0, 'II*'#0) then
  begin
    ReadTiff(Data, Result);
    if (Result.Width = 0) or (Result.Height = 0) then
      { DOWNPORT: raise -> error code }
      raise EWordImageError.Create('the picture does not say its size');
    Usual := 'tiff';
  end
  else if Begins(0, 'BM') then
  begin
    R.Big := False;
    ReadBmp(R, Result);
    Usual := 'bmp';
  end
  else
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('this kind of picture is not known');
  if (Result.HorizontalDpi = 0) or (Result.VerticalDpi = 0) then
    { DOWNPORT: raise -> error code }
    raise EWordImageError.Create('the picture has no resolution');
  if FileName = '' then
    Result.FileName := 'image.' + Usual;
end;

function LoadImage(const FileName: string): TWordImage;
var
  F: TFileStream;
  Data: RawByteString;
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Data := '';
    SetLength(Data, F.Size);
    if Data <> '' then
      F.ReadBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  Result := ReadImage(Data, ExtractFileName(FileName));
end;

function NaturalWidth(const Image: TWordImage): Int64;
var
  Inches: Double;
begin
  Inches := Image.Width / Image.HorizontalDpi;
  Inches := Inches * 914400;
  Result := Trunc(Inches);
end;

function NaturalHeight(const Image: TWordImage): Int64;
var
  Inches: Double;
begin
  Inches := Image.Height / Image.VerticalDpi;
  Inches := Inches * 914400;
  Result := Trunc(Inches);
end;

function ImageExtension(const Image: TWordImage): string;
var
  I: Integer;
begin
  { a name that begins with the dot has no extension }
  I := Length(Image.FileName);
  while (I > 1) and (Image.FileName[I] <> '.') do
    Dec(I);
  Result := '';
  if I > 1 then
    Result := System.Copy(Image.FileName, I + 1, Length(Image.FileName));
end;

end.
