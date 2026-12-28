unit PdfPictures;

{ PdfPictures - pictures for the pages of a PDF file: JPEG and PNG files,
  and pixels from memory.

    Pic := TPdfPicture.CreateFromPixels('RGB', 2, 1, #255#0#0#0#0#255);
    Pic := TPdfPicture.CreateFromFile('photo.jpg');

  Translated from pdfbase/pdfutils.py, pdfgen/pdfimages.py, the class
  PDFImageXObject of pdfbase/pdfdoc.py and ImageReader of lib/utils.py of
  the package reportlab 5.2.0 (BSD; see NOTICE.md and
  LICENSE-reportlab.txt). A part of PdfWriter; see PdfCanvas.pas.

  Adaptations:
  - reportlab reads pictures with Pillow. This unit reads PNG itself, all
    its kinds, and brings them to the modes that Pillow gives them. The
    bytes of a JPEG file go into the PDF file as they are.
  - Of grey with 16 bits the upper 8 are taken; Pillow makes all that is
    above 255 white.
  - Other formats go through CreateFromPixels: the unit ImageX, for
    example, reads GIF and BMP.

  Not here: the .a85 files in which reportlab can keep pictures. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfObjects;

type
  { ImageReader }
  TPdfPicture = class
  private
    FWidth, FHeight: Integer;
    FMode, FPixels, FAlpha, FJpeg: string;
    procedure ReadPng(const Data: string);
    procedure Load(const Data, FileName: string);
  public
    constructor CreateFromFile(const FileName: string);
    { the bytes of a JPEG or PNG file }
    constructor CreateFromData(const Data: string);
    { Mode is L, RGB or CMYK with one, three or four bytes for a pixel,
      from the top left on. Alpha has one byte for a pixel: 255 covers
      what is below, 0 lets it through. }
    constructor CreateFromPixels(const AMode: string; AWidth,
      AHeight: Integer; const APixels: string; const AAlpha: string = '');
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
    { '' for a JPEG file }
    property Mode: string read FMode;
    property Pixels: string read FPixels;
    property Alpha: string read FAlpha;
    { the bytes of the JPEG file, or '' }
    property Jpeg: string read FJpeg;
  end;

  { PDFImageXObject }
  TPdfImage = class(TPdfObject)
  private
    FContent, FSpace: string;
    FFilters, FDecode: string;
    procedure Take(const Data: string; const Last: string);
  public
    Width, Height: Integer;
    { which colours are left out: pairs of lowest and highest value, for
      example six numbers for RGB }
    Mask: TIntArray;
    { the picture that tells how much each pixel covers }
    SMask: TPdfObject;
    constructor Create(ADoc: TPdfDocument; Picture: TPdfPicture;
      const AMask: array of Integer);
    { the transparency of a picture as a picture of its own }
    constructor CreateFromAlpha(ADoc: TPdfDocument; Picture: TPdfPicture);
    function Format: string; override;
  end;

{ readJPEGInfo(): size and number of colours of a JPEG file. EPdfError if
  it is none that a PDF file can hold. }
procedure ReadJpegInfo(const Data: string; out Width, Height,
  Colors: Integer);
{ the lines that draw the picture right in the content of a page }
function InlineImageCode(Picture: TPdfPicture): TStringArray;
{ aspectRatioFix(): the box that the picture gets. Anchor is one of nw, n,
  ne, w, c, e, sw, s and se. }
procedure FitPicture(KeepRatio: Boolean; const Anchor: string;
  var X, Y, Width, Height: Double; PicWidth, PicHeight: Double;
  AnchorAtXY: Boolean);

implementation

uses
  ZlibX;

procedure Bad(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPdfError.Create(Text);
end;

procedure ReadJpegInfo(const Data: string; out Width, Height,
  Colors: Integer);
var
  P: Integer;

  function Next: Integer;
  begin
    if P > Length(Data) then
      Bad('unexpected end of the JPEG file');
    Result := Ord(Data[P]);
    Inc(P);
  end;

  function Next2: Integer;
  begin
    Result := Next shl 8;
    Result := Result or Next;
  end;

var
  M: Integer;
begin
  Width := 0;
  Height := 0;
  Colors := 0;
  P := 1;
  while True do
  begin
    if Next <> $FF then
      Continue;
    M := Next;
    case M of
      $C0..$C2:
        begin
          Inc(P, 2);
          if Next <> 8 then
            Bad('JPEG must have 8 bits per component');
          Height := Next2;
          Width := Next2;
          Colors := Next;
          Exit;
        end;
      $C3, $C5..$CB, $CD..$CF:
        Bad('JPEG Unsupported JPEG marker: ' +
          LowerCase(IntToHex(M, 2)));
      $D0..$D8, $01: ;
    else
      M := Next2;
      Inc(P, M - 2);
      if P < 1 then
        Bad('bad JPEG file');
    end;
  end;
end;

{ ---- TPdfPicture ---- }

constructor TPdfPicture.CreateFromFile(const FileName: string);
var
  F: TFileStream;
  Data: string;
begin
  inherited Create;
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    Data := '';
    SetLength(Data, F.Size);
    if Data <> '' then
      F.ReadBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  Load(Data, FileName);
end;

constructor TPdfPicture.CreateFromData(const Data: string);
begin
  inherited Create;
  Load(Data, '(data)');
end;

procedure TPdfPicture.Load(const Data, FileName: string);
var
  Colors: Integer;
begin
  if System.Copy(Data, 1, 2) = #$FF#$D8 then
  begin
    ReadJpegInfo(Data, FWidth, FHeight, Colors);
    FJpeg := Data;
  end
  else if System.Copy(Data, 1, 8) = #$89'PNG'#13#10#26#10 then
    ReadPng(Data)
  else
    Bad('cannot identify image file ''' + FileName + '''');
end;

constructor TPdfPicture.CreateFromPixels(const AMode: string; AWidth,
  AHeight: Integer; const APixels, AAlpha: string);
var
  Bytes: Integer;
begin
  inherited Create;
  if AMode = 'L' then
    Bytes := 1
  else if AMode = 'RGB' then
    Bytes := 3
  else if AMode = 'CMYK' then
    Bytes := 4
  else
  begin
    Bytes := 0;
    Bad('mode ' + AMode + ' is not L, RGB or CMYK');
  end;
  if (Length(APixels) <> Int64(AWidth) * AHeight * Bytes) or
    ((AAlpha <> '') and (Length(AAlpha) <> Int64(AWidth) * AHeight)) then
    Bad('Wrong amount of data for image');
  FMode := AMode;
  FWidth := AWidth;
  FHeight := AHeight;
  FPixels := APixels;
  FAlpha := AAlpha;
end;

{ undo the filters of the rows of a PNG file: each row begins with the
  number of its filter }
procedure Unfilter(var Raw: string; At, RowBytes, Rows, Step: Integer);
var
  Y, X, Kind, A, B, C, P, Pa, Pb, Pc, Me: Integer;
begin
  for Y := 0 to Rows - 1 do
  begin
    Kind := Ord(Raw[At]);
    if Kind > 4 then
      Bad('bad filter in the PNG file');
    if Kind > 0 then
      for X := 1 to RowBytes do
      begin
        Me := At + X;
        A := 0;
        B := 0;
        C := 0;
        if X > Step then
          A := Ord(Raw[Me - Step]);
        if Y > 0 then
        begin
          B := Ord(Raw[Me - RowBytes - 1]);
          if X > Step then
            C := Ord(Raw[Me - RowBytes - 1 - Step]);
        end;
        case Kind of
          1: P := A;
          2: P := B;
          3: P := (A + B) div 2;
        else
          P := A + B - C;
          Pa := Abs(P - A);
          Pb := Abs(P - B);
          Pc := Abs(P - C);
          if (Pa <= Pb) and (Pa <= Pc) then
            P := A
          else if Pb <= Pc then
            P := B
          else
            P := C;
        end;
        Raw[Me] := Chr((Ord(Raw[Me]) + P) and $FF);
      end;
    Inc(At, RowBytes + 1);
  end;
end;

procedure TPdfPicture.ReadPng(const Data: string);
const
  { of the passes of an interlaced file: first column and row, steps }
  PASSES: array[0..6, 0..3] of Integer = ((0, 0, 8, 8), (4, 0, 8, 8),
    (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2));
var
  P, Len, Depth, Kind, Channels, Bits, Step, RowBytes, Pass, W, H, X, Y,
    Index, At, From, OutBytes: Integer;
  Tag, Zipped, Raw, Palette, Trans: string;
  Interlaced, HasAlpha: Boolean;

  function Int4(APos: Integer): Integer;
  var
    V: LongWord;
  begin
    V := LongWord(Ord(Data[APos])) shl 24 or
      LongWord(Ord(Data[APos + 1])) shl 16 or
      LongWord(Ord(Data[APos + 2])) shl 8 or LongWord(Ord(Data[APos + 3]));
    if V > $7FFFFFFF then
      Bad('bad PNG file');
    Result := Integer(V);
  end;

  procedure PutPixel(ToX, ToY: Integer);
  var
    V, Old: Integer;
  begin
    At := ToY * FWidth + ToX;
    if Kind = 3 then
    begin
      Old := X * Depth;
      V := (Ord(Raw[From + 1 + Old div 8]) shr (8 - Depth - Old mod 8)) and
        (1 shl Depth - 1);
      if 3 * V + 3 <= Length(Palette) then
        Move(Palette[3 * V + 1], FPixels[3 * At + 1], 3);
      if HasAlpha then
        if V < Length(Trans) then
          FAlpha[At + 1] := Trans[V + 1]
        else
          FAlpha[At + 1] := #255;
      Exit;
    end;
    if (Kind = 0) and (Depth < 16) then
    begin
      Old := X * Depth;
      V := (Ord(Raw[From + 1 + Old div 8]) shr (8 - Depth - Old mod 8)) and
        (1 shl Depth - 1);
      V := V * 255 div (1 shl Depth - 1);
      FillChar(FPixels[OutBytes * At + 1], OutBytes, V);
      Exit;
    end;
    { of 16 bits the upper ones are taken }
    Old := Depth div 8;
    if (Channels < 3) and (Depth = 16) then
      FillChar(FPixels[3 * At + 1], 3, Ord(Raw[From + 1 + (X * Channels) *
        Old]))
    else
      for V := 0 to OutBytes - 1 do
        FPixels[OutBytes * At + V + 1] := Raw[From + 1 +
          (X * Channels + V) * Old];
    if HasAlpha then
      FAlpha[At + 1] := Raw[From + 1 + (X * Channels + Channels - 1) *
        Old];
  end;

begin
  P := 9;
  Zipped := '';
  Palette := '';
  Trans := '';
  Depth := 0;
  Kind := 0;
  Interlaced := False;
  while P + 11 <= Length(Data) do
  begin
    Len := Int4(P);
    Tag := System.Copy(Data, P + 4, 4);
    Inc(P, 8);
    if Len > Length(Data) - P - 3 then
      Bad('unexpected end of the PNG file');
    if (Tag = 'IHDR') and (Len >= 13) then
    begin
      FWidth := Int4(P);
      FHeight := Int4(P + 4);
      Depth := Ord(Data[P + 8]);
      Kind := Ord(Data[P + 9]);
      Interlaced := Data[P + 12] <> #0;
    end
    else if Tag = 'PLTE' then
      Palette := System.Copy(Data, P, Len)
    else if Tag = 'tRNS' then
      Trans := System.Copy(Data, P, Len)
    else if Tag = 'IDAT' then
      Zipped := Zipped + System.Copy(Data, P, Len)
    else if Tag = 'IEND' then
      Break;
    Inc(P, Len + 4);
  end;
  if (FWidth < 1) or (FHeight < 1) or not (Kind in [0, 2, 3, 4, 6]) or
    not (Depth in [1, 2, 4, 8, 16]) or
    ((Kind in [2, 4, 6]) and (Depth < 8)) or
    ((Kind = 3) and (Depth > 8)) or
    (Int64(FWidth) * FHeight > 500000000) then
    Bad('bad header in the PNG file');
  Channels := 1;
  OutBytes := 1;
  FMode := 'L';
  if Kind = 2 then
    Channels := 3
  else if Kind = 4 then
    Channels := 2
  else if Kind = 6 then
    Channels := 4;
  { as Pillow does: black and white, and palettes, become RGB; so does
    grey with 16 bits }
  if (Kind in [2, 3, 6]) or (Depth = 16) or
    ((Kind = 0) and (Depth = 1)) then
  begin
    OutBytes := 3;
    FMode := 'RGB';
  end;
  HasAlpha := (Kind >= 4) or ((Kind = 3) and (Trans <> ''));
  Bits := Channels * Depth;
  Step := (Bits + 7) div 8;
  Raw := '';
  try
    Raw := PdfBasics.Inflate(Zipped);
  except
    on E: ZlibX.EZlibError do
      Bad(E.Message);
  end;
  SetLength(FPixels, FWidth * FHeight * OutBytes);
  FillChar(FPixels[1], Length(FPixels), 0);
  if HasAlpha then
    SetLength(FAlpha, FWidth * FHeight);
  From := 1;
  for Pass := 0 to 6 do
  begin
    if Interlaced then
    begin
      W := (FWidth - PASSES[Pass, 0] + PASSES[Pass, 2] - 1) div
        PASSES[Pass, 2];
      H := (FHeight - PASSES[Pass, 1] + PASSES[Pass, 3] - 1) div
        PASSES[Pass, 3];
    end
    else
    begin
      W := FWidth;
      H := FHeight;
    end;
    if (W > 0) and (H > 0) then
    begin
      RowBytes := (W * Bits + 7) div 8;
      if Length(Raw) - From + 1 < Int64(RowBytes + 1) * H then
        Bad('unexpected end of the PNG file');
      Unfilter(Raw, From, RowBytes, H, Step);
      for Y := 0 to H - 1 do
      begin
        for Index := 0 to W - 1 do
        begin
          X := Index;
          if Interlaced then
            PutPixel(PASSES[Pass, 0] + X * PASSES[Pass, 2],
              PASSES[Pass, 1] + Y * PASSES[Pass, 3])
          else
            PutPixel(X, Y);
        end;
        Inc(From, RowBytes + 1);
      end;
    end;
    if not Interlaced then
      Break;
  end;
end;

{ ---- TPdfImage ---- }

procedure TPdfImage.Take(const Data, Last: string);
begin
  FContent := Data;
  FFilters := '/' + Last;
  if PdfObjects.UseA85 then
  begin
    FContent := PdfBasics.Ascii85Encode(FContent);
    FFilters := '/ASCII85Decode ' + FFilters;
  end;
  FFilters := '[ ' + FFilters + ' ]';
end;

constructor TPdfImage.Create(ADoc: TPdfDocument; Picture: TPdfPicture;
  const AMask: array of Integer);
var
  I, W, H, Colors: Integer;
begin
  inherited Create(ADoc);
  Width := Picture.Width;
  Height := Picture.Height;
  if Picture.Jpeg <> '' then
  begin
    ReadJpegInfo(Picture.Jpeg, W, H, Colors);
    if Colors = 1 then
      FSpace := 'DeviceGray'
    else if Colors = 3 then
      FSpace := 'DeviceRGB'
    else
    begin
      FSpace := 'DeviceCMYK';
      FDecode := '[ 1 0 1 0 1 0 1 0 ]';
    end;
    Take(Picture.Jpeg, 'DCTDecode');
    Exit;
  end;
  if Picture.Mode = 'L' then
    FSpace := 'DeviceGray'
  else if Picture.Mode = 'RGB' then
    FSpace := 'DeviceRGB'
  else
    FSpace := 'DeviceCMYK';
  Take(PdfBasics.Deflate(Picture.Pixels), 'FlateDecode');
  SetLength(Mask, Length(AMask));
  for I := 0 to High(AMask) do
    Mask[I] := AMask[I];
end;

constructor TPdfImage.CreateFromAlpha(ADoc: TPdfDocument;
  Picture: TPdfPicture);
begin
  inherited Create(ADoc);
  Width := Picture.Width;
  Height := Picture.Height;
  FSpace := 'DeviceGray';
  FDecode := '[ 0 1 ]';
  Take(PdfBasics.Deflate(Picture.Alpha), 'FlateDecode');
end;

function TPdfImage.Format: string;
var
  S: TPdfStream;
  A: TPdfArray;
  I: Integer;
begin
  S := TPdfStream.Create(Doc, FContent);
  S.Dict.Put('Type', '/XObject');
  S.Dict.Put('Subtype', '/Image');
  S.Dict.Put('Width', IntToStr(Width));
  S.Dict.Put('Height', IntToStr(Height));
  S.Dict.Put('BitsPerComponent', '8');
  S.Dict.Put('ColorSpace', '/' + FSpace);
  if FDecode <> '' then
    S.Dict.Put('Decode', FDecode);
  S.Dict.Put('Filter', FFilters);
  if Length(Mask) > 0 then
  begin
    A := TPdfArray.Create(Doc);
    for I := 0 to High(Mask) do
      A.Add(IntToStr(Mask[I]));
    S.Dict.Put('Mask', A);
  end;
  if SMask <> nil then
    S.Dict.Put('SMask', SMask);
  Result := S.Format;
end;

{ ---- pictures in the content of a page ---- }

function InlineImageCode(Picture: TPdfPicture): TStringArray;
var
  Data, Space, A85: string;
  Lines: TStringArray;
  I, N, W, H, Colors: Integer;

  procedure Add(const S: string);
  begin
    if N > High(Lines) then
      SetLength(Lines, 2 * N + 16);
    Lines[N] := S;
    Inc(N);
  end;

begin
  Lines := nil;
  N := 0;
  A85 := '';
  if PdfObjects.UseA85 then
    A85 := '/A85 ';
  if Picture.Jpeg <> '' then
  begin
    ReadJpegInfo(Picture.Jpeg, W, H, Colors);
    if Colors = 1 then
      Space := 'DeviceGray'
    else if Colors = 3 then
      Space := 'DeviceRGB'
    else
      Space := 'DeviceCMYK';
    Add(Format('BI /W %d /H %d /BPC 8 /CS /%s /F [%s/DCT] ID',
      [W, H, Space, A85]));
    Data := Picture.Jpeg;
  end
  else
  begin
    Space := Picture.Mode;
    if Space = 'L' then
      Space := 'G';
    Add('BI');
    Add(Format('/W %d /H %d /BPC 8 /CS /%s /F [%s/Fl]',
      [Picture.Width, Picture.Height, Space, A85]));
    Add('ID');
    Data := PdfBasics.Deflate(Picture.Pixels);
  end;
  if PdfObjects.UseA85 then
    Data := PdfBasics.Ascii85Encode(Data);
  I := 1;
  while I <= Length(Data) do
  begin
    Add(System.Copy(Data, I, 60));
    Inc(I, 60);
  end;
  Add('EI');
  SetLength(Lines, N);
  Result := Lines;
end;

procedure FitPicture(KeepRatio: Boolean; const Anchor: string;
  var X, Y, Width, Height: Double; PicWidth, PicHeight: Double;
  AnchorAtXY: Boolean);
var
  Factor, Dx, Dy, OldW, OldH: Double;

  { is Anchor one of these? }
  function OneOf(const List: string): Boolean;
  begin
    Result := Pos(' ' + Anchor + ' ', ' ' + List + ' ') > 0;
  end;

begin
  if PdfBasics.IsAuto(Width) then
    Width := PicWidth;
  if PdfBasics.IsAuto(Height) then
    Height := PicHeight;
  if Width < 0 then
  begin
    Width := -Width;
    X := X - Width;
  end;
  if Height < 0 then
  begin
    Height := -Height;
    Y := Y - Height;
  end;
  if KeepRatio then
  begin
    PicWidth := Abs(PicWidth);
    PicHeight := Abs(PicHeight);
    Factor := Width / PicWidth;
    if Height / PicHeight < Factor then
      Factor := Height / PicHeight;
    OldW := Width;
    OldH := Height;
    Width := Factor * PicWidth - Double(1E-8);
    Height := Factor * PicHeight - Double(1E-8);
    if not AnchorAtXY then
    begin
      Dx := OldW - Width;
      Dy := OldH - Height;
      if OneOf('n c s') then
        X := X + Dx * 0.5
      else if OneOf('ne e se') then
        X := X + Dx;
      if OneOf('w c e') then
        Y := Y + Dy * 0.5
      else if OneOf('nw n ne') then
        Y := Y + Dy;
    end;
  end;
  if AnchorAtXY then
  begin
    if not OneOf('sw s se') then
      if OneOf('e c w') then
        Y := Y - Height / 2
      else
        Y := Y - Height;
    if not OneOf('nw w sw') then
      if OneOf('n c s') then
        X := X - Width / 2
      else
        X := X - Width;
  end;
end;

end.
