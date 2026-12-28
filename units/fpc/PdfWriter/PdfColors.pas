unit PdfColors;

{ PdfColors - colours for the pages of a PDF file: RGB and CMYK, with
  transparency, and the colour names of HTML.

    C := PdfColors.clRed;
    C := PdfColors.ToColor('#336699');
    C := PdfColors.ToColor('rgba(255, 0, 0, 50%)');
    C := PdfColors.Cmyk(0, 0.5, 1, 0);

  Translated from lib/colors.py of the package reportlab 5.2.0 (BSD; see
  NOTICE.md and LICENSE-reportlab.txt). A part of PdfWriter; see
  PdfCanvas.pas.

  Adaptations:
  - All the classes of colours are the record TPdfColor with a Kind. None
    is NoColor. A tuple of three or four numbers is PlainRgb or PlainCmyk;
    it has no transparency.
  - The named colours are variables such as clRed. NamedColor finds one by
    its name.
  - toColor is ToColor and, with a default, TryToColor. Of the expressions
    in Python that toColor can read, these are here: numbers, tuples and
    lists of numbers, and calls of Color, CMYKColor, PCMYKColor, HexColor,
    Whiter and Blacker with plain arguments.
  - Components are counted from 0 to 1 in all kinds. PCmyk and PCmykSep
    take percent, as PCMYKColor does. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, PyTypes, PyErrors, PdfBasics;

type
  TPdfColorKind = (ckNone, ckRgb, ckCmyk, ckPCmyk, ckCmykSep, ckPCmykSep,
    ckPlainRgb, ckPlainCmyk);

  TPdfColor = record
    Kind: TPdfColorKind;
    Red, Green, Blue, Alpha: Double;
    Cyan, Magenta, Yellow, Black, Density: Double;
    SpotName: string;
    { -1 is None }
    Knockout: Integer;
  end;
  PPdfColor = ^TPdfColor;
  TPdfColorArray = array of TPdfColor;

  { which colours a canvas may be given: the argument enforceColorSpace }
  TColorSpaceRule = (csAny, csCmyk, csRgb, csSep, csSepBlack, csSepCmyk);

{ Color(red, green, blue, alpha) }
function Rgb(R, G, B: Double; Alpha: Double = 1): TPdfColor;
{ CMYKColor }
function Cmyk(C, M, Y, K: Double; const SpotName: string = '';
  Density: Double = 1; Alpha: Double = 1;
  Knockout: Integer = -1): TPdfColor;
{ PCMYKColor: all numbers in percent }
function PCmyk(C, M, Y, K: Double; Density: Double = 100;
  const SpotName: string = ''; Alpha: Double = 100;
  Knockout: Integer = -1): TPdfColor;
{ CMYKColorSep and PCMYKColorSep: printed with an ink of its own }
function CmykSep(C, M, Y, K: Double; const SpotName: string = '';
  Density: Double = 1; Alpha: Double = 1): TPdfColor;
function PCmykSep(C, M, Y, K: Double; const SpotName: string = '';
  Density: Double = 100; Alpha: Double = 100): TPdfColor;
{ tuples of numbers }
function PlainRgb(R, G, B: Double): TPdfColor;
function PlainCmyk(C, M, Y, K: Double): TPdfColor;
{ None }
function NoColor: TPdfColor;

{ HexColor: $RRGGBB, or $RRGGBBAA with HasAlpha }
function HexColor(Value: Int64; HasAlpha: Boolean = False): TPdfColor;
  overload;
{ '#336699', '0x336699' or a decimal number }
function HexColor(const Text: string; HtmlOnly: Boolean = False;
  HasAlpha: Boolean = False): TPdfColor; overload;

{ the colour that a text stands for: a name, '#336699', 'rgb(255,0,0)',
  'rgba(255,0,0,0.5)', 'hsl(120,100%,50%)', 'cmyk(0,0,1,0)',
  'pcmyk(100,65,0,30)' or 'Whiter(red,0.5)' }
function ToColor(const Text: string): TPdfColor;
function TryToColor(const Text: string; out C: TPdfColor): Boolean;
{ a colour by its name; False if there is none }
function NamedColor(const Name: string; out C: TPdfColor): Boolean;
{ all the names that NamedColor knows }
function ColorNames: TStringArray;

function IsColor(const C: TPdfColor): Boolean;
{ is it one of the CMYK kinds? }
function IsCmyk(const C: TPdfColor): Boolean;
function IsSeparation(const C: TPdfColor): Boolean;
{ == of the colours }
function SameColor(const A, B: TPdfColor): Boolean;
{ repr(color) }
function ColorRepr(const C: TPdfColor): string;
{ hexval() and hexvala(): '0xff0000' }
function HexVal(const C: TPdfColor): string;
function HexValA(const C: TPdfColor): string;
{ clone(alpha=...) and clone(density=...); 0 to 1, for PCMYK colours
  too }
function WithAlpha(const C: TPdfColor; Alpha: Double): TPdfColor;
function WithDensity(const C: TPdfColor; Density: Double): TPdfColor;

procedure CmykToRgb(C, M, Y, K: Double; out R, G, B: Double);
procedure RgbToCmyk(R, G, B: Double; out C, M, Y, K: Double);
procedure HslToRgb(H, S, L: Double; out R, G, B: Double);
{ color2bw() }
function BlackAndWhite(const C: TPdfColor): TPdfColor;
{ the colour at X on the way from C0 at X0 to C1 at X1 }
function LinearlyInterpolated(const C0, C1: TPdfColor;
  X0, X1, X: Double): TPdfColor;
{ mixed with white or black: 1 is the colour itself }
function Whiter(const C: TPdfColor; F: Double): TPdfColor;
function Blacker(const C: TPdfColor; F: Double): TPdfColor;
{ fader(): N colours of falling density }
function Fader(const C: TPdfColor; N: Integer;
  Reverse: Boolean = False): TPdfColorArray;
function ColorDistance(const A, B: TPdfColor): Double;
function CmykDistance(const A, B: TPdfColor): Double;
{ describe(): the named colour that is nearest }
function Describe(const C: TPdfColor): string;
{ the colour, changed into the wanted colour space where that is possible;
  EPyValueError where it is not }
function Enforce(Rule: TColorSpaceRule; const C: TPdfColor): TPdfColor;

var
  clTransparent, clReportLabBluePCMYK: TPdfColor;
  clReportLabBlueOLD, clReportLabBlue, clReportLabLightBlue,
    clReportLabFidBlue, clReportLabFidRed, clReportLabGreen,
    clReportLabLightGreen, clAliceblue, clAntiquewhite, clAqua,
    clAquamarine, clAzure, clBeige, clBisque, clBlack, clBlanchedalmond,
    clBlue, clBlueviolet, clBrown, clBurlywood, clCadetblue, clChartreuse,
    clChocolate, clCoral, clCornflowerblue, clCornflower, clCornsilk,
    clCrimson, clCyan, clDarkblue, clDarkcyan, clDarkgoldenrod, clDarkgray,
    clDarkgrey, clDarkgreen, clDarkkhaki, clDarkmagenta, clDarkolivegreen,
    clDarkorange, clDarkorchid, clDarkred, clDarksalmon, clDarkseagreen,
    clDarkslateblue, clDarkslategray, clDarkslategrey, clDarkturquoise,
    clDarkviolet, clDeeppink, clDeepskyblue, clDimgray, clDimgrey,
    clDodgerblue, clFirebrick, clFloralwhite, clForestgreen, clFuchsia,
    clGainsboro, clGhostwhite, clGold, clGoldenrod, clGray, clGrey, clGreen,
    clGreenyellow, clHoneydew, clHotpink, clIndianred, clIndigo, clIvory,
    clKhaki, clLavender, clLavenderblush, clLawngreen, clLemonchiffon,
    clLightblue, clLightcoral, clLightcyan, clLightgoldenrodyellow,
    clLightgreen, clLightgrey, clLightpink, clLightsalmon, clLightseagreen,
    clLightskyblue, clLightslategray, clLightslategrey, clLightsteelblue,
    clLightyellow, clLime, clLimegreen, clLinen, clMagenta, clMaroon,
    clMediumaquamarine, clMediumblue, clMediumorchid, clMediumpurple,
    clMediumseagreen, clMediumslateblue, clMediumspringgreen,
    clMediumturquoise, clMediumvioletred, clMidnightblue, clMintcream,
    clMistyrose, clMoccasin, clNavajowhite, clNavy, clOldlace, clOlive,
    clOlivedrab, clOrange, clOrangered, clOrchid, clPalegoldenrod,
    clPalegreen, clPaleturquoise, clPalevioletred, clPapayawhip,
    clPeachpuff, clPeru, clPink, clPlum, clPowderblue, clPurple, clRed,
    clRosybrown, clRoyalblue, clSaddlebrown, clSalmon, clSandybrown,
    clSeagreen, clSeashell, clSienna, clSilver, clSkyblue, clSlateblue,
    clSlategray, clSlategrey, clSnow, clSpringgreen, clSteelblue, clTan,
    clTeal, clThistle, clTomato, clTurquoise, clViolet, clWheat, clWhite,
    clWhitesmoke, clYellow, clYellowgreen, clFidblue, clFidred,
    clFidlightblue: TPdfColor;

implementation

uses
  PyStr;

type
  TNamedColor = record
    Name: string;
    Value: LongWord;
    Target: PPdfColor;
  end;

const
  NAMED: array[0..156] of TNamedColor = (
    (Name: 'ReportLabBlueOLD'; Value: $4E5688;
      Target: @clReportLabBlueOLD),
    (Name: 'ReportLabBlue'; Value: $00337F;
      Target: @clReportLabBlue),
    (Name: 'ReportLabLightBlue'; Value: $B7B9D3;
      Target: @clReportLabLightBlue),
    (Name: 'ReportLabFidBlue'; Value: $3366CC;
      Target: @clReportLabFidBlue),
    (Name: 'ReportLabFidRed'; Value: $CC0033;
      Target: @clReportLabFidRed),
    (Name: 'ReportLabGreen'; Value: $336600;
      Target: @clReportLabGreen),
    (Name: 'ReportLabLightGreen'; Value: $339933;
      Target: @clReportLabLightGreen),
    (Name: 'aliceblue'; Value: $F0F8FF;
      Target: @clAliceblue),
    (Name: 'antiquewhite'; Value: $FAEBD7;
      Target: @clAntiquewhite),
    (Name: 'aqua'; Value: $00FFFF;
      Target: @clAqua),
    (Name: 'aquamarine'; Value: $7FFFD4;
      Target: @clAquamarine),
    (Name: 'azure'; Value: $F0FFFF;
      Target: @clAzure),
    (Name: 'beige'; Value: $F5F5DC;
      Target: @clBeige),
    (Name: 'bisque'; Value: $FFE4C4;
      Target: @clBisque),
    (Name: 'black'; Value: $000000;
      Target: @clBlack),
    (Name: 'blanchedalmond'; Value: $FFEBCD;
      Target: @clBlanchedalmond),
    (Name: 'blue'; Value: $0000FF;
      Target: @clBlue),
    (Name: 'blueviolet'; Value: $8A2BE2;
      Target: @clBlueviolet),
    (Name: 'brown'; Value: $A52A2A;
      Target: @clBrown),
    (Name: 'burlywood'; Value: $DEB887;
      Target: @clBurlywood),
    (Name: 'cadetblue'; Value: $5F9EA0;
      Target: @clCadetblue),
    (Name: 'chartreuse'; Value: $7FFF00;
      Target: @clChartreuse),
    (Name: 'chocolate'; Value: $D2691E;
      Target: @clChocolate),
    (Name: 'coral'; Value: $FF7F50;
      Target: @clCoral),
    (Name: 'cornflowerblue'; Value: $6495ED;
      Target: @clCornflowerblue),
    (Name: 'cornflower'; Value: $6495ED;
      Target: @clCornflower),
    (Name: 'cornsilk'; Value: $FFF8DC;
      Target: @clCornsilk),
    (Name: 'crimson'; Value: $DC143C;
      Target: @clCrimson),
    (Name: 'cyan'; Value: $00FFFF;
      Target: @clCyan),
    (Name: 'darkblue'; Value: $00008B;
      Target: @clDarkblue),
    (Name: 'darkcyan'; Value: $008B8B;
      Target: @clDarkcyan),
    (Name: 'darkgoldenrod'; Value: $B8860B;
      Target: @clDarkgoldenrod),
    (Name: 'darkgray'; Value: $A9A9A9;
      Target: @clDarkgray),
    (Name: 'darkgrey'; Value: $A9A9A9;
      Target: @clDarkgrey),
    (Name: 'darkgreen'; Value: $006400;
      Target: @clDarkgreen),
    (Name: 'darkkhaki'; Value: $BDB76B;
      Target: @clDarkkhaki),
    (Name: 'darkmagenta'; Value: $8B008B;
      Target: @clDarkmagenta),
    (Name: 'darkolivegreen'; Value: $556B2F;
      Target: @clDarkolivegreen),
    (Name: 'darkorange'; Value: $FF8C00;
      Target: @clDarkorange),
    (Name: 'darkorchid'; Value: $9932CC;
      Target: @clDarkorchid),
    (Name: 'darkred'; Value: $8B0000;
      Target: @clDarkred),
    (Name: 'darksalmon'; Value: $E9967A;
      Target: @clDarksalmon),
    (Name: 'darkseagreen'; Value: $8FBC8B;
      Target: @clDarkseagreen),
    (Name: 'darkslateblue'; Value: $483D8B;
      Target: @clDarkslateblue),
    (Name: 'darkslategray'; Value: $2F4F4F;
      Target: @clDarkslategray),
    (Name: 'darkslategrey'; Value: $2F4F4F;
      Target: @clDarkslategrey),
    (Name: 'darkturquoise'; Value: $00CED1;
      Target: @clDarkturquoise),
    (Name: 'darkviolet'; Value: $9400D3;
      Target: @clDarkviolet),
    (Name: 'deeppink'; Value: $FF1493;
      Target: @clDeeppink),
    (Name: 'deepskyblue'; Value: $00BFFF;
      Target: @clDeepskyblue),
    (Name: 'dimgray'; Value: $696969;
      Target: @clDimgray),
    (Name: 'dimgrey'; Value: $696969;
      Target: @clDimgrey),
    (Name: 'dodgerblue'; Value: $1E90FF;
      Target: @clDodgerblue),
    (Name: 'firebrick'; Value: $B22222;
      Target: @clFirebrick),
    (Name: 'floralwhite'; Value: $FFFAF0;
      Target: @clFloralwhite),
    (Name: 'forestgreen'; Value: $228B22;
      Target: @clForestgreen),
    (Name: 'fuchsia'; Value: $FF00FF;
      Target: @clFuchsia),
    (Name: 'gainsboro'; Value: $DCDCDC;
      Target: @clGainsboro),
    (Name: 'ghostwhite'; Value: $F8F8FF;
      Target: @clGhostwhite),
    (Name: 'gold'; Value: $FFD700;
      Target: @clGold),
    (Name: 'goldenrod'; Value: $DAA520;
      Target: @clGoldenrod),
    (Name: 'gray'; Value: $808080;
      Target: @clGray),
    (Name: 'grey'; Value: $808080;
      Target: @clGrey),
    (Name: 'green'; Value: $008000;
      Target: @clGreen),
    (Name: 'greenyellow'; Value: $ADFF2F;
      Target: @clGreenyellow),
    (Name: 'honeydew'; Value: $F0FFF0;
      Target: @clHoneydew),
    (Name: 'hotpink'; Value: $FF69B4;
      Target: @clHotpink),
    (Name: 'indianred'; Value: $CD5C5C;
      Target: @clIndianred),
    (Name: 'indigo'; Value: $4B0082;
      Target: @clIndigo),
    (Name: 'ivory'; Value: $FFFFF0;
      Target: @clIvory),
    (Name: 'khaki'; Value: $F0E68C;
      Target: @clKhaki),
    (Name: 'lavender'; Value: $E6E6FA;
      Target: @clLavender),
    (Name: 'lavenderblush'; Value: $FFF0F5;
      Target: @clLavenderblush),
    (Name: 'lawngreen'; Value: $7CFC00;
      Target: @clLawngreen),
    (Name: 'lemonchiffon'; Value: $FFFACD;
      Target: @clLemonchiffon),
    (Name: 'lightblue'; Value: $ADD8E6;
      Target: @clLightblue),
    (Name: 'lightcoral'; Value: $F08080;
      Target: @clLightcoral),
    (Name: 'lightcyan'; Value: $E0FFFF;
      Target: @clLightcyan),
    (Name: 'lightgoldenrodyellow'; Value: $FAFAD2;
      Target: @clLightgoldenrodyellow),
    (Name: 'lightgreen'; Value: $90EE90;
      Target: @clLightgreen),
    (Name: 'lightgrey'; Value: $D3D3D3;
      Target: @clLightgrey),
    (Name: 'lightpink'; Value: $FFB6C1;
      Target: @clLightpink),
    (Name: 'lightsalmon'; Value: $FFA07A;
      Target: @clLightsalmon),
    (Name: 'lightseagreen'; Value: $20B2AA;
      Target: @clLightseagreen),
    (Name: 'lightskyblue'; Value: $87CEFA;
      Target: @clLightskyblue),
    (Name: 'lightslategray'; Value: $778899;
      Target: @clLightslategray),
    (Name: 'lightslategrey'; Value: $778899;
      Target: @clLightslategrey),
    (Name: 'lightsteelblue'; Value: $B0C4DE;
      Target: @clLightsteelblue),
    (Name: 'lightyellow'; Value: $FFFFE0;
      Target: @clLightyellow),
    (Name: 'lime'; Value: $00FF00;
      Target: @clLime),
    (Name: 'limegreen'; Value: $32CD32;
      Target: @clLimegreen),
    (Name: 'linen'; Value: $FAF0E6;
      Target: @clLinen),
    (Name: 'magenta'; Value: $FF00FF;
      Target: @clMagenta),
    (Name: 'maroon'; Value: $800000;
      Target: @clMaroon),
    (Name: 'mediumaquamarine'; Value: $66CDAA;
      Target: @clMediumaquamarine),
    (Name: 'mediumblue'; Value: $0000CD;
      Target: @clMediumblue),
    (Name: 'mediumorchid'; Value: $BA55D3;
      Target: @clMediumorchid),
    (Name: 'mediumpurple'; Value: $9370DB;
      Target: @clMediumpurple),
    (Name: 'mediumseagreen'; Value: $3CB371;
      Target: @clMediumseagreen),
    (Name: 'mediumslateblue'; Value: $7B68EE;
      Target: @clMediumslateblue),
    (Name: 'mediumspringgreen'; Value: $00FA9A;
      Target: @clMediumspringgreen),
    (Name: 'mediumturquoise'; Value: $48D1CC;
      Target: @clMediumturquoise),
    (Name: 'mediumvioletred'; Value: $C71585;
      Target: @clMediumvioletred),
    (Name: 'midnightblue'; Value: $191970;
      Target: @clMidnightblue),
    (Name: 'mintcream'; Value: $F5FFFA;
      Target: @clMintcream),
    (Name: 'mistyrose'; Value: $FFE4E1;
      Target: @clMistyrose),
    (Name: 'moccasin'; Value: $FFE4B5;
      Target: @clMoccasin),
    (Name: 'navajowhite'; Value: $FFDEAD;
      Target: @clNavajowhite),
    (Name: 'navy'; Value: $000080;
      Target: @clNavy),
    (Name: 'oldlace'; Value: $FDF5E6;
      Target: @clOldlace),
    (Name: 'olive'; Value: $808000;
      Target: @clOlive),
    (Name: 'olivedrab'; Value: $6B8E23;
      Target: @clOlivedrab),
    (Name: 'orange'; Value: $FFA500;
      Target: @clOrange),
    (Name: 'orangered'; Value: $FF4500;
      Target: @clOrangered),
    (Name: 'orchid'; Value: $DA70D6;
      Target: @clOrchid),
    (Name: 'palegoldenrod'; Value: $EEE8AA;
      Target: @clPalegoldenrod),
    (Name: 'palegreen'; Value: $98FB98;
      Target: @clPalegreen),
    (Name: 'paleturquoise'; Value: $AFEEEE;
      Target: @clPaleturquoise),
    (Name: 'palevioletred'; Value: $DB7093;
      Target: @clPalevioletred),
    (Name: 'papayawhip'; Value: $FFEFD5;
      Target: @clPapayawhip),
    (Name: 'peachpuff'; Value: $FFDAB9;
      Target: @clPeachpuff),
    (Name: 'peru'; Value: $CD853F;
      Target: @clPeru),
    (Name: 'pink'; Value: $FFC0CB;
      Target: @clPink),
    (Name: 'plum'; Value: $DDA0DD;
      Target: @clPlum),
    (Name: 'powderblue'; Value: $B0E0E6;
      Target: @clPowderblue),
    (Name: 'purple'; Value: $800080;
      Target: @clPurple),
    (Name: 'red'; Value: $FF0000;
      Target: @clRed),
    (Name: 'rosybrown'; Value: $BC8F8F;
      Target: @clRosybrown),
    (Name: 'royalblue'; Value: $4169E1;
      Target: @clRoyalblue),
    (Name: 'saddlebrown'; Value: $8B4513;
      Target: @clSaddlebrown),
    (Name: 'salmon'; Value: $FA8072;
      Target: @clSalmon),
    (Name: 'sandybrown'; Value: $F4A460;
      Target: @clSandybrown),
    (Name: 'seagreen'; Value: $2E8B57;
      Target: @clSeagreen),
    (Name: 'seashell'; Value: $FFF5EE;
      Target: @clSeashell),
    (Name: 'sienna'; Value: $A0522D;
      Target: @clSienna),
    (Name: 'silver'; Value: $C0C0C0;
      Target: @clSilver),
    (Name: 'skyblue'; Value: $87CEEB;
      Target: @clSkyblue),
    (Name: 'slateblue'; Value: $6A5ACD;
      Target: @clSlateblue),
    (Name: 'slategray'; Value: $708090;
      Target: @clSlategray),
    (Name: 'slategrey'; Value: $708090;
      Target: @clSlategrey),
    (Name: 'snow'; Value: $FFFAFA;
      Target: @clSnow),
    (Name: 'springgreen'; Value: $00FF7F;
      Target: @clSpringgreen),
    (Name: 'steelblue'; Value: $4682B4;
      Target: @clSteelblue),
    (Name: 'tan'; Value: $D2B48C;
      Target: @clTan),
    (Name: 'teal'; Value: $008080;
      Target: @clTeal),
    (Name: 'thistle'; Value: $D8BFD8;
      Target: @clThistle),
    (Name: 'tomato'; Value: $FF6347;
      Target: @clTomato),
    (Name: 'turquoise'; Value: $40E0D0;
      Target: @clTurquoise),
    (Name: 'violet'; Value: $EE82EE;
      Target: @clViolet),
    (Name: 'wheat'; Value: $F5DEB3;
      Target: @clWheat),
    (Name: 'white'; Value: $FFFFFF;
      Target: @clWhite),
    (Name: 'whitesmoke'; Value: $F5F5F5;
      Target: @clWhitesmoke),
    (Name: 'yellow'; Value: $FFFF00;
      Target: @clYellow),
    (Name: 'yellowgreen'; Value: $9ACD32;
      Target: @clYellowgreen),
    (Name: 'fidblue'; Value: $3366CC;
      Target: @clFidblue),
    (Name: 'fidred'; Value: $CC0033;
      Target: @clFidred),
    (Name: 'fidlightblue'; Value: $D6E0F5;
      Target: @clFidlightblue));

function NoColor: TPdfColor;
begin
  Result.Kind := ckNone;
  Result.Red := 0;
  Result.Green := 0;
  Result.Blue := 0;
  Result.Alpha := 1;
  Result.Cyan := 0;
  Result.Magenta := 0;
  Result.Yellow := 0;
  Result.Black := 0;
  Result.Density := 1;
  Result.SpotName := '';
  Result.Knockout := -1;
end;

function Rgb(R, G, B: Double; Alpha: Double): TPdfColor;
begin
  Result := NoColor;
  Result.Kind := ckRgb;
  Result.Red := R;
  Result.Green := G;
  Result.Blue := B;
  Result.Alpha := Alpha;
end;

function PlainRgb(R, G, B: Double): TPdfColor;
begin
  Result := Rgb(R, G, B, 1);
  Result.Kind := ckPlainRgb;
end;

procedure CmykToRgb(C, M, Y, K: Double; out R, G, B: Double);
begin
  R := 1.0 - Math.Min(Double(1.0), C + K);
  G := 1.0 - Math.Min(Double(1.0), M + K);
  B := 1.0 - Math.Min(Double(1.0), Y + K);
end;

function MakeCmyk(AKind: TPdfColorKind; C, M, Y, K: Double;
  const SpotName: string; Density, Alpha: Double;
  Knockout: Integer): TPdfColor;
begin
  Result := NoColor;
  Result.Kind := AKind;
  Result.Cyan := C;
  Result.Magenta := M;
  Result.Yellow := Y;
  Result.Black := K;
  Result.SpotName := SpotName;
  Result.Density := Density;
  if Result.Density > 1 then
    Result.Density := 1;
  if Result.Density < 0 then
    Result.Density := 0;
  Result.Knockout := Knockout;
  Result.Alpha := Alpha;
  CmykToRgb(C, M, Y, K, Result.Red, Result.Green, Result.Blue);
  if Density < 1 then
  begin
    Result.Red := Density * (Result.Red - 1) + 1;
    Result.Green := Density * (Result.Green - 1) + 1;
    Result.Blue := Density * (Result.Blue - 1) + 1;
  end;
end;

function Cmyk(C, M, Y, K: Double; const SpotName: string;
  Density, Alpha: Double; Knockout: Integer): TPdfColor;
begin
  Result := MakeCmyk(ckCmyk, C, M, Y, K, SpotName, Density, Alpha,
    Knockout);
end;

function PCmyk(C, M, Y, K: Double; Density: Double;
  const SpotName: string; Alpha: Double; Knockout: Integer): TPdfColor;
begin
  Result := MakeCmyk(ckPCmyk, C / 100, M / 100, Y / 100, K / 100,
    SpotName, Density / 100, Alpha / 100, Knockout);
end;

function CmykSep(C, M, Y, K: Double; const SpotName: string;
  Density, Alpha: Double): TPdfColor;
begin
  Result := MakeCmyk(ckCmykSep, C, M, Y, K, SpotName, Density, Alpha, -1);
end;

function PCmykSep(C, M, Y, K: Double; const SpotName: string;
  Density, Alpha: Double): TPdfColor;
begin
  Result := MakeCmyk(ckPCmykSep, C / 100, M / 100, Y / 100, K / 100,
    SpotName, Density / 100, Alpha / 100, -1);
end;

function PlainCmyk(C, M, Y, K: Double): TPdfColor;
begin
  Result := MakeCmyk(ckPlainCmyk, C, M, Y, K, '', 1, 1, -1);
end;

function HexColor(Value: Int64; HasAlpha: Boolean): TPdfColor;
begin
  if HasAlpha then
    Result := Rgb(((Value shr 24) and $FF) / 255.0,
      ((Value shr 16) and $FF) / 255.0,
      ((Value shr 8) and $FF) / 255.0, (Value and $FF) / 255.0)
  else
    Result := Rgb(((Value shr 16) and $FF) / 255.0,
      ((Value shr 8) and $FF) / 255.0, (Value and $FF) / 255.0);
end;

{ int(text, base) for digits without a sign }
function TryDigits(const S: string; Base: Integer; out V: Int64): Boolean;
var
  I, D: Integer;
  T: string;
begin
  V := 0;
  T := Trim(S);
  Result := False;
  if (T = '') or (Length(T) > 15) then
    Exit;
  for I := 1 to Length(T) do
  begin
    case T[I] of
      '0'..'9': D := Ord(T[I]) - 48;
      'a'..'f': D := Ord(T[I]) - 87;
      'A'..'F': D := Ord(T[I]) - 55;
    else
      D := 99;
    end;
    if D >= Base then
      Exit;
    V := V * Base + D;
  end;
  Result := True;
end;

function TryHexColor(const Text: string; HtmlOnly, HasAlpha: Boolean;
  out C: TPdfColor): Boolean;
var
  T: string;
  Base: Integer;
  V: Int64;
begin
  C := NoColor;
  T := Text;
  Base := 10;
  if System.Copy(T, 1, 1) = '#' then
  begin
    Delete(T, 1, 1);
    Base := 16;
  end
  else
  begin
    if HtmlOnly then
      Exit(False);
    if LowerCase(System.Copy(T, 1, 2)) = '0x' then
    begin
      Delete(T, 1, 2);
      Base := 16;
    end;
  end;
  Result := TryDigits(T, Base, V);
  if Result then
    C := HexColor(V, HasAlpha);
end;

function HexColor(const Text: string; HtmlOnly, HasAlpha: Boolean):
  TPdfColor;
begin
  if not TryHexColor(Text, HtmlOnly, HasAlpha, Result) then
  begin
    if HtmlOnly and (System.Copy(Text, 1, 1) <> '#') then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('not a hex string');
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('invalid number for a colour: ''%s''',
      [Text]);
  end;
end;

function IsColor(const C: TPdfColor): Boolean;
begin
  Result := C.Kind <> ckNone;
end;

function IsCmyk(const C: TPdfColor): Boolean;
begin
  Result := C.Kind in [ckCmyk, ckPCmyk, ckCmykSep, ckPCmykSep];
end;

function IsSeparation(const C: TPdfColor): Boolean;
begin
  Result := C.Kind in [ckCmykSep, ckPCmykSep];
end;

function SameColor(const A, B: TPdfColor): Boolean;
var
  Pa, Pb: Boolean;
begin
  if (A.Kind = ckNone) or (B.Kind = ckNone) then
    Exit(A.Kind = B.Kind);
  Pa := A.Kind in [ckPlainRgb, ckPlainCmyk];
  Pb := B.Kind in [ckPlainRgb, ckPlainCmyk];
  if (Pa or Pb) and (A.Kind <> B.Kind) then
    Exit(False);
  if IsCmyk(A) or IsCmyk(B) or (A.Kind = ckPlainCmyk) then
    Result := (IsCmyk(A) = IsCmyk(B)) and (A.Cyan = B.Cyan) and
      (A.Magenta = B.Magenta) and (A.Yellow = B.Yellow) and
      (A.Black = B.Black) and (A.Density = B.Density) and
      (A.SpotName = B.SpotName) and (A.Alpha = B.Alpha)
  else
    Result := (A.Red = B.Red) and (A.Green = B.Green) and
      (A.Blue = B.Blue) and (A.Alpha = B.Alpha);
end;

function ColorRepr(const C: TPdfColor): string;
var
  Scale: Double;
  Name, Nums: string;
begin
  case C.Kind of
    ckNone: Exit('None');
    ckRgb:
      Exit('Color(' + StringReplace(PdfBasics.FpStr([C.Red, C.Green,
        C.Blue, C.Alpha]), ' ', ',', [rfReplaceAll]) + ')');
    ckPlainRgb:
      Exit('(' + StringReplace(PdfBasics.FpStr([C.Red, C.Green, C.Blue]),
        ' ', ', ', [rfReplaceAll]) + ')');
    ckPlainCmyk:
      Exit('(' + StringReplace(PdfBasics.FpStr([C.Cyan, C.Magenta,
        C.Yellow, C.Black]), ' ', ', ', [rfReplaceAll]) + ')');
    ckCmyk: Name := 'CMYKColor';
    ckPCmyk: Name := 'PCMYKColor';
    ckCmykSep: Name := 'CMYKColorSep';
  else
    Name := 'PCMYKColorSep';
  end;
  Scale := 1;
  if C.Kind in [ckPCmyk, ckPCmykSep] then
    Scale := 100;
  Nums := PdfBasics.FpStr([C.Cyan * Scale, C.Magenta * Scale,
    C.Yellow * Scale, C.Black * Scale]);
  Result := Name + '(' + StringReplace(Nums, ' ', ',', [rfReplaceAll]);
  if C.SpotName <> '' then
    Result := Result + ',spotName=''' + C.SpotName + '''';
  if C.Density <> 1 then
    Result := Result + ',density=' + PdfBasics.FpStr(C.Density * Scale);
  if C.Knockout >= 0 then
    Result := Result + ',knockout=' + IntToStr(C.Knockout);
  Nums := PdfBasics.FpStr(C.Alpha * Scale);
  if (Scale = 1) and (Nums[1] = '.') then
    Nums := '0' + Nums;
  Result := Result + ',alpha=' + Nums + ')';
end;

function Bits(V: Double): Integer;
begin
  Result := Trunc(V * 255) and 255;
end;

function HexVal(const C: TPdfColor): string;
begin
  Result := '0x' + LowerCase(IntToHex(Bits(C.Red), 2) +
    IntToHex(Bits(C.Green), 2) + IntToHex(Bits(C.Blue), 2));
end;

function HexValA(const C: TPdfColor): string;
begin
  Result := HexVal(C) + LowerCase(IntToHex(Bits(C.Alpha), 2));
end;

function WithAlpha(const C: TPdfColor; Alpha: Double): TPdfColor;
begin
  Result := C;
  Result.Alpha := Alpha;
end;

function WithDensity(const C: TPdfColor; Density: Double): TPdfColor;
begin
  Result := MakeCmyk(C.Kind, C.Cyan, C.Magenta, C.Yellow, C.Black,
    C.SpotName, Density, C.Alpha, C.Knockout);
end;

procedure RgbToCmyk(R, G, B: Double; out C, M, Y, K: Double);

  function Unit1(V: Double): Double;
  begin
    Result := Math.Min(Double(1.0), Math.Max(Double(0.0), V));
  end;

begin
  C := 1 - R;
  M := 1 - G;
  Y := 1 - B;
  K := Math.Min(C, Math.Min(M, Y));
  C := Unit1(C - K);
  M := Unit1(M - K);
  Y := Unit1(Y - K);
  K := Unit1(K);
end;

function HueToRgb(M1, M2, H: Double): Double;
begin
  if H < 0 then
    H := H + 1;
  if H > 1 then
    H := H - 1;
  if H * 6 < 1 then
    Exit(M1 + (M2 - M1) * H * 6);
  if H * 2 < 1 then
    Exit(M2);
  if H * 3 < 2 then
    Exit(M1 + (M2 - M1) * (4 - 6 * H));
  Result := M1;
end;

procedure HslToRgb(H, S, L: Double; out R, G, B: Double);
var
  M1, M2: Double;
begin
  if L <= 0.5 then
    M2 := L * (S + 1)
  else
    M2 := L + S - L * S;
  M1 := L * 2 - M2;
  R := HueToRgb(M1, M2, H + 1 / 3);
  G := HueToRgb(M1, M2, H);
  B := HueToRgb(M1, M2, H - 1 / 3);
end;

function BlackAndWhite(const C: TPdfColor): TPdfColor;
var
  N: Double;
begin
  N := (C.Red + C.Green + C.Blue) / 3.0;
  Result := Rgb(N, N, N, C.Alpha);
end;

function ColorDistance(const A, B: TPdfColor): Double;
begin
  Result := Sqrt(Sqr(A.Red - B.Red) + Sqr(A.Green - B.Green) +
    Sqr(A.Blue - B.Blue));
end;

function CmykDistance(const A, B: TPdfColor): Double;
begin
  if not (IsCmyk(A) and IsCmyk(B)) then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create('not a CMYK colour');
  Result := Sqrt(Sqr(A.Cyan - B.Cyan) + Sqr(A.Magenta - B.Magenta) +
    Sqr(A.Yellow - B.Yellow) + Sqr(A.Black - B.Black));
end;

function LinearlyInterpolated(const C0, C1: TPdfColor;
  X0, X1, X: Double): TPdfColor;
var
  Dx, T: Double;
  White: TPdfColor;

  function Mix(A, B: Double): Double;
  begin
    Result := A + T * (B - A) / Dx;
  end;

begin
  if C0.Kind <> C1.Kind then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Color classes must be the same for ' +
      'interpolation!'#10'Got ' + ColorRepr(C0) + ' and ' + ColorRepr(C1) +
      '''');
  if X1 < X0 then
    Exit(LinearlyInterpolated(C1, C0, X1, X0, X));
  if (X < X0 - 1E-8) or (X > X1 + 1E-8) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Can''t interpolate: x=' +
      Format('%.6f is not between %.6f and %.6f!', [X, X0, X1],
      InvariantFloatSettings));
  if X <= X0 then
    Exit(C0);
  if X >= X1 then
    Exit(C1);
  Dx := X1 - X0;
  T := X - X0;
  if C0.Kind = ckRgb then
    Exit(Rgb(Mix(C0.Red, C1.Red), Mix(C0.Green, C1.Green),
      Mix(C0.Blue, C1.Blue), Mix(C0.Alpha, C1.Alpha)));
  if not (C0.Kind in [ckCmyk, ckPCmyk]) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Can''t interpolate: Unknown color class!');
  White := Cmyk(0, 0, 0, 0);
  if CmykDistance(C0, C1) < 1E-8 then
  begin
    if C0.SpotName <> C1.SpotName then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create(
        'Identical cmyk, but different spotName');
    Result := MakeCmyk(C0.Kind, C0.Cyan, C0.Magenta, C0.Yellow, C0.Black,
      C0.SpotName, Mix(C0.Density, C1.Density), Mix(C0.Alpha, C1.Alpha),
      -1);
  end
  else if CmykDistance(C0, White) < 1E-8 then
    Result := MakeCmyk(C0.Kind, C1.Cyan, C1.Magenta, C1.Yellow, C1.Black,
      C1.SpotName, T * C1.Density / Dx, T * C1.Alpha / Dx, -1)
  else if CmykDistance(C1, White) < 1E-8 then
  begin
    if C0.Kind = ckCmyk then
      { reportlab gives a PCMYKColor here without multiplying by 100 }
      Result := PCmyk(C0.Cyan, C0.Magenta, C0.Yellow, C0.Black,
        C0.Density * (1 - T / Dx), C0.SpotName, C0.Alpha * (1 - T / Dx))
    else
      Result := MakeCmyk(ckPCmyk, C0.Cyan, C0.Magenta, C0.Yellow,
        C0.Black, C0.SpotName, C0.Density * (1 - T / Dx),
        C0.Alpha * (1 - T / Dx), -1);
  end
  else
    Result := MakeCmyk(C0.Kind, Mix(C0.Cyan, C1.Cyan),
      Mix(C0.Magenta, C1.Magenta), Mix(C0.Yellow, C1.Yellow),
      Mix(C0.Black, C1.Black), '', Mix(C0.Density, C1.Density),
      Mix(C0.Alpha, C1.Alpha), -1);
end;

{ a separating colour becomes an ordinary one }
function NotSeparating(const C: TPdfColor): TPdfColor;
begin
  Result := C;
  if C.Kind = ckCmykSep then
    Result.Kind := ckCmyk
  else if C.Kind = ckPCmykSep then
    Result.Kind := ckPCmyk;
end;

function Whiter(const C: TPdfColor; F: Double): TPdfColor;
var
  D, W: TPdfColor;
begin
  D := NotSeparating(C);
  if D.Kind = ckPCmyk then
    W := PCmyk(0, 0, 0, 0)
  else if D.Kind = ckCmyk then
    W := Cmyk(0, 0, 0, 0)
  else
    W := Rgb(1, 1, 1);
  Result := LinearlyInterpolated(W, D, 0, 1, F);
end;

function Blacker(const C: TPdfColor; F: Double): TPdfColor;
var
  D, B: TPdfColor;
begin
  D := NotSeparating(C);
  if D.Kind = ckPCmyk then
    B := PCmyk(0, 0, 0, 100)
  else if D.Kind = ckCmyk then
    B := Cmyk(0, 0, 0, 1)
  else
    B := Rgb(0, 0, 0);
  Result := LinearlyInterpolated(B, D, 0, 1, F);
end;

function Fader(const C: TPdfColor; N: Integer; Reverse: Boolean):
  TPdfColorArray;
var
  I, At: Integer;
  Scale, Step: Double;
begin
  Result := nil;
  SetLength(Result, N);
  Scale := 1;
  if C.Kind in [ckPCmyk, ckPCmykSep] then
    Scale := 100;
  Step := Scale / N;
  for I := 0 to N - 1 do
  begin
    At := I;
    if Reverse then
      At := N - 1 - I;
    Result[At] := WithDensity(C, (Scale - I * Step) / Scale);
  end;
end;

function NamedColor(const Name: string; out C: TPdfColor): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(NAMED) do
    if NAMED[I].Name = Name then
    begin
      C := NAMED[I].Target^;
      Exit(True);
    end;
  Result := True;
  if Name = 'transparent' then
    C := clTransparent
  else if Name = 'ReportLabBluePCMYK' then
    C := clReportLabBluePCMYK
  else
  begin
    C := NoColor;
    Result := False;
  end;
end;

function ColorNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(NAMED) + 2);
  for I := 0 to High(NAMED) do
    Result[I] := NAMED[I].Name;
  Result[Length(NAMED)] := 'transparent';
  Result[Length(NAMED) + 1] := 'ReportLabBluePCMYK';
end;

function Describe(const C: TPdfColor): string;
var
  I: Integer;
  Best: Double;

  procedure Compare(const Name: string; const Other: TPdfColor);
  var
    D: Double;
  begin
    D := ColorDistance(C, Other);
    if D < Best then
    begin
      Best := D;
      Result := Name;
    end;
  end;

begin
  Best := 10;
  Result := '';
  Compare('transparent', clTransparent);
  for I := 0 to High(NAMED) do
    Compare(NAMED[I].Name, NAMED[I].Target^);
  Compare('ReportLabBluePCMYK', clReportLabBluePCMYK);
  Result := 'best match is ' + Result + ', distance ' +
    Format('%.4f', [Best], InvariantFloatSettings);
end;

{ ---- reading texts ---- }

type
  { cssParse }
  TCssReader = record
    Text: string;
    procedure Bad(const What, V: string);
    function Number(const V: string; ALow, AHigh: Double;
      const What: string): Double;
    function PcVal(const V: string; const N: string = 'argument'): Double;
    function AlphaVal(const V: string; Top: Double;
      const N: string = 'alpha'): Double;
    function HueVal(const V: string): Double;
  end;

procedure TCssReader.Bad(const What, V: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('bad ' + What + ' value ''' + V +
    ''' in css color ''' + Text + '''');
end;

function TCssReader.Number(const V: string; ALow, AHigh: Double;
  const What: string): Double;
begin
  if not TryStrToFloat(Trim(V), Result, InvariantFloatSettings) or
    not (Result >= ALow) or not (Result <= AHigh) then
    Bad(What, V);
end;

function TCssReader.PcVal(const V: string; const N: string): Double;
var
  T: string;
begin
  T := Trim(V);
  while (T <> '') and (T[Length(T)] = '%') do
    SetLength(T, Length(T) - 1);
  if not TryStrToFloat(Trim(T), Result, InvariantFloatSettings) or
    not (Result >= 0) or not (Result <= 100) then
    Bad(N + ' percentage', Trim(V));
  Result := Result / 100;
end;

function TCssReader.AlphaVal(const V: string; Top: Double;
  const N: string): Double;
begin
  Result := Number(V, 0, Top, N + ' argument');
end;

function TCssReader.HueVal(const V: string): Double;
begin
  Result := Number(V, -1E8, 1E8, 'hue argument');
  Result := Result - 360 * Floor(Result / 360);
  Result := Result + 360;
  Result := (Result - 360 * Floor(Result / 360)) / 360;
end;

{ the parts of a list: at commas, or else at blanks }
function SplitList(const S: string): TStringArray;
begin
  if Pos(',', S) > 0 then
    Result := PyStr.Split(S, ',')
  else
    Result := PyStr.Split(S);
end;

function TryCss(const Text: string; out C: TPdfColor): Boolean;
const
  KINDS: array[0..3] of string = ('pcmyk', 'cmyk', 'rgb', 'hsl');
var
  Css: TCssReader;
  Rest, Inner, Slash, All: string;
  K, I, J, Want: Integer;
  HasA, HasPc, HasDot: Boolean;
  Top, A, R, G, B: Double;
  V: array[0..3] of Double;
  Parts: TStringArray;

  procedure BadList;
  begin
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('css color ''' + Text +
      ''' has bad argument list ''' + Rest + '''');
  end;

begin
  C := NoColor;
  Css.Text := Text;
  Rest := TrimLeft(Text);
  K := -1;
  for I := 0 to 3 do
    if System.Copy(Rest, 1, Length(KINDS[I])) = KINDS[I] then
    begin
      K := I;
      Break;
    end;
  if K < 0 then
    Exit(False);
  Delete(Rest, 1, Length(KINDS[K]));
  HasA := System.Copy(Rest, 1, 1) = 'a';
  if HasA then
    Delete(Rest, 1, 1);
  Rest := TrimLeft(Rest);
  { ( numbers ) or ( numbers / alpha ) }
  Slash := '';
  if (Length(Rest) < 2) or (Rest[1] <> '(') or
    (Rest[Length(Rest)] <> ')') then
    BadList;
  Inner := System.Copy(Rest, 2, Length(Rest) - 2);
  if Pos(')', Inner) > 0 then
    BadList;
  I := Pos('/', Inner);
  if I > 0 then
  begin
    Slash := TrimLeft(System.Copy(Inner, I + 1, MaxInt));
    SetLength(Inner, I - 1);
    J := 1;
    while (J <= 3) and (J <= Length(Slash)) and
      (Slash[J] in ['0'..'9']) do
      Inc(J);
    if (J <= Length(Slash)) and (Slash[J] = '.') then
    begin
      Inc(J);
      while (J <= Length(Slash)) and (Slash[J] in ['0'..'9']) do
        Inc(J);
    end;
    if (J <= Length(Slash)) and (Slash[J] = '%') then
      Inc(J);
    if J <= Length(Slash) then
      BadList;
  end;
  if HasA and (Slash <> '') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('css color ''' + Text +
      ''' has both inline alpha and /alpha%');
  Parts := SplitList(TrimLeft(Inner));
  Want := 3;
  if K < 2 then
    Want := 4;
  if Length(Parts) <> Want + Ord(HasA) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('css color ''' + Text +
      ''' has wrong number of components');
  Top := 1;
  if K = 0 then
    Top := 100;
  A := Top;
  if HasA then
    Slash := Parts[Want];
  if Slash <> '' then
  begin
    if Pos('%', Slash) > 0 then
    begin
      if HasA then
        A := Css.PcVal(Slash, 'alpha')
      else
        A := Css.PcVal(Slash, '/' + Slash);
    end
    else
      A := Css.AlphaVal(Slash, Top);
  end;
  All := '';
  for I := 0 to Want - 1 do
    All := All + Parts[I];
  HasDot := Pos('.', All) > 0;
  HasPc := Pos('%', All) > 0;
  if K < 2 then
  begin
    V[0] := Css.AlphaVal(Parts[0], Top, 'cyan');
    V[1] := Css.AlphaVal(Parts[1], Top, 'magenta');
    V[2] := Css.AlphaVal(Parts[2], Top, 'yellow');
    V[3] := Css.AlphaVal(Parts[3], Top, 'black');
    if K = 0 then
      C := PCmyk(V[0], V[1], V[2], V[3], 100, '', A)
    else
      C := Cmyk(V[0], V[1], V[2], V[3], '', 1, A);
    Exit(True);
  end;
  if K = 3 then
  begin
    HslToRgb(Css.HueVal(Parts[0]), Css.PcVal(Parts[1]),
      Css.PcVal(Parts[2]), R, G, B);
    C := Rgb(R, G, B, A);
    Exit(True);
  end;
  for I := 0 to 2 do
    if HasPc then
      V[I] := Trunc(Css.PcVal(Parts[I]) * 255 + 0.5) / 255
    else if HasDot then
      V[I] := Css.Number(Parts[I], 0, 1, 'argument')
    else
      V[I] := Trunc(Css.Number(Parts[I], 0, 255, 'argument')) / 255;
  C := Rgb(V[0], V[1], V[2], A);
  Result := True;
end;

{ Name(arg, arg), a tuple or a list }
function TryCall(const Text: string; out C: TPdfColor): Boolean;
var
  Name, Body, S: string;
  I, N: Integer;
  Parts: TStringArray;
  V: array[0..5] of Double;
  Inner: TPdfColor;
begin
  C := NoColor;
  Result := False;
  S := Trim(Text);
  I := 1;
  while (I <= Length(S)) and (S[I] in ['A'..'Z', 'a'..'z']) do
    Inc(I);
  Name := System.Copy(S, 1, I - 1);
  if (I >= Length(S)) or not (S[I] in ['(', '[']) or
    not (S[Length(S)] in [')', ']']) then
    Exit;
  Body := Trim(System.Copy(S, I + 1, Length(S) - I - 1));
  if Body = '' then
    Exit;
  Parts := PyStr.Split(Body, ',');
  if (Name = 'Whiter') or (Name = 'Blacker') then
  begin
    if (Length(Parts) <> 2) or
      not TryToColor(Trim(Parts[0]), Inner) or
      not TryStrToFloat(Trim(Parts[1]), V[0], InvariantFloatSettings) then
      Exit;
    if Name = 'Whiter' then
      C := Whiter(Inner, V[0])
    else
      C := Blacker(Inner, V[0]);
    Exit(True);
  end;
  if Name = 'HexColor' then
  begin
    Body := StringReplace(StringReplace(Body, '''', '', [rfReplaceAll]),
      '"', '', [rfReplaceAll]);
    Exit(TryHexColor(Body, False, False, C));
  end;
  N := Length(Parts);
  if (N > 1) and (Trim(Parts[N - 1]) = '') then
    Dec(N);
  if N > 6 then
    Exit;
  for I := 0 to 5 do
    V[I] := 0;
  for I := 0 to N - 1 do
    if not TryStrToFloat(Trim(Parts[I]), V[I], InvariantFloatSettings) then
      Exit;
  if (Name = '') and (N in [3, 4]) then
  begin
    for I := 0 to N - 1 do
      if (V[I] < 0) or (V[I] > 1) then
        Exit;
    if N = 3 then
      C := Rgb(V[0], V[1], V[2])
    else
      C := Cmyk(V[0], V[1], V[2], V[3]);
    Result := True;
  end
  else if (Name = 'Color') and (N <= 4) then
  begin
    if N < 4 then
      V[3] := 1;
    C := Rgb(V[0], V[1], V[2], V[3]);
    Result := True;
  end
  else if (N = 4) and (Name = 'CMYKColor') then
  begin
    C := Cmyk(V[0], V[1], V[2], V[3]);
    Result := True;
  end
  else if (N in [4, 5]) and (Name = 'PCMYKColor') then
  begin
    if N < 5 then
      V[4] := 100;
    C := PCmyk(V[0], V[1], V[2], V[3], V[4]);
    Result := True;
  end;
end;

function TryToColor(const Text: string; out C: TPdfColor): Boolean;
begin
  if TryCss(Text, C) then
    Exit(True);
  if NamedColor(PyStr.Lower(Text), C) then
    Exit(True);
  if TryCall(Text, C) then
    Exit(True);
  if NamedColor(Text, C) then
    Exit(True);
  Result := TryHexColor(Trim(Text), False, False, C);
end;

function ToColor(const Text: string): TPdfColor;
begin
  if not TryToColor(Text, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid color value ''' + Text + '''');
end;

procedure BadSpace(const Kind: string; const C: TPdfColor);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('Non ' + Kind + ' color ' + ColorRepr(C));
end;

function Enforce(Rule: TColorSpaceRule; const C: TPdfColor): TPdfColor;
var
  V: Double;
  Grey: Boolean;
begin
  Result := C;
  if Rule = csAny then
    Exit;
  if C.Kind = ckPlainRgb then
    Result.Kind := ckRgb
  else if C.Kind = ckPlainCmyk then
    Result.Kind := ckCmyk;
  Grey := (Result.Red = Result.Blue) and (Result.Blue = Result.Green);
  case Rule of
    csSep:
      if not IsSeparation(Result) then
        BadSpace('separating', C);
    csSepBlack:
      if not IsSeparation(Result) then
      begin
        if Grey then
          Result := Cmyk(0, 0, 0, 1, '', 1 - Result.Red)
        else
          BadSpace('separating or black', C);
      end;
    csSepCmyk:
      if not IsSeparation(Result) then
      begin
        if Grey then
          Result := Cmyk(0, 0, 0, 1, '', 1 - Result.Red)
        else if not IsCmyk(Result) then
          BadSpace('separating or CMYK', C);
      end;
    csCmyk:
      if not IsCmyk(Result) then
      begin
        if Grey then
          Result := Cmyk(0, 0, 0, 1 - Result.Red, '', 1, Result.Alpha)
        else
          BadSpace('CMYK', C);
      end
      else if IsSeparation(Result) then
        Result.Kind := ckCmyk;
  else
    if IsCmyk(Result) then
    begin
      if (Result.Cyan <> 0) or (Result.Magenta <> 0) or
        (Result.Yellow <> 0) then
        BadSpace('RGB', C);
      V := 1 - Result.Black * Result.Density;
      Result := Rgb(V, V, V, Result.Alpha);
    end;
  end;
end;

procedure SetUp;
var
  I: Integer;
begin
  for I := 0 to High(NAMED) do
    NAMED[I].Target^ := HexColor(Int64(NAMED[I].Value));
  clTransparent := Rgb(0, 0, 0, 0);
  clReportLabBluePCMYK := PCmyk(100, 65, 0, 30, 100, 'Pantone 288U');
end;

initialization
  SetUp;

end.
