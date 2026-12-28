unit PdfFonts;

{ PdfFonts - the fonts of a PDF file: the 14 that every viewer has, and
  TrueType fonts of which the used letters are put into the file.

    PdfFonts.RegisterTrueType('Vera', 'Vera.ttf');
    W := PdfFonts.StringWidth('Hello', 'Vera', 12);

  Translated from pdfbase/pdfmetrics.py, pdfbase/ttfonts.py,
  pdfbase/rl_codecs.py and lib/fonts.py of the package reportlab 5.2.0 (BSD;
  see NOTICE.md and LICENSE-reportlab.txt). The widths and encodings in
  pdf_fontdata.inc are read out of reportlab by src/reportlab_fontdata.py.
  A part of PdfWriter; see PdfCanvas.pas.

  Adaptations:
  - Texts are UTF-8. A letter that a standard font does not have is taken
    from Symbol or ZapfDingbats, as in reportlab; one that none of them
    has is a black box.
  - Font is TStandardFont and TTFont is TTrueTypeFont. The library keeps
    the fonts that are registered and frees them at the end.
  - What a TrueType font has used is kept by the document.

  Not here: Type 1 fonts from files (AFM and PFB), CID fonts, own
  encodings, and the shaping of texts with HarfBuzz. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfObjects;

type
  { TTFError }
  ETtfError = class(EPdfError);

  TPdfFont = class
  public
    { fontName, and the name of its typeface }
    Name, FaceName: string;
    { in thousandths of the size; Descent is negative }
    Ascent, Descent: Double;
    { only the letters in use are put into the file }
    Dynamic: Boolean;
    function StringWidth(const Text: string; Size: Double): Double;
      virtual; abstract;
    procedure AddObjects(ADoc: TPdfDocument); virtual;
  end;

  { a piece of a text in one font }
  TStandardFont = class;
  TFontRun = record
    Font: TStandardFont;
    { the codes of the font }
    Codes: string;
  end;
  TFontRuns = array of TFontRun;

  { Font: one of the 14 standard typefaces with an encoding }
  TStandardFont = class(TPdfFont)
  private
    FEncoding: Integer;
    FNotdef: TStandardFont;
    FOthers: array of TStandardFont;
    { the codes of the characters below 256; -1 is none }
    FDirect: array[0..255] of SmallInt;
    procedure Split(const Cps: TIntArray; First, Stop, Which: Integer;
      var Runs: TFontRuns);
  public
    EncodingName: string;
    { by the code of the letter }
    Widths: array[0..255] of Integer;
    constructor Create(const AName, AFaceName: string;
      const AEncodingName: string = 'WinAnsiEncoding');
    { the code of a character, or -1 }
    function CodeOf(Cp: Integer): Integer;
    { unicode2T1() }
    function Runs(const Text: string): TFontRuns;
    function StringWidth(const Text: string; Size: Double): Double;
      override;
    procedure AddObjects(ADoc: TPdfDocument); override;
  end;

  { a number for each of some characters }
  TCodeMap = class
  private
    FPages: array[0..$10FF] of TIntArray;
  public
    { -1 if there is none }
    function Get(Code: Integer): Integer;
    procedure Put(Code, Value: Integer);
  end;

  TTtfTable = record
    Tag: string;
    Checksum, Offset, Length: LongWord;
  end;

  TSubsetRun = record
    Subset: Integer;
    Codes: string;
  end;
  TSubsetRuns = array of TSubsetRun;

  { TTFontFile and TTFontFace: a TrueType font from a file }
  TTtfFace = class
  private
    FData: string;
    FPos: Integer;
    FKind: string;
    FTables: array of TTtfTable;
    FGlyphMap: TCodeMap;
    FAdvances, FBearings, FGlyphPos: TIntArray;
    FFull, FAnyChars: Boolean;
    procedure Need(APos, Count: Integer);
    function UShortAt(APos: Integer): Integer;
    function ULongAt(APos: Integer): LongWord;
    function ReadUShort: Integer;
    function ReadShort: Integer;
    function ReadULong: LongWord;
    procedure Skip(Count: Integer);
    function ReadHeader: Boolean;
    procedure ReadCollection(Index: Integer);
    procedure ReadDirectory(Validate: Boolean);
    function TableIndex(const Tag: string): Integer;
    function SeekTable(const Tag: string): Integer;
    function TableData(const Tag: string): string;
    procedure ReadNames;
    procedure ReadMetrics;
    procedure ReadCharMap;
    procedure Map(Code, Glyph: Integer);
    procedure CheckVersion(const Tag, What: string);
  public
    FileName: string;
    { the names in the font; Name is the PostScript name }
    Name, FamilyName, StyleName, FullName, UniqueId: string;
    { -0, -1 and so on in a collection }
    SubfontName: string;
    UnitsPerEm, NumGlyphs, StemV, Flags: Integer;
    Ascent, Descent, CapHeight, ItalicAngle, DefaultWidth: Double;
    UnderlinePosition, UnderlineThickness: Integer;
    BBox: array[0..3] of Double;
    { the bytes of the file }
    constructor Create(const AFileName, Data: string;
      Validate: Boolean = False; SubfontIndex: Integer = 0);
    destructor Destroy; override;
    { from units of the font to thousandths }
    function Scale(V: Double): Double;
    function HasChar(Code: Integer): Boolean;
    { of U+Code, in thousandths of the size }
    function CharWidth(Code: Integer): Double;
    { a font file with only these characters; their codes there are 0, 1
      and so on }
    function MakeSubset(const Subset: TIntArray): string;
  end;

  { TTFont }
  TTrueTypeFont = class(TPdfFont)
  private
    FFace: TTtfFace;
    FAsciiReadable: Boolean;
  public
    { FileName is looked up in TtfSearchPath too. AsciiReadable keeps the
      codes of ASCII letters as they are. }
    constructor Create(const AName, AFileName: string;
      Validate: Boolean = False; SubfontIndex: Integer = 0;
      AsciiReadable: Boolean = True);
    { the bytes of a font file }
    constructor CreateFromData(const AName, Data: string;
      const AFileName: string = '(ttf)'; Validate: Boolean = False;
      SubfontIndex: Integer = 0; AsciiReadable: Boolean = True);
    destructor Destroy; override;
    function StringWidth(const Text: string; Size: Double): Double;
      override;
    { the text in the codes that this document has for it }
    function SplitString(const Text: string; ADoc: TPdfDocument):
      TSubsetRuns;
    { the name of a subset in the content of a page: /F1+0 }
    function SubsetName(Subset: Integer; ADoc: TPdfDocument): string;
    property Face: TTtfFace read FFace;
  end;

{ the names of the 14 fonts }
function StandardFonts: TStringArray;
{ the font with this name; the standard ones are always there. The library
  owns it. }
function GetFont(const Name: string): TPdfFont;
function TryGetFont(const Name: string; out Font: TPdfFont): Boolean;
{ from now on the library owns the font }
procedure RegisterFont(Font: TPdfFont);
{ registerFont(TTFont(Name, FileName)) }
procedure RegisterTrueType(const Name, FileName: string;
  SubfontIndex: Integer = 0);
function RegisteredFontNames: TStringArray;
{ which fonts are the bold and the italic of a family, for <b> and <i> }
procedure RegisterFontFamily(const Family: string;
  const Normal: string = ''; const Bold: string = '';
  const Italic: string = ''; const BoldItalic: string = '');

{ stringWidth() }
function StringWidth(const Text, FontName: string; Size: Double): Double;
procedure GetAscentDescent(const FontName: string; Size: Double;
  out Ascent, Descent: Double);
function GetAscent(const FontName: string; Size: Double): Double;
function GetDescent(const FontName: string; Size: Double): Double;

{ the font of a family, as bold or italic: tt2ps() }
function FamilyFont(const Family: string; Bold, Italic: Boolean): string;
{ the family of a font: ps2tt() }
procedure FontFamily(const FontName: string; out Family: string;
  out Bold, Italic: Boolean);
procedure AddMapping(const Family: string; Bold, Italic: Boolean;
  const FontName: string);

{ the text in PDFDocEncoding; False if a letter is not in it }
function EncodePdfDoc(const Text: string; out Bytes: string): Boolean;
{ the signs that the font Symbol has at the places of these letters: a
  gives alpha }
function SymbolText(const Text: string): string;

var
  { where font files are looked for }
  TtfSearchPath: array of string;

implementation

uses
  Contnrs, PyStr;

{$I pdf_fontdata.inc}

const
  { where in the tables an encoding is }
  ENC_NAMES: array[0..6] of string = ('WinAnsiEncoding',
    'MacRomanEncoding', 'StandardEncoding', 'SymbolEncoding',
    'ZapfDingbatsEncoding', 'PDFDocEncoding', 'MacExpertEncoding');
  ENC_PDFDOC = 5;
  ENC_VECTORS: array[0..6] of string = (VEC_WINANSI, VEC_MACROMAN,
    VEC_STANDARD, VEC_SYMBOL, VEC_ZAPFDINGBATS, VEC_PDFDOC,
    VEC_MACEXPERT);
  ENC_MAPS: array[0..6] of string = (MAP_WINANSI, MAP_MACROMAN,
    MAP_STANDARD, MAP_SYMBOL, MAP_ZAPFDINGBATS, MAP_PDFDOC,
    MAP_MACEXPERT);

type
  { a family with its style, and the font for it }
  TFamilyEntry = record
    Family, FontName: string;
    Bold, Italic: Boolean;
  end;

var
  { characters and codes of the encodings, read when needed }
  EncChars, EncCodes: array[0..6] of TIntArray;
  Fonts: TStringList;
  Owned: TFPObjectList;
  Families: array of TFamilyEntry;
  { font names in small letters, and where in Families they first were }
  PsNames: array of TFamilyEntry;

function HexDigit(C: Char): Integer;
begin
  Result := Ord(C) - 48;
  if Result > 9 then
    Dec(Result, 7);
end;

procedure LoadEncoding(E: Integer);
var
  I, J, V: Integer;
begin
  if EncChars[E] <> nil then
    Exit;
  SetLength(EncCodes[E], Length(ENC_MAPS[E]) div 6);
  SetLength(EncChars[E], Length(ENC_MAPS[E]) div 6);
  for I := 0 to High(EncChars[E]) do
  begin
    V := 0;
    for J := 1 to 6 do
      V := V shl 4 or HexDigit(ENC_MAPS[E][6 * I + J]);
    EncChars[E][I] := V shr 8;
    EncCodes[E][I] := V and $FF;
  end;
end;

{ the code of a character in an encoding, or -1 }
function EncodeChar(E, Cp: Integer): Integer;
var
  Lo, Hi, M: Integer;
begin
  Lo := 0;
  Hi := High(EncChars[E]);
  while Lo <= Hi do
  begin
    M := (Lo + Hi) div 2;
    if EncChars[E][M] = Cp then
      Exit(EncCodes[E][M]);
    if EncChars[E][M] < Cp then
      Lo := M + 1
    else
      Hi := M - 1;
  end;
  Result := -1;
end;

function SymbolText(const Text: string): string;
const
  SYMBOLS = 3;
var
  Cps: TIntArray;
  I, J: Integer;
begin
  LoadEncoding(SYMBOLS);
  Cps := PyStr.CodePoints(Text);
  for I := 0 to High(Cps) do
  begin
    if Cps[I] > 255 then
      { DOWNPORT: raise -> error code }
      raise EPyKeyError.Create(IntToStr(Cps[I]));
    J := High(EncCodes[SYMBOLS]);
    while (J >= 0) and (EncCodes[SYMBOLS][J] <> Cps[I]) do
      Dec(J);
    if J >= 0 then
      Cps[I] := EncChars[SYMBOLS][J]
    else
      Cps[I] := 0;
  end;
  Result := PyStr.FromCodePoints(Cps);
end;

function EncodePdfDoc(const Text: string; out Bytes: string): Boolean;
var
  Cps: TIntArray;
  I, C: Integer;
begin
  LoadEncoding(ENC_PDFDOC);
  Cps := PyStr.CodePoints(Text);
  Bytes := '';
  SetLength(Bytes, Length(Cps));
  for I := 0 to High(Cps) do
  begin
    C := EncodeChar(ENC_PDFDOC, Cps[I]);
    if C < 0 then
      Exit(False);
    Bytes[I + 1] := Chr(C);
  end;
  Result := True;
end;

{ ---- TPdfFont and TStandardFont ---- }

procedure TPdfFont.AddObjects(ADoc: TPdfDocument);
begin
  { fonts that are written whole do it here }
end;

constructor TStandardFont.Create(const AName, AFaceName,
  AEncodingName: string);
var
  F, E, I, J: Integer;
  Names, Parts: TStringArray;
  Wide: TStringList;
begin
  inherited Create;
  Name := AName;
  FaceName := AFaceName;
  EncodingName := AEncodingName;
  F := 0;
  while (F <= High(FACES)) and (FACES[F].Name <> AFaceName) do
    Inc(F);
  if F > High(FACES) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('getTypeFace: no afm found for faceName=''' +
      AFaceName + '''');
  E := 0;
  while (E <= High(ENC_NAMES)) and (ENC_NAMES[E] <> AEncodingName) do
    Inc(E);
  if E > High(ENC_NAMES) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + AEncodingName + '''');
  FEncoding := E;
  LoadEncoding(E);
  Ascent := FACES[F].Ascent;
  Descent := FACES[F].Descent;
  for I := 0 to 255 do
  begin
    Widths[I] := 0;
    FDirect[I] := EncodeChar(E, I);
  end;
  Wide := TStringList.Create;
  try
    Wide.CaseSensitive := True;
    Wide.UseLocale := False;
    Parts := PyStr.Split(FACES[F].Widths, ' ');
    for I := 0 to Length(Parts) div 2 - 1 do
      Wide.AddObject(Parts[2 * I],
        TObject(PtrInt(StrToInt(Parts[2 * I + 1]))));
    Wide.Sort;
    Wide.Sorted := True;
    Names := PyStr.Split(ENC_VECTORS[E], ' ');
    for I := 0 to 255 do
      if Wide.Find(Names[I], J) then
        Widths[I] := PtrInt(Wide.Objects[J]);
  finally
    Wide.Free;
  end;
  if AName = 'ZapfDingbats' then
    FNotdef := Self
  else
    FNotdef := GetFont('ZapfDingbats') as TStandardFont;
  if (AFaceName <> 'Symbol') and (AFaceName <> 'ZapfDingbats') then
  begin
    SetLength(FOthers, 2);
    FOthers[0] := GetFont('Symbol') as TStandardFont;
    FOthers[1] := FNotdef;
  end;
end;

function TStandardFont.CodeOf(Cp: Integer): Integer;
begin
  if (Cp >= 0) and (Cp < 256) then
    Result := FDirect[Cp]
  else
    Result := EncodeChar(FEncoding, Cp);
end;

procedure AddRun(var Runs: TFontRuns; Font: TStandardFont;
  const Codes: string);
begin
  SetLength(Runs, Length(Runs) + 1);
  Runs[High(Runs)].Font := Font;
  Runs[High(Runs)].Codes := Codes;
end;

{ Which is 0 for this font and more for the ones that help out }
procedure TStandardFont.Split(const Cps: TIntArray; First, Stop,
  Which: Integer; var Runs: TFontRuns);
var
  Font: TStandardFont;
  I, Start, C: Integer;
  Codes: string;
begin
  Font := Self;
  if Which > 0 then
    Font := FOthers[Which - 1];
  I := First;
  while I < Stop do
  begin
    Codes := '';
    while I < Stop do
    begin
      C := Font.CodeOf(Cps[I]);
      if C < 0 then
        Break;
      Codes := Codes + Chr(C);
      Inc(I);
    end;
    if Codes <> '' then
      AddRun(Runs, Font, Codes);
    if I >= Stop then
      Break;
    Start := I;
    while (I < Stop) and (Font.CodeOf(Cps[I]) < 0) do
      Inc(I);
    if Which < Length(FOthers) then
      Split(Cps, Start, I, Which + 1, Runs)
    else
      AddRun(Runs, Font.FNotdef, StringOfChar('n', I - Start));
  end;
end;

function TStandardFont.Runs(const Text: string): TFontRuns;
var
  Cps: TIntArray;
begin
  Result := nil;
  Cps := PyStr.CodePoints(Text);
  Split(Cps, 0, Length(Cps), 0, Result);
end;

function TStandardFont.StringWidth(const Text: string; Size: Double):
  Double;
var
  Parts: TFontRuns;
  I, J: Integer;
  Sum: Int64;
begin
  Sum := 0;
  Parts := Runs(Text);
  for I := 0 to High(Parts) do
    for J := 1 to Length(Parts[I].Codes) do
      Inc(Sum, Parts[I].Font.Widths[Ord(Parts[I].Codes[J])]);
  Result := Sum * Double(0.001) * Size;
end;

{ the dictionary with all the fonts of the document }
function FontDict(ADoc: TPdfDocument): TPdfDict;
begin
  Result := ADoc.FindObject(PdfObjects.BASIC_FONTS) as TPdfDict;
end;

procedure TStandardFont.AddObjects(ADoc: TPdfDocument);
var
  D: TPdfDict;
  Inner: string;
begin
  Inner := 'F' + IntToStr(ADoc.FontCount + 1);
  D := TPdfDict.Create(ADoc);
  D.RefOnly := True;
  D.Put('Type', '/Font');
  D.Put('Subtype', '/Type1');
  D.PutName('Name', Inner);
  D.PutName('BaseFont', FaceName);
  if (EncodingName = 'WinAnsiEncoding') or
    (EncodingName = 'MacRomanEncoding') or
    (EncodingName = 'MacExpertEncoding') then
    D.Put('Encoding', '/' + EncodingName);
  ADoc.Reference(D, Inner);
  FontDict(ADoc).Put(Inner, D);
  ADoc.AddFontMapping(Name, '/' + Inner);
end;

{ ---- TCodeMap ---- }

function TCodeMap.Get(Code: Integer): Integer;
begin
  Result := -1;
  if (Code >= 0) and (Code <= $10FFFF) and
    (FPages[Code shr 8] <> nil) then
    Result := FPages[Code shr 8][Code and $FF];
end;

procedure TCodeMap.Put(Code, Value: Integer);
var
  I: Integer;
begin
  if (Code < 0) or (Code > $10FFFF) then
    Exit;
  if FPages[Code shr 8] = nil then
  begin
    SetLength(FPages[Code shr 8], 256);
    for I := 0 to 255 do
      FPages[Code shr 8][I] := -1;
  end;
  FPages[Code shr 8][Code and $FF] := Value;
end;

{ ---- reading a TrueType file ---- }

const
  GF_ARGS_ARE_WORDS = 1;
  GF_HAVE_SCALE = 8;
  GF_MORE_COMPONENTS = 32;
  GF_HAVE_XY_SCALE = 64;
  GF_HAVE_TWO_BY_TWO = 128;
  FF_FIXED = 1;
  FF_SYMBOLIC = 4;
  FF_NONSYMBOLIC = 32;
  FF_ITALIC = 64;
  FF_FORCEBOLD = 1 shl 18;

function PackUShort(V: Integer): string;
begin
  Result := Chr((V shr 8) and $FF) + Chr(V and $FF);
end;

function PackULong(V: LongWord): string;
begin
  Result := Chr(V shr 24) + Chr((V shr 16) and $FF) +
    Chr((V shr 8) and $FF) + Chr(V and $FF);
end;

procedure SetUShort(var S: string; Offset, V: Integer);
begin
  S[Offset + 1] := Chr((V shr 8) and $FF);
  S[Offset + 2] := Chr(V and $FF);
end;

{ the sum of all the four-byte numbers }
function CalcChecksum(const S: string): LongWord;
var
  I: Integer;
  Sum: QWord;
begin
  Sum := 0;
  for I := 0 to Length(S) - 1 do
    Inc(Sum, QWord(Ord(S[I + 1])) shl (8 * (3 - I and 3)));
  Result := LongWord(Sum and $FFFFFFFF);
end;

function Hex32(V: LongWord): string;
begin
  Result := '0X' + IntToHex(V, 8);
end;

constructor TTtfFace.Create(const AFileName, Data: string;
  Validate: Boolean; SubfontIndex: Integer);
var
  Sum: LongWord;
begin
  inherited Create;
  FileName := AFileName;
  FData := Data;
  FKind := 'TTF';
  FGlyphMap := TCodeMap.Create;
  if ReadHeader then
    ReadCollection(SubfontIndex)
  else
  begin
    if Validate then
    begin
      Sum := CalcChecksum(FData);
      if Sum <> $B1B0AFBA then
        { DOWNPORT: raise -> error code }
        raise ETtfError.Create('TTF file "' + FileName +
          '": invalid checksum ' + Hex32(Sum) +
          ' (expected 0xB1B0AFBA) len: ' + IntToStr(Length(FData)) +
          ' &3: ' + IntToStr(Length(FData) and 3));
    end;
    ReadDirectory(Validate);
  end;
  ReadNames;
  ReadMetrics;
  ReadCharMap;
end;

destructor TTtfFace.Destroy;
begin
  FGlyphMap.Free;
  inherited Destroy;
end;

procedure TTtfFace.Need(APos, Count: Integer);
begin
  if (APos < 0) or (APos > Length(FData) - Count) then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('unexpected end of the font "' + FileName + '"');
end;

function TTtfFace.UShortAt(APos: Integer): Integer;
begin
  Need(APos, 2);
  Result := Ord(FData[APos + 1]) shl 8 or Ord(FData[APos + 2]);
end;

function TTtfFace.ULongAt(APos: Integer): LongWord;
begin
  Need(APos, 4);
  Result := LongWord(Ord(FData[APos + 1])) shl 24 or
    LongWord(Ord(FData[APos + 2])) shl 16 or
    LongWord(Ord(FData[APos + 3])) shl 8 or LongWord(Ord(FData[APos + 4]));
end;

function TTtfFace.ReadUShort: Integer;
begin
  Result := UShortAt(FPos);
  Inc(FPos, 2);
end;

function TTtfFace.ReadShort: Integer;
begin
  Result := ReadUShort;
  if Result > $7FFF then
    Dec(Result, $10000);
end;

function TTtfFace.ReadULong: LongWord;
begin
  Result := ULongAt(FPos);
  Inc(FPos, 4);
end;

procedure TTtfFace.Skip(Count: Integer);
begin
  Inc(FPos, Count);
end;

{ True for a collection of fonts }
function TTtfFace.ReadHeader: Boolean;
var
  Version: LongWord;
begin
  if FPos > Length(FData) - 4 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('"' + FileName + '" is not a ' + FKind +
      ' file: can''t read version');
  Version := ReadULong;
  if Version = $4F54544F then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create(FKind + ' file "' + FileName +
      '": postscript outlines are not supported');
  Result := (Version = $74746366) and (FKind = 'TTF');
  if not Result and (Version <> $00010000) and
    (Version <> $74727565) then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Not a recognized TrueType font: version=0x' +
      IntToHex(Version, 8));
end;

procedure TTtfFace.ReadCollection(Index: Integer);
var
  Version, Count: LongWord;
  Dummy: Boolean;
begin
  Version := ReadULong;
  FKind := 'TTC';
  if (Version <> $00010000) and (Version <> $00020000) then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('"' + FileName +
      '" is not a TTC file: can''t read version 0x' +
      LowerCase(IntToHex(Version, 8)));
  Count := ReadULong;
  if (Index < 0) or (Int64(Index) >= Count) then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('TTC file "' + FileName +
      '": bad subfontIndex ' + IntToStr(Index) + ' not in [0,' +
      IntToStr(Int64(Count) - 1) + ']');
  FPos := ULongAt(FPos + 4 * Index);
  Dummy := ReadHeader;
  ReadDirectory(Dummy);
  SubfontName := '-' + IntToStr(Index);
end;

procedure TTtfFace.ReadDirectory(Validate: Boolean);
var
  I, Count: Integer;
  Sum: LongWord;
  Data: string;
begin
  if FPos > Length(FData) - 8 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Corrupt ' + FKind + ' file "' + FileName +
      '" cannot read Table Directory');
  Count := ReadUShort;
  Skip(6);
  if FPos > Length(FData) - 16 * Count then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Corrupt ' + FKind + ' file "' + FileName +
      '" cannot read Table Directory');
  SetLength(FTables, Count);
  for I := 0 to Count - 1 do
  begin
    FTables[I].Tag := System.Copy(FData, FPos + 1, 4);
    Skip(4);
    FTables[I].Checksum := ReadULong;
    FTables[I].Offset := ReadULong;
    FTables[I].Length := ReadULong;
  end;
  if not Validate then
    Exit;
  for I := 0 to Count - 1 do
  begin
    Data := TableData(FTables[I].Tag);
    if (FTables[I].Tag = 'head') and (Length(Data) >= 12) then
    begin
      SetUShort(Data, 8, 0);
      SetUShort(Data, 10, 0);
    end;
    Sum := CalcChecksum(Data);
    if Sum <> FTables[I].Checksum then
      { DOWNPORT: raise -> error code }
      raise ETtfError.Create('TTF file "' + FileName +
        '": invalid checksum ' + Hex32(Sum) + ' table: ' +
        FTables[I].Tag + ' (expected ' + Hex32(FTables[I].Checksum) + ')');
  end;
end;

function TTtfFace.TableIndex(const Tag: string): Integer;
begin
  Result := High(FTables);
  while (Result >= 0) and (FTables[Result].Tag <> Tag) do
    Dec(Result);
end;

function TTtfFace.SeekTable(const Tag: string): Integer;
var
  I: Integer;
begin
  I := TableIndex(Tag);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create(Tag + ' table not found ttf name=' + Name);
  if FTables[I].Offset > LongWord(Length(FData)) then
    Need(Length(FData), 1);
  FPos := FTables[I].Offset;
  Result := FPos;
end;

function TTtfFace.TableData(const Tag: string): string;
var
  I: Integer;
  Count: Int64;
begin
  I := TableIndex(Tag);
  Result := '';
  if I < 0 then
    Exit;
  Count := FTables[I].Length;
  if Count > Length(FData) then
    Count := Length(FData);
  if FTables[I].Offset < LongWord(Length(FData)) then
    Result := System.Copy(FData, Int64(FTables[I].Offset) + 1, Count);
end;

procedure TTtfFace.CheckVersion(const Tag, What: string);
var
  Major, Minor: Integer;
begin
  SeekTable(Tag);
  Major := ReadUShort;
  Minor := ReadUShort;
  if (Major = 1) or ((Tag = 'post') and (Major in [2..4])) then
    Exit;
  { DOWNPORT: raise -> error code }
  raise ETtfError.CreateFmt('Unknown %s table version %d.%s',
    [What, Major, LowerCase(IntToHex(Minor, 4))]);
end;

procedure TTtfFace.ReadNames;
var
  Base, Count, Strings, I, J, Platform, Enc, Lang, Id, Len, Offset, C:
    Integer;
  Found: array[1..6] of string;
  Text: string;
  Cps: TIntArray;

  { the first name that there is }
  function Pick(A, B, Other: string): string;
  begin
    Result := A;
    if Result = '' then
      Result := B;
    if Result = '' then
      Result := Other;
  end;

begin
  Base := SeekTable('name');
  C := ReadUShort;
  if C <> 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.CreateFmt('Unknown name table format (%d)', [C]);
  Count := ReadUShort;
  Strings := Base + ReadUShort;
  for I := 1 to 6 do
    Found[I] := '';
  for I := 1 to Count do
  begin
    Platform := ReadUShort;
    Enc := ReadUShort;
    Lang := ReadUShort;
    Id := ReadUShort;
    Len := ReadUShort;
    Offset := Strings + ReadUShort;
    if not (Id in [1, 2, 3, 4, 6]) or (Found[Id] <> '') then
      Continue;
    Text := '';
    Need(Offset, Len);
    if (Platform = 3) and (Enc = 1) and (Lang = $409) then
    begin
      if Len mod 2 <> 0 then
        { DOWNPORT: raise -> error code }
        raise ETtfError.Create(
          'PostScript name is UTF-16BE string of odd length');
      Cps := nil;
      SetLength(Cps, Len div 2);
      for J := 0 to High(Cps) do
        Cps[J] := UShortAt(Offset + 2 * J);
      Text := PyStr.FromCodePoints(Cps);
    end
    else if (Platform = 1) and (Enc = 0) and (Lang = 0) then
    begin
      Cps := nil;
      SetLength(Cps, Len);
      LoadEncoding(1);
      for J := 0 to High(Cps) do
      begin
        Cps[J] := Ord(FData[Offset + J + 1]);
        if Cps[J] > 127 then
          for C := 0 to High(EncCodes[1]) do
            if EncCodes[1][C] = Ord(FData[Offset + J + 1]) then
              Cps[J] := EncChars[1][C];
      end;
      Text := PyStr.FromCodePoints(Cps);
    end;
    Found[Id] := Text;
  end;
  Name := StringReplace(Pick(Found[6], Found[4], Found[1]), ' ', '-',
    [rfReplaceAll]);
  if Name = '' then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Could not find PostScript font name');
  for I := 1 to Length(Name) do
    if (Name[I] > #126) or (Pos(Name[I], ' [](){}<>/%') > 0) then
      { DOWNPORT: raise -> error code }
      raise ETtfError.Create('psName=''' + Name +
        ''' contains invalid character ' + IntToStr(Ord(Name[I])));
  FamilyName := Pick(Found[1], Name, '');
  StyleName := Pick(Found[2], 'Regular', '');
  FullName := Pick(Found[4], Name, '');
  UniqueId := Pick(Found[3], Name, '');
end;

function TTtfFace.Scale(V: Double): Double;
var
  Factor: Double;
begin
  if UnitsPerEm = 1000 then
    Exit(V);
  Factor := 1000 / UnitsPerEm;
  Result := V * Factor;
end;

procedure TTtfFace.ReadMetrics;
var
  I, Version, Weight, FsType, YMin, YMax, LongLoca, HMetrics,
    Advance: Integer;
  Magic, Fixed: LongWord;
  MaySubset: Boolean;
begin
  CheckVersion('head', 'head');
  Skip(8);
  Magic := ReadULong;
  if Magic <> $5F0F3CF5 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Invalid head table magic ' +
      LowerCase(IntToHex(Magic, 4)));
  Skip(2);
  UnitsPerEm := ReadUShort;
  if UnitsPerEm = 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('no units per em in the font');
  Skip(16);
  BBox[0] := Scale(ReadShort);
  YMin := ReadShort;
  BBox[1] := Scale(YMin);
  BBox[2] := Scale(ReadShort);
  YMax := ReadShort;
  BBox[3] := Scale(YMax);
  Skip(6);
  LongLoca := ReadUShort;
  I := ReadUShort;
  if I <> 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.CreateFmt('Unknown glyph data format (%d)', [I]);

  MaySubset := True;
  FsType := 0;
  if TableIndex('OS/2') >= 0 then
  begin
    SeekTable('OS/2');
    Version := ReadUShort;
    Skip(2);
    Weight := ReadUShort;
    Skip(2);
    FsType := ReadUShort;
    MaySubset := (FsType <> 2) and (FsType and $300 = 0);
    Skip(58);
    Ascent := Scale(ReadShort);
    Descent := Scale(ReadShort);
    CapHeight := Ascent;
    if Version > 1 then
    begin
      Skip(16);
      CapHeight := Scale(ReadShort);
    end;
  end
  else
  begin
    Weight := 500;
    Ascent := Scale(YMax);
    Descent := Scale(YMin);
    CapHeight := Ascent;
  end;
  StemV := 50 + Trunc(Sqr(Weight / 65.0));

  CheckVersion('post', 'post');
  I := ReadShort;
  ItalicAngle := I + ReadUShort / 65536.0;
  UnderlinePosition := ReadShort;
  UnderlineThickness := ReadShort;
  Fixed := ReadULong;
  Flags := FF_SYMBOLIC;
  if ItalicAngle <> 0 then
    Flags := Flags or FF_ITALIC;
  if Weight >= 600 then
    Flags := Flags or FF_FORCEBOLD;
  if Fixed <> 0 then
    Flags := Flags or FF_FIXED;

  CheckVersion('hhea', 'hhea');
  Skip(28);
  I := ReadUShort;
  if I <> 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.CreateFmt('Unknown horizontal metric data format (%d)',
      [I]);
  HMetrics := ReadUShort;
  if HMetrics = 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('Number of horizontal metrics is 0');
  CheckVersion('maxp', 'maxp');
  NumGlyphs := ReadUShort;
  FFull := False;
  if not MaySubset then
  begin
    if NumGlyphs > $FF then
      { DOWNPORT: raise -> error code }
      raise ETtfError.Create('Font does not allow subsetting/embedding (' +
        IntToHex(FsType, 4) + ')');
    FFull := True;
  end;

  SeekTable('hmtx');
  SetLength(FAdvances, NumGlyphs);
  SetLength(FBearings, NumGlyphs);
  Advance := 0;
  for I := 0 to NumGlyphs - 1 do
  begin
    if I < HMetrics then
      Advance := ReadUShort;
    FAdvances[I] := Advance;
    FBearings[I] := ReadUShort;
    if I = 0 then
      DefaultWidth := Scale(Advance);
  end;

  if TableIndex('loca') < 0 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('missing location table');
  SeekTable('loca');
  SetLength(FGlyphPos, NumGlyphs + 1);
  if LongLoca > 1 then
    { DOWNPORT: raise -> error code }
    raise ETtfError.CreateFmt('Unknown location table format (%d)',
      [LongLoca]);
  for I := 0 to NumGlyphs do
    if LongLoca = 0 then
      FGlyphPos[I] := ReadUShort shl 1
    else
      FGlyphPos[I] := ReadULong;
end;

procedure TTtfFace.Map(Code, Glyph: Integer);
begin
  FGlyphMap.Put(Code, Glyph);
  FAnyChars := True;
end;

procedure TTtfFace.ReadCharMap;
var
  Base, Count, Version, I, J, K, N, Enc, Platform, Encoding, Fmt, Len,
    Limit, Segs, Glyph, First, At, Last: Integer;
  Offset, Best, U, A, B, G: LongWord;
  Found: Boolean;
  Ends, Starts, Deltas, Ranges, Keys: TIntArray;
  { of format 2: first code, count, delta and range offset }
  Heads: array of array[0..3] of Integer;
  Glyphs: TIntArray;
  RangeAt, CmapAt: Integer;
begin
  Base := SeekTable('cmap');
  Version := ReadUShort;
  Count := ReadUShort;
  if (Count = 0) and (Version <> 0) then
    Count := Version;
  Found := False;
  Best := 0;
  Enc := 0;
  CmapAt := Base;
  for I := 1 to Count do
  begin
    Platform := ReadUShort;
    Encoding := ReadUShort;
    Offset := ReadULong;
    if (Platform = 3) or ((Platform = 1) and (Encoding = 1)) or
      ((Platform = 0) and (Encoding <> 5)) then
    begin
      Enc := 1;
      Best := Offset;
      Found := True;
    end
    else if (Platform = 1) and (Encoding = 0) and (Enc <> 1) then
    begin
      Enc := 2;
      Best := Offset;
      Found := True;
    end;
  end;
  if not Found then
    { DOWNPORT: raise -> error code }
    raise ETtfError.Create('could not find a suitable cmap encoding');
  if Best > LongWord(Length(FData)) then
    Need(Length(FData), 1);
  Base := Base + Integer(Best);
  FPos := Base;
  Fmt := ReadUShort;
  Len := 0;
  if Fmt in [8, 10, 12, 13] then
    Skip(10)
  else
  begin
    Len := ReadUShort;
    Skip(2);
  end;
  case Fmt of
    0:
      begin
        N := Len - 6;
        if N > 256 then
          N := 256;
        if N > NumGlyphs then
          N := NumGlyphs;
        for I := 0 to N - 1 do
        begin
          Need(FPos + I, 1);
          Map(I, Ord(FData[FPos + I + 1]));
        end;
      end;
    4:
      begin
        Limit := Base + Len;
        Segs := ReadUShort div 2;
        Skip(6);
        Ends := nil;
        SetLength(Ends, Segs);
        Starts := nil;
        SetLength(Starts, Segs);
        Deltas := nil;
        SetLength(Deltas, Segs);
        Ranges := nil;
        SetLength(Ranges, Segs);
        for I := 0 to Segs - 1 do
          Ends[I] := ReadUShort;
        Skip(2);
        for I := 0 to Segs - 1 do
          Starts[I] := ReadUShort;
        for I := 0 to Segs - 1 do
          Deltas[I] := ReadShort;
        RangeAt := FPos;
        for I := 0 to Segs - 1 do
          Ranges[I] := ReadUShort;
        for I := 0 to Segs - 1 do
          for J := Starts[I] to Ends[I] do
          begin
            if Ranges[I] = 0 then
              Glyph := (J + Deltas[I]) and $FFFF
            else
            begin
              At := RangeAt + 2 * I + (J - Starts[I]) * 2 + Ranges[I];
              Glyph := 0;
              if At < Limit then
              begin
                Glyph := UShortAt(At);
                if Glyph <> 0 then
                  Glyph := (Glyph + Deltas[I]) and $FFFF;
              end;
            end;
            Map(J, Glyph);
          end;
      end;
    6, 10:
      begin
        { reportlab takes the glyphs of these for the characters }
        if Fmt = 6 then
        begin
          First := ReadUShort;
          N := ReadUShort;
        end
        else
        begin
          First := Integer(ReadULong);
          N := Integer(ReadULong);
        end;
        for I := First to First + N - 1 do
          Map(ReadUShort, I);
      end;
    12, 13:
      begin
        N := Integer(ReadULong);
        for I := 1 to N do
        begin
          A := ReadULong;
          B := ReadULong;
          G := ReadULong;
          if B > $10FFFF then
            B := $10FFFF;
          if A <= B then
            for U := A to B do
              if Fmt = 12 then
                Map(U, Integer(G + (U - A)))
              else
                Map(U, Integer(G));
        end;
      end;
    2:
      begin
        Keys := nil;
        SetLength(Keys, 256);
        N := 0;
        for I := 0 to 255 do
        begin
          Keys[I] := ReadUShort;
          if Keys[I] > N then
            N := Keys[I];
        end;
        Heads := nil;
        SetLength(Heads, N + 1);
        for I := 0 to N do
        begin
          Heads[I][0] := ReadUShort;
          Heads[I][1] := ReadUShort;
          Heads[I][2] := ReadUShort;
          Heads[I][3] := SarLongint(ReadUShort - (N - I) * 8 - 2, 1);
        end;
        { as in reportlab, with the start of cmap counted twice }
        Count := SarLongint(Len - (FPos - (CmapAt + Base)), 1);
        if Count > (Length(FData) - FPos) div 2 then
          Count := (Length(FData) - FPos) div 2;
        if Count < 0 then
          Count := 0;
        Glyphs := nil;
        SetLength(Glyphs, Count);
        for I := 0 to Count - 1 do
          Glyphs[I] := ReadShort;
        Last := -1;
        for I := 0 to 255 do
          if Keys[I] = 0 then
          begin
            Glyph := 0;
            At := Heads[0][3] + I - Heads[0][0];
            if (Last = -1) and (I >= Heads[0][0]) and
              (I < Heads[0][0] + Heads[0][1]) and (At < Count) and
              (At >= 0) then
              Glyph := Glyphs[At];
            if Glyph <> 0 then
              Inc(Glyph, Heads[0][2]);
            if (Glyph <> 0) and (Glyph < NumGlyphs) then
              Map(I, Glyph);
          end
          else
          begin
            K := Keys[I];
            for J := 0 to Heads[K][1] - 1 do
            begin
              Glyph := 0;
              At := Heads[K][3] + J;
              if (At >= 0) and (At < Count) then
                Glyph := Glyphs[At];
              if Glyph <> 0 then
                Inc(Glyph, Heads[K][2]);
              if (Glyph <> 0) and (Glyph < NumGlyphs) then
                Map(I shl 8 or (J + Heads[K][0]), Glyph);
            end;
            if Last = -1 then
              Last := I;
          end;
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('Unsupported cmap encoding format %d',
      [Fmt]);
  end;
  if FGlyphMap.Get($20) >= 0 then
    Map($A0, FGlyphMap.Get($20))
  else if FGlyphMap.Get($A0) >= 0 then
    Map($20, FGlyphMap.Get($A0));
end;

function TTtfFace.HasChar(Code: Integer): Boolean;
begin
  Result := FGlyphMap.Get(Code) >= 0;
end;

function TTtfFace.CharWidth(Code: Integer): Double;
var
  G: Integer;
begin
  G := FGlyphMap.Get(Code);
  if (G >= 0) and (G < NumGlyphs) then
    Result := Scale(FAdvances[G])
  else
    Result := DefaultWidth;
end;

{ ---- writing a TrueType file with fewer letters ---- }

type
  { TTFontMaker }
  TTtfMaker = record
    Tags, Data: TStringArray;
    procedure Add(const Tag, AData: string);
    function Stream: string;
  end;

{ the tables are kept in order }
procedure TTtfMaker.Add(const Tag, AData: string);
var
  I: Integer;
begin
  I := Length(Tags);
  SetLength(Tags, I + 1);
  SetLength(Data, I + 1);
  while (I > 0) and (CompareStr(Tags[I - 1], Tag) > 0) do
  begin
    Tags[I] := Tags[I - 1];
    Data[I] := Data[I - 1];
    Dec(I);
  end;
  Tags[I] := Tag;
  Data[I] := AData;
end;

function TTtfMaker.Stream: string;
var
  I, Range, Selector, Offset, HeadAt: Integer;
  Body, Pad: string;
  Sum: LongWord;
begin
  Range := 1;
  Selector := 0;
  while Range * 2 <= Length(Tags) do
  begin
    Range := Range * 2;
    Inc(Selector);
  end;
  Range := Range * 16;
  Result := PackULong($00010000) + PackUShort(Length(Tags)) +
    PackUShort(Range) + PackUShort(Selector) +
    PackUShort(Length(Tags) * 16 - Range);
  Offset := 12 + Length(Tags) * 16;
  HeadAt := 0;
  Body := '';
  for I := 0 to High(Tags) do
  begin
    if Tags[I] = 'head' then
    begin
      HeadAt := Offset;
      SetUShort(Data[I], 8, 0);
      SetUShort(Data[I], 10, 0);
    end;
    Sum := CalcChecksum(Data[I]);
    Result := Result + Tags[I] + PackULong(Sum) + PackULong(Offset) +
      PackULong(Length(Data[I]));
    Pad := StringOfChar(#0, (4 - Length(Data[I]) and 3) and 3);
    Body := Body + Data[I] + Pad;
    Inc(Offset, Length(Data[I]) + Length(Pad));
  end;
  Result := Result + Body;
  Sum := LongWord((QWord($1B1B0AFBA) - CalcChecksum(Result)) and
    $FFFFFFFF);
  SetUShort(Result, HeadAt + 8, Sum shr 16);
  SetUShort(Result, HeadAt + 10, Sum and $FFFF);
end;

{ how many bytes follow the number of a part of a glyph }
function PartSize(Flags: Integer): Integer;
begin
  Result := 2;
  if Flags and GF_ARGS_ARE_WORDS <> 0 then
    Result := 4;
  if Flags and GF_HAVE_SCALE <> 0 then
    Inc(Result, 2)
  else if Flags and GF_HAVE_XY_SCALE <> 0 then
    Inc(Result, 4)
  else if Flags and GF_HAVE_TWO_BY_TWO <> 0 then
    Inc(Result, 8);
end;

function TTtfFace.MakeSubset(const Subset: TIntArray): string;
const
  COPIED: array[0..4] of string = ('name', 'OS/2', 'cvt ', 'fpgm',
    'prep');
var
  Maker: TTtfMaker;
  { new number to old, and old to new }
  GlyphMap, NewOf: TIntArray;
  Codes: TIntArray;
  Count, I, N, G, Len, At, Start, Part, Fl, HMetrics, Pos_: Integer;
  T, Glyph, Glyf: string;
  Hm, Offsets: TIntArray;
  B: TStringBuilder;

  function NumberOf(Old: Integer): Integer;
  begin
    if (Old < 0) or (Old >= NumGlyphs) then
      Old := 0;
    if NewOf[Old] < 0 then
    begin
      NewOf[Old] := Count;
      if Count > High(GlyphMap) then
        SetLength(GlyphMap, 2 * Count + 16);
      GlyphMap[Count] := Old;
      Inc(Count);
    end;
    Result := NewOf[Old];
  end;

  procedure AddShorts(const Tag: string; const V: TIntArray);
  var
    K: Integer;
    S: string;
  begin
    S := '';
    SetLength(S, 2 * Length(V));
    for K := 0 to High(V) do
      SetUShort(S, 2 * K, V[K]);
    Maker.Add(Tag, S);
  end;

begin
  Maker.Tags := nil;
  Maker.Data := nil;
  GlyphMap := nil;
  NewOf := nil;
  SetLength(NewOf, NumGlyphs);
  for I := 0 to High(NewOf) do
    NewOf[I] := -1;
  Count := 0;
  NumberOf(0);
  Codes := nil;
  SetLength(Codes, Length(Subset));
  for I := 0 to High(Subset) do
  begin
    G := FGlyphMap.Get(Subset[I]);
    if G < 0 then
      G := 0;
    Codes[I] := NumberOf(G);
  end;
  { a glyph may be put together out of others }
  Start := SeekTable('glyf');
  N := 0;
  while N < Count do
  begin
    G := GlyphMap[N];
    Inc(N);
    if FGlyphPos[G + 1] = FGlyphPos[G] then
      Continue;
    FPos := Start + FGlyphPos[G];
    if ReadShort >= 0 then
      Continue;
    Skip(8);
    repeat
      Fl := ReadUShort;
      NumberOf(ReadUShort);
      Skip(PartSize(Fl));
    until Fl and GF_MORE_COMPONENTS = 0;
  end;

  for I := 0 to High(COPIED) do
    if TableIndex(COPIED[I]) >= 0 then
      Maker.Add(COPIED[I], TableData(COPIED[I]));
  Maker.Add('post', #0#3#0#0 + System.Copy(TableData('post'), 5, 12) +
    StringOfChar(#0, 16));

  { equal widths at the end are written once }
  HMetrics := Count;
  while (HMetrics > 1) and (FAdvances[GlyphMap[HMetrics - 1]] =
    FAdvances[GlyphMap[HMetrics - 2]]) do
    Dec(HMetrics);
  Hm := nil;
  SetLength(Hm, Count + HMetrics);
  for I := 0 to Count - 1 do
    if I < HMetrics then
    begin
      Hm[2 * I] := FAdvances[GlyphMap[I]];
      Hm[2 * I + 1] := FBearings[GlyphMap[I]];
    end
    else
      Hm[HMetrics + I] := FBearings[GlyphMap[I]];
  AddShorts('hmtx', Hm);
  T := TableData('hhea');
  SetUShort(T, 34, HMetrics);
  Maker.Add('hhea', T);
  T := TableData('maxp');
  SetUShort(T, 4, Count);
  Maker.Add('maxp', T);

  SetLength(Hm, 11 + Length(Subset));
  Hm[0] := 0;
  Hm[1] := 1;
  Hm[2] := 1;
  Hm[3] := 0;
  Hm[4] := 0;
  Hm[5] := 12;
  Hm[6] := 6;
  Hm[7] := 10 + 2 * Length(Subset);
  Hm[8] := 0;
  Hm[9] := 0;
  Hm[10] := Length(Subset);
  for I := 0 to High(Subset) do
    Hm[11 + I] := Codes[I];
  AddShorts('cmap', Hm);

  Glyf := TableData('glyf');
  Offsets := nil;
  SetLength(Offsets, Count + 1);
  B := PyTypes.SBCreate;
  Pos_ := 0;
  for I := 0 to Count - 1 do
  begin
    Offsets[I] := Pos_;
    G := GlyphMap[I];
    Len := FGlyphPos[G + 1] - FGlyphPos[G];
    Glyph := System.Copy(Glyf, FGlyphPos[G] + 1, Len);
    if (Len > 2) and (Length(Glyph) = Len) and (Glyph[1] >= #$80) then
    begin
      At := 10;
      repeat
        Fl := Ord(Glyph[At + 1]) shl 8 or Ord(Glyph[At + 2]);
        Part := Ord(Glyph[At + 3]) shl 8 or Ord(Glyph[At + 4]);
        SetUShort(Glyph, At + 2, NumberOf(Part));
        Inc(At, 4 + PartSize(Fl));
      until Fl and GF_MORE_COMPONENTS = 0;
    end;
    PyTypes.SBAppend(B, Glyph);
    Inc(Pos_, Len);
    if Pos_ mod 4 <> 0 then
    begin
      PyTypes.SBAppend(B, StringOfChar(#0, 4 - Pos_ mod 4));
      Inc(Pos_, 4 - Pos_ mod 4);
    end;
  end;
  Offsets[Count] := Pos_;
  Maker.Add('glyf', PyTypes.SBToString(B));
  T := '';
  if (Pos_ + 1) shr 1 > $FFFF then
    for I := 0 to Count do
      T := T + PackULong(Offsets[I])
  else
    for I := 0 to Count do
      T := T + PackUShort(Offsets[I] shr 1);
  Maker.Add('loca', T);
  T := TableData('head');
  SetUShort(T, 50, Ord((Pos_ + 1) shr 1 > $FFFF));
  Maker.Add('head', T);
  Result := Maker.Stream;
end;

{ ---- TTrueTypeFont ---- }

type
  { TTFont.State: the letters of a font that a document has used }
  TTtfState = class(TPdfDelayed)
  private
    FFont: TTrueTypeFont;
    FCodes: TCodeMap;
    FNext: Integer;
    FName: string;
    FFrozen: Boolean;
    FSubsets: array of TIntArray;
    procedure Append(Subset, Code: Integer);
  public
    constructor Create(AFont: TTrueTypeFont);
    destructor Destroy; override;
    procedure AddObjects(ADoc: TPdfDocument); override;
  end;

procedure TTtfState.Append(Subset, Code: Integer);
begin
  if Subset > High(FSubsets) then
    SetLength(FSubsets, Subset + 1);
  SetLength(FSubsets[Subset], Length(FSubsets[Subset]) + 1);
  FSubsets[Subset][High(FSubsets[Subset])] := Code;
end;

constructor TTtfState.Create(AFont: TTrueTypeFont);
var
  I: Integer;
begin
  inherited Create;
  FFont := AFont;
  FCodes := TCodeMap.Create;
  if AFont.Face.FFull then
  begin
    { this font may not be cut: all its letters keep their codes }
    for I := 0 to $10FFFF do
      if (I <> $A0) and AFont.Face.HasChar(I) then
      begin
        FCodes.Put(I, I);
        Append(0, I);
      end;
    FFrozen := True;
    Exit;
  end;
  if AFont.FAsciiReadable then
  begin
    for I := 0 to 31 do
      Append(0, 0);
    for I := 32 to 127 do
    begin
      Append(0, I);
      if AFont.Face.HasChar(I) or not AFont.Face.FAnyChars then
        FCodes.Put(I, I);
    end;
    FCodes.Put(0, 0);
  end
  else
  begin
    Append(0, 0);
    for I := 1 to 32 do
      Append(0, 32);
    FCodes.Put(0, 0);
    FCodes.Put(32, 32);
  end;
  FNext := 1;
end;

destructor TTtfState.Destroy;
begin
  FCodes.Free;
  inherited Destroy;
end;

{ makeToUnicodeCMap: tells which characters the codes are }
function UnicodeMapText(const FontName: string; const Subset: TIntArray):
  string;
var
  I: Integer;
begin
  Result := '/CIDInit /ProcSet findresource begin'#10 +
    '12 dict begin'#10'begincmap'#10'/CIDSystemInfo'#10 +
    '<< /Registry (' + FontName + ')'#10 +
    '/Ordering (' + FontName + ')'#10'/Supplement 0'#10'>> def'#10 +
    '/CMapName /' + FontName + ' def'#10'/CMapType 2 def'#10 +
    '1 begincodespacerange'#10'<00> <' + IntToHex(High(Subset), 2) +
    '>'#10'endcodespacerange'#10 + IntToStr(Length(Subset)) +
    ' beginbfchar'#10;
  for I := 0 to High(Subset) do
    Result := Result + '<' + IntToHex(I, 2) + '> <' +
      IntToHex(Subset[I], 4) + '>'#10;
  Result := Result + 'endbfchar'#10'endcmap'#10 +
    'CMapName currentdict /CMap defineresource pop'#10'end'#10'end';
end;

procedure TTtfState.AddObjects(ADoc: TPdfDocument);
var
  N, I: Integer;
  Digits, Inner, Base: string;
  Font, Desc: TPdfDict;
  Stream: TPdfStream;
  Widths, Box: TPdfArray;
  Face: TTtfFace;
  FileRef: TPdfObject;
begin
  FFrozen := True;
  Face := FFont.Face;
  for N := 0 to High(FSubsets) do
  begin
    Inner := System.Copy(FFont.SubsetName(N, ADoc), 2, MaxInt);
    Digits := Format('%.6d', [N]);
    for I := 1 to Length(Digits) do
      Digits[I] := 'ABCDEFGIJK'[Ord(Digits[I]) - 47];
    Base := Digits + '+' + Face.Name + Face.SubfontName;
    Font := TPdfDict.Create(ADoc);
    Font.RefOnly := True;
    Font.Put('Type', '/Font');
    Font.Put('Subtype', '/TrueType');
    Font.PutName('Name', Inner);
    Font.PutName('BaseFont', Base);
    Font.Put('FirstChar', '0');
    Font.Put('LastChar', IntToStr(High(FSubsets[N])));
    Widths := TPdfArray.Create(ADoc);
    for I := 0 to High(FSubsets[N]) do
      Widths.Add(Face.CharWidth(FSubsets[N][I]));
    Font.Put('Widths', Widths);
    Stream := TPdfStream.Create(ADoc, UnicodeMapText(Base, FSubsets[N]));
    if ADoc.Compression then
      Stream.Compress(False);
    Font.Put('ToUnicode', ADoc.Reference(Stream, 'toUnicodeCMap:' + Base));

    Stream := TPdfStream.Create(ADoc, Face.MakeSubset(FSubsets[N]));
    Stream.Dict.Put('Length1', IntToStr(Length(Stream.Content)));
    if ADoc.Compression then
      Stream.Compress(False);
    FileRef := ADoc.Reference(Stream, 'fontFile:' + Face.FileName + '(' +
      Base + ')');
    Box := TPdfArray.Create(ADoc, Face.BBox);
    Desc := TPdfDict.Create(ADoc);
    Desc.Put('Type', '/FontDescriptor');
    Desc.Put('Ascent', Face.Ascent);
    Desc.Put('CapHeight', Face.CapHeight);
    Desc.Put('Descent', Face.Descent);
    Desc.Put('Flags', IntToStr(Face.Flags and not FF_NONSYMBOLIC or
      FF_SYMBOLIC));
    Desc.Put('FontBBox', Box);
    Desc.PutName('FontName', Base);
    Desc.Put('ItalicAngle', Face.ItalicAngle);
    Desc.Put('StemV', IntToStr(Face.StemV));
    Desc.Put('FontFile2', FileRef);
    Desc.Put('MissingWidth', Face.DefaultWidth);
    Font.Put('FontDescriptor', ADoc.Reference(Desc,
      'fontDescriptor:' + Base));
    ADoc.Reference(Font, Inner);
    FontDict(ADoc).Put(Inner, Font);
  end;
end;

function ReadWhole(const FileName: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ the file in one of the directories or below them, or '' }
function FindBelow(const Dir, FileName: string; Depth: Integer): string;
var
  Rec: TSearchRec;
  Base: string;
begin
  Base := IncludeTrailingPathDelimiter(Dir);
  if FileExists(Base + FileName) then
    Exit(Base + FileName);
  Result := '';
  if Depth > 8 then
    Exit;
  if FindFirst(Base + '*', faDirectory, Rec) = 0 then
  try
    repeat
      if (Rec.Attr and faDirectory <> 0) and (Rec.Name <> '.') and
        (Rec.Name <> '..') then
        Result := FindBelow(Base + Rec.Name, FileName, Depth + 1);
    until (Result <> '') or (FindNext(Rec) <> 0);
  finally
    SysUtils.FindClose(Rec);
  end;
end;

function FindFontFile(const FileName: string): string;
var
  I: Integer;
begin
  if FileExists(FileName) then
    Exit(FileName);
  Result := '';
  if ExtractFilePath(FileName) = '' then
    for I := 0 to High(TtfSearchPath) do
    begin
      Result := FindBelow(TtfSearchPath[I], FileName, 0);
      if Result <> '' then
        Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise ETtfError.Create('Can''t open file "' + FileName + '"');
end;

constructor TTrueTypeFont.Create(const AName, AFileName: string;
  Validate: Boolean; SubfontIndex: Integer; AsciiReadable: Boolean);
var
  Path: string;
begin
  Path := FindFontFile(AFileName);
  CreateFromData(AName, ReadWhole(Path), Path, Validate, SubfontIndex,
    AsciiReadable);
end;

constructor TTrueTypeFont.CreateFromData(const AName, Data,
  AFileName: string; Validate: Boolean; SubfontIndex: Integer;
  AsciiReadable: Boolean);
begin
  inherited Create;
  Name := AName;
  Dynamic := True;
  FAsciiReadable := AsciiReadable;
  FFace := TTtfFace.Create(AFileName, Data, Validate, SubfontIndex);
  FaceName := FFace.Name;
  Ascent := FFace.Ascent;
  Descent := FFace.Descent;
end;

destructor TTrueTypeFont.Destroy;
begin
  FFace.Free;
  inherited Destroy;
end;

function TTrueTypeFont.StringWidth(const Text: string; Size: Double):
  Double;
var
  Cps: TIntArray;
  I: Integer;
  Sum: Double;
begin
  Cps := PyStr.CodePoints(Text);
  Sum := 0;
  for I := 0 to High(Cps) do
    Sum := Sum + FFace.CharWidth(Cps[I]);
  Result := Double(0.001) * Size * Sum;
end;

function StateFor(Font: TTrueTypeFont; ADoc: TPdfDocument): TTtfState;
begin
  Result := TTtfState(ADoc.FontState(Font));
  if Result = nil then
  begin
    Result := TTtfState.Create(Font);
    ADoc.AddFontState(Font, Result);
  end;
end;

function TTrueTypeFont.SplitString(const Text: string;
  ADoc: TPdfDocument): TSubsetRuns;
var
  State: TTtfState;
  Cps: TIntArray;
  I, Code, N, SkipAt, Current: Integer;
begin
  Result := nil;
  State := StateFor(Self, ADoc);
  SkipAt := -256;
  if FAsciiReadable and (State.FNext < 32) then
    SkipAt := 31;
  Current := -1;
  Cps := PyStr.CodePoints(Text);
  for I := 0 to High(Cps) do
  begin
    Code := Cps[I];
    if Code = $A0 then
      Code := 32;
    N := State.FCodes.Get(Code);
    if (N < 0) and not FFace.HasChar(Code) then
      N := 0;
    if N < 0 then
    begin
      if State.FFrozen then
        { DOWNPORT: raise -> error code }
        raise EPdfError.Create('Font ' + Name +
          ' is already frozen, cannot add new character U+' +
          IntToHex(Code, 4));
      N := State.FNext;
      if N and $FF = 32 then
      begin
        { the code of the blank stays a blank in every subset }
        if N <> 32 then
          State.Append(N shr 8, 32);
        Inc(State.FNext);
        N := State.FNext;
      end;
      if N > 32 then
      begin
        if N and $FF = 0 then
        begin
          State.Append(N shr 8, 0);
          Inc(State.FNext);
          N := State.FNext;
        end;
        State.Append(N shr 8, Code);
      end
      else
      begin
        if N = SkipAt then
          State.FNext := 127;
        State.FSubsets[0][N] := Code;
      end;
      Inc(State.FNext);
      State.FCodes.Put(Code, N);
    end;
    if N shr 8 <> Current then
    begin
      Current := N shr 8;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Subset := Current;
      Result[High(Result)].Codes := '';
    end;
    Result[High(Result)].Codes := Result[High(Result)].Codes +
      Chr(N and $FF);
  end;
end;

function TTrueTypeFont.SubsetName(Subset: Integer; ADoc: TPdfDocument):
  string;
var
  State: TTtfState;
begin
  State := StateFor(Self, ADoc);
  if (Subset < 0) or (Subset > High(State.FSubsets)) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('Subset ' + IntToStr(Subset) +
      ' does not exist in font ' + Name);
  if State.FName = '' then
  begin
    State.FName := 'F' + IntToStr(ADoc.FontCount + 1);
    ADoc.AddFontMapping(Name, '/' + State.FName);
    ADoc.Delay(State);
  end;
  Result := '/' + State.FName + '+' + IntToStr(Subset);
end;

{ ---- the fonts that are known ---- }

function StandardFonts: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FACES));
  for I := 0 to High(FACES) do
    Result[I] := FACES[I].Name;
end;

function TryGetFont(const Name: string; out Font: TPdfFont): Boolean;
var
  I: Integer;
  Enc: string;
begin
  Result := True;
  if Fonts.Find(Name, I) then
  begin
    Font := TPdfFont(Fonts.Objects[I]);
    Exit;
  end;
  for I := 0 to High(FACES) do
    if FACES[I].Name = Name then
    begin
      Enc := 'WinAnsiEncoding';
      if (Name = 'Symbol') or (Name = 'ZapfDingbats') then
        Enc := Name + 'Encoding';
      Font := TStandardFont.Create(Name, Name, Enc);
      RegisterFont(Font);
      Exit;
    end;
  Font := nil;
  Result := False;
end;

function GetFont(const Name: string): TPdfFont;
begin
  if not TryGetFont(Name, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('getTypeFace: no afm found for faceName=''' +
      Name + '''');
end;

procedure RegisterFont(Font: TPdfFont);
var
  I: Integer;
  Same: TPdfFont;
begin
  Owned.Add(Font);
  if Font.Dynamic then
  begin
    { one font for a typeface: another name gives the same font again }
    if Fonts.IndexOf(Font.Name) < 0 then
    begin
      Same := Font;
      for I := 0 to Fonts.Count - 1 do
        if TPdfFont(Fonts.Objects[I]).Dynamic and
          (TPdfFont(Fonts.Objects[I]).FaceName = Font.FaceName) then
          Same := TPdfFont(Fonts.Objects[I]);
      Fonts.AddObject(Font.Name, Same);
    end;
    RegisterFontFamily(Font.Name);
  end
  else
  begin
    I := Fonts.IndexOf(Font.Name);
    if I >= 0 then
      Fonts.Delete(I);
    Fonts.AddObject(Font.Name, Font);
  end;
end;

procedure RegisterTrueType(const Name, FileName: string;
  SubfontIndex: Integer);
begin
  RegisterFont(TTrueTypeFont.Create(Name, FileName, False, SubfontIndex));
end;

function RegisteredFontNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Fonts.Count);
  for I := 0 to Fonts.Count - 1 do
    Result[I] := Fonts[I];
end;

function StringWidth(const Text, FontName: string; Size: Double): Double;
begin
  Result := GetFont(FontName).StringWidth(Text, Size);
end;

procedure GetAscentDescent(const FontName: string; Size: Double;
  out Ascent, Descent: Double);
var
  Font: TPdfFont;
  Norm: Double;
begin
  Font := GetFont(FontName);
  Norm := Size / 1000;
  Ascent := Font.Ascent * Norm;
  Descent := Font.Descent * Norm;
end;

function GetAscent(const FontName: string; Size: Double): Double;
var
  Down: Double;
begin
  GetAscentDescent(FontName, Size, Result, Down);
end;

function GetDescent(const FontName: string; Size: Double): Double;
var
  Up: Double;
begin
  GetAscentDescent(FontName, Size, Up, Result);
end;

{ ---- families ---- }

function FindFamily(const Family: string; Bold, Italic: Boolean): Integer;
begin
  Result := High(Families);
  while (Result >= 0) and not ((Families[Result].Family = Family) and
    (Families[Result].Bold = Bold) and
    (Families[Result].Italic = Italic)) do
    Dec(Result);
end;

function FindPsName(const Name: string): Integer;
begin
  Result := High(PsNames);
  while (Result >= 0) and (PsNames[Result].FontName <> Name) do
    Dec(Result);
end;

procedure PutPsName(const Name: string; const E: TFamilyEntry);
var
  I: Integer;
begin
  I := FindPsName(Name);
  if I < 0 then
  begin
    I := Length(PsNames);
    SetLength(PsNames, I + 1);
  end;
  PsNames[I] := E;
  PsNames[I].FontName := Name;
end;

procedure AddMapping(const Family: string; Bold, Italic: Boolean;
  const FontName: string);
var
  I: Integer;
  E: TFamilyEntry;
begin
  E.Family := PyStr.Lower(Family);
  E.Bold := Bold;
  E.Italic := Italic;
  E.FontName := FontName;
  I := FindFamily(E.Family, Bold, Italic);
  if I < 0 then
  begin
    I := Length(Families);
    SetLength(Families, I + 1);
  end;
  Families[I] := E;
  PutPsName(PyStr.Lower(FontName), E);
end;

procedure RegisterFontFamily(const Family, Normal, Bold, Italic,
  BoldItalic: string);
var
  N, B, I, Bi: string;
begin
  N := Normal;
  if N = '' then
    N := Family;
  B := Bold;
  if B = '' then
    B := N;
  I := Italic;
  if I = '' then
    I := N;
  Bi := BoldItalic;
  if Bi = '' then
    Bi := Italic;
  if Bi = '' then
    Bi := B;
  AddMapping(Family, False, False, N);
  AddMapping(Family, True, False, B);
  AddMapping(Family, False, True, I);
  AddMapping(Family, True, True, Bi);
end;

procedure FontFamily(const FontName: string; out Family: string;
  out Bold, Italic: Boolean);
var
  I: Integer;
begin
  I := FindPsName(PyStr.Lower(FontName));
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'Can''t map determine family/bold/italic for ' +
      PyStr.Lower(FontName));
  Family := PsNames[I].Family;
  Bold := PsNames[I].Bold;
  Italic := PsNames[I].Italic;
end;

function FamilyFont(const Family: string; Bold, Italic: Boolean): string;
var
  I: Integer;
  Name: string;
  B, It: Boolean;
begin
  I := FindFamily(PyStr.Lower(Family), Bold, Italic);
  if I < 0 then
  begin
    FontFamily(Family, Name, B, It);
    Bold := Bold or B;
    Italic := Italic or It;
    I := FindFamily(Name, Bold, Italic);
    if I < 0 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.CreateFmt('Can''t find concrete font for ' +
        'family=%s, bold=%d, italic=%d', [Name, Ord(Bold), Ord(Italic)]);
  end;
  Result := Families[I].FontName;
end;

{ the families of the standard fonts, in the order that lib/fonts.py goes
  through them; what is first gives a name its family }
procedure SetUpFamilies;
const
  NAMES: array[0..4] of string = ('courier', 'helvetica', 'symbol',
    'times', 'zapfdingbats');
  STYLES: array[0..4, 0..3] of string = (
    ('Courier', 'Courier-Oblique', 'Courier-Bold',
      'Courier-BoldOblique'),
    ('Helvetica', 'Helvetica-Oblique', 'Helvetica-Bold',
      'Helvetica-BoldOblique'),
    ('Symbol', 'Symbol', 'Symbol', 'Symbol'),
    ('Times-Roman', 'Times-Italic', 'Times-Bold', 'Times-BoldItalic'),
    ('ZapfDingbats', 'ZapfDingbats', 'ZapfDingbats', 'ZapfDingbats'));
var
  I, J: Integer;
  E: TFamilyEntry;
  Name: string;
begin
  SetLength(Families, 20);
  for I := 0 to 4 do
    for J := 0 to 3 do
    begin
      E.Family := NAMES[I];
      E.FontName := STYLES[I, J];
      E.Bold := J >= 2;
      E.Italic := Odd(J);
      Families[4 * I + J] := E;
      Name := PyStr.Lower(E.FontName);
      if FindPsName(Name) < 0 then
        PutPsName(Name, E);
      if FindPsName(E.Family) < 0 then
        PutPsName(E.Family, E);
    end;
end;

procedure SetUpSearchPath;
const
  DIRS: array[0..6] of string = ('c:/windows/fonts',
    '/usr/share/fonts/truetype', '/usr/share/fonts',
    '/usr/local/share/fonts', '/Library/Fonts', '/System/Library/Fonts',
    '/Network/Library/Fonts');
var
  I: Integer;
begin
  SetLength(TtfSearchPath, Length(DIRS));
  for I := 0 to High(DIRS) do
    TtfSearchPath[I] := DIRS[I];
end;

initialization
  Fonts := TStringList.Create;
  Fonts.CaseSensitive := True;
  Fonts.UseLocale := False;
  Fonts.Sorted := True;
  Owned := TFPObjectList.Create(True);
  SetUpFamilies;
  SetUpSearchPath;

finalization
  Fonts.Free;
  Owned.Free;

end.
