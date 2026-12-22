unit Email;

{ Email - Free Pascal port of Python's email package.

  WORK IN PROGRESS (2026-12-23): a translation in source order of Lib/email
  (CPython v3.12.13) replaces the earlier behaviour port. Translated so
  far: errors.py, charset.py, base64mime.py, quoprimime.py,
  _encoded_words.py, the date functions and quote of _parseaddr.py (the
  address parser is the EmailAddr unit's), utils.py and header.py.

  Adaptations:
  - str is a UTF-8 Pascal string of code points (a lone surrogate, as
    surrogateescape makes them, in its three-byte form); bytes are
    RawByteString. str.lower() and upper() map ASCII letters only, and
    isdigit() knows ASCII digits only.
  - A str that can be None is a TOptStr.
  - The defects are exceptions (EMessageDefect and its subclasses, with
    CharsetError among them as in _encoded_words); a list of defects owns
    them. MultipartConversionError is a MessageError only (not also a
    TypeError).
  - QP, BASE64 and SHORTEST are ENC_QP, ENC_BASE64 and ENC_SHORTEST (the
    unit Base64 has the name), and None is ENC_NONE.
  - Charset.get_body_encoding returns '' for the encode_7or8bit function.
  - Header.__init__ and append take a str; AppendBytes takes bytes. A
    header_name of '' is None. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, StringX, Codecs,
  Encodings, Binascii, DateTimeX, EmailAddr;

type
  TOptStr = record
    Has: Boolean;
    S: string;
  end;

  TOptInt = record
    Has: Boolean;
    V: Int64;
  end;

function OS(const S: string): TOptStr;
function ONone: TOptStr;
function OptEq(const A, B: TOptStr): Boolean;
function OptRepr(const A: TOptStr): string;

{ ==== errors.py ==== }

type
  EMessageError = class(EPyError)
  public
    function PyName: string; override;
  end;
  EMessageParseError = class(EMessageError);
  EHeaderParseError = class(EMessageParseError);
  EBoundaryError = class(EMessageParseError);
  EMultipartConversionError = class(EMessageError);
  ECharsetError = class(EMessageError);
  EHeaderWriteError = class(EMessageError);

  EMessageDefect = class(EPyValueError)
  public
    Line: TOptStr;
    constructor Create; overload;
    constructor Create(const ALine: string); overload;
    constructor CreateOpt(const ALine: TOptStr);
    function PyName: string; override;
  end;
  EMessageDefectClass = class of EMessageDefect;

  ENoBoundaryInMultipartDefect = class(EMessageDefect);
  EStartBoundaryNotFoundDefect = class(EMessageDefect);
  ECloseBoundaryNotFoundDefect = class(EMessageDefect);
  EFirstHeaderLineIsContinuationDefect = class(EMessageDefect);
  EMisplacedEnvelopeHeaderDefect = class(EMessageDefect);
  EMissingHeaderBodySeparatorDefect = class(EMessageDefect);
  EMalformedHeaderDefect = EMissingHeaderBodySeparatorDefect;
  EMultipartInvariantViolationDefect = class(EMessageDefect);
  EInvalidMultipartContentTransferEncodingDefect = class(EMessageDefect);
  EUndecodableBytesDefect = class(EMessageDefect);
  EInvalidBase64PaddingDefect = class(EMessageDefect);
  EInvalidBase64CharactersDefect = class(EMessageDefect);
  EInvalidBase64LengthDefect = class(EMessageDefect);
  EHeaderDefect = class(EMessageDefect);
  EInvalidHeaderDefect = class(EHeaderDefect);
  EHeaderMissingRequiredValue = class(EHeaderDefect);
  ENonPrintableDefect = class(EHeaderDefect)
  public
    NonPrintables: TStringArray;
    constructor CreateChars(const ANonPrintables: TStringArray);
  end;
  EObsoleteHeaderDefect = class(EHeaderDefect);
  ENonASCIILocalPartDefect = class(EHeaderDefect);
  EInvalidDateDefect = class(EHeaderDefect);

  { a list of defects; it owns them }
  TDefectList = class(TObjectList)
  public
    constructor Create;
    function Defect(Index: Integer): Exception;
  end;

{ str() of a defect or another exception, as Python prints it }
function DefectStr(E: Exception): string;
function DefectName(E: Exception): string;

{ ==== charset.py ==== }

const
  ENC_QP = 1;
  ENC_BASE64 = 2;
  ENC_SHORTEST = 3;
  { None for header_encoding/body_encoding }
  ENC_NONE = 0;
  RFC2047_CHROME_LEN = 7;
  DEFAULT_CHARSET = 'us-ascii';
  UNKNOWN8BIT = 'unknown-8bit';

type
  { the maxlengths generator of _ValueFormatter: First, then Rest }
  TMaxLengths = record
    First, Rest: Integer;
    Started: Boolean;
  end;

  TCharset = class
  public
    InputCharset: string;
    HeaderEncoding, BodyEncoding: Integer;
    OutputCharset: string;
    InputCodec, OutputCodec: TOptStr;
    constructor Create(const AInputCharset: string = DEFAULT_CHARSET);
    { Charset(bytes) }
    constructor CreateBytes(const AInputCharset: RawByteString);
    function Repr: string;
    function Str: string;
    function Equals(const Other: string): Boolean; reintroduce;
    { 'quoted-printable', 'base64', or '' for encode_7or8bit }
    function GetBodyEncoding: string;
    function GetOutputCharset: string;
    function HeaderEncode(const S: string): string;
    function HeaderEncodeLines(const S: string;
      var MaxLengths: TMaxLengths): TStringArray;
    function BodyEncode(const S: string): string;
    { the encoder module of _get_encoder: ENC_QP, ENC_BASE64 or ENC_NONE }
    function GetEncoder(const HeaderBytes: RawByteString): Integer;
    function Copy: TCharset;
  end;

procedure AddCharset(const Charset: string; HeaderEnc: Integer = ENC_NONE;
  BodyEnc: Integer = ENC_NONE; const OutputCharset: string = '';
  HasOutputCharset: Boolean = False);
procedure AddAlias(const Alias, Canonical: string);
procedure AddCodec(const Charset, CodecName: string);
{ charset._encode }
function CharsetEncode(const S, Codec: string): RawByteString;

{ ==== base64mime.py ==== }

function Base64mimeHeaderLength(const B: RawByteString): Integer;
function Base64mimeHeaderEncode(const HeaderBytes: RawByteString;
  const Charset: string = 'iso-8859-1'): string;
function Base64mimeBodyEncode(const S: RawByteString;
  MaxLineLen: Integer = 76; const Eol: string = #10): string;
{ decode of a str; body_decode and decodestring are the same }
function Base64mimeDecode(const S: string): RawByteString;
function Base64mimeDecodeBytes(const S: RawByteString): RawByteString;

{ ==== quoprimime.py ==== }

function QuoprimimeHeaderCheck(Octet: Byte): Boolean;
function QuoprimimeBodyCheck(Octet: Byte): Boolean;
function QuoprimimeHeaderLength(const B: RawByteString): Integer;
function QuoprimimeBodyLength(const B: RawByteString): Integer;
function QuoprimimeUnquote(const S: string): string;
function QuoprimimeQuote(const C: string): string;
function QuoprimimeHeaderEncode(const HeaderBytes: RawByteString;
  const Charset: string = 'iso-8859-1'): string;
function QuoprimimeBodyEncode(const Body: string; MaxLineLen: Integer = 76;
  const Eol: string = #10): string;
{ decode; body_decode and decodestring are the same }
function QuoprimimeDecode(const Encoded: string;
  const Eol: string = #10): string;
function QuoprimimeHeaderDecode(const S: string): string;
{ _max_append }
procedure QuoprimimeMaxAppend(L: TStrings; const S: string; MaxLen: Integer;
  const Extra: string = '');

{ ==== _encoded_words.py ==== }

type
  TEwDecoded = record
    Str, Charset, Lang: string;
  end;

{ decode_q, decode_b: the bytes and the defects, which the caller owns }
function EwDecodeQ(const Encoded: RawByteString; Defects: TDefectList):
  RawByteString;
function EwEncodeQ(const B: RawByteString): string;
function EwLenQ(const B: RawByteString): Integer;
function EwDecodeB(const Encoded: RawByteString; Defects: TDefectList):
  RawByteString;
function EwEncodeB(const B: RawByteString): string;
function EwLenB(const B: RawByteString): Integer;
{ decode(ew): the defects are added to Defects }
function EwDecode(const Ew: string; Defects: TDefectList): TEwDecoded;
function EwEncode(const S: string; const Charset: string = 'utf-8';
  const Encoding: string = ''; const Lang: string = ''): string;

{ ==== _parseaddr.py: the dates and quote ==== }

type
  { the 10-tuple of parsedate_tz; TzOffset.Has False for None }
  TParsedDate = record
    Year, Month, Day, Hour, Minute, Second, Weekday, Yearday, IsDst: Int64;
    TzOffset: TOptInt;
  end;

{ False for None }
function ParseDateTz(const Data: string; out D: TParsedDate): Boolean;
function ParseDateTzRaw(const Data: string; out D: TParsedDate): Boolean;
function ParseDate(const Data: string; out D: TParsedDate): Boolean;
function MkTimeTz(const D: TParsedDate): Int64;
function Quote(const S: string): string;

{ ==== utils.py ==== }

function FormatAddr(const Name, Address: string;
  const Charset: string = 'utf-8'): string; overload;
function FormatAddr(const Name, Address: string; Charset: TCharset): string;
  overload;
function GetAddresses(const FieldValues: array of string;
  Strict: Boolean = True): TEmailPairs;
function ParseAddr(const Addr: string; Strict: Boolean = True): TEmailPair;
function FormatDate(TimeVal: Double; LocalTime: Boolean = False;
  UseGmt: Boolean = False): string; overload;
function FormatDate(LocalTime: Boolean = False;
  UseGmt: Boolean = False): string; overload;
function FormatDatetime(const Dt: TDateTimeRec; UseGmt: Boolean = False):
  string;
function MakeMsgid(const IdString: TOptStr; const Domain: TOptStr): string;
function ParsedateToDatetime(const Data: string): TDateTimeRec;
function Unquote(const S: string): string;
type
  TRfc2231 = record
    Charset, Language: TOptStr;
    Value: string;
  end;
function DecodeRfc2231(const S: string): TRfc2231;
function EncodeRfc2231(const S: string; const Charset: TOptStr;
  const Language: TOptStr): string;

type
  { a parameter value of decode_params: a str, or the (charset, language,
    value) tuple of an RFC 2231 value }
  TParamValue = record
    IsTuple: Boolean;
    Value: string;
    Charset, Language: TOptStr;
  end;
  TParam = record
    Name: string;
    Value: TParamValue;
  end;
  TParams = array of TParam;

function PV(const S: string): TParamValue;
function DecodeParams(const Params: TParams): TParams;
function CollapseRfc2231Value(const Value: TParamValue;
  const Errors: string = 'replace';
  const FallbackCharset: string = 'us-ascii'): string;
function HasSurrogates(const S: string): Boolean;
function Sanitize(const S: string): string;

{ ==== header.py ==== }

type
  TDecodedPart = record
    { a str when Charset is None and the header had no encoded word,
      bytes otherwise }
    Data: RawByteString;
    IsBytes: Boolean;
    Charset: TOptStr;
  end;
  TDecodedParts = array of TDecodedPart;

  THeaderChunk = record
    S: string;
    Charset: TCharset;
  end;

  THeader = class
  private
    FCharset: TCharset;
    FContinuationWs: string;
    FChunks: array of THeaderChunk;
    FMaxLineLen, FHeaderLen: Integer;
    FCharsets: TObjectList;
    function OwnCharset(C: TCharset): TCharset;
    function NonCText(const S: string): Boolean;
    procedure Normalize;
  public
    { Charset '' is None }
    constructor Create(const S: TOptStr; const Charset: string = '';
      MaxLineLen: Integer = -1; const HeaderName: string = '';
      const ContinuationWs: string = ' '; const Errors: string = 'strict');
      overload;
    constructor Create; overload;
    destructor Destroy; override;
    function Str: string;
    function Equals(const Other: string): Boolean; reintroduce;
    { Charset '' is None }
    procedure Append(const S: string; const Charset: string = '';
      const Errors: string = 'strict'); overload;
    procedure Append(const S: string; Charset: TCharset;
      const Errors: string = 'strict'); overload;
    procedure AppendBytes(const S: RawByteString; const Charset: string = '';
      const Errors: string = 'strict'); overload;
    procedure AppendBytes(const S: RawByteString; Charset: TCharset;
      const Errors: string = 'strict'); overload;
    { MaxLineLen -1 is None }
    function Encode(const SplitChars: string = ';, ' + #9;
      MaxLineLen: Integer = -1; const LineSep: string = #10): string;
    function ChunkCount: Integer;
    function Chunk(I: Integer): THeaderChunk;
  end;

function DecodeHeader(const Header: string): TDecodedParts; overload;
function DecodeHeader(H: THeader): TDecodedParts; overload;
function MakeHeader(const DecodedSeq: TDecodedParts; MaxLineLen: Integer = -1;
  const HeaderName: string = ''; const ContinuationWs: string = ' '): THeader;

implementation

uses
  Re, Base64, SocketX;

{$I EmailBase.inc}

{ ==== errors.py ==== }

function EMessageError.PyName: string;
begin
  Result := System.Copy(ClassName, 2, MaxInt);
end;

constructor EMessageDefect.Create;
begin
  inherited Create('');
  Line := ONone;
end;

constructor EMessageDefect.Create(const ALine: string);
begin
  inherited Create(ALine);
  Line := OS(ALine);
end;

constructor EMessageDefect.CreateOpt(const ALine: TOptStr);
begin
  if ALine.Has then
    Create(ALine.S)
  else
    Create;
end;

function EMessageDefect.PyName: string;
begin
  Result := System.Copy(ClassName, 2, MaxInt);
end;

function ListRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

constructor ENonPrintableDefect.CreateChars(
  const ANonPrintables: TStringArray);
begin
  { super().__init__(non_printables): the defect's line is the list }
  inherited Create(ListRepr(ANonPrintables));
  NonPrintables := ANonPrintables;
  Message := 'the following ASCII non-printables found in header: ' +
    ListRepr(ANonPrintables);
end;

constructor TDefectList.Create;
begin
  inherited Create(True);
end;

function TDefectList.Defect(Index: Integer): Exception;
begin
  Result := Exception(Items[Index]);
end;

function DefectStr(E: Exception): string;
begin
  Result := E.Message;
end;

function DefectName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
end;

{ ==== charset.py ==== }

type
  TCharsetEntry = record
    Name: string;
    HeaderEnc, BodyEnc: Integer;
    Output: TOptStr;
  end;

var
  CHARSETS: array of TCharsetEntry;
  ALIASES: TStringList;
  CODEC_MAP: TStringList;
  { the CODEC_MAP names whose codec is None }
  CODEC_NONE: TStringList;

procedure PutCharset(const Name: string; H, B: Integer; const O: TOptStr);
var
  I: Integer;
begin
  for I := 0 to High(CHARSETS) do
    if CHARSETS[I].Name = Name then
    begin
      CHARSETS[I].HeaderEnc := H;
      CHARSETS[I].BodyEnc := B;
      CHARSETS[I].Output := O;
      Exit;
    end;
  I := Length(CHARSETS);
  SetLength(CHARSETS, I + 1);
  CHARSETS[I].Name := Name;
  CHARSETS[I].HeaderEnc := H;
  CHARSETS[I].BodyEnc := B;
  CHARSETS[I].Output := O;
end;

function FindCharset(const Name: string; out E: TCharsetEntry): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(CHARSETS) do
    if CHARSETS[I].Name = Name then
    begin
      E := CHARSETS[I];
      Exit(True);
    end;
  Result := False;
end;

function AliasGet(const Name: string): string;
var
  I: Integer;
begin
  I := ALIASES.IndexOf(Name);
  if I >= 0 then
    Result := ALIASES.ValueFromIndex[I]
  else
    Result := Name;
end;

function CodecGet(const Name: string): TOptStr;
var
  I: Integer;
begin
  if CODEC_NONE.IndexOf(Name) >= 0 then
    Exit(ONone);
  I := CODEC_MAP.IndexOfName(Name);
  if I >= 0 then
    Result := OS(CODEC_MAP.ValueFromIndex[I])
  else
    Result := OS(Name);
end;

procedure InitCharsets;
const
  QPs: array[0..11] of string = ('iso-8859-1', 'iso-8859-2', 'iso-8859-3',
    'iso-8859-4', 'iso-8859-9', 'iso-8859-10', 'iso-8859-13',
    'iso-8859-14', 'iso-8859-15', 'iso-8859-16', 'windows-1252', 'viscii');
  AL: array[0..25] of string = ('latin_1', 'iso-8859-1', 'latin-1',
    'iso-8859-1', 'latin_2', 'iso-8859-2', 'latin-2', 'iso-8859-2',
    'latin_3', 'iso-8859-3', 'latin-3', 'iso-8859-3', 'latin_4',
    'iso-8859-4', 'latin-4', 'iso-8859-4', 'latin_5', 'iso-8859-9',
    'latin-5', 'iso-8859-9', 'latin_6', 'iso-8859-10', 'latin-6',
    'iso-8859-10', 'latin_7', 'iso-8859-13');
  AL2: array[0..21] of string = ('latin-7', 'iso-8859-13', 'latin_8',
    'iso-8859-14', 'latin-8', 'iso-8859-14', 'latin_9', 'iso-8859-15',
    'latin-9', 'iso-8859-15', 'latin_10', 'iso-8859-16', 'latin-10',
    'iso-8859-16', 'cp949', 'ks_c_5601-1987', 'euc_jp', 'euc-jp', 'euc_kr',
    'euc-kr', 'ascii', 'us-ascii');
var
  I: Integer;
begin
  for I := 0 to High(QPs) do
    PutCharset(QPs[I], ENC_QP, ENC_QP, ONone);
  PutCharset('us-ascii', ENC_NONE, ENC_NONE, ONone);
  PutCharset('big5', ENC_BASE64, ENC_BASE64, ONone);
  PutCharset('gb2312', ENC_BASE64, ENC_BASE64, ONone);
  PutCharset('euc-jp', ENC_BASE64, ENC_NONE, OS('iso-2022-jp'));
  PutCharset('shift_jis', ENC_BASE64, ENC_NONE, OS('iso-2022-jp'));
  PutCharset('iso-2022-jp', ENC_BASE64, ENC_NONE, ONone);
  PutCharset('koi8-r', ENC_BASE64, ENC_BASE64, ONone);
  PutCharset('utf-8', ENC_SHORTEST, ENC_BASE64, OS('utf-8'));
  ALIASES := TStringList.Create;
  ALIASES.CaseSensitive := True;
  I := 0;
  while I < High(AL) do
  begin
    ALIASES.Add(AL[I] + '=' + AL[I + 1]);
    Inc(I, 2);
  end;
  I := 0;
  while I < High(AL2) do
  begin
    ALIASES.Add(AL2[I] + '=' + AL2[I + 1]);
    Inc(I, 2);
  end;
  ALIASES.NameValueSeparator := '=';
  { IndexOf by name below }
  CODEC_MAP := TStringList.Create;
  CODEC_MAP.CaseSensitive := True;
  CODEC_MAP.Add('gb2312=eucgb2312_cn');
  CODEC_MAP.Add('big5=big5_tw');
  CODEC_NONE := TStringList.Create;
  CODEC_NONE.CaseSensitive := True;
  CODEC_NONE.Add('us-ascii');
end;

procedure AddCharset(const Charset: string; HeaderEnc: Integer;
  BodyEnc: Integer; const OutputCharset: string; HasOutputCharset: Boolean);
begin
  if BodyEnc = ENC_SHORTEST then
    raise EPyValueError.Create('SHORTEST not allowed for body_enc');
  if HasOutputCharset then
    PutCharset(Charset, HeaderEnc, BodyEnc, OS(OutputCharset))
  else
    PutCharset(Charset, HeaderEnc, BodyEnc, ONone);
end;

procedure AddAlias(const Alias, Canonical: string);
var
  I: Integer;
begin
  I := ALIASES.IndexOfName(Alias);
  if I >= 0 then
    ALIASES.ValueFromIndex[I] := Canonical
  else
    ALIASES.Add(Alias + '=' + Canonical);
end;

procedure AddCodec(const Charset, CodecName: string);
var
  I: Integer;
begin
  I := CODEC_NONE.IndexOf(Charset);
  if I >= 0 then
    CODEC_NONE.Delete(I);
  I := CODEC_MAP.IndexOfName(Charset);
  if I >= 0 then
    CODEC_MAP.ValueFromIndex[I] := CodecName
  else
    CODEC_MAP.Add(Charset + '=' + CodecName);
end;

function CharsetEncode(const S, Codec: string): RawByteString;
begin
  if Codec = UNKNOWN8BIT then
    Result := EncodeStr(S, 'ascii', 'surrogateescape')
  else
    Result := EncodeStr(S, Codec);
end;

constructor TCharset.Create(const AInputCharset: string);
var
  Cs, Conv: string;
  E: TCharsetEntry;
  I: Integer;
begin
  inherited Create;
  if not CanEncode(AInputCharset, 'ascii') then
    raise ECharsetError.Create(AInputCharset);
  Cs := PyLower(AInputCharset);
  I := ALIASES.IndexOfName(Cs);
  if I >= 0 then
    InputCharset := ALIASES.ValueFromIndex[I]
  else
    InputCharset := Cs;
  if not FindCharset(InputCharset, E) then
  begin
    E.HeaderEnc := ENC_SHORTEST;
    E.BodyEnc := ENC_BASE64;
    E.Output := ONone;
  end;
  if (not E.Output.Has) or (E.Output.S = '') then
    Conv := InputCharset
  else
    Conv := E.Output.S;
  HeaderEncoding := E.HeaderEnc;
  BodyEncoding := E.BodyEnc;
  I := ALIASES.IndexOfName(Conv);
  if I >= 0 then
    OutputCharset := ALIASES.ValueFromIndex[I]
  else
    OutputCharset := Conv;
  InputCodec := CodecGet(InputCharset);
  OutputCodec := CodecGet(OutputCharset);
end;

constructor TCharset.CreateBytes(const AInputCharset: RawByteString);
var
  S: string;
begin
  try
    S := DecodeBytes(AInputCharset, 'ascii');
  except
    on ECodecsUnicodeDecodeError do
      raise ECharsetError.Create(PythonReprBytes(AInputCharset));
  end;
  Create(S);
end;

function TCharset.Repr: string;
begin
  Result := PyLower(InputCharset);
end;

function TCharset.Str: string;
begin
  Result := Repr;
end;

function TCharset.Equals(const Other: string): Boolean;
begin
  Result := Str = PyLower(Other);
end;

function TCharset.GetBodyEncoding: string;
begin
  if BodyEncoding = ENC_SHORTEST then
    raise EPyAssertionError.Create('');
  if BodyEncoding = ENC_QP then
    Result := 'quoted-printable'
  else if BodyEncoding = ENC_BASE64 then
    Result := 'base64'
  else
    Result := '';
end;

function TCharset.GetOutputCharset: string;
begin
  if OutputCharset <> '' then
    Result := OutputCharset
  else
    Result := InputCharset;
end;

function TCharset.GetEncoder(const HeaderBytes: RawByteString): Integer;
var
  Len64, LenQp: Integer;
begin
  if HeaderEncoding = ENC_BASE64 then
    Result := ENC_BASE64
  else if HeaderEncoding = ENC_QP then
    Result := ENC_QP
  else if HeaderEncoding = ENC_SHORTEST then
  begin
    Len64 := Base64mimeHeaderLength(HeaderBytes);
    LenQp := QuoprimimeHeaderLength(HeaderBytes);
    if Len64 < LenQp then
      Result := ENC_BASE64
    else
      Result := ENC_QP;
  end
  else
    Result := ENC_NONE;
end;

function ModuleHeaderEncode(Module: Integer; const B: RawByteString;
  const Codec: string): string;
begin
  if Module = ENC_BASE64 then
    Result := Base64mimeHeaderEncode(B, Codec)
  else
    Result := QuoprimimeHeaderEncode(B, Codec);
end;

function ModuleHeaderLength(Module: Integer; const B: RawByteString):
  Integer;
begin
  if Module = ENC_BASE64 then
    Result := Base64mimeHeaderLength(B)
  else
    Result := QuoprimimeHeaderLength(B);
end;

function TCharset.HeaderEncode(const S: string): string;
var
  Codec: string;
  HeaderBytes: RawByteString;
  Module: Integer;
begin
  if OutputCodec.Has and (OutputCodec.S <> '') then
    Codec := OutputCodec.S
  else
    Codec := 'us-ascii';
  HeaderBytes := CharsetEncode(S, Codec);
  Module := GetEncoder(HeaderBytes);
  if Module = ENC_NONE then
    Exit(S);
  Result := ModuleHeaderEncode(Module, HeaderBytes, Codec);
end;

function NextMaxLength(var M: TMaxLengths): Integer;
begin
  if not M.Started then
  begin
    M.Started := True;
    Result := M.First;
  end
  else
    Result := M.Rest;
end;

function TCharset.HeaderEncodeLines(const S: string;
  var MaxLengths: TMaxLengths): TStringArray;
var
  Codec, Charset, ThisLine, JoinedLine: string;
  HeaderBytes: RawByteString;
  Module, Extra, MaxLen, Len, K: Integer;
  Chars: TStringArray;
  Ch: string;
  Current: string;
  HasNone: Boolean;

  procedure Add(const V: string; IsNone: Boolean);
  begin
    SetLength(Result, K + 1);
    if IsNone then
      Result[K] := #0
    else
      Result[K] := V;
    Inc(K);
  end;

begin
  if OutputCodec.Has and (OutputCodec.S <> '') then
    Codec := OutputCodec.S
  else
    Codec := 'us-ascii';
  HeaderBytes := CharsetEncode(S, Codec);
  Module := GetEncoder(HeaderBytes);
  if Module = ENC_NONE then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''header_encode''');
  Charset := GetOutputCharset;
  Extra := Length(Charset) + RFC2047_CHROME_LEN;
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  Current := '';
  MaxLen := NextMaxLength(MaxLengths) - Extra;
  Chars := CpChars(S);
  HasNone := False;
  for Ch in Chars do
  begin
    ThisLine := Current + Ch;
    Len := ModuleHeaderLength(Module, CharsetEncode(ThisLine, Charset));
    if Len > MaxLen then
    begin
      if (K = 0) and (Current = '') then
      begin
        Add('', True);
        HasNone := True;
      end
      else
      begin
        JoinedLine := Current;
        HeaderBytes := CharsetEncode(JoinedLine, Codec);
        Add(ModuleHeaderEncode(Module, HeaderBytes, Codec), False);
      end;
      Current := Ch;
      MaxLen := NextMaxLength(MaxLengths) - Extra;
    end
    else
      Current := ThisLine;
  end;
  JoinedLine := Current;
  HeaderBytes := CharsetEncode(JoinedLine, Codec);
  Add(ModuleHeaderEncode(Module, HeaderBytes, Codec), False);
  if HasNone then ;
end;

function TCharset.BodyEncode(const S: string): string;
begin
  if S = '' then
    Exit(S);
  if BodyEncoding = ENC_BASE64 then
    Result := Base64mimeBodyEncode(EncodeStr(S, OutputCharset))
  else if BodyEncoding = ENC_QP then
    Result := QuoprimimeBodyEncode(Latin1Str(EncodeStr(S, OutputCharset)))
  else
    Result := DecodeBytes(EncodeStr(S, OutputCharset), 'ascii');
end;

function TCharset.Copy: TCharset;
begin
  Result := TCharset.Create(InputCharset);
  Result.InputCharset := InputCharset;
  Result.HeaderEncoding := HeaderEncoding;
  Result.BodyEncoding := BodyEncoding;
  Result.OutputCharset := OutputCharset;
  Result.InputCodec := InputCodec;
  Result.OutputCodec := OutputCodec;
end;

{ ==== base64mime.py ==== }

function Base64mimeHeaderLength(const B: RawByteString): Integer;
var
  Groups, Leftover: Integer;
begin
  Groups := Length(B) div 3;
  Leftover := Length(B) mod 3;
  Result := Groups * 4;
  if Leftover <> 0 then
    Inc(Result, 4);
end;

function B64Enc(const B: RawByteString): string;
begin
  Result := B64Encode(BytesOf(B));
end;

function Base64mimeHeaderEncode(const HeaderBytes: RawByteString;
  const Charset: string): string;
begin
  if HeaderBytes = '' then
    Exit('');
  Result := '=?' + Charset + '?b?' + B64Enc(HeaderBytes) + '?=';
end;

function Base64mimeBodyEncode(const S: RawByteString; MaxLineLen: Integer;
  const Eol: string): string;
var
  MaxUnencoded, I: Integer;
  Enc: string;
begin
  if S = '' then
    Exit('');
  Result := '';
  MaxUnencoded := MaxLineLen * 3 div 4;
  I := 1;
  while I <= Length(S) do
  begin
    Enc := BytesToRaw(B2aBase64(BytesOf(System.Copy(S, I, MaxUnencoded))));
    if EndsWith(Enc, #10) and (Eol <> #10) then
      Enc := System.Copy(Enc, 1, Length(Enc) - 1) + Eol;
    Result := Result + Enc;
    Inc(I, MaxUnencoded);
  end;
end;

function A2b(const B: RawByteString): RawByteString;
begin
  try
    Result := BytesToRaw(A2bBase64(BytesOf(B)));
  except
    on E: EBinasciiError do
      raise EBinasciiError.Create(E.Message);
  end;
end;

function Base64mimeDecode(const S: string): RawByteString;
begin
  if S = '' then
    Exit('');
  Result := A2b(RawUnicodeEscape(S));
end;

function Base64mimeDecodeBytes(const S: RawByteString): RawByteString;
begin
  if S = '' then
    Exit('');
  Result := A2b(S);
end;

{ ==== quoprimime.py ==== }

var
  QUOPRI_MAP, QUOPRI_HEADER_MAP, QUOPRI_BODY_MAP,
  QUOPRI_BODY_ENCODE_MAP: array[0..255] of string;

procedure InitQuopri;
const
  HeaderSafe = '-!*+/ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' +
    '0123456789';
  BodySafe = ' !"#$%&''()*+,-./0123456789:;<>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ' +
    '[\]^_`abcdefghijklmnopqrstuvwxyz{|}~'#9;
var
  C: Integer;
begin
  for C := 0 to 255 do
    QUOPRI_MAP[C] := '=' + IntToHex(C, 2);
  QUOPRI_HEADER_MAP := QUOPRI_MAP;
  QUOPRI_BODY_MAP := QUOPRI_MAP;
  for C := 1 to Length(HeaderSafe) do
    QUOPRI_HEADER_MAP[Ord(HeaderSafe[C])] := HeaderSafe[C];
  QUOPRI_HEADER_MAP[Ord(' ')] := '_';
  for C := 1 to Length(BodySafe) do
    QUOPRI_BODY_MAP[Ord(BodySafe[C])] := BodySafe[C];
  QUOPRI_BODY_ENCODE_MAP := QUOPRI_BODY_MAP;
  QUOPRI_BODY_ENCODE_MAP[13] := #13;
  QUOPRI_BODY_ENCODE_MAP[10] := #10;
end;

{ chr(octet) as a str }
function ChrStr(C: Integer): string;
begin
  Result := CpEncode(C);
end;

function QuoprimimeHeaderCheck(Octet: Byte): Boolean;
begin
  Result := ChrStr(Octet) <> QUOPRI_HEADER_MAP[Octet];
end;

function QuoprimimeBodyCheck(Octet: Byte): Boolean;
begin
  Result := ChrStr(Octet) <> QUOPRI_BODY_MAP[Octet];
end;

function QuoprimimeHeaderLength(const B: RawByteString): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(B) do
    Inc(Result, Length(QUOPRI_HEADER_MAP[Ord(B[I])]));
end;

function QuoprimimeBodyLength(const B: RawByteString): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(B) do
    Inc(Result, Length(QUOPRI_BODY_MAP[Ord(B[I])]));
end;

procedure QuoprimimeMaxAppend(L: TStrings; const S: string; MaxLen: Integer;
  const Extra: string);
begin
  if L.Count = 0 then
    L.Add(PyLStrip(S))
  else if CpLen(L[L.Count - 1]) + CpLen(S) <= MaxLen then
    L[L.Count - 1] := L[L.Count - 1] + Extra + S
  else
    L.Add(PyLStrip(S));
end;

function HexVal(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

function IsHex(C: Char): Boolean; inline;
begin
  Result := HexVal(C) >= 0;
end;

function QuoprimimeUnquote(const S: string): string;
var
  Part: string;
  V: Int64;
begin
  { chr(int(s[1:3], 16)) }
  Part := CpSlice(S, 1, 3);
  if (Length(Part) = 2) and IsHex(Part[1]) and IsHex(Part[2]) then
    Result := ChrStr(HexVal(Part[1]) * 16 + HexVal(Part[2]))
  else if (Length(Part) = 1) and IsHex(Part[1]) then
    Result := ChrStr(HexVal(Part[1]))
  else
  begin
    V := 0;
    raise EPyValueError.Create('invalid literal for int() with base 16: ' +
      PythonReprStr(Part));
    if V = 0 then ;
  end;
end;

function QuoprimimeQuote(const C: string): string;
var
  N: Integer;
  Cp: Integer;
begin
  Cp := CpDecodeAt(C, 1, N);
  if Cp > 255 then
    raise EPyIndexError.Create('list index out of range');
  Result := QUOPRI_MAP[Cp];
end;

function QuoprimimeHeaderEncode(const HeaderBytes: RawByteString;
  const Charset: string): string;
var
  I: Integer;
  Encoded: string;
begin
  if HeaderBytes = '' then
    Exit('');
  Encoded := '';
  for I := 1 to Length(HeaderBytes) do
    Encoded := Encoded + QUOPRI_HEADER_MAP[Ord(HeaderBytes[I])];
  Result := '=?' + Charset + '?q?' + Encoded + '?=';
end;

{ str.translate(_QUOPRI_BODY_ENCODE_MAP): code points over 255 are kept }
function TranslateBody(const S: string): string;
var
  I, N, Cp: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    Cp := CpDecodeAt(S, I, N);
    if Cp <= 255 then
      Result := Result + QUOPRI_BODY_ENCODE_MAP[Cp]
    else
      Result := Result + System.Copy(S, I, N);
    Inc(I, N);
  end;
end;

function QuoprimimeBodyEncode(const Body: string; MaxLineLen: Integer;
  const Eol: string): string;
var
  B, SoftBreak, Q: string;
  MaxLineLen1, Start, LastStart, Stop, Room, I: Integer;
  Lines: TStringArray;
  Line: TIntArray;
  Encoded: TStringList;
  Last: Integer;
begin
  if MaxLineLen < 4 then
    raise EPyValueError.Create('maxlinelen must be at least 4');
  if Body = '' then
    Exit(Body);
  B := TranslateBody(Body);
  SoftBreak := '=' + Eol;
  MaxLineLen1 := MaxLineLen - 1;
  Encoded := TStringList.Create;
  try
    Lines := PySplitLines(B);
    for I := 0 to High(Lines) do
    begin
      Line := CpArray(Lines[I]);
      Start := 0;
      LastStart := Length(Line) - 1 - MaxLineLen;
      while Start <= LastStart do
      begin
        Stop := Start + MaxLineLen1;
        if Line[Stop - 2] = Ord('=') then
        begin
          Encoded.Add(CpString(Line, Start, Stop - 1));
          Start := Stop - 2;
        end
        else if Line[Stop - 1] = Ord('=') then
        begin
          Encoded.Add(CpString(Line, Start, Stop));
          Start := Stop - 1;
        end
        else
        begin
          Encoded.Add(CpString(Line, Start, Stop) + '=');
          Start := Stop;
        end;
      end;
      if (Length(Line) > 0) and ((Line[High(Line)] = 32) or
        (Line[High(Line)] = 9)) then
      begin
        Last := Line[High(Line)];
        Room := Start - LastStart;
        if Room >= 3 then
          Q := QuoprimimeQuote(Chr(Last))
        else if Room = 2 then
          Q := Chr(Last) + SoftBreak
        else
          Q := SoftBreak + QuoprimimeQuote(Chr(Last));
        Encoded.Add(CpString(Line, Start, Length(Line) - 1) + Q);
      end
      else
        Encoded.Add(CpString(Line, Start));
    end;
    if (CpLast(Body) = #13) or (CpLast(Body) = #10) then
      Encoded.Add('');
    Result := JoinList(Eol, Encoded);
  finally
    Encoded.Free;
  end;
end;

function QuoprimimeDecode(const Encoded: string; const Eol: string): string;
var
  Lines: TStringArray;
  Line: TStringArray;
  L: string;
  I, N, K: Integer;
  C: string;
  Decoded: string;
begin
  if Encoded = '' then
    Exit(Encoded);
  Decoded := '';
  Lines := PySplitLines(Encoded);
  for K := 0 to High(Lines) do
  begin
    L := PyRStrip(Lines[K]);
    if L = '' then
    begin
      Decoded := Decoded + Eol;
      Continue;
    end;
    Line := CpChars(L);
    I := 0;
    N := Length(Line);
    while I < N do
    begin
      C := Line[I];
      if C <> '=' then
      begin
        Decoded := Decoded + C;
        Inc(I);
      end
      else if I + 1 = N then
      begin
        Inc(I);
        Continue;
      end
      else if (I + 2 < N) and (Length(Line[I + 1]) = 1) and
        IsHex(Line[I + 1][1]) and (Length(Line[I + 2]) = 1) and
        IsHex(Line[I + 2][1]) then
      begin
        Decoded := Decoded + QuoprimimeUnquote(Line[I] + Line[I + 1] +
          Line[I + 2]);
        Inc(I, 3);
      end
      else
      begin
        Decoded := Decoded + C;
        Inc(I);
      end;
      if I = N then
        Decoded := Decoded + Eol;
    end;
  end;
  C := CpLast(Encoded);
  if (C <> #13) and (C <> #10) and EndsWith(Decoded, Eol) then
    Decoded := CpAllButLast(Decoded);
  Result := Decoded;
end;

function QuoprimimeHeaderDecode(const S: string): string;
var
  T: string;
  I: Integer;
begin
  T := StringReplace(S, '_', ' ', [rfReplaceAll]);
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    if (T[I] = '=') and (I + 2 <= Length(T)) and IsHex(T[I + 1]) and
      IsHex(T[I + 2]) then
    begin
      Result := Result + ChrStr(HexVal(T[I + 1]) * 16 + HexVal(T[I + 2]));
      Inc(I, 3);
    end
    else
    begin
      Result := Result + T[I];
      Inc(I);
    end;
  end;
end;

{ ==== _encoded_words.py ==== }

function EwDecodeQ(const Encoded: RawByteString; Defects: TDefectList):
  RawByteString;
var
  T: RawByteString;
  I: Integer;
begin
  T := StringReplace(Encoded, '_', ' ', [rfReplaceAll]);
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    if (T[I] = '=') and (I + 2 <= Length(T)) and IsHex(T[I + 1]) and
      IsHex(T[I + 2]) then
    begin
      Result := Result + Chr(HexVal(T[I + 1]) * 16 + HexVal(T[I + 2]));
      Inc(I, 3);
    end
    else
    begin
      Result := Result + T[I];
      Inc(I);
    end;
  end;
end;

function QByteMap(B: Byte): string;
const
  Safe = '-!*+/ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' +
    '0123456789';
begin
  if B = Ord(' ') then
    Result := '_'
  else if Pos(Chr(B), Safe) > 0 then
    Result := Chr(B)
  else
    Result := '=' + IntToHex(B, 2);
end;

function EwEncodeQ(const B: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(B) do
    Result := Result + QByteMap(Ord(B[I]));
end;

function EwLenQ(const B: RawByteString): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(B) do
    Inc(Result, Length(QByteMap(Ord(B[I]))));
end;

{ base64.b64decode(s, validate=...) }
function B64Dec(const S: RawByteString; Validate: Boolean): RawByteString;
var
  I, N: Integer;
begin
  if Validate then
  begin
    // re.fullmatch(b'[A-Za-z0-9+/]*={0,2}', s)
    N := Length(S);
    I := 1;
    while (I <= N) and (S[I] in ['A'..'Z', 'a'..'z', '0'..'9', '+', '/']) do
      Inc(I);
    if (I <= N) and (S[I] = '=') then
      Inc(I);
    if (I <= N) and (S[I] = '=') then
      Inc(I);
    if I <= N then
      raise EBinasciiError.Create('Non-base64 digit found');
  end;
  Result := BytesToRaw(A2bBase64(BytesOf(S), Validate));
end;

function EwDecodeB(const Encoded: RawByteString; Defects: TDefectList):
  RawByteString;
var
  PadErr: Integer;
  MissingPadding: RawByteString;
begin
  PadErr := Length(Encoded) mod 4;
  if PadErr <> 0 then
    MissingPadding := System.Copy('===', 1, 4 - PadErr)
  else
    MissingPadding := '';
  try
    Result := B64Dec(Encoded + MissingPadding, True);
    if PadErr <> 0 then
      Defects.Add(EInvalidBase64PaddingDefect.Create);
  except
    on EBinasciiError do
    begin
      try
        Result := B64Dec(Encoded, False);
        Defects.Add(EInvalidBase64CharactersDefect.Create);
      except
        on EBinasciiError do
        begin
          try
            Result := B64Dec(Encoded + '==', False);
            Defects.Add(EInvalidBase64CharactersDefect.Create);
            Defects.Add(EInvalidBase64PaddingDefect.Create);
          except
            on EBinasciiError do
            begin
              Result := Encoded;
              Defects.Add(EInvalidBase64LengthDefect.Create);
            end;
          end;
        end;
      end;
    end;
  end;
end;

function EwEncodeB(const B: RawByteString): string;
begin
  Result := B64Enc(B);
end;

function EwLenB(const B: RawByteString): Integer;
var
  Groups, Leftover: Integer;
begin
  Groups := Length(B) div 3;
  Leftover := Length(B) mod 3;
  Result := Groups * 4;
  if Leftover <> 0 then
    Inc(Result, 4);
end;

function EwDecode(const Ew: string; Defects: TDefectList): TEwDecoded;
var
  Parts: TStringArray;
  Charset, Cte, CteString, Lang: string;
  P: Integer;
  BString: RawByteString;
begin
  Parts := PySplitSep(Ew, '?');
  if Length(Parts) <> 5 then
  begin
    if Length(Parts) > 5 then
      raise EPyValueError.Create('too many values to unpack (expected 5)')
    else
      raise EPyValueError.Create('not enough values to unpack (expected 5, ' +
        'got ' + IntToStr(Length(Parts)) + ')');
  end;
  Charset := Parts[1];
  Cte := Parts[2];
  CteString := Parts[3];
  P := Pos('*', Charset);
  if P > 0 then
  begin
    Lang := System.Copy(Charset, P + 1, MaxInt);
    Charset := System.Copy(Charset, 1, P - 1);
  end
  else
    Lang := '';
  Cte := PyLower(Cte);
  BString := EncodeStr(CteString, 'ascii', 'surrogateescape');
  if Cte = 'q' then
    BString := EwDecodeQ(BString, Defects)
  else if Cte = 'b' then
    BString := EwDecodeB(BString, Defects)
  else
    raise EPyKeyError.Create(PythonReprStr(Cte));
  try
    Result.Str := DecodeBytes(BString, Charset);
  except
    on ECodecsUnicodeDecodeError do
    begin
      Defects.Add(EUndecodableBytesDefect.Create('Encoded word contains ' +
        'bytes not decodable using ' + PythonReprStr(Charset) + ' charset'));
      Result.Str := DecodeBytes(BString, Charset, 'surrogateescape');
    end;
    on E: Exception do
      if (E is ECodecsLookupError) or (E is ECodecsUnicodeEncodeError) then
      begin
        Result.Str := DecodeBytes(BString, 'ascii', 'surrogateescape');
        if PyLower(Charset) <> 'unknown-8bit' then
          Defects.Add(ECharsetError.Create('Unknown charset ' +
            PythonReprStr(Charset) + ' in encoded word; decoded as ' +
            'unknown bytes'));
      end
      else
        raise;
  end;
  Result.Charset := Charset;
  Result.Lang := Lang;
end;

function EwEncode(const S: string; const Charset: string;
  const Encoding: string; const Lang: string): string;
var
  BString: RawByteString;
  Enc, L, Encoded: string;
  QLen, BLen: Integer;
begin
  if Charset = 'unknown-8bit' then
    BString := EncodeStr(S, 'ascii', 'surrogateescape')
  else
    BString := EncodeStr(S, Charset);
  Enc := Encoding;
  if Enc = '' then
  begin
    QLen := EwLenQ(BString);
    BLen := EwLenB(BString);
    if QLen - BLen < 5 then
      Enc := 'q'
    else
      Enc := 'b';
  end;
  if Enc = 'q' then
    Encoded := EwEncodeQ(BString)
  else if Enc = 'b' then
    Encoded := EwEncodeB(BString)
  else
    raise EPyKeyError.Create(PythonReprStr(Enc));
  L := Lang;
  if L <> '' then
    L := '*' + L;
  Result := '=?' + Charset + L + '?' + Enc + '?' + Encoded + '?=';
end;

{ ==== _parseaddr.py ==== }

const
  MONTHNAMES: array[0..23] of string = ('jan', 'feb', 'mar', 'apr', 'may',
    'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec', 'january', 'february',
    'march', 'april', 'may', 'june', 'july', 'august', 'september',
    'october', 'november', 'december');
  DAYNAMES: array[0..6] of string = ('mon', 'tue', 'wed', 'thu', 'fri',
    'sat', 'sun');
  TZNAMES: array[0..13] of string = ('UT', 'UTC', 'GMT', 'Z', 'AST', 'ADT',
    'EST', 'EDT', 'CST', 'CDT', 'MST', 'MDT', 'PST', 'PDT');
  TZVALUES: array[0..13] of Integer = (0, 0, 0, 0, -400, -300, -500, -400,
    -600, -500, -700, -600, -800, -700);

function IndexIn(const S: string; const A: array of string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(I);
  Result := -1;
end;

{ int(s) of Python: False for the ValueError }
function PyIntOf(const S: string; out V: Int64): Boolean;
begin
  Result := PythonInt(S, V);
end;

function ParseDateTzRaw(const Data: string; out D: TParsedDate): Boolean;
var
  Parts, Stuff, Tm: TStringArray;
  S, Dd, Mm, Yy, TmS, Tz, Thh, Tmm, Tss, T: string;
  I, K, Mi: Integer;
  VYy, VDd, VThh, VTmm, VTss, TzOffset, TzSign: Int64;
  HasTz: Boolean;
begin
  Result := False;
  D := Default(TParsedDate);
  if Data = '' then
    Exit;
  Parts := PySplitWs(Data);
  if Length(Parts) = 0 then
    Exit;
  if EndsWith(Parts[0], ',') or (IndexIn(PyLower(Parts[0]), DAYNAMES) >= 0)
  then
    Parts := System.Copy(Parts, 1, MaxInt)
  else
  begin
    I := LastDelimiter(',', Parts[0]);
    if I > 0 then
      Parts[0] := System.Copy(Parts[0], I + 1, MaxInt);
  end;
  if Length(Parts) = 3 then
  begin
    Stuff := PySplitSep(Parts[0], '-');
    if Length(Stuff) = 3 then
    begin
      SetLength(Stuff, 5);
      Stuff[3] := Parts[1];
      Stuff[4] := Parts[2];
      Parts := Stuff;
    end;
  end;
  if Length(Parts) = 4 then
  begin
    S := Parts[3];
    I := Pos('+', S);
    if I = 0 then
      I := Pos('-', S);
    if I > 1 then
    begin
      SetLength(Parts, 5);
      Parts[3] := System.Copy(S, 1, I - 1);
      Parts[4] := System.Copy(S, I, MaxInt);
    end
    else
    begin
      SetLength(Parts, 5);
      Parts[4] := '';
    end;
  end;
  if Length(Parts) < 5 then
    Exit;
  Dd := Parts[0];
  Mm := Parts[1];
  Yy := Parts[2];
  TmS := Parts[3];
  Tz := Parts[4];
  if (Dd = '') or (Mm = '') or (Yy = '') then
    Exit;
  Mm := PyLower(Mm);
  if IndexIn(Mm, MONTHNAMES) < 0 then
  begin
    T := Mm;
    Mm := PyLower(Dd);
    Dd := T;
    if IndexIn(Mm, MONTHNAMES) < 0 then
      Exit;
  end;
  Mi := IndexIn(Mm, MONTHNAMES) + 1;
  if Mi > 12 then
    Dec(Mi, 12);
  if CpLast(Dd) = ',' then
    Dd := CpAllButLast(Dd);
  I := Pos(':', Yy);
  if I > 1 then
  begin
    T := Yy;
    Yy := TmS;
    TmS := T;
  end;
  if CpLast(Yy) = ',' then
  begin
    Yy := CpAllButLast(Yy);
    if Yy = '' then
      Exit;
  end;
  if not PyIsDigitCh(CpFirst(Yy)) then
  begin
    T := Yy;
    Yy := Tz;
    Tz := T;
  end;
  if CpLast(TmS) = ',' then
    TmS := CpAllButLast(TmS);
  Tm := PySplitSep(TmS, ':');
  if Length(Tm) = 2 then
  begin
    Thh := Tm[0];
    Tmm := Tm[1];
    Tss := '0';
  end
  else if Length(Tm) = 3 then
  begin
    Thh := Tm[0];
    Tmm := Tm[1];
    Tss := Tm[2];
  end
  else if (Length(Tm) = 1) and (Pos('.', Tm[0]) > 0) then
  begin
    Tm := PySplitSep(Tm[0], '.');
    if Length(Tm) = 2 then
    begin
      Thh := Tm[0];
      Tmm := Tm[1];
      Tss := '0';
    end
    else if Length(Tm) = 3 then
    begin
      Thh := Tm[0];
      Tmm := Tm[1];
      Tss := Tm[2];
    end
    else
      Exit;
  end
  else
    Exit;
  if not (PyIntOf(Yy, VYy) and PyIntOf(Dd, VDd) and PyIntOf(Thh, VThh) and
    PyIntOf(Tmm, VTmm) and PyIntOf(Tss, VTss)) then
    Exit;
  if VYy < 100 then
  begin
    if VYy > 68 then
      Inc(VYy, 1900)
    else
      Inc(VYy, 2000);
  end;
  HasTz := False;
  TzOffset := 0;
  Tz := PyUpper(Tz);
  K := IndexIn(Tz, TZNAMES);
  if K >= 0 then
  begin
    TzOffset := TZVALUES[K];
    HasTz := True;
  end
  else
  begin
    if PyIntOf(Tz, TzOffset) then
      HasTz := True;
    if HasTz and (TzOffset = 0) and StartsWith(Tz, '-') then
      HasTz := False;
  end;
  if HasTz and (TzOffset <> 0) then
  begin
    if TzOffset < 0 then
    begin
      TzSign := -1;
      TzOffset := -TzOffset;
    end
    else
      TzSign := 1;
    TzOffset := TzSign * ((TzOffset div 100) * 3600 + (TzOffset mod 100) * 60);
  end;
  D.Year := VYy;
  D.Month := Mi;
  D.Day := VDd;
  D.Hour := VThh;
  D.Minute := VTmm;
  D.Second := VTss;
  D.Weekday := 0;
  D.Yearday := 1;
  D.IsDst := -1;
  D.TzOffset.Has := HasTz;
  D.TzOffset.V := TzOffset;
  Result := True;
end;

function ParseDateTz(const Data: string; out D: TParsedDate): Boolean;
begin
  Result := ParseDateTzRaw(Data, D);
  if not Result then
    Exit;
  if not D.TzOffset.Has then
  begin
    D.TzOffset.Has := True;
    D.TzOffset.V := 0;
  end;
end;

function ParseDate(const Data: string; out D: TParsedDate): Boolean;
begin
  Result := ParseDateTz(Data, D);
  if Result then
    D.TzOffset.Has := False;
end;

function DaysFromCivil(Y, M, Dd: Int64): Int64;
begin
  { calendar.timegm's days: datetime.date(y, m, 1).toordinal() - EPOCH +
    d - 1, so a day out of range carries on }
  Result := DateOrdinal(DateCreate(Y, M, 1)) - 719163 + Dd - 1;
end;

function MkTimeTz(const D: TParsedDate): Int64;
var
  T: Int64;
begin
  if not D.TzOffset.Has then
    raise EPyNotImplementedError.Create('mktime_tz of a local time is ' +
      'not supported');
  { calendar.timegm }
  T := DaysFromCivil(D.Year, D.Month, D.Day) * 86400 + D.Hour * 3600 +
    D.Minute * 60 + D.Second;
  Result := T - D.TzOffset.V;
end;

function Quote(const S: string): string;
begin
  Result := StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]), '"',
    '\"', [rfReplaceAll]);
end;

{ ==== utils.py ==== }

function HasSurrogates(const S: string): Boolean;
begin
  { s.encode() raises for a lone surrogate }
  Result := not CanEncode(S, 'utf-8');
end;

function Sanitize(const S: string): string;
begin
  Result := DecodeBytes(EncodeStr(S, 'utf-8', 'surrogateescape'), 'utf-8',
    'replace');
end;

function FormatAddr(const Name, Address: string; Charset: TCharset): string;
var
  Quotes, N: string;
  I: Integer;
begin
  EncodeStr(Address, 'ascii');
  if Name <> '' then
  begin
    if not CanEncode(Name, 'ascii') then
      Exit(Charset.HeaderEncode(Name) + ' <' + Address + '>');
    Quotes := '';
    for I := 1 to Length(Name) do
      if Name[I] in [']', '[', '\', '(', ')', '<', '>', '@', ',', ':', ';',
        '"', '.'] then
      begin
        Quotes := '"';
        Break;
      end;
    N := '';
    for I := 1 to Length(Name) do
      if Name[I] in ['\', '"'] then
        N := N + '\' + Name[I]
      else
        N := N + Name[I];
    Exit(Quotes + N + Quotes + ' <' + Address + '>');
  end;
  Result := Address;
end;

function FormatAddr(const Name, Address: string; const Charset: string):
  string;
var
  C: TCharset;
begin
  if (Name <> '') and not CanEncode(Name, 'ascii') then
  begin
    EncodeStr(Address, 'ascii');
    C := TCharset.Create(Charset);
    try
      Result := FormatAddr(Name, Address, C);
    finally
      C.Free;
    end;
  end
  else
    Result := FormatAddr(Name, Address, TCharset(nil));
end;

function GetAddresses(const FieldValues: array of string; Strict: Boolean):
  TEmailPairs;
begin
  Result := EmailAddr.GetAddresses(FieldValues, Strict);
end;

function ParseAddr(const Addr: string; Strict: Boolean): TEmailPair;
begin
  Result := EmailAddr.ParseAddr(Addr, Strict);
end;

const
  DAYABBR: array[0..6] of string = ('Mon', 'Tue', 'Wed', 'Thu', 'Fri',
    'Sat', 'Sun');
  MONABBR: array[0..11] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');

function Pad(V: Int64; W: Integer): string;
begin
  Result := IntToStr(Abs(V));
  while Length(Result) < W do
    Result := '0' + Result;
  if V < 0 then
    Result := '-' + Result;
end;

function FormatTimetupleAndZone(const Dt: TDateTimeRec; const Zone: string):
  string;
begin
  Result := DAYABBR[DateWeekday(Dt.Date)] + ', ' + Pad(Dt.Date.Day, 2) + ' ' +
    MONABBR[Dt.Date.Month - 1] + ' ' + Pad(Dt.Date.Year, 4) + ' ' +
    Pad(Dt.Time.Hour, 2) + ':' + Pad(Dt.Time.Minute, 2) + ':' +
    Pad(Dt.Time.Second, 2) + ' ' + Zone;
end;

function UtcFromTimestamp(TimeVal: Double): TDateTimeRec;
var
  Secs, Days, Rem: Int64;
  Micro: Int64;
begin
  Micro := Round(TimeVal * 1000000);
  Secs := Micro div 1000000;
  Micro := Micro mod 1000000;
  if Micro < 0 then
  begin
    Inc(Micro, 1000000);
    Dec(Secs);
  end;
  Days := Secs div 86400;
  Rem := Secs mod 86400;
  if Rem < 0 then
  begin
    Inc(Rem, 86400);
    Dec(Days);
  end;
  Result := Default(TDateTimeRec);
  Result.Date := DateFromOrdinal(Days + 719163);
  Result.Time.Hour := Rem div 3600;
  Result.Time.Minute := (Rem mod 3600) div 60;
  Result.Time.Second := Rem mod 60;
  Result.Time.Microsecond := Micro;
  Result.HasTz := True;
end;

function FormatDatetime(const Dt: TDateTimeRec; UseGmt: Boolean): string;
var
  Zone: string;
  Off: Int64;
begin
  if UseGmt then
  begin
    if (not Dt.HasTz) or (Dt.OffsetSeconds <> 0) or
      (Dt.OffsetMicroseconds <> 0) then
      raise EPyValueError.Create('usegmt option requires a UTC datetime');
    Zone := 'GMT';
  end
  else if not Dt.HasTz then
    Zone := '-0000'
  else
  begin
    { strftime('%z') }
    Off := Dt.OffsetSeconds;
    if Off < 0 then
      Zone := '-'
    else
      Zone := '+';
    Off := Abs(Off);
    Zone := Zone + Pad(Off div 3600, 2) + Pad((Off mod 3600) div 60, 2);
    if Off mod 60 <> 0 then
      Zone := Zone + Pad(Off mod 60, 2);
    if Dt.OffsetMicroseconds <> 0 then
      Zone := Zone + '.' + Pad(Abs(Dt.OffsetMicroseconds), 6);
  end;
  Result := FormatTimetupleAndZone(Dt, Zone);
end;

function LocalOffsetSeconds(TimeVal: Double): Integer;
begin
  { the local zone of the RTL; UTC where it has none }
  Result := -GetLocalTimeOffset * 60;
  if TimeVal = 0 then ;
end;

function FormatDate(TimeVal: Double; LocalTime: Boolean; UseGmt: Boolean):
  string;
var
  Dt: TDateTimeRec;
  Off: Integer;
  Td: TTimedelta;
begin
  Dt := UtcFromTimestamp(TimeVal);
  if LocalTime then
  begin
    Off := LocalOffsetSeconds(TimeVal);
    Td.Days := 0;
    Td.Seconds := Off;
    Td.Microseconds := 0;
    if Off < 0 then
    begin
      Td.Days := -1;
      Td.Seconds := 86400 + Off;
    end;
    Dt := DateTimeAddTimedelta(Dt, Td);
    Dt.HasTz := True;
    Dt.OffsetSeconds := Off;
    UseGmt := False;
  end
  else if not UseGmt then
    Dt.HasTz := False;
  Result := FormatDatetime(Dt, UseGmt);
end;

function FormatDate(LocalTime: Boolean; UseGmt: Boolean): string;
begin
  Result := FormatDate((Now - 25569) * 86400 + GetLocalTimeOffset * 60,
    LocalTime, UseGmt);
end;

function MakeMsgid(const IdString: TOptStr; const Domain: TOptStr): string;
var
  TimeVal: Int64;
  Id, Dom: string;
  R: QWord;
begin
  TimeVal := Trunc(((Now - 25569) * 86400 + GetLocalTimeOffset * 60) * 100);
  R := (QWord(Random($7FFFFFFF)) shl 33) xor (QWord(Random($7FFFFFFF)) shl 2)
    xor QWord(Random(4));
  if not IdString.Has then
    Id := ''
  else
    Id := '.' + IdString.S;
  if not Domain.Has then
    Dom := GetFqdn
  else
    Dom := Domain.S;
  Result := '<' + IntToStr(TimeVal) + '.' + IntToStr(GetProcessID) + '.' +
    UIntToStr(R) + Id + '@' + Dom + '>';
end;

function ParsedateToDatetime(const Data: string): TDateTimeRec;
var
  D: TParsedDate;
begin
  if not ParseDateTzRaw(Data, D) then
    raise EPyValueError.Create('Invalid date value or format "' + Data + '"');
  try
    if not D.TzOffset.Has then
      Exit(DateTimeCreate(D.Year, D.Month, D.Day, D.Hour, D.Minute, D.Second,
        0));
    Result := DateTimeWithOffset(D.Year, D.Month, D.Day, D.Hour, D.Minute,
      D.Second, 0, D.TzOffset.V);
  except
    { datetime's ValueError }
    on E: EDateTimeError do
      raise EPyValueError.Create(E.Message);
  end;
end;

function Unquote(const S: string): string;
begin
  if CpLen(S) > 1 then
  begin
    if StartsWith(S, '"') and EndsWith(S, '"') then
      Exit(StringReplace(StringReplace(System.Copy(S, 2, Length(S) - 2),
        '\\', '\', [rfReplaceAll]), '\"', '"', [rfReplaceAll]));
    if StartsWith(S, '<') and EndsWith(S, '>') then
      Exit(System.Copy(S, 2, Length(S) - 2));
  end;
  Result := S;
end;

function DecodeRfc2231(const S: string): TRfc2231;
var
  Parts: TStringArray;
begin
  Parts := PySplitSep(S, '''', 2);
  if Length(Parts) <= 2 then
  begin
    Result.Charset := ONone;
    Result.Language := ONone;
    Result.Value := S;
    Exit;
  end;
  Result.Charset := OS(Parts[0]);
  Result.Language := OS(Parts[1]);
  Result.Value := Parts[2];
end;

{ urllib.parse.quote(s, safe='', encoding=...) }
function UrlQuote(const S, Encoding: string): string;
const
  Always = ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '-', '~'];
var
  B: RawByteString;
  I: Integer;
begin
  B := EncodeStr(S, Encoding, 'strict');
  Result := '';
  for I := 1 to Length(B) do
    if B[I] in Always then
      Result := Result + B[I]
    else
      Result := Result + '%' + IntToHex(Ord(B[I]), 2);
end;

{ urllib.parse.unquote(s, encoding=...) with errors='replace' }
function UrlUnquote(const S, Encoding: string): string;
var
  I: Integer;
  Buf: RawByteString;
  Res: string;
  Chars: TStringArray;

  procedure Flush;
  begin
    if Buf <> '' then
    begin
      Res := Res + DecodeBytes(Buf, Encoding, 'replace');
      Buf := '';
    end;
  end;

begin
  if Pos('%', S) = 0 then
    Exit(S);
  Res := '';
  Buf := '';
  { the bytes of the str are its UTF-8; each %XX is one byte }
  Chars := CpChars(S);
  I := 0;
  while I <= High(Chars) do
  begin
    if (Chars[I] = '%') and (I + 2 <= High(Chars)) and
      (Length(Chars[I + 1]) = 1) and IsHex(Chars[I + 1][1]) and
      (Length(Chars[I + 2]) = 1) and IsHex(Chars[I + 2][1]) then
    begin
      Buf := Buf + Chr(HexVal(Chars[I + 1][1]) * 16 + HexVal(Chars[I + 2][1]));
      Inc(I, 3);
    end
    else
    begin
      if Ord(Chars[I][1]) < $80 then
        Buf := Buf + Chars[I]
      else
      begin
        Flush;
        Res := Res + Chars[I];
      end;
      Inc(I);
    end;
  end;
  Flush;
  Result := Res;
end;

function EncodeRfc2231(const S: string; const Charset: TOptStr;
  const Language: TOptStr): string;
var
  Enc, Q, L: string;
begin
  if Charset.Has and (Charset.S <> '') then
    Enc := Charset.S
  else
    Enc := 'ascii';
  Q := UrlQuote(S, Enc);
  if (not Charset.Has) and (not Language.Has) then
    Exit(Q);
  if not Language.Has then
    L := ''
  else
    L := Language.S;
  if Charset.Has then
    Result := Charset.S + '''' + L + '''' + Q
  else
    Result := 'None''' + L + '''' + Q;
end;

function PV(const S: string): TParamValue;
begin
  Result.IsTuple := False;
  Result.Value := S;
  Result.Charset := ONone;
  Result.Language := ONone;
end;

type
  TContinuation = record
    Num: TOptInt;
    Value: string;
    Encoded: Boolean;
  end;
  TContinuations = array of TContinuation;

function ContLess(const A, B: TContinuation): Boolean;
begin
  { tuple comparison of (num, value, encoded); None < int raises in
    Python 3, so a mixed list is a TypeError }
  if A.Num.Has <> B.Num.Has then
    raise EPyTypeError.Create('''<'' not supported between instances of ' +
      '''int'' and ''NoneType''');
  if A.Num.Has and (A.Num.V <> B.Num.V) then
    Exit(A.Num.V < B.Num.V);
  if A.Value <> B.Value then
    Exit(A.Value < B.Value);
  Result := (not A.Encoded) and B.Encoded;
end;

procedure SortContinuations(var C: TContinuations);
var
  I, J: Integer;
  T: TContinuation;
begin
  { a stable insertion sort, as list.sort }
  for I := 1 to High(C) do
  begin
    T := C[I];
    J := I - 1;
    while (J >= 0) and ContLess(T, C[J]) do
    begin
      C[J + 1] := C[J];
      Dec(J);
    end;
    C[J + 1] := T;
  end;
end;

function IsWordChar(C: Char): Boolean; inline;
begin
  Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ rfc2231_continuation.match(name): ^(?P<name>\w+)\*((?P<num>[0-9]+)\*?)?$ }
function MatchContinuation(const Name: string; out BaseName: string;
  out Num: TOptInt): Boolean;
var
  I, J, L: Integer;
  S: string;
begin
  Result := False;
  Num.Has := False;
  Num.V := 0;
  S := Name;
  { $ also matches before a final newline }
  if EndsWith(S, #10) then
    S := System.Copy(S, 1, Length(S) - 1);
  L := Length(S);
  { \w+ is greedy and backtracks, but \* ends it }
  I := 1;
  while (I <= L) and IsWordChar(S[I]) do
    Inc(I);
  if (I = 1) or (I > L) or (S[I] <> '*') then
    Exit;
  BaseName := System.Copy(S, 1, I - 1);
  Inc(I);
  if I > L then
    Exit(True);
  J := I;
  while (J <= L) and (S[J] in ['0'..'9']) do
    Inc(J);
  if J = I then
    Exit(False);
  if (J <= L) and (S[J] = '*') then
    Inc(J);
  if J <= L then
    Exit(False);
  Num.Has := True;
  Num.V := StrToInt64(System.Copy(S, I, J - I - Ord(S[J - 1] = '*')));
  Result := True;
end;

function DecodeParams(const Params: TParams): TParams;
var
  NewParams: TParams;
  Names: TStringList;
  Conts: array of TContinuations;
  I, K, N: Integer;
  Name, Value, BaseName, S, Joined: string;
  Encoded, Extended: Boolean;
  Num: TOptInt;
  R: TRfc2231;

  procedure AddNew(const AName: string; const AValue: TParamValue);
  begin
    N := Length(NewParams);
    SetLength(NewParams, N + 1);
    NewParams[N].Name := AName;
    NewParams[N].Value := AValue;
  end;

begin
  SetLength(NewParams, 0);
  if Length(Params) = 0 then
    raise EPyIndexError.Create('list index out of range');
  AddNew(Params[0].Name, Params[0].Value);
  Names := TStringList.Create;
  try
    Names.CaseSensitive := True;
    for I := 1 to High(Params) do
    begin
      Name := Params[I].Name;
      Encoded := EndsWith(Name, '*');
      Value := Unquote(Params[I].Value.Value);
      if MatchContinuation(Name, BaseName, Num) then
      begin
        K := Names.IndexOf(BaseName);
        if K < 0 then
        begin
          K := Names.Add(BaseName);
          SetLength(Conts, K + 1);
        end;
        N := Length(Conts[K]);
        SetLength(Conts[K], N + 1);
        Conts[K][N].Num := Num;
        Conts[K][N].Value := Value;
        Conts[K][N].Encoded := Encoded;
      end
      else
        AddNew(Name, PV('"' + Quote(Value) + '"'));
    end;
    for K := 0 to Names.Count - 1 do
    begin
      Joined := '';
      Extended := False;
      SortContinuations(Conts[K]);
      for I := 0 to High(Conts[K]) do
      begin
        S := Conts[K][I].Value;
        if Conts[K][I].Encoded then
        begin
          S := UrlUnquote(S, 'latin-1');
          Extended := True;
        end;
        Joined := Joined + S;
      end;
      Value := Quote(Joined);
      if Extended then
      begin
        R := DecodeRfc2231(Value);
        N := Length(NewParams);
        SetLength(NewParams, N + 1);
        NewParams[N].Name := Names[K];
        NewParams[N].Value.IsTuple := True;
        NewParams[N].Value.Charset := R.Charset;
        NewParams[N].Value.Language := R.Language;
        NewParams[N].Value.Value := '"' + R.Value + '"';
      end
      else
        AddNew(Names[K], PV('"' + Value + '"'));
    end;
  finally
    Names.Free;
  end;
  Result := NewParams;
end;

function CollapseRfc2231Value(const Value: TParamValue; const Errors: string;
  const FallbackCharset: string): string;
var
  Charset: string;
  RawBytes: RawByteString;
begin
  if not Value.IsTuple then
    Exit(Unquote(Value.Value));
  if Value.Charset.Has then
    Charset := Value.Charset.S
  else
    Charset := FallbackCharset;
  RawBytes := RawUnicodeEscape(Value.Value);
  try
    Result := DecodeBytes(RawBytes, Charset, Errors);
  except
    on ECodecsLookupError do
      Result := Unquote(Value.Value);
  end;
end;

{ ==== header.py ==== }

var
  USASCII, UTF8: TCharset;

function IsUnknown8bit(C: TCharset): Boolean;
begin
  Result := (C <> nil) and (C.Str = UNKNOWN8BIT);
end;

{ charset in (None, 'us-ascii') }
function IsNoneOrAscii(C: TCharset): Boolean;
begin
  Result := (C = nil) or C.Equals('us-ascii');
end;

{ ecre: =\?(?P<charset>[^?]*?)\?(?P<encoding>[qQbB])\?(?P<encoded>.*?)\?=
  Returns the byte index of the match in S from From, or 0 }
function EcreSearch(const S: string; From: Integer; out MStart, MEnd: Integer;
  out Charset, Encoding, Encoded: string): Boolean;
var
  I, J, K, L: Integer;
begin
  Result := False;
  L := Length(S);
  I := From;
  while I <= L - 1 do
  begin
    if (S[I] = '=') and (S[I + 1] = '?') then
    begin
      { charset: the shortest run of non-? (and non-newline is not
        required: [^?] matches newlines) up to a ?, then [qQbB], ?, then
        the shortest .*? (no newline) up to ?= }
      J := I + 2;
      while (J <= L) and (S[J] <> '?') do
        Inc(J);
      { [^?]*? can only end at the first ? }
      if (J + 2 <= L) and (S[J + 1] in ['q', 'Q', 'b', 'B']) and
        (S[J + 2] = '?') then
      begin
        K := J + 3;
        while (K <= L - 1) and not ((S[K] = '?') and (S[K + 1] = '=')) do
        begin
          if S[K] = #10 then
            Break;
          Inc(K);
        end;
        if (K <= L - 1) and (S[K] = '?') and (S[K + 1] = '=') then
        begin
          MStart := I;
          MEnd := K + 2;
          Charset := System.Copy(S, I + 2, J - I - 2);
          Encoding := S[J + 1];
          Encoded := System.Copy(S, J + 3, K - J - 3);
          Exit(True);
        end;
      end;
    end;
    Inc(I);
  end;
end;

{ ecre.split(line): the text, then charset, encoding, encoded per match }
function EcreSplit(const Line: string): TStringArray;
var
  Pos0, MS, ME, K: Integer;
  Cs, En, Ed: string;

  procedure Add(const V: string);
  begin
    SetLength(Result, K + 1);
    Result[K] := V;
    Inc(K);
  end;

begin
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  Pos0 := 1;
  while EcreSearch(Line, Pos0, MS, ME, Cs, En, Ed) do
  begin
    Add(System.Copy(Line, Pos0, MS - Pos0));
    Add(Cs);
    Add(En);
    Add(Ed);
    Pos0 := ME;
  end;
  Add(System.Copy(Line, Pos0, MaxInt));
end;

type
  TWord = record
    S: string;
    Encoding, Charset: TOptStr;
  end;

function DecodeHeader(H: THeader): TDecodedParts;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, H.ChunkCount);
  for I := 0 to H.ChunkCount - 1 do
  begin
    Result[I].Data := CharsetEncode(H.Chunk(I).S, H.Chunk(I).Charset.Str);
    Result[I].IsBytes := True;
    Result[I].Charset := OS(H.Chunk(I).Charset.Str);
  end;
end;

function DecodeHeader(const Header: string): TDecodedParts;
var
  MS, ME, K, N, I, P: Integer;
  Cs, En, Ed, Unencoded, Enc: string;
  Lines, Parts: TStringArray;
  Words: array of TWord;
  Drop: array of Boolean;
  First: Boolean;
  Kept: array of TWord;
  Decoded: TDecodedParts;
  Word: RawByteString;
  LastWord: RawByteString;
  HasLast: Boolean;
  LastCharset: TOptStr;
  PadErr: Integer;

  procedure AddWord(const S: string; const E, C: TOptStr);
  begin
    N := Length(Words);
    SetLength(Words, N + 1);
    Words[N].S := S;
    Words[N].Encoding := E;
    Words[N].Charset := C;
  end;

  procedure AddDecoded(const D: RawByteString; IsBytes: Boolean;
    const C: TOptStr);
  begin
    N := Length(Decoded);
    SetLength(Decoded, N + 1);
    Decoded[N].Data := D;
    Decoded[N].IsBytes := IsBytes;
    Decoded[N].Charset := C;
  end;

begin
  Result := nil;
  if not EcreSearch(Header, 1, MS, ME, Cs, En, Ed) then
  begin
    SetLength(Result, 1);
    Result[0].Data := Header;
    Result[0].IsBytes := False;
    Result[0].Charset := ONone;
    Exit;
  end;
  SetLength(Words, 0);
  Lines := PySplitLines(Header);
  for I := 0 to High(Lines) do
  begin
    Parts := EcreSplit(Lines[I]);
    First := True;
    P := 0;
    while P <= High(Parts) do
    begin
      Unencoded := Parts[P];
      Inc(P);
      if First then
      begin
        Unencoded := PyLStrip(Unencoded);
        First := False;
      end;
      if Unencoded <> '' then
        AddWord(Unencoded, ONone, ONone);
      if P <= High(Parts) then
      begin
        Cs := PyLower(Parts[P]);
        Enc := PyLower(Parts[P + 1]);
        Ed := Parts[P + 2];
        Inc(P, 3);
        AddWord(Ed, OS(Enc), OS(Cs));
      end;
    end;
  end;
  { w[1] is the encoding, words[n - 2][1] too, and words[n - 1][0] the
    text between them }
  SetLength(Drop, Length(Words));
  for K := 0 to High(Words) do
    Drop[K] := False;
  for K := 0 to High(Words) do
    if (K > 1) and Words[K].Encoding.Has and (Words[K].Encoding.S <> '') and
      Words[K - 2].Encoding.Has and (Words[K - 2].Encoding.S <> '') and
      PyIsSpace(Words[K - 1].S) then
      Drop[K - 1] := True;
  SetLength(Kept, 0);
  for K := 0 to High(Words) do
    if not Drop[K] then
    begin
      N := Length(Kept);
      SetLength(Kept, N + 1);
      Kept[N] := Words[K];
    end;
  SetLength(Decoded, 0);
  for K := 0 to High(Kept) do
  begin
    if not Kept[K].Encoding.Has then
      AddDecoded(Kept[K].S, False, Kept[K].Charset)
    else if Kept[K].Encoding.S = 'q' then
      AddDecoded(QuoprimimeHeaderDecode(Kept[K].S), False, Kept[K].Charset)
    else if Kept[K].Encoding.S = 'b' then
    begin
      Ed := Kept[K].S;
      PadErr := CpLen(Ed) mod 4;
      if PadErr <> 0 then
        Ed := Ed + System.Copy('===', 1, 4 - PadErr);
      try
        Word := Base64mimeDecode(Ed);
      except
        on EBinasciiError do
          raise EHeaderParseError.Create('Base64 decoding error');
      end;
      AddDecoded(Word, True, Kept[K].Charset);
    end
    else
      raise EPyAssertionError.Create('Unexpected encoding: ' +
        Kept[K].Encoding.S);
  end;
  Result := nil;
  SetLength(Result, 0);
  HasLast := False;
  LastWord := '';
  LastCharset := ONone;
  for K := 0 to High(Decoded) do
  begin
    if Decoded[K].IsBytes then
      Word := Decoded[K].Data
    else
      Word := RawUnicodeEscape(Decoded[K].Data);
    if not HasLast then
    begin
      LastWord := Word;
      LastCharset := Decoded[K].Charset;
      HasLast := True;
    end
    else if not OptEq(Decoded[K].Charset, LastCharset) then
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Data := LastWord;
      Result[N].IsBytes := True;
      Result[N].Charset := LastCharset;
      LastWord := Word;
      LastCharset := Decoded[K].Charset;
    end
    else if not LastCharset.Has then
      LastWord := LastWord + ' ' + Word
    else
      LastWord := LastWord + Word;
  end;
  N := Length(Result);
  SetLength(Result, N + 1);
  Result[N].Data := LastWord;
  Result[N].IsBytes := True;
  Result[N].Charset := LastCharset;
end;

function MakeHeader(const DecodedSeq: TDecodedParts; MaxLineLen: Integer;
  const HeaderName: string; const ContinuationWs: string): THeader;
var
  I: Integer;
  Cs: string;
begin
  Result := THeader.Create(ONone, '', MaxLineLen, HeaderName,
    ContinuationWs);
  try
    for I := 0 to High(DecodedSeq) do
    begin
      if DecodedSeq[I].Charset.Has then
        Cs := DecodedSeq[I].Charset.S
      else
        Cs := '';
      if DecodedSeq[I].IsBytes then
        Result.AppendBytes(DecodedSeq[I].Data, Cs)
      else
        Result.Append(DecodedSeq[I].Data, Cs);
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ _Accumulator }

type
  TFwsPart = record
    Fws, Part: string;
  end;
  TFwsParts = array of TFwsPart;

  TAccumulator = class
  public
    Items: TFwsParts;
    InitialSize: Integer;
    constructor Create(AInitialSize: Integer = 0);
    procedure Push(const Fws, S: string);
    function PopFrom(I: Integer = 0): TFwsParts;
    function Pop: TFwsPart;
    function Len: Integer;
    function Str: string;
    procedure Reset; overload;
    procedure Reset(const StartVal: TFwsParts); overload;
    function IsOnlyWs: Boolean;
    function PartCount: Integer;
  end;

constructor TAccumulator.Create(AInitialSize: Integer);
begin
  inherited Create;
  InitialSize := AInitialSize;
  SetLength(Items, 0);
end;

procedure TAccumulator.Push(const Fws, S: string);
var
  N: Integer;
begin
  N := Length(Items);
  SetLength(Items, N + 1);
  Items[N].Fws := Fws;
  Items[N].Part := S;
end;

function TAccumulator.PopFrom(I: Integer): TFwsParts;
begin
  Result := System.Copy(Items, I, MaxInt);
  SetLength(Items, I);
end;

function TAccumulator.Pop: TFwsPart;
begin
  if PartCount = 0 then
  begin
    Result.Fws := '';
    Result.Part := '';
    Exit;
  end;
  Result := Items[High(Items)];
  SetLength(Items, Length(Items) - 1);
end;

function TAccumulator.Len: Integer;
var
  I: Integer;
begin
  Result := InitialSize;
  for I := 0 to High(Items) do
    Inc(Result, CpLen(Items[I].Fws) + CpLen(Items[I].Part));
end;

function TAccumulator.Str: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
    Result := Result + Items[I].Fws + Items[I].Part;
end;

procedure TAccumulator.Reset;
begin
  SetLength(Items, 0);
  InitialSize := 0;
end;

procedure TAccumulator.Reset(const StartVal: TFwsParts);
begin
  Items := System.Copy(StartVal);
  InitialSize := 0;
end;

function TAccumulator.IsOnlyWs: Boolean;
begin
  Result := (InitialSize = 0) and ((Length(Items) = 0) or PyIsSpace(Str));
end;

function TAccumulator.PartCount: Integer;
begin
  Result := Length(Items);
end;

{ _ValueFormatter }

type
  TValueFormatter = class
  public
    MaxLen: Integer;
    ContinuationWs: string;
    ContinuationWsLen: Integer;
    SplitChars: string;
    Lines: TStringList;
    CurrentLine: TAccumulator;
    constructor Create(HeaderLen, AMaxLen: Integer;
      const AContinuationWs, ASplitChars: string);
    destructor Destroy; override;
    function StrSep(const LineSep: string): string;
    procedure NewLine;
    procedure AddTransition;
    procedure Feed(const Fws, S: string; Charset: TCharset);
    function MaxLengths: TMaxLengths;
    procedure AsciiSplit(const Fws, S, ASplitChars: string);
    procedure AppendChunk(const Fws, S: string);
  end;

constructor TValueFormatter.Create(HeaderLen, AMaxLen: Integer;
  const AContinuationWs, ASplitChars: string);
begin
  inherited Create;
  MaxLen := AMaxLen;
  ContinuationWs := AContinuationWs;
  ContinuationWsLen := CpLen(AContinuationWs);
  SplitChars := ASplitChars;
  Lines := TStringList.Create;
  CurrentLine := TAccumulator.Create(HeaderLen);
end;

destructor TValueFormatter.Destroy;
begin
  CurrentLine.Free;
  Lines.Free;
  inherited Destroy;
end;

function TValueFormatter.StrSep(const LineSep: string): string;
begin
  NewLine;
  Result := JoinList(LineSep, Lines);
end;

procedure TValueFormatter.NewLine;
var
  EndOfLine: TFwsPart;
begin
  EndOfLine := CurrentLine.Pop;
  if not ((EndOfLine.Fws = ' ') and (EndOfLine.Part = '')) then
    CurrentLine.Push(EndOfLine.Fws, EndOfLine.Part);
  if CurrentLine.Len > 0 then
  begin
    if CurrentLine.IsOnlyWs and (Lines.Count > 0) then
      Lines[Lines.Count - 1] := Lines[Lines.Count - 1] + CurrentLine.Str
    else
      Lines.Add(CurrentLine.Str);
  end;
  CurrentLine.Reset;
end;

procedure TValueFormatter.AddTransition;
begin
  CurrentLine.Push(' ', '');
end;

function TValueFormatter.MaxLengths: TMaxLengths;
begin
  Result.First := MaxLen - CurrentLine.Len;
  Result.Rest := MaxLen - ContinuationWsLen;
  Result.Started := False;
end;

procedure TValueFormatter.Feed(const Fws, S: string; Charset: TCharset);
var
  EncodedLines: TStringArray;
  M: TMaxLengths;
  FirstLine, LastLine: string;
  I: Integer;
begin
  if Charset.HeaderEncoding = ENC_NONE then
  begin
    AsciiSplit(Fws, S, SplitChars);
    Exit;
  end;
  M := MaxLengths;
  EncodedLines := Charset.HeaderEncodeLines(S, M);
  if Length(EncodedLines) = 0 then
    Exit;
  FirstLine := EncodedLines[0];
  EncodedLines := System.Copy(EncodedLines, 1, MaxInt);
  { #0 stands for None }
  if FirstLine <> #0 then
    AppendChunk(Fws, FirstLine);
  if Length(EncodedLines) = 0 then
    Exit;
  LastLine := EncodedLines[High(EncodedLines)];
  SetLength(EncodedLines, Length(EncodedLines) - 1);
  NewLine;
  CurrentLine.Push(ContinuationWs, LastLine);
  for I := 0 to High(EncodedLines) do
    Lines.Add(ContinuationWs + EncodedLines[I]);
end;

{ re.split('([ \t]+)', s) }
function SplitFws(const S: string): TStringArray;
var
  I, Start, K: Integer;
begin
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  I := 1;
  Start := 1;
  while I <= Length(S) do
  begin
    if S[I] in [' ', #9] then
    begin
      SetLength(Result, K + 2);
      Result[K] := System.Copy(S, Start, I - Start);
      Start := I;
      while (I <= Length(S)) and (S[I] in [' ', #9]) do
        Inc(I);
      Result[K + 1] := System.Copy(S, Start, I - Start);
      Inc(K, 2);
      Start := I;
    end
    else
      Inc(I);
  end;
  SetLength(Result, K + 1);
  Result[K] := System.Copy(S, Start, MaxInt);
end;

procedure TValueFormatter.AsciiSplit(const Fws, S, ASplitChars: string);
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := SplitFws(Fws + S);
  if Parts[0] <> '' then
    Insert('', Parts, 0)
  else
    Parts := System.Copy(Parts, 1, MaxInt);
  I := 0;
  while I + 1 <= High(Parts) do
  begin
    AppendChunk(Parts[I], Parts[I + 1]);
    Inc(I, 2);
  end;
end;

procedure TValueFormatter.AppendChunk(const Fws, S: string);
var
  Chars: TStringArray;
  Ch, F, PrevPart: string;
  I, C: Integer;
  Found: Boolean;
  P: TFwsPart;
  Remainder: TFwsParts;
begin
  CurrentLine.Push(Fws, S);
  if CurrentLine.Len > MaxLen then
  begin
    Found := False;
    I := 0;
    Chars := CpChars(SplitChars);
    for C := 0 to High(Chars) do
    begin
      Ch := Chars[C];
      I := CurrentLine.PartCount - 1;
      while I >= 1 do
      begin
        if PyIsSpace(Ch) then
        begin
          F := CurrentLine.Items[I].Fws;
          if (F <> '') and (CpFirst(F) = Ch) then
            Break;
        end;
        PrevPart := CurrentLine.Items[I - 1].Part;
        if (PrevPart <> '') and (CpLast(PrevPart) = Ch) then
          Break;
        Dec(I);
      end;
      if I >= 1 then
      begin
        Found := True;
        Break;
      end;
    end;
    if not Found then
    begin
      P := CurrentLine.Pop;
      if CurrentLine.InitialSize > 0 then
      begin
        NewLine;
        if P.Fws = '' then
          P.Fws := ' ';
      end;
      CurrentLine.Push(P.Fws, P.Part);
      Exit;
    end;
    Remainder := CurrentLine.PopFrom(I);
    Lines.Add(CurrentLine.Str);
    CurrentLine.Reset(Remainder);
  end;
end;

{ THeader }

constructor THeader.Create(const S: TOptStr; const Charset: string;
  MaxLineLen: Integer; const HeaderName: string;
  const ContinuationWs: string; const Errors: string);
begin
  inherited Create;
  FCharsets := TObjectList.Create(True);
  if Charset = '' then
    FCharset := OwnCharset(USASCII.Copy)
  else
    FCharset := OwnCharset(TCharset.Create(Charset));
  FContinuationWs := ContinuationWs;
  SetLength(FChunks, 0);
  if S.Has then
    Append(S.S, FCharset, Errors);
  if MaxLineLen < 0 then
    MaxLineLen := 78;
  FMaxLineLen := MaxLineLen;
  if HeaderName = '' then
    FHeaderLen := 0
  else
    FHeaderLen := CpLen(HeaderName) + 2;
end;

constructor THeader.Create;
begin
  Create(ONone, '', -1, '', ' ', 'strict');
end;

destructor THeader.Destroy;
begin
  FCharsets.Free;
  inherited Destroy;
end;

function THeader.OwnCharset(C: TCharset): TCharset;
begin
  FCharsets.Add(C);
  Result := C;
end;

function THeader.NonCText(const S: string): Boolean;
begin
  Result := PyIsSpace(S) or (S = '(') or (S = ')') or (S = '\');
end;

function THeader.ChunkCount: Integer;
begin
  Normalize;
  Result := Length(FChunks);
end;

function THeader.Chunk(I: Integer): THeaderChunk;
begin
  Result := FChunks[I];
end;

function THeader.Str: string;
var
  I: Integer;
  S, Uchunks: string;
  NextCs, LastCs: TCharset;
  HasSpace, LastSpace, Any: Boolean;
  NextNone: Boolean;
begin
  Normalize;
  Uchunks := '';
  Any := False;
  LastCs := nil;
  LastSpace := False;
  for I := 0 to High(FChunks) do
  begin
    S := FChunks[I].S;
    NextCs := FChunks[I].Charset;
    NextNone := False;
    if IsUnknown8bit(NextCs) then
      S := DecodeBytes(EncodeStr(S, 'ascii', 'surrogateescape'), 'ascii',
        'replace');
    if Any then
    begin
      HasSpace := (S <> '') and NonCText(CpFirst(S));
      if not IsNoneOrAscii(LastCs) then
      begin
        if IsNoneOrAscii(NextCs) and not HasSpace then
        begin
          Uchunks := Uchunks + ' ';
          NextNone := True;
        end;
      end
      else if (not IsNoneOrAscii(NextCs)) and not LastSpace then
        Uchunks := Uchunks + ' ';
    end;
    LastSpace := (S <> '') and NonCText(CpLast(S));
    if NextNone then
      LastCs := nil
    else
      LastCs := NextCs;
    Uchunks := Uchunks + S;
    Any := True;
  end;
  Result := Uchunks;
end;

function THeader.Equals(const Other: string): Boolean;
begin
  Result := Other = Str;
end;

procedure THeader.Append(const S: string; const Charset: string;
  const Errors: string);
begin
  if Charset = '' then
    Append(S, FCharset, Errors)
  else
    Append(S, OwnCharset(TCharset.Create(Charset)), Errors);
end;

procedure THeader.Append(const S: string; Charset: TCharset;
  const Errors: string);
var
  OutputCharset: string;
  N: Integer;
begin
  if Charset = nil then
    Charset := FCharset;
  if Charset.OutputCodec.Has and (Charset.OutputCodec.S <> '') then
    OutputCharset := Charset.OutputCodec.S
  else
    OutputCharset := 'us-ascii';
  if OutputCharset <> UNKNOWN8BIT then
  begin
    try
      EncodeStr(S, OutputCharset, Errors);
    except
      on ECodecsUnicodeEncodeError do
      begin
        if OutputCharset <> 'us-ascii' then
          raise;
        Charset := OwnCharset(UTF8.Copy);
      end;
    end;
  end;
  if FCharsets.IndexOf(Charset) < 0 then
    Charset := OwnCharset(Charset.Copy);
  N := Length(FChunks);
  SetLength(FChunks, N + 1);
  FChunks[N].S := S;
  FChunks[N].Charset := Charset;
end;

procedure THeader.AppendBytes(const S: RawByteString; const Charset: string;
  const Errors: string);
begin
  if Charset = '' then
    AppendBytes(S, FCharset, Errors)
  else
    AppendBytes(S, OwnCharset(TCharset.Create(Charset)), Errors);
end;

procedure THeader.AppendBytes(const S: RawByteString; Charset: TCharset;
  const Errors: string);
var
  InputCharset, Text: string;
begin
  if Charset = nil then
    Charset := FCharset;
  if Charset.InputCodec.Has and (Charset.InputCodec.S <> '') then
    InputCharset := Charset.InputCodec.S
  else
    InputCharset := 'us-ascii';
  if InputCharset = UNKNOWN8BIT then
    Text := DecodeBytes(S, 'us-ascii', 'surrogateescape')
  else
    Text := DecodeBytes(S, InputCharset, Errors);
  Append(Text, Charset, Errors);
end;

function THeader.Encode(const SplitChars: string; MaxLineLen: Integer;
  const LineSep: string): string;
var
  Formatter: TValueFormatter;
  I, K: Integer;
  S, SLine, Fws: string;
  Charset, LastCs: TCharset;
  HasSpace, LastSpace, Started: Boolean;
  Lines: TStringArray;
begin
  Normalize;
  if MaxLineLen < 0 then
    MaxLineLen := FMaxLineLen;
  if MaxLineLen = 0 then
    MaxLineLen := 1000000;
  Formatter := TValueFormatter.Create(FHeaderLen, MaxLineLen,
    FContinuationWs, SplitChars);
  try
    LastCs := nil;
    Started := False;
    LastSpace := False;
    for I := 0 to High(FChunks) do
    begin
      S := FChunks[I].S;
      Charset := FChunks[I].Charset;
      if Started then
      begin
        HasSpace := (S <> '') and NonCText(CpFirst(S));
        if not IsNoneOrAscii(LastCs) then
        begin
          if (not HasSpace) or not IsNoneOrAscii(Charset) then
            Formatter.AddTransition;
        end
        else if (not IsNoneOrAscii(Charset)) and not LastSpace then
          Formatter.AddTransition;
      end;
      LastSpace := (S <> '') and NonCText(CpLast(S));
      LastCs := Charset;
      Started := True;
      Lines := PySplitLines(S);
      if Length(Lines) > 0 then
        Formatter.Feed('', Lines[0], Charset)
      else
        Formatter.Feed('', '', Charset);
      for K := 1 to High(Lines) do
      begin
        Formatter.NewLine;
        if Charset.HeaderEncoding <> ENC_NONE then
          Formatter.Feed(FContinuationWs, ' ' + PyLStrip(Lines[K]), Charset)
        else
        begin
          SLine := PyLStrip(Lines[K]);
          Fws := System.Copy(Lines[K], 1, Length(Lines[K]) - Length(SLine));
          Formatter.Feed(Fws, SLine, Charset);
        end;
      end;
      if Length(Lines) > 1 then
        Formatter.NewLine;
    end;
    if Length(FChunks) > 0 then
      Formatter.AddTransition;
    Result := Formatter.StrSep(LineSep);
  finally
    Formatter.Free;
  end;
  { _embedded_header: \n[^ \t]+: }
  if ReSearch('\n[^ \t]+:', Result) <> nil then
    raise EHeaderParseError.Create('header value appears to contain an ' +
      'embedded header: ' + PythonReprStr(Result));
end;

procedure THeader.Normalize;
var
  Chunks: array of THeaderChunk;
  LastCharset: TCharset;
  LastChunk: TStringList;
  I, N: Integer;
  Same: Boolean;
begin
  SetLength(Chunks, 0);
  LastCharset := nil;
  LastChunk := TStringList.Create;
  try
    for I := 0 to High(FChunks) do
    begin
      if LastCharset = nil then
        Same := False
      else
        Same := LastCharset.Equals(FChunks[I].Charset.Str);
      if Same then
        LastChunk.Add(FChunks[I].S)
      else
      begin
        if LastCharset <> nil then
        begin
          N := Length(Chunks);
          SetLength(Chunks, N + 1);
          Chunks[N].S := JoinList(' ', LastChunk);
          Chunks[N].Charset := LastCharset;
        end;
        LastChunk.Clear;
        LastChunk.Add(FChunks[I].S);
        LastCharset := FChunks[I].Charset;
      end;
    end;
    if LastChunk.Count > 0 then
    begin
      N := Length(Chunks);
      SetLength(Chunks, N + 1);
      Chunks[N].S := JoinList(' ', LastChunk);
      Chunks[N].Charset := LastCharset;
    end;
  finally
    LastChunk.Free;
  end;
  FChunks := Chunks;
end;

initialization
  InitCharsets;
  InitQuopri;
  USASCII := TCharset.Create('us-ascii');
  UTF8 := TCharset.Create('utf-8');

finalization
  USASCII.Free;
  UTF8.Free;
  ALIASES.Free;
  CODEC_MAP.Free;
  CODEC_NONE.Free;
end.
