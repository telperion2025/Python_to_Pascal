unit ImageX;

{ ImageX - Free Pascal image API in the style of Pillow.
  ORIGINAL design from the public Pillow API documentation
  and observed behaviour (Pillow is HPND-licensed; no Pillow
  source code is ported or translated). Lives in
  units/extras, outside the faithful CPython-stdlib claim.

  Subset: modes L/RGB/RGBA, Image.new/open (PNG/JPEG/BMP via
  fcl-image), getpixel/putpixel (negative indices wrap, as in
  Pillow), tobytes/frombytes, convert, crop (black padding),
  resize (nearest/box exact; bilinear approximate), flips and
  quarter-turns, save by extension with Pillow's messages.
  PNG encoding is written directly here (colortype follows the
  image mode); JPEG/BMP encoding goes through fcl-image.

  Documented deviations: palette PNGs and LA/CMYK sources load
  converted to RGB/RGBA; resize bilinear is a plain centred
  bilinear (Pillow's widened-kernel downscale differs);
  JPEG save of an L image may reopen as RGB depending on the
  fcl-image writer. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EImageError = class(Exception);

const
  rsNearest = 0;
  rsBox = 1;
  rsBilinear = 2;

type
  TImage = class
  private
    FImg: TObject;
    FMode: string;
    FFormat: string;
    function Bands: Integer;
    function To16(V: Integer): Word;
    function To8(V: Word): Integer;
    function Clamp8(V: Integer): Integer;
    function NormIndex(Coord, Limit: Integer): Integer;
    procedure CheckXY(X, Y: Integer);
    function PixelValsAt(X, Y: Integer): TInt64Array;
    procedure SetPixelVals(X, Y: Integer;
      const Vals: array of Int64);
  public
    constructor CreateEmpty;
    destructor Destroy; override;
    function Width: Integer;
    function Height: Integer;
    function GetMode: string;
    function GetFormat: string;
    procedure GetPixel(const X, Y: Integer;
      out Vals: TInt64Array);
    procedure PutPixel(X, Y: Integer;
      const Vals: array of Int64);
    function ToBytes: TByteArray;
    function ConvertTo(const NewMode: string): TImage;
    function Crop(BoxL, BoxT, BoxR, BoxB: Integer): TImage;
    function Resize(NewW, NewH: Integer;
      Filter: Integer = rsBox): TImage;
    function FlipHorizontal: TImage;
    function FlipVertical: TImage;
    function Rotate90CW: TImage;
    function Rotate90CCW: TImage;
    procedure SaveToFile(const Filename: string);
    function SaveToBytes(const FormatName: string): TByteArray;
  end;

function NewImage(const Mode: string; W, H: Integer;
  const ColorVals: array of Int64): TImage;
function OpenImageFile(const Filename: string): TImage;
function OpenImageBytes(const Data: TByteArray): TImage;
function ImageFromBytes(const Mode: string; W, H: Integer;
  const Data: TByteArray): TImage;

implementation

uses
  fpimage, fpreadpng, fpreadjpeg, fpreadbmp, fpwritejpeg,
  fpwritebmp, ZlibCore, GzipX;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      { only A to Z are changed, so UTF-8 bytes stay as they are }
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function MaxInt(A, B: Integer): Integer;
begin
  if A > B then
    Result := A
  else
    Result := B;
end;

function DMin(A, B: Double): Double;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

function DMax(A, B: Double): Double;
begin
  if A > B then
    Result := A
  else
    Result := B;
end;

function ModeBands(const Mode: string): Integer;
begin
  { one gray value, three colours, or three colours and opacity }
  if Mode = 'L' then
    Result := 1
  else if Mode = 'RGB' then
    Result := 3
  else if Mode = 'RGBA' then
    Result := 4
  else
    Result := -1;
end;

procedure CheckMode(const Mode: string);
begin
  if ModeBands(Mode) < 0 then
    raise EImageError.Create('unrecognized image mode');
end;

function TImage.Bands: Integer;
begin
  Result := ModeBands(FMode);
end;

function TImage.To16(V: Integer): Word;
begin
  { values outside 0 to 255 are taken as the nearest limit }
  if V < 0 then
    V := 0;
  if V > 255 then
    V := 255;
  { 257 is 65535 / 255, so 0 stays 0 and 255 becomes the full 65535 }
  Result := Word(V * 257);
end;

function TImage.To8(V: Word): Integer;
begin
  { back to 8 bits, rounded; a value from To16 comes back unchanged }
  Result := (Integer(V) * 255 + 32767) div 65535;
end;

function TImage.Clamp8(V: Integer): Integer;
begin
  if V < 0 then
    Result := 0
  else if V > 255 then
    Result := 255
  else
    Result := V;
end;

constructor TImage.CreateEmpty;
begin
  inherited Create;
  { the picture is kept with 16 bits for each part, whatever the mode is }
  FImg := TFPMemoryImage.Create(0, 0);
  FMode := 'RGB';
  FFormat := '';
end;

destructor TImage.Destroy;
begin
  FImg.Free;
  inherited Destroy;
end;

function TImage.Width: Integer;
begin
  Result := TFPMemoryImage(FImg).Width;
end;

function TImage.Height: Integer;
begin
  Result := TFPMemoryImage(FImg).Height;
end;

function TImage.GetMode: string;
begin
  Result := FMode;
end;

function TImage.GetFormat: string;
begin
  Result := FFormat;
end;

function TImage.NormIndex(Coord, Limit: Integer): Integer;
begin
  Result := Coord;
  { negative places count from the right or lower edge, as in Python }
  if Result < 0 then
    Result := Result + Limit;
end;

procedure TImage.CheckXY(X, Y: Integer);
begin
  if (X < 0) or (Y < 0) or (X >= Width) or (Y >= Height) then
    raise EImageError.Create('image index out of range');
end;

function TImage.PixelValsAt(X, Y: Integer): TInt64Array;
var
  C: TFPColor;
begin
  { the part of the colour that belongs to the mode }
  C := TFPMemoryImage(FImg).Colors[X, Y];
  Result := nil;
  SetLength(Result, Bands);
  if FMode = 'L' then
    { gray has the same value in all three colours, so red will do }
    Result[0] := To8(C.Red)
  else if FMode = 'RGB' then
  begin
    Result[0] := To8(C.Red);
    Result[1] := To8(C.Green);
    Result[2] := To8(C.Blue);
  end
  else
  begin
    Result[0] := To8(C.Red);
    Result[1] := To8(C.Green);
    Result[2] := To8(C.Blue);
    Result[3] := To8(C.Alpha);
  end;
end;

procedure TImage.GetPixel(const X, Y: Integer;
  out Vals: TInt64Array);
var
  NX, NY: Integer;
begin
  NX := NormIndex(X, Width);
  NY := NormIndex(Y, Height);
  CheckXY(NX, NY);
  Vals := PixelValsAt(NX, NY);
end;

procedure TImage.SetPixelVals(X, Y: Integer;
  const Vals: array of Int64);
var
  C: TFPColor;
begin
  if FMode = 'L' then
  begin
    { gray is written to all three colours, fully opaque }
    C.Red := To16(Integer(Vals[0]));
    C.Green := C.Red;
    C.Blue := C.Red;
    C.Alpha := 65535;
  end
  else if FMode = 'RGB' then
  begin
    C.Red := To16(Integer(Vals[0]));
    C.Green := To16(Integer(Vals[1]));
    C.Blue := To16(Integer(Vals[2]));
    C.Alpha := 65535;
  end
  else
  begin
    C.Red := To16(Integer(Vals[0]));
    C.Green := To16(Integer(Vals[1]));
    C.Blue := To16(Integer(Vals[2]));
    C.Alpha := To16(Integer(Vals[3]));
  end;
  TFPMemoryImage(FImg).Colors[X, Y] := C;
end;

procedure TImage.PutPixel(X, Y: Integer;
  const Vals: array of Int64);
var
  NX, NY: Integer;
  Full: array of Int64;
  I: Integer;
begin
  { negative places first, then the check }
  NX := NormIndex(X, Width);
  NY := NormIndex(Y, Height);
  CheckXY(NX, NY);
  if FMode = 'L' then
  begin
    { a gray picture takes one value }
    if Length(Vals) > 1 then
      raise EImageError.Create(
        'color must be int or single-element tuple');
  end
  else
  begin
    { one value or one for each band }
    if (Length(Vals) <> 1) and (Length(Vals) <> Bands) then
      raise EImageError.Create(
        'color must be int, or tuple of one, three or four elements');
  end;
  { parts that are not given are 0 }
  SetLength(Full, Bands);
  for I := 0 to Bands - 1 do
    Full[I] := 0;
  if Length(Vals) >= 1 then
    Full[0] := Vals[0];
  for I := 1 to High(Vals) do
    if I < Bands then
      Full[I] := Vals[I];
  SetPixelVals(NX, NY, Full);
end;

function NewImage(const Mode: string; W, H: Integer;
  const ColorVals: array of Int64): TImage;
var
  X, Y: Integer;
  Full: array of Int64;
  I: Integer;
begin
  { checks before the object is made }
  CheckMode(Mode);
  if (W <= 0) or (H <= 0) then
    raise EImageError.Create(
      'height and width must be > 0');
  Result := TImage.CreateEmpty;
  Result.FMode := Mode;
  TFPMemoryImage(Result.FImg).SetSize(W, H);
  { the colour for the whole picture, black when nothing is given }
  SetLength(Full, ModeBands(Mode));
  for I := 0 to High(Full) do
    Full[I] := 0;
  for I := 0 to High(ColorVals) do
    if I < Length(Full) then
      Full[I] := ColorVals[I];
  if Mode = 'RGBA' then
  begin
    { parts that are missing in RGBA are 255; without any colour the picture
      is opaque white }
    if Length(ColorVals) < 4 then
    begin
      I := Length(ColorVals);
      while I < 4 do
      begin
        Full[I] := 255;
        Inc(I);
      end;
    end;
  end;
  if Mode = 'RGB' then
  begin
    { single-int colour: others stay 0 (Pillow behaviour for
      putpixel-style single values; NewColour with a tuple is
      the norm) }
  end;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      Result.SetPixelVals(X, Y, Full);
end;

function TImage.ToBytes: TByteArray;
var
  X, Y, I: Integer;
  Vals: TInt64Array;
begin
  Result := nil;
  { one byte for each band, row after row from the top, without padding }
  SetLength(Result, Width * Height * Bands);
  I := 0;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
    begin
      Vals := PixelValsAt(X, Y);
      if FMode = 'L' then
      begin
        Result[I] := Byte(Vals[0]);
        Inc(I);
      end
      else if FMode = 'RGB' then
      begin
        Result[I] := Byte(Vals[0]);
        Result[I + 1] := Byte(Vals[1]);
        Result[I + 2] := Byte(Vals[2]);
        Inc(I, 3);
      end
      else
      begin
        Result[I] := Byte(Vals[0]);
        Result[I + 1] := Byte(Vals[1]);
        Result[I + 2] := Byte(Vals[2]);
        Result[I + 3] := Byte(Vals[3]);
        Inc(I, 4);
      end;
    end;
end;

function ImageFromBytes(const Mode: string; W, H: Integer;
  const Data: TByteArray): TImage;
var
  Needed, I: Integer;
  Vals: array of Int64;
  X, Y: Integer;
begin
  CheckMode(Mode);
  { more data than needed is allowed, the rest is not used }
  Needed := W * H * ModeBands(Mode);
  if Length(Data) < Needed then
    raise EImageError.Create('not enough image data');
  Result := NewImage(Mode, W, H, []);
  SetLength(Vals, ModeBands(Mode));
  I := 0;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      case ModeBands(Mode) of
        1: Vals[0] := Data[I];
        3:
        begin
          Vals[0] := Data[I];
          Vals[1] := Data[I + 1];
          Vals[2] := Data[I + 2];
        end;
        4:
        begin
          Vals[0] := Data[I];
          Vals[1] := Data[I + 1];
          Vals[2] := Data[I + 2];
          Vals[3] := Data[I + 3];
        end;
      end;
      Result.SetPixelVals(X, Y, Vals);
      Inc(I, ModeBands(Mode));
    end;
end;

function LumaOf(R, G, B: Integer): Integer;
begin
  { the weights of ITU-R 601 (0.299, 0.587, 0.114) times 65536, rounded, as in
    Pillow }
  Result := (19595 * R + 38470 * G + 7471 * B + 32768) shr 16;
end;

function TImage.ConvertTo(const NewMode: string): TImage;
var
  X, Y, L: Integer;
  Vals, Src: TInt64Array;
begin
  CheckMode(NewMode);
  Result := NewImage(NewMode, Width, Height, []);
  { the format of the file it came from is kept }
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
    begin
      Src := PixelValsAt(X, Y);
      Vals := nil;
      SetLength(Vals, ModeBands(NewMode));
      { to gray: the brightness; opacity is dropped }
      if NewMode = 'L' then
      begin
        if FMode = 'L' then
          L := Integer(Src[0])
        else
          L := LumaOf(Integer(Src[0]), Integer(Src[1]),
            Integer(Src[2]));
        Vals[0] := L;
      end
      else if NewMode = 'RGB' then
      { gray becomes three equal colours; from RGBA the opacity is dropped,
        not blended }
      begin
        if FMode = 'L' then
        begin
          Vals[0] := Src[0];
          Vals[1] := Src[0];
          Vals[2] := Src[0];
        end
        else
        begin
          Vals[0] := Src[0];
          Vals[1] := Src[1];
          Vals[2] := Src[2];
        end;
      end
      else
      begin
        { pictures without opacity become fully opaque }
        if FMode = 'L' then
        begin
          Vals[0] := Src[0];
          Vals[1] := Src[0];
          Vals[2] := Src[0];
          Vals[3] := 255;
        end
        else if FMode = 'RGB' then
        begin
          Vals[0] := Src[0];
          Vals[1] := Src[1];
          Vals[2] := Src[2];
          Vals[3] := 255;
        end
        else
        begin
          Vals[0] := Src[0];
          Vals[1] := Src[1];
          Vals[2] := Src[2];
          Vals[3] := Src[3];
        end;
      end;
      Result.SetPixelVals(X, Y, Vals);
    end;
end;

function TImage.Crop(BoxL, BoxT, BoxR, BoxB: Integer): TImage;
var
  NW, NH, X, Y, SX, SY, I: Integer;
  Vals: array of Int64;
begin
  { the right and the lower edge do not belong to the box }
  NW := BoxR - BoxL;
  NH := BoxB - BoxT;
  { a box that is turned round gives an empty picture }
  if NW < 0 then
    NW := 0;
  if NH < 0 then
    NH := 0;
  Result := NewImage(FMode, MaxInt(1, NW), MaxInt(1, NH), []);
  { Pillow allows zero-size crops; our constructor requires >0,
    so a zero dimension yields a 1-pixel dummy adjusted below }
  if (NW = 0) or (NH = 0) then
  begin
    TFPMemoryImage(Result.FImg).SetSize(NW, NH);
    Exit;
  end;
  Result.FFormat := FFormat;
  SetLength(Vals, Bands);
  for Y := 0 to NH - 1 do
    for X := 0 to NW - 1 do
    begin
      SX := BoxL + X;
      SY := BoxT + Y;
      { the box may reach over the edge; what is outside is filled with 0 }
      if (SX >= 0) and (SY >= 0) and (SX < Width) and
        (SY < Height) then
        Result.SetPixelVals(X, Y, PixelValsAt(SX, SY))
      else
      begin
        for I := 0 to High(Vals) do
          Vals[I] := 0;
        Result.SetPixelVals(X, Y, Vals);
      end;
    end;
end;

function TImage.Resize(NewW, NewH: Integer;
  Filter: Integer = rsBox): TImage;
var
  X, Y, SX, SY: Integer;
  SrcX0, SrcX1, SrcY0, SrcY1: Double;
  Acc: array of Double;
  WSum: Double;
  PX, PY, IX0, IX1, IY0, IY1: Integer;
  FX, FY: Double;
  Vals: array of Int64;
  SrcVals: TInt64Array;
  A00, A10, A01, A11: Double;
  PB: Integer;
  FX0, FX1, FY0, FY1: Double;
begin
  if (NewW <= 0) or (NewH <= 0) then
    raise EImageError.Create(
      'height and width must be > 0');
  Result := NewImage(FMode, NewW, NewH, []);
  Result.FFormat := FFormat;
  SetLength(Vals, Bands);
  SetLength(Acc, Bands);
  for Y := 0 to NewH - 1 do
    for X := 0 to NewW - 1 do
    begin
      if Filter = rsNearest then
      begin
        { the source pixel under the middle of the new one }
        SX := Trunc((X + 0.5) * Width / NewW);
        SY := Trunc((Y + 0.5) * Height / NewH);
        { only for safety, rounding could lead past the edge }
        if SX >= Width then
          SX := Width - 1;
        if SY >= Height then
          SY := Height - 1;
        Result.SetPixelVals(X, Y, PixelValsAt(SX, SY));
        Continue;
      end;
      if Filter = rsBilinear then
      begin
        { the middle of the new pixel in the source, counted from the middle
          of the first pixel }
        FX := (X + 0.5) * Width / NewW - 0.5;
        FY := (Y + 0.5) * Height / NewH - 0.5;
        { at the edge the border pixels are used as they are }
        if FX < 0 then
          FX := 0;
        if FY < 0 then
          FY := 0;
        if FX > Width - 1 then
          FX := Width - 1;
        if FY > Height - 1 then
          FY := Height - 1;
        { the four pixels around that point }
        IX0 := Trunc(FX);
        IY0 := Trunc(FY);
        IX1 := IX0 + 1;
        if IX1 >= Width then
          IX1 := Width - 1;
        IY1 := IY0 + 1;
        if IY1 >= Height then
          IY1 := Height - 1;
        { how far the point is from the left and the upper pixel }
        FX0 := FX - IX0;
        FY0 := FY - IY0;
        { the weights of the left and the upper pixel }
        FX1 := 1 - FX0;
        FY1 := 1 - FY0;
        for PX := 0 to Bands - 1 do
        begin
          { letters after A: 0 left or upper, 1 right or lower }
          A00 := PixelValsAt(IX0, IY0)[PX];
          A10 := PixelValsAt(IX1, IY0)[PX];
          A01 := PixelValsAt(IX0, IY1)[PX];
          A11 := PixelValsAt(IX1, IY1)[PX];
          { each pixel counts by its nearness in both directions; rounded }
          Vals[PX] := Trunc(A00 * FX1 * FY1 + A10 * FX0 * FY1 +
            A01 * FX1 * FY0 + A11 * FX0 * FY0 + 0.5);
        end;
        Result.SetPixelVals(X, Y, Vals);
        Continue;
      end;
      { BOX: area-weighted average over the source rectangle }
      { the area of the source that this pixel covers }
      SrcX0 := X * Width / NewW;
      SrcX1 := (X + 1) * Width / NewW;
      SrcY0 := Y * Height / NewH;
      SrcY1 := (Y + 1) * Height / NewH;
      for PX := 0 to Bands - 1 do
        Acc[PX] := 0;
      WSum := 0;
      { the first and the last pixel that the area touches }
      IX0 := Trunc(SrcX0);
      IX1 := Trunc(SrcX1);
      { an area that ends exactly on a border does not touch the next pixel }
      if SrcX1 = Trunc(SrcX1) then
        Dec(IX1);
      if IX1 >= Width then
        IX1 := Width - 1;
      IY0 := Trunc(SrcY0);
      IY1 := Trunc(SrcY1);
      if SrcY1 = Trunc(SrcY1) then
        Dec(IY1);
      if IY1 >= Height then
        IY1 := Height - 1;
      for PY := IY0 to IY1 do
      begin
        { how much of this row lies in the area, from 0 to 1 }
        FY := DMin(SrcY1, PY + 1.0) -
          DMax(SrcY0, PY * 1.0);
        if FY <= 0 then
          Continue;
        for PX := IX0 to IX1 do
        begin
          { and how much of this column }
          FX := DMin(SrcX1, PX + 1.0) -
            DMax(SrcX0, PX * 1.0);
          if FX <= 0 then
            Continue;
          { the sum of the weights is the area }
          WSum := WSum + FX * FY;
          SrcVals := PixelValsAt(PX, PY);
          for PB := 0 to Bands - 1 do
            Acc[PB] := Acc[PB] + SrcVals[PB] * FX * FY;
        end;
      end;
      for PB := 0 to Bands - 1 do
        if WSum > 0 then
          { the average, rounded }
          Vals[PB] := Trunc(Acc[PB] / WSum + 0.5)
        else
          Vals[PB] := 0;
      Result.SetPixelVals(X, Y, Vals);
    end;
end;

function TImage.FlipHorizontal: TImage;
var
  X, Y: Integer;
begin
  Result := NewImage(FMode, Width, Height, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
      { left and right change places }
      Result.SetPixelVals(X, Y,
        PixelValsAt(Width - 1 - X, Y));
end;

function TImage.FlipVertical: TImage;
var
  X, Y: Integer;
begin
  Result := NewImage(FMode, Width, Height, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
      { the rows change places from top to bottom }
      Result.SetPixelVals(X, Y,
        PixelValsAt(X, Height - 1 - Y));
end;

function TImage.Rotate90CW: TImage;
var
  X, Y: Integer;
begin
  { width and height change places }
  Result := NewImage(FMode, Height, Width, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
      { the upper row becomes the right column }
      Result.SetPixelVals(Height - 1 - Y, X,
        PixelValsAt(X, Y));
end;

function TImage.Rotate90CCW: TImage;
var
  X, Y: Integer;
begin
  Result := NewImage(FMode, Height, Width, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
      { the upper row becomes the left column, read upwards }
      Result.SetPixelVals(Y, Width - 1 - X,
        PixelValsAt(X, Y));
end;

{ ---- PNG writing (manual, colortype by mode) ---- }

procedure AppendLe32(var B: TByteArray; V: UInt32);
begin
  SetLength(B, Length(B) + 4);
  { the lowest byte first }
  B[Length(B) - 4] := Byte(V and $FF);
  B[Length(B) - 3] := Byte((V shr 8) and $FF);
  B[Length(B) - 2] := Byte((V shr 16) and $FF);
  B[Length(B) - 1] := Byte((V shr 24) and $FF);
end;

procedure AppendBe32(var B: TByteArray; V: UInt32);
begin
  SetLength(B, Length(B) + 4);
  { the highest byte first, as PNG has all its numbers }
  B[Length(B) - 4] := Byte((V shr 24) and $FF);
  B[Length(B) - 3] := Byte((V shr 16) and $FF);
  B[Length(B) - 2] := Byte((V shr 8) and $FF);
  B[Length(B) - 1] := Byte(V and $FF);
end;

procedure AppendBytesRaw(var B: TByteArray;
  const Src: TByteArray);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(Src));
  for I := 0 to High(Src) do
    B[Length(B) - Length(Src) + I] := Src[I];
end;

procedure AppendStrRaw(var B: TByteArray; const S: string);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(S));
  for I := 1 to Length(S) do
    B[Length(B) - Length(S) + I - 1] := Byte(Ord(S[I]));
end;

procedure PngChunk(var OutB: TByteArray; const CType: string;
  const Data: TByteArray);
var
  CrcData: TByteArray;
begin
  { a chunk is the length of the data, four letters, the data and a checksum }
  AppendBe32(OutB, UInt32(Length(Data)));
  AppendStrRaw(OutB, CType);
  AppendBytesRaw(OutB, Data);
  { the checksum covers the letters and the data, not the length }
  CrcData := nil;
  AppendStrRaw(CrcData, CType);
  AppendBytesRaw(CrcData, Data);
  AppendBe32(OutB, GzipX.Crc32Of(CrcData));
end;

function DeflateZlib(const Data: TByteArray): TByteArray;
var
  Strm: ZlibCore.TZStream;
  Ret, Produced: Integer;
  Chunk: array[0..16383] of Byte;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  { level 6, window of 32 KB with a zlib head, as PNG wants it }
  Ret := ZlibCore.DeflateInit2(Strm, 6, Z_DEFLATED, 15, 8,
    Z_DEFAULT_STRATEGY);
  if Ret <> 0 then
    raise EImageError.Create(Format(
      'deflateInit failed (%d)', [Ret]));
  try
    if Length(Data) > 0 then
    begin
      Strm.next_in := @Data[0];
      Strm.avail_in := Length(Data);
    end;
    repeat
      Strm.next_out := @Chunk[0];
      Strm.avail_out := SizeOf(Chunk);
      { all input is there already, so ask for the end at once }
      Ret := ZlibCore.Deflate(Strm, Z_FINISH);
      Produced := SizeOf(Chunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        { what fits in the buffer is added, until zlib says that it is done }
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0], Result[Length(Result) - Produced], Produced);
      end;
    until Ret = Z_STREAM_END;
  finally
    ZlibCore.DeflateEnd(Strm);
  end;
end;

function StrBytesSig: TByteArray;
begin
  Result := nil;
  SetLength(Result, 8);
  { the signature: a byte above 127, PNG, and line ends that a wrong transfer
    would damage }
  Result[0] := $89;
  Result[1] := Byte('P');
  Result[2] := Byte('N');
  Result[3] := Byte('G');
  Result[4] := $0D;
  Result[5] := $0A;
  Result[6] := $1A;
  Result[7] := $0A;
end;

function RowBytes(Img: TImage; Y: Integer): TByteArray;
var
  X, I: Integer;
  Vals: TInt64Array;
begin
  Result := nil;
  SetLength(Result, Img.Width * Img.Bands);
  I := 0;
  for X := 0 to Img.Width - 1 do
  begin
    { the bytes of one row in the order of the bands }
    Img.GetPixel(X, Y, Vals);
    if Img.FMode = 'L' then
    begin
      Result[I] := Byte(Vals[0]);
      Inc(I);
    end
    else if Img.FMode = 'RGB' then
    begin
      Result[I] := Byte(Vals[0]);
      Result[I + 1] := Byte(Vals[1]);
      Result[I + 2] := Byte(Vals[2]);
      Inc(I, 3);
    end
    else
    begin
      Result[I] := Byte(Vals[0]);
      Result[I + 1] := Byte(Vals[1]);
      Result[I + 2] := Byte(Vals[2]);
      Result[I + 3] := Byte(Vals[3]);
      Inc(I, 4);
    end;
  end;
end;

function TImage.SaveToBytes(const FormatName: string): TByteArray;
var
  FmtUpper: string;
  MS: TMemoryStream;
  Writer: TFPCustomImageWriter;
  IHDR: TByteArray;
  Raw: TByteArray;
  Y: Integer;
  ColorType: Byte;
begin
  FmtUpper := UpperCase(FormatName);
  if FmtUpper = 'PNG' then
  begin
    Result := nil;
    AppendBytesRaw(Result, StrBytesSig);
    { IHDR: width, height, then five bytes }
    IHDR := nil;
    AppendBe32(IHDR, UInt32(Width));
    AppendBe32(IHDR, UInt32(Height));
    SetLength(IHDR, Length(IHDR) + 5);
    { 8 bits for each part }
    IHDR[Length(IHDR) - 5] := 8;
    { the colour types of PNG: 0 gray, 2 RGB, 6 RGBA }
    if FMode = 'L' then
      ColorType := 0
    else if FMode = 'RGB' then
      ColorType := 2
    else
      ColorType := 6;
    IHDR[Length(IHDR) - 4] := ColorType;
    { deflate, the usual filters, not interlaced }
    IHDR[Length(IHDR) - 3] := 0;
    IHDR[Length(IHDR) - 2] := 0;
    IHDR[Length(IHDR) - 1] := 0;
    PngChunk(Result, 'IHDR', IHDR);
    Raw := nil;
    for Y := 0 to Height - 1 do
    begin
      SetLength(Raw, Length(Raw) + 1);
      { filter 0 in front of each row: the bytes are stored as they are }
      Raw[High(Raw)] := 0;
      AppendBytesRaw(Raw, RowBytes(Self, Y));
    end;
    { all rows in one chunk, compressed together }
    PngChunk(Result, 'IDAT', DeflateZlib(Raw));
    PngChunk(Result, 'IEND', nil);
    Exit;
  end;
  if FmtUpper = 'JPEG' then
  begin
    { JPEG has no opacity }
    if FMode = 'RGBA' then
      raise EImageError.Create(
        'cannot write mode RGBA as JPEG');
    MS := TMemoryStream.Create;
    try
      Writer := TFPWriterJPEG.Create;
      try
        { the writer of Free Pascal does the work, with its usual quality }
        TFPMemoryImage(FImg).SaveToStream(MS, Writer);
      finally
        Writer.Free;
      end;
      SetLength(Result, MS.Size);
      if MS.Size > 0 then
      begin
        MS.Position := 0;
        MS.ReadBuffer(Result[0], MS.Size);
      end;
    finally
      MS.Free;
    end;
    Exit;
  end;
  if FmtUpper = 'BMP' then
  begin
    MS := TMemoryStream.Create;
    try
      Writer := TFPWriterBMP.Create;
      try
        TFPMemoryImage(FImg).SaveToStream(MS, Writer);
      finally
        Writer.Free;
      end;
      SetLength(Result, MS.Size);
      if MS.Size > 0 then
      begin
        MS.Position := 0;
        MS.ReadBuffer(Result[0], MS.Size);
      end;
    finally
      MS.Free;
    end;
    Exit;
  end;
  raise EImageError.Create(Format(
    'unknown image format: %s', [FormatName]));
end;

procedure TImage.SaveToFile(const Filename: string);
var
  Ext, Fmt: string;
  DotPos, I: Integer;
  Data: TByteArray;
  FS: TFileStream;
begin
  DotPos := 0;
  { the last dot starts the extension }
  for I := Length(Filename) downto 1 do
    if Filename[I] = '.' then
    begin
      DotPos := I;
      Break;
    end;
  Ext := '';
  if DotPos > 0 then
    Ext := Copy(Filename, DotPos + 1, Length(Filename) - DotPos);
  Fmt := UpperCase(Ext);
  { jpg is the short name of JPEG }
  if (Fmt = 'JPG') then
    Fmt := 'JPEG';
  if not ((Fmt = 'PNG') or (Fmt = 'JPEG') or (Fmt = 'BMP')) then
    raise EImageError.Create(Format(
      'unknown file extension: .%s', [LowerAsciiStr(Ext)]));
  { first all bytes, then the file, so that an error leaves no half file }
  Data := SaveToBytes(Fmt);
  FS := TFileStream.Create(Filename, fmCreate);
  try
    if Length(Data) > 0 then
      FS.WriteBuffer(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

{ ---- opening ---- }

function SniffPngMode(const Data: TByteArray): string;
var
  CT: Byte;
begin
  Result := 'RGB';
  { too short for a head }
  if Length(Data) < 26 then
    Exit('RGB');
  { the byte 25 is the colour type in IHDR, behind signature, length, name,
    sizes and depth }
  CT := Data[25];
  case CT of
    0: Result := 'L';
    2: Result := 'RGB';
    { 3 is a palette: shown as RGB }
    3: Result := 'RGB';
    { 4 is gray with opacity; there is no such mode here }
    4: Result := 'RGBA';
    6: Result := 'RGBA';
  end;
end;

function SniffJpegMode(const Data: TByteArray): string;
var
  I, SegLen: Integer;
  Marker: Byte;
begin
  Result := 'RGB';
  { behind the two bytes that start the file }
  I := 2;
  while I + 3 < Length(Data) do
  begin
    { look for the next marker }
    if Data[I] <> $FF then
      Inc(I)
    else
    begin
      Marker := Data[I + 1];
      { the frame head of baseline, extended and progressive files }
      if (Marker = $C0) or (Marker = $C1) or
        (Marker = $C2) then
      begin
        { the number of components: 1 is gray; the file may be cut off inside
          this header }
        if (I + 9 < Length(Data)) and (Data[I + 9] = 1) then
          Exit('L');
        Exit('RGB');
      end;
      { the length of the segment counts its own two bytes }
      SegLen := (Integer(Data[I + 2]) shl 8) or
        Integer(Data[I + 3]);
      if SegLen < 2 then
        Break;
      I := I + 2 + SegLen;
    end;
  end;
end;

function OpenFromStreamData(const Data: TByteArray;
  const SourceDesc: string): TImage;
var
  MS: TMemoryStream;
  Img: TFPMemoryImage;
  Mode: string;
  Fmt: string;
begin
  Result := nil;
  { the first bytes tell the format, not the name of the file }
  if (Length(Data) >= 4) and (Data[0] = $89) and
    (Data[1] = Byte('P')) and (Data[2] = Byte('N')) and
    (Data[3] = Byte('G')) then
  begin
    Fmt := 'PNG';
    Mode := SniffPngMode(Data);
  end
  { FF D8 starts a JPEG }
  else if (Length(Data) >= 2) and (Data[0] = $FF) and
    (Data[1] = $D8) then
  begin
    Fmt := 'JPEG';
    Mode := SniffJpegMode(Data);
  end
  else if (Length(Data) >= 2) and (Data[0] = Byte('B')) and
    (Data[1] = Byte('M')) then
  begin
    Fmt := 'BMP';
    Mode := 'RGB';
  end
  else
    raise EImageError.Create(Format(
      'cannot identify image file %s', [SourceDesc]));
  MS := TMemoryStream.Create;
  try
    if Length(Data) > 0 then
      MS.WriteBuffer(Data[0], Length(Data));
    MS.Position := 0;
    Img := TFPMemoryImage.Create(0, 0);
    try
      if Fmt = 'PNG' then
        Img.LoadFromStream(MS, TFPReaderPNG.Create)
      else if Fmt = 'JPEG' then
        Img.LoadFromStream(MS, TFPReaderJPEG.Create)
      else
        Img.LoadFromStream(MS, TFPReaderBMP.Create);
    except
      { whatever the reader complains about, the message is that of Pillow }
      Img.Free;
      raise EImageError.Create(Format(
        'cannot identify image file %s', [SourceDesc]));
    end;
  finally
    MS.Free;
  end;
  Result := TImage.CreateEmpty;
  { the empty picture of the new object is replaced by the loaded one }
  Result.FImg.Free;
  Result.FImg := Img;
  Result.FMode := Mode;
  Result.FFormat := Fmt;
end;

function OpenImageFile(const Filename: string): TImage;
var
  FS: TFileStream;
  Data: TByteArray;
  N: Integer;
begin
  if not FileExists(Filename) then
    raise EImageError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [Filename]));
  FS := TFileStream.Create(Filename,
    fmOpenRead or fmShareDenyNone);
  try
    SetLength(Data, FS.Size);
    if FS.Size > 0 then
    begin
      N := FS.Read(Data[0], FS.Size);
      { the bytes that were read, if the file became shorter }
      SetLength(Data, N);
    end;
  finally
    FS.Free;
  end;
  Result := OpenFromStreamData(Data,
    Chr(39) + Filename + Chr(39));
end;

function OpenImageBytes(const Data: TByteArray): TImage;
begin
  Result := OpenFromStreamData(Data, '<bytes>');
end;

end.
