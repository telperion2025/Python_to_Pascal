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

type
  TOptStrArray = array of TOptStr;

function OS(const S: string): TOptStr;
function ONone: TOptStr;
{ str() of a str or None }
function OptStrText(const A: TOptStr): string;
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
    { body_encode(bytes) }
    function BodyEncodeBytes(const B: RawByteString): string;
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
  { an object that a Message keeps as a header value: a Header, or a
    headerregistry header; Str is str(value) }
  TValueObject = class
  public
    function Str: string; virtual; abstract;
    { the cte attribute of a ContentTransferEncodingHeader; None for the
      others }
    function Cte: TOptStr; virtual;
  end;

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

  THeader = class(TValueObject)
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
    function Str: string; override;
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

{ ==== header values (message.py keeps (name, value) pairs) ==== }

type
  IHeaderValue = interface
    ['{7D5C2B0E-3E61-4B8C-9C2B-6E1A1F0E5A11}']
    function Obj: TValueObject;
  end;

  { the owner of a value object; values are shared by reference count,
    as Python shares them }
  TValueHolder = class(TInterfacedObject, IHeaderValue)
  private
    FObj: TValueObject;
  public
    constructor Create(AObj: TValueObject);
    destructor Destroy; override;
    function Obj: TValueObject;
  end;

  { a header value: None, a str, or an object (V) }
  TFieldValue = record
    IsNone: Boolean;
    S: string;
    V: IHeaderValue;
  end;
  TFieldValues = array of TFieldValue;

  TField = record
    Name: string;
    Value: TFieldValue;
  end;
  TFields = array of TField;

function FVNone: TFieldValue;
function FVStr(const S: string): TFieldValue;
{ the value takes ownership of Obj }
function FVObj(Obj: TValueObject): TFieldValue;
{ str(value) }
function FVText(const V: TFieldValue): string;
function FVIsStr(const V: TFieldValue): Boolean;
{ value == S, as str.__eq__ and Header.__eq__ compare }
function FVEquals(const V: TFieldValue; const S: string): Boolean;
function MakeField(const Name: string; const Value: TFieldValue): TField;

{ ==== _policybase.py ==== }

type
  TMessage = class;
  TMessageClass = class of TMessage;

  TPolicy = class
  private
    FSetNames: TStringArray;
    procedure NoteSet(const Name: string);
  protected
    function HasAttr(const Name: string): Boolean; virtual;
    procedure SetAttr(const Name, Value: string); virtual;
    function AttrRepr(const Name: string): string; virtual;
    { the value of an attribute as SetAttr takes it }
    function AttrValue(const Name: string): string; virtual;
    procedure CopyFrom(Src: TPolicy); virtual;
  public
    RaiseOnDefect: Boolean;
    Linesep: string;
    CteType: string;
    { None when Has is False }
    MaxLineLength: TOptInt;
    MangleFrom: Boolean;
    { nil is None }
    MessageFactory: TMessageClass;
    VerifyGeneratedHeaders: Boolean;
    constructor Create; virtual;
    { Policy(**kw): Kw holds name, value pairs, with the value as Python
      writes it for a bool, an int or None (True, 78, None) and the str
      itself for a str }
    constructor CreateKw(const Kw: array of string);
    class function PyClassName: string; virtual;
    function Repr: string;
    { clone(**kw); the caller owns the new policy }
    function Clone: TPolicy; overload;
    function Clone(const Kw: array of string): TPolicy; overload;
    procedure SetMessageFactory(AFactory: TMessageClass);
    { self + other; the caller owns the new policy }
    function Add(Other: TPolicy): TPolicy;
    { handle_defect takes ownership of Defect }
    procedure HandleDefect(Obj: TMessage; Defect: EMessageDefect);
    procedure RegisterDefect(Obj: TMessage; Defect: EMessageDefect); virtual;
    { 0 is None }
    function HeaderMaxCount(const Name: string): Integer; virtual;
    function HeaderSourceParse(const SourceLines: TStringArray): TField;
      virtual; abstract;
    function HeaderStoreParse(const Name: string;
      const Value: TFieldValue): TField; virtual; abstract;
    function HeaderFetchParse(const Name: string;
      const Value: TFieldValue): TFieldValue; virtual; abstract;
    function Fold(const Name: string; const Value: TFieldValue): string;
      virtual; abstract;
    function FoldBinary(const Name: string;
      const Value: TFieldValue): RawByteString; virtual; abstract;
  end;
  TPolicyClass = class of TPolicy;

  TCompat32 = class(TPolicy)
  private
    function SanitizeHeader(const Name: string;
      const Value: TFieldValue): TFieldValue;
    function FoldValue(const Name: string; const Value: TFieldValue;
      Sanitize: Boolean): string;
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function HeaderSourceParse(const SourceLines: TStringArray): TField;
      override;
    function HeaderStoreParse(const Name: string;
      const Value: TFieldValue): TField; override;
    function HeaderFetchParse(const Name: string;
      const Value: TFieldValue): TFieldValue; override;
    function Fold(const Name: string; const Value: TFieldValue): string;
      override;
    function FoldBinary(const Name: string;
      const Value: TFieldValue): RawByteString; override;
  end;

var
  compat32: TCompat32;

{ ==== message.py ==== }

type
  TOptParam = record
    Has: Boolean;
    V: TParamValue;
  end;

  { a keyword argument of add_header: a None, str or tuple value }
  THeaderParam = record
    Name: string;
    Value: TOptParam;
  end;

  TPayloadKind = (pkNone, pkStr, pkList);
  TMessageArray = array of TMessage;

  TMessage = class
  private
    FPayloadKind: TPayloadKind;
    FPayload: string;
    FParts: TObjectList;
    FCharset: TCharset;
    FUnixFrom: TOptStr;
    FDefaultType: string;
    function GetParamsPreserve(const Header: string;
      out Params: TParams): Boolean;
    procedure CollectWalk(var A: TMessageArray);
  protected
    FHeaders: TFields;
    procedure CopyInto(Dest: TMessage); virtual;
  public
    { a message does not own its policy }
    Policy: TPolicy;
    Preamble, Epilogue: TOptStr;
    Defects: TDefectList;
    { APolicy nil is compat32 }
    constructor Create(APolicy: TPolicy = nil); virtual;
    destructor Destroy; override;
    class function PyClassName: string; virtual;
    { copy.deepcopy(msg); header values are shared }
    function DeepCopy: TMessage;
    function Str: string; virtual;
    { MaxHeaderLen -1 is None; APolicy nil is None }
    function AsString(UnixFrom: Boolean = False; MaxHeaderLen: Integer = 0;
      APolicy: TPolicy = nil): string; virtual;
    function AsBytes(UnixFrom: Boolean = False;
      APolicy: TPolicy = nil): RawByteString; virtual;
    function IsMultipart: Boolean;
    procedure SetUnixFrom(const UnixFrom: TOptStr);
    function GetUnixFrom: TOptStr;
    { attach takes ownership of Payload }
    procedure Attach(Payload: TMessage);
    function PayloadKind: TPayloadKind;
    { get_payload() of a payload that is not a list: a str or None }
    function GetPayload: TOptStr;
    { get_payload(i) }
    function GetPayloadItem(I: Integer): TMessage;
    function PartCount: Integer;
    { get_payload(decode=True): bytes, or None }
    function GetPayloadDecoded: TOptStr;
    { the _payload attribute }
    function RawPayload: TOptStr;
    procedure SetRawPayload(const P: TOptStr);
    procedure SetPartsPayload;
    { set_payload(str or None, charset); Charset '' is None }
    procedure SetPayload(const Payload: TOptStr;
      const Charset: string = ''); overload;
    procedure SetPayload(const Payload: TOptStr; Charset: TCharset); overload;
    procedure SetPayloadBytes(const Payload: RawByteString;
      const Charset: string = ''); overload;
    procedure SetPayloadBytes(const Payload: RawByteString;
      Charset: TCharset); overload;
    { set_charset takes ownership of Charset; nil is None }
    procedure SetCharset(Charset: TCharset); overload;
    procedure SetCharset(const Charset: string); overload;
    function GetCharset: TCharset;
    function Len: Integer;
    function GetItem(const Name: string): TFieldValue;
    procedure SetItem(const Name: string; const Value: TFieldValue); overload;
    procedure SetItem(const Name, Value: string); overload;
    procedure DelItem(const Name: string);
    function Contains(const Name: string): Boolean;
    function Keys: TStringArray;
    function Values: TFieldValues;
    function Items: TFields;
    function Get(const Name: string): TFieldValue; overload;
    function Get(const Name: string;
      const FailObj: TFieldValue): TFieldValue; overload;
    procedure SetRaw(const Name: string; const Value: TFieldValue);
    function RawItems: TFields;
    { get_all; False for failobj }
    function GetAll(const Name: string; out AValues: TFieldValues): Boolean;
    procedure AddHeader(const Name: string; const Value: TOptStr;
      const Params: array of THeaderParam); overload;
    procedure AddHeader(const Name, Value: string); overload;
    procedure ReplaceHeader(const Name: string;
      const Value: TFieldValue); overload;
    procedure ReplaceHeader(const Name, Value: string); overload;
    function GetContentType: string;
    function GetContentMaintype: string;
    function GetContentSubtype: string;
    function GetDefaultType: string;
    procedure SetDefaultType(const CType: string);
    { get_params; False for failobj }
    function GetParams(out Params: TParams;
      const Header: string = 'content-type'; Unquote: Boolean = True):
      Boolean;
    { get_param; Has False for failobj }
    function GetParam(const Param: string;
      const Header: string = 'content-type';
      Unquote: Boolean = True): TOptParam;
    { set_param; a tuple Value, or a str Value with a Charset, is an RFC
      2231 value }
    procedure SetParam(const Param: string; const Value: TParamValue;
      const Header: string = 'Content-Type'; Requote: Boolean = True;
      const Charset: string = ''; const Language: string = '';
      Replace: Boolean = False); overload;
    procedure SetParam(const Param, Value: string;
      const Header: string = 'Content-Type'; Requote: Boolean = True;
      const Charset: string = ''; const Language: string = '';
      Replace: Boolean = False); overload;
    procedure DelParam(const Param: string;
      const Header: string = 'content-type'; Requote: Boolean = True);
    procedure SetType(const AType: string;
      const Header: string = 'Content-Type'; Requote: Boolean = True);
    function GetFilename: TOptStr; overload;
    function GetFilename(const FailObj: TOptStr): TOptStr; overload;
    function GetBoundary: TOptStr; overload;
    function GetBoundary(const FailObj: TOptStr): TOptStr; overload;
    procedure SetBoundary(const Boundary: string);
    function GetContentCharset: TOptStr; overload;
    function GetContentCharset(const FailObj: TOptStr): TOptStr; overload;
    function GetCharsets: TOptStrArray; overload;
    function GetCharsets(const FailObj: TOptStr): TOptStrArray; overload;
    function GetContentDisposition: TOptStr;
    { iterators.walk; the messages are borrowed }
    function Walk: TMessageArray;
  end;

function HP(const Name, Value: string): THeaderParam;
function HPNone(const Name: string): THeaderParam;
function HPTuple(const Name: string; const Charset, Language: TOptStr;
  const Value: string): THeaderParam;
function ParamTuple(const Charset, Language: TOptStr;
  const Value: string): TParamValue;

{ ==== feedparser.py ==== }

type
  { an eof matcher of BufferedSubFile: NLCRE.match, or the boundaryre.match
    of a multipart }
  TEofMatcher = record
    IsBoundary: Boolean;
    Separator: string;
  end;

  TBufferedSubFile = class
  private
    FPartial: string;
    FLines: TStringList;
    FHead: Integer;
    FEofStack: array of TEofMatcher;
    FClosed: Boolean;
    function Matches(const M: TEofMatcher; const Line: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure PushEofMatcher(const Pred: TEofMatcher);
    function PopEofMatcher: TEofMatcher;
    procedure Close;
    { '' at the end; the parse runs after close, so NeedMoreData is never
      returned }
    function ReadLine: string;
    procedure UnreadLine(const Line: string);
    procedure Push(const Data: string);
    procedure PushLines(const Lines: TStringArray);
  end;

  TFeedParser = class
  private
    FFactory: TMessageClass;
    FInput: TBufferedSubFile;
    FMsgStack: TMessageArray;
    FCur, FLast: TMessage;
    FHeadersOnly: Boolean;
    FRoot: TMessage;
    procedure NewMessage;
    function PopMessage: TMessage;
    procedure ParseGen;
    procedure ParseHeaders(const Lines: TStringArray);
  public
    Policy: TPolicy;
    { Factory nil is None; APolicy nil is compat32 }
    constructor Create(Factory: TMessageClass = nil; APolicy: TPolicy = nil);
    destructor Destroy; override;
    procedure SetHeadersOnly;
    procedure Feed(const Data: string); virtual;
    { the caller owns the message }
    function Close: TMessage;
  end;

  TBytesFeedParser = class(TFeedParser)
  public
    procedure FeedBytes(const Data: RawByteString);
  end;

{ ==== parser.py ==== }

type
  TParser = class
  private
    FClass: TMessageClass;
  public
    Policy: TPolicy;
    constructor Create(AClass: TMessageClass = nil; APolicy: TPolicy = nil);
    { fp is a stream of UTF-8 text }
    function Parse(Fp: TStream; HeadersOnly: Boolean = False): TMessage;
      virtual;
    function ParseStr(const Text: string;
      HeadersOnly: Boolean = False): TMessage; virtual;
  end;

  THeaderParser = class(TParser)
  public
    function Parse(Fp: TStream; HeadersOnly: Boolean = True): TMessage;
      override;
    function ParseStr(const Text: string;
      HeadersOnly: Boolean = True): TMessage; override;
  end;

  TBytesParser = class
  private
    FParser: TParser;
  public
    constructor Create(AClass: TMessageClass = nil; APolicy: TPolicy = nil);
    destructor Destroy; override;
    function Parse(Fp: TStream; HeadersOnly: Boolean = False): TMessage;
      virtual;
    function ParseBytes(const Text: RawByteString;
      HeadersOnly: Boolean = False): TMessage; virtual;
  end;

  TBytesHeaderParser = class(TBytesParser)
  public
    function Parse(Fp: TStream; HeadersOnly: Boolean = True): TMessage;
      override;
    function ParseBytes(const Text: RawByteString;
      HeadersOnly: Boolean = True): TMessage; override;
  end;

{ email/__init__.py }
function MessageFromString(const S: string; AClass: TMessageClass = nil;
  APolicy: TPolicy = nil): TMessage;
function MessageFromBytes(const S: RawByteString; AClass: TMessageClass = nil;
  APolicy: TPolicy = nil): TMessage;
function MessageFromFile(Fp: TStream; AClass: TMessageClass = nil;
  APolicy: TPolicy = nil): TMessage;
function MessageFromBinaryFile(Fp: TStream; AClass: TMessageClass = nil;
  APolicy: TPolicy = nil): TMessage;

{ ==== generator.py ==== }

type
  { mangle_from_: None, False or True }
  TMangle = (mfNone, mfFalse, mfTrue);

  TGenerator = class
  private
    FOwnedPolicies: TObjectList;
    FHasMungeCte: Boolean;
    FMungeCte: array[0..1] of TFieldValue;
  protected
    FFp: TStream;
    FMangleFrom: Boolean;
    FNL, FEncodedNL, FEmpty, FEncodedEmpty: RawByteString;
    procedure Write(const S: string); virtual;
    procedure WriteRaw(const B: RawByteString);
    function NewBuffer: TMemoryStream;
    function Encode(const S: string): RawByteString; virtual;
    procedure WriteLines(const Lines: string);
    procedure WriteMsg(Msg: TMessage);
    procedure DispatchMsg(Msg: TMessage); virtual;
    procedure WriteHeaders(Msg: TMessage); virtual;
    procedure HandleText(Msg: TMessage); virtual;
    procedure WriteBody(Msg: TMessage);
    procedure HandleMultipart(Msg: TMessage);
    procedure HandleMultipartSigned(Msg: TMessage);
    procedure HandleMessageDeliveryStatus(Msg: TMessage);
    procedure HandleMessage(Msg: TMessage);
    function OwnPolicy(P: TPolicy): TPolicy;
  public
    { the generator does not own Policy; nil is None }
    Policy: TPolicy;
    { -1 is None }
    MaxHeaderLen: Integer;
    constructor Create(OutFp: TStream; MangleFrom: TMangle = mfNone;
      AMaxHeaderLen: Integer = -1; APolicy: TPolicy = nil); virtual;
    destructor Destroy; override;
    procedure Flatten(Msg: TMessage; UnixFrom: Boolean = False); overload;
    procedure Flatten(Msg: TMessage; UnixFrom: Boolean;
      const Linesep: string); overload;
    procedure FlattenOpt(Msg: TMessage; UnixFrom: Boolean;
      const Linesep: TOptStr);
    { the caller owns the new generator }
    function Clone(Fp: TStream): TGenerator; virtual;
    { Text is str for Generator and bytes for BytesGenerator }
    class function MakeBoundary(const Text: TOptStr): string;
  end;
  TGeneratorClass = class of TGenerator;

  TBytesGenerator = class(TGenerator)
  protected
    procedure Write(const S: string); override;
    function Encode(const S: string): RawByteString; override;
    procedure WriteHeaders(Msg: TMessage); override;
    procedure HandleText(Msg: TMessage); override;
  end;

  TDecodedGenerator = class(TGenerator)
  private
    FFmt: string;
  protected
    procedure DispatchMsg(Msg: TMessage); override;
  public
    constructor Create(OutFp: TStream; MangleFrom: TMangle = mfNone;
      AMaxHeaderLen: Integer = -1; APolicy: TPolicy = nil); override;
    { Fmt '' is None }
    constructor CreateFmt(OutFp: TStream; MangleFrom: TMangle = mfNone;
      AMaxHeaderLen: Integer = -1; const Fmt: string = '';
      APolicy: TPolicy = nil);
  end;

{ ==== iterators.py ==== }

function BodyLineIterator(Msg: TMessage; Decode: Boolean = False):
  TStringArray;
function TypedSubpartIterator(Msg: TMessage; const Maintype: string = 'text';
  const Subtype: string = ''): TMessageArray;
{ _structure; the text it prints }
function Structure(Msg: TMessage; Level: Integer = 0;
  IncludeDefault: Boolean = False): string;

{ ==== encoders.py ==== }

procedure EncodeBase64(Msg: TMessage);
procedure EncodeQuopri(Msg: TMessage);
procedure Encode7or8bit(Msg: TMessage);
procedure EncodeNoop(Msg: TMessage);

implementation

uses
  Re, Base64, SocketX, Quopri;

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

function TCharset.BodyEncodeBytes(const B: RawByteString): string;
begin
  if B = '' then
    Exit('');
  if BodyEncoding = ENC_BASE64 then
    Result := Base64mimeBodyEncode(B)
  else if BodyEncoding = ENC_QP then
    Result := QuoprimimeBodyEncode(Latin1Str(B))
  else
    Result := B;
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

function TValueObject.Cte: TOptStr;
begin
  Result := ONone;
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
  Mo: TReMatch;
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
  Mo := ReSearch('\n[^ \t]+:', Result);
  if Mo <> nil then
  begin
    Mo.Free;
    raise EHeaderParseError.Create('header value appears to contain an ' +
      'embedded header: ' + PythonReprStr(Result));
  end;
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

{ ==== header values ==== }

constructor TValueHolder.Create(AObj: TValueObject);
begin
  inherited Create;
  FObj := AObj;
end;

destructor TValueHolder.Destroy;
begin
  FObj.Free;
  inherited Destroy;
end;

function TValueHolder.Obj: TValueObject;
begin
  Result := FObj;
end;

function FVNone: TFieldValue;
begin
  Result.IsNone := True;
  Result.S := '';
  Result.V := nil;
end;

function FVStr(const S: string): TFieldValue;
begin
  Result.IsNone := False;
  Result.S := S;
  Result.V := nil;
end;

function FVObj(Obj: TValueObject): TFieldValue;
begin
  Result.IsNone := False;
  Result.S := '';
  Result.V := TValueHolder.Create(Obj);
end;

function FVText(const V: TFieldValue): string;
begin
  if V.IsNone then
    Result := 'None'
  else if V.V <> nil then
    Result := V.V.Obj.Str
  else
    Result := V.S;
end;

function FVIsStr(const V: TFieldValue): Boolean;
begin
  Result := (not V.IsNone) and (V.V = nil);
end;

function FVEquals(const V: TFieldValue; const S: string): Boolean;
begin
  if V.IsNone then
    Result := False
  else
    Result := FVText(V) = S;
end;

function MakeField(const Name: string; const Value: TFieldValue): TField;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

{ ==== _policybase.py ==== }

function PyBoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function ParseBoolArg(const Name, Value: string): Boolean;
begin
  if Value = 'True' then
    Result := True
  else if Value = 'False' then
    Result := False
  else
    raise EPyTypeError.CreateFmt('%s must be True or False, not %s',
      [Name, Value]);
end;

constructor TPolicy.Create;
begin
  inherited Create;
  RaiseOnDefect := False;
  Linesep := #10;
  CteType := '8bit';
  MaxLineLength.Has := True;
  MaxLineLength.V := 78;
  MangleFrom := False;
  MessageFactory := nil;
  VerifyGeneratedHeaders := True;
  FSetNames := nil;
end;

constructor TPolicy.CreateKw(const Kw: array of string);
var
  I: Integer;
begin
  Create;
  I := 0;
  while I + 1 <= High(Kw) do
  begin
    if HasAttr(Kw[I]) then
      SetAttr(Kw[I], Kw[I + 1])
    else
      raise EPyTypeError.Create(PythonReprStr(Kw[I]) +
        ' is an invalid keyword argument for ' + PyClassName);
    Inc(I, 2);
  end;
end;

class function TPolicy.PyClassName: string;
begin
  Result := 'Policy';
end;

procedure TPolicy.NoteSet(const Name: string);
var
  I: Integer;
begin
  for I := 0 to High(FSetNames) do
    if FSetNames[I] = Name then
      Exit;
  SetLength(FSetNames, Length(FSetNames) + 1);
  FSetNames[High(FSetNames)] := Name;
end;

function TPolicy.HasAttr(const Name: string): Boolean;
begin
  Result := (Name = 'raise_on_defect') or (Name = 'linesep') or
    (Name = 'cte_type') or (Name = 'max_line_length') or
    (Name = 'mangle_from_') or (Name = 'message_factory') or
    (Name = 'verify_generated_headers');
end;

procedure TPolicy.SetAttr(const Name, Value: string);
begin
  if Name = 'raise_on_defect' then
    RaiseOnDefect := ParseBoolArg(Name, Value)
  else if Name = 'linesep' then
    Linesep := Value
  else if Name = 'cte_type' then
    CteType := Value
  else if Name = 'max_line_length' then
  begin
    MaxLineLength.Has := Value <> 'None';
    if MaxLineLength.Has then
      MaxLineLength.V := StrToInt64(Value)
    else
      MaxLineLength.V := 0;
  end
  else if Name = 'mangle_from_' then
    MangleFrom := ParseBoolArg(Name, Value)
  else if Name = 'verify_generated_headers' then
    VerifyGeneratedHeaders := ParseBoolArg(Name, Value)
  else if Name = 'message_factory' then
  begin
    if Value <> 'None' then
      raise EPyTypeError.Create('message_factory takes a class; use ' +
        'SetMessageFactory');
    MessageFactory := nil;
  end;
  NoteSet(Name);
end;

function TPolicy.AttrRepr(const Name: string): string;
begin
  if Name = 'raise_on_defect' then
    Result := PyBoolStr(RaiseOnDefect)
  else if Name = 'linesep' then
    Result := PythonReprStr(Linesep)
  else if Name = 'cte_type' then
    Result := PythonReprStr(CteType)
  else if Name = 'max_line_length' then
  begin
    if MaxLineLength.Has then
      Result := IntToStr(MaxLineLength.V)
    else
      Result := 'None';
  end
  else if Name = 'mangle_from_' then
    Result := PyBoolStr(MangleFrom)
  else if Name = 'verify_generated_headers' then
    Result := PyBoolStr(VerifyGeneratedHeaders)
  else if Name = 'message_factory' then
  begin
    if MessageFactory = nil then
      Result := 'None'
    else
      Result := '<class ''email.message.' + MessageFactory.PyClassName +
        '''>';
  end
  else
    Result := '';
end;

function TPolicy.AttrValue(const Name: string): string;
begin
  if Name = 'linesep' then
    Result := Linesep
  else if Name = 'cte_type' then
    Result := CteType
  else
    Result := AttrRepr(Name);
end;

function TPolicy.Repr: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FSetNames) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + FSetNames[I] + '=' + AttrRepr(FSetNames[I]);
  end;
  Result := PyClassName + '(' + Result + ')';
end;

procedure TPolicy.CopyFrom(Src: TPolicy);
begin
  FSetNames := Copy(Src.FSetNames);
  RaiseOnDefect := Src.RaiseOnDefect;
  Linesep := Src.Linesep;
  CteType := Src.CteType;
  MaxLineLength := Src.MaxLineLength;
  MangleFrom := Src.MangleFrom;
  MessageFactory := Src.MessageFactory;
  VerifyGeneratedHeaders := Src.VerifyGeneratedHeaders;
end;

function TPolicy.Clone: TPolicy;
begin
  Result := Clone([]);
end;

function TPolicy.Clone(const Kw: array of string): TPolicy;
var
  I: Integer;
begin
  Result := TPolicyClass(ClassType).Create;
  try
    Result.CopyFrom(Self);
    I := 0;
    while I + 1 <= High(Kw) do
    begin
      if not HasAttr(Kw[I]) then
        raise EPyTypeError.Create(PythonReprStr(Kw[I]) +
          ' is an invalid keyword argument for ' + PyClassName);
      Result.SetAttr(Kw[I], Kw[I + 1]);
      Inc(I, 2);
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TPolicy.SetMessageFactory(AFactory: TMessageClass);
begin
  MessageFactory := AFactory;
  NoteSet('message_factory');
end;

function TPolicy.Add(Other: TPolicy): TPolicy;
var
  I: Integer;
  Name: string;
begin
  Result := Clone;
  try
    for I := 0 to High(Other.FSetNames) do
    begin
      Name := Other.FSetNames[I];
      if not HasAttr(Name) then
        raise EPyTypeError.Create(PythonReprStr(Name) +
          ' is an invalid keyword argument for ' + PyClassName);
      if Name = 'message_factory' then
        Result.SetMessageFactory(Other.MessageFactory)
      else
        Result.SetAttr(Name, Other.AttrValue(Name));
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TPolicy.HandleDefect(Obj: TMessage; Defect: EMessageDefect);
begin
  if RaiseOnDefect then
    raise Defect;
  RegisterDefect(Obj, Defect);
end;

procedure TPolicy.RegisterDefect(Obj: TMessage; Defect: EMessageDefect);
begin
  Obj.Defects.Add(Defect);
end;

function TPolicy.HeaderMaxCount(const Name: string): Integer;
begin
  Result := 0;
end;

constructor TCompat32.Create;
begin
  inherited Create;
  MangleFrom := True;
end;

class function TCompat32.PyClassName: string;
begin
  Result := 'Compat32';
end;

function TCompat32.SanitizeHeader(const Name: string;
  const Value: TFieldValue): TFieldValue;
begin
  if not FVIsStr(Value) then
    Exit(Value);
  if HasSurrogates(Value.S) then
    Result := FVObj(THeader.Create(OS(Value.S), UNKNOWN8BIT, -1, Name))
  else
    Result := Value;
end;

function TCompat32.HeaderSourceParse(const SourceLines: TStringArray): TField;
var
  Parts: TStringArray;
  Value: string;
  I: Integer;
begin
  Parts := PySplitSep(SourceLines[0], ':', 1);
  if Length(Parts) <> 2 then
    raise EPyValueError.CreateFmt(
      'not enough values to unpack (expected 2, got %d)', [Length(Parts)]);
  Value := Parts[1];
  for I := 1 to High(SourceLines) do
    Value := Value + SourceLines[I];
  Value := StripChars(Value, ' '#9#13#10, True, False);
  Result.Name := Parts[0];
  Result.Value := FVStr(StripChars(Value, #13#10, False, True));
end;

function TCompat32.HeaderStoreParse(const Name: string;
  const Value: TFieldValue): TField;
begin
  Result := MakeField(Name, Value);
end;

function TCompat32.HeaderFetchParse(const Name: string;
  const Value: TFieldValue): TFieldValue;
begin
  Result := SanitizeHeader(Name, Value);
end;

function TCompat32.Fold(const Name: string; const Value: TFieldValue): string;
begin
  Result := FoldValue(Name, Value, True);
end;

function TCompat32.FoldBinary(const Name: string;
  const Value: TFieldValue): RawByteString;
var
  Folded: string;
begin
  Folded := FoldValue(Name, Value, CteType = '7bit');
  Result := EncodeStr(Folded, 'ascii', 'surrogateescape');
end;

function TCompat32.FoldValue(const Name: string; const Value: TFieldValue;
  Sanitize: Boolean): string;
var
  H: THeader;
  OwnH: Boolean;
  MaxLineLen: Integer;
begin
  Result := Name + ': ';
  H := nil;
  OwnH := False;
  try
    if FVIsStr(Value) then
    begin
      if HasSurrogates(Value.S) then
      begin
        if Sanitize then
        begin
          H := THeader.Create(OS(Value.S), UNKNOWN8BIT, -1, Name);
          OwnH := True;
        end
        else
          Result := Result + Value.S;
      end
      else
      begin
        H := THeader.Create(OS(Value.S), '', -1, Name);
        OwnH := True;
      end;
    end
    else if not Value.IsNone then
    begin
      if not (Value.V.Obj is THeader) then
        raise EPyAttributeError.Create('''' + Value.V.Obj.ClassName +
          ''' object has no attribute ''encode''');
      H := THeader(Value.V.Obj);
    end;
    if H <> nil then
    begin
      MaxLineLen := 0;
      if MaxLineLength.Has then
        MaxLineLen := MaxLineLength.V;
      Result := Result + H.Encode(';, '#9, MaxLineLen, Linesep);
    end;
    Result := Result + Linesep;
  finally
    if OwnH then
      H.Free;
  end;
end;

{ ==== message.py ==== }

type
  EUnboundLocalError = class(EPyError)
  public
    function PyName: string; override;
  end;

function EUnboundLocalError.PyName: string;
begin
  Result := 'UnboundLocalError';
end;

const
  SEMISPACE = '; ';

function HP(const Name, Value: string): THeaderParam;
begin
  Result.Name := Name;
  Result.Value.Has := True;
  Result.Value.V := PV(Value);
end;

function HPNone(const Name: string): THeaderParam;
begin
  Result.Name := Name;
  Result.Value.Has := False;
  Result.Value.V := PV('');
end;

function ParamTuple(const Charset, Language: TOptStr;
  const Value: string): TParamValue;
begin
  Result.IsTuple := True;
  Result.Charset := Charset;
  Result.Language := Language;
  Result.Value := Value;
end;

function HPTuple(const Name: string; const Charset, Language: TOptStr;
  const Value: string): THeaderParam;
begin
  Result.Name := Name;
  Result.Value.Has := True;
  Result.Value.V := ParamTuple(Charset, Language, Value);
end;

function OptParam(const V: TParamValue): TOptParam;
begin
  Result.Has := True;
  Result.V := V;
end;

function NoParam: TOptParam;
begin
  Result.Has := False;
  Result.V := PV('');
end;

{ the truth value of a parameter value: a tuple is true }
function ParamTruth(const P: TOptParam): Boolean;
begin
  Result := P.Has and (P.V.IsTuple or (P.V.Value <> ''));
end;

{ str() of a parameter value, a tuple as its repr }
function ParamValueStr(const V: TParamValue): string;
begin
  if V.IsTuple then
    Result := '(' + OptRepr(V.Charset) + ', ' + OptRepr(V.Language) + ', ' +
      PythonReprStr(V.Value) + ')'
  else
    Result := V.Value;
end;

{ s.find(sub, start, end) and s.count(sub, start, end), with the slice
  rules for the bounds; the subjects here look for ASCII only, so byte
  offsets stand for code point offsets }
procedure SliceBounds(Len: Integer; var Start, Stop: Integer);
begin
  if Start < 0 then
  begin
    Inc(Start, Len);
    if Start < 0 then
      Start := 0;
  end;
  if Stop > Len then
    Stop := Len
  else if Stop < 0 then
  begin
    Inc(Stop, Len);
    if Stop < 0 then
      Stop := 0;
  end;
end;

function PyFind(const S, Sub: string; Start: Integer;
  Stop: Integer = MaxInt): Integer;
var
  I: Integer;
begin
  SliceBounds(Length(S), Start, Stop);
  I := Start;
  while I + Length(Sub) <= Stop do
  begin
    if CompareByte(S[I + 1], Sub[1], Length(Sub)) = 0 then
      Exit(I);
    Inc(I);
  end;
  Result := -1;
end;

function PyCount(const S, Sub: string; Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  SliceBounds(Length(S), Start, Stop);
  I := Start;
  while I + Length(Sub) <= Stop do
  begin
    if CompareByte(S[I + 1], Sub[1], Length(Sub)) = 0 then
    begin
      Inc(Result);
      Inc(I, Length(Sub));
    end
    else
      Inc(I);
  end;
end;

{ s[a:b] with byte offsets }
function Slice(const S: string; A, B: Integer): string;
begin
  SliceBounds(Length(S), A, B);
  if B <= A then
    Result := ''
  else
    Result := Copy(S, A + 1, B - A);
end;

function SplitParam(const Param: string; out Rest: TOptStr): string;
var
  P: Integer;
begin
  P := Pos(';', Param);
  if P = 0 then
  begin
    Rest := ONone;
    Exit(PyStrip(Param));
  end;
  Rest := OS(PyStrip(Copy(Param, P + 1, MaxInt)));
  Result := PyStrip(Copy(Param, 1, P - 1));
end;

{ tspecials.search(value) }
function HasTSpecials(const V: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(V) do
    if V[I] in [' ', '(', ')', '<', '>', '@', ',', ';', ':', '\', '"', '/',
      '[', ']', '?', '='] then
      Exit(True);
  Result := False;
end;

function FormatParam(const Param: string; const Value: TOptParam;
  DoQuote: Boolean = True): string;
var
  P, V: string;
begin
  P := Param;
  if ParamTruth(Value) then
  begin
    if Value.V.IsTuple then
    begin
      P := P + '*';
      V := EncodeRfc2231(Value.V.Value, Value.V.Charset, Value.V.Language);
      Exit(P + '=' + V);
    end;
    V := Value.V.Value;
    if not CanEncode(V, 'ascii') then
    begin
      P := P + '*';
      V := EncodeRfc2231(V, OS('utf-8'), OS(''));
      Exit(P + '=' + V);
    end;
    if DoQuote or HasTSpecials(V) then
      Result := P + '="' + Quote(V) + '"'
    else
      Result := P + '=' + V;
  end
  else
    Result := P;
end;

function ParseParam(const Str0: string): TStringArray;
var
  S, F: string;
  Start, Stop, Ind, Diff, I, OldStop, N: Integer;
begin
  Result := nil;
  N := 0;
  S := ';' + Str0;
  Start := 0;
  while PyFind(S, ';', Start) = Start do
  begin
    Inc(Start);
    Stop := PyFind(S, ';', Start);
    Ind := Start;
    Diff := 0;
    while Stop > 0 do
    begin
      Diff := Diff + PyCount(S, '"', Ind, Stop) - PyCount(S, '\"', Ind, Stop);
      if Diff mod 2 = 0 then
        Break;
      OldStop := Stop;
      Stop := Ind;
      Ind := PyFind(S, ';', OldStop + 1);
    end;
    if Stop < 0 then
      Stop := Length(S);
    I := PyFind(S, '=', Start, Stop);
    if I = -1 then
      F := Slice(S, Start, Stop)
    else
      F := PyLower(PyRStrip(Slice(S, Start, I))) + '=' +
        PyLStrip(Slice(S, I + 1, Stop));
    SetLength(Result, N + 1);
    Result[N] := PyStrip(F);
    Inc(N);
    Start := Stop;
  end;
end;

function UnquoteValue(const V: TParamValue): TParamValue;
begin
  Result := V;
  Result.Value := Unquote(V.Value);
end;

{ bytes.splitlines() }
function BytesSplitLines(const B: RawByteString;
  KeepEnds: Boolean = False): TStringArray;
var
  I, Start, N, EolLen: Integer;
begin
  Result := nil;
  N := 0;
  I := 1;
  Start := 1;
  while I <= Length(B) do
  begin
    EolLen := 0;
    if B[I] = #10 then
      EolLen := 1
    else if B[I] = #13 then
    begin
      if (I < Length(B)) and (B[I + 1] = #10) then
        EolLen := 2
      else
        EolLen := 1;
    end;
    if EolLen > 0 then
    begin
      SetLength(Result, N + 1);
      if KeepEnds then
        Result[N] := Copy(B, Start, I - Start + EolLen)
      else
        Result[N] := Copy(B, Start, I - Start);
      Inc(N);
      Inc(I, EolLen);
      Start := I;
    end
    else
      Inc(I);
  end;
  if Start <= Length(B) then
  begin
    SetLength(Result, N + 1);
    Result[N] := Copy(B, Start, MaxInt);
  end;
end;

{ int(s, base=8) succeeds }
function IsOctalInt(const S: string): Boolean;
var
  T: string;
  I: Integer;
  LastDigit: Boolean;
begin
  T := StripChars(S, ' '#9#10#11#12#13, True, True);
  if (T <> '') and (T[1] in ['+', '-']) then
    Delete(T, 1, 1);
  if (Length(T) >= 2) and (T[1] = '0') and (T[2] in ['o', 'O']) then
  begin
    Delete(T, 1, 2);
    if (T <> '') and (T[1] = '_') then
      Delete(T, 1, 1);
  end;
  if T = '' then
    Exit(False);
  LastDigit := False;
  for I := 1 to Length(T) do
    if T[I] in ['0'..'7'] then
      LastDigit := True
    else if (T[I] = '_') and LastDigit then
      LastDigit := False
    else
      Exit(False);
  Result := LastDigit;
end;

{ _decode_uu; False where it raises ValueError }
function DecodeUu(const Encoded: RawByteString; out Res: RawByteString):
  Boolean;
var
  Lines: TStringArray;
  I, NBytes: Integer;
  Line, Rest, Mode: string;
  Found: Boolean;
begin
  Res := '';
  Lines := BytesSplitLines(Encoded);
  I := 0;
  Found := False;
  while I <= High(Lines) do
  begin
    Line := Lines[I];
    Inc(I);
    if StartsWith(Line, 'begin ') then
    begin
      Rest := Copy(Line, 7, MaxInt);
      if Pos(' ', Rest) > 0 then
        Mode := Copy(Rest, 1, Pos(' ', Rest) - 1)
      else
        Mode := Rest;
      if IsOctalInt(Mode) then
      begin
        Found := True;
        Break;
      end;
    end;
  end;
  if not Found then
    Exit(False);
  while I <= High(Lines) do
  begin
    Line := Lines[I];
    Inc(I);
    if Line = '' then
      Exit(False)
    else if StripChars(Line, ' '#9#13#10#12, True, True) = 'end' then
      Break;
    try
      Res := Res + BytesToRaw(A2bUu(BytesOf(Line)));
    except
      on EBinasciiValueError do
      begin
        NBytes := (((Ord(Line[1]) - 32) and 63) * 4 + 5) div 3;
        Res := Res + BytesToRaw(A2bUu(BytesOf(Copy(Line, 1, NBytes))));
      end;
    end;
  end;
  Result := True;
end;

constructor TMessage.Create(APolicy: TPolicy);
begin
  inherited Create;
  if APolicy = nil then
    APolicy := compat32;
  Policy := APolicy;
  FHeaders := nil;
  FUnixFrom := ONone;
  FPayloadKind := pkNone;
  FPayload := '';
  FParts := nil;
  FCharset := nil;
  Preamble := ONone;
  Epilogue := ONone;
  Defects := TDefectList.Create;
  FDefaultType := 'text/plain';
end;

destructor TMessage.Destroy;
begin
  FParts.Free;
  FCharset.Free;
  Defects.Free;
  inherited Destroy;
end;

class function TMessage.PyClassName: string;
begin
  Result := 'Message';
end;

function CopyDefect(D: Exception): Exception;
begin
  if D is ENonPrintableDefect then
    Result := ENonPrintableDefect.CreateChars(
      ENonPrintableDefect(D).NonPrintables)
  else if D is EMessageDefect then
  begin
    Result := EMessageDefectClass(D.ClassType).CreateOpt(
      EMessageDefect(D).Line);
    Result.Message := D.Message;
  end
  else
    Result := ExceptClass(D.ClassType).Create(D.Message);
end;

procedure TMessage.CopyInto(Dest: TMessage);
var
  I: Integer;
begin
  Dest.FHeaders := Copy(FHeaders);
  Dest.FUnixFrom := FUnixFrom;
  Dest.FPayloadKind := FPayloadKind;
  Dest.FPayload := FPayload;
  if FPayloadKind = pkList then
  begin
    Dest.FParts := TObjectList.Create(True);
    for I := 0 to FParts.Count - 1 do
      Dest.FParts.Add(TMessage(FParts[I]).DeepCopy);
  end;
  if FCharset <> nil then
    Dest.FCharset := FCharset.Copy;
  Dest.Preamble := Preamble;
  Dest.Epilogue := Epilogue;
  for I := 0 to Defects.Count - 1 do
    Dest.Defects.Add(CopyDefect(Defects.Defect(I)));
  Dest.FDefaultType := FDefaultType;
end;

function TMessage.DeepCopy: TMessage;
begin
  Result := TMessageClass(ClassType).Create(Policy);
  try
    CopyInto(Result);
  except
    Result.Free;
    raise;
  end;
end;

function StreamText(S: TMemoryStream): RawByteString;
begin
  Result := '';
  SetLength(Result, S.Size);
  if S.Size > 0 then
    Move(S.Memory^, Result[1], S.Size);
end;

function TMessage.Str: string;
begin
  Result := AsString;
end;

function TMessage.AsString(UnixFrom: Boolean; MaxHeaderLen: Integer;
  APolicy: TPolicy): string;
var
  Fp: TMemoryStream;
  G: TGenerator;
begin
  if APolicy = nil then
    APolicy := Policy;
  Fp := TMemoryStream.Create;
  try
    G := TGenerator.Create(Fp, mfFalse, MaxHeaderLen, APolicy);
    try
      G.Flatten(Self, UnixFrom);
    finally
      G.Free;
    end;
    Result := StreamText(Fp);
  finally
    Fp.Free;
  end;
end;

function TMessage.AsBytes(UnixFrom: Boolean; APolicy: TPolicy): RawByteString;
var
  Fp: TMemoryStream;
  G: TGenerator;
begin
  if APolicy = nil then
    APolicy := Policy;
  Fp := TMemoryStream.Create;
  try
    G := TBytesGenerator.Create(Fp, mfFalse, -1, APolicy);
    try
      G.Flatten(Self, UnixFrom);
    finally
      G.Free;
    end;
    Result := StreamText(Fp);
  finally
    Fp.Free;
  end;
end;

function TMessage.IsMultipart: Boolean;
begin
  Result := FPayloadKind = pkList;
end;

procedure TMessage.SetUnixFrom(const UnixFrom: TOptStr);
begin
  FUnixFrom := UnixFrom;
end;

function TMessage.GetUnixFrom: TOptStr;
begin
  Result := FUnixFrom;
end;

procedure TMessage.Attach(Payload: TMessage);
begin
  if FPayloadKind = pkNone then
  begin
    FPayloadKind := pkList;
    FParts := TObjectList.Create(True);
    FParts.Add(Payload);
  end
  else if FPayloadKind = pkList then
    FParts.Add(Payload)
  else
  begin
    Payload.Free;
    raise EPyTypeError.Create(
      'Attach is not valid on a message with a non-multipart payload');
  end;
end;

function TMessage.PayloadKind: TPayloadKind;
begin
  Result := FPayloadKind;
end;

function TMessage.PartCount: Integer;
begin
  if FPayloadKind = pkList then
    Result := FParts.Count
  else
    Result := 0;
end;

function TMessage.GetPayloadItem(I: Integer): TMessage;
begin
  if FPayloadKind <> pkList then
  begin
    if FPayloadKind = pkStr then
      raise EPyTypeError.Create('Expected list, got <class ''str''>')
    else
      raise EPyTypeError.Create('Expected list, got <class ''NoneType''>');
  end;
  if I < 0 then
    Inc(I, FParts.Count);
  if (I < 0) or (I >= FParts.Count) then
    raise EPyIndexError.Create('list index out of range');
  Result := TMessage(FParts[I]);
end;

function TMessage.RawPayload: TOptStr;
begin
  if FPayloadKind = pkStr then
    Result := OS(FPayload)
  else
    Result := ONone;
end;

procedure TMessage.SetRawPayload(const P: TOptStr);
begin
  FreeAndNil(FParts);
  if P.Has then
  begin
    FPayloadKind := pkStr;
    FPayload := P.S;
  end
  else
  begin
    FPayloadKind := pkNone;
    FPayload := '';
  end;
end;

procedure TMessage.SetPartsPayload;
begin
  if FPayloadKind <> pkList then
  begin
    FPayloadKind := pkList;
    FPayload := '';
    FParts := TObjectList.Create(True);
  end;
end;

function TMessage.GetPayload: TOptStr;
var
  B: RawByteString;
  CS: TOptStr;
begin
  if FPayloadKind = pkList then
    raise EPyTypeError.Create('the payload is a list of messages; use ' +
      'PartCount and GetPayloadItem');
  Result := RawPayload;
  if Result.Has and HasSurrogates(Result.S) then
  begin
    try
      B := EncodeStr(Result.S, 'ascii', 'surrogateescape');
      CS := GetContentCharset(OS('ascii'));
      try
        Result := OS(DecodeBytes(B, CS.S, 'replace'));
      except
        on ECodecsLookupError do
          Result := OS(DecodeBytes(B, 'ascii', 'replace'));
      end;
    except
      on ECodecsUnicodeEncodeError do
        ;
    end;
  end;
end;

function TMessage.GetPayloadDecoded: TOptStr;
var
  CteV: TFieldValue;
  Cte: string;
  B, Value: RawByteString;
  Lines: TStringArray;
  DL: TDefectList;
  I: Integer;
  HaveB: Boolean;
begin
  if FPayloadKind = pkList then
    Exit(ONone);
  CteV := Get('content-transfer-encoding', FVStr(''));
  if (CteV.V <> nil) and CteV.V.Obj.Cte.Has then
    Cte := CteV.V.Obj.Cte.S
  else
    Cte := PyLower(PyStrip(FVText(CteV)));
  HaveB := FPayloadKind = pkStr;
  B := '';
  if HaveB then
  begin
    try
      B := EncodeStr(FPayload, 'ascii', 'surrogateescape');
    except
      on ECodecsUnicodeEncodeError do
        B := RawUnicodeEscape(FPayload);
    end;
  end;
  if (Cte = 'quoted-printable') or (Cte = 'base64') or
    (Cte = 'x-uuencode') or (Cte = 'uuencode') or (Cte = 'uue') or
    (Cte = 'x-uue') then
    if not HaveB then
      raise EUnboundLocalError.Create('cannot access local variable ' +
        '''bpayload'' where it is not associated with a value');
  if Cte = 'quoted-printable' then
    Exit(OS(BytesToRaw(Quopri.DecodeString(BytesOf(B)))))
  else if Cte = 'base64' then
  begin
    Lines := BytesSplitLines(B);
    DL := TDefectList.Create;
    try
      Value := EwDecodeB(JoinStr('', Lines), DL);
      DL.OwnsObjects := False;
      for I := 0 to DL.Count - 1 do
        Policy.HandleDefect(Self, EMessageDefect(DL[I]));
    finally
      DL.Free;
    end;
    Exit(OS(Value));
  end
  else if (Cte = 'x-uuencode') or (Cte = 'uuencode') or (Cte = 'uue') or
    (Cte = 'x-uue') then
  begin
    if DecodeUu(B, Value) then
      Exit(OS(Value))
    else
      Exit(OS(B));
  end;
  if HaveB then
    Result := OS(B)
  else
    Result := ONone;
end;

procedure TMessage.SetPayload(const Payload: TOptStr; const Charset: string);
begin
  if Charset = '' then
    SetPayload(Payload, TCharset(nil))
  else
    SetPayload(Payload, TCharset.Create(Charset));
end;

procedure TMessage.SetPayload(const Payload: TOptStr; Charset: TCharset);
var
  B: RawByteString;
begin
  if not Payload.Has then
  begin
    SetRawPayload(ONone);
    if Charset <> nil then
      SetCharset(Charset);
    Exit;
  end;
  if Charset = nil then
  begin
    SetRawPayload(Payload);
    Exit;
  end;
  try
    B := EncodeStr(Payload.S, Charset.OutputCharset, 'surrogateescape');
  except
    Charset.Free;
    raise;
  end;
  SetRawPayload(OS(DecodeBytes(B, 'ascii', 'surrogateescape')));
  SetCharset(Charset);
end;

procedure TMessage.SetPayloadBytes(const Payload: RawByteString;
  const Charset: string);
begin
  SetRawPayload(OS(DecodeBytes(Payload, 'ascii', 'surrogateescape')));
  if Charset <> '' then
    SetCharset(Charset);
end;

procedure TMessage.SetPayloadBytes(const Payload: RawByteString;
  Charset: TCharset);
begin
  try
    SetRawPayload(OS(DecodeBytes(Payload, 'ascii', 'surrogateescape')));
  except
    Charset.Free;
    raise;
  end;
  if Charset <> nil then
    SetCharset(Charset);
end;

procedure TMessage.SetCharset(const Charset: string);
begin
  SetCharset(TCharset.Create(Charset));
end;

procedure TMessage.SetCharset(Charset: TCharset);
var
  Cte: string;
  B: RawByteString;
begin
  if Charset = nil then
  begin
    DelParam('charset');
    FreeAndNil(FCharset);
    Exit;
  end;
  if Charset <> FCharset then
  begin
    FCharset.Free;
    FCharset := Charset;
  end;
  if not Contains('MIME-Version') then
    AddHeader('MIME-Version', '1.0');
  if not Contains('Content-Type') then
    AddHeader('Content-Type', OS('text/plain'),
      [HP('charset', Charset.GetOutputCharset)])
  else
    SetParam('charset', Charset.GetOutputCharset);
  if (not Charset.Equals(Charset.GetOutputCharset)) and
    (FPayloadKind = pkStr) then
    FPayload := Charset.BodyEncode(FPayload);
  if not Contains('Content-Transfer-Encoding') then
  begin
    Cte := Charset.GetBodyEncoding;
    if Cte = '' then
      Encode7or8bit(Self)
    else
    begin
      if FPayloadKind = pkStr then
      begin
        if FPayload <> '' then
        begin
          try
            B := EncodeStr(FPayload, 'ascii', 'surrogateescape');
          except
            on ECodecsUnicodeError do
              B := EncodeStr(FPayload, Charset.OutputCharset);
          end;
          FPayload := Charset.BodyEncodeBytes(B);
        end;
      end;
      AddHeader('Content-Transfer-Encoding', Cte);
    end;
  end;
end;

function TMessage.GetCharset: TCharset;
begin
  Result := FCharset;
end;

function TMessage.Len: Integer;
begin
  Result := Length(FHeaders);
end;

function TMessage.GetItem(const Name: string): TFieldValue;
begin
  Result := Get(Name);
end;

procedure TMessage.SetItem(const Name: string; const Value: TFieldValue);
var
  MaxCount, Found, I: Integer;
  LName: string;
begin
  MaxCount := Policy.HeaderMaxCount(Name);
  if MaxCount > 0 then
  begin
    LName := PyLower(Name);
    Found := 0;
    for I := 0 to High(FHeaders) do
      if PyLower(FHeaders[I].Name) = LName then
      begin
        Inc(Found);
        if Found >= MaxCount then
          raise EPyValueError.CreateFmt(
            'There may be at most %d %s headers in a message',
            [MaxCount, Name]);
      end;
  end;
  SetLength(FHeaders, Length(FHeaders) + 1);
  FHeaders[High(FHeaders)] := Policy.HeaderStoreParse(Name, Value);
end;

procedure TMessage.SetItem(const Name, Value: string);
begin
  SetItem(Name, FVStr(Value));
end;

procedure TMessage.DelItem(const Name: string);
var
  LName: string;
  NewHeaders: TFields;
  I, N: Integer;
begin
  LName := PyLower(Name);
  NewHeaders := nil;
  SetLength(NewHeaders, Length(FHeaders));
  N := 0;
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) <> LName then
    begin
      NewHeaders[N] := FHeaders[I];
      Inc(N);
    end;
  SetLength(NewHeaders, N);
  FHeaders := NewHeaders;
end;

function TMessage.Contains(const Name: string): Boolean;
var
  LName: string;
  I: Integer;
begin
  LName := PyLower(Name);
  for I := 0 to High(FHeaders) do
    if LName = PyLower(FHeaders[I].Name) then
      Exit(True);
  Result := False;
end;

function TMessage.Keys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    Result[I] := FHeaders[I].Name;
end;

function TMessage.Values: TFieldValues;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    Result[I] := Policy.HeaderFetchParse(FHeaders[I].Name,
      FHeaders[I].Value);
end;

function TMessage.Items: TFields;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    Result[I] := MakeField(FHeaders[I].Name,
      Policy.HeaderFetchParse(FHeaders[I].Name, FHeaders[I].Value));
end;

function TMessage.Get(const Name: string): TFieldValue;
begin
  Result := Get(Name, FVNone);
end;

function TMessage.Get(const Name: string;
  const FailObj: TFieldValue): TFieldValue;
var
  LName: string;
  I: Integer;
begin
  LName := PyLower(Name);
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) = LName then
      Exit(Policy.HeaderFetchParse(FHeaders[I].Name, FHeaders[I].Value));
  Result := FailObj;
end;

procedure TMessage.SetRaw(const Name: string; const Value: TFieldValue);
begin
  SetLength(FHeaders, Length(FHeaders) + 1);
  FHeaders[High(FHeaders)] := MakeField(Name, Value);
end;

function TMessage.RawItems: TFields;
begin
  Result := Copy(FHeaders);
end;

function TMessage.GetAll(const Name: string; out AValues: TFieldValues):
  Boolean;
var
  LName: string;
  I, N: Integer;
begin
  AValues := nil;
  N := 0;
  LName := PyLower(Name);
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) = LName then
    begin
      SetLength(AValues, N + 1);
      AValues[N] := Policy.HeaderFetchParse(FHeaders[I].Name,
        FHeaders[I].Value);
      Inc(N);
    end;
  Result := N > 0;
end;

procedure TMessage.AddHeader(const Name: string; const Value: TOptStr;
  const Params: array of THeaderParam);
var
  Parts: TStringArray;
  I, N: Integer;
  K: string;
begin
  Parts := nil;
  N := 0;
  if Value.Has then
  begin
    SetLength(Parts, 1);
    Parts[0] := Value.S;
    N := 1;
  end;
  for I := 0 to High(Params) do
  begin
    K := StringReplace(Params[I].Name, '_', '-', [rfReplaceAll]);
    SetLength(Parts, N + 1);
    if not Params[I].Value.Has then
      Parts[N] := K
    else
      Parts[N] := FormatParam(K, Params[I].Value);
    Inc(N);
  end;
  SetItem(Name, JoinStr(SEMISPACE, Parts));
end;

procedure TMessage.AddHeader(const Name, Value: string);
begin
  AddHeader(Name, OS(Value), []);
end;

procedure TMessage.ReplaceHeader(const Name: string;
  const Value: TFieldValue);
var
  LName: string;
  I: Integer;
begin
  LName := PyLower(Name);
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) = LName then
    begin
      FHeaders[I] := Policy.HeaderStoreParse(FHeaders[I].Name, Value);
      Exit;
    end;
  raise EPyKeyError.Create(PythonReprStr(LName));
end;

procedure TMessage.ReplaceHeader(const Name, Value: string);
begin
  ReplaceHeader(Name, FVStr(Value));
end;

function TMessage.GetContentType: string;
var
  Value: TFieldValue;
  Rest: TOptStr;
  CType: string;
begin
  if not Contains('content-type') then
    Exit(GetDefaultType);
  Value := Get('content-type');
  CType := PyLower(SplitParam(FVText(Value), Rest));
  if PyCount(CType, '/', 0, MaxInt) <> 1 then
    Exit('text/plain');
  Result := CType;
end;

function TMessage.GetContentMaintype: string;
var
  CType: string;
begin
  CType := GetContentType;
  Result := PySplitSep(CType, '/')[0];
end;

function TMessage.GetContentSubtype: string;
var
  CType: string;
begin
  CType := GetContentType;
  Result := PySplitSep(CType, '/')[1];
end;

function TMessage.GetDefaultType: string;
begin
  Result := FDefaultType;
end;

procedure TMessage.SetDefaultType(const CType: string);
begin
  FDefaultType := CType;
end;

function TMessage.GetParamsPreserve(const Header: string;
  out Params: TParams): Boolean;
var
  Value: TFieldValue;
  PL, KV: TStringArray;
  I: Integer;
begin
  Params := nil;
  if not Contains(Header) then
    Exit(False);
  Value := Get(Header);
  PL := ParseParam(FVText(Value));
  SetLength(Params, Length(PL));
  for I := 0 to High(PL) do
  begin
    KV := PySplitSep(PL[I], '=', 1);
    if Length(KV) = 2 then
    begin
      Params[I].Name := PyStrip(KV[0]);
      Params[I].Value := PV(PyStrip(KV[1]));
    end
    else
    begin
      Params[I].Name := PyStrip(PL[I]);
      Params[I].Value := PV('');
    end;
  end;
  Params := DecodeParams(Params);
  Result := True;
end;

function TMessage.GetParams(out Params: TParams; const Header: string;
  Unquote: Boolean): Boolean;
var
  I: Integer;
begin
  Result := GetParamsPreserve(Header, Params);
  if Result and Unquote then
    for I := 0 to High(Params) do
      Params[I].Value := UnquoteValue(Params[I].Value);
end;

function TMessage.GetParam(const Param, Header: string;
  Unquote: Boolean): TOptParam;
var
  Params: TParams;
  I: Integer;
begin
  if not Contains(Header) then
    Exit(NoParam);
  GetParamsPreserve(Header, Params);
  for I := 0 to High(Params) do
    if PyLower(Params[I].Name) = PyLower(Param) then
    begin
      if Unquote then
        Exit(OptParam(UnquoteValue(Params[I].Value)))
      else
        Exit(OptParam(Params[I].Value));
    end;
  Result := NoParam;
end;

procedure TMessage.SetParam(const Param, Value, Header: string;
  Requote: Boolean; const Charset, Language: string; Replace: Boolean);
begin
  SetParam(Param, PV(Value), Header, Requote, Charset, Language, Replace);
end;

procedure TMessage.SetParam(const Param: string; const Value: TParamValue;
  const Header: string; Requote: Boolean; const Charset, Language: string;
  Replace: Boolean);
var
  V: TParamValue;
  CTypeV: TFieldValue;
  CType, AppendParam: string;
  Params: TParams;
  I: Integer;
begin
  V := Value;
  if (not V.IsTuple) and (Charset <> '') then
    V := ParamTuple(OS(Charset), OS(Language), V.Value);
  if (not Contains(Header)) and (PyLower(Header) = 'content-type') then
    CTypeV := FVStr('text/plain')
  else
    CTypeV := Get(Header);
  if not ParamTruth(GetParam(Param, Header)) then
  begin
    if CTypeV.IsNone or (FVIsStr(CTypeV) and (CTypeV.S = '')) then
      CType := FormatParam(Param, OptParam(V), Requote)
    else
      CType := FVText(CTypeV) + SEMISPACE +
        FormatParam(Param, OptParam(V), Requote);
  end
  else
  begin
    CType := '';
    GetParams(Params, Header, Requote);
    for I := 0 to High(Params) do
    begin
      if PyLower(Params[I].Name) = PyLower(Param) then
        AppendParam := FormatParam(Param, OptParam(V), Requote)
      else
        AppendParam := FormatParam(Params[I].Name, OptParam(Params[I].Value),
          Requote);
      if CType = '' then
        CType := AppendParam
      else
        CType := CType + SEMISPACE + AppendParam;
    end;
  end;
  if not FVEquals(Get(Header), CType) then
  begin
    if Replace then
      ReplaceHeader(Header, CType)
    else
    begin
      DelItem(Header);
      SetItem(Header, CType);
    end;
  end;
end;

procedure TMessage.DelParam(const Param, Header: string; Requote: Boolean);
var
  NewCType: string;
  Params: TParams;
  I: Integer;
begin
  if not Contains(Header) then
    Exit;
  NewCType := '';
  GetParams(Params, Header, Requote);
  for I := 0 to High(Params) do
    if PyLower(Params[I].Name) <> PyLower(Param) then
    begin
      if NewCType = '' then
        NewCType := FormatParam(Params[I].Name, OptParam(Params[I].Value),
          Requote)
      else
        NewCType := NewCType + SEMISPACE + FormatParam(Params[I].Name,
          OptParam(Params[I].Value), Requote);
    end;
  if not FVEquals(Get(Header), NewCType) then
  begin
    DelItem(Header);
    SetItem(Header, NewCType);
  end;
end;

procedure TMessage.SetType(const AType, Header: string; Requote: Boolean);
var
  Params: TParams;
  I: Integer;
begin
  if PyCount(AType, '/', 0, MaxInt) <> 1 then
    raise EPyValueError.Create('');
  if PyLower(Header) = 'content-type' then
  begin
    DelItem('mime-version');
    SetItem('MIME-Version', '1.0');
  end;
  if not Contains(Header) then
  begin
    SetItem(Header, AType);
    Exit;
  end;
  GetParams(Params, Header, Requote);
  DelItem(Header);
  SetItem(Header, AType);
  for I := 1 to High(Params) do
    SetParam(Params[I].Name, Params[I].Value, Header, Requote);
end;

function TMessage.GetFilename: TOptStr;
begin
  Result := GetFilename(ONone);
end;

function TMessage.GetFilename(const FailObj: TOptStr): TOptStr;
var
  FileName: TOptParam;
begin
  FileName := GetParam('filename', 'content-disposition');
  if not FileName.Has then
    FileName := GetParam('name', 'content-type');
  if not FileName.Has then
    Exit(FailObj);
  Result := OS(PyStrip(CollapseRfc2231Value(FileName.V)));
end;

function TMessage.GetBoundary: TOptStr;
begin
  Result := GetBoundary(ONone);
end;

function TMessage.GetBoundary(const FailObj: TOptStr): TOptStr;
var
  Boundary: TOptParam;
begin
  Boundary := GetParam('boundary');
  if not Boundary.Has then
    Exit(FailObj);
  Result := OS(PyRStrip(CollapseRfc2231Value(Boundary.V)));
end;

procedure TMessage.SetBoundary(const Boundary: string);
var
  Params, NewParams: TParams;
  FoundP: Boolean;
  I, K, N: Integer;
  NewHeaders: TFields;
  Parts: TStringArray;
begin
  if not GetParamsPreserve('content-type', Params) then
    raise EHeaderParseError.Create('No Content-Type header found');
  NewParams := nil;
  N := 0;
  FoundP := False;
  for I := 0 to High(Params) do
  begin
    SetLength(NewParams, N + 1);
    if PyLower(Params[I].Name) = 'boundary' then
    begin
      NewParams[N].Name := 'boundary';
      NewParams[N].Value := PV('"' + Boundary + '"');
      FoundP := True;
    end
    else
      NewParams[N] := Params[I];
    Inc(N);
  end;
  if not FoundP then
  begin
    SetLength(NewParams, N + 1);
    NewParams[N].Name := 'boundary';
    NewParams[N].Value := PV('"' + Boundary + '"');
  end;
  NewHeaders := nil;
  SetLength(NewHeaders, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) = 'content-type' then
    begin
      Parts := nil;
      SetLength(Parts, Length(NewParams));
      for K := 0 to High(NewParams) do
        if (not NewParams[K].Value.IsTuple) and
          (NewParams[K].Value.Value = '') then
          Parts[K] := NewParams[K].Name
        else
          Parts[K] := NewParams[K].Name + '=' +
            ParamValueStr(NewParams[K].Value);
      NewHeaders[I] := Policy.HeaderStoreParse(FHeaders[I].Name,
        FVStr(JoinStr(SEMISPACE, Parts)));
    end
    else
      NewHeaders[I] := FHeaders[I];
  FHeaders := NewHeaders;
end;

function TMessage.GetContentCharset: TOptStr;
begin
  Result := GetContentCharset(ONone);
end;

function TMessage.GetContentCharset(const FailObj: TOptStr): TOptStr;
var
  P: TOptParam;
  Charset, PCharset: string;
begin
  P := GetParam('charset');
  if not P.Has then
    Exit(FailObj);
  if P.V.IsTuple then
  begin
    if P.V.Charset.Has and (P.V.Charset.S <> '') then
      PCharset := P.V.Charset.S
    else
      PCharset := 'us-ascii';
    try
      Charset := DecodeBytes(RawUnicodeEscape(P.V.Value), PCharset);
    except
      on ECodecsLookupError do
        Charset := P.V.Value;
      on ECodecsUnicodeError do
        Charset := P.V.Value;
    end;
  end
  else
    Charset := P.V.Value;
  if not CanEncode(Charset, 'us-ascii') then
    Exit(FailObj);
  Result := OS(PyLower(Charset));
end;

function TMessage.GetCharsets: TOptStrArray;
begin
  Result := GetCharsets(ONone);
end;

function TMessage.GetCharsets(const FailObj: TOptStr): TOptStrArray;
var
  Parts: TMessageArray;
  I: Integer;
begin
  Parts := Walk;
  Result := nil;
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := Parts[I].GetContentCharset(FailObj);
end;

function TMessage.GetContentDisposition: TOptStr;
var
  Value: TFieldValue;
  Rest: TOptStr;
begin
  Value := Get('content-disposition');
  if Value.IsNone then
    Exit(ONone);
  Result := OS(PyLower(SplitParam(FVText(Value), Rest)));
end;

procedure TMessage.CollectWalk(var A: TMessageArray);
var
  I: Integer;
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Self;
  if IsMultipart then
    for I := 0 to FParts.Count - 1 do
      TMessage(FParts[I]).CollectWalk(A);
end;

function TMessage.Walk: TMessageArray;
begin
  Result := nil;
  CollectWalk(Result);
end;

{ ==== feedparser.py ==== }

{ NLCRE.match: the line starts with \r\n, \r or \n }
function NLMatch(const Line: string): Boolean;
begin
  Result := (Line <> '') and (Line[1] in [#13, #10]);
end;

{ the length of NLCRE_eol.search: \r\n, \r or \n at the end, 0 if none }
function NLEolLen(const S: string): Integer;
begin
  if EndsWith(S, #13#10) then
    Result := 2
  else if (S <> '') and (S[Length(S)] in [#13, #10]) then
    Result := 1
  else
    Result := 0;
end;

{ the length of NLCRE_bol.match }
function NLBolLen(const S: string): Integer;
begin
  if StartsWith(S, #13#10) then
    Result := 2
  else if (S <> '') and (S[1] in [#13, #10]) then
    Result := 1
  else
    Result := 0;
end;

{ headerRE.match: '^(From |[\041-\071\073-\176]*:|[\t ])' }
function HeaderREMatch(const Line: string): Boolean;
var
  I: Integer;
begin
  if StartsWith(Line, 'From ') then
    Exit(True);
  I := 1;
  while (I <= Length(Line)) and (Line[I] in [#33..#57, #59..#126]) do
    Inc(I);
  if (I <= Length(Line)) and (Line[I] = ':') then
    Exit(True);
  Result := (Line <> '') and (Line[1] in [#9, ' ']);
end;

{ boundaryre.match(line) for the separator Sep:
  '(?P<sep>' + re.escape(Sep) + ')(?P<end>--)?(?P<ws>[ \t]*)
  (?P<linesep>\r\n|\r|\n)?$'; LineSep '' is None }
function BoundaryMatch(const Sep, Line: string; out IsEnd: Boolean;
  out LineSep: string): Boolean;

  function Tail(P: Integer): Boolean;
  var
    Rest: string;
  begin
    while (P <= Length(Line)) and (Line[P] in [' ', #9]) do
      Inc(P);
    Rest := Copy(Line, P, MaxInt);
    Result := (Rest = '') or (Rest = #13#10) or (Rest = #13) or
      (Rest = #10);
    if Result then
      LineSep := Rest;
  end;

var
  P: Integer;
begin
  IsEnd := False;
  LineSep := '';
  if not StartsWith(Line, Sep) then
    Exit(False);
  P := Length(Sep) + 1;
  if Copy(Line, P, 2) = '--' then
  begin
    IsEnd := True;
    if Tail(P + 2) then
      Exit(True);
    IsEnd := False;
  end;
  Result := Tail(P);
end;

{ StringIO(newline='').readlines(): split after \r\n, \r and \n }
function SplitLinesKeep(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #10 then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start + 1);
      Inc(N);
      Start := I + 1;
    end
    else if S[I] = #13 then
    begin
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start + 1);
      Inc(N);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if Start <= Length(S) then
  begin
    SetLength(Result, N + 1);
    Result[N] := Copy(S, Start, MaxInt);
  end;
end;

constructor TBufferedSubFile.Create;
begin
  inherited Create;
  FPartial := '';
  FLines := TStringList.Create;
  FHead := 0;
  FEofStack := nil;
  FClosed := False;
end;

destructor TBufferedSubFile.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TBufferedSubFile.PushEofMatcher(const Pred: TEofMatcher);
begin
  SetLength(FEofStack, Length(FEofStack) + 1);
  FEofStack[High(FEofStack)] := Pred;
end;

function TBufferedSubFile.PopEofMatcher: TEofMatcher;
begin
  if Length(FEofStack) = 0 then
    raise EPyIndexError.Create('pop from empty list');
  Result := FEofStack[High(FEofStack)];
  SetLength(FEofStack, Length(FEofStack) - 1);
end;

procedure TBufferedSubFile.Close;
begin
  PushLines(SplitLinesKeep(FPartial));
  FPartial := '';
  FClosed := True;
end;

function TBufferedSubFile.Matches(const M: TEofMatcher;
  const Line: string): Boolean;
var
  IsEnd: Boolean;
  LineSep: string;
begin
  if M.IsBoundary then
    Result := BoundaryMatch(M.Separator, Line, IsEnd, LineSep)
  else
    Result := NLMatch(Line);
end;

function TBufferedSubFile.ReadLine: string;
var
  I: Integer;
begin
  if FHead >= FLines.Count then
    Exit('');
  Result := FLines[FHead];
  Inc(FHead);
  for I := High(FEofStack) downto 0 do
    if Matches(FEofStack[I], Result) then
    begin
      UnreadLine(Result);
      Exit('');
    end;
end;

procedure TBufferedSubFile.UnreadLine(const Line: string);
begin
  if FHead > 0 then
  begin
    Dec(FHead);
    FLines[FHead] := Line;
  end
  else
    FLines.Insert(0, Line);
end;

procedure TBufferedSubFile.Push(const Data: string);
var
  Parts: TStringArray;
begin
  FPartial := FPartial + Data;
  if (Pos(#10, Data) = 0) and (Pos(#13, Data) = 0) then
    Exit;
  Parts := SplitLinesKeep(FPartial);
  FPartial := '';
  if not EndsWith(Parts[High(Parts)], #10) then
  begin
    FPartial := Parts[High(Parts)];
    SetLength(Parts, Length(Parts) - 1);
  end;
  PushLines(Parts);
end;

procedure TBufferedSubFile.PushLines(const Lines: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    FLines.Add(Lines[I]);
end;

function NLMatcher: TEofMatcher;
begin
  Result.IsBoundary := False;
  Result.Separator := '';
end;

function BoundaryMatcher(const Sep: string): TEofMatcher;
begin
  Result.IsBoundary := True;
  Result.Separator := Sep;
end;

constructor TFeedParser.Create(Factory: TMessageClass; APolicy: TPolicy);
begin
  inherited Create;
  if APolicy = nil then
    APolicy := compat32;
  Policy := APolicy;
  if Factory = nil then
  begin
    if Policy.MessageFactory = nil then
      FFactory := TMessage
    else
      FFactory := Policy.MessageFactory;
  end
  else
    FFactory := Factory;
  FInput := TBufferedSubFile.Create;
  FMsgStack := nil;
  FCur := nil;
  FLast := nil;
  FHeadersOnly := False;
  FRoot := nil;
end;

destructor TFeedParser.Destroy;
begin
  FRoot.Free;
  FInput.Free;
  inherited Destroy;
end;

procedure TFeedParser.SetHeadersOnly;
begin
  FHeadersOnly := True;
end;

procedure TFeedParser.Feed(const Data: string);
begin
  FInput.Push(Data);
end;

function TFeedParser.Close: TMessage;
begin
  FInput.Close;
  if FRoot = nil then
    ParseGen;
  Result := PopMessage;
  if Length(FMsgStack) <> 0 then
    raise EPyAssertionError.Create('');
  FRoot := nil;
  try
    if (Result.GetContentMaintype = 'multipart') and
      (not Result.IsMultipart) and (not FHeadersOnly) then
      Policy.HandleDefect(Result, EMultipartInvariantViolationDefect.Create);
  except
    Result.Free;
    raise;
  end;
end;

procedure TFeedParser.NewMessage;
var
  Msg: TMessage;
begin
  Msg := FFactory.Create(Policy);
  if (FCur <> nil) and (FCur.GetContentType = 'multipart/digest') then
    Msg.SetDefaultType('message/rfc822');
  if Length(FMsgStack) > 0 then
    FMsgStack[High(FMsgStack)].Attach(Msg)
  else
    FRoot := Msg;
  SetLength(FMsgStack, Length(FMsgStack) + 1);
  FMsgStack[High(FMsgStack)] := Msg;
  FCur := Msg;
  FLast := Msg;
end;

function TFeedParser.PopMessage: TMessage;
begin
  if Length(FMsgStack) = 0 then
    raise EPyIndexError.Create('pop from empty list');
  Result := FMsgStack[High(FMsgStack)];
  SetLength(FMsgStack, Length(FMsgStack) - 1);
  if Length(FMsgStack) > 0 then
    FCur := FMsgStack[High(FMsgStack)]
  else
    FCur := nil;
end;

procedure AppendLine(var A: TStringArray; const Line: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Line;
end;

procedure TFeedParser.ParseGen;
var
  Headers, Lines, PreambleL, EpilogueL: TStringArray;
  Line, Boundary, Separator, LineSep, LastLine, Payload: string;
  B: TOptStr;
  CapturingPreamble, CloseBoundarySeen, IsEnd: Boolean;
  BLineSep, Dummy: string;
  N: Integer;
begin
  NewMessage;
  Headers := nil;
  while True do
  begin
    Line := FInput.ReadLine;
    if Line = '' then
      Break;
    if not HeaderREMatch(Line) then
    begin
      if not NLMatch(Line) then
      begin
        Policy.HandleDefect(FCur, EMissingHeaderBodySeparatorDefect.Create);
        FInput.UnreadLine(Line);
      end;
      Break;
    end;
    AppendLine(Headers, Line);
  end;
  ParseHeaders(Headers);
  if FHeadersOnly then
  begin
    Lines := nil;
    while True do
    begin
      Line := FInput.ReadLine;
      if Line = '' then
        Break;
      AppendLine(Lines, Line);
    end;
    FCur.SetPayload(OS(JoinStr('', Lines)));
    Exit;
  end;
  if FCur.GetContentType = 'message/delivery-status' then
  begin
    while True do
    begin
      FInput.PushEofMatcher(NLMatcher);
      ParseGen;
      PopMessage;
      FInput.PopEofMatcher;
      FInput.ReadLine;
      Line := FInput.ReadLine;
      if Line = '' then
        Break;
      FInput.UnreadLine(Line);
    end;
    Exit;
  end;
  if FCur.GetContentMaintype = 'message' then
  begin
    ParseGen;
    PopMessage;
    Exit;
  end;
  if FCur.GetContentMaintype = 'multipart' then
  begin
    B := FCur.GetBoundary;
    if not B.Has then
    begin
      Policy.HandleDefect(FCur, ENoBoundaryInMultipartDefect.Create);
      Lines := nil;
      while True do
      begin
        Line := FInput.ReadLine;
        if Line = '' then
          Break;
        AppendLine(Lines, Line);
      end;
      FCur.SetPayload(OS(JoinStr('', Lines)));
      Exit;
    end;
    Boundary := B.S;
    Dummy := PyLower(FVText(FCur.Get('content-transfer-encoding',
      FVStr('8bit'))));
    if (Dummy <> '7bit') and (Dummy <> '8bit') and (Dummy <> 'binary') then
      Policy.HandleDefect(FCur,
        EInvalidMultipartContentTransferEncodingDefect.Create);
    Separator := '--' + Boundary;
    CapturingPreamble := True;
    PreambleL := nil;
    LineSep := '';
    CloseBoundarySeen := False;
    while True do
    begin
      Line := FInput.ReadLine;
      if Line = '' then
        Break;
      if BoundaryMatch(Separator, Line, IsEnd, BLineSep) then
      begin
        if IsEnd then
        begin
          CloseBoundarySeen := True;
          LineSep := BLineSep;
          Break;
        end;
        if CapturingPreamble then
        begin
          if Length(PreambleL) > 0 then
          begin
            LastLine := PreambleL[High(PreambleL)];
            N := NLEolLen(LastLine);
            if N > 0 then
              PreambleL[High(PreambleL)] := Copy(LastLine, 1,
                Length(LastLine) - N);
            FCur.Preamble := OS(JoinStr('', PreambleL));
          end;
          CapturingPreamble := False;
          FInput.UnreadLine(Line);
          Continue;
        end;
        while True do
        begin
          Line := FInput.ReadLine;
          if not BoundaryMatch(Separator, Line, IsEnd, BLineSep) then
          begin
            FInput.UnreadLine(Line);
            Break;
          end;
        end;
        FInput.PushEofMatcher(BoundaryMatcher(Separator));
        ParseGen;
        if FLast.GetContentMaintype = 'multipart' then
        begin
          if FLast.Epilogue.Has then
          begin
            if FLast.Epilogue.S = '' then
              FLast.Epilogue := ONone
            else
            begin
              N := NLEolLen(FLast.Epilogue.S);
              if N > 0 then
                FLast.Epilogue := OS(Copy(FLast.Epilogue.S, 1,
                  Length(FLast.Epilogue.S) - N));
            end;
          end;
        end
        else
        begin
          if FLast.FPayloadKind = pkStr then
          begin
            Payload := FLast.FPayload;
            N := NLEolLen(Payload);
            if N > 0 then
              FLast.FPayload := Copy(Payload, 1, Length(Payload) - N);
          end;
        end;
        FInput.PopEofMatcher;
        PopMessage;
        FLast := FCur;
      end
      else
      begin
        if not CapturingPreamble then
          raise EPyAssertionError.Create('');
        AppendLine(PreambleL, Line);
      end;
    end;
    if CapturingPreamble then
    begin
      Policy.HandleDefect(FCur, EStartBoundaryNotFoundDefect.Create);
      FCur.SetPayload(OS(JoinStr('', PreambleL)));
      while FInput.ReadLine <> '' do
        ;
      FCur.Epilogue := OS('');
      Exit;
    end;
    if not CloseBoundarySeen then
    begin
      Policy.HandleDefect(FCur, ECloseBoundaryNotFoundDefect.Create);
      Exit;
    end;
    EpilogueL := nil;
    if LineSep <> '' then
      AppendLine(EpilogueL, '');
    while True do
    begin
      Line := FInput.ReadLine;
      if Line = '' then
        Break;
      AppendLine(EpilogueL, Line);
    end;
    if Length(EpilogueL) > 0 then
    begin
      N := NLBolLen(EpilogueL[0]);
      if N > 0 then
        EpilogueL[0] := Copy(EpilogueL[0], N + 1, MaxInt);
    end;
    FCur.Epilogue := OS(JoinStr('', EpilogueL));
    Exit;
  end;
  Lines := nil;
  while True do
  begin
    Line := FInput.ReadLine;
    if Line = '' then
      Break;
    AppendLine(Lines, Line);
  end;
  FCur.SetPayload(OS(JoinStr('', Lines)));
end;

procedure TFeedParser.ParseHeaders(const Lines: TStringArray);
var
  LastHeader, Line: string;
  LastValue: TStringArray;
  LineNo, I, N: Integer;
begin
  LastHeader := '';
  LastValue := nil;
  for LineNo := 0 to High(Lines) do
  begin
    Line := Lines[LineNo];
    if Line[1] in [' ', #9] then
    begin
      if LastHeader = '' then
      begin
        Policy.HandleDefect(FCur,
          EFirstHeaderLineIsContinuationDefect.Create(Line));
        Continue;
      end;
      AppendLine(LastValue, Line);
      Continue;
    end;
    if LastHeader <> '' then
    begin
      with Policy.HeaderSourceParse(LastValue) do
        FCur.SetRaw(Name, Value);
      LastHeader := '';
      LastValue := nil;
    end;
    if StartsWith(Line, 'From ') then
    begin
      if LineNo = 0 then
      begin
        N := NLEolLen(Line);
        if N > 0 then
          Line := Copy(Line, 1, Length(Line) - N);
        FCur.SetUnixFrom(OS(Line));
        Continue;
      end
      else if LineNo = High(Lines) then
      begin
        FInput.UnreadLine(Line);
        Exit;
      end
      else
      begin
        FCur.Defects.Add(EMisplacedEnvelopeHeaderDefect.Create(Line));
        Continue;
      end;
    end;
    I := Pos(':', Line) - 1;
    if I = 0 then
    begin
      FCur.Defects.Add(EInvalidHeaderDefect.Create('Missing header name.'));
      Continue;
    end;
    if I < 0 then
      raise EPyAssertionError.Create(
        '_parse_headers fed line with no : and no leading WS');
    LastHeader := Copy(Line, 1, I);
    LastValue := nil;
    AppendLine(LastValue, Line);
  end;
  if LastHeader <> '' then
    with Policy.HeaderSourceParse(LastValue) do
      FCur.SetRaw(Name, Value);
end;

procedure TBytesFeedParser.FeedBytes(const Data: RawByteString);
begin
  Feed(DecodeBytes(Data, 'ascii', 'surrogateescape'));
end;

{ ==== parser.py ==== }

function ReadAll(Fp: TStream): RawByteString;
var
  Buf: array[0..8191] of Byte;
  N, Old: Integer;
begin
  Result := '';
  repeat
    N := Fp.Read(Buf, SizeOf(Buf));
    if N > 0 then
    begin
      Old := Length(Result);
      SetLength(Result, Old + N);
      Move(Buf, Result[Old + 1], N);
    end;
  until N <= 0;
end;

constructor TParser.Create(AClass: TMessageClass; APolicy: TPolicy);
begin
  inherited Create;
  FClass := AClass;
  if APolicy = nil then
    APolicy := compat32;
  Policy := APolicy;
end;

function TParser.Parse(Fp: TStream; HeadersOnly: Boolean): TMessage;
var
  FeedParser: TFeedParser;
  Data: string;
begin
  FeedParser := TFeedParser.Create(FClass, Policy);
  try
    if HeadersOnly then
      FeedParser.SetHeadersOnly;
    Data := ReadAll(Fp);
    if Data <> '' then
      FeedParser.Feed(Data);
    Result := FeedParser.Close;
  finally
    FeedParser.Free;
  end;
end;

function TParser.ParseStr(const Text: string;
  HeadersOnly: Boolean): TMessage;
var
  Fp: TStringStream;
begin
  Fp := TStringStream.Create(Text);
  try
    Result := Parse(Fp, HeadersOnly);
  finally
    Fp.Free;
  end;
end;

function THeaderParser.Parse(Fp: TStream; HeadersOnly: Boolean): TMessage;
begin
  Result := inherited Parse(Fp, True);
end;

function THeaderParser.ParseStr(const Text: string;
  HeadersOnly: Boolean): TMessage;
begin
  Result := inherited ParseStr(Text, True);
end;

constructor TBytesParser.Create(AClass: TMessageClass; APolicy: TPolicy);
begin
  inherited Create;
  FParser := TParser.Create(AClass, APolicy);
end;

destructor TBytesParser.Destroy;
begin
  FParser.Free;
  inherited Destroy;
end;

function TBytesParser.Parse(Fp: TStream; HeadersOnly: Boolean): TMessage;
begin
  Result := FParser.ParseStr(DecodeBytes(ReadAll(Fp), 'ascii',
    'surrogateescape'), HeadersOnly);
end;

function TBytesParser.ParseBytes(const Text: RawByteString;
  HeadersOnly: Boolean): TMessage;
begin
  Result := FParser.ParseStr(DecodeBytes(Text, 'ascii', 'surrogateescape'),
    HeadersOnly);
end;

function TBytesHeaderParser.Parse(Fp: TStream; HeadersOnly: Boolean):
  TMessage;
begin
  Result := inherited Parse(Fp, True);
end;

function TBytesHeaderParser.ParseBytes(const Text: RawByteString;
  HeadersOnly: Boolean): TMessage;
begin
  Result := inherited ParseBytes(Text, True);
end;

function MessageFromString(const S: string; AClass: TMessageClass;
  APolicy: TPolicy): TMessage;
var
  P: TParser;
begin
  P := TParser.Create(AClass, APolicy);
  try
    Result := P.ParseStr(S);
  finally
    P.Free;
  end;
end;

function MessageFromBytes(const S: RawByteString; AClass: TMessageClass;
  APolicy: TPolicy): TMessage;
var
  P: TBytesParser;
begin
  P := TBytesParser.Create(AClass, APolicy);
  try
    Result := P.ParseBytes(S);
  finally
    P.Free;
  end;
end;

function MessageFromFile(Fp: TStream; AClass: TMessageClass;
  APolicy: TPolicy): TMessage;
var
  P: TParser;
begin
  P := TParser.Create(AClass, APolicy);
  try
    Result := P.Parse(Fp);
  finally
    P.Free;
  end;
end;

function MessageFromBinaryFile(Fp: TStream; AClass: TMessageClass;
  APolicy: TPolicy): TMessage;
var
  P: TBytesParser;
begin
  P := TBytesParser.Create(AClass, APolicy);
  try
    Result := P.Parse(Fp);
  finally
    P.Free;
  end;
end;

{ ==== generator.py ==== }

const
  DECODED_FMT = '[Non-text (%(type)s) part of message omitted, ' +
    'filename %(filename)s]';

var
  BoundaryRandState: QWord = 0;

{ random.randrange(sys.maxsize), from a SplitMix64 generator seeded from
  the clock }
{$PUSH}{$Q-}{$R-}
function RandomToken: Int64;
var
  Z: QWord;
begin
  if BoundaryRandState = 0 then
    BoundaryRandState := QWord(Trunc(Now * 86400000.0)) xor
      (QWord(GetProcessID) shl 32) or 1;
  repeat
    BoundaryRandState := BoundaryRandState + QWord($9E3779B97F4A7C15);
    Z := BoundaryRandState;
    Z := (Z xor (Z shr 30)) * QWord($BF58476D1CE4E5B9);
    Z := (Z xor (Z shr 27)) * QWord($94D049BB133111EB);
    Z := Z xor (Z shr 31);
    Z := Z shr 1;
  until Z < QWord(High(Int64));
  Result := Int64(Z);
end;
{$POP}

{ time.ctime(time.time()) }
function CTimeNow: string;
const
  Days: array[1..7] of string = ('Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri',
    'Sat');
  Months: array[1..12] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
var
  T: TDateTime;
  Y, Mo, D, H, Mi, S, Ms: Word;
begin
  T := Now;
  DecodeDate(T, Y, Mo, D);
  DecodeTime(T, H, Mi, S, Ms);
  Result := Format('%s %s %2d %.2d:%.2d:%.2d %d', [Days[DayOfWeek(T)],
    Months[Mo], D, H, Mi, S, Y]);
end;

{ NLCRE.split }
function SplitNL(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] in [#13, #10] then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      if (S[I] = #13) and (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end;
    Inc(I);
  end;
  SetLength(Result, N + 1);
  Result[N] := Copy(S, Start, MaxInt);
end;

{ fcre.sub('>From ', s), fcre = re.compile(r'^From ', re.MULTILINE) }
function MangleFrom(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if ((I = 1) or (S[I - 1] = #10)) and (Copy(S, I, 5) = 'From ') then
    begin
      Result := Result + '>From ';
      Inc(I, 5);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

{ NEWLINE_WITHOUT_FWSP.search(s) }
function NewlineWithoutFwsp(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) - 1 do
  begin
    if (S[I] = #13) and (S[I + 1] = #10) then
    begin
      if (I + 2 <= Length(S)) and not (S[I + 2] in [' ', #9]) then
        Exit(True);
    end
    else if S[I] = #13 then
    begin
      if not (S[I + 1] in [' ', #10, #9]) then
        Exit(True);
    end
    else if S[I] = #10 then
    begin
      if not (S[I + 1] in [' ', #9]) then
        Exit(True);
    end;
  end;
  Result := False;
end;

function RemoveSuffix(const S, Suffix: string): string;
begin
  if (Suffix <> '') and EndsWith(S, Suffix) then
    Result := Copy(S, 1, Length(S) - Length(Suffix))
  else
    Result := S;
end;

constructor TGenerator.Create(OutFp: TStream; MangleFrom: TMangle;
  AMaxHeaderLen: Integer; APolicy: TPolicy);
begin
  inherited Create;
  FOwnedPolicies := TObjectList.Create(True);
  if MangleFrom = mfNone then
  begin
    if APolicy = nil then
      FMangleFrom := True
    else
      FMangleFrom := APolicy.MangleFrom;
  end
  else
    FMangleFrom := MangleFrom = mfTrue;
  FFp := OutFp;
  MaxHeaderLen := AMaxHeaderLen;
  Policy := APolicy;
end;

destructor TGenerator.Destroy;
begin
  FOwnedPolicies.Free;
  inherited Destroy;
end;

function TGenerator.OwnPolicy(P: TPolicy): TPolicy;
begin
  FOwnedPolicies.Add(P);
  Result := P;
end;

procedure TGenerator.WriteRaw(const B: RawByteString);
begin
  if B <> '' then
    FFp.WriteBuffer(B[1], Length(B));
end;

procedure TGenerator.Write(const S: string);
begin
  WriteRaw(S);
end;

procedure TGenerator.Flatten(Msg: TMessage; UnixFrom: Boolean);
begin
  FlattenOpt(Msg, UnixFrom, ONone);
end;

procedure TGenerator.Flatten(Msg: TMessage; UnixFrom: Boolean;
  const Linesep: string);
begin
  FlattenOpt(Msg, UnixFrom, OS(Linesep));
end;

procedure TGenerator.FlattenOpt(Msg: TMessage; UnixFrom: Boolean;
  const Linesep: TOptStr);
var
  P, OldGenPolicy, OldMsgPolicy: TPolicy;
  Mark: Integer;
  UFrom: TOptStr;
begin
  Mark := FOwnedPolicies.Count;
  try
    if Policy = nil then
      P := Msg.Policy
    else
      P := Policy;
    if Linesep.Has then
      P := OwnPolicy(P.Clone(['linesep', Linesep.S]));
    if MaxHeaderLen >= 0 then
      P := OwnPolicy(P.Clone(['max_line_length', IntToStr(MaxHeaderLen)]));
    FNL := P.Linesep;
    FEncodedNL := Encode(FNL);
    FEmpty := '';
    FEncodedEmpty := Encode(FEmpty);
    OldGenPolicy := Policy;
    OldMsgPolicy := Msg.Policy;
    try
      Policy := P;
      Msg.Policy := P;
      if UnixFrom then
      begin
        UFrom := Msg.GetUnixFrom;
        if (not UFrom.Has) or (UFrom.S = '') then
          UFrom := OS('From nobody ' + CTimeNow);
        Write(UFrom.S + FNL);
      end;
      WriteMsg(Msg);
    finally
      Policy := OldGenPolicy;
      Msg.Policy := OldMsgPolicy;
    end;
  finally
    while FOwnedPolicies.Count > Mark do
      FOwnedPolicies.Delete(FOwnedPolicies.Count - 1);
  end;
end;

function TGenerator.Clone(Fp: TStream): TGenerator;
var
  M: TMangle;
begin
  if FMangleFrom then
    M := mfTrue
  else
    M := mfFalse;
  Result := TGeneratorClass(ClassType).Create(Fp, M, -1, Policy);
end;

function TGenerator.NewBuffer: TMemoryStream;
begin
  Result := TMemoryStream.Create;
end;

function TGenerator.Encode(const S: string): RawByteString;
begin
  Result := S;
end;

procedure TGenerator.WriteLines(const Lines: string);
var
  L: TStringArray;
  I: Integer;
begin
  if Lines = '' then
    Exit;
  L := SplitNL(Lines);
  for I := 0 to High(L) - 1 do
  begin
    Write(L[I]);
    Write(FNL);
  end;
  if L[High(L)] <> '' then
    Write(L[High(L)]);
end;

procedure TGenerator.WriteMsg(Msg: TMessage);
var
  OldFp: TStream;
  Sfp: TMemoryStream;
  MungeCte: Boolean;
  Munge: array[0..1] of TFieldValue;
  Copied: TMessage;
begin
  OldFp := FFp;
  Copied := nil;
  Sfp := NewBuffer;
  try
    try
      FHasMungeCte := False;
      FFp := Sfp;
      DispatchMsg(Msg);
    finally
      FFp := OldFp;
      MungeCte := FHasMungeCte;
      Munge[0] := FMungeCte[0];
      Munge[1] := FMungeCte[1];
      FHasMungeCte := False;
      FMungeCte[0] := FVNone;
      FMungeCte[1] := FVNone;
    end;
    if MungeCte then
    begin
      Copied := Msg.DeepCopy;
      Msg := Copied;
      if Msg.Get('content-transfer-encoding').IsNone then
        Msg.SetItem('Content-Transfer-Encoding', Munge[0])
      else
        Msg.ReplaceHeader('content-transfer-encoding', Munge[0]);
      Msg.ReplaceHeader('content-type', Munge[1]);
    end;
    WriteHeaders(Msg);
    WriteRaw(StreamText(Sfp));
  finally
    Sfp.Free;
    Copied.Free;
  end;
end;

procedure TGenerator.DispatchMsg(Msg: TMessage);

  function Handle(const Name: string): Boolean;
  begin
    Result := True;
    if Name = 'text' then
      HandleText(Msg)
    else if Name = 'multipart' then
      HandleMultipart(Msg)
    else if Name = 'multipart_signed' then
      HandleMultipartSigned(Msg)
    else if Name = 'message_delivery_status' then
      HandleMessageDeliveryStatus(Msg)
    else if Name = 'message' then
      HandleMessage(Msg)
    else
      Result := False;
  end;

var
  Main, Sub, Specific, Generic: string;
begin
  Main := Msg.GetContentMaintype;
  Sub := Msg.GetContentSubtype;
  Specific := StringReplace(Main + '_' + Sub, '-', '_', [rfReplaceAll]);
  if Handle(Specific) then
    Exit;
  Generic := StringReplace(Main, '-', '_', [rfReplaceAll]);
  if Handle(Generic) then
    Exit;
  WriteBody(Msg);
end;

procedure TGenerator.WriteHeaders(Msg: TMessage);
var
  Fields: TFields;
  I: Integer;
  Folded: string;
begin
  Fields := Msg.RawItems;
  for I := 0 to High(Fields) do
  begin
    Folded := Policy.Fold(Fields[I].Name, Fields[I].Value);
    if Policy.VerifyGeneratedHeaders then
    begin
      if not EndsWith(Folded, Policy.Linesep) then
        raise EHeaderWriteError.Create('folded header does not end with ' +
          PythonReprStr(Policy.Linesep) + ': ' + PythonReprStr(Folded));
      if NewlineWithoutFwsp(RemoveSuffix(Folded, Policy.Linesep)) then
        raise EHeaderWriteError.Create('folded header contains newline: ' +
          PythonReprStr(Folded));
    end;
    Write(Folded);
  end;
  Write(FNL);
end;

procedure TGenerator.HandleText(Msg: TMessage);
var
  Payload: TOptStr;
  Charset: TOptParam;
  Copied: TMessage;
begin
  if Msg.FPayloadKind = pkList then
    raise EPyTypeError.Create('string payload expected: <class ''list''>');
  Payload := Msg.GetPayload;
  if not Payload.Has then
    Exit;
  Copied := nil;
  try
    if HasSurrogates(Msg.FPayload) then
    begin
      Charset := Msg.GetParam('charset');
      if Charset.Has then
      begin
        if Charset.V.IsTuple then
          raise EPyTypeError.Create('decoding to str: need a bytes-like ' +
            'object, tuple found');
        Copied := Msg.DeepCopy;
        Msg := Copied;
        Msg.DelItem('content-transfer-encoding');
        Msg.SetPayload(Msg.RawPayload, Charset.V.Value);
        Payload := Msg.GetPayload;
        FHasMungeCte := True;
        FMungeCte[0] := Msg.Get('content-transfer-encoding');
        FMungeCte[1] := Msg.Get('content-type');
      end;
    end;
    if FMangleFrom then
      Payload.S := MangleFrom(Payload.S);
    WriteLines(Payload.S);
  finally
    Copied.Free;
  end;
end;

procedure TGenerator.WriteBody(Msg: TMessage);
begin
  HandleText(Msg);
end;

procedure TGenerator.HandleMultipart(Msg: TMessage);
var
  MsgTexts: TStringArray;
  I: Integer;
  S: TMemoryStream;
  G: TGenerator;
  Boundary: TOptStr;
  B: string;
  Text: string;
begin
  MsgTexts := nil;
  if Msg.FPayloadKind = pkStr then
  begin
    Write(Msg.FPayload);
    Exit;
  end;
  SetLength(MsgTexts, Msg.PartCount);
  for I := 0 to Msg.PartCount - 1 do
  begin
    S := NewBuffer;
    try
      G := Clone(S);
      try
        G.Flatten(Msg.GetPayloadItem(I), False, FNL);
      finally
        G.Free;
      end;
      MsgTexts[I] := StreamText(S);
    finally
      S.Free;
    end;
  end;
  Boundary := Msg.GetBoundary;
  if (not Boundary.Has) or (Boundary.S = '') then
  begin
    B := MakeBoundary(OS(JoinStr(FEncodedNL, MsgTexts)));
    Msg.SetBoundary(B);
  end
  else
    B := Boundary.S;
  if Msg.Preamble.Has then
  begin
    if FMangleFrom then
      Text := MangleFrom(Msg.Preamble.S)
    else
      Text := Msg.Preamble.S;
    WriteLines(Text);
    Write(FNL);
  end;
  Write('--' + B + FNL);
  if Length(MsgTexts) > 0 then
    WriteRaw(MsgTexts[0]);
  for I := 1 to High(MsgTexts) do
  begin
    Write(FNL + '--' + B + FNL);
    WriteRaw(MsgTexts[I]);
  end;
  Write(FNL + '--' + B + '--' + FNL);
  if Msg.Epilogue.Has then
  begin
    if FMangleFrom then
      Text := MangleFrom(Msg.Epilogue.S)
    else
      Text := Msg.Epilogue.S;
    WriteLines(Text);
  end;
end;

procedure TGenerator.HandleMultipartSigned(Msg: TMessage);
var
  P, C: TPolicy;
begin
  P := Policy;
  C := P.Clone(['max_line_length', '0']);
  Policy := C;
  try
    HandleMultipart(Msg);
  finally
    Policy := P;
    C.Free;
  end;
end;

procedure TGenerator.HandleMessageDeliveryStatus(Msg: TMessage);
var
  Blocks, Lines: TStringArray;
  I: Integer;
  S: TMemoryStream;
  G: TGenerator;
  Text: RawByteString;
begin
  Blocks := nil;
  if Msg.FPayloadKind <> pkList then
    raise EPyTypeError.Create('the payload of a message/delivery-status ' +
      'is not a list');
  SetLength(Blocks, Msg.PartCount);
  for I := 0 to Msg.PartCount - 1 do
  begin
    S := NewBuffer;
    try
      G := Clone(S);
      try
        G.Flatten(Msg.GetPayloadItem(I), False, FNL);
      finally
        G.Free;
      end;
      Text := StreamText(S);
    finally
      S.Free;
    end;
    Lines := PySplitSep(Text, FEncodedNL);
    if (Length(Lines) > 0) and (Lines[High(Lines)] = FEncodedEmpty) then
      Blocks[I] := JoinStr(FEncodedNL, Copy(Lines, 0, High(Lines)))
    else
      Blocks[I] := Text;
  end;
  WriteRaw(JoinStr(FEncodedNL, Blocks));
end;

procedure TGenerator.HandleMessage(Msg: TMessage);
var
  S: TMemoryStream;
  G: TGenerator;
  Payload: RawByteString;
begin
  S := NewBuffer;
  try
    G := Clone(S);
    try
      if Msg.FPayloadKind = pkList then
      begin
        G.Flatten(Msg.GetPayloadItem(0), False, FNL);
        Payload := StreamText(S);
      end
      else if Msg.FPayloadKind = pkStr then
        Payload := Encode(Msg.FPayload)
      else if Self is TBytesGenerator then
        raise EPyAttributeError.Create(
          '''NoneType'' object has no attribute ''encode''')
      else
        raise EPyTypeError.Create(
          'string argument expected, got ''NoneType''');
    finally
      G.Free;
    end;
  finally
    S.Free;
  end;
  WriteRaw(Payload);
end;

class function TGenerator.MakeBoundary(const Text: TOptStr): string;
var
  Boundary, B: string;
  Counter, I: Integer;
  Lines: TStringArray;
  Found: Boolean;
begin
  Boundary := StringOfChar('=', 15) + Format('%.19d', [RandomToken]) + '==';
  if not Text.Has then
    Exit(Boundary);
  B := Boundary;
  Counter := 0;
  Lines := PySplitSep(Text.S, #10);
  while True do
  begin
    { cre = re.compile('^--' + re.escape(b) + '(--)?$', re.MULTILINE) }
    Found := False;
    for I := 0 to High(Lines) do
      if (Lines[I] = '--' + B) or (Lines[I] = '--' + B + '--') then
      begin
        Found := True;
        Break;
      end;
    if not Found then
      Break;
    B := Boundary + '.' + IntToStr(Counter);
    Inc(Counter);
  end;
  Result := B;
end;

procedure TBytesGenerator.Write(const S: string);
begin
  WriteRaw(EncodeStr(S, 'ascii', 'surrogateescape'));
end;

function TBytesGenerator.Encode(const S: string): RawByteString;
begin
  Result := EncodeStr(S, 'ascii');
end;

procedure TBytesGenerator.WriteHeaders(Msg: TMessage);
var
  Fields: TFields;
  I: Integer;
  Folded, LS: RawByteString;
begin
  Fields := Msg.RawItems;
  for I := 0 to High(Fields) do
  begin
    Folded := Policy.FoldBinary(Fields[I].Name, Fields[I].Value);
    if Policy.VerifyGeneratedHeaders then
    begin
      LS := EncodeStr(Policy.Linesep, 'utf-8');
      if not EndsWith(Folded, LS) then
        raise EHeaderWriteError.Create('folded header does not end with ' +
          PythonReprBytes(LS) + ': ' + PythonReprBytes(Folded));
      if NewlineWithoutFwsp(RemoveSuffix(Folded, LS)) then
        raise EHeaderWriteError.Create('folded header contains newline: ' +
          PythonReprBytes(Folded));
    end;
    WriteRaw(Folded);
  end;
  Write(FNL);
end;

procedure TBytesGenerator.HandleText(Msg: TMessage);
begin
  if Msg.FPayloadKind = pkNone then
    Exit;
  if Msg.FPayloadKind = pkList then
    raise EPyAttributeError.Create(
      '''list'' object has no attribute ''encode''');
  if HasSurrogates(Msg.FPayload) and (Policy.CteType <> '7bit') then
  begin
    if FMangleFrom then
      Msg.FPayload := MangleFrom(Msg.FPayload);
    WriteLines(Msg.FPayload);
  end
  else
    inherited HandleText(Msg);
end;

constructor TDecodedGenerator.Create(OutFp: TStream; MangleFrom: TMangle;
  AMaxHeaderLen: Integer; APolicy: TPolicy);
begin
  inherited Create(OutFp, MangleFrom, AMaxHeaderLen, APolicy);
  FFmt := DECODED_FMT;
end;

constructor TDecodedGenerator.CreateFmt(OutFp: TStream; MangleFrom: TMangle;
  AMaxHeaderLen: Integer; const Fmt: string; APolicy: TPolicy);
begin
  Create(OutFp, MangleFrom, AMaxHeaderLen, APolicy);
  if Fmt <> '' then
    FFmt := Fmt;
end;

{ fmt % mapping, for the %(key)s, %(key)r and %% of the format }
function FormatMapping(const Fmt: string; const Keys,
  Values: array of string): string;
var
  I, J, K: Integer;
  Key: string;
  Found: Boolean;
begin
  Result := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    if Fmt[I] <> '%' then
    begin
      Result := Result + Fmt[I];
      Inc(I);
      Continue;
    end;
    if (I < Length(Fmt)) and (Fmt[I + 1] = '%') then
    begin
      Result := Result + '%';
      Inc(I, 2);
      Continue;
    end;
    if (I >= Length(Fmt)) or (Fmt[I + 1] <> '(') then
      raise EPyTypeError.Create('format requires a mapping');
    J := I + 2;
    while (J <= Length(Fmt)) and (Fmt[J] <> ')') do
      Inc(J);
    if J > Length(Fmt) then
      raise EPyValueError.Create('incomplete format key');
    Key := Copy(Fmt, I + 2, J - I - 2);
    Found := False;
    for K := 0 to High(Keys) do
      if Keys[K] = Key then
      begin
        Found := True;
        Break;
      end;
    if not Found then
      raise EPyKeyError.Create(PythonReprStr(Key));
    if J + 1 > Length(Fmt) then
      raise EPyValueError.Create('incomplete format');
    case Fmt[J + 1] of
      's': Result := Result + Values[K];
      'r': Result := Result + PythonReprStr(Values[K]);
      'd', 'i', 'u':
        raise EPyTypeError.CreateFmt(
          '%%%s format: a real number is required, not str', [Fmt[J + 1]]);
      'c':
        if CpLen(Values[K]) = 1 then
          Result := Result + Values[K]
        else
          raise EPyTypeError.Create('%c requires int or char');
      'o', 'x', 'X':
        raise EPyTypeError.CreateFmt(
          '%%%s format: an integer is required, not str', [Fmt[J + 1]]);
      'e', 'E', 'f', 'F', 'g', 'G':
        raise EPyTypeError.Create('must be real number, not str');
    else
      raise EPyValueError.CreateFmt(
        'unsupported format character ''%s'' (0x%x) at index %d',
        [Fmt[J + 1], Ord(Fmt[J + 1]), J]);
    end;
    I := J + 2;
  end;
end;

procedure TDecodedGenerator.DispatchMsg(Msg: TMessage);
var
  Parts: TMessageArray;
  I: Integer;
  Part: TMessage;
  Maintype: string;
begin
  Parts := Msg.Walk;
  for I := 0 to High(Parts) do
  begin
    Part := Parts[I];
    Maintype := Part.GetContentMaintype;
    if Maintype = 'text' then
    begin
      if Part.FPayloadKind = pkList then
        raise EPyTypeError.Create('a text part with a list payload');
      Write(OptStrText(Part.GetPayload));
      Write(#10);
    end
    else if Maintype = 'multipart' then
      { skip }
    else
    begin
      Write(FormatMapping(FFmt, ['type', 'maintype', 'subtype', 'filename',
        'description', 'encoding'], [Part.GetContentType,
        Part.GetContentMaintype, Part.GetContentSubtype,
        Part.GetFilename(OS('[no filename]')).S,
        FVText(Part.Get('Content-Description',
          FVStr('[no description]'))),
        FVText(Part.Get('Content-Transfer-Encoding',
          FVStr('[no encoding]')))]));
      Write(#10);
    end;
  end;
end;

{ ==== iterators.py ==== }

function BodyLineIterator(Msg: TMessage; Decode: Boolean): TStringArray;
var
  Parts: TMessageArray;
  I, K: Integer;
  P: TOptStr;
  L: TStringArray;
begin
  Result := nil;
  Parts := Msg.Walk;
  for I := 0 to High(Parts) do
  begin
    if Decode or Parts[I].IsMultipart then
      Continue;
    P := Parts[I].GetPayload;
    if not P.Has then
      Continue;
    { StringIO(payload): lines end after \n }
    L := PySplitSep(P.S, #10);
    for K := 0 to High(L) do
      if K < High(L) then
        AppendLine(Result, L[K] + #10)
      else if L[K] <> '' then
        AppendLine(Result, L[K]);
  end;
end;

function TypedSubpartIterator(Msg: TMessage; const Maintype,
  Subtype: string): TMessageArray;
var
  Parts: TMessageArray;
  I: Integer;
begin
  Result := nil;
  Parts := Msg.Walk;
  for I := 0 to High(Parts) do
    if Parts[I].GetContentMaintype = Maintype then
      if (Subtype = '') or (Parts[I].GetContentSubtype = Subtype) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Parts[I];
      end;
end;

function Structure(Msg: TMessage; Level: Integer;
  IncludeDefault: Boolean): string;
var
  I: Integer;
begin
  Result := StringOfChar(' ', Level * 4) + Msg.GetContentType;
  if IncludeDefault then
    Result := Result + ' [' + Msg.GetDefaultType + ']' + #10
  else
    Result := Result + #10;
  if Msg.IsMultipart then
    for I := 0 to Msg.PartCount - 1 do
      Result := Result + Structure(Msg.GetPayloadItem(I), Level + 1,
        IncludeDefault);
end;

{ ==== encoders.py ==== }

{ base64.encodebytes }
function EncodeBytesB64(const S: RawByteString): RawByteString;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    Result := Result + BytesToRaw(B2aBase64(BytesOf(Copy(S, I, 57)), True));
    Inc(I, 57);
  end;
end;

procedure EncodeBase64(Msg: TMessage);
var
  Orig: TOptStr;
begin
  Orig := Msg.GetPayloadDecoded;
  if not Orig.Has then
    raise EPyTypeError.Create('expected bytes-like object, not NoneType');
  Msg.SetPayload(OS(EncodeBytesB64(Orig.S)));
  Msg.SetItem('Content-Transfer-Encoding', 'base64');
end;

procedure EncodeQuopri(Msg: TMessage);
var
  Orig: TOptStr;
  Enc: RawByteString;
begin
  Orig := Msg.GetPayloadDecoded;
  if not Orig.Has then
    raise EPyTypeError.Create('a bytes-like object is required, not ' +
      '''NoneType''');
  Enc := BytesToRaw(Quopri.EncodeString(BytesOf(Orig.S), True));
  Enc := StringReplace(Enc, ' ', '=20', [rfReplaceAll]);
  Msg.SetPayloadBytes(Enc);
  Msg.SetItem('Content-Transfer-Encoding', 'quoted-printable');
end;

procedure Encode7or8bit(Msg: TMessage);
var
  Orig: TOptStr;
begin
  Orig := Msg.GetPayloadDecoded;
  if not Orig.Has then
  begin
    Msg.SetItem('Content-Transfer-Encoding', '7bit');
    Exit;
  end;
  try
    DecodeBytes(Orig.S, 'ascii');
    Msg.SetItem('Content-Transfer-Encoding', '7bit');
  except
    on ECodecsUnicodeError do
      Msg.SetItem('Content-Transfer-Encoding', '8bit');
  end;
end;

procedure EncodeNoop(Msg: TMessage);
begin
end;

initialization
  InitCharsets;
  InitQuopri;
  USASCII := TCharset.Create('us-ascii');
  UTF8 := TCharset.Create('utf-8');
  compat32 := TCompat32.Create;

finalization
  compat32.Free;
  USASCII.Free;
  UTF8.Free;
  ALIASES.Free;
  CODEC_MAP.Free;
  CODEC_NONE.Free;
end.
