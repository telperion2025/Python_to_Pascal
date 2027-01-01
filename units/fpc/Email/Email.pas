unit Email;

{ Email - Free Pascal port of Python's email package.

  A translation in source order of Lib/email (CPython v3.12.13): errors,
  charset, base64mime, quoprimime, _encoded_words, the date functions and
  quote of _parseaddr (the address parser is the EmailAddr unit's), utils,
  header, _policybase, message (Message, MIMEPart, EmailMessage),
  feedparser, parser, generator, iterators, encoders,
  _header_value_parser, headerregistry, contentmanager, policy and
  mime/* (MIMEBase, MIMENonMultipart, MIMEMultipart, MIMEText, MIMEImage,
  MIMEAudio, MIMEApplication, MIMEMessage). email.message_from_string and
  the other module functions are MessageFromString and so on.

  Adaptations:
  - str is a UTF-8 Pascal string of code points (a lone surrogate, as
    surrogateescape makes them, in its three-byte form); bytes are
    RawByteString.
  - A str that can be None is a TOptStr, an int a TOptInt. A number of a
    date, a MIME version or a parameter section that is beyond Int64 is
    High(Int64) or Low(Int64), and a zone stops at +-10**17.
  - The defects are exceptions (EMessageDefect and its subclasses, with
    CharsetError among them as in _encoded_words); a list of defects owns
    them. MultipartConversionError is a MessageError only (not also a
    TypeError).
  - QP, BASE64 and SHORTEST are ENC_QP, ENC_BASE64 and ENC_SHORTEST (the
    unit Base64 of FPC has the name), and None is ENC_NONE.
  - Charset.get_body_encoding returns '' for the encode_7or8bit function.
  - Header.__init__ and append take a str; AppendBytes takes bytes. A
    header_name of '' is None.
  - A header value is a TFieldValue: None, a str, or a TValueObject (a
    Header, a headerregistry header, an Address, a Group, a list of them
    or a datetime) shared by reference count, as Python shares objects.
  - A message owns its parts and defects but not its policy; the caller
    owns a policy it makes and the policies clone() returns. attach takes
    ownership of the part, also when it raises. Positional and keyword
    arguments that Python takes as *args/**kw are records or overloads
    (THeaderParam for add_header, TContent and TContentArgs for
    get_content, set_content and the add_* methods); generators such as
    walk, iter_parts and iter_attachments return arrays.
  - as_string's default maxheaderlen is AS_DEFAULT (0 for Message, None
    for MIMEPart, which overrides it); -1 is None.
  - FeedParser parses what feed() gets at once, as in Python; the places
    where its generator stops are the states of a TParseState. The
    boundary and header regular expressions of feedparser are matched by
    hand-written scanners with the same results.
  - _header_value_parser: the token classes are TTk* (TokenList is
    TTokenList, the terminals TTerminal and its subclasses), and
    PyClassName gives the Python class name. Every token belongs to the
    TTokenPool that was current when it was made; a token list does not
    own its tokens, as Python shares them between lists. DOT,
    ListSeparator and RouteComponentMarker are made once, outside any
    pool. A defect that _check_for_early_dl_end appends to a
    domain-literal is a TDefectItem, which answers like the exception
    object it is in CPython.
  - headerregistry: each header class is a Pascal class (TUnstructuredHeader,
    TUniqueUnstructuredHeader and so on), and PyTypeName gives the name of
    the class HeaderRegistry makes ('_UniqueUnstructuredHeader'). The
    registry maps names to these classes (MapToType takes a THeaderClass);
    base_class is always BaseHeader, as a Pascal class has one parent: a
    class of your own goes into the registry instead. A header owns the
    tokens of its parse tree, and Group and AddressHeader keep copies of
    the Address objects they are given. params is a list of name/value pairs in dict order.
  - policy: default, strict, SMTP, HTTP and SMTPUTF8 are policy_default,
    policy_strict, policy_SMTP, policy_HTTP and policy_SMTPUTF8 (default
    is an intrinsic in Pascal). header_factory and content_manager are
    set with SetHeaderFactory and SetContentManager; clones share the
    registry by reference count. repr of a header_factory shows no
    address.
  - contentmanager: handlers are functions of TGetHandler and TSetHandler;
    a set handler's type key is written as its repr ("<class 'str'>"),
    and None as 'None'.
  - mime: the constructors are CreateBase, CreateMultipart, CreateText,
    CreateImage, CreateAudio, CreateApplication and CreateMessage, with
    an encoder as a TEncoder procedure (nil is encode_base64). }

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
{ localtime(): now, or Dt, as an aware datetime in the zone of the computer.
  A Dt without a zone is local time; Fold is its dt.fold. }
function LocalTime: TDateTimeRec; overload;
function LocalTime(const Dt: TDateTimeRec; Fold: Integer = 0): TDateTimeRec;
  overload;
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
    { isinstance(value, str): a headerregistry header is a str }
    function IsStr: Boolean; virtual;
    { type(value).__name__ }
    function PyTypeName: string; virtual;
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
    { policy.utf8: Compat32 has no such attribute }
    function GetUtf8: Boolean; virtual;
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

const
  { the default maxheaderlen of as_string: 0 for Message, None for
    MIMEPart }
  AS_DEFAULT = -2;

type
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
    function AsString(UnixFrom: Boolean = False;
      MaxHeaderLen: Integer = AS_DEFAULT; APolicy: TPolicy = nil): string;
      virtual;
    function AsBytes(UnixFrom: Boolean = False;
      APolicy: TPolicy = nil): RawByteString; virtual;
    function IsMultipart: Boolean;
    procedure SetUnixFrom(const UnixFrom: TOptStr);
    function GetUnixFrom: TOptStr;
    { attach takes ownership of Payload, also when it raises }
    procedure Attach(Payload: TMessage); virtual;
    { Message.attach, whatever the class }
    procedure DoAttach(Payload: TMessage);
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
    { False is NeedMoreData; Line is '' at the end }
    function ReadLine(out Line: string): Boolean;
    procedure UnreadLine(const Line: string);
    procedure Push(const Data: string);
    procedure PushLines(const Lines: TStringArray);
  end;

  { where _parsegen() stops and goes on: each state is a place in it }
  TParseState = (psNew, psHeaders, psText, psBlock, psBlockEnd, psBlank,
    psNextBlock, psMessageEnd, psParts, psBoundaries, psPartEnd, psSkip,
    psEpilogue);
  { a message that is not complete yet: a generator of _parsegen() }
  TParseFrame = record
    State: TParseState;
    Lines: TStringArray;
    Separator, LineSep: string;
    CapturingPreamble, CloseBoundarySeen: Boolean;
  end;

  TFeedParser = class
  private
    FFrames: array of TParseFrame;
    FFactory: TMessageClass;
    FInput: TBufferedSubFile;
    FMsgStack: TMessageArray;
    FCur, FLast: TMessage;
    FHeadersOnly: Boolean;
    FRoot: TMessage;
    procedure NewMessage;
    function PopMessage: TMessage;
    procedure PushFrame;
    procedure PopFrame;
    function TakeLines(var Lines: TStringArray): Boolean;
    procedure StartBody(T: Integer);
    function ScanParts(T: Integer): Boolean;
    procedure EndPart;
    function ParseStep: Boolean;
    procedure CallParse;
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

{ ==== _header_value_parser.py ==== }

type
  TTokenArray = array of TObject;
  TExceptionArray = array of Exception;

  { the tokens of a parse; a pool owns every token made while it is the
    current one, and a token list does not own its tokens (Python shares
    them between lists) }
  TTokenPool = class
  private
    FTokens: TList;
    FPrev: TTokenPool;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(T: TObject);
    { make this the current pool, and back }
    procedure Enter;
    procedure Leave;
  end;

  TToken = class
  protected
    FTokenType: string;
    FAsEwAllowed, FSyntacticBreak, FEwCombineAllowed: Boolean;
  public
    Defects: TDefectList;
    constructor Create; virtual;
    destructor Destroy; override;
    class function PyClassName: string; virtual;
    function TokenType: string; virtual;
    procedure SetTokenType(const T: string);
    function Str: string; virtual; abstract;
    function Value: string; virtual; abstract;
    function Repr: string; virtual; abstract;
    function AllDefects: TExceptionArray; virtual; abstract;
    function StartswithFws: Boolean; virtual; abstract;
    function AsEwAllowed: Boolean; virtual;
    procedure SetAsEwAllowed(B: Boolean);
    function SyntacticBreak: Boolean; virtual;
    procedure SetSyntacticBreak(B: Boolean);
    function EwCombineAllowed: Boolean; virtual;
    function Comments: TStringArray; virtual; abstract;
    { isinstance(x, TokenList); hasattr(x, 'encode') is a str terminal }
    function IsList: Boolean; virtual;
    function HasEncode: Boolean; virtual;
    function Pp(const Indent: string): TStringArray; virtual; abstract;
    function PpStr(const Indent: string = ''): string;
    { pprint(): writes the tree to the standard output }
    procedure PPrint(const Indent: string = ''); virtual;
  end;
  TTokenClass = class of TToken;

  TTokenList = class(TToken)
  protected
    FItems: TList;
    function GetItem(I: Integer): TToken;
    procedure PutItem(I: Integer; T: TToken);
  public
    constructor Create; override;
    constructor CreateFrom(const A: array of TToken);
    constructor CreateFromList(L: TTokenList; From: Integer = 0;
      Upto: Integer = MaxInt);
    destructor Destroy; override;
    function Count: Integer;
    property Items[I: Integer]: TToken read GetItem write PutItem; default;
    function Last: TToken;
    procedure Append(T: TToken);
    procedure Extend(L: TTokenList);
    procedure Insert(I: Integer; T: TToken);
    procedure Delete(I: Integer);
    procedure Clear;
    function Str: string; override;
    function Value: string; override;
    function Repr: string; override;
    function AllDefects: TExceptionArray; override;
    function StartswithFws: Boolean; override;
    function AsEwAllowed: Boolean; override;
    function Comments: TStringArray; override;
    function IsList: Boolean; override;
    function HasEncode: Boolean; override;
    function Fold(Policy: TPolicy): string; virtual;
    function Pp(const Indent: string): TStringArray; override;
  end;

  TTkWhiteSpaceTokenList = class(TTokenList)
  public
    class function PyClassName: string; override;
    function Value: string; override;
    function Comments: TStringArray; override;
  end;
  TTkUnstructuredTokenList = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkPhrase = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkWord = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkCFWSList = class(TTkWhiteSpaceTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkAtom = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkToken = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkEncodedWord = class(TTokenList)
  public
    Cte, Charset, Lang: TOptStr;
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkQuotedString = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Content: TOptStr;
    function QuotedValue: string;
    function StrippedValue: TOptStr; virtual;
  end;
  TTkBareQuotedString = class(TTkQuotedString)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Str: string; override;
    function Value: string; override;
  end;
  TTkComment = class(TTkWhiteSpaceTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Str: string; override;
    function QuoteItem(T: TToken): string;
    function Content: string;
    function Comments: TStringArray; override;
  end;

  TTkMailbox = class;
  TMailboxArray = array of TTokenList;

  { the address tokens answer these; the others raise AttributeError }
  TTkAddressToken = class(TTokenList)
  public
    function DisplayName: TOptStr; virtual;
    function LocalPart: TOptStr; virtual;
    function Domain: TOptStr; virtual;
    function Route: TStringArray; virtual;
    function HasRoute: Boolean; virtual;
    function AddrSpec: TOptStr; virtual;
    function Mailboxes: TMailboxArray; virtual;
    function AllMailboxes: TMailboxArray; virtual;
  end;

  TTkAddressList = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Addresses: TMailboxArray;
    function Mailboxes: TMailboxArray; override;
    function AllMailboxes: TMailboxArray; override;
  end;
  TTkAddress = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function DisplayName: TOptStr; override;
    function Mailboxes: TMailboxArray; override;
    function AllMailboxes: TMailboxArray; override;
  end;
  TTkMailboxList = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Mailboxes: TMailboxArray; override;
    function AllMailboxes: TMailboxArray; override;
  end;
  TTkGroupList = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Mailboxes: TMailboxArray; override;
    function AllMailboxes: TMailboxArray; override;
  end;
  TTkGroup = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Mailboxes: TMailboxArray; override;
    function AllMailboxes: TMailboxArray; override;
    function DisplayName: TOptStr; override;
  end;
  TTkNameAddr = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function DisplayName: TOptStr; override;
    function LocalPart: TOptStr; override;
    function Domain: TOptStr; override;
    function Route: TStringArray; override;
    function HasRoute: Boolean; override;
    function AddrSpec: TOptStr; override;
  end;
  TTkAngleAddr = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function LocalPart: TOptStr; override;
    function Domain: TOptStr; override;
    function Route: TStringArray; override;
    function HasRoute: Boolean; override;
    function AddrSpec: TOptStr; override;
  end;
  TTkObsRoute = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function Domains: TStringArray;
  end;
  TTkMailbox = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function DisplayName: TOptStr; override;
    function LocalPart: TOptStr; override;
    function Domain: TOptStr; override;
    function Route: TStringArray; override;
    function HasRoute: Boolean; override;
    function AddrSpec: TOptStr; override;
  end;
  TTkInvalidMailbox = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function DisplayName: TOptStr; override;
    function LocalPart: TOptStr; override;
    function Domain: TOptStr; override;
    function Route: TStringArray; override;
    function HasRoute: Boolean; override;
    function AddrSpec: TOptStr; override;
  end;
  TTkDomain = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
    function Domain: string;
  end;
  TTkDotAtom = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkDotAtomText = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkNoFoldLiteral = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkAddrSpec = class(TTkAddressToken)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
    function LocalPart: TOptStr; override;
    function Domain: TOptStr; override;
    function Value: string; override;
    function AddrSpec: TOptStr; override;
  end;
  TTkObsLocalPart = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkDisplayName = class(TTkPhrase)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function DisplayName: string;
    function Value: string; override;
  end;
  TTkLocalPart = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
    function Value: string; override;
    function LocalPart: string;
  end;
  TTkDomainLiteral = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
    function Domain: string;
    function Ip: TOptStr;
  end;
  TTkMIMEVersion = class(TTokenList)
  public
    { a number beyond Int64 is High(Int64) here; the texts have all of it }
    Major, Minor: TOptInt;
    MajorText, MinorText: string;
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkParameter = class(TTokenList)
  public
    Sectioned, Extended: Boolean;
    Charset: string;
    Lang: TOptStr;
    constructor Create; override;
    class function PyClassName: string; override;
    function SectionNumber: Int64;
    function ParamValue: string;
  end;
  TTkInvalidParameter = class(TTkParameter)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkAttribute = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function StrippedValue: TOptStr;
  end;
  TTkSection = class(TTokenList)
  public
    { a number beyond Int64 is High(Int64) here; NumberText has all of it }
    Number: Int64;
    NumberText: string;
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkValue = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function StrippedValue: TOptStr;
  end;

  TMimeParam = record
    Name, Value: string;
  end;
  TMimeParams = array of TMimeParam;

  TTkMimeParameters = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    { params; adds the defects it finds to the parameters }
    function Params: TMimeParams;
    function Str: string; override;
  end;
  TTkParameterizedHeaderValue = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    { False for an empty dict }
    function Params(out P: TMimeParams): Boolean;
  end;
  TTkContentType = class(TTkParameterizedHeaderValue)
  public
    { after `del ctype.maintype, ctype.subtype` the class attributes text
      and plain come back }
    Maintype, Subtype: string;
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkContentDisposition = class(TTkParameterizedHeaderValue)
  public
    ContentDisposition: TOptStr;
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkContentTransferEncoding = class(TTokenList)
  public
    Cte: string;
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkHeaderLabel = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
  end;
  TTkMsgID = class(TTokenList)
  public
    constructor Create; override;
    class function PyClassName: string; override;
    function AsEwAllowed: Boolean; override;
    function Fold(Policy: TPolicy): string; override;
  end;
  TTkMessageID = class(TTkMsgID)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkInvalidMessageID = class(TTkMessageID)
    constructor Create; override;
    class function PyClassName: string; override;
  end;
  TTkHeader = class(TTokenList)
    constructor Create; override;
    class function PyClassName: string; override;
  end;

  { Terminal(str) }
  TTerminal = class(TToken)
  public
    Text: string;
    constructor Create; override;
    constructor CreateText(const AText, ATokenType: string);
    class function PyClassName: string; override;
    function Str: string; override;
    function Value: string; override;
    function Repr: string; override;
    function AllDefects: TExceptionArray; override;
    function StartswithFws: Boolean; override;
    function Comments: TStringArray; override;
    function HasEncode: Boolean; override;
    function Pp(const Indent: string): TStringArray; override;
    { only the class and the type, whatever Indent is }
    procedure PPrint(const Indent: string = ''); override;
  end;
  TWhiteSpaceTerminal = class(TTerminal)
  public
    class function PyClassName: string; override;
    function Value: string; override;
    function StartswithFws: Boolean; override;
  end;
  TValueTerminal = class(TTerminal)
  public
    class function PyClassName: string; override;
    function Value: string; override;
    function StartswithFws: Boolean; override;
  end;
  TEWWhiteSpaceTerminal = class(TWhiteSpaceTerminal)
  public
    class function PyClassName: string; override;
    function Value: string; override;
    function Str: string; override;
  end;

  { a defect that _check_for_early_dl_end appends to a domain-literal as
    if it were a token: str() is the defect's, and anything else raises
    AttributeError, as in CPython }
  TDefectItem = class(TToken)
  private
    FDefect: Exception;
    procedure NoAttr(const Name: string);
  public
    constructor CreateDefect(D: Exception);
    destructor Destroy; override;
    function TokenType: string; override;
    function Str: string; override;
    function Value: string; override;
    function Repr: string; override;
    function AllDefects: TExceptionArray; override;
    function StartswithFws: Boolean; override;
    function AsEwAllowed: Boolean; override;
    function SyntacticBreak: Boolean; override;
    function EwCombineAllowed: Boolean; override;
    function Comments: TStringArray; override;
    function Pp(const Indent: string): TStringArray; override;
  end;

  EInvalidEwError = class(EHeaderParseError);

var
  DOT, ListSeparator, RouteComponentMarker: TValueTerminal;

function QuoteString(const Value: string): string;
function MakeQuotedPairs(const Value: string): string;
function GetFws(const Value: string; out Rest: string): TToken;
function GetEncodedWord(const Value: string; out Rest: string;
  const TerminalType: string = 'vtext'): TTkEncodedWord;
function GetUnstructured(const Value: string): TTkUnstructuredTokenList;
function GetQpCtext(const Value: string; out Rest: string): TToken;
function GetQcontent(const Value: string; out Rest: string): TToken;
function GetAtext(const Value: string; out Rest: string): TToken;
function GetBareQuotedString(const Value: string;
  out Rest: string): TTkBareQuotedString;
function GetComment(const Value: string; out Rest: string): TTkComment;
function GetCfws(const Value: string; out Rest: string): TTkCFWSList;
function GetQuotedString(const Value: string;
  out Rest: string): TTkQuotedString;
function GetAtom(const Value: string; out Rest: string): TTkAtom;
function GetDotAtomText(const Value: string; out Rest: string):
  TTkDotAtomText;
function GetDotAtom(const Value: string; out Rest: string): TTkDotAtom;
function GetWord(const Value: string; out Rest: string): TTokenList;
function GetPhrase(const Value: string; out Rest: string): TTkPhrase;
function GetLocalPart(const Value: string; out Rest: string): TTkLocalPart;
function GetObsLocalPart(const Value: string;
  out Rest: string): TTkObsLocalPart;
function GetDtext(const Value: string; out Rest: string): TToken;
function GetDomainLiteral(const Value: string;
  out Rest: string): TTkDomainLiteral;
function GetDomain(const Value: string; out Rest: string): TTkDomain;
function GetAddrSpec(const Value: string; out Rest: string): TTkAddrSpec;
function GetObsRoute(const Value: string; out Rest: string): TTkObsRoute;
function GetAngleAddr(const Value: string; out Rest: string): TTkAngleAddr;
function GetDisplayName(const Value: string;
  out Rest: string): TTkDisplayName;
function GetNameAddr(const Value: string; out Rest: string): TTkNameAddr;
function GetMailbox(const Value: string; out Rest: string): TTkMailbox;
function GetInvalidMailbox(const Value: string; const EndChars: string;
  out Rest: string): TTkInvalidMailbox;
function GetMailboxList(const Value: string;
  out Rest: string): TTkMailboxList;
function GetGroupList(const Value: string; out Rest: string): TTkGroupList;
function GetGroup(const Value: string; out Rest: string): TTkGroup;
function GetAddress(const Value: string; out Rest: string): TTkAddress;
function GetAddressList(const Value: string;
  out Rest: string): TTkAddressList;
function GetNoFoldLiteral(const Value: string;
  out Rest: string): TTkNoFoldLiteral;
function GetMsgId(const Value: string; out Rest: string): TTkMsgID;
function ParseMessageId(const Value: string): TTkMessageID;
function ParseMimeVersion(const Value: string): TTkMIMEVersion;
function GetInvalidParameter(const Value: string;
  out Rest: string): TTkInvalidParameter;
function GetTtext(const Value: string; out Rest: string): TToken;
function GetToken(const Value: string; out Rest: string): TTkToken;
function GetAttrtext(const Value: string; out Rest: string): TToken;
function GetAttribute(const Value: string; out Rest: string): TTkAttribute;
function GetExtendedAttrtext(const Value: string; out Rest: string): TToken;
function GetExtendedAttribute(const Value: string;
  out Rest: string): TTkAttribute;
function GetSection(const Value: string; out Rest: string): TTkSection;
function GetValue(const Value: string; out Rest: string): TTkValue;
function GetParameter(const Value: string; out Rest: string): TTkParameter;
function ParseMimeParameters(const Value: string): TTkMimeParameters;
function ParseContentTypeHeader(const Value: string): TTkContentType;
function ParseContentDispositionHeader(const Value: string):
  TTkContentDisposition;
function ParseContentTransferEncodingHeader(const Value: string):
  TTkContentTransferEncoding;
function RefoldParseTree(ParseTree: TTokenList; Policy: TPolicy):
  string;



{ ==== headerregistry.py ==== }

type
  TAddress = class(TValueObject)
  private
    FDisplayName, FUsername, FDomain: string;
  public
    { Address(display_name, username, domain) }
    constructor Create(const ADisplayName: string = '';
      const AUsername: string = ''; const ADomain: string = ''); overload;
    { Address(display_name, username, domain, addr_spec) }
    constructor Create(const ADisplayName, AUsername, ADomain: string;
      const AAddrSpec: TOptStr); overload;
    function Copy: TAddress;
    function PyTypeName: string; override;
    property DisplayName: string read FDisplayName;
    property Username: string read FUsername;
    property Domain: string read FDomain;
    function AddrSpec: string;
    function Repr: string;
    function Str: string; override;
    function Equals(Obj: TObject): Boolean; override;
  end;
  TAddressArray = array of TAddress;

  TGroup = class(TValueObject)
  private
    FDisplayName: TOptStr;
    FAddresses: TObjectList;
  public
    { the group keeps copies of the addresses }
    constructor Create(const ADisplayName: TOptStr;
      const AAddresses: array of TAddress);
    destructor Destroy; override;
    function Copy: TGroup;
    function PyTypeName: string; override;
    property DisplayName: TOptStr read FDisplayName;
    { borrowed }
    function Addresses: TAddressArray;
    function Repr: string;
    function Str: string; override;
    function Equals(Obj: TObject): Boolean; override;
  end;
  TGroupArray = array of TGroup;

  { a list of Address and Group objects, as a header value; it keeps
    copies of them }
  TAddressValues = class(TValueObject)
  private
    FItems: TObjectList;
  public
    constructor Create(const AItems: array of TValueObject);
    destructor Destroy; override;
    function Count: Integer;
    function Item(I: Integer): TValueObject;
    function PyTypeName: string; override;
    function Str: string; override;
  end;

  { a datetime, as a header value }
  TDatetimeValue = class(TValueObject)
  public
    Dt: TDateTimeRec;
    constructor Create(const ADt: TDateTimeRec);
    function PyTypeName: string; override;
    function Str: string; override;
  end;

  TBaseHeader = class;
  THeaderClass = class of TBaseHeader;

  { BaseHeader: a str with a name, a parse tree and defects; each header
    owns the tokens of its parse }
  TBaseHeader = class(TValueObject)
  private
    FPool: TTokenPool;
    FOwnDefects: TDefectList;
  protected
    FName, FDecoded: string;
    FParseTree: TTokenList;
    FDefects: TExceptionArray;
    { kwds['defects'].append: the header owns D }
    procedure AddDefect(D: Exception);
    procedure ExtendDefects(const D: TExceptionArray);
    { cls.parse(value, kwds) }
    procedure Parse(const Value: TFieldValue); virtual; abstract;
    { the init of the subclasses, after BaseHeader.init }
    procedure Init; virtual;
  public
    { HeaderRegistry()[name](name, value) }
    constructor Create(const AName: string; const Value: TFieldValue);
      virtual;
    destructor Destroy; override;
    { the name of the class in headerregistry }
    class function PyName: string; virtual;
    { 0 is None }
    class function MaxCount: Integer; virtual;
    { the name of the class HeaderRegistry makes: '_' + PyName }
    function PyTypeName: string; override;
    function IsStr: Boolean; override;
    function Name: string;
    function Defects: TExceptionArray;
    function ParseTree: TTokenList;
    function Str: string; override;
    function Fold(Policy: TPolicy): string;
  end;

  TUnstructuredHeader = class(TBaseHeader)
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    class function PyName: string; override;
  end;
  TUniqueUnstructuredHeader = class(TUnstructuredHeader)
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
  end;

  TDateHeader = class(TBaseHeader)
  private
    FHasDatetime: Boolean;
    FDatetime: TDateTimeRec;
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    class function PyName: string; override;
    { False for None }
    function Datetime(out Dt: TDateTimeRec): Boolean;
  end;
  TUniqueDateHeader = class(TDateHeader)
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
  end;

  TAddressHeader = class(TBaseHeader)
  private
    FGroups: TObjectList;
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    { borrowed }
    function Groups: TGroupArray;
    function Addresses: TAddressArray;
  end;
  TUniqueAddressHeader = class(TAddressHeader)
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
  end;
  TSingleAddressHeader = class(TAddressHeader)
  public
    class function PyName: string; override;
    function Address: TAddress;
  end;
  TUniqueSingleAddressHeader = class(TSingleAddressHeader)
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
  end;

  TMIMEVersionHeader = class(TBaseHeader)
  private
    FVersion: TOptStr;
    FMajor, FMinor: TOptInt;
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
    property Version: TOptStr read FVersion;
    property Major: TOptInt read FMajor;
    property Minor: TOptInt read FMinor;
  end;

  TParameterizedMIMEHeader = class(TBaseHeader)
  private
    FParams: TMimeParams;
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
    { the params mapping, in its order }
    function Params: TMimeParams;
    { params[name]; False for a missing key }
    function Param(const AName: string; out V: string): Boolean;
  end;
  TContentTypeHeader = class(TParameterizedMIMEHeader)
  private
    FMaintype, FSubtype: string;
  protected
    procedure Parse(const Value: TFieldValue); override;
    procedure Init; override;
  public
    class function PyName: string; override;
    property Maintype: string read FMaintype;
    property Subtype: string read FSubtype;
    function ContentType: string;
  end;
  TContentDispositionHeader = class(TParameterizedMIMEHeader)
  private
    FContentDisposition: TOptStr;
  protected
    procedure Parse(const Value: TFieldValue); override;
    procedure Init; override;
  public
    class function PyName: string; override;
    property ContentDisposition: TOptStr read FContentDisposition;
  end;
  TContentTransferEncodingHeader = class(TBaseHeader)
  private
    FCte: string;
  protected
    procedure Parse(const Value: TFieldValue); override;
    procedure Init; override;
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
    function Cte: TOptStr; override;
  end;
  TMessageIDHeader = class(TBaseHeader)
  protected
    procedure Parse(const Value: TFieldValue); override;
  public
    class function PyName: string; override;
    class function MaxCount: Integer; override;
  end;

  { HeaderRegistry; base_class is always BaseHeader. A policy holds its
    registry by a reference count, as clones share it }
  THeaderRegistry = class
  private
    FRefCount: Integer;
    FRegistry: TStringList;
  public
    DefaultClass: THeaderClass;
    { ADefaultClass nil is UnstructuredHeader }
    constructor Create(ADefaultClass: THeaderClass = nil;
      UseDefaultMap: Boolean = True);
    destructor Destroy; override;
    procedure AddRef;
    procedure Release;
    procedure MapToType(const AName: string; Cls: THeaderClass);
    { self[name] }
    function GetItem(const AName: string): THeaderClass;
    { self(name, value); the caller owns the header }
    function Call(const AName: string; const Value: TFieldValue): TBaseHeader;
  end;

{ ==== contentmanager.py ==== }

type
  { an object that get_content returns or set_content takes: a str,
    bytes or a message }
  TContentKind = (ckNone, ckStr, ckBytes, ckMessage);
  TContent = record
    Kind: TContentKind;
    { the str, or the bytes }
    S: RawByteString;
    { get_content: borrowed; set_content: the message takes it }
    Msg: TMessage;
  end;

  { the keyword arguments of the handlers; Has False is the default }
  TContentArgs = record
    Maintype, Subtype, Charset, Cte, Disposition, Filename, Cid: TOptStr;
    HasParams: Boolean;
    Params: TParams;
    HasHeaders: Boolean;
    { str or header objects }
    Headers: TFieldValues;
    { get_text_content }
    Errors: TOptStr;
  end;

  TGetHandler = function(Msg: TMessage; const Args: TContentArgs): TContent;
  TSetHandler = procedure(Msg: TMessage; const Obj: TContent;
    const Args: TContentArgs);

  TContentManager = class
  private
    FGetKeys, FSetKeys: TStringArray;
    FGetHandlers: array of TGetHandler;
    FSetHandlers: array of TSetHandler;
    function FindSetHandler(Msg: TMessage; const Obj: TContent): TSetHandler;
  public
    procedure AddGetHandler(const Key: string; Handler: TGetHandler);
    function GetContent(Msg: TMessage; const Args: TContentArgs): TContent;
    { a type key is written as its repr, <class 'str'>; None is 'None' }
    procedure AddSetHandler(const TypeKey: string; Handler: TSetHandler);
    procedure SetContent(Msg: TMessage; const Obj: TContent;
      const Args: TContentArgs);
  end;

function ContentArgs: TContentArgs;
function ContentStr(const S: string): TContent;
function ContentBytes(const B: RawByteString): TContent;
function ContentMessage(Msg: TMessage): TContent;

var
  raw_data_manager: TContentManager;

{ ==== message.py: MIMEPart, EmailMessage ==== }

type
  TMIMEPart = class(TMessage)
  private
    procedure FindBody(Part: TMIMEPart; const PreferenceList: TStringArray;
      var BestPrio: Integer; var Body: TMIMEPart; var Done: Boolean);
    procedure MakeMultipart(const Subtype: string;
      const Disallowed: array of string; const Boundary: TOptStr);
    procedure AddMultipart(const Subtype: string; const Obj: TContent;
      const Args: TContentArgs; const Disp: string;
      CM: TContentManager);
  public
    { APolicy nil is policy.default }
    constructor Create(APolicy: TPolicy = nil); override;
    class function PyClassName: string; override;
    { MaxHeaderLen AS_DEFAULT is None here }
    function AsString(UnixFrom: Boolean = False;
      MaxHeaderLen: Integer = AS_DEFAULT; APolicy: TPolicy = nil): string;
      override;
    function Str: string; override;
    function IsAttachment: Boolean;
    { borrowed; nil is None }
    function GetBody: TMIMEPart; overload;
    function GetBody(const PreferenceList: array of string): TMIMEPart;
      overload;
    function IterAttachments: TMessageArray;
    function IterParts: TMessageArray;
    { CM nil is policy.content_manager }
    function GetContent(CM: TContentManager = nil): TContent; overload;
    function GetContent(const Args: TContentArgs;
      CM: TContentManager = nil): TContent; overload;
    procedure SetContent(const Obj: TContent;
      CM: TContentManager = nil); overload;
    procedure SetContent(const Obj: TContent; const Args: TContentArgs;
      CM: TContentManager = nil); overload; virtual;
    procedure MakeRelated(const Boundary: TOptStr); overload;
    procedure MakeRelated; overload;
    procedure MakeAlternative(const Boundary: TOptStr); overload;
    procedure MakeAlternative; overload;
    procedure MakeMixed(const Boundary: TOptStr); overload;
    procedure MakeMixed; overload;
    procedure AddRelated(const Obj: TContent; const Args: TContentArgs;
      CM: TContentManager = nil);
    procedure AddAlternative(const Obj: TContent; const Args: TContentArgs;
      CM: TContentManager = nil);
    procedure AddAttachment(const Obj: TContent; const Args: TContentArgs;
      CM: TContentManager = nil);
    procedure Clear;
    procedure ClearContent;
  end;

  TEmailMessage = class(TMIMEPart)
  public
    class function PyClassName: string; override;
    procedure SetContent(const Obj: TContent; const Args: TContentArgs;
      CM: TContentManager = nil); override;
  end;

{ ==== policy.py ==== }

type
  TEmailPolicy = class(TPolicy)
  private
    { nil is the class attribute }
    FHeaderFactory: THeaderRegistry;
  protected
    function HasAttr(const Name: string): Boolean; override;
    procedure SetAttr(const Name, Value: string); override;
    function AttrRepr(const Name: string): string; override;
    procedure CopyFrom(Src: TPolicy); override;
    function DoFold(const Name: string; const Value: TFieldValue;
      RefoldBinary: Boolean): string;
  public
    Utf8: Boolean;
    RefoldSource: string;
    { not owned }
    ContentManager: TContentManager;
    constructor Create; override;
    destructor Destroy; override;
    class function PyClassName: string; override;
    function HeaderFactory: THeaderRegistry;
    { policy.header_factory = Registry; the policy shares it }
    procedure SetHeaderFactory(Registry: THeaderRegistry);
    { del policy.header_factory }
    procedure DelHeaderFactory;
    procedure SetContentManager(CM: TContentManager);
    function GetUtf8: Boolean; override;
    function HeaderMaxCount(const Name: string): Integer; override;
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
  { policy.default, policy.strict, policy.SMTP, policy.HTTP and
    policy.SMTPUTF8; default is an intrinsic of Pascal }
  policy_default, policy_strict, policy_SMTP, policy_HTTP,
    policy_SMTPUTF8: TEmailPolicy;

{ isinstance(value, str): a str, or a headerregistry header }
function FVIsStrLike(const V: TFieldValue): Boolean;


{ ==== mime/*.py ==== }

type
  { an encoder of email.encoders }
  TEncoder = procedure(Msg: TMessage);

  TMIMEBase = class(TMessage)
  public
    { MIMEBase(_maintype, _subtype, policy=None, **_params); APolicy nil is
      compat32 }
    constructor CreateBase(const Maintype, Subtype: string;
      APolicy: TPolicy; const Params: array of THeaderParam);
    class function PyClassName: string; override;
  end;

  TMIMENonMultipart = class(TMIMEBase)
  public
    class function PyClassName: string; override;
    procedure Attach(Payload: TMessage); override;
  end;

  TMIMEMultipart = class(TMIMEBase)
  public
    { the message takes the subparts }
    constructor CreateMultipart(const Subtype: string;
      const Boundary: TOptStr; const Subparts: array of TMessage;
      APolicy: TPolicy; const Params: array of THeaderParam); overload;
    constructor CreateMultipart(const Subtype: string = 'mixed'); overload;
    class function PyClassName: string; override;
  end;

  TMIMEText = class(TMIMENonMultipart)
  public
    { Charset None guesses us-ascii or utf-8 }
    constructor CreateText(const Text: string; const Subtype: string;
      const Charset: TOptStr; APolicy: TPolicy = nil); overload;
    constructor CreateText(const Text: string;
      const Subtype: string = 'plain'); overload;
    class function PyClassName: string; override;
  end;

  TMIMEImage = class(TMIMENonMultipart)
  public
    { Subtype None guesses it; Encoder nil is encode_base64 }
    constructor CreateImage(const ImageData: RawByteString;
      const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
      const Params: array of THeaderParam); overload;
    constructor CreateImage(const ImageData: RawByteString); overload;
    class function PyClassName: string; override;
  end;

  TMIMEAudio = class(TMIMENonMultipart)
  public
    constructor CreateAudio(const AudioData: RawByteString;
      const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
      const Params: array of THeaderParam); overload;
    constructor CreateAudio(const AudioData: RawByteString); overload;
    class function PyClassName: string; override;
  end;

  TMIMEApplication = class(TMIMENonMultipart)
  public
    { Subtype None raises TypeError }
    constructor CreateApplication(const Data: RawByteString;
      const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
      const Params: array of THeaderParam); overload;
    constructor CreateApplication(const Data: RawByteString;
      const Subtype: string = 'octet-stream'); overload;
    class function PyClassName: string; override;
  end;

  TMIMEMessage = class(TMIMENonMultipart)
  public
    { the message takes Msg }
    constructor CreateMessage(Msg: TMessage; const Subtype: string = 'rfc822';
      APolicy: TPolicy = nil);
    class function PyClassName: string; override;
  end;

{ mime.image._what and mime.audio._what }
function ImageWhat(const Data: RawByteString): TOptStr;
function AudioWhat(const Data: RawByteString): TOptStr;


implementation

uses
  Re, Base64X, SocketX, Quopri, BigNum, PyStr, TimeX, DateTimeLocal;

{$I EmailBase.inc}

{ ==== errors.py ==== }

function EMessageError.PyName: string;
begin
  { the name of the class without its E }
  Result := System.Copy(ClassName, 2, MaxInt);
end;

constructor EMessageDefect.Create;
begin
  inherited Create('');
  { a defect may have no line }
  Line := ONone;
end;

constructor EMessageDefect.Create(const ALine: string);
begin
  inherited Create(ALine);
  Line := OS(ALine);
end;

constructor EMessageDefect.CreateOpt(const ALine: TOptStr);
begin
  { with a line or without }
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
  { the text to show differs from the one for the line }
  Message := 'the following ASCII non-printables found in header: ' +
    ListRepr(ANonPrintables);
end;

constructor TDefectList.Create;
begin
  { the list owns its defects and frees them }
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
  { classes of other units have the plain name }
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
  { a known name is set anew }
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
  I := ALIASES.IndexOfName(Name);
  { a name without an alias stands for itself }
  if I >= 0 then
    Result := ALIASES.ValueFromIndex[I]
  else
    Result := Name;
end;

function CodecGet(const Name: string): TOptStr;
var
  I: Integer;
begin
  { None as a codec is not the same as an unknown name }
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
  { mostly Latin letters, so quoted printable is short enough }
  for I := 0 to High(QPs) do
    PutCharset(QPs[I], ENC_QP, ENC_QP, ONone);
  PutCharset('us-ascii', ENC_NONE, ENC_NONE, ONone);
  PutCharset('big5', ENC_BASE64, ENC_BASE64, ONone);
  PutCharset('gb2312', ENC_BASE64, ENC_BASE64, ONone);
  { these are converted to another character set for the mail }
  PutCharset('euc-jp', ENC_BASE64, ENC_NONE, OS('iso-2022-jp'));
  PutCharset('shift_jis', ENC_BASE64, ENC_NONE, OS('iso-2022-jp'));
  PutCharset('iso-2022-jp', ENC_BASE64, ENC_NONE, ONone);
  PutCharset('koi8-r', ENC_BASE64, ENC_BASE64, ONone);
  PutCharset('utf-8', ENC_SHORTEST, ENC_BASE64, OS('utf-8'));
  ALIASES := TStringList.Create;
  { the names are compared as they are, in lower case }
  ALIASES.CaseSensitive := True;
  { the pairs of alias and name follow one after the other }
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
  { the names of the codecs differ from those of the character sets }
  CODEC_MAP.Add('gb2312=eucgb2312_cn');
  CODEC_MAP.Add('big5=big5_tw');
  CODEC_NONE := TStringList.Create;
  CODEC_NONE.CaseSensitive := True;
  CODEC_NONE.Add('us-ascii');
end;

procedure AddCharset(const Charset: string; HeaderEnc: Integer;
  BodyEnc: Integer; const OutputCharset: string; HasOutputCharset: Boolean);
begin
  { only a header can take the shorter one of the two }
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
  { it has a codec from now on }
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
  { bytes of unknown meaning are kept as they are }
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
  { the name itself must be plain ASCII }
  if not CanEncode(AInputCharset, 'ascii') then
    raise ECharsetError.Create(AInputCharset);
  Cs := PyLower(AInputCharset);
  I := ALIASES.IndexOfName(Cs);
  if I >= 0 then
    InputCharset := ALIASES.ValueFromIndex[I]
  else
    InputCharset := Cs;
  { not in the table: these are the usual values }
  if not FindCharset(InputCharset, E) then
  begin
    E.HeaderEnc := ENC_SHORTEST;
    E.BodyEnc := ENC_BASE64;
    E.Output := ONone;
  end;
  { converted to another one, or not }
  if (not E.Output.Has) or (E.Output.S = '') then
    Conv := InputCharset
  else
    Conv := E.Output.S;
  HeaderEncoding := E.HeaderEnc;
  BodyEncoding := E.BodyEnc;
  { the new name may be an alias as well }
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
  { the name is not even ASCII }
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
  { not possible for a body }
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
  { compute both lengths and take the shorter one }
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
    { both forms have the same shape }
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
  { the bytes are written in the character set for the output }
  if OutputCodec.Has and (OutputCodec.S <> '') then
    Codec := OutputCodec.S
  else
    Codec := 'us-ascii';
  HeaderBytes := CharsetEncode(S, Codec);
  Module := GetEncoder(HeaderBytes);
  { nothing to encode }
  if Module = ENC_NONE then
    Exit(S);
  Result := ModuleHeaderEncode(Module, HeaderBytes, Codec);
end;

function NextMaxLength(var M: TMaxLengths): Integer;
begin
  { the first line is shorter, since the name of the header is on it }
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
    { #0 stands for None, as no real line has this }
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
  { the characters around the encoded text need room as well }
  Extra := Length(Charset) + RFC2047_CHROME_LEN;
  Result := nil;
  SetLength(Result, 0);
  K := 0;
  Current := '';
  MaxLen := NextMaxLength(MaxLengths) - Extra;
  Chars := CpChars(S);
  HasNone := False;
  { one character after the other, as none may be split }
  for Ch in Chars do
  begin
    ThisLine := Current + Ch;
    Len := ModuleHeaderLength(Module, CharsetEncode(ThisLine, Charset));
    { it does not fit any more, so the line ends before it }
    if Len > MaxLen then
    begin
      { nothing fits on the first line at all }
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
      { this character begins the next line }
      Current := Ch;
      MaxLen := NextMaxLength(MaxLengths) - Extra;
    end
    else
      Current := ThisLine;
  end;
  { what is left makes the last line }
  JoinedLine := Current;
  HeaderBytes := CharsetEncode(JoinedLine, Codec);
  Add(ModuleHeaderEncode(Module, HeaderBytes, Codec), False);
  if HasNone then ;
end;

function TCharset.BodyEncode(const S: string): string;
begin
  if S = '' then
    Exit(S);
  { the encoding was chosen together with the character set }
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
    { already bytes, so nothing to do }
    Result := B;
end;

function TCharset.Copy: TCharset;
begin
  Result := TCharset.Create(InputCharset);
  Result.InputCharset := InputCharset;
  { the caller may have changed these, so copy them too }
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
  { four characters for each three bytes, begun or not }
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
  { so many bytes give one line of the wanted length }
  MaxUnencoded := MaxLineLen * 3 div 4;
  I := 1;
  while I <= Length(S) do
  begin
    Enc := BytesToRaw(B2aBase64(BytesOf(System.Copy(S, I, MaxUnencoded))));
    { the end of the line is always a line feed at first }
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
      { the same error, raised anew }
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
  { characters that a header may hold without encoding }
  HeaderSafe = '-!*+/ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' +
    '0123456789';
  BodySafe = ' !"#$%&''()*+,-./0123456789:;<>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ' +
    '[\]^_`abcdefghijklmnopqrstuvwxyz{|}~'#9;
var
  C: Integer;
begin
  { at first each byte is encoded }
  for C := 0 to 255 do
    QUOPRI_MAP[C] := '=' + IntToHex(C, 2);
  QUOPRI_HEADER_MAP := QUOPRI_MAP;
  QUOPRI_BODY_MAP := QUOPRI_MAP;
  { then the harmless ones stand for themselves }
  for C := 1 to Length(HeaderSafe) do
    QUOPRI_HEADER_MAP[Ord(HeaderSafe[C])] := HeaderSafe[C];
  { a blank has a short form of its own in a header }
  QUOPRI_HEADER_MAP[Ord(' ')] := '_';
  for C := 1 to Length(BodySafe) do
    QUOPRI_BODY_MAP[Ord(BodySafe[C])] := BodySafe[C];
  QUOPRI_BODY_ENCODE_MAP := QUOPRI_BODY_MAP;
  { ends of lines stay as they are here }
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
  { differs if it has to be encoded }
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
    { one character or three }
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
  { the first text begins a line without blanks }
  if L.Count = 0 then
    L.Add(PyLStrip(S))
  { it still fits }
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
  { two digits make one byte }
  if (Length(Part) = 2) and IsHex(Part[1]) and IsHex(Part[2]) then
    Result := ChrStr(HexVal(Part[1]) * 16 + HexVal(Part[2]))
  { int() of Python takes one digit as well }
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
  { the table has 256 entries only }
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
    { each byte by the table }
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
  { shorter lines could not hold an encoded byte }
  if MaxLineLen < 4 then
    raise EPyValueError.Create('maxlinelen must be at least 4');
  if Body = '' then
    Exit(Body);
  { encode first, then break the lines }
  B := TranslateBody(Body);
  SoftBreak := '=' + Eol;
  { one place is kept for the = at the end }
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
        { do not break within =XX: here it began two places before }
        if Line[Stop - 2] = Ord('=') then
        begin
          Encoded.Add(CpString(Line, Start, Stop - 1));
          Start := Stop - 2;
        end
        { and here one place before }
        else if Line[Stop - 1] = Ord('=') then
        begin
          Encoded.Add(CpString(Line, Start, Stop));
          Start := Stop - 1;
        end
        { no encoded byte near the end, so just break the line }
        else
        begin
          Encoded.Add(CpString(Line, Start, Stop) + '=');
          Start := Stop;
        end;
      end;
      { a blank at the end of a line could get lost }
      if (Length(Line) > 0) and ((Line[High(Line)] = 32) or
        (Line[High(Line)] = 9)) then
      begin
        Last := Line[High(Line)];
        Room := Start - LastStart;
        { there is room to encode it }
        if Room >= 3 then
          Q := QuoprimimeQuote(Chr(Last))
        { or for a break behind it }
        else if Room = 2 then
          Q := Chr(Last) + SoftBreak
        { or it goes on a line of its own }
        else
          Q := SoftBreak + QuoprimimeQuote(Chr(Last));
        Encoded.Add(CpString(Line, Start, Length(Line) - 1) + Q);
      end
      else
        Encoded.Add(CpString(Line, Start));
    end;
    { the last line had an end, so keep it }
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
    { blanks at the end were not meant }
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
      { an ordinary character }
      if C <> '=' then
      begin
        Decoded := Decoded + C;
        Inc(I);
      end
      { = at the end of a line joins it with the next one }
      else if I + 1 = N then
      begin
        Inc(I);
        Continue;
      end
      { an encoded byte }
      else if (I + 2 < N) and (Length(Line[I + 1]) = 1) and
        IsHex(Line[I + 1][1]) and (Length(Line[I + 2]) = 1) and
        IsHex(Line[I + 2][1]) then
      begin
        Decoded := Decoded + QuoprimimeUnquote(Line[I] + Line[I + 1] +
          Line[I + 2]);
        Inc(I, 3);
      end
      { a = that means nothing stays as it is }
      else
      begin
        Decoded := Decoded + C;
        Inc(I);
      end;
      { the end of a line in the text }
      if I = N then
        Decoded := Decoded + Eol;
    end;
  end;
  { the text had no end of line at the end, so take it off again }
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
  { the short form of a blank }
  T := StringReplace(S, '_', ' ', [rfReplaceAll]);
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    { = and two digits }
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
  { the short form of a blank }
  T := StringReplace(Encoded, '_', ' ', [rfReplaceAll]);
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    { = and two digits; all else is kept }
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
  { a blank, a harmless character, or an encoded byte }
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
    { first check all characters, as Python does }
    // re.fullmatch(b'[A-Za-z0-9+/]*={0,2}', s)
    N := Length(S);
    I := 1;
    while (I <= N) and (S[I] in ['A'..'Z', 'a'..'z', '0'..'9', '+', '/']) do
      Inc(I);
    if (I <= N) and (S[I] = '=') then
      Inc(I);
    if (I <= N) and (S[I] = '=') then
      Inc(I);
    { something else follows }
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
  { the length must be a multiple of 4 }
  PadErr := Length(Encoded) mod 4;
  if PadErr <> 0 then
    MissingPadding := System.Copy('===', 1, 4 - PadErr)
  else
    MissingPadding := '';
  try
    { try it with strict rules first }
    Result := B64Dec(Encoded + MissingPadding, True);
    if PadErr <> 0 then
      Defects.Add(EInvalidBase64PaddingDefect.Create);
  except
    on EBinasciiError do
    begin
      try
        { then leave out what does not belong there }
        Result := B64Dec(Encoded, False);
        Defects.Add(EInvalidBase64CharactersDefect.Create);
      except
        on EBinasciiError do
        begin
          try
            { then with more padding }
            Result := B64Dec(Encoded + '==', False);
            Defects.Add(EInvalidBase64CharactersDefect.Create);
            Defects.Add(EInvalidBase64PaddingDefect.Create);
          except
            on EBinasciiError do
            begin
              { give up and return the text as it came }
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
  { four characters for each three bytes, begun or not }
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
  { the text has the form =?charset?encoding?text?= }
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
  { the language may follow after a star }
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
  { the bytes in their character set }
  try
    Result.Str := DecodeBytes(BString, Charset);
  except
    on ECodecsUnicodeDecodeError do
    begin
      Defects.Add(EUndecodableBytesDefect.Create('Encoded word contains ' +
        'bytes not decodable using ' + PythonReprStr(Charset) + ' charset'));
      { keep the bytes that have no meaning }
      Result.Str := DecodeBytes(BString, Charset, 'surrogateescape');
    end;
    on E: Exception do
      if (E is ECodecsLookupError) or (E is ECodecsUnicodeEncodeError) then
      begin
        { no such character set, so keep all bytes }
        Result.Str := DecodeBytes(BString, 'ascii', 'surrogateescape');
        if PyLower(Charset) <> 'unknown-8bit' then
          Defects.Add(ECharsetError.Create('Unknown charset ' +
            PythonReprStr(Charset) + ' in encoded word; decoded as ' +
            'unknown bytes'));
      end
      else
        { any other error is not for us }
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
  { bytes that came from a text we could not decode }
  if Charset = 'unknown-8bit' then
    BString := EncodeStr(S, 'ascii', 'surrogateescape')
  else
    BString := EncodeStr(S, Charset);
  Enc := Encoding;
  { choose the shorter one, but q if the difference is small, as it can be
    read }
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
  { the language goes to the character set, after a star }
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
  { a plain search, as the lists are short }
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(I);
  Result := -1;
end;

{ int(s) of Python: False for the ValueError. A number beyond Int64 is the
  largest or the smallest one. }
function PyIntOf(const S: string; out V: Int64): Boolean;
var
  Big: TBigNum;
begin
  V := 0;
  try
    if not StringX.PythonBigOfStr(S, Big) then
      Exit(False);
  except
    { too many digits }
    on EPyValueError do
      Exit(False);
  end;
  Result := True;
  if BigNum.BigCompare(Big, BigNum.BigFromInt64(High(Int64))) > 0 then
    V := High(Int64)
  else if BigNum.BigCompare(Big, BigNum.BigFromInt64(Low(Int64))) < 0 then
    V := Low(Int64)
  else
    V := BigNum.BigToInt64(Big);
end;

{ int(Digits) of a text for which isdigit() is True: the result is the number
  as text, and V is High(Int64) for one that is larger }
function IntOfDigits(const Digits: string; out V: Int64): string;
var
  Big: TBigNum;
begin
  { digits such as a superscript are no number for int() }
  if not StringX.PythonBigOfStr(Digits, Big) then
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      StringX.PythonReprStr(Digits));
  Result := BigNum.BigToString(Big);
  if BigNum.BigCompare(Big, BigNum.BigFromInt64(High(Int64))) > 0 then
    V := High(Int64)
  else
    V := BigNum.BigToInt64(Big);
end;

{ A < B of two such numbers }
function NumberLess(VA, VB: Int64; const TextA, TextB: string): Boolean;
begin
  if (VA <> VB) or (VA < High(Int64)) then
    Exit(VA < VB);
  { only the texts tell numbers beyond Int64 apart }
  if Length(TextA) <> Length(TextB) then
    Exit(Length(TextA) < Length(TextB));
  Result := TextA < TextB;
end;

function ParseDateTzRaw(const Data: string; out D: TParsedDate): Boolean;
const
  { as seconds it still is an Int64, and far beyond any zone }
  MAX_ZONE = Int64(100000000000000000);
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
  { only white space }
  if Length(Parts) = 0 then
    Exit;
  { the day of the week is not needed }
  if EndsWith(Parts[0], ',') or (IndexIn(PyLower(Parts[0]), DAYNAMES) >= 0)
  then
    Parts := System.Copy(Parts, 1, MaxInt)
  else
  begin
    { the day of the week without a blank after the comma }
    I := LastDelimiter(',', Parts[0]);
    if I > 0 then
      Parts[0] := System.Copy(Parts[0], I + 1, MaxInt);
  end;
  { a date with hyphens in one piece, such as 1-Jan-2000 }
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
  { the zone may stick to the time }
  if Length(Parts) = 4 then
  begin
    S := Parts[3];
    I := Pos('+', S);
    if I = 0 then
      I := Pos('-', S);
    { cut before the sign }
    if I > 1 then
    begin
      SetLength(Parts, 5);
      Parts[3] := System.Copy(S, 1, I - 1);
      Parts[4] := System.Copy(S, I, MaxInt);
    end
    { no zone at all }
    else
    begin
      SetLength(Parts, 5);
      Parts[4] := '';
    end;
  end;
  { something is missing }
  if Length(Parts) < 5 then
    Exit;
  Dd := Parts[0];
  Mm := Parts[1];
  Yy := Parts[2];
  TmS := Parts[3];
  Tz := Parts[4];
  if (Dd = '') or (Mm = '') or (Yy = '') then
    Exit;
  { the month may stand before the day }
  Mm := PyLower(Mm);
  if IndexIn(Mm, MONTHNAMES) < 0 then
  begin
    T := Mm;
    Mm := PyLower(Dd);
    Dd := T;
    { neither of the two is a month }
    if IndexIn(Mm, MONTHNAMES) < 0 then
      Exit;
  end;
  Mi := IndexIn(Mm, MONTHNAMES) + 1;
  { the long names follow after the short ones }
  if Mi > 12 then
    Dec(Mi, 12);
  if CpLast(Dd) = ',' then
    Dd := CpAllButLast(Dd);
  { time and year may have changed places }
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
  { no year here, so year and zone may have changed places }
  if not PyStr.IsDigit(CpFirst(Yy)) then
  begin
    T := Yy;
    Yy := Tz;
    Tz := T;
  end;
  if CpLast(TmS) = ',' then
    TmS := CpAllButLast(TmS);
  { hours, minutes and perhaps seconds }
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
  { dots between the numbers are fine too }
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
  { all of them must be numbers }
  if not (PyIntOf(Yy, VYy) and PyIntOf(Dd, VDd) and PyIntOf(Thh, VThh) and
    PyIntOf(Tmm, VTmm) and PyIntOf(Tss, VTss)) then
    Exit;
  { two digits: up to 68 for this century }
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
  { a name for the zone }
  K := IndexIn(Tz, TZNAMES);
  if K >= 0 then
  begin
    TzOffset := TZVALUES[K];
    HasTz := True;
  end
  { or a number such as +0100 }
  else
  begin
    if PyIntOf(Tz, TzOffset) then
      HasTz := True;
    { -0000 means that the zone is not known }
    if HasTz and (TzOffset = 0) and StartsWith(Tz, '-') then
      HasTz := False;
    if TzOffset > MAX_ZONE then
      TzOffset := MAX_ZONE
    else if TzOffset < -MAX_ZONE then
      TzOffset := -MAX_ZONE;
  end;
  { from hours and minutes to seconds }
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
  { these three have fixed values, as in Python }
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
  { no date at all }
  if not Result then
    Exit;
  { no zone counts as UTC here }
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
  { 719163 is the number of the first of January 1970 }
  Result := DateOrdinal(DateCreate(Y, M, 1)) - 719163 + Dd - 1;
end;

{ a number as mktime() takes it }
function CInt(V: Int64): Integer;
begin
  if (V = High(Int64)) or (V = Low(Int64)) then
    raise EPyOverflowError.Create('Python int too large to convert to C long');
  if V > High(Integer) then
    raise EPyOverflowError.Create('signed integer is greater than maximum');
  if V < Low(Integer) then
    raise EPyOverflowError.Create('signed integer is less than minimum');
  Result := V;
end;

function MkTimeTz(const D: TParsedDate): Int64;
var
  T: Int64;
  Local: TStructTime;
begin
  { without a zone it is taken as local time }
  if not D.TzOffset.Has then
  begin
    Local := Default(TStructTime);
    Local.TmYear := CInt(D.Year);
    Local.TmMon := CInt(D.Month);
    Local.TmMday := CInt(D.Day);
    Local.TmHour := CInt(D.Hour);
    Local.TmMin := CInt(D.Minute);
    Local.TmSec := CInt(D.Second);
    Local.TmWday := CInt(D.Weekday);
    Local.TmYday := CInt(D.Yearday);
    Local.TmIsdst := -1;
    Exit(Round(TimeX.MkTime(Local)));
  end;
  { calendar.timegm }
  T := DaysFromCivil(D.Year, D.Month, D.Day) * 86400 + D.Hour * 3600 +
    D.Minute * 60 + D.Second;
  { take the zone away to get UTC }
  Result := T - D.TzOffset.V;
end;

function Quote(const S: string): string;
begin
  { the backslash first, or it would hit the new ones }
  Result := StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]), '"',
    '\"', [rfReplaceAll]);
end;

{ ==== utils.py ==== }

var
  RandomBitsState: QWord = 0;

{ random.getrandbits(64), splitmix64 seeded by the clock }
{$PUSH}{$Q-}{$R-}
function RandomBits: QWord;
begin
  { set once, never to zero }
  if RandomBitsState = 0 then
    RandomBitsState := QWord(Trunc(Now * 86400000.0)) xor
      (QWord(GetProcessID) shl 32) or 1;
  { one step of the generator, then the bits are mixed }
  RandomBitsState := RandomBitsState + QWord($9E3779B97F4A7C15);
  Result := RandomBitsState;
  Result := (Result xor (Result shr 30)) * QWord($BF58476D1CE4E5B9);
  Result := (Result xor (Result shr 27)) * QWord($94D049BB133111EB);
  Result := Result xor (Result shr 31);
end;
{$POP}

function HasSurrogates(const S: string): Boolean;
begin
  { s.encode() raises for a lone surrogate }
  Result := not CanEncode(S, 'utf-8');
end;

function Sanitize(const S: string): string;
begin
  { what cannot be decoded gets a replacement character }
  Result := DecodeBytes(EncodeStr(S, 'utf-8', 'surrogateescape'), 'utf-8',
    'replace');
end;

function FormatAddr(const Name, Address: string; Charset: TCharset): string;
var
  Quotes, N: string;
  I: Integer;
begin
  { raises an error if the address is not plain ASCII }
  EncodeStr(Address, 'ascii');
  if Name <> '' then
  begin
    { the name has to be encoded then }
    if not CanEncode(Name, 'ascii') then
      Exit(Charset.HeaderEncode(Name) + ' <' + Address + '>');
    Quotes := '';
    { such characters need quotes around the name }
    for I := 1 to Length(Name) do
      if Name[I] in [']', '[', '\', '(', ')', '<', '>', '@', ',', ':', ';',
        '"', '.'] then
      begin
        Quotes := '"';
        Break;
      end;
    N := '';
    { these two need a backslash even within quotes }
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
    { check the address first, as Python does }
    EncodeStr(Address, 'ascii');
    C := TCharset.Create(Charset);
    try
      Result := FormatAddr(Name, Address, C);
    finally
      C.Free;
    end;
  end
  else
    { not needed for a plain name }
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
  { the sign does not count for the width }
  Result := IntToStr(Abs(V));
  while Length(Result) < W do
    Result := '0' + Result;
  if V < 0 then
    Result := '-' + Result;
end;

function FormatTimetupleAndZone(const Dt: TDateTimeRec; const Zone: string):
  string;
begin
  { always in English, whatever the locale says }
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
  { whole microseconds, so that no error adds up }
  Micro := Round(TimeVal * 1000000);
  Secs := Micro div 1000000;
  Micro := Micro mod 1000000;
  { before 1970 the parts must not be negative }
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
  { GMT may only be written if it is true }
  if UseGmt then
  begin
    if (not Dt.HasTz) or (Dt.OffsetSeconds <> 0) or
      (Dt.OffsetMicroseconds <> 0) then
      raise EPyValueError.Create('usegmt option requires a UTC datetime');
    Zone := 'GMT';
  end
  { no zone known }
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
    { seconds only if there are some }
    if Off mod 60 <> 0 then
      Zone := Zone + Pad(Off mod 60, 2);
    if Dt.OffsetMicroseconds <> 0 then
      Zone := Zone + '.' + Pad(Abs(Dt.OffsetMicroseconds), 6);
  end;
  Result := FormatTimetupleAndZone(Dt, Zone);
end;

function FormatDate(TimeVal: Double; LocalTime: Boolean; UseGmt: Boolean):
  string;
var
  Dt: TDateTimeRec;
begin
  Dt := UtcFromTimestamp(TimeVal);
  { the same moment in the zone of the computer, as it was then }
  if LocalTime then
  begin
    Dt := DateTimeLocal.AsLocalTimezone(Dt);
    UseGmt := False;
  end
  { without a zone it ends with -0000 }
  else if not UseGmt then
    Dt.HasTz := False;
  Result := FormatDatetime(Dt, UseGmt);
end;

function FormatDate(LocalTime: Boolean; UseGmt: Boolean): string;
begin
  Result := FormatDate(TimeX.PyTime, LocalTime, UseGmt);
end;

function LocalTime: TDateTimeRec;
begin
  Result := LocalTime(DateTimeX.DateTimeNow);
end;

function LocalTime(const Dt: TDateTimeRec; Fold: Integer): TDateTimeRec;
begin
  { dt.astimezone() }
  Result := DateTimeLocal.AsLocalTimezone(Dt, Fold);
end;

function MakeMsgid(const IdString: TOptStr; const Domain: TOptStr): string;
var
  TimeVal: Int64;
  Id, Dom: string;
  R: QWord;
begin
  { hundredths of a second }
  TimeVal := Trunc(TimeX.PyTime * 100);
  R := RandomBits;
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

{ timezone(timedelta(seconds=V)) as its offset }
function ZoneOffset(V: Int64): Integer;
var
  Days, Seconds: Int64;
  Text: string;
begin
  Days := V div 86400;
  Seconds := V mod 86400;
  { the seconds of a timedelta are never negative }
  if Seconds < 0 then
  begin
    Dec(Days);
    Inc(Seconds, 86400);
  end;
  if (Days > High(Integer)) or (Days < Low(Integer)) then
    raise EPyOverflowError.Create('Python int too large to convert to C int');
  if Abs(Days) > 999999999 then
    raise EPyOverflowError.Create('days=' + IntToStr(Days) +
      '; must have magnitude <= 999999999');
  if Abs(V) >= 86400 then
  begin
    Text := 'days=' + IntToStr(Days);
    if Seconds <> 0 then
      Text := Text + ', seconds=' + IntToStr(Seconds);
    raise EPyValueError.Create('offset must be a timedelta strictly between ' +
      '-timedelta(hours=24) and timedelta(hours=24), not ' +
      'datetime.timedelta(' + Text + ').');
  end;
  Result := V;
end;

function ParsedateToDatetime(const Data: string): TDateTimeRec;
var
  Zone, Year, Month, Day, Hour, Minute, Second: Integer;
  D: TParsedDate;
begin
  { no date in it }
  if not ParseDateTzRaw(Data, D) then
    raise EPyValueError.Create('Invalid date value or format "' + Data + '"');
  Zone := 0;
  if D.TzOffset.Has then
    Zone := ZoneOffset(D.TzOffset.V);
  try
    { one after the other, as the first that is too large raises }
    Year := CInt(D.Year);
    Month := CInt(D.Month);
    Day := CInt(D.Day);
    Hour := CInt(D.Hour);
    Minute := CInt(D.Minute);
    Second := CInt(D.Second);
    Result := DateTimeX.DateTimeCreate(Year, Month, Day, Hour, Minute,
      Second, 0);
    { without a zone in the text it stays open }
    Result.HasTz := D.TzOffset.Has;
    Result.OffsetSeconds := Zone;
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
    { quotes: take away the backslashes too }
    if StartsWith(S, '"') and EndsWith(S, '"') then
      Exit(StringReplace(StringReplace(System.Copy(S, 2, Length(S) - 2),
        '\\', '\', [rfReplaceAll]), '\"', '"', [rfReplaceAll]));
    { brackets around an address }
    if StartsWith(S, '<') and EndsWith(S, '>') then
      Exit(System.Copy(S, 2, Length(S) - 2));
  end;
  Result := S;
end;

function DecodeRfc2231(const S: string): TRfc2231;
var
  Parts: TStringArray;
begin
  { character set, language and text, parted by single quotes }
  Parts := PySplitSep(S, '''', 2);
  { only a text }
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
  { the bytes in the given character set }
  B := EncodeStr(S, Encoding, 'strict');
  Result := '';
  for I := 1 to Length(B) do
    { letters, digits and few signs stay }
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
    { bytes next to each other are decoded together }
    if Buf <> '' then
    begin
      Res := Res + DecodeBytes(Buf, Encoding, 'replace');
      Buf := '';
    end;
  end;

begin
  { nothing to do }
  if Pos('%', S) = 0 then
    Exit(S);
  Res := '';
  Buf := '';
  { the bytes of the str are its UTF-8; each %XX is one byte }
  Chars := CpChars(S);
  I := 0;
  while I <= High(Chars) do
  begin
    { % and two digits }
    if (Chars[I] = '%') and (I + 2 <= High(Chars)) and
      (Length(Chars[I + 1]) = 1) and IsHex(Chars[I + 1][1]) and
      (Length(Chars[I + 2]) = 1) and IsHex(Chars[I + 2][1]) then
    begin
      Buf := Buf + Chr(HexVal(Chars[I + 1][1]) * 16 + HexVal(Chars[I + 2][1]));
      Inc(I, 3);
    end
    else
    begin
      { plain ASCII is the same in each character set }
      if Ord(Chars[I][1]) < $80 then
        Buf := Buf + Chars[I]
      { a character that needs no decoding }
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
  { without both there is only the encoded text }
  if (not Charset.Has) and (not Language.Has) then
    Exit(Q);
  if not Language.Has then
    L := ''
  else
    L := Language.S;
  if Charset.Has then
    Result := Charset.S + '''' + L + '''' + Q
  { Python writes None as a word here }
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
    NumText, Value: string;
    Encoded: Boolean;
  end;
  TContinuations = array of TContinuation;

function ContLess(const A, B: TContinuation): Boolean;
begin
  { tuple comparison of (num, value, encoded); None < int raises in
    Python 3, so a mixed list is a TypeError }
  if A.Num.Has and not B.Num.Has then
    raise EPyTypeError.Create('''<'' not supported between instances of ' +
      '''int'' and ''NoneType''');
  if B.Num.Has and not A.Num.Has then
    raise EPyTypeError.Create('''<'' not supported between instances of ' +
      '''NoneType'' and ''int''');
  if A.Num.Has and (A.NumText <> B.NumText) then
    { by number first }
    Exit(NumberLess(A.Num.V, B.Num.V, A.NumText, B.NumText));
  if A.Value <> B.Value then
    { then by the text }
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
    { stops at equal ones, so their order stays }
    while (J >= 0) and ContLess(T, C[J]) do
    begin
      C[J + 1] := C[J];
      Dec(J);
    end;
    C[J + 1] := T;
  end;
end;

{ rfc2231_continuation.match(name): ^(?P<name>\w+)\*((?P<num>[0-9]+)\*?)?$ }
function MatchContinuation(const Name: string; out BaseName: string;
  out Num: TOptInt; out NumText: string): Boolean;
var
  I, J, L: Integer;
  S: string;
begin
  BaseName := '';
  NumText := '';
  Result := False;
  Num.Has := False;
  Num.V := 0;
  S := Name;
  { $ also matches before a final newline }
  if EndsWith(S, #10) then
    S := System.Copy(S, 1, Length(S) - 1);
  L := Length(S);
  { \w+ is greedy and backtracks, but \* ends it }
  I := Pos('*', S);
  { a name and a star are needed }
  if I < 2 then
    Exit;
  BaseName := System.Copy(S, 1, I - 1);
  { re.ASCII: only its letters and digits }
  for J := 1 to Length(BaseName) do
    if not (BaseName[J] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Exit;
  Inc(I);
  { the star alone is fine }
  if I > L then
    Exit(True);
  J := I;
  while (J <= L) and (S[J] in ['0'..'9']) do
    Inc(J);
  { something else than a number }
  if J = I then
    Exit(False);
  if (J <= L) and (S[J] = '*') then
    Inc(J);
  { nothing may follow }
  if J <= L then
    Exit(False);
  Num.Has := True;
  { the star at the end is no part of the number }
  NumText := IntOfDigits(System.Copy(S, I, J - I - Ord(S[J - 1] = '*')),
    Num.V);
  Result := True;
end;

function DecodeParams(const Params: TParams): TParams;
var
  NewParams: TParams;
  Names: TStringList;
  Conts: array of TContinuations;
  I, K, N: Integer;
  Name, Value, BaseName, NumText, S, Joined: string;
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
  { the first one is the value of the header itself }
  AddNew(Params[0].Name, Params[0].Value);
  Names := TStringList.Create;
  try
    Names.CaseSensitive := True;
    for I := 1 to High(Params) do
    begin
      Name := Params[I].Name;
      { a star at the end: the text is encoded }
      Encoded := EndsWith(Name, '*');
      Value := Unquote(Params[I].Value.Value);
      if MatchContinuation(Name, BaseName, Num, NumText) then
      begin
        { parts of the same parameter are collected }
        K := Names.IndexOf(BaseName);
        if K < 0 then
        begin
          K := Names.Add(BaseName);
          SetLength(Conts, K + 1);
        end;
        N := Length(Conts[K]);
        SetLength(Conts[K], N + 1);
        Conts[K][N].Num := Num;
        Conts[K][N].NumText := NumText;
        Conts[K][N].Value := Value;
        Conts[K][N].Encoded := Encoded;
      end
      { an ordinary parameter }
      else
        AddNew(Name, PV('"' + Quote(Value) + '"'));
    end;
    for K := 0 to Names.Count - 1 do
    begin
      Joined := '';
      Extended := False;
      { the parts may come in any order }
      SortContinuations(Conts[K]);
      for I := 0 to High(Conts[K]) do
      begin
        S := Conts[K][I].Value;
        { only the parts with a star are encoded }
        if Conts[K][I].Encoded then
        begin
          S := UrlUnquote(S, 'latin-1');
          Extended := True;
        end;
        Joined := Joined + S;
      end;
      Value := Quote(Joined);
      { the whole text begins with character set and language }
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
  { only a text }
  if not Value.IsTuple then
    Exit(Unquote(Value.Value));
  if Value.Charset.Has then
    Charset := Value.Charset.S
  else
    { the caller knows a better guess }
    Charset := FallbackCharset;
  { each character stands for one byte }
  RawBytes := RawUnicodeEscape(Value.Value);
  try
    Result := DecodeBytes(RawBytes, Charset, Errors);
  except
    on ECodecsLookupError do
      { no such character set, so return it as it is }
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
    { the two characters that begin an encoded word }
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
        { up to ?= on the same line }
        while (K <= L - 1) and not ((S[K] = '?') and (S[K + 1] = '=')) do
        begin
          if S[K] = #10 then
            Break;
          Inc(K);
        end;
        if (K <= L - 1) and (S[K] = '?') and (S[K + 1] = '=') then
        begin
          { the place, and the three parts }
          MStart := I;
          MEnd := K + 2;
          Charset := System.Copy(S, I + 2, J - I - 2);
          Encoding := S[J + 1];
          Encoded := System.Copy(S, J + 3, K - J - 3);
          Exit(True);
        end;
      end;
    end;
    { no match here, try the next place }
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
    { the text in front of the encoded word }
    Add(System.Copy(Line, Pos0, MS - Pos0));
    Add(Cs);
    Add(En);
    Add(Ed);
    Pos0 := ME;
  end;
  { and the text after the last one }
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
    { the header knows its parts already }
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
  { nothing is encoded, so there is only one part }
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
    { text and encoded words in turn }
    Parts := EcreSplit(Lines[I]);
    First := True;
    P := 0;
    while P <= High(Parts) do
    begin
      Unencoded := Parts[P];
      Inc(P);
      { blanks at the begin of a line only come from folding }
      if First then
      begin
        Unencoded := PyLStrip(Unencoded);
        First := False;
      end;
      { a text without an encoding }
      if Unencoded <> '' then
        AddWord(Unencoded, ONone, ONone);
      { then the encoded word after it }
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
  { blanks between two encoded words do not count }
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
    { a text that was not encoded }
    if not Kept[K].Encoding.Has then
      AddDecoded(Kept[K].S, False, Kept[K].Charset)
    { quoted printable }
    else if Kept[K].Encoding.S = 'q' then
      AddDecoded(QuoprimimeHeaderDecode(Kept[K].S), False, Kept[K].Charset)
    { base64, perhaps without its padding }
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
    { all parts as bytes from here on }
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
    { another character set begins a new part }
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
    { plain texts are joined with a blank }
    else if not LastCharset.Has then
      LastWord := LastWord + ' ' + Word
    else
      LastWord := LastWord + Word;
  end;
  { the last part was not stored yet }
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
      { '' is the usual character set }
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
    { no half made header for the caller }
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

{ white space and text in pairs make one line }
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
  { all from this place on }
  Result := System.Copy(Items, I, MaxInt);
  SetLength(Items, I);
end;

function TAccumulator.Pop: TFwsPart;
begin
  { as in Python, there is an empty pair }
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
  { the name of the header counts for the first line }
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
  { a line with the name of the header is never empty }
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
  { the first line begins with the name of the header }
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
  { the last line is still open }
  NewLine;
  Result := JoinList(LineSep, Lines);
end;

procedure TValueFormatter.NewLine;
var
  EndOfLine: TFwsPart;
begin
  { a transition at the end of a line is not needed }
  EndOfLine := CurrentLine.Pop;
  if not ((EndOfLine.Fws = ' ') and (EndOfLine.Part = '')) then
    CurrentLine.Push(EndOfLine.Fws, EndOfLine.Part);
  if CurrentLine.Len > 0 then
  begin
    { blanks alone go to the line before }
    if CurrentLine.IsOnlyWs and (Lines.Count > 0) then
      Lines[Lines.Count - 1] := Lines[Lines.Count - 1] + CurrentLine.Str
    else
      Lines.Add(CurrentLine.Str);
  end;
  CurrentLine.Reset;
end;

procedure TValueFormatter.AddTransition;
begin
  { a blank between two parts, where a line may also break }
  CurrentLine.Push(' ', '');
end;

function TValueFormatter.MaxLengths: TMaxLengths;
begin
  { what is left on this line, and on each line that follows }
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
  { plain text can break at blanks }
  if Charset.HeaderEncoding = ENC_NONE then
  begin
    AsciiSplit(Fws, S, SplitChars);
    Exit;
  end;
  M := MaxLengths;
  EncodedLines := Charset.HeaderEncodeLines(S, M);
  if Length(EncodedLines) = 0 then
    { nothing came out }
    Exit;
  FirstLine := EncodedLines[0];
  EncodedLines := System.Copy(EncodedLines, 1, MaxInt);
  { #0 stands for None }
  if FirstLine <> #0 then
    { the first piece goes on the current line }
    AppendChunk(Fws, FirstLine);
  if Length(EncodedLines) = 0 then
    Exit;
  { the last piece stays open for what follows }
  LastLine := EncodedLines[High(EncodedLines)];
  SetLength(EncodedLines, Length(EncodedLines) - 1);
  NewLine;
  CurrentLine.Push(ContinuationWs, LastLine);
  { the pieces between fill a line each }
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
    { white space makes a piece of its own }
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
  { so that white space and text come in pairs }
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
  { too long, so look for a place to break }
  if CurrentLine.Len > MaxLen then
  begin
    Found := False;
    I := 0;
    Chars := CpChars(SplitChars);
    { the first of the signs is the best place }
    for C := 0 to High(Chars) do
    begin
      Ch := Chars[C];
      I := CurrentLine.PartCount - 1;
      { from the right, for the longest line }
      while I >= 1 do
      begin
        { a blank may stand in front of a part }
        if PyIsSpace(Ch) then
        begin
          F := CurrentLine.Items[I].Fws;
          if (F <> '') and (CpFirst(F) = Ch) then
            Break;
        end;
        { another sign stands at the end of the part before }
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
    { no such place in this line }
    if not Found then
    begin
      P := CurrentLine.Pop;
      { put it on a new line, unless this one is new already }
      if CurrentLine.InitialSize > 0 then
      begin
        NewLine;
        if P.Fws = '' then
          P.Fws := ' ';
      end;
      CurrentLine.Push(P.Fws, P.Part);
      Exit;
    end;
    { the line ends before this part }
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
  { the header owns all its character sets }
  if Charset = '' then
    FCharset := OwnCharset(USASCII.Copy)
  else
    FCharset := OwnCharset(TCharset.Create(Charset));
  FContinuationWs := ContinuationWs;
  SetLength(FChunks, 0);
  if S.Has then
    { the first part, if the caller gave one }
    Append(S.S, FCharset, Errors);
  if MaxLineLen < 0 then
    MaxLineLen := 78;
  FMaxLineLen := MaxLineLen;
  if HeaderName = '' then
    FHeaderLen := 0
  else
    { a colon and a blank follow the name }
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
  { blanks, brackets and the backslash }
  Result := PyIsSpace(S) or (S = '(') or (S = ')') or (S = '\');
end;

function THeader.ChunkCount: Integer;
begin
  { parts with the same character set are joined first }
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

function TValueObject.IsStr: Boolean;
begin
  { True only for values that are texts in Python }
  Result := False;
end;

function TValueObject.PyTypeName: string;
begin
  Result := ClassName;
  { the name without its T }
  Delete(Result, 1, 1);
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
    { bytes without a meaning get replacement characters }
    if IsUnknown8bit(NextCs) then
      S := DecodeBytes(EncodeStr(S, 'ascii', 'surrogateescape'), 'ascii',
        'replace');
    { a blank between two parts may be needed }
    if Any then
    begin
      { not if there is one already }
      HasSpace := (S <> '') and NonCText(CpFirst(S));
      { the part before was encoded }
      if not IsNoneOrAscii(LastCs) then
      begin
        if IsNoneOrAscii(NextCs) and not HasSpace then
        begin
          Uchunks := Uchunks + ' ';
          NextNone := True;
        end;
      end
      { this part is encoded, the one before was not }
      else if (not IsNoneOrAscii(NextCs)) and not LastSpace then
        Uchunks := Uchunks + ' ';
    end;
    LastSpace := (S <> '') and NonCText(CpLast(S));
    if NextNone then
      { the blank has been set, so forget the part before }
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
  { the usual one of this header }
  if Charset = nil then
    Charset := FCharset;
  if Charset.OutputCodec.Has and (Charset.OutputCodec.S <> '') then
    OutputCharset := Charset.OutputCodec.S
  else
    OutputCharset := 'us-ascii';
  { can the text be written in this character set at all }
  if OutputCharset <> UNKNOWN8BIT then
  begin
    try
      EncodeStr(S, OutputCharset, Errors);
    except
      on ECodecsUnicodeEncodeError do
      begin
        { the caller chose it, so it is an error }
        if OutputCharset <> 'us-ascii' then
          raise;
        { not plain ASCII, so take UTF-8 }
        Charset := OwnCharset(UTF8.Copy);
      end;
    end;
  end;
  { the character set belongs to someone else }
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
  { keep the bytes that have no meaning }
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
  { what was set when the header was made }
  if MaxLineLen < 0 then
    MaxLineLen := FMaxLineLen;
  { 0 means no limit }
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
      { as in Str: a blank between the parts where it is needed }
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
      { the text may bring its own line breaks }
      Lines := PySplitLines(S);
      if Length(Lines) > 0 then
        Formatter.Feed('', Lines[0], Charset)
      else
        Formatter.Feed('', '', Charset);
      for K := 1 to High(Lines) do
      begin
        Formatter.NewLine;
        { encoded lines are blank at the front only once }
        if Charset.HeaderEncoding <> ENC_NONE then
          Formatter.Feed(FContinuationWs, ' ' + PyLStrip(Lines[K]), Charset)
        { plain lines keep their white space }
        else
        begin
          SLine := PyLStrip(Lines[K]);
          Fws := System.Copy(Lines[K], 1, Length(Lines[K]) - Length(SLine));
          Formatter.Feed(Fws, SLine, Charset);
        end;
      end;
      { a text with several lines ends its last one as well }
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
    { this could smuggle in another header }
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
      { the first part has none before it }
      if LastCharset = nil then
        Same := False
      else
        { the same character set, so join them }
        Same := LastCharset.Equals(FChunks[I].Charset.Str);
      if Same then
        LastChunk.Add(FChunks[I].S)
      else
      begin
        { store what was collected so far }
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
    { the last one }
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
  { the last one who lets go of the holder frees the value }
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
  { the three kinds: None, an object, or a text }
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
  { the values come as text here, as Python writes them }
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
  { the usual values of a policy }
  RaiseOnDefect := False;
  Linesep := #10;
  CteType := '8bit';
  MaxLineLength.Has := True;
  MaxLineLength.V := 78;
  MangleFrom := False;
  MessageFactory := nil;
  VerifyGeneratedHeaders := True;
  { only what was set by the caller is shown by Repr }
  FSetNames := nil;
end;

constructor TPolicy.CreateKw(const Kw: array of string);
var
  I: Integer;
begin
  Create;
  I := 0;
  { names and values in turn }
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
  { each name only once }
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
    { None means no limit }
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
    { a class has no text form here }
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
  { as Python shows the value }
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
  { the text itself, not its Python form }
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
  { the same class as this one }
  Result := TPolicyClass(ClassType).Create;
  try
    Result.CopyFrom(Self);
    I := 0;
    while I + 1 <= High(Kw) do
    begin
      { the name must be known }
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
    { only what was set there, in the order in which it was set }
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
  { raise it, or keep it with the message }
  if RaiseOnDefect then
    raise Defect;
  RegisterDefect(Obj, Defect);
end;

procedure TPolicy.RegisterDefect(Obj: TMessage; Defect: EMessageDefect);
begin
  Obj.Defects.Add(Defect);
end;

function TPolicy.GetUtf8: Boolean;
begin
  Result := False;
  { only the new policies have this one }
  raise EPyAttributeError.Create('''' + PyClassName + ''' object has no ' +
    'attribute ''utf8''');
end;

function TPolicy.HeaderMaxCount(const Name: string): Integer;
begin
  { 0 means that a header may occur any number of times }
  Result := 0;
end;

constructor TCompat32.Create;
begin
  inherited Create;
  { the old policy writes >From in the text }
  MangleFrom := True;
end;

class function TCompat32.PyClassName: string;
begin
  Result := 'Compat32';
end;

function TCompat32.SanitizeHeader(const Name: string;
  const Value: TFieldValue): TFieldValue;
begin
  { an object is fine already }
  if not FVIsStr(Value) then
    Exit(Value);
  { it came from bytes that are not plain ASCII }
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
  { the name and the rest of the line }
  Parts := PySplitSep(SourceLines[0], ':', 1);
  if Length(Parts) <> 2 then
    raise EPyValueError.CreateFmt(
      'not enough values to unpack (expected 2, got %d)', [Length(Parts)]);
  Value := Parts[1];
  { the lines stay folded }
  for I := 1 to High(SourceLines) do
    Value := Value + SourceLines[I];
  { no blanks at the front, no line break at the end }
  Value := StripChars(Value, ' '#9#13#10, True, False);
  Result.Name := Parts[0];
  Result.Value := FVStr(StripChars(Value, #13#10, False, True));
end;

function TCompat32.HeaderStoreParse(const Name: string;
  const Value: TFieldValue): TField;
begin
  { stored as it came }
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
  { with 8 bits allowed the bytes are written as they are }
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
      { bytes that are not plain ASCII }
      if HasSurrogates(Value.S) then
      begin
        if Sanitize then
        begin
          H := THeader.Create(OS(Value.S), UNKNOWN8BIT, -1, Name);
          OwnH := True;
        end
        { or leave them alone }
        else
          Result := Result + Value.S;
      end
      else
      begin
        H := THeader.Create(OS(Value.S), '', -1, Name);
        OwnH := True;
      end;
    end
    { an object: only a header can be folded }
    else if not Value.IsNone then
    begin
      if not (Value.V.Obj is THeader) then
        raise EPyAttributeError.Create('''' + Value.V.Obj.ClassName +
          ''' object has no attribute ''encode''');
      H := THeader(Value.V.Obj);
    end;
    if H <> nil then
    begin
      { 0 means no limit }
      MaxLineLen := 0;
      if MaxLineLength.Has then
        MaxLineLen := MaxLineLength.V;
      Result := Result + H.Encode(';, '#9, MaxLineLen, Linesep);
    end;
    Result := Result + Linesep;
  finally
    { the one from the caller stays }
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
  { a parameter with a value, or one without }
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
{ the rules of Python for negative and large bounds }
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
    { compare at each place }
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
      { go on behind it, as they do not overlap }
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
  { no other parameter follows }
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
  { without a value only the name is written }
  if ParamTruth(Value) then
  begin
    if Value.V.IsTuple then
    begin
      { the star tells that the value is encoded }
      P := P + '*';
      V := EncodeRfc2231(Value.V.Value, Value.V.Charset, Value.V.Language);
      Exit(P + '=' + V);
    end;
    V := Value.V.Value;
    { other characters are written as UTF-8 }
    if not CanEncode(V, 'ascii') then
    begin
      P := P + '*';
      V := EncodeRfc2231(V, OS('utf-8'), OS(''));
      Exit(P + '=' + V);
    end;
    { quotes always, or only where they are needed }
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
  { so each parameter begins with a semicolon }
  S := ';' + Str0;
  Start := 0;
  while PyFind(S, ';', Start) = Start do
  begin
    Inc(Start);
    { the semicolon at the end of this one }
    Stop := PyFind(S, ';', Start);
    Ind := Start;
    Diff := 0;
    while Stop > 0 do
    begin
      { count the quotes: within a quoted text the semicolon does not count }
      Diff := Diff + PyCount(S, '"', Ind, Stop) - PyCount(S, '\"', Ind, Stop);
      if Diff mod 2 = 0 then
        Break;
      OldStop := Stop;
      { go on to the next one }
      Stop := Ind;
      Ind := PyFind(S, ';', OldStop + 1);
    end;
    { the last one ends with the text }
    if Stop < 0 then
      Stop := Length(S);
    I := PyFind(S, '=', Start, Stop);
    if I = -1 then
      { no value }
      F := Slice(S, Start, Stop)
    else
      { the name in lower case, without blanks around the = }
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
    { bytes know only these ends of lines }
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
  { a sign, 0o and underscores are allowed, as in Python }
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
    { an underscore only between two digits }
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
    { look for the line with begin, the mode and the name }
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
  { no such line, so it is no text of this kind }
  if not Found then
    Exit(False);
  while I <= High(Lines) do
  begin
    Line := Lines[I];
    Inc(I);
    { the end is missing }
    if Line = '' then
      Exit(False)
    else if StripChars(Line, ' '#9#13#10#12, True, True) = 'end' then
      Break;
    try
      { one line of up to 45 bytes }
      Res := Res + BytesToRaw(A2bUu(BytesOf(Line)));
    except
      on EBinasciiValueError do
      begin
        { some programs write lines that are too long, so cut it }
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
    { the old policy, as in Python }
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
  { what was wrong with the text while it was read }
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
    { the same class of defect with the same line }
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
      { the parts are copied with all that lies below them }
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
  { no limit for the headers }
  if MaxHeaderLen = AS_DEFAULT then
    MaxHeaderLen := 0;
  Fp := TMemoryStream.Create;
  try
    G := TGenerator.Create(Fp, mfFalse, MaxHeaderLen, APolicy);
    try
      { the text as it would be sent }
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
    { the same with bytes that need not be ASCII }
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
  { a message with parts }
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
  DoAttach(Payload);
end;

procedure TMessage.DoAttach(Payload: TMessage);
begin
  { the first part makes it a list }
  if FPayloadKind = pkNone then
  begin
    FPayloadKind := pkList;
    FParts := TObjectList.Create(True);
    FParts.Add(Payload);
  end
  else if FPayloadKind = pkList then
    FParts.Add(Payload)
  { it has a text already, so there is no place for a part }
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
  { a negative index counts from the end }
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
  { the parts are gone, if there were any }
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
  { it came from bytes that are not plain ASCII }
  if Result.Has and HasSurrogates(Result.S) then
  begin
    try
      B := EncodeStr(Result.S, 'ascii', 'surrogateescape');
      { decode them as the header says }
      CS := GetContentCharset(OS('ascii'));
      try
        Result := OS(DecodeBytes(B, CS.S, 'replace'));
      except
        on ECodecsLookupError do
          { no such character set }
          Result := OS(DecodeBytes(B, 'ascii', 'replace'));
      end;
    except
      on ECodecsUnicodeEncodeError do
        { not from bytes after all, so leave it }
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
    { the parts have their own texts }
    Exit(ONone);
  CteV := Get('content-transfer-encoding', FVStr(''));
  { a parsed header knows it better than its text }
  if (CteV.V <> nil) and CteV.V.Obj.Cte.Has then
    Cte := CteV.V.Obj.Cte.S
  else
    Cte := PyLower(PyStrip(FVText(CteV)));
  HaveB := FPayloadKind = pkStr;
  B := '';
  { back to the bytes as they were read }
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
    { Python fails here too, with this error }
    if not HaveB then
      raise EUnboundLocalError.Create('cannot access local variable ' +
        '''bpayload'' where it is not associated with a value');
  if Cte = 'quoted-printable' then
    Exit(OS(BytesToRaw(Quopri.DecodeString(BytesOf(B)))))
  else if Cte = 'base64' then
  begin
    { the ends of lines are no part of the code }
    Lines := BytesSplitLines(B);
    DL := TDefectList.Create;
    try
      Value := EwDecodeB(JoinStr('', Lines), DL);
      { the policy decides what happens with the defects }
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
      { no such text, so return it as it is }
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
    { no character set at all }
    SetPayload(Payload, TCharset(nil))
  else
    SetPayload(Payload, TCharset.Create(Charset));
end;

procedure TMessage.SetPayload(const Payload: TOptStr; Charset: TCharset);
var
  B: RawByteString;
begin
  { no text }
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
    { store the bytes as they will be sent }
    B := EncodeStr(Payload.S, Charset.OutputCharset, 'surrogateescape');
  except
    Charset.Free;
    raise;
  end;
  SetRawPayload(OS(DecodeBytes(B, 'ascii', 'surrogateescape')));
  SetCharset(Charset);
end;

{ bytes that are not ASCII are kept in the text }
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
  { None takes it away again }
  if Charset = nil then
  begin
    DelParam('charset');
    FreeAndNil(FCharset);
    Exit;
  end;
  { the message owns its character set }
  if Charset <> FCharset then
  begin
    FCharset.Free;
    FCharset := Charset;
  end;
  { the headers that such a text needs }
  if not Contains('MIME-Version') then
    AddHeader('MIME-Version', '1.0');
  if not Contains('Content-Type') then
    AddHeader('Content-Type', OS('text/plain'),
      [HP('charset', Charset.GetOutputCharset)])
  else
    SetParam('charset', Charset.GetOutputCharset);
  { the text itself has to be converted }
  if (not Charset.Equals(Charset.GetOutputCharset)) and
    (FPayloadKind = pkStr) then
    FPayload := Charset.BodyEncode(FPayload);
  { how the text is encoded for sending }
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
            { not from bytes after all }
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
  F: TField;
begin
  MaxCount := Policy.HeaderMaxCount(Name);
  { this policy limits how often a header may occur }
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
  { the policy turns the value into the form that is stored }
  F := Policy.HeaderStoreParse(Name, Value);
  { a new header never replaces an old one }
  SetLength(FHeaders, Length(FHeaders) + 1);
  FHeaders[High(FHeaders)] := F;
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
    { keep all others in their order }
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
    { upper and lower case do not matter }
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
    { the policy may turn the stored value into another one }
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
  { no such header }
  Result := FailObj;
end;

procedure TMessage.SetRaw(const Name: string; const Value: TFieldValue);
begin
  { without the policy, as the parser has done its work already }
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
  { False stands for None }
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
  { the value may be missing, so that there are only parameters }
  if Value.Has then
  begin
    SetLength(Parts, 1);
    Parts[0] := Value.S;
    N := 1;
  end;
  for I := 0 to High(Params) do
  begin
    { a name in Pascal or Python cannot hold a hyphen }
    K := StringReplace(Params[I].Name, '_', '-', [rfReplaceAll]);
    SetLength(Parts, N + 1);
    { a parameter without a value }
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
      { only the first one, which keeps its place }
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
  { a part of a digest is a message, all else is plain text }
  if not Contains('content-type') then
    Exit(GetDefaultType);
  Value := Get('content-type');
  CType := PyLower(SplitParam(FVText(Value), Rest));
  { not of the form main/sub, so the RFC says plain text }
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
    { the value may hold more signs of this kind }
    KV := PySplitSep(PL[I], '=', 1);
    if Length(KV) = 2 then
    begin
      Params[I].Name := PyStrip(KV[0]);
      Params[I].Value := PV(PyStrip(KV[1]));
    end
    { a parameter without a value }
    else
    begin
      Params[I].Name := PyStrip(PL[I]);
      Params[I].Value := PV('');
    end;
  end;
  { put parameters together that were split or encoded }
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
  { no header, no parameter }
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
  { with a character set the value has three parts }
  if (not V.IsTuple) and (Charset <> '') then
    V := ParamTuple(OS(Charset), OS(Language), V.Value);
  { the header is made if there is none }
  if (not Contains(Header)) and (PyLower(Header) = 'content-type') then
    CTypeV := FVStr('text/plain')
  else
    CTypeV := Get(Header);
  { a new parameter goes to the end }
  if not ParamTruth(GetParam(Param, Header)) then
  begin
    if CTypeV.IsNone or (FVIsStr(CTypeV) and (CTypeV.S = '')) then
      CType := FormatParam(Param, OptParam(V), Requote)
    else
      CType := FVText(CTypeV) + SEMISPACE +
        FormatParam(Param, OptParam(V), Requote);
  end
  { an old one is replaced, and all others are written anew }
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
  { leave the header alone if nothing has changed }
  if not FVEquals(Get(Header), CType) then
  begin
    if Replace then
      ReplaceHeader(Header, CType)
    else
    { the header moves to the end }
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
    { write all others anew }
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
  { the type needs exactly one slash }
  if PyCount(AType, '/', 0, MaxInt) <> 1 then
    raise EPyValueError.Create('');
  { a message with a type needs this header too }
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
  { the parameters of the old type are kept }
  GetParams(Params, Header, Requote);
  DelItem(Header);
  SetItem(Header, AType);
  { the first one is the old type itself }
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
  { some programs write the name here only }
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
  { no boundary at all }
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
    { the new boundary takes the place of the old one }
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
  { there was none, so add it at the end }
  if not FoundP then
  begin
    SetLength(NewParams, N + 1);
    NewParams[N].Name := 'boundary';
    NewParams[N].Value := PV('"' + Boundary + '"');
  end;
  NewHeaders := nil;
  SetLength(NewHeaders, Length(FHeaders));
  { the header keeps its place among the others }
  for I := 0 to High(FHeaders) do
    if PyLower(FHeaders[I].Name) = 'content-type' then
    begin
      Parts := nil;
      SetLength(Parts, Length(NewParams));
      for K := 0 to High(NewParams) do
        { a parameter without a value }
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
  { the value came with its own character set }
  if P.V.IsTuple then
  begin
    if P.V.Charset.Has and (P.V.Charset.S <> '') then
      PCharset := P.V.Charset.S
    else
      PCharset := 'us-ascii';
    try
      Charset := DecodeBytes(RawUnicodeEscape(P.V.Value), PCharset);
    except
      { no such character set }
      on ECodecsLookupError do
        Charset := P.V.Value;
      on ECodecsUnicodeError do
        Charset := P.V.Value;
    end;
  end
  else
    Charset := P.V.Value;
  { a name that is not ASCII cannot be right }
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
  { one entry for each part, in the order of Walk }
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
  { the message itself comes before its parts }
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
  { the longer end first }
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
  { the line in front of a message in a mailbox file }
  if StartsWith(Line, 'From ') then
    Exit(True);
  I := 1;
  { all that may stand in the name of a header }
  while (I <= Length(Line)) and (Line[I] in [#33..#57, #59..#126]) do
    Inc(I);
  if (I <= Length(Line)) and (Line[I] = ':') then
    Exit(True);
  { or a line that goes on with the header before }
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
    { blanks after the boundary do not count }
    while (P <= Length(Line)) and (Line[P] in [' ', #9]) do
      Inc(P);
    Rest := Copy(Line, P, MaxInt);
    Result := (Rest = '') or (Rest = #13#10) or (Rest = #13) or
      (Rest = #10);
    { nothing but the end of the line may follow }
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
  { two hyphens mark the last boundary }
  if Copy(Line, P, 2) = '--' then
  begin
    IsEnd := True;
    if Tail(P + 2) then
      Exit(True);
    { no, they were only the begin of other text }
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
      { CR and LF together are one end }
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start + 1);
      Inc(N);
      Start := I + 1;
    end;
    Inc(I);
  end;
  { the last line may have no end }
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
  { the parts lie within each other, so each has its own end }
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
  { the last line has no end, but nothing more will come }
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
  { the end is a boundary or an empty line }
  if M.IsBoundary then
    Result := BoundaryMatch(M.Separator, Line, IsEnd, LineSep)
  else
    Result := NLMatch(Line);
end;

function TBufferedSubFile.ReadLine(out Line: string): Boolean;
var
  I: Integer;
begin
  Line := '';
  { nothing left for now; after close() this is the end }
  if FHead >= FLines.Count then
    Exit(FClosed);
  Result := True;
  Line := FLines[FHead];
  Inc(FHead);
  { also the end of an outer part ends this one }
  for I := High(FEofStack) downto 0 do
    if Matches(FEofStack[I], Line) then
    begin
      { the outer part has to see this line too }
      UnreadLine(Line);
      Line := '';
      Exit;
    end;
end;

procedure TBufferedSubFile.UnreadLine(const Line: string);
begin
  { usually it was read just before }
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
  { no line is complete yet }
  if (Pos(#10, Data) = 0) and (Pos(#13, Data) = 0) then
    Exit;
  Parts := SplitLinesKeep(FPartial);
  FPartial := '';
  { the last line goes on with the next data; a CR may still get its LF }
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
  { all lines were read, so their room is free }
  if FHead >= FLines.Count then
  begin
    FLines.Clear;
    FHead := 0;
  end;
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
  { which class to use: that of the caller, of the policy, or the usual one }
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
  PushFrame;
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
  CallParse;
end;

function TFeedParser.Close: TMessage;
begin
  FInput.Close;
  CallParse;
  Result := PopMessage;
  if Length(FMsgStack) <> 0 then
    raise EPyAssertionError.Create('');
  { the caller owns the message from here on }
  FRoot := nil;
  try
    { the header promised parts, but there are none }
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
  { the parts of a digest are messages unless they say something else }
  if (FCur <> nil) and (FCur.GetContentType = 'multipart/digest') then
    Msg.SetDefaultType('message/rfc822');
  { a part of the message that is open }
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
  { back to the message around it }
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

procedure TFeedParser.PushFrame;
begin
  { one more message begins: a call of _parsegen() }
  SetLength(FFrames, Length(FFrames) + 1);
  FFrames[High(FFrames)] := Default(TParseFrame);
  FFrames[High(FFrames)].State := psNew;
end;

procedure TFeedParser.PopFrame;
begin
  { _parsegen() returns }
  SetLength(FFrames, Length(FFrames) - 1);
end;

{ takes the lines up to the end of the part into Lines; False when more data
  is needed }
function TFeedParser.TakeLines(var Lines: TStringArray): Boolean;
var
  Line: string;
begin
  while FInput.ReadLine(Line) do
  begin
    if Line = '' then
      Exit(True);
    AppendLine(Lines, Line);
  end;
  Result := False;
end;

{ the headers of message T are complete: what follows them }
procedure TFeedParser.StartBody(T: Integer);
var
  B: TOptStr;
  Cte: string;
begin
  ParseHeaders(FFrames[T].Lines);
  FFrames[T].Lines := nil;
  { anything that is not treated below is a plain text }
  FFrames[T].State := psText;
  { all that follows is kept as it is }
  if FHeadersOnly then
    Exit;
  { several blocks of headers, parted by empty lines }
  if FCur.GetContentType = 'message/delivery-status' then
    FFrames[T].State := psBlock
  { another message lies inside this one }
  else if FCur.GetContentMaintype = 'message' then
  begin
    FFrames[T].State := psMessageEnd;
    PushFrame;
  end
  else if FCur.GetContentMaintype = 'multipart' then
  begin
    B := FCur.GetBoundary;
    { without a boundary the parts cannot be told apart }
    if not B.Has then
    begin
      Policy.HandleDefect(FCur, ENoBoundaryInMultipartDefect.Create);
      Exit;
    end;
    Cte := PyLower(FVText(FCur.Get('content-transfer-encoding',
      FVStr('8bit'))));
    { the parts are encoded, but never the whole }
    if (Cte <> '7bit') and (Cte <> '8bit') and (Cte <> 'binary') then
      Policy.HandleDefect(FCur,
        EInvalidMultipartContentTransferEncodingDefect.Create);
    FFrames[T].Separator := '--' + B.S;
    { text before the first boundary belongs to no part }
    FFrames[T].CapturingPreamble := True;
    FFrames[T].State := psParts;
  end;
end;

{ the lines between the parts of multipart message T; False when more data is
  needed }
function TFeedParser.ScanParts(T: Integer): Boolean;
var
  Line, LastLine, LineSep: string;
  IsEnd: Boolean;
  N: Integer;
begin
  while True do
  begin
    if not FInput.ReadLine(Line) then
      Exit(False);
    if Line = '' then
      Break;
    if BoundaryMatch(FFrames[T].Separator, Line, IsEnd, LineSep) then
    begin
      { the last boundary }
      if IsEnd then
      begin
        FFrames[T].CloseBoundarySeen := True;
        FFrames[T].LineSep := LineSep;
        Break;
      end;
      { a part begins }
      if not FFrames[T].CapturingPreamble then
      begin
        FFrames[T].State := psBoundaries;
        Exit(True);
      end;
      { the first boundary ends the text before the parts }
      if Length(FFrames[T].Lines) > 0 then
      begin
        LastLine := FFrames[T].Lines[High(FFrames[T].Lines)];
        { the end of the line belongs to the boundary }
        N := NLEolLen(LastLine);
        if N > 0 then
          FFrames[T].Lines[High(FFrames[T].Lines)] := Copy(LastLine, 1,
            Length(LastLine) - N);
        FCur.Preamble := OS(JoinStr('', FFrames[T].Lines));
      end;
      FFrames[T].CapturingPreamble := False;
      FInput.UnreadLine(Line);
    end
    else
    begin
      if not FFrames[T].CapturingPreamble then
        raise EPyAssertionError.Create('');
      AppendLine(FFrames[T].Lines, Line);
    end;
  end;
  Result := True;
  { no boundary came at all, so all of it is plain text }
  if FFrames[T].CapturingPreamble then
  begin
    Policy.HandleDefect(FCur, EStartBoundaryNotFoundDefect.Create);
    FCur.SetPayload(OS(JoinStr('', FFrames[T].Lines)));
    FFrames[T].State := psSkip;
  end
  { the text ended without the last boundary }
  else if not FFrames[T].CloseBoundarySeen then
  begin
    Policy.HandleDefect(FCur, ECloseBoundaryNotFoundDefect.Create);
    PopFrame;
  end
  else
  begin
    FFrames[T].Lines := nil;
    { the line of the boundary was complete, so an empty line may follow }
    if FFrames[T].LineSep <> '' then
      AppendLine(FFrames[T].Lines, '');
    FFrames[T].State := psEpilogue;
  end;
end;

{ a part has been read; the end of the line before the boundary is no part of
  its text }
procedure TFeedParser.EndPart;
var
  N: Integer;
begin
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
  else if FLast.FPayloadKind = pkStr then
  begin
    N := NLEolLen(FLast.FPayload);
    if N > 0 then
      SetLength(FLast.FPayload, Length(FLast.FPayload) - N);
  end;
  FInput.PopEofMatcher;
  PopMessage;
  { back to this message }
  FLast := FCur;
end;

{ goes on with the innermost message up to its next state; False when more
  data is needed }
function TFeedParser.ParseStep: Boolean;
var
  T, N: Integer;
  Line, LineSep: string;
  IsEnd: Boolean;
begin
  Result := True;
  T := High(FFrames);
  case FFrames[T].State of
    psNew:
      begin
        NewMessage;
        FFrames[T].State := psHeaders;
      end;
    psHeaders:
      begin
        { first collect the lines of the header }
        while True do
        begin
          if not FInput.ReadLine(Line) then
            Exit(False);
          if Line = '' then
            Break;
          if not HeaderREMatch(Line) then
          begin
            { an empty line must follow, but this is text already }
            if not NLMatch(Line) then
            begin
              Policy.HandleDefect(FCur,
                EMissingHeaderBodySeparatorDefect.Create);
              FInput.UnreadLine(Line);
            end;
            Break;
          end;
          AppendLine(FFrames[T].Lines, Line);
        end;
        StartBody(T);
      end;
    psText:
      begin
        if not TakeLines(FFrames[T].Lines) then
          Exit(False);
        FCur.SetPayload(OS(JoinStr('', FFrames[T].Lines)));
        PopFrame;
      end;
    psBlock:
      begin
        FInput.PushEofMatcher(NLMatcher);
        FFrames[T].State := psBlockEnd;
        PushFrame;
      end;
    psBlockEnd:
      begin
        PopMessage;
        FInput.PopEofMatcher;
        FFrames[T].State := psBlank;
      end;
    psBlank:
      begin
        { the empty line between two blocks }
        if not FInput.ReadLine(Line) then
          Exit(False);
        FFrames[T].State := psNextBlock;
      end;
    psNextBlock:
      begin
        if not FInput.ReadLine(Line) then
          Exit(False);
        if Line = '' then
          PopFrame
        else
        begin
          { there is one more block }
          FInput.UnreadLine(Line);
          FFrames[T].State := psBlock;
        end;
      end;
    psMessageEnd:
      begin
        PopMessage;
        PopFrame;
      end;
    psParts:
      Result := ScanParts(T);
    psBoundaries:
      begin
        { several boundaries in a row count as one }
        repeat
          if not FInput.ReadLine(Line) then
            Exit(False);
        until not BoundaryMatch(FFrames[T].Separator, Line, IsEnd, LineSep);
        FInput.UnreadLine(Line);
        { the part ends where the boundary comes again }
        FInput.PushEofMatcher(BoundaryMatcher(FFrames[T].Separator));
        FFrames[T].State := psPartEnd;
        PushFrame;
      end;
    psPartEnd:
      begin
        EndPart;
        FFrames[T].State := psParts;
      end;
    psSkip:
      begin
        { read what is left }
        repeat
          if not FInput.ReadLine(Line) then
            Exit(False);
        until Line = '';
        FCur.Epilogue := OS('');
        PopFrame;
      end;
    psEpilogue:
      begin
        if not TakeLines(FFrames[T].Lines) then
          Exit(False);
        if Length(FFrames[T].Lines) > 0 then
        begin
          { the end of the line belongs to the boundary }
          N := NLBolLen(FFrames[T].Lines[0]);
          if N > 0 then
            FFrames[T].Lines[0] := Copy(FFrames[T].Lines[0], N + 1, MaxInt);
        end;
        FCur.Epilogue := OS(JoinStr('', FFrames[T].Lines));
        PopFrame;
      end;
  end;
end;

procedure TFeedParser.CallParse;
begin
  try
    while Length(FFrames) > 0 do
      if not ParseStep then
        Break;
  except
    { like a generator, it does not go on after an exception }
    FFrames := nil;
    raise;
  end;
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
    { the line goes on with the header before }
    if Line[1] in [' ', #9] then
    begin
      { but there is none }
      if LastHeader = '' then
      begin
        Policy.HandleDefect(FCur,
          EFirstHeaderLineIsContinuationDefect.Create(Line));
        Continue;
      end;
      AppendLine(LastValue, Line);
      Continue;
    end;
    { the header before is complete now }
    if LastHeader <> '' then
    begin
      with Policy.HeaderSourceParse(LastValue) do
        FCur.SetRaw(Name, Value);
      LastHeader := '';
      LastValue := nil;
    end;
    { the line of a mailbox file }
    if StartsWith(Line, 'From ') then
    begin
      { it belongs to the first line only }
      if LineNo = 0 then
      begin
        N := NLEolLen(Line);
        if N > 0 then
          Line := Copy(Line, 1, Length(Line) - N);
        FCur.SetUnixFrom(OS(Line));
        Continue;
      end
      { at the end it may be text already }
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
    { the name goes up to the colon }
    I := Pos(':', Line) - 1;
    if I = 0 then
    begin
      FCur.Defects.Add(EInvalidHeaderDefect.Create('Missing header name.'));
      Continue;
    end;
    { the caller lets only lines with a colon through }
    if I < 0 then
      raise EPyAssertionError.Create(
        '_parse_headers fed line with no : and no leading WS');
    LastHeader := Copy(Line, 1, I);
    LastValue := nil;
    AppendLine(LastValue, Line);
  end;
  { the last header }
  if LastHeader <> '' then
    with Policy.HeaderSourceParse(LastValue) do
      FCur.SetRaw(Name, Value);
end;

procedure TBytesFeedParser.FeedBytes(const Data: RawByteString);
begin
  { bytes that are not ASCII are kept in the text }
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
  { a stream may give less than asked, so go on up to the end }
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
  { only the headers, whatever the caller said }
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
  { bytes that are not ASCII are kept in the text }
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

{ random.randrange(sys.maxsize) }
function RandomToken: Int64;
var
  Z: QWord;
begin
  repeat
    Z := RandomBits shr 1;
  { the highest value is left out, as in Python }
  until Z < QWord(High(Int64));
  Result := Int64(Z);
end;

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
      { CR and LF together are one end }
      if (S[I] = #13) and (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end;
    Inc(I);
  end;
  { what follows after the last end, perhaps nothing }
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
    { only at the start of a line }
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
    { a line break has to be followed by a blank in a header }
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
  { the caller left it open, so the policy decides }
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
{ the clones live as long as the generator, or shorter }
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
  { remember where the clones of this call begin }
  Mark := FOwnedPolicies.Count;
  try
    if Policy = nil then
      P := Msg.Policy
    else
      P := Policy;
    { the end of the line goes into a clone of the policy }
    if Linesep.Has then
      P := OwnPolicy(P.Clone(['linesep', Linesep.S]));
    { and so does the limit; a negative one changes nothing }
    if MaxHeaderLen >= 0 then
      P := OwnPolicy(P.Clone(['max_line_length', IntToStr(MaxHeaderLen)]));
    FNL := P.Linesep;
    FEncodedNL := Encode(FNL);
    FEmpty := '';
    FEncodedEmpty := Encode(FEmpty);
    OldGenPolicy := Policy;
    OldMsgPolicy := Msg.Policy;
    { the message uses the same policy while it is written }
    try
      Policy := P;
      Msg.Policy := P;
      if UnixFrom then
      begin
        UFrom := Msg.GetUnixFrom;
        { a line has to be made up }
        if (not UFrom.Has) or (UFrom.S = '') then
          UFrom := OS('From nobody ' + CTimeNow);
        Write(UFrom.S + FNL);
      end;
      WriteMsg(Msg);
    { put both back, also after an error }
    finally
      Policy := OldGenPolicy;
      Msg.Policy := OldMsgPolicy;
    end;
  finally
    { give back only the clones of this call }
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
  { -1, as the policy has the limit already }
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
  { nothing to write }
  if Lines = '' then
    Exit;
  { each end of a line is written as the policy wants it }
  L := SplitNL(Lines);
  for I := 0 to High(L) - 1 do
  begin
    Write(L[I]);
    Write(FNL);
  end;
  { the last line had no end, so it gets none }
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
      { write the text first, as it may change the headers }
      FHasMungeCte := False;
      FFp := Sfp;
      DispatchMsg(Msg);
    finally
      { back to the real output }
      FFp := OldFp;
      MungeCte := FHasMungeCte;
      Munge[0] := FMungeCte[0];
      Munge[1] := FMungeCte[1];
      FHasMungeCte := False;
      FMungeCte[0] := FVNone;
      FMungeCte[1] := FVNone;
    end;
    { the text was encoded in another way, so the headers must say so }
    if MungeCte then
    begin
      { the message of the caller stays as it was }
      Copied := Msg.DeepCopy;
      Msg := Copied;
      if Msg.Get('content-transfer-encoding').IsNone then
        Msg.SetItem('Content-Transfer-Encoding', Munge[0])
      else
        Msg.ReplaceHeader('content-transfer-encoding', Munge[0]);
      Msg.ReplaceHeader('content-type', Munge[1]);
    end;
    { now headers and text in the right order }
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
  { first the full type, then the main type only }
  Specific := StringReplace(Main + '_' + Sub, '-', '_', [rfReplaceAll]);
  if Handle(Specific) then
    Exit;
  Generic := StringReplace(Main, '-', '_', [rfReplaceAll]);
  if Handle(Generic) then
    Exit;
  { any other type is written like text }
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
    { the policy breaks long headers into lines }
    Folded := Policy.Fold(Fields[I].Name, Fields[I].Value);
    if Policy.VerifyGeneratedHeaders then
    begin
      { a wrong header could change the meaning of the whole message }
      if not EndsWith(Folded, Policy.Linesep) then
        raise EHeaderWriteError.Create('folded header does not end with ' +
          PythonReprStr(Policy.Linesep) + ': ' + PythonReprStr(Folded));
      if NewlineWithoutFwsp(RemoveSuffix(Folded, Policy.Linesep)) then
        raise EHeaderWriteError.Create('folded header contains newline: ' +
          PythonReprStr(Folded));
    end;
    Write(Folded);
  end;
  { an empty line ends the headers }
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
  { no text, nothing to write }
  if not Payload.Has then
    Exit;
  Copied := nil;
  try
    { bytes that are not ASCII have to be encoded for a text output }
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
        { without this header, SetPayload chooses an encoding }
        Msg.DelItem('content-transfer-encoding');
        Msg.SetPayload(Msg.RawPayload, Charset.V.Value);
        Payload := Msg.GetPayload;
        { WriteMsg changes the headers later }
        FHasMungeCte := True;
        FMungeCte[0] := Msg.Get('content-transfer-encoding');
        FMungeCte[1] := Msg.Get('content-type');
      end;
    end;
    { a line with From could be taken for a new message }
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
  { a text in place of the parts is written as it is }
  if Msg.FPayloadKind = pkStr then
  begin
    Write(Msg.FPayload);
    Exit;
  end;
  SetLength(MsgTexts, Msg.PartCount);
  for I := 0 to Msg.PartCount - 1 do
  begin
    { write each part on its own, to look for a boundary that none has }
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
  { no boundary yet, so make one }
  if (not Boundary.Has) or (Boundary.S = '') then
  begin
    B := MakeBoundary(OS(JoinStr(FEncodedNL, MsgTexts)));
    Msg.SetBoundary(B);
  end
  else
    B := Boundary.S;
  { the text in front of the parts }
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
  { a boundary between two parts }
  for I := 1 to High(MsgTexts) do
  begin
    Write(FNL + '--' + B + FNL);
    WriteRaw(MsgTexts[I]);
  end;
  { the last boundary has two more hyphens }
  Write(FNL + '--' + B + '--' + FNL);
  { the text after the parts }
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
  { the headers must not be folded, or the signature would be wrong }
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
  { Python goes over whatever is there, so also over the letters of a str }
  if Msg.FPayloadKind = pkNone then
    raise EPyTypeError.Create('''NoneType'' object is not iterable')
  else if (Msg.FPayloadKind = pkStr) and (Msg.FPayload <> '') then
    raise EPyAttributeError.Create('''str'' object has no attribute ' +
      '''policy''');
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
    { the empty line at the end is written by the join below }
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
      { the first part is the message inside }
      if Msg.FPayloadKind = pkList then
      begin
        G.Flatten(Msg.GetPayloadItem(0), False, FNL);
        Payload := StreamText(S);
      end
      { a text, when the message was not parsed }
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
  { 15 signs, a random number, and two more }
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
    { no line of the text may look like the boundary }
    for I := 0 to High(Lines) do
      if (Lines[I] = '--' + B) or (Lines[I] = '--' + B + '--') then
      begin
        Found := True;
        Break;
      end;
    if not Found then
      Break;
    { try again with a number at the end }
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
      { the bytes for the end of the line }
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
  { no text }
  if Msg.FPayloadKind = pkNone then
    Exit;
  if Msg.FPayloadKind = pkList then
    raise EPyAttributeError.Create(
      '''list'' object has no attribute ''encode''');
  { the output takes 8 bits, so there is no need to encode }
  if HasSurrogates(Msg.FPayload) and (Policy.CteType <> '7bit') then
  begin
    if FMangleFrom then
      Msg.FPayload := MangleFrom(Msg.FPayload);
    WriteLines(Msg.FPayload);
  end
  { as plain text, encoded if needed }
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
    { two of them stand for one }
    if (I < Length(Fmt)) and (Fmt[I + 1] = '%') then
    begin
      Result := Result + '%';
      Inc(I, 2);
      Continue;
    end;
    if (I >= Length(Fmt)) or (Fmt[I + 1] <> '(') then
      raise EPyTypeError.Create('format requires a mapping');
    { the name goes up to the closing bracket }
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
    { the letter tells how to write the value }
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
  { all parts one after the other, without headers }
  Parts := Msg.Walk;
  for I := 0 to High(Parts) do
  begin
    Part := Parts[I];
    Maintype := Part.GetContentMaintype;
    { text is written, and all else only named }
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
    { with Decode Python gets bytes here and skips them }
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
      { '' stands for any subtype }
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
  { four blanks for each level }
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
    { 57 bytes make a line of 76 characters }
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
  { Python writes each blank in this form }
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
    { plain ASCII needs 7 bits only }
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

{ ==== _header_value_parser.py ==== }

type
  TChSet = set of Char;

const
  WSP: TChSet = [' ', #9];
  CFWS_LEADER: TChSet = [' ', #9, '('];
  SPECIALS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '.', '\',
    '"', '[', ']'];
  ATOM_ENDS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '.', '\',
    '"', '[', ']', ' ', #9];
  DOT_ATOM_ENDS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '\',
    '"', '[', ']', ' ', #9];
  PHRASE_ENDS: TChSet = [')', '<', '>', '@', ',', ':', ';', '\', '[',
    ']'];
  TSPECIALS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '\', '"',
    '[', ']', '/', '?', '='];
  TOKEN_ENDS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '\', '"',
    '[', ']', '/', '?', '=', ' ', #9];
  ATTRIBUTE_ENDS: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '\',
    '"', '[', ']', '/', '?', '=', '*', '''', '%', ' ', #9];
  EXTENDED_ATTRIBUTE_ENDS: TChSet = ['(', ')', '<', '>', '@', ',', ':',
    ';', '\', '"', '[', ']', '/', '?', '=', '*', '''', ' ', #9];
  NLSET: TChSet = [#10, #13];
  SPECIALSNL: TChSet = ['(', ')', '<', '>', '@', ',', ':', ';', '.', '\',
    '"', '[', ']', #10, #13];

{ the pool of the current thread, which owns new tokens }
threadvar
  CurPool: TTokenPool;

{ value[0] in Chars, for a value that may be empty; the sets hold ASCII
  characters, so the first byte stands for the first code point }
function StartsIn(const V: string; const Chars: TChSet): Boolean; inline;
begin
  Result := (V <> '') and (V[1] in Chars);
end;

{ value[0] where Python would raise IndexError on '' }
function C0(const V: string): Char;
begin
  if V = '' then
    raise EPyIndexError.Create('string index out of range');
  Result := V[1];
end;

function AnyIn(const S: string; const Chars: TChSet): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if S[I] in Chars then
      Exit(True);
  Result := False;
end;

function DefectRepr(E: Exception): string;
var
  I: Integer;
begin
  if E is ENonPrintableDefect then
  begin
    Result := '';
    with ENonPrintableDefect(E) do
      for I := 0 to High(NonPrintables) do
      begin
        if I > 0 then
          Result := Result + ', ';
        Result := Result + PythonReprStr(NonPrintables[I]);
      end;
    Exit(DefectName(E) + '([' + Result + '])');
  end;
  if (E is EMessageDefect) and not EMessageDefect(E).Line.Has then
    Exit(DefectName(E) + '()');
  Result := DefectName(E) + '(' + PythonReprStr(E.Message) + ')';
end;

function DefectsRepr(const D: array of Exception): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(D) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + DefectRepr(D[I]);
  end;
  Result := Result + ']';
end;

function DefectListArray(L: TDefectList): TExceptionArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, L.Count);
  for I := 0 to L.Count - 1 do
    Result[I] := L.Defect(I);
end;

procedure AddExceptions(var A: TExceptionArray; const B: TExceptionArray);
var
  I, N: Integer;
begin
  N := Length(A);
  SetLength(A, N + Length(B));
  for I := 0 to High(B) do
    A[N + I] := B[I];
end;

procedure AddStrings(var A: TStringArray; const B: TStringArray);
var
  I, N: Integer;
begin
  N := Length(A);
  SetLength(A, N + Length(B));
  for I := 0 to High(B) do
    A[N + I] := B[I];
end;

function NoAttribute(const Cls, Name: string): EPyAttributeError;
begin
  Result := EPyAttributeError.Create('''' + Cls + ''' object has no ' +
    'attribute ''' + Name + '''');
end;

{ ---- the pool }

constructor TTokenPool.Create;
begin
  inherited Create;
  FTokens := TList.Create;
end;

destructor TTokenPool.Destroy;
var
  I: Integer;
begin
  { leave it first, or new tokens would go to a dead pool }
  if CurPool = Self then
    Leave;
  for I := FTokens.Count - 1 downto 0 do
    TObject(FTokens[I]).Free;
  FTokens.Free;
  inherited Destroy;
end;

procedure TTokenPool.Add(T: TObject);
begin
  FTokens.Add(T);
end;

procedure TTokenPool.Enter;
begin
  { pools may lie within each other }
  FPrev := CurPool;
  CurPool := Self;
end;

procedure TTokenPool.Leave;
begin
  CurPool := FPrev;
  FPrev := nil;
end;

{ ---- TToken }

constructor TToken.Create;
begin
  inherited Create;
  FTokenType := '';
  FAsEwAllowed := True;
  FSyntacticBreak := True;
  FEwCombineAllowed := True;
  Defects := TDefectList.Create;
  { the pool frees the token later }
  if CurPool <> nil then
    CurPool.Add(Self);
end;

destructor TToken.Destroy;
begin
  Defects.Free;
  inherited Destroy;
end;

class function TToken.PyClassName: string;
begin
  Result := 'TokenList';
end;

function TToken.TokenType: string;
begin
  Result := FTokenType;
end;

procedure TToken.SetTokenType(const T: string);
begin
  FTokenType := T;
end;

function TToken.AsEwAllowed: Boolean;
begin
  Result := FAsEwAllowed;
end;

procedure TToken.SetAsEwAllowed(B: Boolean);
begin
  FAsEwAllowed := B;
end;

function TToken.SyntacticBreak: Boolean;
begin
  Result := FSyntacticBreak;
end;

procedure TToken.SetSyntacticBreak(B: Boolean);
begin
  FSyntacticBreak := B;
end;

function TToken.EwCombineAllowed: Boolean;
begin
  Result := FEwCombineAllowed;
end;

function TToken.IsList: Boolean;
begin
  Result := False;
end;

function TToken.HasEncode: Boolean;
begin
  Result := False;
end;

function TToken.PpStr(const Indent: string): string;
begin
  Result := JoinStr(#10, Pp(Indent));
end;

procedure TToken.PPrint(const Indent: string);
begin
  WriteLn(PpStr(Indent));
end;

{ ---- TTokenList }

constructor TTokenList.Create;
begin
  inherited Create;
  FItems := TList.Create;
end;

constructor TTokenList.CreateFrom(const A: array of TToken);
var
  I: Integer;
begin
  Create;
  for I := 0 to High(A) do
    FItems.Add(A[I]);
end;

constructor TTokenList.CreateFromList(L: TTokenList; From, Upto: Integer);
var
  I: Integer;
begin
  Create;
  { a slice may reach past the end }
  if Upto > L.Count then
    Upto := L.Count;
  for I := From to Upto - 1 do
    FItems.Add(L.FItems[I]);
end;

destructor TTokenList.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TTokenList.Count: Integer;
begin
  Result := FItems.Count;
end;

function TTokenList.GetItem(I: Integer): TToken;
begin
  { a negative index counts from the end }
  if I < 0 then
    Inc(I, FItems.Count);
  if (I < 0) or (I >= FItems.Count) then
    raise EPyIndexError.Create('list index out of range');
  Result := TToken(FItems[I]);
end;

procedure TTokenList.PutItem(I: Integer; T: TToken);
begin
  if I < 0 then
    Inc(I, FItems.Count);
  if (I < 0) or (I >= FItems.Count) then
    raise EPyIndexError.Create('list assignment index out of range');
  FItems[I] := T;
end;

function TTokenList.Last: TToken;
begin
  Result := GetItem(-1);
end;

procedure TTokenList.Append(T: TToken);
begin
  FItems.Add(T);
end;

procedure TTokenList.Extend(L: TTokenList);
var
  I, N: Integer;
begin
  { the count first, since L may be this same list }
  N := L.Count;
  for I := 0 to N - 1 do
    FItems.Add(L.FItems[I]);
end;

procedure TTokenList.Insert(I: Integer; T: TToken);
begin
  FItems.Insert(I, T);
end;

procedure TTokenList.Delete(I: Integer);
begin
  if I < 0 then
    Inc(I, FItems.Count);
  if (I < 0) or (I >= FItems.Count) then
    raise EPyIndexError.Create('pop index out of range');
  FItems.Delete(I);
end;

procedure TTokenList.Clear;
begin
  FItems.Clear;
end;

function TTokenList.Str: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to FItems.Count - 1 do
    Result := Result + TToken(FItems[I]).Str;
end;

function TTokenList.Value: string;
var
  I: Integer;
  V: string;
begin
  Result := '';
  for I := 0 to FItems.Count - 1 do
  begin
    V := TToken(FItems[I]).Value;
    if V <> '' then
      Result := Result + V;
  end;
end;

function TTokenList.Repr: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to FItems.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + TToken(FItems[I]).Repr;
  end;
  Result := PyClassName + '([' + Result + '])';
end;

function TTokenList.AllDefects: TExceptionArray;
var
  I: Integer;
begin
  { its own, then those of all below it }
  Result := DefectListArray(Defects);
  for I := 0 to FItems.Count - 1 do
    AddExceptions(Result, TToken(FItems[I]).AllDefects);
end;

function TTokenList.StartswithFws: Boolean;
begin
  Result := GetItem(0).StartswithFws;
end;

function TTokenList.AsEwAllowed: Boolean;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    { one token that forbids it is enough }
    if not TToken(FItems[I]).AsEwAllowed then
      Exit(False);
  Result := True;
end;

function TTokenList.Comments: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to FItems.Count - 1 do
    AddStrings(Result, TToken(FItems[I]).Comments);
end;

function TTokenList.IsList: Boolean;
begin
  Result := True;
end;

function TTokenList.HasEncode: Boolean;
begin
  Result := False;
end;

function TTokenList.Fold(Policy: TPolicy): string;
begin
  Result := RefoldParseTree(Self, Policy);
end;

function TokenTypeText(T: TToken): string;
begin
  Result := T.TokenType;
  if Result = '' then
    Result := 'None';
end;

function TTokenList.Pp(const Indent: string): TStringArray;
var
  I: Integer;
  Extra: string;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Indent + PyClassName + '/' + TokenTypeText(Self) + '(';
  for I := 0 to FItems.Count - 1 do
    { a defect stands where a token should be }
    if TObject(FItems[I]) is TDefectItem then
      AddStrings(Result, [Indent + '    !! invalid element in token list: ' +
        TToken(FItems[I]).Repr])
    else
      AddStrings(Result, TToken(FItems[I]).Pp(Indent + '    '));
  if Defects.Count > 0 then
    Extra := ' Defects: ' + DefectsRepr(DefectListArray(Defects))
  else
    Extra := '';
  AddStrings(Result, [Indent + ')' + Extra]);
end;

{ ---- the token lists }

class function TTkWhiteSpaceTokenList.PyClassName: string;
begin
  Result := 'WhiteSpaceTokenList';
end;

function TTkWhiteSpaceTokenList.Value: string;
begin
  Result := ' ';
end;

function TTkWhiteSpaceTokenList.Comments: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    { a run of white space may hold comments }
    if Items[I].TokenType = 'comment' then
      AddStrings(Result, [TTkComment(Items[I]).Content]);
end;

constructor TTkUnstructuredTokenList.Create;
begin
  inherited Create;
  FTokenType := 'unstructured';
end;

class function TTkUnstructuredTokenList.PyClassName: string;
begin
  Result := 'UnstructuredTokenList';
end;

constructor TTkPhrase.Create;
begin
  inherited Create;
  FTokenType := 'phrase';
end;

class function TTkPhrase.PyClassName: string;
begin
  Result := 'Phrase';
end;

constructor TTkWord.Create;
begin
  inherited Create;
  FTokenType := 'word';
end;

class function TTkWord.PyClassName: string;
begin
  Result := 'Word';
end;

constructor TTkCFWSList.Create;
begin
  inherited Create;
  FTokenType := 'cfws';
end;

class function TTkCFWSList.PyClassName: string;
begin
  Result := 'CFWSList';
end;

constructor TTkAtom.Create;
begin
  inherited Create;
  FTokenType := 'atom';
end;

class function TTkAtom.PyClassName: string;
begin
  Result := 'Atom';
end;

constructor TTkToken.Create;
begin
  inherited Create;
  FTokenType := 'token';
end;

class function TTkToken.PyClassName: string;
begin
  Result := 'Token';
end;

constructor TTkEncodedWord.Create;
begin
  inherited Create;
  FTokenType := 'encoded-word';
  Cte := ONone;
  Charset := ONone;
  Lang := ONone;
end;

class function TTkEncodedWord.PyClassName: string;
begin
  Result := 'EncodedWord';
end;

constructor TTkQuotedString.Create;
begin
  inherited Create;
  FTokenType := 'quoted-string';
end;

class function TTkQuotedString.PyClassName: string;
begin
  Result := 'QuotedString';
end;

function TTkQuotedString.Content: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    { the text without its quotes }
    if Items[I].TokenType = 'bare-quoted-string' then
      Exit(OS(Items[I].Value));
  Result := ONone;
end;

function TTkQuotedString.QuotedValue: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'bare-quoted-string' then
      { the quotes are kept here, the rest as its value }
      Result := Result + Items[I].Str
    else
      Result := Result + Items[I].Value;
end;

function TTkQuotedString.StrippedValue: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'bare-quoted-string' then
      Exit(OS(Items[I].Value));
  Result := ONone;
end;

constructor TTkBareQuotedString.Create;
begin
  inherited Create;
  FTokenType := 'bare-quoted-string';
end;

class function TTkBareQuotedString.PyClassName: string;
begin
  Result := 'BareQuotedString';
end;

function TTkBareQuotedString.Str: string;
begin
  { the text gets its quotes back }
  Result := QuoteString(inherited Str);
end;

function TTkBareQuotedString.Value: string;
begin
  Result := inherited Str;
end;

constructor TTkComment.Create;
begin
  inherited Create;
  FTokenType := 'comment';
end;

class function TTkComment.PyClassName: string;
begin
  Result := 'Comment';
end;

function TTkComment.QuoteItem(T: TToken): string;
begin
  { a comment within a comment has its own brackets }
  if T.TokenType = 'comment' then
    Exit(T.Str);
  Result := StringReplace(T.Str, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '(', '\(', [rfReplaceAll]);
  Result := StringReplace(Result, ')', '\)', [rfReplaceAll]);
end;

function TTkComment.Str: string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to Count - 1 do
    Result := Result + QuoteItem(Items[I]);
  Result := Result + ')';
end;

function TTkComment.Content: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Count - 1 do
    Result := Result + Items[I].Str;
end;

function TTkComment.Comments: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Content;
end;

{ ---- the address tokens }

function TTkAddressToken.DisplayName: TOptStr;
begin
  Result := ONone;
  raise NoAttribute(PyClassName, 'display_name');
end;

function TTkAddressToken.LocalPart: TOptStr;
begin
  Result := ONone;
  raise NoAttribute(PyClassName, 'local_part');
end;

function TTkAddressToken.Domain: TOptStr;
begin
  Result := ONone;
  raise NoAttribute(PyClassName, 'domain');
end;

function TTkAddressToken.Route: TStringArray;
begin
  Result := nil;
  raise NoAttribute(PyClassName, 'route');
end;

function TTkAddressToken.HasRoute: Boolean;
begin
  Result := False;
  raise NoAttribute(PyClassName, 'route');
end;

function TTkAddressToken.AddrSpec: TOptStr;
begin
  Result := ONone;
  raise NoAttribute(PyClassName, 'addr_spec');
end;

function TTkAddressToken.Mailboxes: TMailboxArray;
begin
  Result := nil;
  raise NoAttribute(PyClassName, 'mailboxes');
end;

function TTkAddressToken.AllMailboxes: TMailboxArray;
begin
  Result := nil;
  raise NoAttribute(PyClassName, 'all_mailboxes');
end;

{ the address token at I of L }
function AT(L: TTokenList; I: Integer): TTkAddressToken;
var
  T: TToken;
begin
  T := L[I];
  { Python would fail with this error as well }
  if not (T is TTkAddressToken) then
    raise NoAttribute(T.PyClassName, 'mailboxes');
  Result := TTkAddressToken(T);
end;

procedure AddMailbox(var A: TMailboxArray; T: TTokenList);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := T;
end;

procedure AddMailboxes(var A: TMailboxArray; const B: TMailboxArray);
var
  I: Integer;
begin
  for I := 0 to High(B) do
    AddMailbox(A, B[I]);
end;

constructor TTkAddressList.Create;
begin
  inherited Create;
  FTokenType := 'address-list';
end;

class function TTkAddressList.PyClassName: string;
begin
  Result := 'AddressList';
end;

function TTkAddressList.Addresses: TMailboxArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'address' then
      AddMailbox(Result, TTokenList(Items[I]));
end;

function TTkAddressList.Mailboxes: TMailboxArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'address' then
      AddMailboxes(Result, AT(Self, I).Mailboxes);
end;

function TTkAddressList.AllMailboxes: TMailboxArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'address' then
      AddMailboxes(Result, AT(Self, I).AllMailboxes);
end;

constructor TTkAddress.Create;
begin
  inherited Create;
  FTokenType := 'address';
end;

class function TTkAddress.PyClassName: string;
begin
  Result := 'Address';
end;

function TTkAddress.DisplayName: TOptStr;
begin
  { only a group has a name at this level }
  if Items[0].TokenType = 'group' then
    Result := AT(Self, 0).DisplayName
  else
    Result := ONone;
end;

function TTkAddress.Mailboxes: TMailboxArray;
begin
  Result := nil;
  { a mailbox stands for itself, a group gives its members }
  if Items[0].TokenType = 'mailbox' then
    AddMailbox(Result, TTokenList(Items[0]))
  else if Items[0].TokenType = 'invalid-mailbox' then
  else
    Result := AT(Self, 0).Mailboxes;
end;

function TTkAddress.AllMailboxes: TMailboxArray;
begin
  Result := nil;
  if (Items[0].TokenType = 'mailbox') or
    (Items[0].TokenType = 'invalid-mailbox') then
    AddMailbox(Result, TTokenList(Items[0]))
  else
    Result := AT(Self, 0).AllMailboxes;
end;

constructor TTkMailboxList.Create;
begin
  inherited Create;
  FTokenType := 'mailbox-list';
end;

class function TTkMailboxList.PyClassName: string;
begin
  Result := 'MailboxList';
end;

function TTkMailboxList.Mailboxes: TMailboxArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'mailbox' then
      AddMailbox(Result, TTokenList(Items[I]));
end;

function TTkMailboxList.AllMailboxes: TMailboxArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if (Items[I].TokenType = 'mailbox') or
      (Items[I].TokenType = 'invalid-mailbox') then
      AddMailbox(Result, TTokenList(Items[I]));
end;

constructor TTkGroupList.Create;
begin
  inherited Create;
  FTokenType := 'group-list';
end;

class function TTkGroupList.PyClassName: string;
begin
  Result := 'GroupList';
end;

function TTkGroupList.Mailboxes: TMailboxArray;
begin
  if (Count = 0) or (Items[0].TokenType <> 'mailbox-list') then
    Exit(nil);
  Result := AT(Self, 0).Mailboxes;
end;

function TTkGroupList.AllMailboxes: TMailboxArray;
begin
  if (Count = 0) or (Items[0].TokenType <> 'mailbox-list') then
    Exit(nil);
  Result := AT(Self, 0).AllMailboxes;
end;

constructor TTkGroup.Create;
begin
  inherited Create;
  FTokenType := 'group';
end;

class function TTkGroup.PyClassName: string;
begin
  Result := 'Group';
end;

function TTkGroup.Mailboxes: TMailboxArray;
begin
  { the third token holds the members, unless the group is empty }
  if Items[2].TokenType <> 'group-list' then
    Exit(nil);
  Result := AT(Self, 2).Mailboxes;
end;

function TTkGroup.AllMailboxes: TMailboxArray;
begin
  if Items[2].TokenType <> 'group-list' then
    Exit(nil);
  Result := AT(Self, 2).AllMailboxes;
end;

function TTkGroup.DisplayName: TOptStr;
begin
  Result := OS(TTkDisplayName(Items[0]).DisplayName);
end;

constructor TTkNameAddr.Create;
begin
  inherited Create;
  FTokenType := 'name-addr';
end;

class function TTkNameAddr.PyClassName: string;
begin
  Result := 'NameAddr';
end;

function TTkNameAddr.DisplayName: TOptStr;
begin
  { only the address, without a name }
  if Count = 1 then
    Exit(ONone);
  Result := OS(TTkDisplayName(Items[0]).DisplayName);
end;

function TTkNameAddr.LocalPart: TOptStr;
begin
  Result := AT(Self, -1).LocalPart;
end;

function TTkNameAddr.Domain: TOptStr;
begin
  Result := AT(Self, -1).Domain;
end;

function TTkNameAddr.Route: TStringArray;
begin
  Result := AT(Self, -1).Route;
end;

function TTkNameAddr.HasRoute: Boolean;
begin
  Result := AT(Self, -1).HasRoute;
end;

function TTkNameAddr.AddrSpec: TOptStr;
begin
  Result := AT(Self, -1).AddrSpec;
end;

constructor TTkAngleAddr.Create;
begin
  inherited Create;
  FTokenType := 'angle-addr';
end;

class function TTkAngleAddr.PyClassName: string;
begin
  Result := 'AngleAddr';
end;

function TTkAngleAddr.LocalPart: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'addr-spec' then
      Exit(AT(Self, I).LocalPart);
  Result := ONone;
end;

function TTkAngleAddr.Domain: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'addr-spec' then
      Exit(AT(Self, I).Domain);
  Result := ONone;
end;

function TTkAngleAddr.Route: TStringArray;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'obs-route' then
      Exit(TTkObsRoute(Items[I]).Domains);
  Result := nil;
end;

function TTkAngleAddr.HasRoute: Boolean;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'obs-route' then
      Exit(True);
  Result := False;
end;

function TTkAngleAddr.AddrSpec: TOptStr;
var
  I: Integer;
  X: TTkAddressToken;
  LP: TOptStr;
begin
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'addr-spec' then
    begin
      X := AT(Self, I);
      LP := X.LocalPart;
      { without a local part there are empty quotes in front }
      if LP.Has and (LP.S <> '') then
        Exit(X.AddrSpec)
      else
        Exit(OS(QuoteString(OptStrText(LP)) + X.AddrSpec.S));
    end;
  Result := OS('<>');
end;

constructor TTkObsRoute.Create;
begin
  inherited Create;
  FTokenType := 'obs-route';
end;

class function TTkObsRoute.PyClassName: string;
begin
  Result := 'ObsRoute';
end;

function TTkObsRoute.Domains: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to Count - 1 do
    if Items[I].TokenType = 'domain' then
      AddStrings(Result, [TTkDomain(Items[I]).Domain]);
end;

constructor TTkMailbox.Create;
begin
  inherited Create;
  FTokenType := 'mailbox';
end;

class function TTkMailbox.PyClassName: string;
begin
  Result := 'Mailbox';
end;

function TTkMailbox.DisplayName: TOptStr;
begin
  if Items[0].TokenType = 'name-addr' then
    Result := AT(Self, 0).DisplayName
  else
    Result := ONone;
end;

function TTkMailbox.LocalPart: TOptStr;
begin
  Result := AT(Self, 0).LocalPart;
end;

function TTkMailbox.Domain: TOptStr;
begin
  Result := AT(Self, 0).Domain;
end;

function TTkMailbox.Route: TStringArray;
begin
  if Items[0].TokenType = 'name-addr' then
    Result := AT(Self, 0).Route
  else
    Result := nil;
end;

function TTkMailbox.HasRoute: Boolean;
begin
  if Items[0].TokenType = 'name-addr' then
    Result := AT(Self, 0).HasRoute
  else
    Result := False;
end;

function TTkMailbox.AddrSpec: TOptStr;
begin
  Result := AT(Self, 0).AddrSpec;
end;

constructor TTkInvalidMailbox.Create;
begin
  inherited Create;
  FTokenType := 'invalid-mailbox';
end;

class function TTkInvalidMailbox.PyClassName: string;
begin
  Result := 'InvalidMailbox';
end;

function TTkInvalidMailbox.DisplayName: TOptStr;
begin
  Result := ONone;
end;

function TTkInvalidMailbox.LocalPart: TOptStr;
begin
  Result := ONone;
end;

function TTkInvalidMailbox.Domain: TOptStr;
begin
  Result := ONone;
end;

function TTkInvalidMailbox.Route: TStringArray;
begin
  Result := nil;
end;

function TTkInvalidMailbox.HasRoute: Boolean;
begin
  Result := False;
end;

function TTkInvalidMailbox.AddrSpec: TOptStr;
begin
  Result := ONone;
end;

constructor TTkDomain.Create;
begin
  inherited Create;
  FTokenType := 'domain';
end;

class function TTkDomain.PyClassName: string;
begin
  Result := 'Domain';
end;

function TTkDomain.AsEwAllowed: Boolean;
begin
  Result := False;
end;

function TTkDomain.Domain: string;
begin
  { blanks inside are not part of the name }
  Result := JoinStr('', PySplitWs(inherited Value));
end;

constructor TTkDotAtom.Create;
begin
  inherited Create;
  FTokenType := 'dot-atom';
end;

class function TTkDotAtom.PyClassName: string;
begin
  Result := 'DotAtom';
end;

constructor TTkDotAtomText.Create;
begin
  inherited Create;
  FTokenType := 'dot-atom-text';
end;

class function TTkDotAtomText.PyClassName: string;
begin
  Result := 'DotAtomText';
end;

function TTkDotAtomText.AsEwAllowed: Boolean;
begin
  Result := True;
end;

constructor TTkNoFoldLiteral.Create;
begin
  inherited Create;
  FTokenType := 'no-fold-literal';
end;

class function TTkNoFoldLiteral.PyClassName: string;
begin
  Result := 'NoFoldLiteral';
end;

function TTkNoFoldLiteral.AsEwAllowed: Boolean;
begin
  Result := False;
end;

constructor TTkAddrSpec.Create;
begin
  inherited Create;
  FTokenType := 'addr-spec';
end;

class function TTkAddrSpec.PyClassName: string;
begin
  Result := 'AddrSpec';
end;

function TTkAddrSpec.AsEwAllowed: Boolean;
begin
  Result := False;
end;

function TTkAddrSpec.LocalPart: TOptStr;
begin
  if not (Items[0] is TTkLocalPart) then
    raise NoAttribute(Items[0].PyClassName, 'local_part');
  Result := OS(TTkLocalPart(Items[0]).LocalPart);
end;

function TTkAddrSpec.Domain: TOptStr;
begin
  { the address may have no domain }
  if Count < 3 then
    Exit(ONone);
  if not (Items[-1] is TTkDomain) then
    raise NoAttribute(Items[-1].PyClassName, 'domain');
  Result := OS(TTkDomain(Items[-1]).Domain);
end;

function TTkAddrSpec.Value: string;
begin
  if Count < 3 then
    Exit(Items[0].Value);
  { no blanks around the at sign }
  Result := PyRStrip(Items[0].Value) + Items[1].Value +
    PyLStrip(Items[2].Value);
end;

function TTkAddrSpec.AddrSpec: TOptStr;
var
  LP: string;
  D: TOptStr;
begin
  LP := LocalPart.S;
  { such characters need quotes }
  if AnyIn(LP, DOT_ATOM_ENDS) then
    LP := QuoteString(LP);
  D := Domain;
  if D.Has then
    Result := OS(LP + '@' + D.S)
  else
    Result := OS(LP);
end;

constructor TTkObsLocalPart.Create;
begin
  inherited Create;
  FTokenType := 'obs-local-part';
end;

class function TTkObsLocalPart.PyClassName: string;
begin
  Result := 'ObsLocalPart';
end;

function TTkObsLocalPart.AsEwAllowed: Boolean;
begin
  Result := False;
end;

{ an element of the working lists of DisplayName.display_name and
  LocalPart.local_part: a token, or TokenList(Tok[From:Upto]) }
type
  TElem = record
    Tok: TToken;
    Sub: Boolean;
    From, Upto: Integer;
  end;
  TElems = array of TElem;

function Elem(T: TToken): TElem;
begin
  Result.Tok := T;
  Result.Sub := False;
  Result.From := 0;
  Result.Upto := 0;
end;

function ElemCount(const E: TElem): Integer;
begin
  if E.Sub then
    Result := E.Upto - E.From
  else
    Result := TTokenList(E.Tok).Count;
end;

function ElemIsList(const E: TElem): Boolean;
begin
  Result := E.Sub or E.Tok.IsList;
end;

function ElemType(const E: TElem): string;
begin
  if E.Sub then
    Result := ''
  else
    Result := E.Tok.TokenType;
end;

{ e[i] of a list element }
function ElemItem(const E: TElem; I: Integer): TToken;
var
  N: Integer;
begin
  N := ElemCount(E);
  if I < 0 then
    Inc(I, N);
  if (I < 0) or (I >= N) then
    raise EPyIndexError.Create('list index out of range');
  if E.Sub then
    Result := TTokenList(E.Tok)[E.From + I]
  else
    Result := TTokenList(E.Tok)[I];
end;

{ TokenList(e[a:b]) of a list element, with 0 <= a <= b <= len }
function ElemSlice(const E: TElem; A, B: Integer): TElem;
var
  N: Integer;
begin
  N := ElemCount(E);
  if B > N then
    B := N;
  if A > B then
    A := B;
  Result.Sub := True;
  Result.Tok := E.Tok;
  if E.Sub then
  begin
    Result.From := E.From + A;
    Result.Upto := E.From + B;
  end
  else
  begin
    Result.From := A;
    Result.Upto := B;
  end;
end;

function ElemValue(const E: TElem): string;
var
  I: Integer;
  V: string;
begin
  if not E.Sub then
    Exit(E.Tok.Value);
  Result := '';
  for I := E.From to E.Upto - 1 do
  begin
    V := TTokenList(E.Tok)[I].Value;
    if V <> '' then
      Result := Result + V;
  end;
end;

function ElemsValue(const A: TElems; From, Upto: Integer): string;
var
  I: Integer;
  V: string;
begin
  Result := '';
  for I := From to Upto - 1 do
  begin
    V := ElemValue(A[I]);
    if V <> '' then
      Result := Result + V;
  end;
end;

constructor TTkDisplayName.Create;
begin
  inherited Create;
  FTokenType := 'display-name';
  FEwCombineAllowed := False;
end;

class function TTkDisplayName.PyClassName: string;
begin
  Result := 'DisplayName';
end;

function TTkDisplayName.DisplayName: string;
var
  Res: TElems;
  I: Integer;
begin
  Res := nil;
  SetLength(Res, Count);
  for I := 0 to Count - 1 do
    Res[I] := Elem(Items[I]);
  if Length(Res) = 0 then
    Exit('');
  { leave out comments and blanks at the front }
  if ElemType(Res[0]) = 'cfws' then
    Res := Copy(Res, 1, MaxInt)
  else if ElemIsList(Res[0]) and (ElemItem(Res[0], 0).TokenType = 'cfws') then
    Res[0] := ElemSlice(Res[0], 1, ElemCount(Res[0]));
  if Length(Res) = 0 then
    raise EPyIndexError.Create('list index out of range');
  { and at the end }
  if ElemType(Res[High(Res)]) = 'cfws' then
    SetLength(Res, Length(Res) - 1)
  else if ElemIsList(Res[High(Res)]) and
    (ElemItem(Res[High(Res)], -1).TokenType = 'cfws') then
    Res[High(Res)] := ElemSlice(Res[High(Res)], 0,
      ElemCount(Res[High(Res)]) - 1);
  Result := ElemsValue(Res, 0, Length(Res));
end;

function TTkDisplayName.Value: string;
var
  Quote: Boolean;
  I: Integer;
  Pre, Post: string;
begin
  Quote := False;
  { a name with faults is quoted, to be safe }
  if Defects.Count > 0 then
    Quote := True
  else
    for I := 0 to Count - 1 do
      if Items[I].TokenType = 'quoted-string' then
        Quote := True;
  if (Count <> 0) and Quote then
  begin
    Pre := '';
    Post := '';
    { one blank stands for a comment or blanks outside the quotes }
    if (Items[0].TokenType = 'cfws') or (Items[0].IsList and
      (TTokenList(Items[0])[0].TokenType = 'cfws')) then
      Pre := ' ';
    if (Items[-1].TokenType = 'cfws') or (Items[-1].IsList and
      (TTokenList(Items[-1])[-1].TokenType = 'cfws')) then
      Post := ' ';
    Result := Pre + QuoteString(DisplayName) + Post;
  end
  else
    Result := inherited Value;
end;

constructor TTkLocalPart.Create;
begin
  inherited Create;
  FTokenType := 'local-part';
end;

class function TTkLocalPart.PyClassName: string;
begin
  Result := 'LocalPart';
end;

function TTkLocalPart.AsEwAllowed: Boolean;
begin
  Result := False;
end;

function TTkLocalPart.Value: string;
begin
  if Items[0].TokenType = 'quoted-string' then
    Result := TTkQuotedString(Items[0]).QuotedValue
  else
    Result := Items[0].Value;
end;

function TTkLocalPart.LocalPart: string;
var
  Res: TElems;
  LastE, Tok: TElem;
  LastIsTl, IsTl: Boolean;
  Src: TTokenList;
  I, N: Integer;
begin
  Res := nil;
  SetLength(Res, 1);
  { a dot in front makes the first word like the others }
  Res[0] := Elem(DOT);
  LastE := Res[0];
  LastIsTl := False;
  if not Items[0].IsList then
    raise EPyTypeError.Create('can only concatenate str (not "list") to str');
  Src := TTokenList(Items[0]);
  N := Src.Count;
  for I := 0 to N do
  begin
    if I < N then
      Tok := Elem(Src[I])
    else
      Tok := Elem(DOT);
    { comments and blanks between the words do not count }
    if ElemType(Tok) = 'cfws' then
      Continue;
    { nor do those before a dot }
    if LastIsTl and (ElemType(Tok) = 'dot') and
      (ElemItem(LastE, -1).TokenType = 'cfws') then
      Res[High(Res)] := ElemSlice(LastE, 0, ElemCount(LastE) - 1);
    IsTl := ElemIsList(Tok);
    SetLength(Res, Length(Res) + 1);
    { nor those after a dot }
    if IsTl and (ElemType(LastE) = 'dot') and
      (ElemItem(Tok, 0).TokenType = 'cfws') then
      Res[High(Res)] := ElemSlice(Tok, 1, ElemCount(Tok))
    else
      Res[High(Res)] := Tok;
    LastE := Res[High(Res)];
    LastIsTl := IsTl;
  end;
  { without the two dots that were added }
  Result := ElemsValue(Res, 1, Length(Res) - 1);
end;

constructor TTkDomainLiteral.Create;
begin
  inherited Create;
  FTokenType := 'domain-literal';
end;

class function TTkDomainLiteral.PyClassName: string;
begin
  Result := 'DomainLiteral';
end;

function TTkDomainLiteral.AsEwAllowed: Boolean;
begin
  Result := False;
end;

function TTkDomainLiteral.Domain: string;
begin
  Result := JoinStr('', PySplitWs(inherited Value));
end;

function TTkDomainLiteral.Ip: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    { the text between the brackets }
    if Items[I].TokenType = 'ptext' then
      Exit(OS(Items[I].Value));
  Result := ONone;
end;

constructor TTkMIMEVersion.Create;
begin
  inherited Create;
  FTokenType := 'mime-version';
  Major.Has := False;
  Major.V := 0;
  Minor := Major;
end;

class function TTkMIMEVersion.PyClassName: string;
begin
  Result := 'MIMEVersion';
end;

constructor TTkParameter.Create;
begin
  inherited Create;
  FTokenType := 'parameter';
  Sectioned := False;
  Extended := False;
  Charset := 'us-ascii';
  Lang := ONone;
end;

class function TTkParameter.PyClassName: string;
begin
  Result := 'Parameter';
end;

function TTkParameter.SectionNumber: Int64;
begin
  if Sectioned then
    Result := TTkSection(Items[1]).Number
  else
    Result := 0;
end;

function TTkParameter.ParamValue: string;
var
  I, J, K: Integer;
  T, T2, T3: TToken;
begin
  for I := 0 to Count - 1 do
  begin
    { the value may stand alone or within quotes }
    T := Items[I];
    if T.TokenType = 'value' then
      Exit(OptStrText(TTkValue(T).StrippedValue));
    if T.TokenType = 'quoted-string' then
      for J := 0 to TTokenList(T).Count - 1 do
      begin
        T2 := TTokenList(T)[J];
        if T2.TokenType = 'bare-quoted-string' then
          for K := 0 to TTokenList(T2).Count - 1 do
          begin
            T3 := TTokenList(T2)[K];
            if T3.TokenType = 'value' then
              Exit(OptStrText(TTkValue(T3).StrippedValue));
          end;
      end;
  end;
  Result := '';
end;

constructor TTkInvalidParameter.Create;
begin
  inherited Create;
  FTokenType := 'invalid-parameter';
end;

class function TTkInvalidParameter.PyClassName: string;
begin
  Result := 'InvalidParameter';
end;

constructor TTkAttribute.Create;
begin
  inherited Create;
  FTokenType := 'attribute';
end;

class function TTkAttribute.PyClassName: string;
begin
  Result := 'Attribute';
end;

function TTkAttribute.StrippedValue: TOptStr;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    if EndsWith(Items[I].TokenType, 'attrtext') then
      Exit(OS(Items[I].Value));
  Result := ONone;
end;

constructor TTkSection.Create;
begin
  inherited Create;
  FTokenType := 'section';
  Number := 0;
end;

class function TTkSection.PyClassName: string;
begin
  Result := 'Section';
end;

constructor TTkValue.Create;
begin
  inherited Create;
  FTokenType := 'value';
end;

class function TTkValue.PyClassName: string;
begin
  Result := 'Value';
end;

function TTkValue.StrippedValue: TOptStr;
var
  T: TToken;
  TT: string;
begin
  T := Items[0];
  { a comment may stand in front }
  if T.TokenType = 'cfws' then
    T := Items[1];
  TT := T.TokenType;
  if EndsWith(TT, 'quoted-string') then
    Exit(TTkQuotedString(T).StrippedValue);
  if EndsWith(TT, 'attribute') then
  begin
    if T is TTkAttribute then
      Exit(TTkAttribute(T).StrippedValue);
    raise NoAttribute(T.PyClassName, 'stripped_value');
  end;
  if EndsWith(TT, 'extended-attribute') then
    raise NoAttribute(T.PyClassName, 'stripped_value');
  Result := OS(Value);
end;

{ urllib.parse.unquote_to_bytes of a str }
function UnquoteToBytes(const S: string): RawByteString;
var
  B: RawByteString;
  I: Integer;
  H: string;
begin
  B := EncodeStr(S, 'utf-8');
  Result := '';
  I := 1;
  while I <= Length(B) do
  begin
    { a sign without two digits stays as it is }
    if (B[I] = '%') and (I + 2 <= Length(B)) then
    begin
      H := Copy(B, I + 1, 2);
      if (H[1] in ['0'..'9', 'a'..'f', 'A'..'F']) and
        (H[2] in ['0'..'9', 'a'..'f', 'A'..'F']) then
      begin
        Result := Result + Chr(StrToInt('$' + H));
        Inc(I, 3);
        Continue;
      end;
    end;
    Result := Result + B[I];
    Inc(I);
  end;
end;

{ urllib.parse.unquote(s, encoding='latin-1') }
function UnquoteLatin1(const S: string): string;
var
  I, J: Integer;
begin
  if Pos('%', S) = 0 then
    Exit(S);
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    J := I;
    { only the ASCII parts can hold encoded bytes }
    if Ord(S[I]) < $80 then
    begin
      while (J <= Length(S)) and (Ord(S[J]) < $80) do
        Inc(J);
      Result := Result + Latin1Str(UnquoteToBytes(Copy(S, I, J - I)));
    end
    else
    begin
      while (J <= Length(S)) and (Ord(S[J]) >= $80) do
        Inc(J);
      Result := Result + Copy(S, I, J - I);
    end;
    I := J;
  end;
end;

{ urllib.parse.quote(s, safe='', errors=Errors) }
function UrlQuoteErr(const S, Errors: string): string;
var
  B: RawByteString;
  I: Integer;
begin
  B := EncodeStr(S, 'utf-8', Errors);
  Result := '';
  for I := 1 to Length(B) do
    if B[I] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '-', '~'] then
      Result := Result + B[I]
    else
      Result := Result + '%' + IntToHex(Ord(B[I]), 2);
end;

constructor TTkMimeParameters.Create;
begin
  inherited Create;
  FTokenType := 'mime-parameters';
  FSyntacticBreak := False;
end;

class function TTkMimeParameters.PyClassName: string;
begin
  Result := 'MimeParameters';
end;

function TTkMimeParameters.Params: TMimeParams;
type
  TPart = record
    Section: Int64;
    SectionText: string;
    Param: TTkParameter;
  end;

var
  Names: TStringList;
  Parts: array of array of TPart;
  I, J, K, N, Idx, SecI: Integer;
  T: TToken;
  P: TTkParameter;
  Name, Charset, Val, ValueParts: string;
  Tmp: TPart;
  BValue: RawByteString;
  Encoded: Boolean;
begin
  Result := nil;
  Names := TStringList.Create;
  try
    Names.CaseSensitive := True;
    Parts := nil;
    for I := 0 to Count - 1 do
    begin
      T := Items[I];
      if not EndsWith(T.TokenType, 'parameter') then
        Continue;
      { a parameter without a name does not count }
      if TTokenList(T)[0].TokenType <> 'attribute' then
        Continue;
      Name := PyStrip(TTokenList(T)[0].Value);
      Idx := Names.IndexOf(Name);
      { parts of the same parameter are collected }
      if Idx < 0 then
      begin
        Idx := Names.Add(Name);
        SetLength(Parts, Idx + 1);
        Parts[Idx] := nil;
      end;
      N := Length(Parts[Idx]);
      SetLength(Parts[Idx], N + 1);
      Parts[Idx][N].Section := TTkParameter(T).SectionNumber;
      Parts[Idx][N].SectionText := '0';
      if TTkParameter(T).Sectioned then
        Parts[Idx][N].SectionText := TTkSection(TTokenList(T)[1]).NumberText;
      Parts[Idx][N].Param := TTkParameter(T);
    end;
    for Idx := 0 to Names.Count - 1 do
    begin
      { sorted(parts, key=itemgetter(0)): a stable insertion sort }
      for J := 1 to High(Parts[Idx]) do
      begin
        Tmp := Parts[Idx][J];
        K := J - 1;
        while (K >= 0) and NumberLess(Tmp.Section, Parts[Idx][K].Section,
          Tmp.SectionText, Parts[Idx][K].SectionText) do
        begin
          Parts[Idx][K + 1] := Parts[Idx][K];
          Dec(K);
        end;
        Parts[Idx][K + 1] := Tmp;
      end;
      P := Parts[Idx][0].Param;
      Charset := P.Charset;
      { the same name twice: only the first one counts }
      if (not P.Extended) and (Length(Parts[Idx]) > 1) then
        if Parts[Idx][1].Section = 0 then
        begin
          Parts[Idx][1].Param.Defects.Add(EInvalidHeaderDefect.Create(
            'duplicate parameter name; duplicate(s) ignored'));
          SetLength(Parts[Idx], 1);
        end;
      ValueParts := '';
      SecI := 0;
      for J := 0 to High(Parts[Idx]) do
      begin
        P := Parts[Idx][J].Param;
        { a part is missing or comes twice }
        if Parts[Idx][J].Section <> SecI then
        begin
          if not P.Extended then
          begin
            P.Defects.Add(EInvalidHeaderDefect.Create(
              'duplicate parameter name; duplicate ignored'));
            Continue;
          end
          else
            P.Defects.Add(EInvalidHeaderDefect.Create(
              'inconsistent RFC2231 parameter numbering'));
        end;
        Inc(SecI);
        Val := P.ParamValue;
        { an encoded part }
        if P.Extended then
        begin
          Encoded := True;
          try
            BValue := UnquoteToBytes(Val);
          except
            on ECodecsUnicodeEncodeError do
              Encoded := False;
          end;
          { Python cannot decode it as bytes then }
          if not Encoded then
            Val := UnquoteLatin1(Val)
          else
          begin
            try
              Val := DecodeBytes(BValue, Charset, 'surrogateescape');
            except
              { no such character set }
              on ECodecsLookupError do
                Val := DecodeBytes(BValue, 'us-ascii', 'surrogateescape');
              on ECodecsUnicodeEncodeError do
                Val := DecodeBytes(BValue, 'us-ascii', 'surrogateescape');
            end;
            if HasSurrogates(Val) then
              P.Defects.Add(EUndecodableBytesDefect.Create);
          end;
        end;
        ValueParts := ValueParts + Val;
      end;
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Name := Names[Idx];
      Result[N].Value := ValueParts;
    end;
  finally
    Names.Free;
  end;
end;

function TTkMimeParameters.Str: string;
var
  P: TMimeParams;
  I: Integer;
begin
  P := Params;
  Result := '';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + '; ';
    if P[I].Value <> '' then
      Result := Result + P[I].Name + '=' + QuoteString(P[I].Value)
    else
      Result := Result + P[I].Name;
  end;
  { a blank in front, if there is something at all }
  if Result <> '' then
    Result := ' ' + Result;
end;

constructor TTkParameterizedHeaderValue.Create;
begin
  inherited Create;
  FSyntacticBreak := False;
end;

class function TTkParameterizedHeaderValue.PyClassName: string;
begin
  Result := 'ParameterizedHeaderValue';
end;

function TTkParameterizedHeaderValue.Params(out P: TMimeParams): Boolean;
var
  I: Integer;
begin
  P := nil;
  { from the end, as they come last }
  for I := Count - 1 downto 0 do
    if Items[I].TokenType = 'mime-parameters' then
    begin
      P := TTkMimeParameters(Items[I]).Params;
      Exit(True);
    end;
  Result := False;
end;

constructor TTkContentType.Create;
begin
  inherited Create;
  FTokenType := 'content-type';
  Maintype := 'text';
  Subtype := 'plain';
end;

class function TTkContentType.PyClassName: string;
begin
  Result := 'ContentType';
end;

function TTkContentType.AsEwAllowed: Boolean;
begin
  Result := False;
end;

constructor TTkContentDisposition.Create;
begin
  inherited Create;
  FTokenType := 'content-disposition';
  ContentDisposition := ONone;
end;

class function TTkContentDisposition.PyClassName: string;
begin
  Result := 'ContentDisposition';
end;

function TTkContentDisposition.AsEwAllowed: Boolean;
begin
  Result := False;
end;

constructor TTkContentTransferEncoding.Create;
begin
  inherited Create;
  FTokenType := 'content-transfer-encoding';
  Cte := '7bit';
end;

class function TTkContentTransferEncoding.PyClassName: string;
begin
  Result := 'ContentTransferEncoding';
end;

function TTkContentTransferEncoding.AsEwAllowed: Boolean;
begin
  Result := False;
end;

constructor TTkHeaderLabel.Create;
begin
  inherited Create;
  FTokenType := 'header-label';
end;

class function TTkHeaderLabel.PyClassName: string;
begin
  Result := 'HeaderLabel';
end;

function TTkHeaderLabel.AsEwAllowed: Boolean;
begin
  Result := False;
end;

constructor TTkMsgID.Create;
begin
  inherited Create;
  FTokenType := 'msg-id';
end;

class function TTkMsgID.PyClassName: string;
begin
  Result := 'MsgID';
end;

function TTkMsgID.AsEwAllowed: Boolean;
begin
  Result := False;
end;

function TTkMsgID.Fold(Policy: TPolicy): string;
begin
  { never folded, as a break inside would make it useless }
  Result := Str + Policy.Linesep;
end;

constructor TTkMessageID.Create;
begin
  inherited Create;
  FTokenType := 'message-id';
end;

class function TTkMessageID.PyClassName: string;
begin
  Result := 'MessageID';
end;

constructor TTkInvalidMessageID.Create;
begin
  inherited Create;
  FTokenType := 'invalid-message-id';
end;

class function TTkInvalidMessageID.PyClassName: string;
begin
  Result := 'InvalidMessageID';
end;

constructor TTkHeader.Create;
begin
  inherited Create;
  FTokenType := 'header';
end;

class function TTkHeader.PyClassName: string;
begin
  Result := 'Header';
end;

{ ---- the terminals }

constructor TTerminal.Create;
begin
  inherited Create;
  Text := '';
end;

constructor TTerminal.CreateText(const AText, ATokenType: string);
begin
  Create;
  Text := AText;
  FTokenType := ATokenType;
end;

class function TTerminal.PyClassName: string;
begin
  Result := 'Terminal';
end;

function TTerminal.Str: string;
begin
  Result := Text;
end;

function TTerminal.Value: string;
begin
  Result := '';
  raise NoAttribute(PyClassName, 'value');
end;

function TTerminal.Repr: string;
begin
  Result := PyClassName + '(' + PythonReprStr(Text) + ')';
end;

function TTerminal.AllDefects: TExceptionArray;
begin
  Result := DefectListArray(Defects);
end;

function TTerminal.StartswithFws: Boolean;
begin
  Result := False;
  raise NoAttribute(PyClassName, 'startswith_fws');
end;

function TTerminal.Comments: TStringArray;
begin
  Result := nil;
end;

function TTerminal.HasEncode: Boolean;
begin
  Result := True;
end;

procedure TTerminal.PPrint(const Indent: string);
begin
  WriteLn(PyClassName + '/' + TokenType);
end;

function TTerminal.Pp(const Indent: string): TStringArray;
var
  Extra: string;
begin
  if Defects.Count = 0 then
    Extra := ''
  else
    Extra := ' ' + DefectsRepr(DefectListArray(Defects));
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Indent + PyClassName + '/' + TokenTypeText(Self) + '(' +
    PythonReprStr(Text) + ')' + Extra;
end;

class function TWhiteSpaceTerminal.PyClassName: string;
begin
  Result := 'WhiteSpaceTerminal';
end;

function TWhiteSpaceTerminal.Value: string;
begin
  Result := ' ';
end;

function TWhiteSpaceTerminal.StartswithFws: Boolean;
begin
  Result := StartsIn(Text, WSP);
end;

class function TValueTerminal.PyClassName: string;
begin
  Result := 'ValueTerminal';
end;

function TValueTerminal.Value: string;
begin
  Result := Text;
end;

function TValueTerminal.StartswithFws: Boolean;
begin
  Result := False;
end;

class function TEWWhiteSpaceTerminal.PyClassName: string;
begin
  Result := 'EWWhiteSpaceTerminal';
end;

function TEWWhiteSpaceTerminal.Value: string;
begin
  Result := '';
end;

function TEWWhiteSpaceTerminal.Str: string;
begin
  Result := '';
end;

constructor TDefectItem.CreateDefect(D: Exception);
begin
  Create;
  FDefect := D;
end;

destructor TDefectItem.Destroy;
begin
  FDefect.Free;
  inherited Destroy;
end;

procedure TDefectItem.NoAttr(const Name: string);
begin
  raise NoAttribute(DefectName(FDefect), Name);
end;

function TDefectItem.TokenType: string;
begin
  NoAttr('token_type');
  Result := '';
end;

function TDefectItem.Str: string;
begin
  Result := DefectStr(FDefect);
end;

function TDefectItem.Value: string;
begin
  NoAttr('value');
  Result := '';
end;

function TDefectItem.Repr: string;
begin
  Result := DefectRepr(FDefect);
end;

function TDefectItem.AllDefects: TExceptionArray;
begin
  NoAttr('all_defects');
  Result := nil;
end;

function TDefectItem.StartswithFws: Boolean;
begin
  NoAttr('startswith_fws');
  Result := False;
end;

function TDefectItem.AsEwAllowed: Boolean;
begin
  NoAttr('as_ew_allowed');
  Result := False;
end;

function TDefectItem.SyntacticBreak: Boolean;
begin
  NoAttr('syntactic_break');
  Result := False;
end;

function TDefectItem.EwCombineAllowed: Boolean;
begin
  NoAttr('ew_combine_allowed');
  Result := False;
end;

function TDefectItem.Comments: TStringArray;
begin
  NoAttr('comments');
  Result := nil;
end;

function TDefectItem.Pp(const Indent: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Indent + '    !! invalid element in token list: ' + Repr;
end;

{ ---- the parser }

function VT(const S, TokenType: string): TValueTerminal;
begin
  Result := TValueTerminal.CreateText(S, TokenType);
end;

function WT(const S, TokenType: string): TWhiteSpaceTerminal;
begin
  Result := TWhiteSpaceTerminal.CreateText(S, TokenType);
end;

function HPE(const Msg: string): EHeaderParseError;
begin
  Result := EHeaderParseError.Create(Msg);
end;

function ExcRepr(E: Exception): string;
var
  N: string;
begin
  if E is EPyError then
    N := EPyError(E).PyName
  else
    N := E.ClassName;
  Result := N + '(' + PythonReprStr(E.Message) + ')';
end;

function MakeQuotedPairs(const Value: string): string;
begin
  { the backslash first, or it would hit the new ones }
  Result := StringReplace(Value, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
end;

function MakeParenthesisPairs(const Value: string): string;
begin
  Result := StringReplace(Value, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '(', '\(', [rfReplaceAll]);
  Result := StringReplace(Result, ')', '\)', [rfReplaceAll]);
end;

function QuoteString(const Value: string): string;
begin
  Result := '"' + MakeQuotedPairs(Value) + '"';
end;

{ _wsp_splitter(value, 1): Fragment, and the rest from the whitespace on }
procedure WspSplit(const Value: string; out Fragment, Remainder: string);
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Value)) and not (Value[I] in WSP) do
    Inc(I);
  Fragment := Copy(Value, 1, I - 1);
  Remainder := Copy(Value, I, MaxInt);
end;

{ the length of the match of '[^chars]+' at the start, 0 for none }
function NonEndMatch(const Value: string; const Ends: TChSet): Integer;
begin
  Result := 0;
  while (Result < Length(Value)) and not (Value[Result + 1] in Ends) do
    Inc(Result);
end;

procedure ValidateXtext(X: TToken);
var
  NonPrintables: TStringArray;
  I: Integer;
  S: string;
begin
  S := TTerminal(X).Text;
  NonPrintables := nil;
  for I := 1 to Length(S) do
    { control characters, blanks and DEL }
    if (Ord(S[I]) <= $20) or (S[I] = #$7F) then
      AddStrings(NonPrintables, [S[I]]);
  if Length(NonPrintables) > 0 then
    X.Defects.Add(ENonPrintableDefect.CreateChars(NonPrintables));
  if HasSurrogates(S) then
    X.Defects.Add(EUndecodableBytesDefect.Create(
      'Non-ASCII characters found in header token'));
end;

procedure GetPtextToEndchars(const Value: string; const EndChars: TChSet;
  out VChars, Rest: string; out HadQp: Boolean);
var
  Fragment, Remainder: string;
  P: Integer;
  Escape: Boolean;
begin
  WspSplit(Value, Fragment, Remainder);
  VChars := '';
  Escape := False;
  HadQp := False;
  P := 1;
  while P <= Length(Fragment) do
  begin
    if Fragment[P] = '\' then
    { a backslash takes the meaning from the next character }
    begin
      if Escape then
      begin
        Escape := False;
        HadQp := True;
      end
      else
      begin
        Escape := True;
        Inc(P);
        Continue;
      end;
    end;
    if Escape then
      Escape := False
    { one of the signs that end the text }
    else if Fragment[P] in EndChars then
      Break;
    VChars := VChars + Fragment[P];
    Inc(P);
  end;
  Rest := Copy(Fragment, P, MaxInt) + Remainder;
end;

function GetFws(const Value: string; out Rest: string): TToken;
var
  NewValue: string;
begin
  NewValue := PyLStrip(Value);
  Result := WT(Copy(Value, 1, Length(Value) - Length(NewValue)), 'fws');
  Rest := NewValue;
end;

function GetEncodedWord(const Value: string; out Rest: string;
  const TerminalType: string): TTkEncodedWord;
var
  Ew: TTkEncodedWord;
  Parts, Parts2: TStringArray;
  Tok, RemStr, Remainder, Text, Chars, R2, V: string;
  Decoded: TEwDecoded;
  Token: TToken;
  HasRemainder: Boolean;
begin
  Ew := TTkEncodedWord.Create;
  if not StartsWith(Value, '=?') then
    raise HPE('expected encoded word but found ' + Value);
  V := Copy(Value, 3, MaxInt);
  Parts := PySplitSep(V, '?=', 1);
  Tok := Parts[0];
  { no end of the encoded word }
  if Tok = V then
    raise HPE('expected encoded word but found ' + Value);
  HasRemainder := Length(Parts) > 1;
  if HasRemainder then
    RemStr := Parts[1]
  else
    RemStr := '';
  Remainder := RemStr;
  { the text itself may hold the end mark, as part of an encoded byte }
  if (Length(RemStr) > 1) and (RemStr[1] in ['0'..'9', 'a'..'f', 'A'..'F'])
    and (RemStr[2] in ['0'..'9', 'a'..'f', 'A'..'F']) and
    (PyCount(Tok, '?', 0, MaxInt) < 2) then
  begin
    Parts2 := PySplitSep(RemStr, '?=', 1);
    Tok := Tok + '?=' + Parts2[0];
    if Length(Parts2) > 1 then
      Remainder := Parts2[1]
    else
      Remainder := '';
  end;
  if Length(PySplitWs(Tok)) > 1 then
    Ew.Defects.Add(EInvalidHeaderDefect.Create(
      'whitespace inside encoded word'));
  Ew.Cte := OS(Value);
  Rest := Remainder;
  try
    Decoded := EwDecode('=?' + Tok + '?=', Ew.Defects);
  except
    on E: Exception do
      { the parts of the word are wrong }
      if (E is EPyValueError) or (E is EPyKeyError) or
        (E is ECodecsUnicodeError) then
        raise EInvalidEwError.Create('encoded word format invalid: ''' +
          Ew.Cte.S + '''')
      else
        raise;
  end;
  Ew.Charset := OS(Decoded.Charset);
  Ew.Lang := OS(Decoded.Lang);
  Text := Decoded.Str;
  { cut the text into words and white space }
  while Text <> '' do
  begin
    if Text[1] in WSP then
    begin
      Token := GetFws(Text, R2);
      Text := R2;
      Ew.Append(Token);
      Continue;
    end;
    WspSplit(Text, Chars, R2);
    Token := VT(Chars, TerminalType);
    ValidateXtext(Token);
    Ew.Append(Token);
    Text := R2;
  end;
  { a blank must follow, though many programs forget it }
  if (Rest <> '') and not (Rest[1] in WSP) then
    Ew.Defects.Add(EInvalidHeaderDefect.Create(
      'missing trailing whitespace after encoded-word'));
  Result := Ew;
end;

{ rfc2047_matcher.search: '=\?[^?]*\?[qQbB]\?.*?\?=' }
function Rfc2047Search(const S: string): Boolean;
var
  I, J: Integer;
begin
  I := 1;
  while I < Length(S) do
  begin
    if (S[I] = '=') and (S[I + 1] = '?') then
    begin
      J := I + 2;
      { the character set goes up to the next question mark }
      while (J <= Length(S)) and (S[J] <> '?') do
        Inc(J);
      if (J + 2 <= Length(S)) and (S[J + 1] in ['q', 'Q', 'b', 'B']) and
        (S[J + 2] = '?') then
      begin
        J := J + 3;
        { the text goes up to the end mark on the same line }
        while (J < Length(S)) and (S[J] <> #10) do
        begin
          if (S[J] = '?') and (S[J + 1] = '=') then
            Exit(True);
          Inc(J);
        end;
      end;
    end;
    Inc(I);
  end;
  Result := False;
end;

function GetUnstructured(const Value: string): TTkUnstructuredTokenList;
var
  Unstructured: TTkUnstructuredTokenList;
  V, R, Tok, Remainder: string;
  Token: TToken;
  ValidEw, HaveWs, Done: Boolean;
  P: Integer;
begin
  Unstructured := TTkUnstructuredTokenList.Create;
  V := Value;
  while V <> '' do
  begin
    { white space is a token of its own }
    if V[1] in WSP then
    begin
      Token := GetFws(V, R);
      V := R;
      Unstructured.Append(Token);
      Continue;
    end;
    ValidEw := True;
    if StartsWith(V, '=?') then
    begin
      Done := False;
      try
        Token := GetEncodedWord(V, R, 'utext');
        Done := True;
      except
        { it looked like an encoded word, but it is none }
        on EInvalidEwError do
          ValidEw := False;
        { no end mark, so it is plain text }
        on EHeaderParseError do
          ;
      end;
      if Done then
      begin
        V := R;
        HaveWs := True;
        if Unstructured.Count > 0 then
          { two words without a blank }
          if Unstructured[-1].TokenType <> 'fws' then
          begin
            Unstructured.Defects.Add(EInvalidHeaderDefect.Create(
              'missing whitespace before encoded word'));
            HaveWs := False;
          end;
        { the blank between two encoded words is not shown }
        if HaveWs and (Unstructured.Count > 1) then
          if Unstructured[-2].TokenType = 'encoded-word' then
            Unstructured[-1] := TEWWhiteSpaceTerminal.CreateText(
              Unstructured[-1].Str, 'fws');
        Unstructured.Append(Token);
        Continue;
      end;
    end;
    WspSplit(V, Tok, Remainder);
    { an encoded word may begin within the text }
    if ValidEw and Rfc2047Search(Tok) then
    begin
      P := Pos('=?', V);
      Tok := Copy(V, 1, P - 1);
      Remainder := Copy(V, P, MaxInt);
    end;
    Token := VT(Tok, 'utext');
    ValidateXtext(Token);
    Unstructured.Append(Token);
    V := Remainder;
  end;
  Result := Unstructured;
end;

function GetQpCtext(const Value: string; out Rest: string): TToken;
var
  PText: string;
  HadQp: Boolean;
begin
  GetPtextToEndchars(Value, ['(', ')'], PText, Rest, HadQp);
  Result := WT(PText, 'ptext');
  ValidateXtext(Result);
end;

function GetQcontent(const Value: string; out Rest: string): TToken;
var
  PText: string;
  HadQp: Boolean;
begin
  GetPtextToEndchars(Value, ['"'], PText, Rest, HadQp);
  Result := VT(PText, 'ptext');
  ValidateXtext(Result);
end;

function GetAtext(const Value: string; out Rest: string): TToken;
var
  N: Integer;
begin
  N := NonEndMatch(Value, ATOM_ENDS);
  if N = 0 then
    raise HPE('expected atext but found ''' + Value + '''');
  Rest := Copy(Value, N + 1, MaxInt);
  Result := VT(Copy(Value, 1, N), 'atext');
  ValidateXtext(Result);
end;

function GetBareQuotedString(const Value: string;
  out Rest: string): TTkBareQuotedString;
var
  Bqs: TTkBareQuotedString;
  V, R: string;
  Token: TToken;
  ValidEw: Boolean;
begin
  if (Value = '') or (Value[1] <> '"') then
    raise HPE('expected ''"'' but found ''' + Value + '''');
  Bqs := TTkBareQuotedString.Create;
  V := Copy(Value, 2, MaxInt);
  { empty quotes, so the text is empty too }
  if StartsIn(V, ['"']) then
  begin
    Token := GetQcontent(V, R);
    V := R;
    Bqs.Append(Token);
  end;
  while (V <> '') and (V[1] <> '"') do
  begin
    if V[1] in WSP then
    begin
      Token := GetFws(V, R);
      V := R;
    end
    { not allowed within quotes, but it happens }
    else if Copy(V, 1, 2) = '=?' then
    begin
      ValidEw := False;
      try
        Token := GetEncodedWord(V, R);
        V := R;
        Bqs.Defects.Add(EInvalidHeaderDefect.Create(
          'encoded word inside quoted string'));
        ValidEw := True;
      except
        { no encoded word, so it is plain text }
        on EHeaderParseError do
        begin
          Token := GetQcontent(V, R);
          V := R;
        end;
      end;
      if ValidEw and (Bqs.Count > 1) then
        if (Bqs[-1].TokenType = 'fws') and
          (Bqs[-2].TokenType = 'encoded-word') then
          Bqs[-1] := TEWWhiteSpaceTerminal.CreateText(Bqs[-1].Str, 'fws');
    end
    else
    begin
      Token := GetQcontent(V, R);
      V := R;
    end;
    Bqs.Append(Token);
  end;
  { the closing quote is missing }
  if V = '' then
  begin
    Bqs.Defects.Add(EInvalidHeaderDefect.Create(
      'end of header inside quoted string'));
    Rest := V;
    Exit(Bqs);
  end;
  { behind the closing quote }
  Rest := Copy(V, 2, MaxInt);
  Result := Bqs;
end;

function GetComment(const Value: string; out Rest: string): TTkComment;
var
  Comment: TTkComment;
  V, R: string;
  Token: TToken;
begin
  if (Value <> '') and (Value[1] <> '(') then
    raise HPE('expected ''('' but found ''' + Value + '''');
  Comment := TTkComment.Create;
  V := CpRest(Value);
  while (V <> '') and (V[1] <> ')') do
  begin
    if V[1] in WSP then
      Token := GetFws(V, R)
    { a comment within the comment }
    else if V[1] = '(' then
      Token := GetComment(V, R)
    else
      Token := GetQpCtext(V, R);
    V := R;
    Comment.Append(Token);
  end;
  { the closing bracket is missing }
  if V = '' then
  begin
    Comment.Defects.Add(EInvalidHeaderDefect.Create(
      'end of header inside comment'));
    Rest := V;
    Exit(Comment);
  end;
  Rest := Copy(V, 2, MaxInt);
  Result := Comment;
end;

function GetCfws(const Value: string; out Rest: string): TTkCFWSList;
var
  V, R: string;
  Token: TToken;
begin
  Result := TTkCFWSList.Create;
  V := Value;
  while StartsIn(V, CFWS_LEADER) do
  begin
    if V[1] in WSP then
      Token := GetFws(V, R)
    else
      Token := GetComment(V, R);
    V := R;
    Result.Append(Token);
  end;
  Rest := V;
end;

function GetQuotedString(const Value: string;
  out Rest: string): TTkQuotedString;
var
  V, R: string;
begin
  Result := TTkQuotedString.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Result.Append(GetCfws(V, R));
    V := R;
  end;
  Result.Append(GetBareQuotedString(V, R));
  V := R;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Result.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
end;

function GetAtom(const Value: string; out Rest: string): TTkAtom;
var
  Atom: TTkAtom;
  V, R: string;
  Token: TToken;
begin
  Atom := TTkAtom.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Atom.Append(GetCfws(V, R));
    V := R;
  end;
  if StartsIn(V, ATOM_ENDS) then
    raise HPE('expected atom but found ''' + V + '''');
  { not allowed here, but often seen }
  if StartsWith(V, '=?') then
  begin
    try
      Token := GetEncodedWord(V, R);
    except
      on EHeaderParseError do
        Token := GetAtext(V, R);
    end;
  end
  else
    Token := GetAtext(V, R);
  V := R;
  Atom.Append(Token);
  if StartsIn(V, CFWS_LEADER) then
  begin
    Atom.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Atom;
end;

function GetDotAtomText(const Value: string; out Rest: string):
  TTkDotAtomText;
var
  Dat: TTkDotAtomText;
  V, R: string;
begin
  Dat := TTkDotAtomText.Create;
  if (Value = '') or (Value[1] in ATOM_ENDS) then
    raise HPE('expected atom at a start of dot-atom-text but found ''' +
      Value + '''');
  V := Value;
  while (V <> '') and not (V[1] in ATOM_ENDS) do
  begin
    Dat.Append(GetAtext(V, R));
    V := R;
    if StartsIn(V, ['.']) then
    begin
      Dat.Append(DOT);
      V := Copy(V, 2, MaxInt);
    end;
  end;
  { a dot at the end is wrong }
  if Dat[-1] = DOT then
    raise HPE('expected atom at end of dot-atom-text but found ''' +
      '.' + V + '''');
  Rest := V;
  Result := Dat;
end;

function GetDotAtom(const Value: string; out Rest: string): TTkDotAtom;
var
  Da: TTkDotAtom;
  V, R: string;
  Token: TToken;
begin
  Da := TTkDotAtom.Create;
  V := Value;
  if C0(V) in CFWS_LEADER then
  begin
    Da.Append(GetCfws(V, R));
    V := R;
  end;
  if StartsWith(V, '=?') then
  begin
    try
      Token := GetEncodedWord(V, R);
    except
      on EHeaderParseError do
        Token := GetDotAtomText(V, R);
    end;
  end
  else
    Token := GetDotAtomText(V, R);
  V := R;
  Da.Append(Token);
  if StartsIn(V, CFWS_LEADER) then
  begin
    Da.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Da;
end;

function GetWord(const Value: string; out Rest: string): TTokenList;
var
  Leader: TToken;
  V, R: string;
begin
  V := Value;
  if C0(V) in CFWS_LEADER then
  begin
    Leader := GetCfws(V, R);
    V := R;
  end
  else
    Leader := nil;
  if V = '' then
    raise HPE('Expected ''atom'' or ''quoted-string'' but found nothing.');
  { the first character tells the two kinds apart }
  if V[1] = '"' then
    Result := GetQuotedString(V, R)
  else if V[1] in SPECIALS then
    raise HPE('Expected ''atom'' or ''quoted-string'' but found ''' + V +
      '''')
  else
    Result := GetAtom(V, R);
  V := R;
  { what came in front belongs to the word }
  if Leader <> nil then
    Result.Insert(0, Leader);
  Rest := V;
end;

function GetPhrase(const Value: string; out Rest: string): TTkPhrase;
var
  Phrase: TTkPhrase;
  V, R: string;
  Token: TToken;
begin
  Phrase := TTkPhrase.Create;
  V := Value;
  try
    Token := GetWord(V, R);
    V := R;
    Phrase.Append(Token);
  except
    { go on, and only note the defect }
    on EHeaderParseError do
      Phrase.Defects.Add(EInvalidHeaderDefect.Create(
        'phrase does not start with word'));
  end;
  while (V <> '') and not (V[1] in PHRASE_ENDS) do
  begin
    { a dot is allowed by the old rules only }
    if V[1] = '.' then
    begin
      Phrase.Append(DOT);
      Phrase.Defects.Add(EObsoleteHeaderDefect.Create('period in ''phrase'''));
      V := Copy(V, 2, MaxInt);
    end
    else
    begin
      try
        Token := GetWord(V, R);
        V := R;
      except
        on EHeaderParseError do
        begin
          { a comment without a word after it }
          if V[1] in CFWS_LEADER then
          begin
            Token := GetCfws(V, R);
            V := R;
            Phrase.Defects.Add(EObsoleteHeaderDefect.Create(
              'comment found without atom'));
          end
          else
            raise;
        end;
      end;
      Phrase.Append(Token);
    end;
  end;
  Rest := V;
  Result := Phrase;
end;

function GetLocalPart(const Value: string; out Rest: string): TTkLocalPart;
var
  LocalPart: TTkLocalPart;
  Leader: TToken;
  Token: TTokenList;
  ObsLocalPart: TTkObsLocalPart;
  V, R: string;
begin
  LocalPart := TTkLocalPart.Create;
  Leader := nil;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Leader := GetCfws(V, R);
    V := R;
  end;
  if V = '' then
    raise HPE('expected local-part but found ''' + V + '''');
  { try the usual form first, then a word, then the old form }
  try
    Token := GetDotAtom(V, R);
    V := R;
  except
    on EHeaderParseError do
    begin
      try
        Token := GetWord(V, R);
        V := R;
      except
        on EHeaderParseError do
        begin
          { nothing that could be a name }
          if (V[1] <> '\') and (V[1] in PHRASE_ENDS) then
            raise;
          Token := TTokenList.Create;
        end;
      end;
    end;
  end;
  if Leader <> nil then
    Token.Insert(0, Leader);
  LocalPart.Append(Token);
  { something is left, so read all of it by the old rules }
  if (V <> '') and ((V[1] = '\') or not (V[1] in PHRASE_ENDS)) then
  begin
    ObsLocalPart := GetObsLocalPart(LocalPart.Str + V, R);
    V := R;
    if ObsLocalPart.TokenType = 'invalid-obs-local-part' then
      LocalPart.Defects.Add(EInvalidHeaderDefect.Create('local-part is not ' +
        'dot-atom, quoted-string, or obs-local-part'))
    else
      LocalPart.Defects.Add(EObsoleteHeaderDefect.Create('local-part is not ' +
        'a dot-atom (contains CFWS)'));
    LocalPart[0] := ObsLocalPart;
  end;
  { this needs a server that can deal with UTF-8 }
  if not CanEncode(LocalPart.Value, 'ascii') then
    LocalPart.Defects.Add(ENonASCIILocalPartDefect.Create(
      'local-part contains non-ASCII characters)'));
  Rest := V;
  Result := LocalPart;
end;

function GetObsLocalPart(const Value: string;
  out Rest: string): TTkObsLocalPart;
var
  Olp: TTkObsLocalPart;
  LastNonWsWasDot: Boolean;
  V, R: string;
  Token: TToken;
begin
  Olp := TTkObsLocalPart.Create;
  LastNonWsWasDot := False;
  V := Value;
  while (V <> '') and ((V[1] = '\') or not (V[1] in PHRASE_ENDS)) do
  begin
    if V[1] = '.' then
    begin
      { two dots in a row }
      if LastNonWsWasDot then
        Olp.Defects.Add(EInvalidHeaderDefect.Create('invalid repeated ''.'''));
      Olp.Append(DOT);
      LastNonWsWasDot := True;
      V := Copy(V, 2, MaxInt);
      Continue;
    end
    else if V[1] = '\' then
    begin
      Olp.Append(VT(V[1], 'misplaced-special'));
      V := Copy(V, 2, MaxInt);
      Olp.Defects.Add(EInvalidHeaderDefect.Create('''\'' character outside ' +
        'of quoted-string/ccontent'));
      LastNonWsWasDot := False;
      Continue;
    end;
    { two words without a dot between them }
    if (Olp.Count > 0) and (Olp[-1].TokenType <> 'dot') then
      Olp.Defects.Add(EInvalidHeaderDefect.Create(
        'missing ''.'' between words'));
    try
      Token := GetWord(V, R);
      V := R;
      LastNonWsWasDot := False;
    except
      on EHeaderParseError do
      begin
        if not (V[1] in CFWS_LEADER) then
          raise;
        Token := GetCfws(V, R);
        V := R;
      end;
    end;
    Olp.Append(Token);
  end;
  if Olp.Count = 0 then
    raise HPE('expected obs-local-part but found ''' + V + '''');
  { a dot at the front, perhaps after a comment }
  if (Olp[0].TokenType = 'dot') or ((Olp[0].TokenType = 'cfws') and
    (Olp.Count > 1) and (Olp[1].TokenType = 'dot')) then
    Olp.Defects.Add(EInvalidHeaderDefect.Create(
      'Invalid leading ''.'' in local part'));
  { a dot at the end, perhaps before a comment }
  if (Olp[-1].TokenType = 'dot') or ((Olp[-1].TokenType = 'cfws') and
    (Olp.Count > 1) and (Olp[-2].TokenType = 'dot')) then
    Olp.Defects.Add(EInvalidHeaderDefect.Create(
      'Invalid trailing ''.'' in local part'));
  if Olp.Defects.Count > 0 then
    Olp.SetTokenType('invalid-obs-local-part');
  Rest := V;
  Result := Olp;
end;

function GetDtext(const Value: string; out Rest: string): TToken;
var
  PText: string;
  HadQp: Boolean;
begin
  GetPtextToEndchars(Value, ['[', ']'], PText, Rest, HadQp);
  Result := VT(PText, 'ptext');
  if HadQp then
    Result.Defects.Add(EObsoleteHeaderDefect.Create(
      'quoted printable found in domain-literal'));
  ValidateXtext(Result);
end;

function CheckForEarlyDlEnd(const Value: string;
  DomainLiteral: TTkDomainLiteral): Boolean;
begin
  { the closing bracket is still to come }
  if Value <> '' then
    Exit(False);
  { a defect in place of a token, as Python does by mistake }
  DomainLiteral.Append(TDefectItem.CreateDefect(EInvalidHeaderDefect.Create(
    'end of input inside domain-literal')));
  DomainLiteral.Append(VT(']', 'domain-literal-end'));
  Result := True;
end;

function GetDomainLiteral(const Value: string;
  out Rest: string): TTkDomainLiteral;
var
  Dl: TTkDomainLiteral;
  V, R: string;
begin
  Dl := TTkDomainLiteral.Create;
  V := Value;
  if C0(V) in CFWS_LEADER then
  begin
    Dl.Append(GetCfws(V, R));
    V := R;
  end;
  if V = '' then
    raise HPE('expected domain-literal');
  if V[1] <> '[' then
    raise HPE('expected ''['' at start of domain-literal but found ''' + V +
      '''');
  V := Copy(V, 2, MaxInt);
  Rest := V;
  if CheckForEarlyDlEnd(V, Dl) then
    Exit(Dl);
  Dl.Append(VT('[', 'domain-literal-start'));
  if V[1] in WSP then
  begin
    Dl.Append(GetFws(V, R));
    V := R;
  end;
  Dl.Append(GetDtext(V, R));
  V := R;
  Rest := V;
  { the end came early, so the bracket is made up }
  if CheckForEarlyDlEnd(V, Dl) then
    Exit(Dl);
  if V[1] in WSP then
  begin
    Dl.Append(GetFws(V, R));
    V := R;
  end;
  Rest := V;
  if CheckForEarlyDlEnd(V, Dl) then
    Exit(Dl);
  { all of the text is read, so only the bracket may be left }
  if V[1] <> ']' then
    raise HPE('expected '']'' at end of domain-literal but found ''' + V +
      '''');
  Dl.Append(VT(']', 'domain-literal-end'));
  V := Copy(V, 2, MaxInt);
  { a comment may follow the bracket }
  if StartsIn(V, CFWS_LEADER) then
  begin
    Dl.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Dl;
end;

function GetDomain(const Value: string; out Rest: string): TTkDomain;
var
  Domain: TTkDomain;
  Leader: TToken;
  Token: TTokenList;
  V, R: string;
  Inner: TTokenList;
  I: Integer;
begin
  Domain := TTkDomain.Create;
  Leader := nil;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Leader := GetCfws(V, R);
    V := R;
  end;
  if V = '' then
    raise HPE('expected domain but found ''' + V + '''');
  { an address in numbers, such as [127.0.0.1] }
  if V[1] = '[' then
  begin
    Token := GetDomainLiteral(V, R);
    V := R;
    { what came in front belongs to the domain }
    if Leader <> nil then
      Token.Insert(0, Leader);
    Domain.Append(Token);
    Rest := V;
    Exit(Domain);
  end;
  try
    Token := GetDotAtom(V, R);
  except
    { the old rules allow blanks around the dots }
    on EHeaderParseError do
      Token := GetAtom(V, R);
  end;
  V := R;
  { a second at sign is always wrong }
  if StartsIn(V, ['@']) then
    raise HPE('Invalid Domain');
  if Leader <> nil then
    Token.Insert(0, Leader);
  Domain.Append(Token);
  { a dot is left, so this is the old form }
  if StartsIn(V, ['.']) then
  begin
    Domain.Defects.Add(EObsoleteHeaderDefect.Create(
      'domain is not a dot-atom (contains CFWS)'));
    { take the words out, so that all lie at the same level }
    if Domain[0].TokenType = 'dot-atom' then
    begin
      Inner := TTokenList(Domain[0]);
      Domain.Clear;
      for I := 0 to Inner.Count - 1 do
        Domain.Append(Inner[I]);
    end;
    while StartsIn(V, ['.']) do
    begin
      { one shared token stands for all dots }
      Domain.Append(DOT);
      Domain.Append(GetAtom(Copy(V, 2, MaxInt), R));
      V := R;
    end;
  end;
  Rest := V;
  Result := Domain;
end;

function GetAddrSpec(const Value: string; out Rest: string): TTkAddrSpec;
var
  AddrSpec: TTkAddrSpec;
  V, R: string;
begin
  AddrSpec := TTkAddrSpec.Create;
  AddrSpec.Append(GetLocalPart(Value, R));
  V := R;
  { a name without a domain, as on the local machine }
  if (V = '') or (V[1] <> '@') then
  begin
    AddrSpec.Defects.Add(EInvalidHeaderDefect.Create(
      'addr-spec local part with no domain'));
    Rest := V;
    Exit(AddrSpec);
  end;
  AddrSpec.Append(VT('@', 'address-at-symbol'));
  AddrSpec.Append(GetDomain(Copy(V, 2, MaxInt), R));
  Rest := R;
  Result := AddrSpec;
end;

function GetObsRoute(const Value: string; out Rest: string): TTkObsRoute;
var
  ObsRoute: TTkObsRoute;
  V, R: string;
begin
  ObsRoute := TTkObsRoute.Create;
  V := Value;
  { commas and blanks may stand in front }
  while (V <> '') and ((V[1] = ',') or (V[1] in CFWS_LEADER)) do
  begin
    if V[1] in CFWS_LEADER then
    begin
      ObsRoute.Append(GetCfws(V, R));
      V := R;
    end
    else if V[1] = ',' then
    begin
      ObsRoute.Append(ListSeparator);
      V := Copy(V, 2, MaxInt);
    end;
  end;
  { the way goes over domains only }
  if (V = '') or (V[1] <> '@') then
    raise HPE('expected obs-route domain but found ''' + V + '''');
  ObsRoute.Append(RouteComponentMarker);
  ObsRoute.Append(GetDomain(Copy(V, 2, MaxInt), R));
  V := R;
  { more domains, parted by commas }
  while StartsIn(V, [',']) do
  begin
    ObsRoute.Append(ListSeparator);
    V := Copy(V, 2, MaxInt);
    { the error for this comes below }
    if V = '' then
      Break;
    if V[1] in CFWS_LEADER then
    begin
      ObsRoute.Append(GetCfws(V, R));
      V := R;
    end;
    if V = '' then
      Break;
    { there may also be nothing between two commas }
    if V[1] = '@' then
    begin
      ObsRoute.Append(RouteComponentMarker);
      ObsRoute.Append(GetDomain(Copy(V, 2, MaxInt), R));
      V := R;
    end;
  end;
  if V = '' then
    raise HPE('end of header while parsing obs-route');
  if V[1] <> ':' then
    raise HPE('expected '':'' marking end of obs-route but found ''' + V +
      '''');
  ObsRoute.Append(VT(':', 'end-of-obs-route-marker'));
  Rest := Copy(V, 2, MaxInt);
  Result := ObsRoute;
end;

function GetAngleAddr(const Value: string; out Rest: string): TTkAngleAddr;
var
  Aa: TTkAngleAddr;
  V, R: string;
  Token: TToken;
begin
  Aa := TTkAngleAddr.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Aa.Append(GetCfws(V, R));
    V := R;
  end;
  if (V = '') or (V[1] <> '<') then
    raise HPE('expected angle-addr but found ''' + V + '''');
  Aa.Append(VT('<', 'angle-addr-start'));
  V := Copy(V, 2, MaxInt);
  { empty brackets are used for the sender of error messages }
  if StartsIn(V, ['>']) then
  begin
    Aa.Append(VT('>', 'angle-addr-end'));
    Aa.Defects.Add(EInvalidHeaderDefect.Create(
      'null addr-spec in angle-addr'));
    Rest := Copy(V, 2, MaxInt);
    Exit(Aa);
  end;
  try
    Token := GetAddrSpec(V, R);
    V := R;
  except
    on EHeaderParseError do
    begin
      { no plain address, so perhaps one with a way in front }
      try
        Token := GetObsRoute(V, R);
        V := R;
        Aa.Defects.Add(EObsoleteHeaderDefect.Create(
          'obsolete route specification in angle-addr'));
      except
        on EHeaderParseError do
          raise HPE('expected addr-spec or obs-route but found ''' + V +
            '''');
      end;
      { the address comes after the way }
      Aa.Append(Token);
      Token := GetAddrSpec(V, R);
      V := R;
    end;
  end;
  Aa.Append(Token);
  if StartsIn(V, ['>']) then
    V := Copy(V, 2, MaxInt)
  { go on as if the bracket were there }
  else
    Aa.Defects.Add(EInvalidHeaderDefect.Create(
      'missing trailing ''>'' on angle-addr'));
  Aa.Append(VT('>', 'angle-addr-end'));
  if StartsIn(V, CFWS_LEADER) then
  begin
    Aa.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Aa;
end;

function GetDisplayName(const Value: string;
  out Rest: string): TTkDisplayName;
var
  Dn: TTkDisplayName;
  Token: TTkPhrase;
  I: Integer;
begin
  Dn := TTkDisplayName.Create;
  Token := GetPhrase(Value, Rest);
  { the words themselves, not the phrase around them }
  Dn.Extend(Token);
  { the display name frees its own, so it needs copies }
  for I := 0 to Token.Defects.Count - 1 do
    Dn.Defects.Add(CopyDefect(Token.Defects.Defect(I)));
  Result := Dn;
end;

function GetNameAddr(const Value: string; out Rest: string): TTkNameAddr;
var
  Na: TTkNameAddr;
  Leader: TToken;
  V, R: string;
  Token: TTokenList;
begin
  Na := TTkNameAddr.Create;
  Leader := nil;
  V := Value;
  if V = '' then
    raise HPE('expected name-addr but found ''' + V + '''');
  if V[1] in CFWS_LEADER then
  begin
    Leader := GetCfws(V, R);
    V := R;
    if V = '' then
      raise HPE('expected name-addr but found ''' + Leader.Str + '''');
  end;
  { a name stands in front of the brackets }
  if V[1] <> '<' then
  begin
    if V[1] in PHRASE_ENDS then
      raise HPE('expected name-addr but found ''' + V + '''');
    Token := GetDisplayName(V, R);
    V := R;
    if V = '' then
      raise HPE('expected name-addr but found ''' + Token.Str + '''');
    { the blank in front goes into the first word }
    if Leader <> nil then
    begin
      if Token[0].IsList then
        TTokenList(Token[0]).Insert(0, Leader)
      else
        Token.Insert(0, Leader);
      Leader := nil;
    end;
    Na.Append(Token);
  end;
  Token := GetAngleAddr(V, R);
  V := R;
  { without a name it belongs to the address }
  if Leader <> nil then
    Token.Insert(0, Leader);
  Na.Append(Token);
  Rest := V;
  Result := Na;
end;

function GetMailbox(const Value: string; out Rest: string): TTkMailbox;
var
  Mailbox: TTkMailbox;
  Token: TTokenList;
  V, R: string;
  D: TExceptionArray;
  I: Integer;
begin
  Mailbox := TTkMailbox.Create;
  V := Value;
  try
    Token := GetNameAddr(V, R);
    V := R;
  except
    { no brackets, so it has to be the plain form }
    on EHeaderParseError do
    begin
      try
        Token := GetAddrSpec(V, R);
        V := R;
      except
        on EHeaderParseError do
          raise HPE('expected mailbox but found ''' + V + '''');
      end;
    end;
  end;
  { the list also holds the defects of the tokens below }
  D := Token.AllDefects;
  for I := 0 to High(D) do
    if D[I] is EInvalidHeaderDefect then
    begin
      Mailbox.SetTokenType('invalid-mailbox');
      Break;
    end;
  Mailbox.Append(Token);
  Rest := V;
  Result := Mailbox;
end;

function GetInvalidMailbox(const Value: string; const EndChars: string;
  out Rest: string): TTkInvalidMailbox;
var
  V, R: string;
begin
  Result := TTkInvalidMailbox.Create;
  V := Value;
  while (V <> '') and (Pos(V[1], EndChars) = 0) do
  begin
    { signs that cannot begin a word }
    if V[1] in PHRASE_ENDS then
    begin
      Result.Append(VT(V[1], 'misplaced-special'));
      V := Copy(V, 2, MaxInt);
    end
    else
    begin
      Result.Append(GetPhrase(V, R));
      V := R;
    end;
  end;
  Rest := V;
end;

function GetMailboxList(const Value: string;
  out Rest: string): TTkMailboxList;
var
  Ml: TTkMailboxList;
  V, R: string;
  Token: TTokenList;
  Leader: TToken;
  Mailbox: TTokenList;
  Done: Boolean;
begin
  Ml := TTkMailboxList.Create;
  V := Value;
  while (V <> '') and (V[1] <> ';') do
  begin
    { this flag stands for the except part in Python }
    Done := False;
    try
      Token := GetMailbox(V, R);
      V := R;
      Ml.Append(Token);
      Done := True;
    except
      { looked at below, outside of the handler }
      on EHeaderParseError do
        ;
    end;
    if not Done then
    begin
      Leader := nil;
      if V[1] in CFWS_LEADER then
      begin
        Leader := GetCfws(V, R);
        V := R;
        { only blanks before the next comma }
        if (V = '') or (V[1] in [',', ';']) then
        begin
          Ml.Append(Leader);
          Ml.Defects.Add(EObsoleteHeaderDefect.Create(
            'empty element in mailbox-list'));
        end
        else
        { something is there, but it is no address }
        begin
          Token := GetInvalidMailbox(V, ',;', R);
          V := R;
          if Leader <> nil then
            Token.Insert(0, Leader);
          Ml.Append(Token);
          Ml.Defects.Add(EInvalidHeaderDefect.Create(
            'invalid mailbox in mailbox-list'));
        end;
      end
      { two commas in a row }
      else if V[1] = ',' then
        Ml.Defects.Add(EObsoleteHeaderDefect.Create(
          'empty element in mailbox-list'))
      else
      begin
        Token := GetInvalidMailbox(V, ',;', R);
        V := R;
        if Leader <> nil then
          Token.Insert(0, Leader);
        Ml.Append(Token);
        Ml.Defects.Add(EInvalidHeaderDefect.Create(
          'invalid mailbox in mailbox-list'));
      end;
    end;
    { there is more text behind the address, which makes it wrong }
    if (V <> '') and not (V[1] in [',', ';']) then
    begin
      { the last one of the list }
      Mailbox := TTokenList(Ml[-1]);
      Mailbox.SetTokenType('invalid-mailbox');
      Token := GetInvalidMailbox(V, ',;', R);
      V := R;
      Mailbox.Extend(Token);
      Ml.Defects.Add(EInvalidHeaderDefect.Create(
        'invalid mailbox in mailbox-list'));
    end;
    if StartsIn(V, [',']) then
    begin
      Ml.Append(ListSeparator);
      V := Copy(V, 2, MaxInt);
    end;
  end;
  Rest := V;
  Result := Ml;
end;

function GetGroupList(const Value: string; out Rest: string): TTkGroupList;
var
  Gl: TTkGroupList;
  Leader: TToken;
  V, R: string;
  Token: TTkMailboxList;
begin
  Gl := TTkGroupList.Create;
  V := Value;
  Rest := V;
  { a group may be empty, but this is the end of the text }
  if V = '' then
  begin
    Gl.Defects.Add(EInvalidHeaderDefect.Create(
      'end of header before group-list'));
    Exit(Gl);
  end;
  Leader := nil;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Leader := GetCfws(V, R);
    V := R;
    Rest := V;
    if V = '' then
    begin
      Gl.Defects.Add(EInvalidHeaderDefect.Create(
        'end of header in group-list'));
      Gl.Append(Leader);
      Exit(Gl);
    end;
    { only blanks between the colon and the semicolon }
    if V[1] = ';' then
    begin
      Gl.Append(Leader);
      Exit(Gl);
    end;
  end;
  Token := GetMailboxList(V, R);
  V := R;
  Rest := V;
  { nothing but commas and blanks }
  if Length(Token.AllMailboxes) = 0 then
  begin
    if Leader <> nil then
      Gl.Append(Leader);
    Gl.Extend(Token);
    Gl.Defects.Add(EObsoleteHeaderDefect.Create(
      'group-list with empty entries'));
    Exit(Gl);
  end;
  if Leader <> nil then
    Token.Insert(0, Leader);
  Gl.Append(Token);
  Result := Gl;
end;

function GetGroup(const Value: string; out Rest: string): TTkGroup;
var
  Group: TTkGroup;
  V, R: string;
  Token: TTokenList;
begin
  Group := TTkGroup.Create;
  Token := GetDisplayName(Value, R);
  V := R;
  { the colon tells a group from an address }
  if (V = '') or (V[1] <> ':') then
    raise HPE('expected '':'' at end of group display name but found ''' +
      V + '''');
  Group.Append(Token);
  Group.Append(VT(':', 'group-display-name-terminator'));
  V := Copy(V, 2, MaxInt);
  { a group without members }
  if StartsIn(V, [';']) then
  begin
    Group.Append(VT(';', 'group-terminator'));
    Rest := Copy(V, 2, MaxInt);
    Exit(Group);
  end;
  Group.Append(GetGroupList(V, R));
  V := R;
  { the semicolon is missing at the end; it is made up below }
  if V = '' then
    Group.Defects.Add(EInvalidHeaderDefect.Create('end of header in group'))
  else if V[1] <> ';' then
    raise HPE('expected '';'' at end of group but found ' + V);
  Group.Append(VT(';', 'group-terminator'));
  V := Copy(V, 2, MaxInt);
  if StartsIn(V, CFWS_LEADER) then
  begin
    Group.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Group;
end;

function GetAddress(const Value: string; out Rest: string): TTkAddress;
var
  Address: TTkAddress;
  Token: TTokenList;
  R: string;
begin
  Address := TTkAddress.Create;
  try
    Token := GetGroup(Value, R);
  { no group, so it has to be a single address }
  except
    on EHeaderParseError do
    begin
      try
        Token := GetMailbox(Value, R);
      except
        on EHeaderParseError do
          raise HPE('expected address but found ''' + Value + '''');
      end;
    end;
  end;
  Address.Append(Token);
  Rest := R;
  Result := Address;
end;

function GetAddressList(const Value: string;
  out Rest: string): TTkAddressList;
var
  Al: TTkAddressList;
  V, R: string;
  Token: TTokenList;
  Leader: TToken;
  Mailbox: TTokenList;
  Done: Boolean;
begin
  Al := TTkAddressList.Create;
  V := Value;
  while V <> '' do
  begin
    { this flag stands for the except part in Python }
    Done := False;
    try
      Token := GetAddress(V, R);
      V := R;
      Al.Append(Token);
      Done := True;
    except
      { looked at below, outside of the handler }
      on EHeaderParseError do
        ;
    end;
    if not Done then
    begin
      Leader := nil;
      if V[1] in CFWS_LEADER then
      begin
        Leader := GetCfws(V, R);
        V := R;
        { only blanks before the next comma }
        if (V = '') or (V[1] = ',') then
        begin
          Al.Append(Leader);
          Al.Defects.Add(EObsoleteHeaderDefect.Create(
            'address-list entry with no content'));
        end
        else
        begin
          Token := GetInvalidMailbox(V, ',', R);
          V := R;
          if Leader <> nil then
            Token.Insert(0, Leader);
          { a wrong address also needs the token around it }
          Al.Append(TTkAddress.CreateFrom([Token]));
          Al.Defects.Add(EInvalidHeaderDefect.Create(
            'invalid address in address-list'));
        end;
      end
      else if V[1] = ',' then
        Al.Defects.Add(EObsoleteHeaderDefect.Create(
          'empty element in address-list'))
      else
      begin
        Token := GetInvalidMailbox(V, ',', R);
        V := R;
        if Leader <> nil then
          Token.Insert(0, Leader);
        Al.Append(TTkAddress.CreateFrom([Token]));
        Al.Defects.Add(EInvalidHeaderDefect.Create(
          'invalid address in address-list'));
      end;
    end;
    { there is more text behind the address, which makes it wrong }
    if (V <> '') and (V[1] <> ',') then
    begin
      { the last token may be a blank, and Python fails here too }
      if not Al[-1].IsList then
        raise EPyTypeError.Create('''' + Al[-1].PyClassName +
          ''' object is not subscriptable');
      { the mailbox or group within the address }
      Mailbox := TTokenList(TTokenList(Al[-1])[0]);
      Mailbox.SetTokenType('invalid-mailbox');
      Token := GetInvalidMailbox(V, ',', R);
      V := R;
      Mailbox.Extend(Token);
      Al.Defects.Add(EInvalidHeaderDefect.Create(
        'invalid address in address-list'));
    end;
    { this has to be the comma }
    if V <> '' then
    begin
      Al.Append(ListSeparator);
      V := CpRest(V);
    end;
  end;
  Rest := V;
  Result := Al;
end;

function GetNoFoldLiteral(const Value: string;
  out Rest: string): TTkNoFoldLiteral;
var
  Nfl: TTkNoFoldLiteral;
  V, R: string;
begin
  Nfl := TTkNoFoldLiteral.Create;
  if Value = '' then
    raise HPE('expected no-fold-literal but found ''' + Value + '''');
  if Value[1] <> '[' then
    raise HPE('expected ''['' at the start of no-fold-literal but found ''' +
      Value + '''');
  Nfl.Append(VT('[', 'no-fold-literal-start'));
  V := Copy(Value, 2, MaxInt);
  Nfl.Append(GetDtext(V, R));
  V := R;
  if (V = '') or (V[1] <> ']') then
    raise HPE('expected '']'' at the end of no-fold-literal but found ''' +
      V + '''');
  Nfl.Append(VT(']', 'no-fold-literal-end'));
  Rest := Copy(V, 2, MaxInt);
  Result := Nfl;
end;

function GetMsgId(const Value: string; out Rest: string): TTkMsgID;
var
  MsgId: TTkMsgID;
  V, R: string;
  Token: TToken;
begin
  MsgId := TTkMsgID.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    MsgId.Append(GetCfws(V, R));
    V := R;
  end;
  if (V = '') or (V[1] <> '<') then
    raise HPE('expected msg-id but found ''' + V + '''');
  MsgId.Append(VT('<', 'msg-id-start'));
  V := Copy(V, 2, MaxInt);
  try
    Token := GetDotAtomText(V, R);
    V := R;
  except
    { the old rules also allow quotes }
    on EHeaderParseError do
    begin
      try
        Token := GetObsLocalPart(V, R);
        V := R;
        MsgId.Defects.Add(EObsoleteHeaderDefect.Create(
          'obsolete id-left in msg-id'));
      except
        on EHeaderParseError do
          raise HPE('expected dot-atom-text or obs-id-left but found ''' + V +
            '''');
      end;
    end;
  end;
  MsgId.Append(Token);
  { some programs leave out the right side }
  if (V = '') or (V[1] <> '@') then
  begin
    MsgId.Defects.Add(EInvalidHeaderDefect.Create('msg-id with no id-right'));
    { the closing bracket is taken all the same }
    if StartsIn(V, ['>']) then
    begin
      MsgId.Append(VT('>', 'msg-id-end'));
      V := Copy(V, 2, MaxInt);
    end;
    Rest := V;
    Exit(MsgId);
  end;
  MsgId.Append(VT('@', 'address-at-symbol'));
  V := Copy(V, 2, MaxInt);
  try
    Token := GetDotAtomText(V, R);
    V := R;
  except
    { the right side may stand in square brackets }
    on EHeaderParseError do
    begin
      try
        Token := GetNoFoldLiteral(V, R);
        V := R;
      except
        on EHeaderParseError do
        { or be a domain with blanks around the dots }
        begin
          try
            Token := GetDomain(V, R);
            V := R;
            MsgId.Defects.Add(EObsoleteHeaderDefect.Create(
              'obsolete id-right in msg-id'));
          except
            on EHeaderParseError do
              raise HPE('expected dot-atom-text, no-fold-literal or ' +
                'obs-id-right but found ''' + V + '''');
          end;
        end;
      end;
    end;
  end;
  MsgId.Append(Token);
  if StartsIn(V, ['>']) then
    V := Copy(V, 2, MaxInt)
  { go on as if the bracket were there }
  else
    MsgId.Defects.Add(EInvalidHeaderDefect.Create(
      'missing trailing ''>'' on msg-id'));
  MsgId.Append(VT('>', 'msg-id-end'));
  if StartsIn(V, CFWS_LEADER) then
  begin
    MsgId.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := MsgId;
end;

function ParseMessageId(const Value: string): TTkMessageID;
var
  Token: TTokenList;
  R: string;
  Msg: string;
begin
  Result := TTkMessageID.Create;
  Msg := '';
  try
    Token := GetMsgId(Value, R);
    Result.Append(Token);
  { keep the text for the defect, as the error is gone below }
  except
    on E: EHeaderParseError do
      Msg := ExcRepr(E);
  end;
  { an id that is wrong is kept as plain text }
  if Msg <> '' then
  begin
    Token := GetUnstructured(Value);
    Result := TTkInvalidMessageID.Create;
    Result.Extend(Token);
    Result.Defects.Add(EInvalidHeaderDefect.Create('Invalid msg-id: ' + Msg));
  end
  { a right id, but with more behind it }
  else if R <> '' then
    Result.Defects.Add(EInvalidHeaderDefect.Create('Unexpected ' +
      PythonReprStr(R)));
end;

function ParseMimeVersion(const Value: string): TTkMIMEVersion;
var
  Mv: TTkMIMEVersion;
  V, R, Digits: string;
begin
  Mv := TTkMIMEVersion.Create;
  Result := Mv;
  V := Value;
  { a header without a value }
  if V = '' then
  begin
    Mv.Defects.Add(EHeaderMissingRequiredValue.Create(
      'Missing MIME version number (eg: 1.0)'));
    Exit;
  end;
  if V[1] in CFWS_LEADER then
  begin
    Mv.Append(GetCfws(V, R));
    V := R;
    if V = '' then
      Mv.Defects.Add(EHeaderMissingRequiredValue.Create(
        'Expected MIME version number but found only CFWS'));
  end;
  Digits := '';
  { all up to the dot, a blank or a comment }
  while (V <> '') and (V[1] <> '.') and not (V[1] in CFWS_LEADER) do
  begin
    Digits := Digits + CpFirst(V);
    V := CpRest(V);
  end;
  if not PyStr.IsDigit(Digits) then
  begin
    Mv.Defects.Add(EInvalidHeaderDefect.Create('Expected MIME major version ' +
      'number but found ' + PythonReprStr(Digits)));
    Mv.Append(VT(Digits, 'xtext'));
  end
  else
  begin
    Mv.Major.Has := True;
    Mv.MajorText := IntOfDigits(Digits, Mv.Major.V);
    Mv.Append(VT(Digits, 'digits'));
  end;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Mv.Append(GetCfws(V, R));
    V := R;
  end;
  { no dot, so the second number is missing }
  if (V = '') or (V[1] <> '.') then
  begin
    if Mv.Major.Has then
      Mv.Defects.Add(EInvalidHeaderDefect.Create(
        'Incomplete MIME version; found only major number'));
    { keep the text, so that nothing is lost }
    if V <> '' then
      Mv.Append(VT(V, 'xtext'));
    Exit;
  end;
  Mv.Append(VT('.', 'version-separator'));
  V := Copy(V, 2, MaxInt);
  if StartsIn(V, CFWS_LEADER) then
  begin
    Mv.Append(GetCfws(V, R));
    V := R;
  end;
  { the text ends after the dot }
  if V = '' then
  begin
    if Mv.Major.Has then
      Mv.Defects.Add(EInvalidHeaderDefect.Create(
        'Incomplete MIME version; found only major number'));
    Exit;
  end;
  Digits := '';
  while (V <> '') and not (V[1] in CFWS_LEADER) do
  begin
    Digits := Digits + CpFirst(V);
    V := CpRest(V);
  end;
  if not PyStr.IsDigit(Digits) then
  begin
    Mv.Defects.Add(EInvalidHeaderDefect.Create('Expected MIME minor version ' +
      'number but found ' + PythonReprStr(Digits)));
    Mv.Append(VT(Digits, 'xtext'));
  end
  else
  begin
    Mv.Minor.Has := True;
    Mv.MinorText := IntOfDigits(Digits, Mv.Minor.V);
    Mv.Append(VT(Digits, 'digits'));
  end;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Mv.Append(GetCfws(V, R));
    V := R;
  end;
  { both numbers are there, but more follows }
  if V <> '' then
  begin
    Mv.Defects.Add(EInvalidHeaderDefect.Create(
      'Excess non-CFWS text after MIME version'));
    Mv.Append(VT(V, 'xtext'));
  end;
end;

function GetInvalidParameter(const Value: string;
  out Rest: string): TTkInvalidParameter;
var
  V, R: string;
begin
  Result := TTkInvalidParameter.Create;
  V := Value;
  while (V <> '') and (V[1] <> ';') do
  begin
    { signs that cannot begin a word }
    if V[1] in PHRASE_ENDS then
    begin
      Result.Append(VT(V[1], 'misplaced-special'));
      V := Copy(V, 2, MaxInt);
    end
    else
    begin
      Result.Append(GetPhrase(V, R));
      V := R;
    end;
  end;
  Rest := V;
end;

function GetTtext(const Value: string; out Rest: string): TToken;
var
  N: Integer;
begin
  N := NonEndMatch(Value, TOKEN_ENDS);
  if N = 0 then
    raise HPE('expected ttext but found ''' + Value + '''');
  Rest := Copy(Value, N + 1, MaxInt);
  Result := VT(Copy(Value, 1, N), 'ttext');
  { notes signs that cannot be printed }
  ValidateXtext(Result);
end;

function GetToken(const Value: string; out Rest: string): TTkToken;
var
  MToken: TTkToken;
  V, R: string;
begin
  MToken := TTkToken.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    MToken.Append(GetCfws(V, R));
    V := R;
  end;
  if StartsIn(V, TOKEN_ENDS) then
    raise HPE('expected token but found ''' + V + '''');
  MToken.Append(GetTtext(V, R));
  V := R;
  if StartsIn(V, CFWS_LEADER) then
  begin
    MToken.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := MToken;
end;

function GetAttrtext(const Value: string; out Rest: string): TToken;
var
  N: Integer;
begin
  N := NonEndMatch(Value, ATTRIBUTE_ENDS);
  if N = 0 then
    raise HPE('expected attrtext but found ' + PythonReprStr(Value));
  Rest := Copy(Value, N + 1, MaxInt);
  Result := VT(Copy(Value, 1, N), 'attrtext');
  ValidateXtext(Result);
end;

function GetAttribute(const Value: string; out Rest: string): TTkAttribute;
var
  Attribute: TTkAttribute;
  V, R: string;
begin
  Attribute := TTkAttribute.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Attribute.Append(GetCfws(V, R));
    V := R;
  end;
  if StartsIn(V, ATTRIBUTE_ENDS) then
    raise HPE('expected token but found ''' + V + '''');
  Attribute.Append(GetAttrtext(V, R));
  V := R;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Attribute.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Attribute;
end;

function GetExtendedAttrtext(const Value: string; out Rest: string): TToken;
var
  N: Integer;
begin
  N := NonEndMatch(Value, EXTENDED_ATTRIBUTE_ENDS);
  if N = 0 then
    raise HPE('expected extended attrtext but found ' +
      PythonReprStr(Value));
  Rest := Copy(Value, N + 1, MaxInt);
  Result := VT(Copy(Value, 1, N), 'extended-attrtext');
  ValidateXtext(Result);
end;

function GetExtendedAttribute(const Value: string;
  out Rest: string): TTkAttribute;
var
  Attribute: TTkAttribute;
  V, R: string;
begin
  Attribute := TTkAttribute.Create;
  V := Value;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Attribute.Append(GetCfws(V, R));
    V := R;
  end;
  { like the usual form, but it may hold percent signs }
  if StartsIn(V, EXTENDED_ATTRIBUTE_ENDS) then
    raise HPE('expected token but found ''' + V + '''');
  Attribute.Append(GetExtendedAttrtext(V, R));
  V := R;
  if StartsIn(V, CFWS_LEADER) then
  begin
    Attribute.Append(GetCfws(V, R));
    V := R;
  end;
  Rest := V;
  Result := Attribute;
end;

function GetSection(const Value: string; out Rest: string): TTkSection;
var
  Section: TTkSection;
  V, Digits: string;
begin
  Section := TTkSection.Create;
  if (Value = '') or (Value[1] <> '*') then
    raise HPE('Expected section but found ' + Value);
  Section.Append(VT('*', 'section-marker'));
  V := Copy(Value, 2, MaxInt);
  if not PyStr.IsDigit(CpFirst(V)) then
    raise HPE('Expected section number but found ' + V);
  Digits := '';
  while PyStr.IsDigit(CpFirst(V)) do
  begin
    Digits := Digits + CpFirst(V);
    V := CpRest(V);
  end;
  { a single 0 is right }
  if (Digits[1] = '0') and (Digits <> '0') then
    Section.Defects.Add(EInvalidHeaderDefect.Create(
      'section number has an invalid leading 0'));
  Section.NumberText := IntOfDigits(Digits, Section.Number);
  Section.Append(VT(Digits, 'digits'));
  Rest := V;
  Result := Section;
end;

function GetValue(const Value: string; out Rest: string): TTkValue;
var
  V: TTkValue;
  Leader: TToken;
  S, R: string;
  Token: TTokenList;
begin
  V := TTkValue.Create;
  if Value = '' then
    raise HPE('Expected value but found end of string');
  Leader := nil;
  S := Value;
  { blanks before the value }
  if S[1] in CFWS_LEADER then
  begin
    Leader := GetCfws(S, R);
    S := R;
  end;
  if S = '' then
    raise HPE('Expected value but found only ' + Leader.Str);
  if S[1] = '"' then
    Token := GetQuotedString(S, R)
  { the text may hold encoded bytes }
  else
    Token := GetExtendedAttribute(S, R);
  S := R;
  { the blanks go into the value }
  if Leader <> nil then
    Token.Insert(0, Leader);
  V.Append(Token);
  Rest := S;
  Result := V;
end;

function GetParameter(const Value: string; out Rest: string): TTkParameter;
var
  Param: TTkParameter;
  V, R, Remainder, InnerValue, IRest: string;
  HasRemainder, SemiValid, Ok: Boolean;
  Token: TToken;
  QString: TTkQuotedString;
  AppendTo: TTokenList;
  I: Integer;
  T: TToken;
  VTok: TTkValue;
begin
  Param := TTkParameter.Create;
  Token := GetAttribute(Value, R);
  V := R;
  Param.Append(Token);
  { the name stands alone }
  if (V = '') or (V[1] = ';') then
  begin
    Param.Defects.Add(EInvalidHeaderDefect.Create('Parameter contains name (' +
      Token.Str + ') but no value'));
    Rest := V;
    Exit(Param);
  end;
  { a part of a long value, or an encoded one }
  if V[1] = '*' then
  begin
    try
      Token := GetSection(V, R);
      V := R;
      Param.Sectioned := True;
      Param.Append(Token);
    except
      { a star without a number means only that the value is encoded }
      on EHeaderParseError do
        ;
    end;
    if V = '' then
      raise HPE('Incomplete parameter');
    { the second star, behind the number }
    if V[1] = '*' then
    begin
      Param.Append(VT('*', 'extended-parameter-marker'));
      V := Copy(V, 2, MaxInt);
      Param.Extended := True;
    end;
  end;
  if V = '' then
    raise EPyIndexError.Create('string index out of range');
  if V[1] <> '=' then
    raise HPE('Parameter not followed by ''=''');
  Param.Append(VT('=', 'parameter-separator'));
  V := Copy(V, 2, MaxInt);
  if StartsIn(V, CFWS_LEADER) then
  begin
    Param.Append(GetCfws(V, R));
    V := R;
  end;
  HasRemainder := False;
  Remainder := '';
  { where the parts of the value go }
  AppendTo := Param;
  { not allowed, but some programs put quotes around it }
  if Param.Extended and StartsIn(V, ['"']) then
  begin
    QString := GetQuotedString(V, Remainder);
    HasRemainder := True;
    { the text without its quotes }
    InnerValue := OptStrText(QString.StrippedValue);
    SemiValid := False;
    { the first part should have the form charset'lang'text }
    if Param.SectionNumber = 0 then
    begin
      { the character set may be empty }
      if StartsIn(InnerValue, ['''']) then
        SemiValid := True
      else
      begin
        { what follows the name of the character set }
        GetAttrtext(InnerValue, IRest);
        if StartsIn(IRest, ['''']) then
          SemiValid := True;
      end;
    end
    { later parts hold only text and encoded bytes }
    else
    begin
      Ok := True;
      try
        GetExtendedAttrtext(InnerValue, IRest);
      except
        Ok := False;
      end;
      if Ok and (IRest = '') then
        SemiValid := True;
    end;
    { it looks right, so read what is within the quotes }
    if SemiValid then
    begin
      Param.Defects.Add(EInvalidHeaderDefect.Create(
        'Quoted string value for extended parameter is invalid'));
      Param.Append(QString);
      for I := 0 to QString.Count - 1 do
      begin
        T := QString[I];
        { empty the quotes and fill them with the parts read below }
        if T.TokenType = 'bare-quoted-string' then
        begin
          TTokenList(T).Clear;
          AppendTo := TTokenList(T);
          Break;
        end;
      end;
      V := InnerValue;
    end
    { the quotes hold plain text, so read it as such }
    else
    begin
      HasRemainder := False;
      Remainder := '';
      Param.Defects.Add(EInvalidHeaderDefect.Create('Parameter marked as ' +
        'extended but appears to have a quoted string value that is ' +
        'non-encoded'));
    end;
  end;
  { an empty character set }
  if StartsIn(V, ['''']) then
    Token := nil
  else
  begin
    Token := GetValue(V, R);
    V := R;
  end;
  { only the first part of an encoded value has a character set }
  if (not Param.Extended) or (Param.SectionNumber > 0) then
  begin
    { the usual case ends here }
    if (V = '') or (V[1] <> '''') then
    begin
      AppendTo.Append(Token);
      if HasRemainder then
      begin
        { all within the quotes should have been read }
        if V <> '' then
          raise EPyAssertionError.Create(V);
        V := Remainder;
      end;
      Rest := V;
      Exit(Param);
    end;
    { looks encoded, though the name has no star }
    Param.Defects.Add(EInvalidHeaderDefect.Create('Apparent ' +
      'initial-extended-value but attribute was not marked as extended or ' +
      'was not initial section'));
  end;
  { there is no sign after the text, so it was the value itself }
  if V = '' then
  begin
    Param.Defects.Add(EInvalidHeaderDefect.Create(
      'Missing required charset/lang delimiters'));
    AppendTo.Append(Token);
    if not HasRemainder then
    begin
      Rest := V;
      Exit(Param);
    end;
  end
  else
  begin
    { what was read as value is the character set }
    if Token <> nil then
    begin
      { look for the token with the text, or take the last one }
      T := nil;
      for I := 0 to TTokenList(Token).Count - 1 do
      begin
        T := TTokenList(Token)[I];
        if T.TokenType = 'extended-attrtext' then
          Break;
      end;
      AppendTo.Append(T);
      Param.Charset := T.Value;
    end;
    { the language stands between two single quotes }
    if V[1] <> '''' then
      raise HPE('Expected RFC2231 char/lang encoding delimiter, but found ' +
        PythonReprStr(V));
    AppendTo.Append(VT('''', 'RFC2231-delimiter'));
    V := Copy(V, 2, MaxInt);
    { it is mostly empty }
    if (V <> '') and (V[1] <> '''') then
    begin
      Token := GetAttrtext(V, R);
      V := R;
      AppendTo.Append(Token);
      Param.Lang := OS(Token.Value);
      if (V = '') or (V[1] <> '''') then
        raise HPE('Expected RFC2231 char/lang encoding delimiter, but found ' +
          V);
    end;
    AppendTo.Append(VT('''', 'RFC2231-delimiter'));
    V := Copy(V, 2, MaxInt);
  end;
  { read the rest of what stood within the quotes }
  if HasRemainder then
  begin
    VTok := TTkValue.Create;
    while V <> '' do
    begin
      if V[1] in WSP then
      begin
        Token := GetFws(V, R);
        V := R;
      end
      else if V[1] = '"' then
      begin
        Token := VT('"', 'DQUOTE');
        V := Copy(V, 2, MaxInt);
      end
      else
      begin
        Token := GetQcontent(V, R);
        V := R;
      end;
      VTok.Append(Token);
    end;
    Token := VTok;
  end
  else
  begin
    Token := GetValue(V, R);
    V := R;
  end;
  AppendTo.Append(Token);
  if HasRemainder then
  begin
    { all within the quotes should have been read }
    if V <> '' then
      raise EPyAssertionError.Create(V);
    { go on behind the closing quote }
    V := Remainder;
  end;
  Rest := V;
  Result := Param;
end;

function ParseMimeParameters(const Value: string): TTkMimeParameters;
var
  Mp: TTkMimeParameters;
  V, R: string;
  Token: TTokenList;
  Leader: TToken;
  Param: TTokenList;
  Done: Boolean;
begin
  Mp := TTkMimeParameters.Create;
  V := Value;
  while V <> '' do
  begin
    { this flag stands for the except part in Python }
    Done := False;
    try
      Token := GetParameter(V, R);
      V := R;
      Mp.Append(Token);
      Done := True;
    except
      { looked at below, outside of the handler }
      on EHeaderParseError do
        ;
    end;
    if not Done then
    begin
      Leader := nil;
      if V[1] in CFWS_LEADER then
      begin
        Leader := GetCfws(V, R);
        V := R;
      end;
      { only blanks up to the end }
      if V = '' then
      begin
        Mp.Append(Leader);
        Exit(Mp);
      end;
      { two semicolons in a row }
      if V[1] = ';' then
      begin
        if Leader <> nil then
          Mp.Append(Leader);
        Mp.Defects.Add(EInvalidHeaderDefect.Create(
          'parameter entry with no content'));
      end
      { something is there, but it is no parameter }
      else
      begin
        Token := GetInvalidParameter(V, R);
        V := R;
        if (Leader <> nil) and (TTokenList(Leader).Count > 0) then
          Token.Insert(0, Leader);
        Mp.Append(Token);
        Mp.Defects.Add(EInvalidHeaderDefect.Create('invalid parameter ' +
          Token.Repr));
      end;
    end;
    { there is more text behind the parameter, which makes it wrong }
    if (V <> '') and (V[1] <> ';') then
    begin
      Param := TTokenList(Mp[-1]);
      Param.SetTokenType('invalid-parameter');
      Token := GetInvalidParameter(V, R);
      V := R;
      Param.Extend(Token);
      Mp.Defects.Add(EInvalidHeaderDefect.Create(
        'parameter with invalid trailing text ' + Token.Repr));
    end;
    if V <> '' then
    begin
      Mp.Append(VT(';', 'parameter-separator'));
      V := Copy(V, 2, MaxInt);
    end;
  end;
  Result := Mp;
end;

procedure FindMimeParameters(TokenList: TTokenList; const Value: string);
var
  V, R: string;
begin
  V := Value;
  { skip the text up to the parameters, but keep it as tokens }
  while (V <> '') and (V[1] <> ';') do
  begin
    if V[1] in PHRASE_ENDS then
    begin
      TokenList.Append(VT(V[1], 'misplaced-special'));
      V := Copy(V, 2, MaxInt);
    end
    else
    begin
      TokenList.Append(GetPhrase(V, R));
      V := R;
    end;
  end;
  { there are none }
  if V = '' then
    Exit;
  TokenList.Append(VT(';', 'parameter-separator'));
  TokenList.Append(ParseMimeParameters(Copy(V, 2, MaxInt)));
end;

function ParseContentTypeHeader(const Value: string): TTkContentType;
var
  CType: TTkContentType;
  Token: TTokenList;
  V, R: string;
begin
  CType := TTkContentType.Create;
  Result := CType;
  if Value = '' then
  begin
    CType.Defects.Add(EHeaderMissingRequiredValue.Create(
      'Missing content type specification'));
    Exit;
  end;
  V := Value;
  try
    Token := GetToken(V, R);
    V := R;
  except
    { the parameters may still be of use }
    on EHeaderParseError do
    begin
      CType.Defects.Add(EInvalidHeaderDefect.Create('Expected content ' +
        'maintype but found ' + PythonReprStr(V)));
      FindMimeParameters(CType, V);
      Exit;
    end;
  end;
  CType.Append(Token);
  { the main type stands alone, so it is no type at all }
  if (V = '') or (V[1] <> '/') then
  begin
    CType.Defects.Add(EInvalidHeaderDefect.Create('Invalid content type'));
    if V <> '' then
      FindMimeParameters(CType, V);
    Exit;
  end;
  CType.Maintype := PyLower(PyStrip(Token.Value));
  CType.Append(VT('/', 'content-type-separator'));
  V := Copy(V, 2, MaxInt);
  try
    Token := GetToken(V, R);
    V := R;
  except
    on EHeaderParseError do
    begin
      CType.Defects.Add(EInvalidHeaderDefect.Create('Expected content ' +
        'subtype but found ' + PythonReprStr(V)));
      FindMimeParameters(CType, V);
      Exit;
    end;
  end;
  CType.Append(Token);
  CType.Subtype := PyLower(PyStrip(Token.Value));
  if V = '' then
    Exit;
  { more text behind the type, so the RFC says plain text }
  if V[1] <> ';' then
  begin
    CType.Defects.Add(EInvalidHeaderDefect.Create('Only parameters are ' +
      'valid after content type, but found ' + PythonReprStr(V)));
    CType.Maintype := 'text';
    CType.Subtype := 'plain';
    FindMimeParameters(CType, V);
    Exit;
  end;
  CType.Append(VT(';', 'parameter-separator'));
  CType.Append(ParseMimeParameters(Copy(V, 2, MaxInt)));
end;

function ParseContentDispositionHeader(const Value: string):
  TTkContentDisposition;
var
  Disp: TTkContentDisposition;
  Token: TTokenList;
  V, R: string;
begin
  Disp := TTkContentDisposition.Create;
  Result := Disp;
  if Value = '' then
  begin
    Disp.Defects.Add(EHeaderMissingRequiredValue.Create(
      'Missing content disposition'));
    Exit;
  end;
  V := Value;
  try
    Token := GetToken(V, R);
    V := R;
  except
    on EHeaderParseError do
    begin
      Disp.Defects.Add(EInvalidHeaderDefect.Create('Expected content ' +
        'disposition but found ' + PythonReprStr(V)));
      FindMimeParameters(Disp, V);
      Exit;
    end;
  end;
  Disp.Append(Token);
  Disp.ContentDisposition := OS(PyLower(PyStrip(Token.Value)));
  if V = '' then
    Exit;
  { more text behind the word }
  if V[1] <> ';' then
  begin
    Disp.Defects.Add(EInvalidHeaderDefect.Create('Only parameters are ' +
      'valid after content disposition, but found ' + PythonReprStr(V)));
    FindMimeParameters(Disp, V);
    Exit;
  end;
  Disp.Append(VT(';', 'parameter-separator'));
  Disp.Append(ParseMimeParameters(Copy(V, 2, MaxInt)));
end;

function ParseContentTransferEncodingHeader(const Value: string):
  TTkContentTransferEncoding;
var
  Cte: TTkContentTransferEncoding;
  Token: TTokenList;
  V, R: string;
  Ok: Boolean;
begin
  Cte := TTkContentTransferEncoding.Create;
  Result := Cte;
  if Value = '' then
  begin
    Cte.Defects.Add(EHeaderMissingRequiredValue.Create(
      'Missing content transfer encoding'));
    Exit;
  end;
  V := Value;
  Ok := True;
  try
    Token := GetToken(V, R);
    V := R;
  except
    { go on below, as the text has to be kept }
    on EHeaderParseError do
    begin
      Ok := False;
      Cte.Defects.Add(EInvalidHeaderDefect.Create('Expected content ' +
        'transfer encoding but found ' + PythonReprStr(V)));
    end;
  end;
  if Ok then
  begin
    Cte.Append(Token);
    Cte.Cte := PyLower(PyStrip(Token.Value));
  end;
  if V = '' then
    Exit;
  { one defect for each word, as in Python }
  while V <> '' do
  begin
    Cte.Defects.Add(EInvalidHeaderDefect.Create(
      'Extra text after content transfer encoding'));
    if V[1] in PHRASE_ENDS then
    begin
      Cte.Append(VT(V[1], 'misplaced-special'));
      V := Copy(V, 2, MaxInt);
    end
    else
    begin
      Cte.Append(GetPhrase(V, R));
      V := R;
    end;
  end;
end;

{ ---- folding }

function StealTrailingWSPIfExists(var Lines: TStringArray): string;
var
  L: string;
begin
  Result := '';
  if Length(Lines) > 0 then
  begin
    L := Lines[High(Lines)];
    { the last character of the last line }
    if (L <> '') and (L[Length(L)] in WSP) then
    begin
      Result := L[Length(L)];
      Lines[High(Lines)] := Copy(L, 1, Length(L) - 1);
    end;
  end;
end;

function FoldAsEw(const AToEncode: string; var Lines: TStringArray;
  MaxLen: Int64; LastEw: Integer; HasLastEw: Boolean;
  EwCombineAllowed: Boolean; const Charset: string;
  const ALeadingWhitespace: string; out NewHasLastEw: Boolean): Integer;
var
  ToEncode, LeadingWsp, TrailingWsp, EncodeAs, ToEncodeWord,
    EncodedWord, LeadingWhitespace: string;
  NewLastEw, ChromeLen: Integer;
  RemainingSpace, TextSpace, Excess: Int64;
  Pool: TTokenPool;
begin
  ToEncode := AToEncode;
  LeadingWhitespace := ALeadingWhitespace;
  { the line ends with an encoded word, so make one of the two }
  if HasLastEw and EwCombineAllowed then
  begin
    { the tokens are needed for a moment only }
    Pool := TTokenPool.Create;
    Pool.Enter;
    try
      { decode the old word, and add the new text to it }
      ToEncode := GetUnstructured(CpSlice(Lines[High(Lines)], LastEw) +
        ToEncode).Str;
    finally
      Pool.Free;
    end;
    Lines[High(Lines)] := CpSlice(Lines[High(Lines)], 0, LastEw);
  end
  { a blank in front is not encoded }
  else if StartsIn(ToEncode, WSP) then
  begin
    LeadingWsp := ToEncode[1];
    ToEncode := Copy(ToEncode, 2, MaxInt);
    { no room even for the blank, so begin a new line }
    if CpLen(Lines[High(Lines)]) = MaxLen then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := '';
      { move the blank along, or the line would end with it }
      Lines[High(Lines)] := StealTrailingWSPIfExists(Lines);
    end;
    Lines[High(Lines)] := Lines[High(Lines)] + LeadingWsp;
  end;
  TrailingWsp := '';
  { a blank at the end is not encoded either }
  if C0(CpLast(ToEncode)) in WSP then
  begin
    TrailingWsp := CpLast(ToEncode);
    ToEncode := CpAllButLast(ToEncode);
  end;
  { here a later call may go on with the word }
  if HasLastEw then
    NewLastEw := LastEw
  else
    NewLastEw := CpLen(Lines[High(Lines)]);
  { there is no need to encode plain ASCII }
  if Charset = 'us-ascii' then
    EncodeAs := 'utf-8'
  else
    EncodeAs := Charset;
  { all signs of the word that are not text }
  ChromeLen := Length(EncodeAs) + 7;
  { it would never fit, so the loop would not end }
  if ChromeLen + 1 >= MaxLen then
    raise HPE('max_line_length is too small to fit an encoded word');
  while ToEncode <> '' do
  begin
    RemainingSpace := MaxLen - CpLen(Lines[High(Lines)]);
    TextSpace := RemainingSpace - ChromeLen - CpLen(LeadingWhitespace);
    { no room for text, so begin a new line }
    if TextSpace <= 0 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := ' ';
      Continue;
    end;
    { blanks between two encoded words are not shown, so encode them }
    if (Length(Lines) > 1) and (CpLen(Lines[High(Lines)]) = 1) and
      (LeadingWhitespace <> '') then
    begin
      EncodedWord := EwEncode(LeadingWhitespace, EncodeAs);
      Lines[High(Lines)] := Lines[High(Lines)] + EncodedWord;
      LeadingWhitespace := '';
    end;
    { the most that may fit, as encoded text is never shorter }
    ToEncodeWord := CpSlice(ToEncode, 0, TextSpace);
    EncodedWord := EwEncode(ToEncodeWord, EncodeAs);
    Excess := CpLen(EncodedWord) - RemainingSpace;
    { cut single characters off until it fits }
    while Excess > 0 do
    begin
      ToEncodeWord := CpAllButLast(ToEncodeWord);
      EncodedWord := EwEncode(ToEncodeWord, EncodeAs);
      Excess := CpLen(EncodedWord) - RemainingSpace;
    end;
    Lines[High(Lines)] := Lines[High(Lines)] + EncodedWord;
    ToEncode := CpSlice(ToEncode, CpLen(ToEncodeWord));
    LeadingWhitespace := '';
    { the rest needs a word of its own on the next line }
    if ToEncode <> '' then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := ' ';
      NewLastEw := CpLen(Lines[High(Lines)]);
    end;
  end;
  Lines[High(Lines)] := Lines[High(Lines)] + TrailingWsp;
  { the caller has to know if it may add to this word }
  NewHasLastEw := EwCombineAllowed;
  if EwCombineAllowed then
    Result := NewLastEw
  else
    Result := 0;
end;

procedure FoldMimeParameters(Part: TTkMimeParameters;
  var Lines: TStringArray; AMaxLen: Int64; const Encoding: string);
var
  P: TMimeParams;
  I, Section: Integer;
  Name, Value, Charset, ErrorHandler, EncodedValue, TStr, ExtraChrome,
    Partial: string;
  EncodingRequired: Boolean;
  MaxLen, ChromeLen, SplitPoint, MaxChars: Int64;
begin
  MaxLen := AMaxLen;
  P := Part.Params;
  for I := 0 to High(P) do
  begin
    Name := P[I].Name;
    Value := P[I].Value;
    { parts are separated by semicolons }
    if not EndsWith(PyRStrip(Lines[High(Lines)]), ';') then
      Lines[High(Lines)] := Lines[High(Lines)] + ';';
    Charset := Encoding;
    ErrorHandler := 'strict';
    if CanEncode(Value, Encoding) then
      EncodingRequired := False
    else
    begin
      EncodingRequired := True;
      { bytes of an unknown character set are kept as they are }
      if HasSurrogates(Value) then
      begin
        Charset := 'unknown-8bit';
        ErrorHandler := 'surrogateescape';
      end
      else
        Charset := 'utf-8';
    end;
    { the name gets a star, and the value begins with the character set }
    if EncodingRequired then
    begin
      EncodedValue := UrlQuoteErr(Value, ErrorHandler);
      TStr := Name + '*=' + Charset + '''''' + EncodedValue;
    end
    else
      TStr := Name + '=' + QuoteString(Value);
    { one blank, the text and a semicolon }
    if CpLen(Lines[High(Lines)]) + CpLen(TStr) + 1 < MaxLen then
    begin
      Lines[High(Lines)] := Lines[High(Lines)] + ' ' + TStr;
      Continue;
    end
    { it fits on a line of its own }
    else if CpLen(TStr) + 2 <= MaxLen then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := ' ' + TStr;
      Continue;
    end;
    { too long, so cut it into numbered parts }
    Section := 0;
    { only the first part names the character set }
    ExtraChrome := Charset + '''''';
    while Value <> '' do
    begin
      { the stars and the equals sign }
      ChromeLen := CpLen(Name) + Length(IntToStr(Section)) + 3 +
        CpLen(ExtraChrome);
      { there would be no room for text, so take the usual length }
      if MaxLen <= ChromeLen + 3 then
        MaxLen := 78;
      { a blank in front and a semicolon at the end }
      MaxChars := MaxLen - ChromeLen - 2;
      SplitPoint := MaxChars;
      while True do
      begin
        { encoded text is longer, so try with less and less }
        Partial := CpSlice(Value, 0, SplitPoint);
        EncodedValue := UrlQuoteErr(Partial, ErrorHandler);
        if Length(EncodedValue) <= MaxChars then
          Break;
        Dec(SplitPoint);
      end;
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := ' ' + Name + '*' + IntToStr(Section) + '*=' +
        ExtraChrome + EncodedValue;
      ExtraChrome := '';
      Inc(Section);
      Value := CpSlice(Value, SplitPoint);
      { more parts will follow }
      if Value <> '' then
        Lines[High(Lines)] := Lines[High(Lines)] + ';';
    end;
  end;
end;

function RefoldParseTree(ParseTree: TTokenList; Policy: TPolicy): string;
var
  MaxLen: Int64;
  Encoding, LeadingWhitespace, LastCharset, Charset, TStr, EncodedPart,
    NewLine, Ws: string;
  Lines: TStringArray;
  LastEw: Integer;
  HasLastEw, WantEncoding, Undecodable: Boolean;
  WrapAsEwBlocked: Integer;
  EndEwNotAllowed: TTerminal;
  Parts, NewParts: TTokenArray;
  Part: TToken;
  D: TExceptionArray;
  I, K: Integer;
  Pool: TTokenPool;

  procedure PartsPrepend(const A: TTokenArray);
  var
    Old: TTokenArray;
    J: Integer;
  { make room at the front }
  begin
    Old := Parts;
    Parts := nil;
    SetLength(Parts, Length(A) + Length(Old));
    for J := 0 to High(A) do
      Parts[J] := A[J];
    for J := 0 to High(Old) do
      Parts[Length(A) + J] := Old[J];
  end;

  function ListItems(L: TToken): TTokenArray;
  var
    J: Integer;
  begin
    Result := nil;
    SetLength(Result, TTokenList(L).Count);
    for J := 0 to TTokenList(L).Count - 1 do
      Result[J] := TTokenList(L)[J];
  end;

  procedure AddLine(const S: string);
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := S;
  end;

begin
  { no limit, or 0, means that lines may have any length }
  if Policy.MaxLineLength.Has and (Policy.MaxLineLength.V <> 0) then
    MaxLen := Policy.MaxLineLength.V
  else
    MaxLen := High(Int64);
  if Policy.GetUtf8 then
    Encoding := 'utf-8'
  else
    Encoding := 'us-ascii';
  Lines := nil;
  { the text goes to the last line, so there must be one }
  AddLine('');
  LeadingWhitespace := '';
  LastEw := 0;
  HasLastEw := False;
  LastCharset := '';
  WrapAsEwBlocked := 0;
  WantEncoding := False;
  { all tokens made here go away at the end }
  Pool := TTokenPool.Create;
  Pool.Enter;
  try
    { a mark, put behind tokens that may not be encoded as a whole }
    EndEwNotAllowed := TTerminal.CreateText('', 'wrap_as_ew_blocked');
    Parts := ListItems(ParseTree);
    { a list of things to do: a token is written, or its parts take its place
      }
    while Length(Parts) > 0 do
    begin
      Part := TToken(Parts[0]);
      Parts := Copy(Parts, 1, MaxInt);
      { all parts of such a token are done }
      if Part = EndEwNotAllowed then
      begin
        Dec(WrapAsEwBlocked);
        Continue;
      end;
      TStr := Part.Str;
      if not WantEncoding then
      begin
        { in plain text more signs have to be encoded }
        if (Part.TokenType = 'ptext') or (Part.TokenType = 'vtext') then
          WantEncoding := AnyIn(TStr, SPECIALSNL)
        else
          WantEncoding := AnyIn(TStr, NLSET);
      end;
      { characters that the output cannot hold }
      if CanEncode(TStr, Encoding) then
        Charset := Encoding
      else
      begin
        D := Part.AllDefects;
        Undecodable := False;
        { bytes without a character set need a name of their own }
        for I := 0 to High(D) do
          if D[I] is EUndecodableBytesDefect then
            Undecodable := True;
        if Undecodable then
          Charset := 'unknown-8bit'
        else
          Charset := 'utf-8';
        WantEncoding := True;
      end;
      { parameters have their own rules }
      if Part.TokenType = 'mime-parameters' then
      begin
        FoldMimeParameters(TTkMimeParameters(Part), Lines, MaxLen, Encoding);
        Continue;
      end;
      if WantEncoding and (WrapAsEwBlocked = 0) then
      begin
        { the token itself must not be encoded, but perhaps its parts }
        if not Part.AsEwAllowed then
        begin
          WantEncoding := False;
          HasLastEw := False;
          if Part.SyntacticBreak then
          begin
            if not Part.IsList then
              raise NoAttribute(Part.PyClassName, 'fold');
            { try to put it on a line of its own }
            EncodedPart := TTokenList(Part).Fold(Policy);
            { without the end of the line }
            EncodedPart := CpSlice(EncodedPart, 0,
              CpLen(EncodedPart) - CpLen(Policy.Linesep));
            { it fits on one line }
            if Pos(Policy.Linesep, EncodedPart) = 0 then
            begin
              if CpLen(EncodedPart) > MaxLen - CpLen(Lines[High(Lines)]) then
              begin
                NewLine := StealTrailingWSPIfExists(Lines);
                AddLine(NewLine);
              end;
              Lines[High(Lines)] := Lines[High(Lines)] + EncodedPart;
              Continue;
            end;
          end;
        end;
        { look at the parts instead }
        if not Part.HasEncode then
        begin
          PartsPrepend(ListItems(Part));
          WantEncoding := False;
          Continue;
        end
        else if Part.AsEwAllowed then
        begin
          { words with different character sets cannot be put together }
          if HasLastEw and (Charset <> LastCharset) and
            ((LastCharset = 'unknown-8bit') or ((LastCharset = 'utf-8') and
            (Charset <> 'us-ascii'))) then
            HasLastEw := False;
          LastEw := FoldAsEw(TStr, Lines, MaxLen, LastEw, HasLastEw,
            Part.EwCombineAllowed, Charset, LeadingWhitespace, HasLastEw);
          LeadingWhitespace := '';
          LastCharset := Charset;
          WantEncoding := False;
          Continue;
        end
        else
        { write it as it is, in the lines below }
        begin
          HasLastEw := False;
          WantEncoding := False;
        end;
      end;
      { it fits on the current line }
      if CpLen(TStr) <= MaxLen - CpLen(Lines[High(Lines)]) then
      begin
        Lines[High(Lines)] := Lines[High(Lines)] + TStr;
        Continue;
      end;
      LeadingWhitespace := '';
      { it fits on the next line, and a line may end here }
      if Part.SyntacticBreak and (CpLen(TStr) + 1 <= MaxLen) then
      begin
        NewLine := StealTrailingWSPIfExists(Lines);
        { the new line has to begin with a blank }
        if (NewLine <> '') or Part.StartswithFws then
        begin
          AddLine(NewLine + TStr);
          { remember the blanks, an encoded word may need them }
          Ws := '';
          for K := 1 to Length(Lines[High(Lines)]) do
          begin
            if not (Lines[High(Lines)][K] in WSP) then
              Break;
            Ws := Ws + Lines[High(Lines)][K];
          end;
          LeadingWhitespace := Ws;
          HasLastEw := False;
          Continue;
        end;
      end;
      { too long for a line, so look at the parts }
      if not Part.HasEncode then
      begin
        NewParts := ListItems(Part);
        { the quotes and backslashes are no tokens, so put them back }
        if Part.TokenType = 'bare-quoted-string' then
        begin
          for K := 0 to High(NewParts) do
            NewParts[K] := VT(MakeQuotedPairs(TToken(NewParts[K]).Str),
              'ptext');
          NewParts := Concat([TObject(VT('"', 'ptext'))], NewParts,
            [TObject(VT('"', 'ptext'))]);
        end;
        { the same for the brackets of a comment }
        if Part.TokenType = 'comment' then
        begin
          for K := 0 to High(NewParts) do
            if TToken(NewParts[K]).TokenType = 'ptext' then
              NewParts[K] := VT(MakeParenthesisPairs(TToken(NewParts[K]).Str),
                'ptext');
          NewParts := Concat([TObject(VT('(', 'ptext'))], NewParts,
            [TObject(VT(')', 'ptext'))]);
        end;
        { none of the parts may be encoded, up to this mark }
        if not Part.AsEwAllowed then
        begin
          Inc(WrapAsEwBlocked);
          SetLength(NewParts, Length(NewParts) + 1);
          NewParts[High(NewParts)] := EndEwNotAllowed;
        end;
        PartsPrepend(NewParts);
        Continue;
      end;
      { a single word that is too long: encode it, so that it can be cut }
      if Part.AsEwAllowed and (WrapAsEwBlocked = 0) then
      begin
        PartsPrepend([Part]);
        WantEncoding := True;
        Continue;
      end;
      { there is no way to cut it, so the line becomes too long }
      NewLine := StealTrailingWSPIfExists(Lines);
      if (NewLine <> '') or Part.StartswithFws then
        AddLine(NewLine + TStr)
      else
        Lines[High(Lines)] := Lines[High(Lines)] + TStr;
    end;
  finally
    Pool.Free;
  end;
  Result := JoinStr(Policy.Linesep, Lines) + Policy.Linesep;
end;



{ ==== headerregistry.py ==== }

function FVIsStrLike(const V: TFieldValue): Boolean;
begin
  Result := FVIsStr(V) or ((V.V <> nil) and V.V.Obj.IsStr);
end;

{ ---- Address }

constructor TAddress.Create(const ADisplayName: string;
  const AUsername: string; const ADomain: string);
begin
  Create(ADisplayName, AUsername, ADomain, ONone);
end;

constructor TAddress.Create(const ADisplayName, AUsername, ADomain: string;
  const AAddrSpec: TOptStr);
var
  Inputs, Rest, User, Dom: string;
  Pool: TTokenPool;
  ASpec: TTkAddrSpec;
  D: TExceptionArray;
begin
  inherited Create;
  { look at all parts at once }
  Inputs := ADisplayName + AUsername + ADomain;
  if AAddrSpec.Has then
    Inputs := Inputs + AAddrSpec.S;
  { a line break would allow others to add headers }
  if (Pos(#13, Inputs) > 0) or (Pos(#10, Inputs) > 0) then
    raise EPyValueError.Create(
      'invalid arguments; address parts cannot contain CR or LF');
  User := AUsername;
  Dom := ADomain;
  if AAddrSpec.Has then
  { either the whole address or its two halves }
  begin
    if (AUsername <> '') or (ADomain <> '') then
      raise EPyTypeError.Create('addrspec specified when username and/or ' +
        'domain also specified');
    { the tokens are needed for a moment only }
    Pool := TTokenPool.Create;
    Pool.Enter;
    try
      ASpec := GetAddrSpec(AAddrSpec.S, Rest);
      if Rest <> '' then
        raise EPyValueError.Create('Invalid addr_spec; only ''' +
          ASpec.Str + ''' could be parsed from ''' + AAddrSpec.S + '''');
      D := ASpec.AllDefects;
      if Length(D) > 0 then
        { the defect goes away with the pool, so raise a copy }
        raise CopyDefect(D[0]);
      User := OptStrText(ASpec.LocalPart);
      Dom := OptStrText(ASpec.Domain);
    finally
      Pool.Free;
    end;
  end;
  FDisplayName := ADisplayName;
  FUsername := User;
  FDomain := Dom;
end;

function TAddress.Copy: TAddress;
begin
  Result := TAddress.Create(FDisplayName, FUsername, FDomain);
end;

function TAddress.PyTypeName: string;
begin
  Result := 'Address';
end;

function TAddress.AddrSpec: string;
var
  Lp: string;
begin
  Lp := FUsername;
  { such signs need quotes }
  if AnyIn(Lp, DOT_ATOM_ENDS) then
    Lp := QuoteString(Lp);
  if FDomain <> '' then
    Exit(Lp + '@' + FDomain);
  { the empty address }
  if Lp = '' then
    Exit('<>');
  Result := Lp;
end;

function TAddress.Repr: string;
begin
  Result := 'Address(display_name=' + PythonReprStr(FDisplayName) +
    ', username=' + PythonReprStr(FUsername) + ', domain=' +
    PythonReprStr(FDomain) + ')';
end;

function TAddress.Str: string;
var
  Disp, ASpec: string;
begin
  Disp := FDisplayName;
  if AnyIn(Disp, SPECIALS) then
    Disp := QuoteString(Disp);
  if Disp <> '' then
  begin
    { the brackets are written below }
    if AddrSpec = '<>' then
      ASpec := ''
    else
      ASpec := AddrSpec;
    Exit(Disp + ' <' + ASpec + '>');
  end;
  Result := AddrSpec;
end;

function TAddress.Equals(Obj: TObject): Boolean;
begin
  if not (Obj is TAddress) then
    Exit(False);
  Result := (FDisplayName = TAddress(Obj).FDisplayName) and
    (FUsername = TAddress(Obj).FUsername) and
    (FDomain = TAddress(Obj).FDomain);
end;

{ ---- Group }

constructor TGroup.Create(const ADisplayName: TOptStr;
  const AAddresses: array of TAddress);
var
  I: Integer;
begin
  inherited Create;
  FDisplayName := ADisplayName;
  { the group owns copies, so the caller keeps its objects }
  FAddresses := TObjectList.Create(True);
  for I := 0 to High(AAddresses) do
    FAddresses.Add(AAddresses[I].Copy);
end;

destructor TGroup.Destroy;
begin
  FAddresses.Free;
  inherited Destroy;
end;

function TGroup.Copy: TGroup;
begin
  Result := TGroup.Create(FDisplayName, Addresses);
end;

function TGroup.PyTypeName: string;
begin
  Result := 'Group';
end;

function TGroup.Addresses: TAddressArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FAddresses.Count);
  for I := 0 to FAddresses.Count - 1 do
    Result[I] := TAddress(FAddresses[I]);
end;

function TGroup.Repr: string;
var
  I: Integer;
  A: string;
begin
  { the repr of the tuple of addresses; CPython leaves out the closing
    parenthesis }
  A := '(';
  for I := 0 to FAddresses.Count - 1 do
  begin
    if I > 0 then
      A := A + ', ';
    A := A + TAddress(FAddresses[I]).Repr;
  end;
  if FAddresses.Count = 1 then
    A := A + ',';
  A := A + ')';
  Result := 'Group(display_name=' + OptRepr(FDisplayName) + ', addresses=' +
    A;
end;

function TGroup.Str: string;
var
  Disp, AdrStr: string;
  I: Integer;
begin
  { a group without a name that stands for one address }
  if (not FDisplayName.Has) and (FAddresses.Count = 1) then
    Exit(TAddress(FAddresses[0]).Str);
  if FDisplayName.Has then
  begin
    Disp := FDisplayName.S;
    if AnyIn(Disp, SPECIALS) then
      Disp := QuoteString(Disp);
  end
  else
    { as Python writes it }
    Disp := 'None';
  AdrStr := '';
  for I := 0 to FAddresses.Count - 1 do
  begin
    if I > 0 then
      AdrStr := AdrStr + ', ';
    AdrStr := AdrStr + TAddress(FAddresses[I]).Str;
  end;
  if AdrStr <> '' then
    AdrStr := ' ' + AdrStr;
  Result := Disp + ':' + AdrStr + ';';
end;

function TGroup.Equals(Obj: TObject): Boolean;
var
  I: Integer;
  G: TGroup;
begin
  if not (Obj is TGroup) then
    Exit(False);
  G := TGroup(Obj);
  if not OptEq(FDisplayName, G.FDisplayName) then
    Exit(False);
  if FAddresses.Count <> G.FAddresses.Count then
    Exit(False);
  for I := 0 to FAddresses.Count - 1 do
    if not TAddress(FAddresses[I]).Equals(G.FAddresses[I]) then
      Exit(False);
  Result := True;
end;

{ ---- the values that are not str }

constructor TAddressValues.Create(const AItems: array of TValueObject);
var
  I: Integer;
begin
  inherited Create;
  { the list owns copies, so the caller keeps its objects }
  FItems := TObjectList.Create(True);
  for I := 0 to High(AItems) do
    if AItems[I] is TAddress then
      FItems.Add(TAddress(AItems[I]).Copy)
    else if AItems[I] is TGroup then
      FItems.Add(TGroup(AItems[I]).Copy)
    else
      raise EPyTypeError.Create('an address list holds Address and Group ' +
        'objects');
end;

destructor TAddressValues.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TAddressValues.Count: Integer;
begin
  Result := FItems.Count;
end;

function TAddressValues.Item(I: Integer): TValueObject;
begin
  Result := TValueObject(FItems[I]);
end;

function TAddressValues.PyTypeName: string;
begin
  Result := 'list';
end;

function TAddressValues.Str: string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to FItems.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    if FItems[I] is TAddress then
      Result := Result + TAddress(FItems[I]).Repr
    else
      Result := Result + TGroup(FItems[I]).Repr;
  end;
  Result := Result + ']';
end;

constructor TDatetimeValue.Create(const ADt: TDateTimeRec);
begin
  inherited Create;
  Dt := ADt;
end;

function TDatetimeValue.PyTypeName: string;
begin
  Result := 'datetime';
end;

function TDatetimeValue.Str: string;
begin
  { str(datetime) is isoformat(' ') }
  Result := DateTimeIsoFormat(Dt);
  if (Length(Result) >= 11) and (Result[11] = 'T') then
    Result[11] := ' ';
end;

{ ---- BaseHeader }

constructor TBaseHeader.Create(const AName: string; const Value: TFieldValue);
begin
  inherited Create;
  FOwnDefects := TDefectList.Create;
  FDefects := nil;
  FParseTree := nil;
  { all tokens of the header live as long as the header }
  FPool := TTokenPool.Create;
  FPool.Enter;
  try
    Parse(Value);
  finally
    FPool.Leave;
  end;
  { bytes without a character set become question marks }
  if HasSurrogates(FDecoded) then
    FDecoded := Sanitize(FDecoded);
  FName := AName;
  { what a class makes of the tokens }
  FPool.Enter;
  try
    Init;
  finally
    FPool.Leave;
  end;
end;

destructor TBaseHeader.Destroy;
begin
  FPool.Free;
  FOwnDefects.Free;
  inherited Destroy;
end;

procedure TBaseHeader.AddDefect(D: Exception);
begin
  { this one is owned, those from the tokens are not }
  FOwnDefects.Add(D);
  SetLength(FDefects, Length(FDefects) + 1);
  FDefects[High(FDefects)] := D;
end;

procedure TBaseHeader.ExtendDefects(const D: TExceptionArray);
var
  I: Integer;
begin
  for I := 0 to High(D) do
  begin
    SetLength(FDefects, Length(FDefects) + 1);
    FDefects[High(FDefects)] := D[I];
  end;
end;

procedure TBaseHeader.Init;
begin
end;

class function TBaseHeader.PyName: string;
begin
  Result := 'BaseHeader';
end;

class function TBaseHeader.MaxCount: Integer;
begin
  { any number of them }
  Result := 0;
end;

function TBaseHeader.PyTypeName: string;
begin
  Result := '_' + PyName;
end;

function TBaseHeader.IsStr: Boolean;
begin
  Result := True;
end;

function TBaseHeader.Name: string;
begin
  Result := FName;
end;

function TBaseHeader.Defects: TExceptionArray;
begin
  { the caller may change its copy }
  Result := Copy(FDefects);
end;

function TBaseHeader.ParseTree: TTokenList;
begin
  Result := FParseTree;
end;

function TBaseHeader.Str: string;
begin
  Result := FDecoded;
end;

function TBaseHeader.Fold(Policy: TPolicy): string;
var
  Pool: TTokenPool;
  Header: TTkHeader;
  HLabel: TTkHeaderLabel;
  Ws: TTkCFWSList;
begin
  Pool := TTokenPool.Create;
  Pool.Enter;
  try
    { the name takes part in the folding, as it needs room too }
    HLabel := TTkHeaderLabel.Create;
    HLabel.Append(TValueTerminal.CreateText(FName, 'header-name'));
    HLabel.Append(TValueTerminal.CreateText(':', 'header-sep'));
    Header := TTkHeader.Create;
    Header.Append(HLabel);
    { no blank before an empty value }
    if FParseTree.Count > 0 then
    begin
      Ws := TTkCFWSList.Create;
      Ws.Append(TWhiteSpaceTerminal.CreateText(' ', 'fws'));
      Header.Append(Ws);
    end;
    { the list does not own its tokens, so they stay with this header }
    Header.Append(FParseTree);
    Result := Header.Fold(Policy);
  finally
    Pool.Free;
  end;
end;

{ ---- the header classes }

class function TUnstructuredHeader.PyName: string;
begin
  Result := 'UnstructuredHeader';
end;

procedure TUnstructuredHeader.Parse(const Value: TFieldValue);
begin
  if Value.IsNone then
    FParseTree := GetUnstructured('')
  else
    FParseTree := GetUnstructured(FVText(Value));
  FDecoded := FParseTree.Str;
end;

class function TUniqueUnstructuredHeader.PyName: string;
begin
  Result := 'UniqueUnstructuredHeader';
end;

class function TUniqueUnstructuredHeader.MaxCount: Integer;
begin
  Result := 1;
end;

class function TDateHeader.PyName: string;
begin
  Result := 'DateHeader';
end;

procedure TDateHeader.Parse(const Value: TFieldValue);
var
  Dt: TDateTimeRec;
begin
  { no date at all }
  if Value.IsNone or (FVIsStrLike(Value) and (FVText(Value) = '')) then
  begin
    AddDefect(EHeaderMissingRequiredValue.Create);
    FHasDatetime := False;
    FDecoded := '';
    FParseTree := TTokenList.Create;
    Exit;
  end;
  { a text is read, and written anew below }
  if FVIsStrLike(Value) then
  begin
    FDecoded := FVText(Value);
    try
      Dt := ParsedateToDatetime(FDecoded);
    except
      { keep the wrong text as it is }
      on EPyValueError do
      begin
        AddDefect(EInvalidDateDefect.Create('Invalid date value or format'));
        FHasDatetime := False;
        FParseTree := TTokenList.Create;
        Exit;
      end;
    end;
  end
  { the caller gave a date }
  else if Value.V.Obj is TDatetimeValue then
    Dt := TDatetimeValue(Value.V.Obj).Dt
  else
    raise EPyAttributeError.Create('''' + Value.V.Obj.PyTypeName +
      ''' object has no attribute ''timetuple''');
  FHasDatetime := True;
  FDatetime := Dt;
  { all dates have the same form }
  FDecoded := FormatDatetime(FDatetime);
  FParseTree := GetUnstructured(FDecoded);
end;

function TDateHeader.Datetime(out Dt: TDateTimeRec): Boolean;
begin
  Dt := FDatetime;
  Result := FHasDatetime;
end;

class function TUniqueDateHeader.PyName: string;
begin
  Result := 'UniqueDateHeader';
end;

class function TUniqueDateHeader.MaxCount: Integer;
begin
  Result := 1;
end;

class function TAddressHeader.PyName: string;
begin
  Result := 'AddressHeader';
end;

destructor TAddressHeader.Destroy;
begin
  FGroups.Free;
  inherited Destroy;
end;

procedure TAddressHeader.Parse(const Value: TFieldValue);

  function ValueParser(const V: string): TTkAddressList;
  var
    Rest: string;
  begin
    Result := GetAddressList(V, Rest);
    if Rest <> '' then
      raise EPyAssertionError.Create('this should not happen');
  end;

  procedure AddItem(O: TValueObject);
  begin
    if O is TGroup then
      FGroups.Add(TGroup(O).Copy)
    { a single address becomes a group without a name }
    else if O is TAddress then
      FGroups.Add(TGroup.Create(ONone, [TAddress(O)]))
    else
      raise EPyAttributeError.Create('''' + O.PyTypeName +
        ''' object has no attribute ''display_name''');
  end;

var
  AddressList: TTkAddressList;
  Addrs, Mbs: TMailboxArray;
  Mb: TTkAddressToken;
  AObjs: array of TAddress;
  I, J: Integer;
  D: string;
  Vs: TAddressValues;
begin
  FGroups := TObjectList.Create(True);
  { a text has to be read }
  if FVIsStrLike(Value) then
  begin
    AddressList := ValueParser(FVText(Value));
    FParseTree := AddressList;
    Addrs := AddressList.Addresses;
    for I := 0 to High(Addrs) do
    begin
      { also those that are wrong }
      Mbs := TTkAddressToken(Addrs[I]).AllMailboxes;
      AObjs := nil;
      SetLength(AObjs, Length(Mbs));
      try
        for J := 0 to High(Mbs) do
        begin
          Mb := TTkAddressToken(Mbs[J]);
          { mb.display_name or '' }
          AObjs[J] := TAddress.Create(Mb.DisplayName.S, Mb.LocalPart.S,
            Mb.Domain.S);
        end;
        FGroups.Add(TGroup.Create(TTkAddressToken(Addrs[I]).DisplayName,
          AObjs));
      finally
        { the group has made copies }
        for J := 0 to High(AObjs) do
          AObjs[J].Free;
      end;
    end;
    ExtendDefects(AddressList.AllDefects);
  end
  else
  begin
    if Value.IsNone then
      raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
        { nothing or some other object }
        '''display_name''');
    if Value.V.Obj is TAddressValues then
    begin
      Vs := TAddressValues(Value.V.Obj);
      for I := 0 to Vs.Count - 1 do
        AddItem(Vs.Item(I));
    end
    else
      AddItem(Value.V.Obj);
  end;
  { all groups in one line }
  D := '';
  for I := 0 to FGroups.Count - 1 do
  begin
    if I > 0 then
      D := D + ', ';
    D := D + TGroup(FGroups[I]).Str;
  end;
  FDecoded := D;
  { it came from objects, so read the text to get the tokens }
  if FParseTree = nil then
    FParseTree := ValueParser(FDecoded);
end;

function TAddressHeader.Groups: TGroupArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FGroups.Count);
  for I := 0 to FGroups.Count - 1 do
    Result[I] := TGroup(FGroups[I]);
end;

function TAddressHeader.Addresses: TAddressArray;
var
  I, J: Integer;
  A: TAddressArray;
begin
  Result := nil;
  for I := 0 to FGroups.Count - 1 do
  begin
    A := TGroup(FGroups[I]).Addresses;
    for J := 0 to High(A) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := A[J];
    end;
  end;
end;

class function TUniqueAddressHeader.PyName: string;
begin
  Result := 'UniqueAddressHeader';
end;

class function TUniqueAddressHeader.MaxCount: Integer;
begin
  Result := 1;
end;

class function TSingleAddressHeader.PyName: string;
begin
  Result := 'SingleAddressHeader';
end;

function TSingleAddressHeader.Address: TAddress;
var
  A: TAddressArray;
begin
  A := Addresses;
  if Length(A) <> 1 then
    raise EPyValueError.Create('value of single address header ' + FName +
      ' is not a single address');
  Result := A[0];
end;

class function TUniqueSingleAddressHeader.PyName: string;
begin
  Result := 'UniqueSingleAddressHeader';
end;

class function TUniqueSingleAddressHeader.MaxCount: Integer;
begin
  Result := 1;
end;

class function TMIMEVersionHeader.PyName: string;
begin
  Result := 'MIMEVersionHeader';
end;

class function TMIMEVersionHeader.MaxCount: Integer;
begin
  Result := 1;
end;

function VersionNumber(const V: TOptInt; const Text: string): string;
begin
  { the first number may be missing }
  if V.Has then
    Result := Text
  else
    Result := 'None';
end;

procedure TMIMEVersionHeader.Parse(const Value: TFieldValue);
var
  Tree: TTkMIMEVersion;
begin
  Tree := ParseMimeVersion(FVText(Value));
  FParseTree := Tree;
  FDecoded := Tree.Str;
  ExtendDefects(Tree.AllDefects);
  { the first number counts only together with the second }
  if Tree.Minor.Has then
    FMajor := Tree.Major
  else
    FMajor.Has := False;
  FMinor := Tree.Minor;
  if Tree.Minor.Has then
    FVersion := OS(VersionNumber(FMajor, Tree.MajorText) + '.' +
      VersionNumber(FMinor, Tree.MinorText))
  else
    FVersion := ONone;
end;

class function TParameterizedMIMEHeader.PyName: string;
begin
  Result := 'ParameterizedMIMEHeader';
end;

class function TParameterizedMIMEHeader.MaxCount: Integer;
begin
  Result := 1;
end;

procedure TParameterizedMIMEHeader.Parse(const Value: TFieldValue);
var
  P: TMimeParams;
  I, J: Integer;
  K: string;
  Found: Boolean;
begin
  { the class below has read the text already }
  FDecoded := FParseTree.Str;
  ExtendDefects(FParseTree.AllDefects);
  FParams := nil;
  if TTkParameterizedHeaderValue(FParseTree).Params(P) then
    for I := 0 to High(P) do
    begin
      { a dict: a repeated name keeps its place and takes the last value }
      K := PyLower(Sanitize(P[I].Name));
      Found := False;
      for J := 0 to High(FParams) do
        if FParams[J].Name = K then
        begin
          FParams[J].Value := Sanitize(P[I].Value);
          Found := True;
          Break;
        end;
      if not Found then
      begin
        SetLength(FParams, Length(FParams) + 1);
        FParams[High(FParams)].Name := K;
        FParams[High(FParams)].Value := Sanitize(P[I].Value);
      end;
    end;
end;

function TParameterizedMIMEHeader.Params: TMimeParams;
begin
  Result := Copy(FParams);
end;

function TParameterizedMIMEHeader.Param(const AName: string;
  out V: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FParams) do
    if FParams[I].Name = AName then
    begin
      V := FParams[I].Value;
      Exit(True);
    end;
  V := '';
  Result := False;
end;

class function TContentTypeHeader.PyName: string;
begin
  Result := 'ContentTypeHeader';
end;

procedure TContentTypeHeader.Parse(const Value: TFieldValue);
begin
  FParseTree := ParseContentTypeHeader(FVText(Value));
  inherited Parse(Value);
end;

procedure TContentTypeHeader.Init;
{ bytes without a character set become question marks }
begin
  FMaintype := Sanitize(TTkContentType(FParseTree).Maintype);
  FSubtype := Sanitize(TTkContentType(FParseTree).Subtype);
end;

function TContentTypeHeader.ContentType: string;
begin
  Result := FMaintype + '/' + FSubtype;
end;

class function TContentDispositionHeader.PyName: string;
begin
  Result := 'ContentDispositionHeader';
end;

procedure TContentDispositionHeader.Parse(const Value: TFieldValue);
begin
  FParseTree := ParseContentDispositionHeader(FVText(Value));
  inherited Parse(Value);
end;

procedure TContentDispositionHeader.Init;
var
  Cd: TOptStr;
begin
  Cd := TTkContentDisposition(FParseTree).ContentDisposition;
  if Cd.Has then
    FContentDisposition := OS(Sanitize(Cd.S))
  else
    FContentDisposition := ONone;
end;

class function TContentTransferEncodingHeader.PyName: string;
begin
  Result := 'ContentTransferEncodingHeader';
end;

class function TContentTransferEncodingHeader.MaxCount: Integer;
begin
  Result := 1;
end;

procedure TContentTransferEncodingHeader.Parse(const Value: TFieldValue);
begin
  FParseTree := ParseContentTransferEncodingHeader(FVText(Value));
  FDecoded := FParseTree.Str;
  ExtendDefects(FParseTree.AllDefects);
end;

procedure TContentTransferEncodingHeader.Init;
begin
  FCte := Sanitize(TTkContentTransferEncoding(FParseTree).Cte);
end;

function TContentTransferEncodingHeader.Cte: TOptStr;
begin
  Result := OS(FCte);
end;

class function TMessageIDHeader.PyName: string;
begin
  Result := 'MessageIDHeader';
end;

class function TMessageIDHeader.MaxCount: Integer;
begin
  Result := 1;
end;

procedure TMessageIDHeader.Parse(const Value: TFieldValue);
begin
  FParseTree := ParseMessageId(FVText(Value));
  FDecoded := FParseTree.Str;
  ExtendDefects(FParseTree.AllDefects);
end;

{ ---- HeaderRegistry }

constructor THeaderRegistry.Create(ADefaultClass: THeaderClass;
  UseDefaultMap: Boolean);
begin
  inherited Create;
  { the one who made it holds it }
  FRefCount := 1;
  FRegistry := TStringList.Create;
  FRegistry.CaseSensitive := True;
  { plain text for all names that are not known }
  if ADefaultClass = nil then
    ADefaultClass := TUnstructuredHeader;
  DefaultClass := ADefaultClass;
  if UseDefaultMap then
  begin
    { those with Unique may occur only once }
    MapToType('subject', TUniqueUnstructuredHeader);
    MapToType('date', TUniqueDateHeader);
    MapToType('resent-date', TDateHeader);
    MapToType('orig-date', TUniqueDateHeader);
    MapToType('sender', TUniqueSingleAddressHeader);
    MapToType('resent-sender', TSingleAddressHeader);
    MapToType('to', TUniqueAddressHeader);
    MapToType('resent-to', TAddressHeader);
    MapToType('cc', TUniqueAddressHeader);
    MapToType('resent-cc', TAddressHeader);
    MapToType('bcc', TUniqueAddressHeader);
    MapToType('resent-bcc', TAddressHeader);
    MapToType('from', TUniqueAddressHeader);
    MapToType('resent-from', TAddressHeader);
    MapToType('reply-to', TUniqueAddressHeader);
    MapToType('mime-version', TMIMEVersionHeader);
    MapToType('content-type', TContentTypeHeader);
    MapToType('content-disposition', TContentDispositionHeader);
    MapToType('content-transfer-encoding', TContentTransferEncodingHeader);
    MapToType('message-id', TMessageIDHeader);
  end;
end;

destructor THeaderRegistry.Destroy;
begin
  FRegistry.Free;
  inherited Destroy;
end;

procedure THeaderRegistry.AddRef;
begin
  Inc(FRefCount);
end;

procedure THeaderRegistry.Release;
begin
  Dec(FRefCount);
  if FRefCount = 0 then
    Free;
end;

procedure THeaderRegistry.MapToType(const AName: string; Cls: THeaderClass);
var
  I: Integer;
  K: string;
begin
  { upper and lower case do not matter }
  K := PyLower(AName);
  I := FRegistry.IndexOf(K);
  if I >= 0 then
    FRegistry.Objects[I] := TObject(Cls)
  else
    FRegistry.AddObject(K, TObject(Cls));
end;

function THeaderRegistry.GetItem(const AName: string): THeaderClass;
var
  I: Integer;
begin
  I := FRegistry.IndexOf(PyLower(AName));
  if I >= 0 then
    Result := THeaderClass(FRegistry.Objects[I])
  else
    Result := DefaultClass;
end;

function THeaderRegistry.Call(const AName: string;
  const Value: TFieldValue): TBaseHeader;
begin
  Result := GetItem(AName).Create(AName, Value);
end;

{ ==== contentmanager.py ==== }

function ContentArgs: TContentArgs;
begin
  Result.Maintype := ONone;
  Result.Subtype := ONone;
  Result.Charset := ONone;
  Result.Cte := ONone;
  Result.Disposition := ONone;
  Result.Filename := ONone;
  Result.Cid := ONone;
  Result.HasParams := False;
  Result.Params := nil;
  Result.HasHeaders := False;
  Result.Headers := nil;
  Result.Errors := ONone;
end;

function ContentStr(const S: string): TContent;
begin
  { the text has to be UTF-8 }
  Result.Kind := ckStr;
  Result.S := S;
  Result.Msg := nil;
end;

function ContentBytes(const B: RawByteString): TContent;
begin
  Result.Kind := ckBytes;
  Result.S := B;
  Result.Msg := nil;
end;

function ContentMessage(Msg: TMessage): TContent;
begin
  Result.Kind := ckMessage;
  Result.S := '';
  Result.Msg := Msg;
end;

function KeyIndex(const Keys: TStringArray; const K: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    { upper and lower case matter here }
    if Keys[I] = K then
      Exit(I);
  Result := -1;
end;

procedure TContentManager.AddGetHandler(const Key: string;
  Handler: TGetHandler);
var
  I: Integer;
begin
  I := KeyIndex(FGetKeys, Key);
  { a new one; an old one is replaced }
  if I < 0 then
  begin
    I := Length(FGetKeys);
    SetLength(FGetKeys, I + 1);
    SetLength(FGetHandlers, I + 1);
    FGetKeys[I] := Key;
  end;
  FGetHandlers[I] := Handler;
end;

function TContentManager.GetContent(Msg: TMessage;
  const Args: TContentArgs): TContent;
var
  CType: string;
  I: Integer;
begin
  { the full type, then the main type, then the one for all others }
  CType := Msg.GetContentType;
  I := KeyIndex(FGetKeys, CType);
  if I < 0 then
    I := KeyIndex(FGetKeys, Msg.GetContentMaintype);
  if I < 0 then
    I := KeyIndex(FGetKeys, '');
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(CType));
  { one of them has to be there }
  Result := FGetHandlers[I](Msg, Args);
end;

procedure TContentManager.AddSetHandler(const TypeKey: string;
  Handler: TSetHandler);
var
  I: Integer;
begin
  I := KeyIndex(FSetKeys, TypeKey);
  if I < 0 then
  begin
    I := Length(FSetKeys);
    SetLength(FSetKeys, I + 1);
    SetLength(FSetHandlers, I + 1);
    FSetKeys[I] := TypeKey;
  end;
  FSetHandlers[I] := Handler;
end;

procedure TContentManager.SetContent(Msg: TMessage; const Obj: TContent;
  const Args: TContentArgs);
var
  Handler: TSetHandler;
begin
  { a multipart has no content of its own }
  if Msg.GetContentMaintype = 'multipart' then
    raise EPyTypeError.Create('set_content not valid on multipart');
  if not (Msg is TMIMEPart) then
    raise EPyAttributeError.Create('''' + Msg.PyClassName + ''' object has ' +
      'no attribute ''clear_content''');
  Handler := FindSetHandler(Msg, Obj);
  { only once there is a handler, so nothing is lost }
  TMIMEPart(Msg).ClearContent;
  Handler(Msg, Obj, Args);
end;

function TContentManager.FindSetHandler(Msg: TMessage;
  const Obj: TContent): TSetHandler;
var
  Mro: array of record
    Module, QualName: string;
  end;
  I, K: Integer;
  FullPath, FullPathForError: string;
  HasError: Boolean;
  C: TClass;

  procedure Add(const M, Q: string);
  begin
    SetLength(Mro, Length(Mro) + 1);
    Mro[High(Mro)].Module := M;
    Mro[High(Mro)].QualName := Q;
  end;

begin
  { the names of the class and all classes above it, as in Python }
  Mro := nil;
  case Obj.Kind of
    ckStr: Add('builtins', 'str');
    ckBytes: Add('builtins', 'bytes');
    ckMessage:
      begin
        { the class of the message and its parents }
        C := Obj.Msg.ClassType;
        while (C <> nil) and C.InheritsFrom(TMessage) do
        begin
          Add('email.message', TMessageClass(C).PyClassName);
          C := C.ClassParent;
        end;
      end;
  end;
  { each class ends here }
  Add('builtins', 'object');
  HasError := False;
  FullPathForError := '';
  { for each class first the class itself, then its full and short name }
  for I := 0 to High(Mro) do
  begin
    FullPath := Mro[I].Module + '.' + Mro[I].QualName;
    K := KeyIndex(FSetKeys, '<class ''' + FullPath + '''>');
    if (K < 0) and (Mro[I].Module = 'builtins') then
      K := KeyIndex(FSetKeys, '<class ''' + Mro[I].QualName + '''>');
    if K >= 0 then
      Exit(FSetHandlers[K]);
    { the error names the first one }
    if not HasError then
    begin
      FullPathForError := FullPath;
      HasError := True;
    end;
    K := KeyIndex(FSetKeys, FullPath);
    if K >= 0 then
      Exit(FSetHandlers[K]);
    K := KeyIndex(FSetKeys, Mro[I].QualName);
    if K >= 0 then
      Exit(FSetHandlers[K]);
  end;
  { a handler for all others }
  K := KeyIndex(FSetKeys, 'None');
  if K >= 0 then
    Exit(FSetHandlers[K]);
  raise EPyKeyError.Create(PythonReprStr(FullPathForError));
end;

function GetTextContent(Msg: TMessage; const Args: TContentArgs): TContent;
var
  Content: TOptStr;
  CharsetP: TOptParam;
  Charset, Errors: string;
begin
  Content := Msg.GetPayloadDecoded;
  if not Content.Has then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''decode''');
  CharsetP := Msg.GetParam('charset');
  { no character set means ASCII }
  if not CharsetP.Has then
    Charset := 'ASCII'
  { Python cannot deal with an encoded one here }
  else if CharsetP.V.IsTuple then
    raise EPyTypeError.Create('decode() argument ''encoding'' must be str, ' +
      'not tuple')
  else
    Charset := CharsetP.V.Value;
  { wrong bytes do not stop the reading }
  if Args.Errors.Has then
    Errors := Args.Errors.S
  else
    Errors := 'replace';
  Result := ContentStr(DecodeBytes(Content.S, Charset, Errors));
end;

function GetNonTextContent(Msg: TMessage; const Args: TContentArgs): TContent;
var
  Content: TOptStr;
begin
  Content := Msg.GetPayloadDecoded;
  Result.Kind := ckNone;
  Result.S := '';
  Result.Msg := nil;
  { several parts have no bytes }
  if Content.Has then
    Result := ContentBytes(Content.S);
end;

function GetMessageContent(Msg: TMessage; const Args: TContentArgs): TContent;
begin
  { the message inside is the only part }
  Result := ContentMessage(Msg.GetPayloadItem(0));
end;

function GetAndFixupUnknownMessageContent(Msg: TMessage;
  const Args: TContentArgs): TContent;
begin
  Result := ContentBytes(Msg.GetPayloadItem(0).AsBytes);
end;

procedure PrepareSet(Msg: TMessage; const Maintype, Subtype: string;
  const Args: TContentArgs);
var
  Headers: array of TFieldValue;
  Mp: TPolicy;
  I: Integer;
  F: TField;
  H: TBaseHeader;
  D: TExceptionArray;
begin
  Msg.SetItem('Content-Type', FVStr(Maintype + '/' + Subtype));
  { headers of the caller are added now }
  if Args.HasHeaders and (Length(Args.Headers) > 0) then
  begin
    { a copy, as texts are replaced by objects }
    Headers := Copy(Args.Headers);
    { only the first one is looked at, as in Python }
    if not ((Headers[0].V <> nil) and (Headers[0].V.Obj is TBaseHeader)) then
    begin
      Mp := Msg.Policy;
      if not (Mp is TEmailPolicy) then
        raise EPyAttributeError.Create('''' + Mp.PyClassName + ''' object ' +
          'has no attribute ''header_factory''');
      for I := 0 to High(Headers) do
      begin
        { cut the text into name and value }
        F := Mp.HeaderSourceParse([FVText(Headers[I])]);
        Headers[I] := FVObj(TEmailPolicy(Mp).HeaderFactory.Call(F.Name,
          F.Value));
      end;
    end;
    for I := 0 to High(Headers) do
    begin
      if not ((Headers[I].V <> nil) and (Headers[I].V.Obj is TBaseHeader)) then
        raise EPyAttributeError.Create('''str'' object has no attribute ' +
          '''defects''');
      H := TBaseHeader(Headers[I].V.Obj);
      D := H.Defects;
      { a header with faults is refused }
      if Length(D) > 0 then
      begin
        { show the header as it would be written }
        if D[0] is EHeaderDefect then
          raise EPyValueError.Create('Invalid header: ' + H.Fold(Msg.Policy));
        { the header keeps its own, so raise a copy }
        raise CopyDefect(D[0]);
      end;
      Msg.SetItem(H.Name, Headers[I]);
    end;
  end;
end;

procedure FinalizeSet(Msg: TMessage; const Args: TContentArgs);
var
  Disposition: TOptStr;
  I: Integer;
begin
  Disposition := Args.Disposition;
  { a file name makes no sense without it }
  if (not Disposition.Has) and Args.Filename.Has then
    Disposition := OS('attachment');
  if Disposition.Has then
    Msg.SetItem('Content-Disposition', FVStr(Disposition.S));
  if Args.Filename.Has then
    { replace a name that is there, and keep the others }
    Msg.SetParam('filename', Args.Filename.S, 'Content-Disposition', True,
      '', '', True);
  if Args.Cid.Has then
    Msg.SetItem('Content-ID', FVStr(Args.Cid.S));
  { further parameters of the type }
  if Args.HasParams then
    for I := 0 to High(Args.Params) do
      Msg.SetParam(Args.Params[I].Name, Args.Params[I].Value);
end;

function MaxLineLengthOf(P: TPolicy; const Op: string): Int64;
begin
  { Python fails with a text for each kind of use }
  if not P.MaxLineLength.Has then
  begin
    if Op = '//' then
      raise EPyTypeError.Create('unsupported operand type(s) for //: ' +
        '''NoneType'' and ''int''');
    if Op = '<' then
      raise EPyTypeError.Create('''<'' not supported between instances of ' +
        '''NoneType'' and ''int''');
    raise EPyTypeError.Create('''<='' not supported between instances of ' +
      '''int'' and ''NoneType''');
  end;
  Result := P.MaxLineLength.V;
end;

function EncodeBase64Lines(const Data: RawByteString;
  MaxLineLength: Int64): string;
var
  PerLine: Int64;
  I: Int64;
begin
  Result := '';
  { three bytes make four characters }
  PerLine := (MaxLineLength div 4) * 3;
  if PerLine <= 0 then
    raise EPyValueError.Create('range() arg 3 must not be zero');
  I := 1;
  while I <= Length(Data) do
  begin
    { each call ends the line itself }
    Result := Result + BytesToRaw(B2aBase64(BytesOf(Copy(Data, I, PerLine))));
    Inc(I, PerLine);
  end;
end;

function JoinBytesLines(const Lines: TStringArray; From, Upto: Integer;
  const Sep: RawByteString): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := From to Upto - 1 do
  begin
    { only between two lines }
    if I > From then
      Result := Result + Sep;
    Result := Result + Lines[I];
  end;
end;

procedure EncodeText(const S, Charset: string; const ACte: TOptStr;
  Policy: TPolicy; out Cte, Data: string);
var
  Lines: TStringArray;
  Linesep: RawByteString;
  I, N: Integer;
  MaxLen: Integer;
  Sniff, SniffB64: RawByteString;
  SniffQp: string;
  CteS: string;

  function EmbeddedBody(Upto: Integer): RawByteString;
  begin
    { with the line ends of the policy }
    Result := JoinBytesLines(Lines, 0, Upto, Linesep) + Linesep;
  end;

  function NormalBody: RawByteString;
  begin
    { with plain LF, as the generator writes the others later }
    Result := JoinBytesLines(Lines, 0, Length(Lines), #10) + #10;
  end;

begin
  Lines := BytesSplitLines(EncodeStr(S, Charset));
  Linesep := EncodeStr(Policy.Linesep, 'ascii');
  { the caller has no wish, so look at the text }
  if not ACte.Has then
  begin
    MaxLen := 0;
    for I := 0 to High(Lines) do
      if Length(Lines[I]) > MaxLen then
        MaxLen := Length(Lines[I]);
    { no line is too long, so it may stay as it is }
    if MaxLen <= MaxLineLengthOf(Policy, '<=') then
    begin
      try
        Data := DecodeBytes(NormalBody, 'ascii');
        Cte := '7bit';
        Exit;
      except
        { not plain ASCII, so go on }
        on ECodecsUnicodeDecodeError do
          ;
      end;
      { the bytes may be sent as they are }
      if Policy.CteType = '8bit' then
      begin
        Cte := '8bit';
        Data := DecodeBytes(NormalBody, 'ascii', 'surrogateescape');
        Exit;
      end;
    end;
    { try both ways with the first ten lines and take the shorter one }
    N := Length(Lines);
    if N > 10 then
      N := 10;
    Sniff := EmbeddedBody(N);
    SniffQp := QuoprimimeBodyEncode(Latin1Str(Sniff),
      Policy.MaxLineLength.V);
    SniffB64 := BytesToRaw(B2aBase64(BytesOf(Sniff)));
    if Length(SniffQp) > Length(SniffB64) then
      CteS := 'base64'
    else
    begin
      CteS := 'quoted-printable';
      { this was the whole text already }
      if Length(Lines) <= 10 then
      begin
        Cte := CteS;
        Data := SniffQp;
        Exit;
      end;
    end;
  end
  else
    CteS := ACte.S;
  { the way is known now }
  if CteS = '7bit' then
    Data := DecodeBytes(NormalBody, 'ascii')
  else if CteS = '8bit' then
    Data := DecodeBytes(NormalBody, 'ascii', 'surrogateescape')
  else if CteS = 'quoted-printable' then
    Data := QuoprimimeBodyEncode(Latin1Str(NormalBody),
      MaxLineLengthOf(Policy, '<'))
  else if CteS = 'base64' then
    Data := EncodeBase64Lines(EmbeddedBody(Length(Lines)),
      MaxLineLengthOf(Policy, '//'))
  else
    raise EPyValueError.Create('Unknown content transfer encoding ' + CteS);
  Cte := CteS;
end;

procedure SetTextContent(Msg: TMessage; const Obj: TContent;
  const Args: TContentArgs);
var
  Subtype, Charset, Cte, Payload: string;
begin
  if Args.Subtype.Has then
    Subtype := Args.Subtype.S
  else
    Subtype := 'plain';
  if Args.Charset.Has then
    Charset := Args.Charset.S
  else
    Charset := 'utf-8';
  { without a type or a character set of the caller }
  PrepareSet(Msg, 'text', Subtype, Args);
  EncodeText(Obj.S, Charset, Args.Cte, Msg.Policy, Cte, Payload);
  Msg.SetPayload(OS(Payload));
  { the name of the character set as it is used in mails }
  Msg.SetParam('charset', AliasGet(Charset), 'Content-Type', True, '', '',
    True);
  Msg.SetItem('Content-Transfer-Encoding', FVStr(Cte));
  FinalizeSet(Msg, Args);
end;

procedure SetMessageContent(Msg: TMessage; const Obj: TContent;
  const Args: TContentArgs);
var
  Subtype: string;
  Cte: TOptStr;
begin
  if Args.Subtype.Has then
    Subtype := Args.Subtype.S
  else
    Subtype := 'rfc822';
  Cte := Args.Cte;
  { a part of a message cannot be made this way }
  if Subtype = 'partial' then
    raise EPyValueError.Create(
      'message/partial is not supported for Message objects');
  if Subtype = 'rfc822' then
  begin
    { a message inside must not be encoded as a whole }
    if Cte.Has and (Cte.S <> '7bit') and (Cte.S <> '8bit') and
      (Cte.S <> 'binary') then
      raise EPyValueError.Create('message/rfc822 parts do not support cte=' +
        Cte.S);
    if not Cte.Has then
      Cte := OS('8bit');
  end
  { here only plain ASCII is allowed }
  else if Subtype = 'external-body' then
  begin
    if Cte.Has and (Cte.S <> '7bit') then
      raise EPyValueError.Create(
        'message/external-body parts do not support cte=' + Cte.S);
    Cte := OS('7bit');
  end
  else if not Cte.Has then
    Cte := OS('7bit');
  PrepareSet(Msg, 'message', Subtype, Args);
  Msg.SetPartsPayload;
  { the message belongs to this one from now on }
  Msg.Attach(Obj.Msg);
  Msg.SetItem('Content-Transfer-Encoding', FVStr(Cte.S));
  FinalizeSet(Msg, Args);
end;

procedure SetBytesContent(Msg: TMessage; const Obj: TContent;
  const Args: TContentArgs);
var
  Cte, Data: string;
  IsStr: Boolean;
begin
  { the type of bytes cannot be guessed }
  if not Args.Maintype.Has then
    raise EPyTypeError.Create('set_bytes_content() missing 2 required ' +
      'positional arguments: ''maintype'' and ''subtype''');
  if not Args.Subtype.Has then
    raise EPyTypeError.Create('set_bytes_content() missing 1 required ' +
      'positional argument: ''subtype''');
  if Args.Cte.Has then
    Cte := Args.Cte.S
  else
    Cte := 'base64';
  PrepareSet(Msg, Args.Maintype.S, Args.Subtype.S, Args);
  { False if the bytes are kept as they are }
  IsStr := True;
  if Cte = 'base64' then
    Data := EncodeBase64Lines(Obj.S, MaxLineLengthOf(Msg.Policy, '//'))
  { with quoted tabs, but without a header or plain text }
  else if Cte = 'quoted-printable' then
    Data := BytesToRaw(B2aQp(BytesOf(Obj.S), True, False, False))
  else if Cte = '7bit' then
    Data := DecodeBytes(Obj.S, 'ascii')
  else if (Cte = '8bit') or (Cte = 'binary') then
    Data := DecodeBytes(Obj.S, 'ascii', 'surrogateescape')
  { no check of the name, as in Python }
  else
    IsStr := False;
  if IsStr then
    Msg.SetPayload(OS(Data))
  else
    Msg.SetPayloadBytes(Obj.S);
  Msg.SetItem('Content-Transfer-Encoding', FVStr(Cte));
  FinalizeSet(Msg, Args);
end;

procedure InitRawDataManager;
begin
  raw_data_manager := TContentManager.Create;
  { the names are those that Python uses for its classes }
  raw_data_manager.AddGetHandler('text', @GetTextContent);
  raw_data_manager.AddGetHandler('audio', @GetNonTextContent);
  raw_data_manager.AddGetHandler('image', @GetNonTextContent);
  raw_data_manager.AddGetHandler('video', @GetNonTextContent);
  raw_data_manager.AddGetHandler('application', @GetNonTextContent);
  raw_data_manager.AddGetHandler('message/rfc822', @GetMessageContent);
  raw_data_manager.AddGetHandler('message/external-body', @GetMessageContent);
  raw_data_manager.AddGetHandler('message',
    @GetAndFixupUnknownMessageContent);
  raw_data_manager.AddSetHandler('<class ''str''>', @SetTextContent);
  raw_data_manager.AddSetHandler('<class ''email.message.Message''>',
    @SetMessageContent);
  raw_data_manager.AddSetHandler('<class ''bytes''>', @SetBytesContent);
  raw_data_manager.AddSetHandler('<class ''bytearray''>', @SetBytesContent);
  raw_data_manager.AddSetHandler('<class ''memoryview''>', @SetBytesContent);
end;

{ ==== message.py: MIMEPart, EmailMessage ==== }

constructor TMIMEPart.Create(APolicy: TPolicy);
begin
  { not the old policy, as for the class above }
  if APolicy = nil then
    APolicy := policy_default;
  inherited Create(APolicy);
end;

class function TMIMEPart.PyClassName: string;
begin
  Result := 'MIMEPart';
end;

function TMIMEPart.AsString(UnixFrom: Boolean; MaxHeaderLen: Integer;
  APolicy: TPolicy): string;
begin
  if APolicy = nil then
    APolicy := Policy;
  { take the limit from the policy }
  if MaxHeaderLen = AS_DEFAULT then
  begin
    if APolicy.MaxLineLength.Has then
      MaxHeaderLen := APolicy.MaxLineLength.V
    else
      { stands for no limit }
      MaxHeaderLen := -1;
  end;
  Result := inherited AsString(UnixFrom, MaxHeaderLen, APolicy);
end;

function TMIMEPart.Str: string;
var
  P: TPolicy;
begin
  { a copy that shows all characters as they are }
  P := Policy.Clone(['utf8', 'True']);
  try
    Result := AsString(False, AS_DEFAULT, P);
  finally
    P.Free;
  end;
end;

function TMIMEPart.IsAttachment: Boolean;
var
  Cd: TFieldValue;
begin
  Cd := Get('content-disposition');
  { no header, no attachment }
  if Cd.IsNone then
    Exit(False);
  { this needs the headers of the new policies }
  if not ((Cd.V <> nil) and (Cd.V.Obj is TContentDispositionHeader)) then
    raise EPyAttributeError.Create('''str'' object has no attribute ' +
      '''content_disposition''');
  Result := OptEq(TContentDispositionHeader(Cd.V.Obj).ContentDisposition,
    OS('attachment'));
end;

function PrefIndex(const L: TStringArray; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(L) do
    if L[I] = S then
      Exit(I);
  Result := -1;
end;

{ _find_body yields (prio, part); get_body takes the first best one }
procedure TMIMEPart.FindBody(Part: TMIMEPart;
  const PreferenceList: TStringArray; var BestPrio: Integer;
  var Body: TMIMEPart; var Done: Boolean);

  procedure Yield(Prio: Integer; P: TMIMEPart);
  begin
    { the search has ended }
    if Done then
      Exit;
    { a smaller number is better }
    if Prio < BestPrio then
    begin
      BestPrio := Prio;
      Body := P;
      { nothing can be better than the first wish }
      if Prio = 0 then
        Done := True;
    end;
  end;

var
  Ct, Maintype, Subtype: string;
  Parts: TStringArray;
  I: Integer;
  Candidate: TMessage;
  Start: TOptParam;
  Subs: TMessageArray;
begin
  if Done then
    Exit;
  { a file is never the body }
  if Part.IsAttachment then
    Exit;
  Ct := Part.GetContentType;
  { the main type and the subtype }
  Parts := PySplitSep(Ct, '/');
  if Length(Parts) <> 2 then
    raise EPyValueError.CreateFmt('not enough values to unpack (expected ' +
      '2, got %d)', [Length(Parts)]);
  Maintype := Parts[0];
  Subtype := Parts[1];
  { plain text or HTML, if the caller wants it }
  if Maintype = 'text' then
  begin
    if PrefIndex(PreferenceList, Subtype) >= 0 then
      Yield(PrefIndex(PreferenceList, Subtype), Part);
    Exit;
  end;
  { Python asks the outer message here, not the part }
  if (Maintype <> 'multipart') or not IsMultipart then
    Exit;
  { look at all parts, for example the versions of a text }
  if Subtype <> 'related' then
  begin
    Subs := Part.IterParts;
    for I := 0 to High(Subs) do
    begin
      FindBody(TMIMEPart(Subs[I]), PreferenceList, BestPrio, Body, Done);
      if Done then
        Exit;
    end;
    Exit;
  end;
  { a page together with its pictures, if the caller wants the whole }
  if PrefIndex(PreferenceList, 'related') >= 0 then
  begin
    Yield(PrefIndex(PreferenceList, 'related'), Part);
    if Done then
      Exit;
  end;
  Candidate := nil;
  { a parameter may name the part to begin with }
  Start := Part.GetParam('start');
  if Start.Has and (Start.V.IsTuple or (Start.V.Value <> '')) then
  begin
    Subs := Part.IterParts;
    { an encoded name never matches }
    for I := 0 to High(Subs) do
      if (not Start.V.IsTuple) and
        FVEquals(Subs[I].GetItem('content-id'), Start.V.Value) then
      begin
        Candidate := Subs[I];
        Break;
      end;
  end;
  { without it, the first part counts }
  if Candidate = nil then
  begin
    if Part.PayloadKind = pkList then
    begin
      if Part.PartCount > 0 then
        Candidate := Part.GetPayloadItem(0);
    end
    else
    begin
      { subparts[0] of a str payload is its first character }
      if (Part.PayloadKind = pkStr) and (Part.GetPayload.S <> '') then
        raise EPyAttributeError.Create('''str'' object has no attribute ' +
          '''is_attachment''');
    end;
  end;
  if Candidate <> nil then
    FindBody(TMIMEPart(Candidate), PreferenceList, BestPrio, Body, Done);
end;

function TMIMEPart.GetBody: TMIMEPart;
begin
  Result := GetBody(['related', 'html', 'plain']);
end;

function TMIMEPart.GetBody(const PreferenceList: array of string): TMIMEPart;
var
  L: TStringArray;
  I, BestPrio: Integer;
  Done: Boolean;
begin
  L := nil;
  SetLength(L, Length(PreferenceList));
  for I := 0 to High(PreferenceList) do
    L[I] := PreferenceList[I];
  { one more than the worst wish, so any part is better }
  BestPrio := Length(L);
  Result := nil;
  Done := False;
  FindBody(Self, L, BestPrio, Result, Done);
end;

function TMIMEPart.IterAttachments: TMessageArray;
var
  Parts: TStringArray;
  Maintype, Subtype, Ct: string;
  Ps: TMessageArray;
  Start: TOptParam;
  Found: Boolean;
  Seen: TStringArray;
  I: Integer;
  P: TMessage;

  procedure Yield(M: TMessage);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := M;
  end;

  function IsBodyType(const M, S: string): Boolean;
  begin
    Result := ((M = 'text') and ((S = 'plain') or (S = 'html'))) or
      ((M = 'multipart') and ((S = 'related') or (S = 'alternative')));
  end;

begin
  { all in this case are versions of the body }
  Result := nil;
  Parts := PySplitSep(GetContentType, '/');
  Maintype := Parts[0];
  Subtype := Parts[1];
  if (Maintype <> 'multipart') or (Subtype = 'alternative') then
    Exit;
  { a single text has no parts }
  if PayloadKind <> pkList then
    Exit;
  Ps := nil;
  SetLength(Ps, PartCount);
  for I := 0 to PartCount - 1 do
    Ps[I] := GetPayloadItem(I);
  { all but the first one, or but the one that is named }
  if (Maintype = 'multipart') and (Subtype = 'related') then
  begin
    Start := GetParam('start');
    { the parameter names the part to begin with }
    if Start.Has and (Start.V.IsTuple or (Start.V.Value <> '')) then
    begin
      Found := False;
      for I := 0 to High(Ps) do
        if (not Start.V.IsTuple) and
          FVEquals(Ps[I].Get('content-id'), Start.V.Value) then
          Found := True
        else
          Yield(Ps[I]);
      { the named one is left out }
      if Found then
        Exit;
      { no such part, so begin anew }
      Result := nil;
    end;
    if Length(Ps) = 0 then
      raise EPyIndexError.Create('pop from empty list');
    { the first one is the body }
    for I := 1 to High(Ps) do
      Yield(Ps[I]);
    Exit;
  end;
  { of each kind of text the first one is the body, all else is attached }
  Seen := nil;
  for I := 0 to High(Ps) do
  begin
    P := Ps[I];
    { the class of the parts is not checked, as in Python }
    Ct := P.GetContentType;
    Parts := PySplitSep(Ct, '/');
    Maintype := Parts[0];
    Subtype := Parts[1];
    if IsBodyType(Maintype, Subtype) and
      not TMIMEPart(P).IsAttachment and (PrefIndex(Seen, Subtype) < 0) then
    begin
      SetLength(Seen, Length(Seen) + 1);
      Seen[High(Seen)] := Subtype;
      Continue;
    end;
    Yield(P);
  end;
end;

function TMIMEPart.IterParts: TMessageArray;
var
  I: Integer;
begin
  Result := nil;
  if IsMultipart then
  begin
    SetLength(Result, PartCount);
    for I := 0 to PartCount - 1 do
      Result[I] := GetPayloadItem(I);
  end;
end;

function PolicyContentManager(P: TPolicy): TContentManager;
begin
  if not (P is TEmailPolicy) then
    raise EPyAttributeError.Create('''' + P.PyClassName + ''' object has ' +
      'no attribute ''content_manager''');
  Result := TEmailPolicy(P).ContentManager;
end;

function TMIMEPart.GetContent(CM: TContentManager): TContent;
begin
  Result := GetContent(ContentArgs, CM);
end;

function TMIMEPart.GetContent(const Args: TContentArgs;
  CM: TContentManager): TContent;
begin
  { that of the policy }
  if CM = nil then
    CM := PolicyContentManager(Policy);
  Result := CM.GetContent(Self, Args);
end;

procedure TMIMEPart.SetContent(const Obj: TContent; CM: TContentManager);
begin
  SetContent(Obj, ContentArgs, CM);
end;

procedure TMIMEPart.SetContent(const Obj: TContent; const Args: TContentArgs;
  CM: TContentManager);
begin
  if CM = nil then
    CM := PolicyContentManager(Policy);
  CM.SetContent(Self, Obj, Args);
end;

procedure TMIMEPart.MakeMultipart(const Subtype: string;
  const Disallowed: array of string; const Boundary: TOptStr);
var
  Existing: string;
  I: Integer;
  Keep, PartHeaders: TFields;
  Part: TMIMEPart;
begin
  { it has parts already, so only some changes are allowed }
  if GetContentMaintype = 'multipart' then
  begin
    Existing := GetContentSubtype;
    if Existing = Subtype then
      raise EPyValueError.Create('Cannot convert ' + Existing + ' to ' +
        Subtype);
    for I := 0 to High(Disallowed) do
      if Existing = Disallowed[I] then
        raise EPyValueError.Create('Cannot convert ' + Existing + ' to ' +
          Subtype);
  end;
  { headers about the content go with the content }
  Keep := nil;
  PartHeaders := nil;
  for I := 0 to High(FHeaders) do
    if StartsWith(PyLower(FHeaders[I].Name), 'content-') then
    begin
      SetLength(PartHeaders, Length(PartHeaders) + 1);
      PartHeaders[High(PartHeaders)] := FHeaders[I];
    end
    else
    begin
      SetLength(Keep, Length(Keep) + 1);
      Keep[High(Keep)] := FHeaders[I];
    end;
  { the old content becomes the first part }
  if Length(PartHeaders) > 0 then
  begin
    { of the same class as this message }
    Part := TMIMEPart(TMessageClass(ClassType).Create(Policy));
    Part.FHeaders := PartHeaders;
    { part._payload = self._payload }
    { move the content over, with the parts it owns }
    Part.FPayloadKind := FPayloadKind;
    Part.FPayload := FPayload;
    Part.FParts := FParts;
    FParts := nil;
    FPayloadKind := pkNone;
    FPayload := '';
    SetPartsPayload;
    Attach(Part);
  end
  { there is no content to keep }
  else
  begin
    FParts.Free;
    FParts := nil;
    FPayload := '';
    FPayloadKind := pkNone;
    SetPartsPayload;
  end;
  { the other headers stay here }
  FHeaders := Keep;
  SetItem('Content-Type', FVStr('multipart/' + Subtype));
  if Boundary.Has then
    SetParam('boundary', Boundary.S);
end;

procedure TMIMEPart.MakeRelated(const Boundary: TOptStr);
begin
  { both of these can only hold a related part, not become one }
  MakeMultipart('related', ['alternative', 'mixed'], Boundary);
end;

procedure TMIMEPart.MakeRelated;
begin
  MakeRelated(ONone);
end;

procedure TMIMEPart.MakeAlternative(const Boundary: TOptStr);
begin
  MakeMultipart('alternative', ['mixed'], Boundary);
end;

procedure TMIMEPart.MakeAlternative;
begin
  MakeAlternative(ONone);
end;

procedure TMIMEPart.MakeMixed(const Boundary: TOptStr);
begin
  MakeMultipart('mixed', [], Boundary);
end;

procedure TMIMEPart.MakeMixed;
begin
  MakeMixed(ONone);
end;

procedure TMIMEPart.AddMultipart(const Subtype: string; const Obj: TContent;
  const Args: TContentArgs; const Disp: string; CM: TContentManager);
var
  Part: TMIMEPart;
begin
  { make it the right kind first }
  if (GetContentMaintype <> 'multipart') or
    (GetContentSubtype <> Subtype) then
  begin
    if Subtype = 'related' then
      MakeRelated
    else if Subtype = 'alternative' then
      MakeAlternative
    else
      MakeMixed;
  end;
  Part := TMIMEPart(TMessageClass(ClassType).Create(Policy));
  try
    Part.SetContent(Obj, Args, CM);
    { a handler or the caller may have set it already }
    if (Disp <> '') and not Part.Contains('content-disposition') then
      Part.SetItem('Content-Disposition', FVStr(Disp));
  { the new part belongs to nobody yet }
  except
    Part.Free;
    raise;
  end;
  Attach(Part);
end;

procedure TMIMEPart.AddRelated(const Obj: TContent; const Args: TContentArgs;
  CM: TContentManager);
begin
  AddMultipart('related', Obj, Args, 'inline', CM);
end;

procedure TMIMEPart.AddAlternative(const Obj: TContent;
  const Args: TContentArgs; CM: TContentManager);
begin
  AddMultipart('alternative', Obj, Args, '', CM);
end;

procedure TMIMEPart.AddAttachment(const Obj: TContent;
  const Args: TContentArgs; CM: TContentManager);
begin
  AddMultipart('mixed', Obj, Args, 'attachment', CM);
end;

procedure TMIMEPart.Clear;
begin
  FHeaders := nil;
  { no text and no parts }
  SetRawPayload(ONone);
end;

procedure TMIMEPart.ClearContent;
var
  Keep: TFields;
  I: Integer;
begin
  Keep := nil;
  for I := 0 to High(FHeaders) do
    { all headers about the content go away }
    if not StartsWith(PyLower(FHeaders[I].Name), 'content-') then
    begin
      SetLength(Keep, Length(Keep) + 1);
      Keep[High(Keep)] := FHeaders[I];
    end;
  FHeaders := Keep;
  SetRawPayload(ONone);
end;

class function TEmailMessage.PyClassName: string;
begin
  Result := 'EmailMessage';
end;

procedure TEmailMessage.SetContent(const Obj: TContent;
  const Args: TContentArgs; CM: TContentManager);
begin
  inherited SetContent(Obj, Args, CM);
  { the message as a whole needs this one }
  if not Contains('MIME-Version') then
    SetItem('MIME-Version', FVStr('1.0'));
end;

{ ==== policy.py ==== }

var
  { EmailPolicy.header_factory, the class attribute }
  ClassHeaderFactory: THeaderRegistry;

constructor TEmailPolicy.Create;
begin
  inherited Create;
  MessageFactory := TEmailMessage;
  Utf8 := False;
  { fold anew only what is too long }
  RefoldSource := 'long';
  ContentManager := raw_data_manager;
  { each policy made this way has its own }
  FHeaderFactory := THeaderRegistry.Create;
  NoteSet('header_factory');
end;

destructor TEmailPolicy.Destroy;
begin
  if FHeaderFactory <> nil then
    FHeaderFactory.Release;
  inherited Destroy;
end;

class function TEmailPolicy.PyClassName: string;
begin
  Result := 'EmailPolicy';
end;

function TEmailPolicy.HeaderFactory: THeaderRegistry;
begin
  { its own, or the one for all policies }
  if FHeaderFactory <> nil then
    Result := FHeaderFactory
  else
    Result := ClassHeaderFactory;
end;

procedure TEmailPolicy.SetHeaderFactory(Registry: THeaderRegistry);
begin
  { first take the new one, as it may be the same as the old one }
  Registry.AddRef;
  if FHeaderFactory <> nil then
    FHeaderFactory.Release;
  FHeaderFactory := Registry;
  NoteSet('header_factory');
end;

procedure TEmailPolicy.DelHeaderFactory;
var
  I, J: Integer;
begin
  { only its own can be taken away }
  if FHeaderFactory = nil then
    raise EPyAttributeError.Create('header_factory');
  FHeaderFactory.Release;
  FHeaderFactory := nil;
  { the name also leaves the list of names that were set }
  for I := 0 to High(FSetNames) do
    if FSetNames[I] = 'header_factory' then
    begin
      for J := I to High(FSetNames) - 1 do
        FSetNames[J] := FSetNames[J + 1];
      SetLength(FSetNames, Length(FSetNames) - 1);
      Break;
    end;
end;

procedure TEmailPolicy.SetContentManager(CM: TContentManager);
begin
  ContentManager := CM;
  NoteSet('content_manager');
end;

function TEmailPolicy.HasAttr(const Name: string): Boolean;
begin
  Result := inherited HasAttr(Name) or (Name = 'utf8') or
    (Name = 'refold_source') or (Name = 'header_factory') or
    (Name = 'content_manager');
end;

procedure TEmailPolicy.SetAttr(const Name, Value: string);
begin
  if Name = 'utf8' then
  begin
    Utf8 := ParseBoolArg(Name, Value);
    NoteSet(Name);
  end
  else if Name = 'refold_source' then
  begin
    RefoldSource := Value;
    NoteSet(Name);
  end
  { the value here is a text, but these are objects }
  else if (Name = 'header_factory') or (Name = 'content_manager') then
    raise EPyTypeError.Create(Name + ' takes an object; use Set' +
      'HeaderFactory or SetContentManager')
  else
    inherited SetAttr(Name, Value);
end;

function TEmailPolicy.AttrRepr(const Name: string): string;
begin
  if Name = 'utf8' then
    Result := PyBoolStr(Utf8)
  else if Name = 'refold_source' then
    Result := PythonReprStr(RefoldSource)
  else if Name = 'header_factory' then
    Result := '<email.headerregistry.HeaderRegistry object>'
  else if Name = 'content_manager' then
    Result := '<email.contentmanager.ContentManager object>'
  else
    Result := inherited AttrRepr(Name);
end;

procedure TEmailPolicy.CopyFrom(Src: TPolicy);
var
  E: TEmailPolicy;
begin
  inherited CopyFrom(Src);
  if Src is TEmailPolicy then
  begin
    E := TEmailPolicy(Src);
    Utf8 := E.Utf8;
    RefoldSource := E.RefoldSource;
    ContentManager := E.ContentManager;
    { both policies use the same one, so count it }
    if E.FHeaderFactory <> nil then
      E.FHeaderFactory.AddRef;
    if FHeaderFactory <> nil then
      FHeaderFactory.Release;
    FHeaderFactory := E.FHeaderFactory;
  end;
end;

function TEmailPolicy.GetUtf8: Boolean;
begin
  Result := Utf8;
end;

function TEmailPolicy.HeaderMaxCount(const Name: string): Integer;
begin
  { the class of the header knows }
  Result := HeaderFactory.GetItem(Name).MaxCount;
end;

function TEmailPolicy.HeaderSourceParse(
  const SourceLines: TStringArray): TField;
var
  P, I: Integer;
  Value: string;
begin
  P := Pos(':', SourceLines[0]);
  if P = 0 then
    raise EPyValueError.Create('not enough values to unpack (expected 2, ' +
      'got 1)');
  { the name stands before the colon }
  Result.Name := Copy(SourceLines[0], 1, P - 1);
  Value := Copy(SourceLines[0], P + 1, MaxInt);
  { the lines that go on, with their line ends }
  for I := 1 to High(SourceLines) do
    Value := Value + SourceLines[I];
  Value := StripChars(Value, ' '#9#13#10, True, False);
  Result.Value := FVStr(StripChars(Value, #13#10, False, True));
end;

function TEmailPolicy.HeaderStoreParse(const Name: string;
  const Value: TFieldValue): TField;
begin
  { a header with the same name is taken as it is }
  if (Value.V <> nil) and (Value.V.Obj is TBaseHeader) and
    (PyLower(TBaseHeader(Value.V.Obj).Name) = PyLower(Name)) then
    Exit(MakeField(Name, Value));
  { a line break would allow others to add headers }
  if FVIsStrLike(Value) and (Length(PySplitLines(FVText(Value))) > 1) then
    raise EPyValueError.Create('Header values may not contain linefeed or ' +
      'carriage return characters');
  Result := MakeField(Name, FVObj(HeaderFactory.Call(Name, Value)));
end;

{ ''.join(linesep_splitter.split(value)) }
function JoinLinesepSplit(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #10 then
      Inc(I)
    else if S[I] = #13 then
    { CR and LF together are one end }
    begin
      Inc(I);
      if (I <= Length(S)) and (S[I] = #10) then
        Inc(I);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

{ linesep_splitter.split(value) }
function LinesepSplit(const S: string): TStringArray;
var
  I, Start: Integer;

  procedure Add(const X: string);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := X;
  end;

begin
  Result := nil;
  I := 1;
  Start := 1;
  while I <= Length(S) do
  begin
    if S[I] = #10 then
    begin
      Add(Copy(S, Start, I - Start));
      Inc(I);
      Start := I;
    end
    { CR and LF together are one end }
    else if S[I] = #13 then
    begin
      Add(Copy(S, Start, I - Start));
      Inc(I);
      if (I <= Length(S)) and (S[I] = #10) then
        Inc(I);
      Start := I;
    end
    else
      Inc(I);
  end;
  { what follows the last end, perhaps nothing }
  Add(Copy(S, Start, MaxInt));
end;

function TEmailPolicy.HeaderFetchParse(const Name: string;
  const Value: TFieldValue): TFieldValue;
begin
  { a header made before }
  if (Value.V <> nil) and (Value.V.Obj is TBaseHeader) then
    Exit(Value);
  if not FVIsStr(Value) then
    raise EPyTypeError.Create('expected string or bytes-like object, got ''' +
      Value.V.Obj.PyTypeName + '''');
  { the text comes from a file, so it may have several lines }
  Result := FVObj(HeaderFactory.Call(Name, FVStr(JoinLinesepSplit(Value.S))));
end;

function IsAsciiStr(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) > 127 then
      Exit(False);
  Result := True;
end;

function TEmailPolicy.DoFold(const Name: string; const Value: TFieldValue;
  RefoldBinary: Boolean): string;
var
  MaxLen: Int64;
  Lines: TStringArray;
  Refold: Boolean;
  I: Integer;
  H: TBaseHeader;
  V: string;
begin
  { a header made before knows how to fold itself }
  if (Value.V <> nil) and (Value.V.Obj is TBaseHeader) then
    Exit(TBaseHeader(Value.V.Obj).Fold(Self));
  if not FVIsStr(Value) then
    raise EPyTypeError.Create('expected string or bytes-like object, got ''' +
      Value.V.Obj.PyTypeName + '''');
  V := Value.S;
  { no limit, or 0, means that lines may have any length }
  if MaxLineLength.Has and (MaxLineLength.V <> 0) then
    MaxLen := MaxLineLength.V
  else
    MaxLen := High(Int64);
  Lines := LinesepSplit(V);
  Refold := RefoldSource = 'all';
  { only if a line is too long }
  if (not Refold) and (RefoldSource = 'long') then
  begin
    if (Length(Lines) > 0) and
      { the first line also holds the name, a colon and a blank }
      (CpLen(Lines[0]) + CpLen(Name) + 2 > MaxLen) then
      Refold := True
    else
      for I := 1 to High(Lines) do
        if CpLen(Lines[I]) > MaxLen then
        begin
          Refold := True;
          Break;
        end;
  end;
  if not Refold then
  begin
    { such characters have to be encoded }
    if not Utf8 then
      Refold := not IsAsciiStr(V)
    else if RefoldBinary then
      Refold := HasSurrogates(V);
  end;
  if Refold then
  { a new header, only to write it }
  begin
    H := HeaderFactory.Call(Name, FVStr(JoinStr('', Lines)));
    try
      Exit(H.Fold(Self));
    finally
      H.Free;
    end;
  end;
  { write the lines as they came in }
  Result := Name + ': ' + JoinStr(Linesep, Lines) + Linesep;
end;

function TEmailPolicy.Fold(const Name: string;
  const Value: TFieldValue): string;
begin
  Result := DoFold(Name, Value, True);
end;

function TEmailPolicy.FoldBinary(const Name: string;
  const Value: TFieldValue): RawByteString;
var
  Folded: string;
begin
  { with 8 bits the bytes may stay as they are }
  Folded := DoFold(Name, Value, CteType = '7bit');
  if Utf8 then
    Result := EncodeStr(Folded, 'utf-8', 'surrogateescape')
  else
    Result := EncodeStr(Folded, 'ascii', 'surrogateescape');
end;

procedure InitPolicies;
begin
  ClassHeaderFactory := THeaderRegistry.Create;
  policy_default := TEmailPolicy.Create;
  { it then uses the one for all policies }
  policy_default.DelHeaderFactory;
  policy_strict := TEmailPolicy(policy_default.Clone(['raise_on_defect',
    'True']));
  policy_SMTP := TEmailPolicy(policy_default.Clone(['linesep', #13#10]));
  policy_HTTP := TEmailPolicy(policy_default.Clone(['linesep', #13#10,
    'max_line_length',
    'None']));
  policy_SMTPUTF8 := TEmailPolicy(policy_SMTP.Clone(['utf8', 'True']));
end;

procedure DonePolicies;
begin
  policy_SMTPUTF8.Free;
  policy_HTTP.Free;
  policy_SMTP.Free;
  policy_strict.Free;
  policy_default.Free;
  { last, as the policies use it }
  ClassHeaderFactory.Release;
end;



{ ==== mime/*.py ==== }

constructor TMIMEBase.CreateBase(const Maintype, Subtype: string;
  APolicy: TPolicy; const Params: array of THeaderParam);
begin
  Create(APolicy);
  AddHeader('Content-Type', OS(Maintype + '/' + Subtype), Params);
  SetItem('MIME-Version', FVStr('1.0'));
end;

class function TMIMEBase.PyClassName: string;
begin
  Result := 'MIMEBase';
end;

class function TMIMENonMultipart.PyClassName: string;
begin
  Result := 'MIMENonMultipart';
end;

procedure TMIMENonMultipart.Attach(Payload: TMessage);
begin
  { it was given away already, so free it before the error }
  Payload.Free;
  raise EMultipartConversionError.Create(
    'Cannot attach additional subparts to non-multipart/*');
end;

constructor TMIMEMultipart.CreateMultipart(const Subtype: string;
  const Boundary: TOptStr; const Subparts: array of TMessage;
  APolicy: TPolicy; const Params: array of THeaderParam);
var
  I: Integer;
begin
  CreateBase('multipart', Subtype, APolicy, Params);
  { it holds parts, even if there are none }
  SetRawPayload(ONone);
  SetPartsPayload;
  for I := 0 to High(Subparts) do
    Attach(Subparts[I]);
  if Boundary.Has and (Boundary.S <> '') then
    SetBoundary(Boundary.S);
end;

constructor TMIMEMultipart.CreateMultipart(const Subtype: string);
begin
  CreateMultipart(Subtype, ONone, [], nil, []);
end;

class function TMIMEMultipart.PyClassName: string;
begin
  Result := 'MIMEMultipart';
end;

constructor TMIMEText.CreateText(const Text: string; const Subtype: string;
  const Charset: TOptStr; APolicy: TPolicy);
var
  Cs: string;
begin
  if Charset.Has then
    Cs := Charset.S
  { the smallest character set that can hold the text }
  else if CanEncode(Text, 'us-ascii') then
    Cs := 'us-ascii'
  else
    Cs := 'utf-8';
  CreateBase('text', Subtype, APolicy, [HP('charset', Cs)]);
  SetPayload(OS(Text), Cs);
end;

constructor TMIMEText.CreateText(const Text: string; const Subtype: string);
begin
  CreateText(Text, Subtype, ONone, nil);
end;

class function TMIMEText.PyClassName: string;
begin
  Result := 'MIMEText';
end;

function BytesAt(const B: RawByteString; From, Upto: Integer): RawByteString;
begin
  { counts from 0, and leaves out the last one, like a slice in Python }
  Result := Copy(B, From + 1, Upto - From);
end;

function ImageWhat(const Data: RawByteString): TOptStr;
var
  H: RawByteString;
begin
  { known bytes at the begin of the file }
  H := Data;
  if (BytesAt(H, 6, 10) = 'JFIF') or (BytesAt(H, 6, 10) = 'Exif') then
    Exit(OS('jpeg'));
  { some JPEG files have no name in them }
  if BytesAt(H, 0, 4) = #$ff#$d8#$ff#$db then
    Exit(OS('jpeg'));
  if StartsWith(H, #$89'PNG'#13#10#$1a#10) then
    Exit(OS('png'));
  if (BytesAt(H, 0, 6) = 'GIF87a') or (BytesAt(H, 0, 6) = 'GIF89a') then
    Exit(OS('gif'));
  if (BytesAt(H, 0, 2) = 'MM') or (BytesAt(H, 0, 2) = 'II') then
    Exit(OS('tiff'));
  if StartsWith(H, #$01#$da) then
    Exit(OS('rgb'));
  { a letter, a digit and white space }
  if (Length(H) >= 3) and (H[1] = 'P') and (H[3] in [' ', #9, #10, #13]) then
  begin
    if H[2] in ['1', '4'] then
      Exit(OS('pbm'));
    if H[2] in ['2', '5'] then
      Exit(OS('pgm'));
    if H[2] in ['3', '6'] then
      Exit(OS('ppm'));
  end;
  if StartsWith(H, 'Y'#$a6'j'#$95) then
    Exit(OS('rast'));
  if StartsWith(H, '#define ') then
    Exit(OS('xbm'));
  if StartsWith(H, 'BM') then
    Exit(OS('bmp'));
  if StartsWith(H, 'RIFF') and (BytesAt(H, 8, 12) = 'WEBP') then
    Exit(OS('webp'));
  if StartsWith(H, 'v/1'#$01) then
    Exit(OS('exr'));
  Result := ONone;
end;

function AudioWhat(const Data: RawByteString): TOptStr;
var
  H: RawByteString;
begin
  { the begin is enough }
  H := Copy(Data, 1, 512);
  if StartsWith(H, 'FORM') and ((BytesAt(H, 8, 12) = 'AIFC') or
    (BytesAt(H, 8, 12) = 'AIFF')) then
    Exit(OS('x-aiff'));
  if StartsWith(H, '.snd') then
    Exit(OS('basic'));
  if StartsWith(H, 'RIFF') and (BytesAt(H, 8, 12) = 'WAVE') and
    (BytesAt(H, 12, 16) = 'fmt ') then
    Exit(OS('x-wav'));
  Result := ONone;
end;

constructor TMIMEImage.CreateImage(const ImageData: RawByteString;
  const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
  const Params: array of THeaderParam);
var
  St: TOptStr;
begin
  if Subtype.Has then
    St := Subtype
  else
    St := ImageWhat(ImageData);
  if not St.Has then
    raise EPyTypeError.Create('Could not guess image MIME subtype');
  CreateBase('image', St.S, APolicy, Params);
  SetPayloadBytes(ImageData);
  { Base64 unless the caller has another way }
  if Encoder = nil then
    Encoder := @EncodeBase64;
  Encoder(Self);
end;

constructor TMIMEImage.CreateImage(const ImageData: RawByteString);
begin
  CreateImage(ImageData, ONone, nil, nil, []);
end;

class function TMIMEImage.PyClassName: string;
begin
  Result := 'MIMEImage';
end;

constructor TMIMEAudio.CreateAudio(const AudioData: RawByteString;
  const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
  const Params: array of THeaderParam);
var
  St: TOptStr;
begin
  St := Subtype;
  if not St.Has then
    St := AudioWhat(AudioData);
  if not St.Has then
    raise EPyTypeError.Create('Could not find audio MIME subtype');
  CreateBase('audio', St.S, APolicy, Params);
  SetPayloadBytes(AudioData);
  if Encoder = nil then
    Encoder := @EncodeBase64;
  Encoder(Self);
end;

constructor TMIMEAudio.CreateAudio(const AudioData: RawByteString);
begin
  CreateAudio(AudioData, ONone, nil, nil, []);
end;

class function TMIMEAudio.PyClassName: string;
begin
  Result := 'MIMEAudio';
end;

constructor TMIMEApplication.CreateApplication(const Data: RawByteString;
  const Subtype: TOptStr; Encoder: TEncoder; APolicy: TPolicy;
  const Params: array of THeaderParam);
begin
  if not Subtype.Has then
    { Python allows no missing type here }
    raise EPyTypeError.Create('Invalid application MIME subtype');
  CreateBase('application', Subtype.S, APolicy, Params);
  SetPayloadBytes(Data);
  if Encoder = nil then
    Encoder := @EncodeBase64;
  Encoder(Self);
end;

constructor TMIMEApplication.CreateApplication(const Data: RawByteString;
  const Subtype: string);
begin
  CreateApplication(Data, OS(Subtype), nil, nil, []);
end;

class function TMIMEApplication.PyClassName: string;
begin
  Result := 'MIMEApplication';
end;

constructor TMIMEMessage.CreateMessage(Msg: TMessage; const Subtype: string;
  APolicy: TPolicy);
begin
  CreateBase('message', Subtype, APolicy, []);
  if Msg = nil then
    raise EPyTypeError.Create('Argument is not an instance of Message');
  { Message.attach(self, _msg) }
  { past the check of the class above, which refuses parts }
  DoAttach(Msg);
  SetDefaultType('message/rfc822');
end;

class function TMIMEMessage.PyClassName: string;
begin
  Result := 'MIMEMessage';
end;



{ the order matters: tokens before the policies that use them }
initialization
  InitCharsets;
  InitQuopri;
  USASCII := TCharset.Create('us-ascii');
  UTF8 := TCharset.Create('utf-8');
  compat32 := TCompat32.Create;
  DOT := TValueTerminal.CreateText('.', 'dot');
  ListSeparator := TValueTerminal.CreateText(',', 'list-separator');
  ListSeparator.SetAsEwAllowed(False);
  ListSeparator.SetSyntacticBreak(False);
  RouteComponentMarker := TValueTerminal.CreateText('@', 'route-component-marker');
  InitRawDataManager;
  InitPolicies;

{ the policies first, as they use the others }
finalization
  DonePolicies;
  raw_data_manager.Free;
  DOT.Free;
  ListSeparator.Free;
  RouteComponentMarker.Free;
  compat32.Free;
  USASCII.Free;
  UTF8.Free;
  ALIASES.Free;
  CODEC_MAP.Free;
  CODEC_NONE.Free;
end.
