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
  fpwritebmp, zlib, GzipX;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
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
  if V < 0 then
    V := 0;
  if V > 255 then
    V := 255;
  Result := Word(V * 257);
end;

function TImage.To8(V: Word): Integer;
begin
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
  C := TFPMemoryImage(FImg).Colors[X, Y];
  Result := nil;
  SetLength(Result, Bands);
  if FMode = 'L' then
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
  NX := NormIndex(X, Width);
  NY := NormIndex(Y, Height);
  CheckXY(NX, NY);
  if FMode = 'L' then
  begin
    if Length(Vals) > 1 then
      raise EImageError.Create(
        'color must be int or single-element tuple');
  end
  else
  begin
    if (Length(Vals) <> 1) and (Length(Vals) <> Bands) then
      raise EImageError.Create(
        'color must be int, or tuple of one, three or four elements');
  end;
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
  CheckMode(Mode);
  if (W <= 0) or (H <= 0) then
    raise EImageError.Create(
      'height and width must be > 0');
  Result := TImage.CreateEmpty;
  Result.FMode := Mode;
  TFPMemoryImage(Result.FImg).SetSize(W, H);
  SetLength(Full, ModeBands(Mode));
  for I := 0 to High(Full) do
    Full[I] := 0;
  for I := 0 to High(ColorVals) do
    if I < Length(Full) then
      Full[I] := ColorVals[I];
  if Mode = 'RGBA' then
  begin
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
  Result := (19595 * R + 38470 * G + 7471 * B + 32768) shr 16;
end;

function TImage.ConvertTo(const NewMode: string): TImage;
var
  X, Y, L: Integer;
  Vals, Src: TInt64Array;
begin
  CheckMode(NewMode);
  Result := NewImage(NewMode, Width, Height, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
    begin
      Src := PixelValsAt(X, Y);
      Vals := nil;
      SetLength(Vals, ModeBands(NewMode));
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
  NW := BoxR - BoxL;
  NH := BoxB - BoxT;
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
        SX := Trunc((X + 0.5) * Width / NewW);
        SY := Trunc((Y + 0.5) * Height / NewH);
        if SX >= Width then
          SX := Width - 1;
        if SY >= Height then
          SY := Height - 1;
        Result.SetPixelVals(X, Y, PixelValsAt(SX, SY));
        Continue;
      end;
      if Filter = rsBilinear then
      begin
        FX := (X + 0.5) * Width / NewW - 0.5;
        FY := (Y + 0.5) * Height / NewH - 0.5;
        if FX < 0 then
          FX := 0;
        if FY < 0 then
          FY := 0;
        if FX > Width - 1 then
          FX := Width - 1;
        if FY > Height - 1 then
          FY := Height - 1;
        IX0 := Trunc(FX);
        IY0 := Trunc(FY);
        IX1 := IX0 + 1;
        if IX1 >= Width then
          IX1 := Width - 1;
        IY1 := IY0 + 1;
        if IY1 >= Height then
          IY1 := Height - 1;
        FX0 := FX - IX0;
        FY0 := FY - IY0;
        FX1 := 1 - FX0;
        FY1 := 1 - FY0;
        for PX := 0 to Bands - 1 do
        begin
          A00 := PixelValsAt(IX0, IY0)[PX];
          A10 := PixelValsAt(IX1, IY0)[PX];
          A01 := PixelValsAt(IX0, IY1)[PX];
          A11 := PixelValsAt(IX1, IY1)[PX];
          Vals[PX] := Trunc(A00 * FX1 * FY1 + A10 * FX0 * FY1 +
            A01 * FX1 * FY0 + A11 * FX0 * FY0 + 0.5);
        end;
        Result.SetPixelVals(X, Y, Vals);
        Continue;
      end;
      { BOX: area-weighted average over the source rectangle }
      SrcX0 := X * Width / NewW;
      SrcX1 := (X + 1) * Width / NewW;
      SrcY0 := Y * Height / NewH;
      SrcY1 := (Y + 1) * Height / NewH;
      for PX := 0 to Bands - 1 do
        Acc[PX] := 0;
      WSum := 0;
      IX0 := Trunc(SrcX0);
      IX1 := Trunc(SrcX1);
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
        FY := DMin(SrcY1, PY + 1.0) -
          DMax(SrcY0, PY * 1.0);
        if FY <= 0 then
          Continue;
        for PX := IX0 to IX1 do
        begin
          FX := DMin(SrcX1, PX + 1.0) -
            DMax(SrcX0, PX * 1.0);
          if FX <= 0 then
            Continue;
          WSum := WSum + FX * FY;
          SrcVals := PixelValsAt(PX, PY);
          for PB := 0 to Bands - 1 do
            Acc[PB] := Acc[PB] + SrcVals[PB] * FX * FY;
        end;
      end;
      for PB := 0 to Bands - 1 do
        if WSum > 0 then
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
      Result.SetPixelVals(X, Y,
        PixelValsAt(X, Height - 1 - Y));
end;

function TImage.Rotate90CW: TImage;
var
  X, Y: Integer;
begin
  Result := NewImage(FMode, Height, Width, []);
  Result.FFormat := FFormat;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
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
      Result.SetPixelVals(Y, Width - 1 - X,
        PixelValsAt(X, Y));
end;

{ ---- PNG writing (manual, colortype by mode) ---- }

procedure AppendLe32(var B: TByteArray; V: UInt32);
begin
  SetLength(B, Length(B) + 4);
  B[Length(B) - 4] := Byte(V and $FF);
  B[Length(B) - 3] := Byte((V shr 8) and $FF);
  B[Length(B) - 2] := Byte((V shr 16) and $FF);
  B[Length(B) - 1] := Byte((V shr 24) and $FF);
end;

procedure AppendBe32(var B: TByteArray; V: UInt32);
begin
  SetLength(B, Length(B) + 4);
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
  AppendBe32(OutB, UInt32(Length(Data)));
  AppendStrRaw(OutB, CType);
  AppendBytesRaw(OutB, Data);
  CrcData := nil;
  AppendStrRaw(CrcData, CType);
  AppendBytesRaw(CrcData, Data);
  AppendBe32(OutB, GzipX.Crc32Of(CrcData));
end;

function DeflateZlib(const Data: TByteArray): TByteArray;
var
  Strm: z_stream;
  Ret, Produced: Integer;
  Chunk: array[0..16383] of Byte;
begin
  Result := nil;
  FillChar(Strm, SizeOf(Strm), 0);
  Ret := deflateInit2_(Strm, 6, Z_DEFLATED, 15, 8,
    Z_DEFAULT_STRATEGY, zlibVersion, SizeOf(Strm));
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
      Ret := deflate(Strm, Z_FINISH);
      Produced := SizeOf(Chunk) - Strm.avail_out;
      if Produced > 0 then
      begin
        SetLength(Result, Length(Result) + Produced);
        Move(Chunk[0], Result[Length(Result) - Produced], Produced);
      end;
    until Ret = Z_STREAM_END;
  finally
    deflateEnd(Strm);
  end;
end;

function StrBytesSig: TByteArray;
begin
  Result := nil;
  SetLength(Result, 8);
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
    IHDR := nil;
    AppendBe32(IHDR, UInt32(Width));
    AppendBe32(IHDR, UInt32(Height));
    SetLength(IHDR, Length(IHDR) + 5);
    IHDR[Length(IHDR) - 5] := 8;
    if FMode = 'L' then
      ColorType := 0
    else if FMode = 'RGB' then
      ColorType := 2
    else
      ColorType := 6;
    IHDR[Length(IHDR) - 4] := ColorType;
    IHDR[Length(IHDR) - 3] := 0;
    IHDR[Length(IHDR) - 2] := 0;
    IHDR[Length(IHDR) - 1] := 0;
    PngChunk(Result, 'IHDR', IHDR);
    Raw := nil;
    for Y := 0 to Height - 1 do
    begin
      SetLength(Raw, Length(Raw) + 1);
      Raw[High(Raw)] := 0;
      AppendBytesRaw(Raw, RowBytes(Self, Y));
    end;
    PngChunk(Result, 'IDAT', DeflateZlib(Raw));
    PngChunk(Result, 'IEND', nil);
    Exit;
  end;
  if FmtUpper = 'JPEG' then
  begin
    if FMode = 'RGBA' then
      raise EImageError.Create(
        'cannot write mode RGBA as JPEG');
    MS := TMemoryStream.Create;
    try
      Writer := TFPWriterJPEG.Create;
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
  if (Fmt = 'JPG') then
    Fmt := 'JPEG';
  if not ((Fmt = 'PNG') or (Fmt = 'JPEG') or (Fmt = 'BMP')) then
    raise EImageError.Create(Format(
      'unknown file extension: .%s', [LowerAsciiStr(Ext)]));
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
  if Length(Data) < 26 then
    Exit('RGB');
  CT := Data[25];
  case CT of
    0: Result := 'L';
    2: Result := 'RGB';
    3: Result := 'RGB';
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
  I := 2;
  while I + 3 < Length(Data) do
  begin
    if Data[I] <> $FF then
      Inc(I)
    else
    begin
      Marker := Data[I + 1];
      if (Marker = $C0) or (Marker = $C1) or
        (Marker = $C2) then
      begin
        { the file may be cut off inside this header }
        if (I + 9 < Length(Data)) and (Data[I + 9] = 1) then
          Exit('L');
        Exit('RGB');
      end;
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
  if (Length(Data) >= 4) and (Data[0] = $89) and
    (Data[1] = Byte('P')) and (Data[2] = Byte('N')) and
    (Data[3] = Byte('G')) then
  begin
    Fmt := 'PNG';
    Mode := SniffPngMode(Data);
  end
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
      Img.Free;
      raise EImageError.Create(Format(
        'cannot identify image file %s', [SourceDesc]));
    end;
  finally
    MS.Free;
  end;
  Result := TImage.CreateEmpty;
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
