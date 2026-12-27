unit UrlRequest;

{ UrlRequest - Free Pascal port of Python's urllib.request.

  Translated from CPython Lib/urllib/request.py, with Lib/urllib/error.py
  and Lib/urllib/response.py (v3.12.13), per the Python_to_Pascal doctrine.
  See NOTICE.md for attribution and the change summary (PSF-2.0; full
  license text in LICENSE-PSF.txt). urllib.parse is the unit UrlParser.

    Resp := UrlOpen('https://www.python.org/');
    try
      WriteLn(Resp.Code, ' ', Resp.GetHeader('Content-Type'));
      Page := Resp.ReadText;
    finally
      Resp.Free;
    end;

  A TUrlRequest carries the method, headers and data. An opener
  (TOpenerDirector, from BuildOpener) does the work with its handlers, for
  http, https, ftp, file and data, redirects, proxies, and basic and digest
  logins.

  Adaptations:
  - In Python an opener finds the methods of a handler by their names. Here
    a handler lists them in its method Declare:
      http_open              AddOpen('http', @HttpOpen)
      http_request           AddRequest('http', @HttpRequest)
      http_response          AddResponse('http', @HttpResponse)
      http_error_404         AddError(404, @HttpError404)
      http_error_default     AddError(ErrorDefault, @HttpErrorDefault)
      default_open           AddOpen('default', ...), and 'unknown'
    None is nil: the next handler is asked.
  - Every response is a TUrlResponse, whose Fp is the THTTPResponse of
    http.client for http and https. The caller frees it, and a request that
    the caller has made. A processor that returns another response than it
    was given leaves freeing the old one to the opener.
  - An opener frees its handlers. InstallOpener hands the opener over. A
    password manager and an SSL context stay the caller's.
  - EURLError.Reason is a text. If it was an exception in Python,
    ReasonName is the name of that one and ReasonErrno its errno.
  - EHTTPError owns its response, Fp. It is not a stream itself: read
    from Fp.
  - Data is a THTTPBody of HttpClient: BytesBody, FileBody, ChunksBody.
    The deprecated arguments cafile, capath and cadefault are left out; use
    an SSL context.
  - HTTPCookieProcessor takes a TCookieJarBase, which has the two methods
    that it calls. The jars of the unit CookieJar descend from it; there is
    no jar of its own without one.
  - The SSL context of an HTTPS handler is made at the first use, so
    programs without OpenSSL can use http.
  - The audit event urllib.Request has the headers as the repr() of their
    dict. On macOS, proxies come from the environment
    only, not from the system settings.
  - URLopener and FancyURLopener, which are deprecated and gone in Python
    3.14, are TUrlOpener and TFancyUrlOpener. What getattr() finds there by
    the name (open_http, http_error_404) is asked of OpenMethod and
    ErrorMethod. A data: URL gives a text there; here it is in UTF-8.
  - Left out: request handlers written for other protocols' errors
    (ftp_error and such), which no handler of the module has. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl, HttpClient,
  Ftplib, Re;

const
  { for AddError }
  ErrorDefault = -1;
  { None as a realm }
  RealmNone = #0;

type
  { a dict of str: it keeps the order, and its keys are case-sensitive }
  TUrlDict = record
  private
    FKeys, FValues: TStringArray;
    function GetCount: Integer;
    function IndexOf(const Key: string): Integer;
  public
    procedure SetItem(const Key, Value: string);
    { get(key): False for None }
    function TryGet(const Key: string; out Value: string): Boolean;
    function Get(const Key: string; const Default: string = ''): string;
    function Contains(const Key: string): Boolean;
    { pop(key, None) }
    procedure Remove(const Key: string);
    function KeyAt(I: Integer): string;
    function ValueAt(I: Integer): string;
    property Count: Integer read GetCount;
  end;

  TUrlResponse = class;

  { ---- urllib.error ---- }

  EURLError = class(EPyOSError)
  public
    Reason: string;
    { of an exception as the reason: its Python name, '' for a text }
    ReasonName: string;
    { and its errno, 0 without one }
    ReasonErrno: Integer;
    constructor Create(const AReason: string);
    { URLError(exc) }
    constructor CreateFrom(E: Exception);
    function PyName: string; override;
    function Repr: string;
  end;

  EHTTPError = class(EURLError)
  public
    Url: string;
    Code: Integer;
    { the reason phrase; also in Reason }
    Msg: string;
    { hdrs; a copy that this owns }
    Headers: THTTPMessage;
    { the response, never nil }
    Fp: TUrlResponse;
    { takes over AFp, which may be nil for None }
    constructor Create(const AUrl: string; ACode: Integer;
      const AMsg: string; AHeaders: THTTPMessage; AFp: TUrlResponse);
    destructor Destroy; override;
    function PyName: string; override;
    function Repr: string;
  end;

  { urlretrieve got less than the server said it would send. SavedAs is the
    file with what came. }
  EContentTooShortError = class(EURLError)
  public
    SavedAs: string;
    constructor Create(const AMsg, AFileName: string);
    function PyName: string; override;
  end;

  { ---- urllib.response ---- }

  TCloseHook = procedure of object;

  { addinfourl: a stream with headers and a URL. It owns both. }
  TUrlResponse = class(TBufferedIOBase)
  private
    FFp: TBinaryIOBase;
    FHeaders, FOwnHeaders: THTTPMessage;
    FUrl, FMsg: string;
    FCode: Integer;
    FHook: TCloseHook;
    FKeep: IInterface;
    function GetHttp: THTTPResponse;
  protected
    function GetClosed: Boolean; override;
  public
    { ACode -1 stands for None }
    constructor Create(AFp: TBinaryIOBase; AHeaders: THTTPMessage;
      const AUrl: string; ACode: Integer = -1);
    { the response of an http request }
    constructor CreateHttp(AFp: THTTPResponse; const AUrl: string);
    destructor Destroy; override;
    { addclosehook: Hook runs once, when this is closed. Keep holds the
      object that it belongs to, if that is an interfaced one. }
    procedure SetCloseHook(Hook: TCloseHook; const Keep: IInterface = nil);
    function PyClass: string; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function HasRead1: Boolean; override;
    function HasPeek: Boolean; override;
    function Peek(Size: Int64 = -1): TByteArray; override;
    function Readable: Boolean; override;
    function Fileno: PtrInt; override;
    procedure Close; override;
    { the rest of the data as a text in the charset of the Content-Type, or
      in UTF-8 (a Pascal addition) }
    function ReadText(const Errors: string = 'strict'): string;
    { info() }
    function Info: THTTPMessage;
    function GetUrl: string;
    function GetCode: Integer;
    { headers.get(name, default) }
    function GetHeader(const HName: string; const Default: string = ''):
      string;
    property Fp: TBinaryIOBase read FFp;
    { Fp if it is of http.client, else nil }
    property Http: THTTPResponse read GetHttp;
    property Headers: THTTPMessage read FHeaders;
    property Url: string read FUrl;
    property Code: Integer read FCode;
    property Status: Integer read FCode;
    { the reason phrase }
    property Msg: string read FMsg;
  end;

  { ---- urllib.request ---- }

  { counts the visits to each URL of a chain of redirects }
  TRedirects = class
  private
    FUrls: TStringArray;
    FCounts: TIntArray;
    function CountOf(const Url: string): Integer;
    procedure Visit(const Url: string);
  end;

  { Request }
  TUrlRequest = class
  private
    FFullUrl, FFragment: string;
    FHeaders, FUnredirected: TUrlDict;
    FData: THTTPBody;
    FMethod: string;
    FKind, FHost, FSelector, FTunnelHost, FOriginReqHost: string;
    FTimeout: Double;
    FRedirects, FOwnRedirects: TRedirects;
    procedure SetFullUrl(const AUrl: string);
    function ReadFullUrl: string;
    procedure SetData(const AData: THTTPBody);
  public
    Unverifiable: Boolean;
    constructor Create(const AUrl: string; const AMethod: string = '');
    constructor Create(const AUrl: string; const AData: THTTPBody;
      const AMethod: string = '');
    constructor Create(const AUrl: string; const AData: THTTPBody;
      const AHeaders: TUrlDict; const AOriginReqHost: string;
      AUnverifiable: Boolean; const AMethod: string);
    destructor Destroy; override;
    { the method, or POST with data and GET without }
    function GetMethod: string;
    function GetFullUrl: string;
    procedure SetProxy(const AHost, AKind: string);
    function HasProxy: Boolean;
    { a name is stored with a capital letter first and small ones after }
    procedure AddHeader(const Key, Val: string);
    { not added to a redirected request }
    procedure AddUnredirectedHeader(const Key, Val: string);
    { these three take the name as it is stored, such as Content-type }
    function HasHeader(const Name: string): Boolean;
    function TryGetHeader(const Name: string; out Value: string): Boolean;
    function GetHeader(const Name: string; const Default: string = ''):
      string;
    procedure RemoveHeader(const Name: string);
    function HeaderItems: TUrlDict;
    function HasData: Boolean;
    property FullUrl: string read ReadFullUrl write SetFullUrl;
    property Fragment: string read FFragment;
    { type }
    property Kind: string read FKind write FKind;
    property Host: string read FHost write FHost;
    property Selector: string read FSelector write FSelector;
    { _tunnel_host }
    property TunnelHost: string read FTunnelHost;
    property OriginReqHost: string read FOriginReqHost;
    property Headers: TUrlDict read FHeaders;
    property UnredirectedHdrs: TUrlDict read FUnredirected;
    { setting other data removes a Content-length }
    property Data: THTTPBody read FData write SetData;
    { '' for GET or POST }
    property Method: string read FMethod write FMethod;
    { set by the opener }
    property Timeout: Double read FTimeout write FTimeout;
  end;

  TOpenerDirector = class;
  TBaseHandler = class;

  TOpenMethod = function(Req: TUrlRequest): TUrlResponse of object;
  TRequestMethod = function(Req: TUrlRequest): TUrlRequest of object;
  TResponseMethod = function(Req: TUrlRequest; Resp: TUrlResponse):
    TUrlResponse of object;
  TErrorMethod = function(Req: TUrlRequest; Resp: TUrlResponse;
    Code: Integer; const Msg: string; Headers: THTTPMessage): TUrlResponse
    of object;

  TMethodKind = (mkOpen, mkRequest, mkResponse, mkError);

  THandlerMethod = record
    Handler: TBaseHandler;
    Kind: TMethodKind;
    Protocol: string;
    Code: Integer;
    Open: TOpenMethod;
    Request: TRequestMethod;
    Response: TResponseMethod;
    Error: TErrorMethod;
  end;
  THandlerMethods = array of THandlerMethod;

  { BaseHandler }
  TBaseHandler = class
  private
    FParent: TOpenerDirector;
    FMethods: THandlerMethods;
    FOrder: Integer;
    procedure Add(var M: THandlerMethod);
  protected
    { calls AddOpen and the others for the methods that the opener may
      call. A subclass calls the inherited one as well. }
    procedure Declare; virtual;
    procedure AddOpen(const Protocol: string; Method: TOpenMethod);
    procedure AddRequest(const Protocol: string; Method: TRequestMethod);
    procedure AddResponse(const Protocol: string; Method: TResponseMethod);
    procedure AddError(Code: Integer; Method: TErrorMethod);
  public
    constructor Create;
    procedure AddParent(AParent: TOpenerDirector); virtual;
    property Parent: TOpenerDirector read FParent;
    { handler_order: a lower one comes first; 500 if not set }
    property HandlerOrder: Integer read FOrder write FOrder;
  end;
  THandlerClass = class of TBaseHandler;
  THandlerArray = array of TBaseHandler;

  { OpenerDirector }
  TOpenerDirector = class
  private
    FHandlers: THandlerArray;
    { those without a method, such as a TProxyHandler without proxies: they
      are only here to be freed }
    FIdle: THandlerArray;
    { sorted by the order of their handlers }
    FMethods: THandlerMethods;
    function CallOpen(const Protocol: string; Req: TUrlRequest):
      TUrlResponse;
    function InnerOpen(Req: TUrlRequest): TUrlResponse;
  public
    { the headers that a request gets unless it has them }
    AddHeaders: TUrlDict;
    constructor Create;
    destructor Destroy; override;
    { takes over the handler }
    procedure AddHandler(Handler: TBaseHandler);
    { nil if no handler could open it }
    function Open(Req: TUrlRequest; const Timeout: Double =
      TimeoutDefault): TUrlResponse;
    function Open(const Url: string; const Timeout: Double =
      TimeoutDefault): TUrlResponse;
    function Open(const Url: string; const Data: THTTPBody;
      const Timeout: Double = TimeoutDefault): TUrlResponse;
    { error('http', ...) }
    function Error(Req: TUrlRequest; Resp: TUrlResponse; Code: Integer;
      const Msg: string; Headers: THTTPMessage): TUrlResponse;
    property Handlers: THandlerArray read FHandlers;
  end;

  { HTTPErrorProcessor }
  THTTPErrorProcessor = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
      TUrlResponse; virtual;
  end;

  { HTTPDefaultErrorHandler }
  THTTPDefaultErrorHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function HttpErrorDefault(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse; virtual;
  end;

  { HTTPRedirectHandler }
  THTTPRedirectHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    { maximum number of redirections to any single URL, and in total }
    MaxRepeats, MaxRedirections: Integer;
    constructor Create;
    { a new request, which the caller frees, or nil if another handler
      might be able to; HTTPError if no one should try }
    function RedirectRequest(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage;
      const NewUrl: string): TUrlRequest; virtual;
    { also for 301, 303, 307 and 308 }
    function HttpError302(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse; virtual;
  end;

  { ProxyHandler }
  TProxyHandler = class(TBaseHandler)
  private
    FProxies: TUrlDict;
    FOpeners: array of TObject;
  protected
    procedure Declare; override;
  public
    { the proxies of GetProxies }
    constructor Create;
    constructor Create(const AProxies: TUrlDict);
    destructor Destroy; override;
    function ProxyOpen(Req: TUrlRequest; const Proxy, AKind: string):
      TUrlResponse; virtual;
    property Proxies: TUrlDict read FProxies;
  end;

  { an authority and a path }
  TReducedUri = record
    Authority, Path: string;
  end;
  TReducedUris = array of TReducedUri;

  TPasswordEntry = record
    Realm: string;
    Uris: TReducedUris;
    User, Passwd: string;
  end;

  { HTTPPasswordMgr }
  TPasswordMgr = class
  private
    FEntries: array of TPasswordEntry;
  public
    { Realm can be RealmNone }
    procedure AddPassword(const Realm, Uri, User, Passwd: string);
    procedure AddPassword(const Realm: string; const Uris: array of string;
      const User, Passwd: string); virtual;
    { False for (None, None) }
    function FindUserPassword(const Realm, AuthUri: string; out User,
      Passwd: string): Boolean; virtual;
    function ReduceUri(const Uri: string; DefaultPort: Boolean = True):
      TReducedUri;
    function IsSubUri(const Base, Test: TReducedUri): Boolean;
  end;

  { HTTPPasswordMgrWithDefaultRealm }
  TPasswordMgrWithDefaultRealm = class(TPasswordMgr)
  public
    function FindUserPassword(const Realm, AuthUri: string; out User,
      Passwd: string): Boolean; override;
  end;

  { HTTPPasswordMgrWithPriorAuth }
  TPasswordMgrWithPriorAuth = class(TPasswordMgrWithDefaultRealm)
  private
    FUris: TReducedUris;
    FFlags: array of Boolean;
  public
    procedure AddPassword(const Realm: string; const Uris: array of string;
      const User, Passwd: string); override;
    procedure AddPassword(const Realm: string; const Uris: array of string;
      const User, Passwd: string; IsAuth: Boolean);
    procedure UpdateAuthenticated(const Uris: array of string;
      IsAuth: Boolean = False);
    function IsAuthenticated(const AuthUri: string): Boolean;
  end;

  { what the four login handlers share }
  TAuthHandler = class(TBaseHandler)
  private
    FPasswd, FOwnPasswd: TPasswordMgr;
    FAuthHeader: string;
  public
    { nil for a new TPasswordMgr }
    constructor Create(APasswd: TPasswordMgr = nil);
    destructor Destroy; override;
    procedure AddPassword(const Realm, Uri, User, Passwd: string);
    property Passwd: TPasswordMgr read FPasswd;
    { auth_header }
    property AuthHeader: string read FAuthHeader write FAuthHeader;
  end;

  { AbstractBasicAuthHandler }
  TAbstractBasicAuthHandler = class(TAuthHandler)
  protected
    procedure Declare; override;
  public
    function HttpErrorAuthReqed(const AuthReq, Host: string;
      Req: TUrlRequest; Headers: THTTPMessage): TUrlResponse;
    function RetryHttpBasicAuth(const Host: string; Req: TUrlRequest;
      const Realm: string): TUrlResponse;
    function HttpRequest(Req: TUrlRequest): TUrlRequest;
    function HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
      TUrlResponse;
  end;

  THTTPBasicAuthHandler = class(TAbstractBasicAuthHandler)
  protected
    procedure Declare; override;
  public
    constructor Create(APasswd: TPasswordMgr = nil);
    function HttpError401(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
  end;

  TProxyBasicAuthHandler = class(TAbstractBasicAuthHandler)
  protected
    procedure Declare; override;
  public
    constructor Create(APasswd: TPasswordMgr = nil);
    function HttpError407(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
  end;

  { AbstractDigestAuthHandler }
  TAbstractDigestAuthHandler = class(TAuthHandler)
  private
    FRetried, FNonceCount: Integer;
    FLastNonce: string;
    FHasLastNonce: Boolean;
  public
    procedure ResetRetryCount;
    function HttpErrorAuthReqed(const AHeader, Host: string;
      Req: TUrlRequest; Headers: THTTPMessage): TUrlResponse;
    function RetryHttpDigestAuth(Req: TUrlRequest; const Auth: string):
      TUrlResponse;
    function GetCNonce(const Nonce: string): string; virtual;
    { '' for None }
    function GetAuthorization(Req: TUrlRequest; const Chal: TUrlDict):
      string;
  end;

  THTTPDigestAuthHandler = class(TAbstractDigestAuthHandler)
  protected
    procedure Declare; override;
  public
    constructor Create(APasswd: TPasswordMgr = nil);
    function HttpError401(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
  end;

  TProxyDigestAuthHandler = class(TAbstractDigestAuthHandler)
  protected
    procedure Declare; override;
  public
    constructor Create(APasswd: TPasswordMgr = nil);
    function HttpError407(Req: TUrlRequest; Resp: TUrlResponse;
      Code: Integer; const Msg: string; Headers: THTTPMessage):
      TUrlResponse;
  end;

  { AbstractHTTPHandler }
  TAbstractHTTPHandler = class(TBaseHandler)
  private
    FDebugLevel: Integer;
    FOnDebug: THTTPDebugEvent;
  protected
    { http_class(host, timeout) }
    function NewConnection(const Host: string; const Timeout: Double):
      THTTPConnection; virtual; abstract;
  public
    constructor Create(ADebugLevel: Integer = 0);
    { do_request_ }
    function DoRequest(Req: TUrlRequest): TUrlRequest;
    function DoOpen(Req: TUrlRequest): TUrlResponse;
    { set_http_debuglevel }
    property DebugLevel: Integer read FDebugLevel write FDebugLevel;
    { gets the debug output instead of the standard output }
    property OnDebug: THTTPDebugEvent read FOnDebug write FOnDebug;
  end;

  THTTPHandler = class(TAbstractHTTPHandler)
  protected
    procedure Declare; override;
    function NewConnection(const Host: string; const Timeout: Double):
      THTTPConnection; override;
  public
    function HttpOpen(Req: TUrlRequest): TUrlResponse;
  end;

  THTTPSHandler = class(TAbstractHTTPHandler)
  private
    FContext, FOwnContext: TSSLContext;
  protected
    procedure Declare; override;
    function NewConnection(const Host: string; const Timeout: Double):
      THTTPConnection; override;
  public
    { nil for the default context }
    constructor Create(AContext: TSSLContext = nil;
      ADebugLevel: Integer = 0);
    destructor Destroy; override;
    function HttpsOpen(Req: TUrlRequest): TUrlResponse;
  end;

  { what HTTPCookieProcessor needs of a cookie jar }
  TCookieJarBase = class
  public
    procedure AddCookieHeader(Req: TUrlRequest); virtual; abstract;
    procedure ExtractCookies(Resp: TUrlResponse; Req: TUrlRequest); virtual;
      abstract;
  end;

  { HTTPCookieProcessor. The jar stays the caller's. }
  THTTPCookieProcessor = class(TBaseHandler)
  private
    FCookieJar: TCookieJarBase;
  protected
    procedure Declare; override;
  public
    constructor Create(ACookieJar: TCookieJarBase);
    function HttpRequest(Req: TUrlRequest): TUrlRequest;
    function HttpResponse(Req: TUrlRequest; Resp: TUrlResponse):
      TUrlResponse;
    property CookieJar: TCookieJarBase read FCookieJar;
  end;

  TUnknownHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function UnknownOpen(Req: TUrlRequest): TUrlResponse;
  end;

  TFileHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function FileOpen(Req: TUrlRequest): TUrlResponse;
    function OpenLocalFile(Req: TUrlRequest): TUrlResponse;
    { the addresses of this computer }
    function GetNames: TStringArray;
  end;

  { ftpwrapper: a connection, which ends with the last file if it is not to
    be kept }
  IFtpWrapper = interface
    { the data, for the caller to free after FileClose. Len is -1 if it is
      not known. }
    function RetrFile(const FileName, Kind: string; out Len: Int64):
      TBinaryIOBase;
    procedure FileClose;
    procedure CloseConnection;
    function FileCloser: TCloseHook;
  end;

  TFTPHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function FtpOpen(Req: TUrlRequest): TUrlResponse;
    function ConnectFtp(const User, Passwd, Host: string; Port: Integer;
      const Dirs: TStringArray; const Timeout: Double): IFtpWrapper; virtual;
  end;

  TFtpCacheEntry = record
    Key: string;
    Conn: IFtpWrapper;
    Until_: Double;
  end;

  TCacheFTPHandler = class(TFTPHandler)
  private
    FCache: array of TFtpCacheEntry;
    FSoonest, FDelay: Double;
    FMaxConns: Integer;
    procedure Drop(I: Integer);
    procedure FindSoonest;
    procedure CheckCache;
    function GetCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function ConnectFtp(const User, Passwd, Host: string; Port: Integer;
      const Dirs: TStringArray; const Timeout: Double): IFtpWrapper;
      override;
    { how long a connection is kept, in seconds }
    procedure SetTimeout(const T: Double);
    procedure SetMaxConns(M: Integer);
    procedure ClearCache;
    property Count: Integer read GetCount;
  end;

  TDataHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
  public
    function DataOpen(Req: TUrlRequest): TUrlResponse;
  end;

  { reporthook: blocks so far, the size of one, and the size of all or -1 }
  TReportHook = procedure(BlockNum: Integer; BlockSize, TotalSize: Int64) of
    object;

  { ---- URLopener ---- }

  { what the open methods of an opener get: the URL without its type, or
    (host, fullurl) when a proxy is asked }
  TOpenerUrl = record
    IsProxy: Boolean;
    { the proxy; HasHost is False for None }
    HasHost: Boolean;
    Host: string;
    { the rest of the URL, or all of it for a proxy }
    Url: string;
  end;
  TOpenerMethod = function(const Url: TOpenerUrl; const Data: THTTPBody):
    TUrlResponse of object;
  { Fp gives what the server sends after the headers. It belongs to the
    opener, unless the method returns a response made from it. }
  TOpenerErrorMethod = function(const Url: string; Fp: TBinaryIOBase;
    ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
    const Data: THTTPBody): TUrlResponse of object;

  { the connections of open_ftp, for more files of the same folder }
  TFtpCache = class
  private
    FKeys: TStringArray;
    FConns: array of IFtpWrapper;
    procedure Drop(I: Integer);
    function GetCount: Integer;
  public
    destructor Destroy; override;
    { closes the connections }
    procedure Clear;
    property Count: Integer read GetCount;
  end;

  { URLopener: deprecated in Python since 3.3; UrlOpen is better }
  TUrlOpener = class
  private
    FTempFiles: TStringArray;
    FCacheUrls, FCacheFiles: TStringArray;
    FCacheHeaders: array of THTTPMessage;
    FKind: string;
    procedure Init;
    function CacheIndex(const Url: string): Integer;
    function OpenRest(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse;
    function OpenGenericHttp(Secure: Boolean; const Url: TOpenerUrl;
      const Data: THTTPBody): TUrlResponse;
    procedure SplitGenericUrl(const Url: TOpenerUrl; out Host, Selector,
      Rest, RealHost, Auth, ProxyAuth: string);
  protected
    { getattr(self, 'open_' + type): nil if this type is not known. A
      subclass that adds a type answers for it, and calls the inherited
      method for the others. '-' in a type is '_' here. }
    function OpenMethod(const AType: string): TOpenerMethod; virtual;
    { getattr(self, 'http_error_404') and so on: nil without a method }
    function ErrorMethod(ErrCode: Integer): TOpenerErrorMethod; virtual;
    { the name that the warning of the constructor shows }
    function StyleName: string; virtual;
    { _https_connection }
    function HttpsConnection(const Host: string): THTTPConnection; virtual;
  public
    { type -> URL of the proxy }
    Proxies: TUrlDict;
    KeyFile, CertFile: string;
    { addheaders: a later one replaces one of the same name }
    AddHeaders: TUrlDict;
    { tempcache is a dict: Retrieve remembers its files }
    UseTempCache: Boolean;
    { shared by all openers, unless another one is set; the caller frees
      that }
    FtpCache: TFtpCache;
    constructor Create;
    constructor Create(const AProxies: TUrlDict;
      const AKeyFile: string = ''; const ACertFile: string = '');
    destructor Destroy; override;
    procedure Close;
    { deletes the temporary files of Retrieve }
    procedure Cleanup;
    procedure AddHeader(const Name, Value: string);
    { the caller frees the response }
    function Open(const FullUrl: string): TUrlResponse;
    function Open(const FullUrl: string; const Data: THTTPBody):
      TUrlResponse; virtual;
    function OpenUnknown(const FullUrl: string; const Data: THTTPBody):
      TUrlResponse; virtual;
    function OpenUnknownProxy(const Proxy, FullUrl: string;
      const Data: THTTPBody): TUrlResponse; virtual;
    { the name of the file with the data; without FileName that is a
      temporary one, or for a file: URL the file itself. The caller frees
      Headers. }
    function Retrieve(const Url, FileName: string; ReportHook: TReportHook;
      const Data: THTTPBody; out Headers: THTTPMessage): string;
    function Retrieve(const Url: string; const FileName: string = '';
      ReportHook: TReportHook = nil): string;
    function OpenHttp(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse; virtual;
    function OpenHttps(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse; virtual;
    function OpenFile(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse; virtual;
    function OpenLocalFile(const Url: string): TUrlResponse; virtual;
    function OpenFtp(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse; virtual;
    { the response holds the headers and the data, as a text }
    function OpenData(const Url: TOpenerUrl; const Data: THTTPBody):
      TUrlResponse; virtual;
    { calls the method for this code, or HttpErrorDefault }
    function HttpError(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    { raises EHTTPError }
    function HttpErrorDefault(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    { type: of the URL that was opened last }
    property Kind: string read FKind;
  end;

  { FancyURLopener: follows redirects, and knows basic logins }
  TFancyUrlOpener = class(TUrlOpener)
  private
    FAuthKeys, FAuthUsers, FAuthPasswds: TStringArray;
    function RetryAuth401(const Scheme, Url, Realm: string;
      const Data: THTTPBody): TUrlResponse;
    function RetryProxyAuth(const Scheme, Url, Realm: string;
      const Data: THTTPBody): TUrlResponse;
    function AuthRealm(const AHeader, Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage):
      string;
  protected
    function ErrorMethod(ErrCode: Integer): TOpenerErrorMethod; override;
    function StyleName: string; override;
  public
    Tries, MaxTries: Integer;
    { the argument retry of http_error_401 and http_error_407, which in
      Python only a subclass can give: a login is tried }
    RetryAuth: Boolean;
    constructor Create;
    constructor Create(const AProxies: TUrlDict;
      const AKeyFile: string = ''; const ACertFile: string = '');
    { no exception, but a response with the code and the headers. As in
      Python its file is closed already. }
    function HttpErrorDefault(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; override;
    { 301, 302 and 303 }
    function HttpError302(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    { 307 and 308: with data they are errors }
    function HttpError307(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    function RedirectInternal(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    function HttpError401(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    function HttpError407(const Url: string; Fp: TBinaryIOBase;
      ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
      const Data: THTTPBody): TUrlResponse; virtual;
    procedure GetUserPasswd(const Host, Realm: string; ClearCache: Boolean;
      out User, Passwd: string);
    { asks on the terminal; a subclass can do it in another way }
    procedure PromptUserPasswd(const Host, Realm: string; out User,
      Passwd: string); virtual;
  end;

{ ---- functions ---- }

{ The caller frees the response. A status that is no success raises
  EHTTPError, everything else that goes wrong mostly EURLError. }
function UrlOpen(const Url: string; const Timeout: Double = TimeoutDefault;
  Context: TSSLContext = nil): TUrlResponse;
function UrlOpen(const Url: string; const Data: THTTPBody;
  const Timeout: Double = TimeoutDefault; Context: TSSLContext = nil):
  TUrlResponse;
function UrlOpen(Req: TUrlRequest; const Timeout: Double = TimeoutDefault;
  Context: TSSLContext = nil): TUrlResponse;
{ the opener that UrlOpen uses from now on; nil for a new one }
procedure InstallOpener(Opener: TOpenerDirector);
{ An opener with the usual handlers and these. One of the usual handlers is
  left out if a handler of its class or a subclass is given. }
function BuildOpener(const Handlers: array of TBaseHandler): TOpenerDirector;
function BuildOpener: TOpenerDirector;

{ Saves the data in a file and returns its name. Without FileName that is a
  temporary file, or for a file: URL the file itself. }
function UrlRetrieve(const Url: string; const FileName: string = '';
  ReportHook: TReportHook = nil): string;
function UrlRetrieve(const Url, FileName: string; ReportHook: TReportHook;
  const Data: THTTPBody; out Headers: THTTPMessage): string;
{ deletes the temporary files of UrlRetrieve, and forgets the opener }
procedure UrlCleanup;

{ request_host: the host of RFC 2965, in lower case }
function RequestHost(Req: TUrlRequest): string;
function Url2Pathname(const Pathname: string): string;
function Pathname2Url(const Pathname: string): string;

{ scheme -> URL of the proxy }
function GetProxies: TUrlDict;
function GetProxiesEnvironment: TUrlDict;
function ProxyBypass(const Host: string): Boolean;
function ProxyBypassEnvironment(const Host: string): Boolean;
function ProxyBypassEnvironment(const Host: string;
  const Proxies: TUrlDict): Boolean;
{ _proxy_bypass_macosx_sysconf and _proxy_bypass_winreg_override }
function ProxyBypassMacosxSysconf(const Host: string;
  ExcludeSimple: Boolean; const Exceptions: array of string): Boolean;
function ProxyBypassWinregOverride(const Host, Override_: string): Boolean;
{ _parse_proxy; HasX is False for None }
procedure ParseProxy(const Proxy: string; out HasScheme: Boolean;
  out Scheme: string; out HasUser: Boolean; out User: string;
  out HasPasswd: Boolean; out Passwd, HostPort: string);

{ parse_http_list: the parts of a list of RFC 2068, which commas separate,
  but not those in "quoted strings" }
function ParseHttpList(const S: string): TStringArray;
{ parse_keqv_list: key=value texts }
function ParseKeqvList(const L: TStringArray): TUrlDict;

implementation

uses
{$IFDEF WINDOWS}
  Windows, NtUrl2Path,
{$ENDIF}
  StringX, UrlParser, HtmlParser, Base64X, Binascii, HashLib, Codecs,
  Mimetypes, FnMatch, IpAddress, OsPath, Os, Tempfile, Warnings, TimeX,
  Getpass;

const
  URLLIB_VERSION = '3.12';
  INF_MSG = 'The HTTP server returned a redirect error that would ' +
    'lead to an infinite loop.'#10'The last 30x error message was:'#10;
  PUNCTUATION = '!"#$%&''()*+,-./:;<=>?@[\]^_`{|}~';

var
  GlobalOpener: TOpenerDirector = nil;
  UrlTempFiles: TStringArray;

{ ---- texts ---- }

{ str.capitalize() of a header name }
function Capitalize(const S: string): string;
begin
  Result := LowerCase(S);
  if Result <> '' then
    Result[1] := UpCase(Result[1]);
end;

{ str.title() of a header name }
function TitleCase(const S: string): string;
var
  I: Integer;
begin
  Result := LowerCase(S);
  for I := 1 to Length(Result) do
    { at the start, or after something that is no letter }
    if (I = 1) or not (Result[I - 1] in ['A'..'Z', 'a'..'z']) then
      Result[I] := UpCase(Result[I]);
end;

procedure AppendStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function SplitOn(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    { the last part ends at the end of the text }
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      AppendStr(Result, Copy(S, Start, I - Start));
      Start := I + 1;
    end;
end;

{ a, b = s.split(sep, 1) }
procedure Unpack2(const S: string; Sep: Char; out A, B: string);
var
  P: Integer;
begin
  P := Pos(Sep, S);
  { Python raises this error too }
  if P = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'not enough values to unpack (expected 2, got 1)');
  A := Copy(S, 1, P - 1);
  B := Copy(S, P + 1, MaxInt);
end;

{ str.strip() of ASCII whitespace }
function StripText(const S: string): string;
const
  SPACES = [#9..#13, #28..#32];
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while (First <= Last) and (S[First] in SPACES) do
    Inc(First);
  while (Last >= First) and (S[Last] in SPACES) do
    Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, MaxInt) = Suffix);
end;

function InStrings(const S: string; const A: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

{ hexdigest() of a new hash, which is freed }
function HexOf(Hash: THashState): string;
begin
  try
    Result := Hash.HexDigest;
  finally
    Hash.Free;
  end;
end;

{ the class name of Python for an exception }
function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
end;

{ ---- TUrlDict ---- }

function TUrlDict.GetCount: Integer;
begin
  Result := Length(FKeys);
end;

function TUrlDict.IndexOf(const Key: string): Integer;
begin
  { the case matters, but the callers unify the names }
  for Result := 0 to High(FKeys) do
    if FKeys[Result] = Key then
      Exit;
  Result := -1;
end;

procedure TUrlDict.SetItem(const Key, Value: string);
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
  begin
    { new names go to the end }
    AppendStr(FKeys, Key);
    AppendStr(FValues, Value);
  end
  else
  begin
    { an assigned record shares the array }
    SetLength(FValues, Length(FValues));
    FValues[I] := Value;
  end;
end;

function TUrlDict.TryGet(const Key: string; out Value: string): Boolean;
var
  I: Integer;
begin
  I := IndexOf(Key);
  Result := I >= 0;
  if Result then
    Value := FValues[I]
  else
    Value := '';
end;

function TUrlDict.Get(const Key, Default: string): string;
begin
  if not TryGet(Key, Result) then
    Result := Default;
end;

function TUrlDict.Contains(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

procedure TUrlDict.Remove(const Key: string);
var
  I, J: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    Exit;
  { make own copies before the change }
  SetLength(FKeys, Length(FKeys));
  SetLength(FValues, Length(FValues));
  for J := I to High(FKeys) - 1 do
  begin
    FKeys[J] := FKeys[J + 1];
    FValues[J] := FValues[J + 1];
  end;
  SetLength(FKeys, Length(FKeys) - 1);
  SetLength(FValues, Length(FValues) - 1);
end;

function TUrlDict.KeyAt(I: Integer): string;
begin
  Result := FKeys[I];
end;

function TUrlDict.ValueAt(I: Integer): string;
begin
  Result := FValues[I];
end;

{ ---- errors ---- }

constructor EURLError.Create(const AReason: string);
begin
  inherited Create('<urlopen error ' + AReason + '>');
  Reason := AReason;
end;

constructor EURLError.CreateFrom(E: Exception);
begin
  Create(E.Message);
  ReasonName := PyNameOf(E);
  { the number, such as that of a refused connection }
  if (E is EPyOSError) and EPyOSError(E).HasErrno then
    ReasonErrno := EPyOSError(E).Errno;
end;

function EURLError.PyName: string;
begin
  Result := 'URLError';
end;

function EURLError.Repr: string;
begin
  { an error in the form that Python shows }
  if ReasonName <> '' then
    Result := ReasonName + '(' + PythonReprStr(Reason) + ')'
  else
    Result := PythonReprStr(Reason);
  Result := PyName + '(' + Result + ')';
end;

function CopyHeaders(Source: THTTPMessage): THTTPMessage;
var
  I: Integer;
begin
  Result := THTTPMessage.Create;
  if Source <> nil then
    { without checks, as they come from a message }
    for I := 0 to Source.Count - 1 do
      Result.SetRaw(Source.NameAt(I), Source.ValueAt(I));
end;

constructor EHTTPError.Create(const AUrl: string; ACode: Integer;
  const AMsg: string; AHeaders: THTTPMessage; AFp: TUrlResponse);
begin
  inherited Create(AMsg);
  { the message has the number too }
  Message := Format('HTTP Error %d: %s', [ACode, AMsg]);
  Url := AUrl;
  Code := ACode;
  Msg := AMsg;
  Headers := CopyHeaders(AHeaders);
  Fp := AFp;
  { an error without a response gets an empty one }
  if Fp = nil then
    Fp := TUrlResponse.Create(TBytesIO.Create, CopyHeaders(AHeaders), AUrl,
      ACode);
end;

destructor EHTTPError.Destroy;
begin
  Fp.Free;
  Headers.Free;
  inherited Destroy;
end;

function EHTTPError.PyName: string;
begin
  Result := 'HTTPError';
end;

function EHTTPError.Repr: string;
begin
  Result := Format('<HTTPError %d: %s>', [Code, PythonReprStr(Msg)]);
end;

constructor EContentTooShortError.Create(const AMsg, AFileName: string);
begin
  inherited Create(AMsg);
  SavedAs := AFileName;
end;

function EContentTooShortError.PyName: string;
begin
  Result := 'ContentTooShortError';
end;

{ ---- TUrlResponse ---- }

constructor TUrlResponse.Create(AFp: TBinaryIOBase; AHeaders: THTTPMessage;
  const AUrl: string; ACode: Integer);
begin
  inherited Create;
  FFp := AFp;
  FHeaders := AHeaders;
  { it frees the headers that it was given }
  FOwnHeaders := AHeaders;
  FUrl := AUrl;
  FCode := ACode;
end;

constructor TUrlResponse.CreateHttp(AFp: THTTPResponse; const AUrl: string);
begin
  inherited Create;
  FFp := AFp;
  { these belong to the response of Http }
  FHeaders := AFp.Headers;
  FUrl := AUrl;
  FCode := AFp.Status;
  FMsg := AFp.Reason;
end;

destructor TUrlResponse.Destroy;
begin
  try
    Close;
  except
    { as the finalizer of a stream does }
  end;
  FFp.Free;
  FOwnHeaders.Free;
  { the connection may go now }
  FKeep := nil;
  inherited Destroy;
end;

procedure TUrlResponse.SetCloseHook(Hook: TCloseHook;
  const Keep: IInterface);
begin
  FHook := Hook;
  FKeep := Keep;
end;

function TUrlResponse.GetHttp: THTTPResponse;
begin
  Result := nil;
  { nil for files and other sources }
  if FFp is THTTPResponse then
    Result := THTTPResponse(FFp);
end;

function TUrlResponse.GetClosed: Boolean;
begin
  Result := (FFp = nil) or FFp.Closed;
end;

function TUrlResponse.PyClass: string;
begin
  if FFp is THTTPResponse then
    Result := FFp.PyClass
  else
    Result := 'urllib.response.addinfourl';
end;

function TUrlResponse.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := FFp.TryRead(Size, Data);
end;

function TUrlResponse.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := FFp.TryRead1(Size, Data);
end;

function TUrlResponse.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := FFp.ReadInto(Buf, Count);
end;

function TUrlResponse.ReadLine(Limit: Int64): TByteArray;
begin
  Result := FFp.ReadLine(Limit);
end;

function TUrlResponse.HasRead1: Boolean;
begin
  Result := FFp.HasRead1;
end;

function TUrlResponse.HasPeek: Boolean;
begin
  Result := FFp.HasPeek;
end;

function TUrlResponse.Peek(Size: Int64): TByteArray;
begin
  Result := FFp.Peek(Size);
end;

function TUrlResponse.Readable: Boolean;
begin
  Result := FFp.Readable;
end;

function TUrlResponse.Fileno: PtrInt;
begin
  Result := FFp.Fileno;
end;

procedure TUrlResponse.Close;
var
  Hook: TCloseHook;
begin
  { the hook must run only once }
  Hook := FHook;
  FHook := nil;
  try
    if Assigned(Hook) then
      { for FTP: the end of the transfer }
      Hook();
  finally
    if FFp <> nil then
      FFp.Close;
  end;
end;

function TUrlResponse.ReadText(const Errors: string): string;
var
  Found: TReMatch;
  Encoding: string;
begin
  Encoding := 'utf-8';
  { the encoding stands in the type }
  Found := ReSearch(';\s*charset\s*=\s*"?([^\s;"]+)',
    GetHeader('Content-Type'), RE_IGNORECASE);
  if Found <> nil then
    try
      Encoding := Found.Group(1);
    finally
      Found.Free;
    end;
  Result := CodecDecodeBytes(Read, Encoding, Errors);
end;

function TUrlResponse.Info: THTTPMessage;
begin
  Result := FHeaders;
end;

function TUrlResponse.GetUrl: string;
begin
  Result := FUrl;
end;

function TUrlResponse.GetCode: Integer;
begin
  Result := FCode;
end;

function TUrlResponse.GetHeader(const HName, Default: string): string;
begin
  Result := FHeaders.Get(HName, Default);
end;

{ ---- Request ---- }

function TRedirects.CountOf(const Url: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FUrls) do
    if FUrls[I] = Url then
      Exit(FCounts[I]);
  Result := 0;
end;

procedure TRedirects.Visit(const Url: string);
var
  I: Integer;
begin
  for I := 0 to High(FUrls) do
    if FUrls[I] = Url then
    begin
      Inc(FCounts[I]);
      Exit;
    end;
  AppendStr(FUrls, Url);
  SetLength(FCounts, Length(FUrls));
  FCounts[High(FCounts)] := 1;
end;

function RequestHost(Req: TUrlRequest): string;
var
  I: Integer;
begin
  Result := UrlParse(Req.FullUrl).Netloc;
  { a relative address has the host in a header }
  if Result = '' then
    Result := Req.GetHeader('Host');
  { remove port, if present }
  I := Length(Result);
  { digits after a colon }
  while (I > 0) and (Result[I] in ['0'..'9']) do
    Dec(I);
  if (I > 0) and (I < Length(Result)) and (Result[I] = ':') then
    Result := Copy(Result, 1, I - 1);
  Result := PyStrLower(Result);
end;

constructor TUrlRequest.Create(const AUrl: string; const AData: THTTPBody;
  const AHeaders: TUrlDict; const AOriginReqHost: string;
  AUnverifiable: Boolean; const AMethod: string);
var
  I: Integer;
begin
  inherited Create;
  { no limit of its own }
  FTimeout := TimeoutDefault;
  FData := NoBody;
  SetFullUrl(AUrl);
  { may remove a header, so the headers come later }
  SetData(AData);
  for I := 0 to AHeaders.Count - 1 do
    AddHeader(AHeaders.KeyAt(I), AHeaders.ValueAt(I));
  FOriginReqHost := AOriginReqHost;
  { for the rules about cookies }
  if FOriginReqHost = '' then
    FOriginReqHost := RequestHost(Self);
  Unverifiable := AUnverifiable;
  FMethod := AMethod;
end;

constructor TUrlRequest.Create(const AUrl: string; const AData: THTTPBody;
  const AMethod: string);
begin
  Create(AUrl, AData, Default(TUrlDict), '', False, AMethod);
end;

constructor TUrlRequest.Create(const AUrl, AMethod: string);
begin
  Create(AUrl, NoBody, AMethod);
end;

destructor TUrlRequest.Destroy;
begin
  { not the list that belongs to an earlier request }
  FOwnRedirects.Free;
  inherited Destroy;
end;

function TUrlRequest.ReadFullUrl: string;
begin
  Result := FFullUrl;
  if FFragment <> '' then
    Result := Result + '#' + FFragment;
end;

procedure TUrlRequest.SetFullUrl(const AUrl: string);
var
  Path, Rest: string;
  Found: Boolean;
begin
  { unwrap('<URL:type://host/path>') --> 'type://host/path' }
  SplitTag(Unwrap(AUrl), Path, FFragment, Found);
  FFullUrl := Path;
  if not Found then
    FFragment := '';
  { _parse }
  { the scheme }
  SplitType(FFullUrl, FKind, Rest, Found);
  if not Found then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unknown url type: ' +
      PythonReprStr(ReadFullUrl));
  SplitHost(Rest, FHost, FSelector, Found);
  if not Found then
    FHost := '';
  if FHost <> '' then
    { the host may be quoted }
    FHost := Unquote(FHost);
end;

function SameData(const A, B: THTTPBody): Boolean;
var
  I: Integer;
begin
  { texts and streams are compared by their references }
  Result := (A.Kind = B.Kind) and (A.Data = B.Data) and
    (A.BinaryFile = B.BinaryFile) and (A.TextFile = B.TextFile) and
    (Length(A.Chunks) = Length(B.Chunks));
  for I := 0 to High(A.Chunks) do
    Result := Result and (A.Chunks[I] = B.Chunks[I]);
end;

procedure TUrlRequest.SetData(const AData: THTTPBody);
begin
  if SameData(AData, FData) then
    Exit;
  FData := AData;
  { issue 16464: if we change data we need to remove content-length header
    (cause it's most probably calculated for previous value) }
  RemoveHeader('Content-length');
end;

function TUrlRequest.HasData: Boolean;
begin
  Result := FData.Kind <> bkNone;
end;

function TUrlRequest.GetMethod: string;
begin
  Result := FMethod;
  if Result = '' then
    { a request with data sends it }
    if HasData then
      Result := 'POST'
    else
      Result := 'GET';
end;

function TUrlRequest.GetFullUrl: string;
begin
  Result := ReadFullUrl;
end;

procedure TUrlRequest.SetProxy(const AHost, AKind: string);
begin
  { the proxy only passes the data on, so keep the real host }
  if (FKind = 'https') and (FTunnelHost = '') then
    FTunnelHost := FHost
  else
  begin
    FKind := AKind;
    { other proxies get the full address }
    FSelector := ReadFullUrl;
  end;
  FHost := AHost;
end;

function TUrlRequest.HasProxy: Boolean;
begin
  { only true after SetProxy }
  Result := FSelector = ReadFullUrl;
end;

procedure TUrlRequest.AddHeader(const Key, Val: string);
begin
  { useful for something like authentication }
  FHeaders.SetItem(Capitalize(Key), Val);
end;

procedure TUrlRequest.AddUnredirectedHeader(const Key, Val: string);
begin
  { will not be added to a redirected request }
  FUnredirected.SetItem(Capitalize(Key), Val);
end;

function TUrlRequest.HasHeader(const Name: string): Boolean;
begin
  Result := FHeaders.Contains(Name) or FUnredirected.Contains(Name);
end;

function TUrlRequest.TryGetHeader(const Name: string; out Value: string):
  Boolean;
begin
  Result := FHeaders.TryGet(Name, Value) or
    FUnredirected.TryGet(Name, Value);
end;

function TUrlRequest.GetHeader(const Name, Default: string): string;
begin
  if not TryGetHeader(Name, Result) then
    Result := Default;
end;

procedure TUrlRequest.RemoveHeader(const Name: string);
begin
  FHeaders.Remove(Name);
  FUnredirected.Remove(Name);
end;

function TUrlRequest.HeaderItems: TUrlDict;
var
  I: Integer;
begin
  { a copy, as the arrays are shared only until the change }
  Result := FUnredirected;
  for I := 0 to FHeaders.Count - 1 do
    Result.SetItem(FHeaders.KeyAt(I), FHeaders.ValueAt(I));
end;

{ ---- BaseHandler ---- }

constructor TBaseHandler.Create;
begin
  inherited Create;
  { the usual place in the order }
  FOrder := 500;
end;

procedure TBaseHandler.Declare;
begin
  { for the descendants, who add their methods }
  FMethods := nil;
end;

procedure TBaseHandler.Add(var M: THandlerMethod);
begin
  M.Handler := Self;
  SetLength(FMethods, Length(FMethods) + 1);
  FMethods[High(FMethods)] := M;
end;

procedure TBaseHandler.AddOpen(const Protocol: string; Method: TOpenMethod);
var
  M: THandlerMethod;
begin
  { all fields 0, then those that are needed }
  M := Default(THandlerMethod);
  M.Kind := mkOpen;
  M.Protocol := Protocol;
  M.Open := Method;
  Add(M);
end;

procedure TBaseHandler.AddRequest(const Protocol: string;
  Method: TRequestMethod);
var
  M: THandlerMethod;
begin
  M := Default(THandlerMethod);
  M.Kind := mkRequest;
  M.Protocol := Protocol;
  M.Request := Method;
  Add(M);
end;

procedure TBaseHandler.AddResponse(const Protocol: string;
  Method: TResponseMethod);
var
  M: THandlerMethod;
begin
  M := Default(THandlerMethod);
  M.Kind := mkResponse;
  M.Protocol := Protocol;
  M.Response := Method;
  Add(M);
end;

procedure TBaseHandler.AddError(Code: Integer; Method: TErrorMethod);
var
  M: THandlerMethod;
begin
  M := Default(THandlerMethod);
  M.Kind := mkError;
  M.Protocol := 'http';
  M.Code := Code;
  M.Error := Method;
  Add(M);
end;

procedure TBaseHandler.AddParent(AParent: TOpenerDirector);
begin
  FParent := AParent;
end;

{ ---- OpenerDirector ---- }

constructor TOpenerDirector.Create;
begin
  inherited Create;
  { sent with each request, unless it has its own }
  AddHeaders.SetItem('User-agent', 'Python-urllib/' + URLLIB_VERSION);
end;

destructor TOpenerDirector.Destroy;
var
  I: Integer;
begin
  { the handlers belong to the opener }
  for I := 0 to High(FHandlers) do
    FHandlers[I].Free;
  for I := 0 to High(FIdle) do
    FIdle[I].Free;
  inherited Destroy;
end;

procedure TOpenerDirector.AddHandler(Handler: TBaseHandler);
var
  I, J, N: Integer;
begin
  { the handler names its methods }
  Handler.Declare;
  if Handler.FMethods = nil then
  { it has nothing to do, but it must be freed }
  begin
    SetLength(FIdle, Length(FIdle) + 1);
    FIdle[High(FIdle)] := Handler;
    Exit;
  end;
  for I := 0 to High(Handler.FMethods) do
  begin
    { bisect.insort: after those with the same order }
    N := Length(FMethods);
    { find the place in the order }
    while (N > 0) and
      (Handler.HandlerOrder < FMethods[N - 1].Handler.HandlerOrder) do
      Dec(N);
    SetLength(FMethods, Length(FMethods) + 1);
    for J := High(FMethods) downto N + 1 do
      FMethods[J] := FMethods[J - 1];
    FMethods[N] := Handler.FMethods[I];
  end;
  { the same for the list of handlers }
  N := Length(FHandlers);
  while (N > 0) and (Handler.HandlerOrder < FHandlers[N - 1].HandlerOrder) do
    Dec(N);
  SetLength(FHandlers, Length(FHandlers) + 1);
  for J := High(FHandlers) downto N + 1 do
    FHandlers[J] := FHandlers[J - 1];
  FHandlers[N] := Handler;
  Handler.AddParent(Self);
end;

{ _call_chain(handle_open, Protocol, ...) }
function TOpenerDirector.CallOpen(const Protocol: string; Req: TUrlRequest):
  TUrlResponse;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FMethods) do
    if (FMethods[I].Kind = mkOpen) and (FMethods[I].Protocol = Protocol) then
    begin
      Result := FMethods[I].Open(Req);
      { the first one that gives a response wins }
      if Result <> nil then
        Exit;
    end;
end;

{ _open }
function TOpenerDirector.InnerOpen(Req: TUrlRequest): TUrlResponse;
begin
  { a handler for all protocols comes first }
  Result := CallOpen('default', Req);
  if Result = nil then
    { then the one for this protocol }
    Result := CallOpen(Req.Kind, Req);
  if Result = nil then
    { the last one raises the error for unknown protocols }
    Result := CallOpen('unknown', Req);
end;

{ the event urllib.Request, before a request goes out }
procedure AuditRequest(Req: TUrlRequest);
var
  I: Integer;
  Headers: string;
begin
  Headers := '';
  for I := 0 to Req.Headers.Count - 1 do
  begin
    if I > 0 then
      Headers := Headers + ', ';
    Headers := Headers + StringX.PythonReprStr(Req.Headers.KeyAt(I)) + ': ' +
      StringX.PythonReprStr(Req.Headers.ValueAt(I));
  end;
  Headers := '{' + Headers + '}';
  case Req.Data.Kind of
    bkNone:
      { None }
      PyAudit.AuditEvent('urllib.Request', [Req.FullUrl, nil, Headers,
        Req.GetMethod]);
    bkBytes, bkText:
      PyAudit.AuditEvent('urllib.Request', [Req.FullUrl, Req.Data.Data,
        Headers, Req.GetMethod]);
    bkFile:
      PyAudit.AuditEvent('urllib.Request', [Req.FullUrl,
        Req.Data.BinaryFile, Headers, Req.GetMethod]);
    bkTextFile:
      PyAudit.AuditEvent('urllib.Request', [Req.FullUrl, Req.Data.TextFile,
        Headers, Req.GetMethod]);
    bkChunks:
      PyAudit.AuditEvent('urllib.Request', [Req.FullUrl,
        HttpClient.BodyRepr(Req.Data), Headers, Req.GetMethod]);
  end;
end;

function TOpenerDirector.Open(Req: TUrlRequest; const Timeout: Double):
  TUrlResponse;
var
  Protocol: string;
  I: Integer;
  Current, NextReq: TUrlRequest;
  Resp, NextResp: TUrlResponse;
begin
  Req.Timeout := Timeout;
  Protocol := Req.Kind;
  Current := Req;
  Resp := nil;
  try
    { pre-process request }
    for I := 0 to High(FMethods) do
      if (FMethods[I].Kind = mkRequest) and
        (FMethods[I].Protocol = Protocol) then
      begin
        { a handler may give another request back }
        NextReq := FMethods[I].Request(Current);
        { but never free the request of the caller }
        if (NextReq <> Current) and (Current <> Req) then
          Current.Free;
        Current := NextReq;
      end;

    if PyAudit.Auditing then
      AuditRequest(Current);
    Resp := InnerOpen(Current);

    { post-process response }
    for I := 0 to High(FMethods) do
      if (FMethods[I].Kind = mkResponse) and
        (FMethods[I].Protocol = Protocol) then
      begin
        try
          NextResp := FMethods[I].Response(Current, Resp);
        except
          on E: Exception do
          begin
            { an HTTPError has taken over its response }
            if not (E is EHTTPError) or (EHTTPError(E).Fp <> Resp) then
              Resp.Free;
            raise;
          end;
        end;
        { replaced, for example after a redirect }
        if NextResp <> Resp then
          Resp.Free;
        Resp := NextResp;
      end;
  finally
    { a request that a handler has made }
    if Current <> Req then
      Current.Free;
  end;
  Result := Resp;
end;

function TOpenerDirector.Open(const Url: string; const Data: THTTPBody;
  const Timeout: Double): TUrlResponse;
var
  Req: TUrlRequest;
begin
  Req := TUrlRequest.Create(Url, Data);
  try
    Result := Open(Req, Timeout);
  finally
    Req.Free;
  end;
end;

function TOpenerDirector.Open(const Url: string; const Timeout: Double):
  TUrlResponse;
begin
  Result := Open(Url, NoBody, Timeout);
end;

function TOpenerDirector.Error(Req: TUrlRequest; Resp: TUrlResponse;
  Code: Integer; const Msg: string; Headers: THTTPMessage): TUrlResponse;
var
  Pass, I, Wanted: Integer;
begin
  Result := nil;
  { first the number, then the handler for all errors }
  Wanted := Code;
  for Pass := 1 to 2 do
  begin
    for I := 0 to High(FMethods) do
      if (FMethods[I].Kind = mkError) and (FMethods[I].Code = Wanted) then
      begin
        Result := FMethods[I].Error(Req, Resp, Code, Msg, Headers);
        if Result <> nil then
          Exit;
      end;
    Wanted := ErrorDefault;
  end;
end;

{ ---- openers ---- }

function BuildOpener(const Handlers: array of TBaseHandler): TOpenerDirector;
const
  CLASSES: array[0..9] of THandlerClass = (TProxyHandler, TUnknownHandler,
    THTTPHandler, THTTPDefaultErrorHandler, THTTPRedirectHandler,
    TFTPHandler, TFileHandler, THTTPErrorProcessor, TDataHandler,
    THTTPSHandler);
var
  I, J: Integer;
  Skip: Boolean;
  H: TBaseHandler;
begin
  Result := TOpenerDirector.Create;
  for I := 0 to High(CLASSES) do
  begin
    Skip := False;
    for J := 0 to High(Handlers) do
      { a handler of the program takes the place of the usual one }
      Skip := Skip or (Handlers[J] is CLASSES[I]);
    if Skip then
      Continue;
    { a constructor of a class reference is the one of TBaseHandler }
    case I of
      0: H := TProxyHandler.Create;
      2: H := THTTPHandler.Create;
      4: H := THTTPRedirectHandler.Create;
      7:
        begin
          H := THTTPErrorProcessor.Create;
          H.HandlerOrder := 1000;  { after all other processing }
        end;
      9: H := THTTPSHandler.Create;
    else
      H := CLASSES[I].Create;
    end;
    Result.AddHandler(H);
  end;
  for J := 0 to High(Handlers) do
    Result.AddHandler(Handlers[J]);
end;

function BuildOpener: TOpenerDirector;
begin
  Result := BuildOpener([]);
end;

procedure InstallOpener(Opener: TOpenerDirector);
begin
  { it would be freed otherwise }
  if Opener = GlobalOpener then
    Exit;
  GlobalOpener.Free;
  GlobalOpener := Opener;
end;

function UrlOpen(Req: TUrlRequest; const Timeout: Double;
  Context: TSSLContext): TUrlResponse;
var
  Opener: TOpenerDirector;
begin
  if Context <> nil then
  begin
    { this one is for the single call only }
    Opener := BuildOpener([THTTPSHandler.Create(Context)]);
    try
      Result := Opener.Open(Req, Timeout);
    finally
      Opener.Free;
    end;
    Exit;
  end;
  { made when it is first needed }
  if GlobalOpener = nil then
    GlobalOpener := BuildOpener;
  Result := GlobalOpener.Open(Req, Timeout);
end;

function UrlOpen(const Url: string; const Data: THTTPBody;
  const Timeout: Double; Context: TSSLContext): TUrlResponse;
var
  Req: TUrlRequest;
begin
  Req := TUrlRequest.Create(Url, Data);
  try
    Result := UrlOpen(Req, Timeout, Context);
  finally
    Req.Free;
  end;
end;

function UrlOpen(const Url: string; const Timeout: Double;
  Context: TSSLContext): TUrlResponse;
begin
  Result := UrlOpen(Url, NoBody, Timeout, Context);
end;

{ int(headers['Content-Length']) }
function ParseInt(const S: string): Int64;
begin
  if not TryStrToInt64(StripText(S), Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      PythonReprStr(S));
end;

function UrlRetrieve(const Url, FileName: string; ReportHook: TReportHook;
  const Data: THTTPBody; out Headers: THTTPMessage): string;
const
  BLOCK = 1024 * 8;
var
  UrlType, Path, Value: string;
  Found: Boolean;
  Resp: TUrlResponse;
  Tfp: TBinaryIOBase;
  Temp: TTemporaryFileWrapper;
  Lib: TPathLib;
  Chunk: TByteArray;
  Size, Got: Int64;
  BlockNum: Integer;
begin
  Headers := nil;
  { only the kind of the address matters here }
  SplitType(Url, UrlType, Path, Found);
  Resp := UrlOpen(Url, Data);
  try
    { Just return the local path and the "headers" for file:// URLs. No
      sense in performing a copy unless requested. }
    if Found and (UrlType = 'file') and (FileName = '') then
    begin
      Headers := CopyHeaders(Resp.Info);
{$IFDEF WINDOWS}
      Lib := NtPathLib;
{$ELSE}
      Lib := PosixPathLib;
{$ENDIF}
      try
        Exit(Lib.NormPath(Path));
      finally
        Lib.Free;
      end;
    end;

    { Handle temporary file setup. }
    Result := FileName;
    { without a name, a temporary file is made }
    if Result = '' then
    begin
      Temp := NamedTemporaryFile('w+b', -1, TempNone, TempNone, TempNone,
        TempNone, TempNone, False);
      Result := Temp.Path;
      Temp.Free;
      { UrlCleanup deletes it }
      AppendStr(UrlTempFiles, Result);
    end;
    Tfp := TBinaryIOBase(IoOpen(Result, 'wb'));
    try
      { the size is not known }
      Size := -1;
      Got := 0;
      BlockNum := 0;
      if Resp.Info.TryGet('Content-Length', Value) then
        Size := ParseInt(Value);
      if Assigned(ReportHook) then
        { the first call tells that the connection is there }
        ReportHook(BlockNum, BLOCK, Size);
      repeat
        Chunk := Resp.Read(BLOCK);
        { the end of the data }
        if Chunk = nil then
          Break;
        Inc(Got, Length(Chunk));
        Tfp.Write(Chunk);
        Inc(BlockNum);
        if Assigned(ReportHook) then
          ReportHook(BlockNum, BLOCK, Size);
      until False;
      Tfp.Close;
    finally
      Tfp.Free;
    end;
    { less than the server has announced }
    if (Size >= 0) and (Got < Size) then
      { DOWNPORT: raise -> error code }
      raise EContentTooShortError.Create(Format('retrieval incomplete: ' +
        'got only %d out of %d bytes', [Got, Size]), Result);
    Headers := CopyHeaders(Resp.Info);
  finally
    Resp.Free;
  end;
end;

function UrlRetrieve(const Url, FileName: string; ReportHook: TReportHook):
  string;
var
  Headers: THTTPMessage;
begin
  Result := UrlRetrieve(Url, FileName, ReportHook, NoBody, Headers);
  Headers.Free;
end;

procedure UrlCleanup;
var
  I: Integer;
begin
  for I := 0 to High(UrlTempFiles) do
    try
      OsUnlink(UrlTempFiles[I]);
    except
      on E: EPyOSError do
        { it is gone already };
    end;
  UrlTempFiles := nil;
  { the opener was made by UrlOpen or by the program }
  FreeAndNil(GlobalOpener);
end;

{ ---- HTTP errors and redirects ---- }

procedure THTTPErrorProcessor.Declare;
begin
  inherited Declare;
  AddResponse('http', @HttpResponse);
  AddResponse('https', @HttpResponse);
end;

function THTTPErrorProcessor.HttpResponse(Req: TUrlRequest;
  Resp: TUrlResponse): TUrlResponse;
begin
  Result := Resp;
  { According to RFC 2616, "2xx" code indicates that the client's request
    was successfully received, understood, and accepted. }
  { nil if another handler has closed the request }
  if (Resp <> nil) and not ((Resp.Code >= 200) and (Resp.Code < 300)) then
    Result := Parent.Error(Req, Resp, Resp.Code, Resp.Msg, Resp.Info);
end;

procedure THTTPDefaultErrorHandler.Declare;
begin
  inherited Declare;
  AddError(ErrorDefault, @HttpErrorDefault);
end;

function THTTPDefaultErrorHandler.HttpErrorDefault(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
begin
  { DOWNPORT: raise -> error code }
  raise EHTTPError.Create(Req.FullUrl, Code, Msg, Headers, Resp);
  { only for the compiler, as raise never returns }
  Result := nil;
end;

constructor THTTPRedirectHandler.Create;
begin
  inherited Create;
  { max_repeats is needed because of the state that cookies introduce }
  MaxRepeats := 4;
  { maximum total number of redirections (regardless of URL) before assuming
    we're in a loop }
  MaxRedirections := 10;
end;

procedure THTTPRedirectHandler.Declare;
begin
  inherited Declare;
  AddError(301, @HttpError302);
  AddError(302, @HttpError302);
  AddError(303, @HttpError302);
  AddError(307, @HttpError302);
  AddError(308, @HttpError302);
end;

function THTTPRedirectHandler.RedirectRequest(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage; const NewUrl: string): TUrlRequest;
var
  M: string;
  NewHeaders: TUrlDict;
  I: Integer;
begin
  M := Req.GetMethod;
  { a POST may only become a GET, and not for 307 and 308 }
  if not (((Code = 301) or (Code = 302) or (Code = 303) or (Code = 307) or
    (Code = 308)) and ((M = 'GET') or (M = 'HEAD')) or
    ((Code = 301) or (Code = 302) or (Code = 303)) and (M = 'POST')) then
    { DOWNPORT: raise -> error code }
    raise EHTTPError.Create(Req.FullUrl, Code, Msg, Headers, Resp);

  { Strictly (according to RFC 2616), 301 or 302 in response to a POST MUST
    NOT cause a redirection without confirmation from the user (of
    urllib.request, in this case). In practice, essentially all clients do
    redirect in this case, so we do the same.

    Be conciliant with URIs containing a space. This is mainly redundant with
    the more complete encoding done in HttpError302, but it is kept for
    compatibility with other callers. }
  NewHeaders := Default(TUrlDict);
  for I := 0 to Req.FHeaders.Count - 1 do
    { the new request has no data }
    if not InStrings(LowerCase(Req.FHeaders.KeyAt(I)),
      ['content-length', 'content-type']) then
      NewHeaders.SetItem(Req.FHeaders.KeyAt(I), Req.FHeaders.ValueAt(I));
  Result := TUrlRequest.Create(StringReplace(NewUrl, ' ', '%20',
    [rfReplaceAll]), NoBody, NewHeaders, Req.OriginReqHost, True, '');
end;

{ Implementation note: To avoid the server sending us into an infinite loop,
  the request object needs to track what URLs we have already seen. }
function THTTPRedirectHandler.HttpError302(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
var
  NewUrl: string;
  Parts: TParseResult;
  NewReq: TUrlRequest;
begin
  { Some servers (incorrectly) return multiple Location headers (so probably
    same goes for URI). Use first header. }
  { without an address there is no redirect }
  if not Headers.TryGet('location', NewUrl) and
    not Headers.TryGet('uri', NewUrl) then
    Exit(nil);

  { fix a possible malformed URL }
  Parts := UrlParse(NewUrl);

  { For security reasons we don't allow redirection to anything other than
    http, https or ftp. }
  if not InStrings(Parts.Scheme, ['http', 'https', 'ftp', '']) then
    { DOWNPORT: raise -> error code }
    raise EHTTPError.Create(NewUrl, Code, Format('%s - Redirection to url ' +
      '''%s'' is not allowed', [Msg, NewUrl]), Headers, Resp);

  if (Parts.Path = '') and (Parts.Netloc <> '') then
    Parts.Path := '/';
  NewUrl := UrlUnparse(Parts);

  { ParseHeaders decodes as ISO-8859-1. Recover the original bytes and
    percent-encode non-ASCII bytes, and any special characters such as the
    space. }
  NewUrl := QuoteFromBytes(BytesOf(EncodeText(NewUrl)), PUNCTUATION);
  NewUrl := UrlJoin(Req.FullUrl, NewUrl);

  { XXX Probably want to forget about the state of the current request,
    although that might interact poorly with other handlers that also use
    handler-specific request attributes }
  NewReq := RedirectRequest(Req, Resp, Code, Msg, Headers, NewUrl);
  if NewReq = nil then
    Exit(nil);
  try
    { loop detection: FRedirects has the URLs that were visited }
    if Req.FRedirects <> nil then
    begin
      { the same address too often, or too many addresses }
      if (Req.FRedirects.CountOf(NewUrl) >= MaxRepeats) or
        (Length(Req.FRedirects.FUrls) >= MaxRedirections) then
        { DOWNPORT: raise -> error code }
        raise EHTTPError.Create(Req.FullUrl, Code, INF_MSG + Msg, Headers,
          Resp);
    end
    else
    begin
      { the first redirect makes the list }
      Req.FOwnRedirects := TRedirects.Create;
      Req.FRedirects := Req.FOwnRedirects;
    end;
    { all requests of the chain share it }
    NewReq.FRedirects := Req.FRedirects;
    Req.FRedirects.Visit(NewUrl);

    { Don't close the response until we are sure that we won't use it with
      HTTPError. }
    { read the rest, so that the server is not cut off }
    Resp.Read;
    Resp.Close;

    Result := Parent.Open(NewReq, Req.Timeout);
  finally
    NewReq.Free;
  end;
end;

{ ---- proxies ---- }

type
  { the lambda of ProxyHandler.__init__ }
  TProxyOpener = class
  private
    FHandler: TProxyHandler;
    FProxy, FKind: string;
  public
    function Open(Req: TUrlRequest): TUrlResponse;
  end;

function TProxyOpener.Open(Req: TUrlRequest): TUrlResponse;
begin
  Result := FHandler.ProxyOpen(Req, FProxy, FKind);
end;

procedure ParseProxy(const Proxy: string; out HasScheme: Boolean;
  out Scheme: string; out HasUser: Boolean; out User: string;
  out HasPasswd: Boolean; out Passwd, HostPort: string);
var
  Rest, Authority, UserInfo: string;
  P: Integer;
begin
  { a proxy may be given as an address or as host:port }
  SplitType(Proxy, Scheme, Rest, HasScheme);
  if not StartsWith(Rest, '/') then
  begin
    { authority }
    HasScheme := False;
    Scheme := '';
    Authority := Proxy;
  end
  else
  begin
    { URL }
    if not StartsWith(Rest, '//') then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('proxy URL with no authority: ' +
        PythonReprStr(Proxy));
    { We have an authority, so for RFC 3986-compliant URLs (by ss 3. and
      3.3.), path is empty or starts with '/' }
    { a password may contain a slash, so look for the @ first }
    P := Pos('@', Rest);
    if P > 0 then
      P := Pos('/', Rest, P)
    else
      P := Pos('/', Rest, 3);
    { no path at all }
    if P = 0 then
      P := Length(Rest) + 1;
    Authority := Copy(Rest, 3, P - 3);
  end;
  SplitUser(Authority, UserInfo, HostPort, HasUser);
  User := '';
  Passwd := '';
  HasPasswd := False;
  if HasUser then
    { the user without a password is possible }
    SplitPasswd(UserInfo, User, Passwd, HasPasswd);
end;

constructor TProxyHandler.Create(const AProxies: TUrlDict);
begin
  inherited Create;
  { Proxies must be in front }
  HandlerOrder := 100;
  FProxies := AProxies;
end;

constructor TProxyHandler.Create;
begin
  { the settings of the system }
  Create(GetProxies);
end;

destructor TProxyHandler.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FOpeners) do
    FOpeners[I].Free;
  inherited Destroy;
end;

procedure TProxyHandler.Declare;
var
  I: Integer;
  Opener: TProxyOpener;
begin
  inherited Declare;
  { Declare may be called again }
  for I := 0 to High(FOpeners) do
    FOpeners[I].Free;
  FOpeners := nil;
  SetLength(FOpeners, FProxies.Count);
  for I := 0 to FProxies.Count - 1 do
  begin
    Opener := TProxyOpener.Create;
    { the method alone could not know its proxy }
    Opener.FHandler := Self;
    Opener.FProxy := FProxies.ValueAt(I);
    Opener.FKind := PyStrLower(FProxies.KeyAt(I));
    FOpeners[I] := Opener;
    { one handler for each protocol }
    AddOpen(Opener.FKind, @Opener.Open);
  end;
end;

function TProxyHandler.ProxyOpen(Req: TUrlRequest; const Proxy, AKind:
  string): TUrlResponse;
var
  OrigKind, ProxyKind, User, Password, HostPort: string;
  HasKind, HasUser, HasPassword: Boolean;
begin
  OrigKind := Req.Kind;
  ParseProxy(Proxy, HasKind, ProxyKind, HasUser, User, HasPassword,
    Password, HostPort);
  { a proxy without a scheme uses that of the request }
  if not HasKind then
    ProxyKind := OrigKind;

  { this host is reached directly }
  if (Req.Host <> '') and ProxyBypass(Req.Host) then
    Exit(nil);

  { the login for the proxy itself }
  if (User <> '') and (Password <> '') then
    Req.AddHeader('Proxy-authorization', 'Basic ' + B64Encode(
      BytesOf(Unquote(User) + ':' + Unquote(Password))));
  Req.SetProxy(Unquote(HostPort), ProxyKind);
  if (OrigKind = ProxyKind) or (OrigKind = 'https') then
    { let other handlers take care of it }
    Result := nil
  else
    { need to start over, because the other handlers don't grok the proxy's
      URL type, e.g. if the proxies are http: ftp://proxy.example.com, we may
      end up turning a request for http://acme.example.com/a into one for
      ftp://proxy.example.com/a }
    Result := Parent.Open(Req, Req.Timeout);
end;

{ ---- passwords ---- }

function SameUris(const A, B: TReducedUris): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
    Result := Result and (A[I].Authority = B[I].Authority) and
      (A[I].Path = B[I].Path);
end;

procedure TPasswordMgr.AddPassword(const Realm, Uri, User, Passwd: string);
begin
  AddPassword(Realm, [Uri], User, Passwd);
end;

procedure TPasswordMgr.AddPassword(const Realm: string;
  const Uris: array of string; const User, Passwd: string);
var
  DefaultPort: Boolean;
  Reduced: TReducedUris;
  I, N: Integer;
begin
  { once with the usual port added, and once as given }
  for DefaultPort := True downto False do
  begin
    Reduced := nil;
    SetLength(Reduced, Length(Uris));
    for I := 0 to High(Uris) do
      Reduced[I] := ReduceUri(Uris[I], DefaultPort);
    N := 0;
    { the same realm and addresses are replaced }
    while (N < Length(FEntries)) and not ((FEntries[N].Realm = Realm) and
      SameUris(FEntries[N].Uris, Reduced)) do
      Inc(N);
    if N = Length(FEntries) then
      SetLength(FEntries, N + 1);
    FEntries[N].Realm := Realm;
    FEntries[N].Uris := Reduced;
    FEntries[N].User := User;
    FEntries[N].Passwd := Passwd;
  end;
end;

function TPasswordMgr.FindUserPassword(const Realm, AuthUri: string;
  out User, Passwd: string): Boolean;
var
  DefaultPort: Boolean;
  Reduced: TReducedUri;
  I, J: Integer;
begin
  for DefaultPort := True downto False do
  begin
    Reduced := ReduceUri(AuthUri, DefaultPort);
    for I := 0 to High(FEntries) do
      if FEntries[I].Realm = Realm then
        for J := 0 to High(FEntries[I].Uris) do
          { a login also holds for all pages below }
          if IsSubUri(FEntries[I].Uris[J], Reduced) then
          begin
            User := FEntries[I].User;
            Passwd := FEntries[I].Passwd;
            Exit(True);
          end;
  end;
  User := '';
  Passwd := '';
  Result := False;
end;

{ Accept authority or URI and extract only the authority and path. }
function TPasswordMgr.ReduceUri(const Uri: string; DefaultPort: Boolean):
  TReducedUri;
var
  Parts: TSplitResult;
  Host, Port, Scheme: string;
  HasPort: Boolean;
begin
  { note HTTP URLs do not have a userinfo component }
  Parts := UrlSplit(Uri);
  if Parts.Netloc <> '' then
  { it has a host behind two slashes }
  begin
    { URI }
    Scheme := Parts.Scheme;
    Result.Authority := Parts.Netloc;
    Result.Path := Parts.Path;
    if Result.Path = '' then
      Result.Path := '/';
  end
  else
  begin
    { host or host:port }
    Scheme := '';
    Result.Authority := Uri;
    Result.Path := '/';
  end;
  SplitPort(Result.Authority, Host, Port, HasPort);
  { so that http://host and http://host:80 are the same }
  if DefaultPort and not HasPort then
    if Scheme = 'http' then
      Result.Authority := Host + ':80'
    else if Scheme = 'https' then
      Result.Authority := Host + ':443';
end;

{ Check if test is below base in a URI tree. Both args must be URIs in
  reduced form. }
function TPasswordMgr.IsSubUri(const Base, Test: TReducedUri): Boolean;
var
  Prefix: string;
begin
  if Base.Authority <> Test.Authority then
    Exit(False);
  if Base.Path = Test.Path then
    Exit(True);
  Prefix := Base.Path;
  { /ab is not below /a }
  if not EndsWith(Prefix, '/') then
    Prefix := Prefix + '/';
  Result := StartsWith(Test.Path, Prefix);
end;

function TPasswordMgrWithDefaultRealm.FindUserPassword(const Realm,
  AuthUri: string; out User, Passwd: string): Boolean;
begin
  { the realm itself, or else the one for all }
  Result := inherited FindUserPassword(Realm, AuthUri, User, Passwd) or
    inherited FindUserPassword(RealmNone, AuthUri, User, Passwd);
end;

procedure TPasswordMgrWithPriorAuth.AddPassword(const Realm: string;
  const Uris: array of string; const User, Passwd: string;
  IsAuth: Boolean);
begin
  { whether the login may be sent without being asked }
  UpdateAuthenticated(Uris, IsAuth);
  { Add a default for prior auth requests }
  if Realm <> RealmNone then
    inherited AddPassword(RealmNone, Uris, User, Passwd);
  inherited AddPassword(Realm, Uris, User, Passwd);
end;

procedure TPasswordMgrWithPriorAuth.AddPassword(const Realm: string;
  const Uris: array of string; const User, Passwd: string);
begin
  AddPassword(Realm, Uris, User, Passwd, False);
end;

procedure TPasswordMgrWithPriorAuth.UpdateAuthenticated(
  const Uris: array of string; IsAuth: Boolean);
var
  DefaultPort: Boolean;
  Reduced: TReducedUri;
  I, N: Integer;
begin
  for DefaultPort := True downto False do
    for I := 0 to High(Uris) do
    begin
      Reduced := ReduceUri(Uris[I], DefaultPort);
      N := 0;
      { known already }
      while (N < Length(FUris)) and
        not ((FUris[N].Authority = Reduced.Authority) and
        (FUris[N].Path = Reduced.Path)) do
        Inc(N);
      if N = Length(FUris) then
      begin
        SetLength(FUris, N + 1);
        SetLength(FFlags, N + 1);
      end;
      FUris[N] := Reduced;
      FFlags[N] := IsAuth;
    end;
end;

function TPasswordMgrWithPriorAuth.IsAuthenticated(const AuthUri: string):
  Boolean;
var
  DefaultPort: Boolean;
  Reduced: TReducedUri;
  I: Integer;
begin
  for DefaultPort := True downto False do
  begin
    Reduced := ReduceUri(AuthUri, DefaultPort);
    for I := 0 to High(FUris) do
      if IsSubUri(FUris[I], Reduced) then
        { the first address that fits decides }
        Exit(FFlags[I]);
  end;
  Result := False;
end;

{ ---- logins ---- }

constructor TAuthHandler.Create(APasswd: TPasswordMgr);
begin
  inherited Create;
  FPasswd := APasswd;
  { an own one, freed at the end }
  if FPasswd = nil then
  begin
    FOwnPasswd := TPasswordMgr.Create;
    FPasswd := FOwnPasswd;
  end;
end;

destructor TAuthHandler.Destroy;
begin
  FOwnPasswd.Free;
  inherited Destroy;
end;

procedure TAuthHandler.AddPassword(const Realm, Uri, User, Passwd: string);
begin
  FPasswd.AddPassword(Realm, Uri, User, Passwd);
end;

const
  { allow for double- and single-quoted realm values (single quotes are a
    violation of the RFC, but appear in the wild) }
  REALM_RX = '(?:^|,)[ '#9']*([^ '#9',]+)[ '#9']+realm=(["'']?)' +
    '([^"'']*)\2';

{ the first word of S, '' without one }
function FirstWord(const S: string): string;
var
  I: Integer;
begin
  Result := StripText(S);
  { up to the first blank }
  for I := 1 to Length(Result) do
    if Result[I] in [#9..#13, #28..#32] then
      Exit(Copy(Result, 1, I - 1));
end;

type
  TChallenge = record
    Scheme, Realm: string;
    HasRealm: Boolean;
  end;
  TChallenges = array of TChallenge;

{ _parse_realm: accept multiple challenges per header }
function ParseRealm(const Header: string): TChallenges;
var
  Found: TReMatchList;
  I: Integer;
begin
  Result := nil;
  Found := ReFindIter(REALM_RX, Header, RE_IGNORECASE);
  SetLength(Result, Length(Found));
  for I := 0 to High(Found) do
  begin
    Result[I].Scheme := Found[I].Group(1);
    Result[I].Realm := Found[I].Group(3);
    Result[I].HasRealm := True;
    { allowed, but not good }
    if Found[I].Group(2) = '' then
      Warn('Basic Auth Realm was unquoted', EUserWarning);
    Found[I].Free;
  end;
  { a challenge without a realm, or a scheme of another kind }
  if Result = nil then
  begin
    SetLength(Result, 1);
    Result[0].Scheme := FirstWord(Header);
    Result[0].Realm := '';
    Result[0].HasRealm := False;
  end;
end;

procedure TAbstractBasicAuthHandler.Declare;
begin
  inherited Declare;
  AddRequest('http', @HttpRequest);
  AddRequest('https', @HttpRequest);
  AddResponse('http', @HttpResponse);
  AddResponse('https', @HttpResponse);
end;

function TAbstractBasicAuthHandler.HttpErrorAuthReqed(const AuthReq, Host:
  string; Req: TUrlRequest; Headers: THTTPMessage): TUrlResponse;
var
  Lines: TStringArray;
  Challenges: TChallenges;
  I, J: Integer;
  Unsupported: Boolean;
  Scheme: string;
begin
  { host may be an authority (without userinfo) or a URL with an authority }
  Result := nil;
  { the header may come more than once }
  Lines := Headers.GetAll(AuthReq);
  Unsupported := False;
  Scheme := '';
  for I := 0 to High(Lines) do
  begin
    Challenges := ParseRealm(Lines[I]);
    for J := 0 to High(Challenges) do
    begin
      Scheme := Challenges[J].Scheme;
      if LowerCase(Scheme) <> 'basic' then
        Unsupported := True
      else if Challenges[J].HasRealm then
        { Use the first matching Basic challenge. Ignore following
          challenges even if they use the Basic scheme. }
        Exit(RetryHttpBasicAuth(Host, Req, Challenges[J].Realm));
    end;
  end;
  { only if there was no Basic challenge that could be used }
  if Unsupported then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('AbstractBasicAuthHandler does not support ' +
      'the following scheme: ' + PythonReprStr(Scheme));
end;

function TAbstractBasicAuthHandler.RetryHttpBasicAuth(const Host: string;
  Req: TUrlRequest; const Realm: string): TUrlResponse;
var
  User, Pw, Auth, Old: string;
begin
  { no login is known }
  if not FPasswd.FindUserPassword(Realm, Host, User, Pw) then
    Exit(nil);
  Auth := 'Basic ' + B64Encode(BytesOf(User + ':' + Pw));
  { the same login has failed already }
  if Req.TryGetHeader(FAuthHeader, Old) and (Old = Auth) then
    Exit(nil);
  Req.AddUnredirectedHeader(FAuthHeader, Auth);
  Result := Parent.Open(Req, Req.Timeout);
end;

function TAbstractBasicAuthHandler.HttpRequest(Req: TUrlRequest):
  TUrlRequest;
var
  User, Pw: string;
begin
  Result := Req;
  { only if the server has accepted this login before }
  if not (FPasswd is TPasswordMgrWithPriorAuth) or
    not TPasswordMgrWithPriorAuth(FPasswd).IsAuthenticated(Req.FullUrl) then
    Exit;
  if not Req.HasHeader('Authorization') then
  begin
    if not FPasswd.FindUserPassword(RealmNone, Req.FullUrl, User, Pw) then
    begin
      { Python makes these words out of the missing values }
      User := 'None';
      Pw := 'None';
    end;
    Req.AddUnredirectedHeader('Authorization', 'Basic ' +
      B64Encode(BytesOf(User + ':' + Pw)));
  end;
end;

function TAbstractBasicAuthHandler.HttpResponse(Req: TUrlRequest;
  Resp: TUrlResponse): TUrlResponse;
begin
  if (FPasswd is TPasswordMgrWithPriorAuth) and (Resp <> nil) then
    { a login that has worked can be sent at once the next time }
    TPasswordMgrWithPriorAuth(FPasswd).UpdateAuthenticated([Req.FullUrl],
      (Resp.Code >= 200) and (Resp.Code < 300));
  Result := Resp;
end;

constructor THTTPBasicAuthHandler.Create(APasswd: TPasswordMgr);
begin
  inherited Create(APasswd);
  AuthHeader := 'Authorization';
end;

procedure THTTPBasicAuthHandler.Declare;
begin
  inherited Declare;
  AddError(401, @HttpError401);
end;

function THTTPBasicAuthHandler.HttpError401(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
begin
  Result := HttpErrorAuthReqed('www-authenticate', Req.FullUrl, Req,
    Headers);
end;

constructor TProxyBasicAuthHandler.Create(APasswd: TPasswordMgr);
begin
  inherited Create(APasswd);
  AuthHeader := 'Proxy-authorization';
end;

procedure TProxyBasicAuthHandler.Declare;
begin
  inherited Declare;
  AddError(407, @HttpError407);
end;

function TProxyBasicAuthHandler.HttpError407(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
begin
  { HttpErrorAuthReqed requires that there is no userinfo component in
    authority. Assume there isn't one, since urllib.request does not (and
    should not, RFC 3986 s. 3.2.1) support requests for URLs containing
    userinfo. }
  Result := HttpErrorAuthReqed('proxy-authenticate', Req.Host, Req,
    Headers);
end;

procedure TAbstractDigestAuthHandler.ResetRetryCount;
begin
  FRetried := 0;
end;

function TAbstractDigestAuthHandler.HttpErrorAuthReqed(const AHeader, Host:
  string; Req: TUrlRequest; Headers: THTTPMessage): TUrlResponse;
var
  Auth, Scheme: string;
begin
  Result := nil;
  if FRetried > 5 then
    { Don't fail endlessly - if we failed once, we'll probably fail a second
      time. }
    { DOWNPORT: raise -> error code }
    raise EHTTPError.Create(Req.FullUrl, 401, 'digest auth failed', Headers,
      nil);
  Inc(FRetried);
  Auth := Headers.Get(AHeader);
  { the server did not say what it wants }
  if Auth = '' then
    Exit;
  Scheme := FirstWord(Auth);
  if LowerCase(Scheme) = 'digest' then
    Result := RetryHttpDigestAuth(Req, Auth)
  { Basic is left to the other handler }
  else if LowerCase(Scheme) <> 'basic' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('AbstractDigestAuthHandler does not support ' +
      'the following scheme: ''' + Scheme + '''');
end;

function TAbstractDigestAuthHandler.RetryHttpDigestAuth(Req: TUrlRequest;
  const Auth: string): TUrlResponse;
var
  Token, Challenge, Value, Old: string;
  Parts, Filled: TStringArray;
  I: Integer;
begin
  { the word Digest, then the values }
  Unpack2(Auth, ' ', Token, Challenge);
  Parts := ParseHttpList(Challenge);
  Filled := nil;
  for I := 0 to High(Parts) do
    { empty parts between commas }
    if Parts[I] <> '' then
      AppendStr(Filled, Parts[I]);
  Value := GetAuthorization(Req, ParseKeqvList(Filled));
  { no login is known, or a value is missing }
  if Value = '' then
    Exit(nil);
  Value := 'Digest ' + Value;
  { the same answer has failed already }
  if Req.FHeaders.TryGet(FAuthHeader, Old) and (Old = Value) then
    Exit(nil);
  Req.AddUnredirectedHeader(FAuthHeader, Value);
  Result := Parent.Open(Req, Req.Timeout);
end;

function TAbstractDigestAuthHandler.GetCNonce(const Nonce: string): string;
begin
  { The cnonce-value is an opaque quoted string value provided by the client
    and used by both client and server to avoid chosen plaintext attacks, to
    provide mutual authentication, and to provide some message integrity
    protection. This isn't a fabulous effort, but it's probably Good
    Enough. }
  { the count, the time and random bytes, mixed by a hash }
  Result := Copy(HexOf(Sha1(BytesOf(Format('%d:%s:%s:', [FNonceCount, Nonce,
    TimeX.CTime]) + BytesToRaw(OsUrandom(8))))), 1, 16);
end;

function TAbstractDigestAuthHandler.GetAuthorization(Req: TUrlRequest;
  const Chal: TUrlDict): string;
var
  Realm, Nonce, Qop, Algorithm, Opaque, User, Pw: string;
  HasQop: Boolean;
  A1, A2, Respdig, NcValue, CNonce: string;

  { x.encode('ascii') hashed }
  function H(const S: string): string;
  var
    B: TByteArray;
  begin
    { the names and values must be plain ASCII }
    B := BytesOf(EncodeText(S, True));
    if Algorithm = 'MD5' then
      Result := HexOf(Md5(B))
    else
      Result := HexOf(Sha1(B));
  end;

begin
  { without these no answer is possible }
  if not Chal.TryGet('realm', Realm) or not Chal.TryGet('nonce', Nonce) then
    Exit('');
  { how the server wants the answer to be protected }
  HasQop := Chal.TryGet('qop', Qop);
  Algorithm := Chal.Get('algorithm', 'MD5');
  { mod_digest doesn't send an opaque, even though it isn't supposed to be
    optional }
  Opaque := Chal.Get('opaque');

  { XXX MD5-sess }
  if (Algorithm <> 'MD5') and (Algorithm <> 'SHA') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unsupported digest authentication ' +
      'algorithm ' + PythonReprStr(Algorithm));

  if not FPasswd.FindUserPassword(Realm, Req.FullUrl, User, Pw) then
    Exit('');

  { the two texts of RFC 2617, for the login and for the request }
  A1 := User + ':' + Realm + ':' + Pw;
  { XXX selector: what about proxies and full urls }
  A2 := Req.GetMethod + ':' + Req.Selector;
  NcValue := '';
  CNonce := '';
  { NOTE: As per RFC 2617, when server sends "auth,auth-int", the client
    could use either `auth` or `auth-int` to the response back. we use `auth`
    to send the response back. }
  { the older form without a count }
  if not HasQop then
    Respdig := H(H(A1) + ':' + Nonce + ':' + H(A2))
  else if InStrings('auth', SplitOn(Qop, ',')) then
  begin
    { the server sees by the count that no answer is used twice }
    if FHasLastNonce and (Nonce = FLastNonce) then
      Inc(FNonceCount)
    else
    begin
      FNonceCount := 1;
      FLastNonce := Nonce;
      FHasLastNonce := True;
    end;
    NcValue := LowerCase(IntToHex(FNonceCount, 8));
    CNonce := GetCNonce(Nonce);
    Respdig := H(H(A1) + ':' + Nonce + ':' + NcValue + ':' + CNonce +
      ':auth:' + H(A2));
  end
  else
    { XXX handle auth-int. }
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('qop ''' + Qop + ''' is not supported.');

  { all values that the server needs to do the same sum }
  Result := 'username="' + User + '", realm="' + Realm + '", nonce="' +
    Nonce + '", uri="' + Req.Selector + '", response="' + Respdig + '"';
  if Opaque <> '' then
    Result := Result + ', opaque="' + Opaque + '"';
  Result := Result + ', algorithm="' + Algorithm + '"';
  if Qop <> '' then
    Result := Result + ', qop=auth, nc=' + NcValue + ', cnonce="' + CNonce +
      '"';
end;

constructor THTTPDigestAuthHandler.Create(APasswd: TPasswordMgr);
begin
  inherited Create(APasswd);
  AuthHeader := 'Authorization';
  HandlerOrder := 490;  { before Basic auth }
end;

procedure THTTPDigestAuthHandler.Declare;
begin
  inherited Declare;
  AddError(401, @HttpError401);
end;

function THTTPDigestAuthHandler.HttpError401(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
begin
  Result := HttpErrorAuthReqed('www-authenticate',
    UrlParse(Req.FullUrl).Netloc, Req, Headers);
  { the login is over }
  ResetRetryCount;
end;

constructor TProxyDigestAuthHandler.Create(APasswd: TPasswordMgr);
begin
  inherited Create(APasswd);
  AuthHeader := 'Proxy-Authorization';
  HandlerOrder := 490;  { before Basic auth }
end;

procedure TProxyDigestAuthHandler.Declare;
begin
  inherited Declare;
  AddError(407, @HttpError407);
end;

function TProxyDigestAuthHandler.HttpError407(Req: TUrlRequest;
  Resp: TUrlResponse; Code: Integer; const Msg: string;
  Headers: THTTPMessage): TUrlResponse;
begin
  Result := HttpErrorAuthReqed('proxy-authenticate', Req.Host, Req,
    Headers);
  ResetRetryCount;
end;

{ ---- http and https ---- }

constructor TAbstractHTTPHandler.Create(ADebugLevel: Integer);
begin
  inherited Create;
  { above 0, the traffic is shown }
  FDebugLevel := ADebugLevel;
end;

function TAbstractHTTPHandler.DoRequest(Req: TUrlRequest): TUrlRequest;
var
  Scheme, Rest, SelHost, SelPath, Name: string;
  Found: Boolean;
  I: Integer;
begin
  if Req.Host = '' then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('no host given');

  if Req.HasData then  { POST }
  begin
    if Req.FData.Kind = bkText then
      { DOWNPORT: raise -> error code }
      raise EPyTypeError.Create('POST data should be bytes, an iterable of ' +
        'bytes, or a file object. It cannot be of type str.');
    { the usual type of a form }
    if not Req.HasHeader('Content-type') then
      Req.AddUnredirectedHeader('Content-type',
        'application/x-www-form-urlencoded');
    { the length if it is known, or else in pieces }
    if not Req.HasHeader('Content-length') and
      not Req.HasHeader('Transfer-encoding') then
      if Req.FData.Kind = bkBytes then
        Req.AddUnredirectedHeader('Content-length',
          IntToStr(Length(Req.FData.Data)))
      else
        Req.AddUnredirectedHeader('Transfer-encoding', 'chunked');
  end;

  SelHost := Req.Host;
  { the header names the real host and not the proxy }
  if Req.HasProxy then
  begin
    SplitType(Req.Selector, Scheme, Rest, Found);
    SplitHost(Rest, SelHost, SelPath, Found);
  end;
  if not Req.HasHeader('Host') then
    Req.AddUnredirectedHeader('Host', SelHost);
  { the headers of the opener do not replace those of the request }
  for I := 0 to Parent.AddHeaders.Count - 1 do
  begin
    Name := Capitalize(Parent.AddHeaders.KeyAt(I));
    if not Req.HasHeader(Name) then
      Req.AddUnredirectedHeader(Name, Parent.AddHeaders.ValueAt(I));
  end;
  Result := Req;
end;

function TAbstractHTTPHandler.DoOpen(Req: TUrlRequest): TUrlResponse;
const
  PROXY_AUTH = 'Proxy-Authorization';
var
  Conn: THTTPConnection;
  Resp: THTTPResponse;
  Merged, Titled: TUrlDict;
  Headers: array of THTTPHeader;
  I: Integer;
  Auth: string;
begin
  if Req.Host = '' then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('no host given');

  { headers for this request alone win }
  Merged := Req.FUnredirected;
  for I := 0 to Req.FHeaders.Count - 1 do
    if not Merged.Contains(Req.FHeaders.KeyAt(I)) then
      Merged.SetItem(Req.FHeaders.KeyAt(I), Req.FHeaders.ValueAt(I));

  { TODO(jhylton): Should this be redesigned to handle persistent
    connections?

    We want to make an HTTP/1.1 request, but the response isn't prepared to
    deal with a persistent connection. It will try to read all remaining data
    from the socket, which will block while the server waits for the next
    request. So make sure the connection gets closed after the (only)
    request. }
  Merged.SetItem('Connection', 'close');
  Titled := Default(TUrlDict);
  for I := 0 to Merged.Count - 1 do
    { servers may expect names such as Content-Type }
    Titled.SetItem(TitleCase(Merged.KeyAt(I)), Merged.ValueAt(I));

  { will parse host:port }
  Conn := NewConnection(Req.Host, Req.Timeout);
  try
    Conn.OnDebug := FOnDebug;
    Conn.SetDebuglevel(FDebugLevel);
    { a tunnel through the proxy }
    if Req.TunnelHost <> '' then
    begin
      Headers := nil;
      if Titled.TryGet(PROXY_AUTH, Auth) then
      begin
        SetLength(Headers, 1);
        Headers[0] := Header(PROXY_AUTH, Auth);
        { Proxy-Authorization should not be sent to origin server. }
        Titled.Remove(PROXY_AUTH);
      end;
      Conn.SetTunnel(Req.TunnelHost, -1, Headers);
    end;

    { all other headers go to the server }
    Headers := nil;
    SetLength(Headers, Titled.Count);
    for I := 0 to Titled.Count - 1 do
      Headers[I] := Header(Titled.KeyAt(I), Titled.ValueAt(I));
    try
      Conn.Request(Req.GetMethod, Req.Selector, Req.FData, Headers,
        Req.HasHeader('Transfer-encoding'));
    except
      on E: EPyOSError do  { timeout error }
        { DOWNPORT: raise -> error code }
        raise EURLError.CreateFrom(E);
    end;
    Resp := Conn.GetResponse;
  finally
    { The socket is closed here, or when the response goes away. }
    Conn.Free;
  end;
  { the address without the changes for a proxy }
  Resp.Url := Req.GetFullUrl;
  Result := TUrlResponse.CreateHttp(Resp, Req.GetFullUrl);
end;

procedure THTTPHandler.Declare;
begin
  inherited Declare;
  AddOpen('http', @HttpOpen);
  AddRequest('http', @DoRequest);
end;

function THTTPHandler.NewConnection(const Host: string;
  const Timeout: Double): THTTPConnection;
begin
  Result := THTTPConnection.Create(Host, -1, Timeout);
end;

function THTTPHandler.HttpOpen(Req: TUrlRequest): TUrlResponse;
begin
  Result := DoOpen(Req);
end;

constructor THTTPSHandler.Create(AContext: TSSLContext;
  ADebugLevel: Integer);
begin
  inherited Create(ADebugLevel);
  FContext := AContext;
end;

destructor THTTPSHandler.Destroy;
begin
  FOwnContext.Free;
  inherited Destroy;
end;

procedure THTTPSHandler.Declare;
begin
  inherited Declare;
  AddOpen('https', @HttpsOpen);
  AddRequest('https', @DoRequest);
end;

function THTTPSHandler.NewConnection(const Host: string;
  const Timeout: Double): THTTPConnection;
begin
  { made only when it is needed; 11 is HTTP/1.1 }
  if FContext = nil then
  begin
    FOwnContext := CreateHttpsContext(11);
    FContext := FOwnContext;
  end;
  Result := THTTPSConnection.Create(Host, -1, Timeout, FContext);
end;

function THTTPSHandler.HttpsOpen(Req: TUrlRequest): TUrlResponse;
begin
  Result := DoOpen(Req);
end;

{ ---- cookies, unknown types ---- }

constructor THTTPCookieProcessor.Create(ACookieJar: TCookieJarBase);
begin
  inherited Create;
  FCookieJar := ACookieJar;
end;

procedure THTTPCookieProcessor.Declare;
begin
  inherited Declare;
  AddRequest('http', @HttpRequest);
  AddRequest('https', @HttpRequest);
  AddResponse('http', @HttpResponse);
  AddResponse('https', @HttpResponse);
end;

function THTTPCookieProcessor.HttpRequest(Req: TUrlRequest): TUrlRequest;
begin
  { the cookies for this address }
  FCookieJar.AddCookieHeader(Req);
  Result := Req;
end;

function THTTPCookieProcessor.HttpResponse(Req: TUrlRequest;
  Resp: TUrlResponse): TUrlResponse;
begin
  { the new cookies that came with it }
  FCookieJar.ExtractCookies(Resp, Req);
  Result := Resp;
end;

procedure TUnknownHandler.Declare;
begin
  inherited Declare;
  AddOpen('unknown', @UnknownOpen);
end;

function TUnknownHandler.UnknownOpen(Req: TUrlRequest): TUrlResponse;
begin
  { DOWNPORT: raise -> error code }
  raise EURLError.Create('unknown url type: ' + Req.Kind);
  Result := nil;
end;

function ParseKeqvList(const L: TStringArray): TUrlDict;
var
  I: Integer;
  K, V: string;
begin
  Result := Default(TUrlDict);
  for I := 0 to High(L) do
  begin
    Unpack2(L[I], '=', K, V);
    if V = '' then
      { DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('string index out of range');
    { without the quotes around the value }
    if (V[1] = '"') and (V[Length(V)] = '"') then
      V := Copy(V, 2, Length(V) - 2);
    Result.SetItem(K, V);
  end;
end;

{ In particular, parse comma-separated lists where the elements of the list
  may include quoted-strings. A quoted-string could contain a comma. A
  non-quoted string could have quotes in the middle. Neither commas nor
  quotes count if they are escaped. Only double-quotes count, not
  single-quotes. }
function ParseHttpList(const S: string): TStringArray;
var
  Part: string;
  Escape, Quoted: Boolean;
  I: Integer;
begin
  Result := nil;
  Part := '';
  Escape := False;
  Quoted := False;
  for I := 1 to Length(S) do
  begin
    { the character after a backslash is taken as it is }
    if Escape then
    begin
      Part := Part + S[I];
      Escape := False;
      Continue;
    end;
    if Quoted then
    { inside quotes a comma does not count }
    begin
      if S[I] = '\' then
      begin
        Escape := True;
        Continue;
      end;
      if S[I] = '"' then
        Quoted := False;
      Part := Part + S[I];
      Continue;
    end;
    { the end of an element }
    if S[I] = ',' then
    begin
      AppendStr(Result, StripText(Part));
      Part := '';
      Continue;
    end;
    if S[I] = '"' then
      Quoted := True;
    Part := Part + S[I];
  end;
  { append last part }
  if Part <> '' then
    AppendStr(Result, StripText(Part));
end;

{ ---- files ---- }

{ email.message_from_string for the headers that are made here }
function HeadersOf(const Names, Values: array of string): THTTPMessage;
var
  I: Integer;
begin
  Result := THTTPMessage.Create;
  for I := 0 to High(Names) do
    Result.SetRaw(Names[I], Values[I]);
end;

{ email.utils.formatdate(T, usegmt=True) }
function HttpDate(const T: Double): string;
const
  DAYS: array[0..6] of string = ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat',
    'Sun');
  MONTHS: array[1..12] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
var
  S: TStructTime;
begin
  S := GmTime(T);
  Result := Format('%s, %.2d %s %.4d %.2d:%.2d:%.2d GMT', [DAYS[S.TmWday],
    S.TmMday, MONTHS[S.TmMon], S.TmYear, S.TmHour, S.TmMin, S.TmSec]);
end;

function Url2Pathname(const Pathname: string): string;
begin
{$IFDEF WINDOWS}
  Result := NtUrl2Path.Url2Pathname(Pathname);
{$ELSE}
  Result := Pathname;
  if StartsWith(Result, '///') then
    { Skip past any authority sections. }
    Result := Copy(Result, 3, MaxInt)
  else if StartsWith(Result, '//localhost/') then
    { Skip past the localhost authority. }
    Result := Copy(Result, 12, MaxInt);
  { as bytes, so names that are no UTF-8 stay what they are }
  Result := BytesToRaw(UnquoteToBytes(Result));
{$ENDIF}
end;

function Pathname2Url(const Pathname: string): string;
begin
{$IFDEF WINDOWS}
  Result := NtUrl2Path.Pathname2Url(Pathname);
{$ELSE}
  Result := Pathname;
  if StartsWith(Result, '//') then
    { Add explicitly empty authority to avoid interpreting the path as
      authority. }
    Result := '//' + Result;
  Result := QuoteFromBytes(BytesOf(Result));
{$ENDIF}
end;

procedure TFileHandler.Declare;
begin
  inherited Declare;
  AddOpen('file', @FileOpen);
end;

{ Use local file or FTP depending on form of URL }
function TFileHandler.FileOpen(Req: TUrlRequest): TUrlResponse;
var
  Url: string;
begin
  Url := Req.Selector;
  { a host is named, which is not this computer }
  if (Copy(Url, 1, 2) = '//') and (Copy(Url, 3, 1) <> '/') and
    (Req.Host <> '') and (Req.Host <> 'localhost') then
  begin
    { perhaps one of the addresses of this computer }
    if not InStrings(Req.Host, GetNames) then
      { DOWNPORT: raise -> error code }
      raise EURLError.Create('file:// scheme is supported only on ' +
        'localhost');
    Result := nil;
  end
  else
    Result := OpenLocalFile(Req);
end;

var
  { FileHandler.names }
  LocalNames: TStringArray;

function TFileHandler.GetNames: TStringArray;
var
  More: TStringArray;
  I: Integer;
begin
  { asked for only once }
  if LocalNames = nil then
    try
      LocalNames := GetHostByNameEx('localhost').Addresses;
      More := GetHostByNameEx(GetHostName).Addresses;
      for I := 0 to High(More) do
        AppendStr(LocalNames, More[I]);
    except
      on E: EPyGaiError do
      begin
        { without its own name, only the local address }
        LocalNames := nil;
        AppendStr(LocalNames, GetHostByName('localhost'));
      end;
    end;
  Result := LocalNames;
end;

{ _safe_gethostbyname; '' for None }
function SafeGetHostByName(const Host: string): string;
begin
  try
    Result := GetHostByName(Host);
  except
    on E: EPyGaiError do
      Result := '';
  end;
end;

{ not entirely sure what the rules are here }
function TFileHandler.OpenLocalFile(Req: TUrlRequest): TUrlResponse;
var
  Host, FileName, LocalFile, MType, Port, Name, OrigUrl: string;
  Stats: TOsStatResult;
  HasPort: Boolean;
  Headers: THTTPMessage;
begin
  Result := nil;
  Host := Req.Host;
  FileName := Req.Selector;
  LocalFile := Url2Pathname(FileName);
  try
    Stats := OsStat(LocalFile);
    MType := GuessTypeOnly(FileName);
    { the type is not known }
    if MType = '' then
      MType := 'text/plain';
    HasPort := False;
    if Host <> '' then
    begin
      SplitPort(Host, Name, Port, HasPort);
      Host := Name;
    end;
    { only files of this computer }
    if (Host = '') or (not HasPort and InStrings(SafeGetHostByName(Host),
      GetNames)) then
    begin
      OrigUrl := 'file://' + Host + FileName;
      Headers := HeadersOf(['Content-type', 'Content-length',
        'Last-modified'], [MType, IntToStr(Stats.st_size),
        HttpDate(Stats.st_mtime)]);
      try
        Result := TUrlResponse.Create(TBinaryIOBase(IoOpen(LocalFile,
          'rb')), Headers, OrigUrl);
      except
        { the response did not take them }
        Headers.Free;
        raise;
      end;
      Exit;
    end;
  except
    on E: EPyOSError do
      { DOWNPORT: raise -> error code }
      raise EURLError.CreateFrom(E);
  end;
  { DOWNPORT: raise -> error code }
  raise EURLError.Create('file not on local host');
end;

{ ---- ftp ---- }

type
  TFtpWrapper = class(TInterfacedObject, IFtpWrapper)
  private
    FUser, FPasswd, FHost: string;
    FPort: Integer;
    FDirs: TStringArray;
    { how long to wait for the server }
    FTimeout: Double;
    { how many files are being read }
    FRefs: Integer;
    FKeepAlive, FBusy: Boolean;
    FFtp: TFTPClient;
    procedure Init;
    procedure EndTransfer;
    procedure RealClose;
  public
    constructor Create(const AUser, APasswd, AHost: string; APort: Integer;
      const ADirs: TStringArray; const ATimeout: Double;
      APersistent: Boolean);
    destructor Destroy; override;
    function RetrFile(const FileName, Kind: string; out Len: Int64):
      TBinaryIOBase;
    procedure FileClose;
    procedure CloseConnection;
    function FileCloser: TCloseHook;
  end;

function JoinDirs(const Dirs: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Dirs) do
  begin
    if I > 0 then
      Result := Result + '/';
    Result := Result + Dirs[I];
  end;
end;

constructor TFtpWrapper.Create(const AUser, APasswd, AHost: string;
  APort: Integer; const ADirs: TStringArray; const ATimeout: Double;
  APersistent: Boolean);
begin
  inherited Create;
  FUser := AUser;
  FPasswd := APasswd;
  FHost := AHost;
  FPort := APort;
  FDirs := ADirs;
  FTimeout := ATimeout;
  FKeepAlive := APersistent;
  Init;
end;

destructor TFtpWrapper.Destroy;
begin
  { also closes the connection }
  FFtp.Free;
  inherited Destroy;
end;

procedure TFtpWrapper.Init;
begin
  FBusy := False;
  { a new connection after an error }
  FreeAndNil(FFtp);
  FFtp := TFTPClient.Create;
  FFtp.Connect(FHost, FPort, FTimeout);
  FFtp.Login(FUser, FPasswd);
  FFtp.Cwd(JoinDirs(FDirs));
end;

function TFtpWrapper.RetrFile(const FileName, Kind: string; out Len: Int64):
  TBinaryIOBase;
var
  Cmd, Dir: string;
  IsDir, Known: Boolean;
  Conn: TPySocket;
begin
  { the former file must be finished }
  EndTransfer;
  IsDir := (Kind = 'd') or (Kind = 'D');
  if IsDir then
    Cmd := 'TYPE A'
  else
    Cmd := 'TYPE ' + Kind;
  try
    FFtp.VoidCmd(Cmd);
  except
    on E: Exception do
    { only errors of FTP and of the network }
    begin
      if not FtpAllErrors(E) then
        raise;
      { the server may have closed the connection meanwhile }
      Init;
      FFtp.VoidCmd(Cmd);
    end;
  end;
  Conn := nil;
  Len := -1;
  if (FileName <> '') and not IsDir then
    { Try to retrieve as a file }
    try
      Conn := FFtp.NTransferCmd('RETR ' + FileName, '', False, Len, Known);
    except
      on E: EFtpErrorPerm do
        { 550 means that it is no file, so try a folder }
        if Copy(E.Message, 1, 3) <> '550' then
          { DOWNPORT: raise -> error code }
          raise EURLError.Create('ftp error: ' + E.Message);
    end;
  if Conn = nil then
  begin
    { Set transfer mode to ASCII! }
    FFtp.VoidCmd('TYPE A');
    { Try a directory listing. Verify that directory exists. }
    Cmd := 'LIST';
    if FileName <> '' then
    begin
      { come back to this folder afterwards }
      Dir := FFtp.Pwd;
      try
        try
          FFtp.Cwd(FileName);
        except
          on E: EFtpErrorPerm do
            { DOWNPORT: raise -> error code }
            raise EURLError.Create('ftp error: error_perm(' +
              PythonReprStr(E.Message) + ')');
        end;
      finally
        FFtp.Cwd(Dir);
      end;
      Cmd := 'LIST ' + FileName;
    end;
    Conn := FFtp.NTransferCmd(Cmd, '', False, Len, Known);
  end;
  { the server did not tell the length }
  if not Known then
    Len := -1;
  FBusy := True;
  try
    Result := TBinaryIOBase(Conn.MakeFile('rb'));
    Inc(FRefs);
  finally
    { the socket itself goes with the stream }
    { the stream keeps the socket open }
    Conn.Release;
  end;
end;

procedure TFtpWrapper.EndTransfer;
begin
  if not FBusy then
    Exit;
  FBusy := False;
  try
    { the answer that ends the transfer }
    FFtp.VoidResp;
  except
    on E: Exception do
      if not FtpAllErrors(E) then
        raise;
  end;
end;

procedure TFtpWrapper.CloseConnection;
begin
  FKeepAlive := False;
  { else the last file closes it }
  if FRefs <= 0 then
    RealClose;
end;

procedure TFtpWrapper.FileClose;
begin
  EndTransfer;
  Dec(FRefs);
  { a kept connection stays open for the next file }
  if (FRefs <= 0) and not FKeepAlive then
    RealClose;
end;

function TFtpWrapper.FileCloser: TCloseHook;
begin
  Result := @FileClose;
end;

procedure TFtpWrapper.RealClose;
begin
  { also reads the last answer }
  EndTransfer;
  try
    FFtp.Close;
  except
    on E: Exception do
      if not FtpAllErrors(E) then
        raise;
  end;
end;

procedure TFTPHandler.Declare;
begin
  inherited Declare;
  AddOpen('ftp', @FtpOpen);
end;

function TFTPHandler.FtpOpen(Req: TUrlRequest): TUrlResponse;
var
  Host, Name, PortText, User, Passwd, UserInfo, Path, FileName, Kind, Attr,
    Value, MType: string;
  Port, I: Integer;
  Found: Boolean;
  Attrs, Dirs: TStringArray;
  Fw: IFtpWrapper;
  Fp: TBinaryIOBase;
  Len: Int64;
  Headers: THTTPMessage;
begin
  Host := Req.Host;
  if Host = '' then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('ftp error: no host given');
  SplitPort(Host, Name, PortText, Found);
  Host := Name;
  { the usual port is 21 }
  if Found then
    Port := ParseInt(PortText)
  else
    Port := FTP_PORT;

  { username/password handling }
  SplitUser(Host, UserInfo, Name, Found);
  Host := Name;
  User := '';
  Passwd := '';
  if Found and (UserInfo <> '') then
  begin
    SplitPasswd(UserInfo, User, Passwd, Found);
    if not Found then
      Passwd := '';
  end;
  Host := Unquote(Host);
  try
    { one address for the login and the cache }
    Host := GetHostByName(Host);
  except
    on E: EPyOSError do
      { DOWNPORT: raise -> error code }
      raise EURLError.CreateFrom(E);
  end;
  { the type may follow after a semicolon }
  SplitAttr(Req.Selector, Path, Attrs);
  Dirs := SplitOn(Path, '/');
  { after splitting, as a quoted slash belongs to a name }
  for I := 0 to High(Dirs) do
    Dirs[I] := Unquote(Dirs[I]);
  { the last part is the file }
  FileName := Dirs[High(Dirs)];
  SetLength(Dirs, Length(Dirs) - 1);
  { the path begins with a slash }
  if (Dirs <> nil) and (Dirs[0] = '') then
    Dirs := Copy(Dirs, 1, MaxInt);
  try
    Fw := ConnectFtp(User, Passwd, Host, Port, Dirs, Req.Timeout);
    { a file as it is, or the list of a folder }
    if FileName <> '' then
      Kind := 'I'
    else
      Kind := 'D';
    for I := 0 to High(Attrs) do
    begin
      SplitValue(Attrs[I], Attr, Value, Found);
      if (LowerCase(Attr) = 'type') and Found and
        InStrings(Value, ['a', 'A', 'i', 'I', 'd', 'D']) then
        Kind := UpperCase(Value);
    end;
    Fp := Fw.RetrFile(FileName, Kind, Len);
    Headers := THTTPMessage.Create;
    MType := GuessTypeOnly(Req.FullUrl);
    if MType <> '' then
      Headers.SetRaw('Content-type', MType);
    if Len >= 0 then
      Headers.SetRaw('Content-length', IntToStr(Len));
    Result := TUrlResponse.Create(Fp, Headers, Req.FullUrl);
    { the transfer ends when the response is closed }
    Result.SetCloseHook(Fw.FileCloser, Fw);
  except
    on E: Exception do
    begin
      if not FtpAllErrors(E) then
        raise;
      { DOWNPORT: raise -> error code }
      raise EURLError.CreateFrom(E);
    end;
  end;
end;

function TFTPHandler.ConnectFtp(const User, Passwd, Host: string;
  Port: Integer; const Dirs: TStringArray; const Timeout: Double):
  IFtpWrapper;
begin
  Result := TFtpWrapper.Create(User, Passwd, Host, Port, Dirs, Timeout,
    { closed after the file }
    False);
end;

{ XXX would be nice to have pluggable cache strategies
  XXX this stuff is definitely not thread safe }
constructor TCacheFTPHandler.Create;
begin
  inherited Create;
  { a connection is kept for 60 seconds }
  FDelay := 60;
  FMaxConns := 16;
end;

destructor TCacheFTPHandler.Destroy;
begin
  ClearCache;
  inherited Destroy;
end;

procedure TCacheFTPHandler.SetTimeout(const T: Double);
begin
  FDelay := T;
end;

procedure TCacheFTPHandler.SetMaxConns(M: Integer);
begin
  FMaxConns := M;
end;

function TCacheFTPHandler.GetCount: Integer;
begin
  Result := Length(FCache);
end;

procedure TCacheFTPHandler.Drop(I: Integer);
var
  J: Integer;
begin
  for J := I to High(FCache) - 1 do
    FCache[J] := FCache[J + 1];
  SetLength(FCache, Length(FCache) - 1);
end;

procedure TCacheFTPHandler.FindSoonest;
var
  I: Integer;
begin
  for I := 0 to High(FCache) do
    { the time when the next one becomes too old }
    if (I = 0) or (FCache[I].Until_ < FSoonest) then
      FSoonest := FCache[I].Until_;
end;

function TCacheFTPHandler.ConnectFtp(const User, Passwd, Host: string;
  Port: Integer; const Dirs: TStringArray; const Timeout: Double):
  IFtpWrapper;
var
  Key: string;
  I: Integer;
begin
  { a connection for each user, server, folder and timeout }
  Key := User + #0 + Host + #0 + IntToStr(Port) + #0 + JoinDirs(Dirs) + #0 +
    FloatToStr(Timeout);
  I := 0;
  while (I < Length(FCache)) and (FCache[I].Key <> Key) do
    Inc(I);
  if I = Length(FCache) then
  begin
    Result := TFtpWrapper.Create(User, Passwd, Host, Port, Dirs, Timeout,
      { stays open for more files }
      True);
    SetLength(FCache, I + 1);
    FCache[I].Key := Key;
    FCache[I].Conn := Result;
  end
  else
    Result := FCache[I].Conn;
  { each use makes it live longer }
  FCache[I].Until_ := PyTime + FDelay;
  CheckCache;
end;

procedure TCacheFTPHandler.CheckCache;
var
  T: Double;
  I: Integer;
begin
  { first check for old ones }
  T := PyTime;
  if FSoonest <= T then
    for I := High(FCache) downto 0 do
      if FCache[I].Until_ < T then
      begin
        { closes at once, or when its last file is finished }
        FCache[I].Conn.CloseConnection;
        Drop(I);
      end;
  FindSoonest;

  { then check the size }
  { the one that would end first makes room }
  if Length(FCache) = FMaxConns then
  begin
    for I := 0 to High(FCache) do
      if FCache[I].Until_ = FSoonest then
      begin
        Drop(I);
        Break;
      end;
    FindSoonest;
  end;
end;

procedure TCacheFTPHandler.ClearCache;
var
  I: Integer;
begin
  for I := 0 to High(FCache) do
    { files that are still open can be read to the end }
    FCache[I].Conn.CloseConnection;
  FCache := nil;
end;

{ ---- data URLs ---- }

procedure TDataHandler.Declare;
begin
  inherited Declare;
  AddOpen('data', @DataOpen);
end;

function TDataHandler.DataOpen(Req: TUrlRequest): TUrlResponse;
var
  Url, Scheme, Rest, MediaType, Text: string;
  Data: TByteArray;
  I: Integer;
begin
  { data URLs as specified in RFC 2397.

    ignores POSTed data

    syntax:
    dataurl   := "data:" [ mediatype ] [ ";base64" ] "," data
    mediatype := [ type "/" subtype ] *( ";" parameter )
    data      := *urlchar
    parameter := attribute "=" value }
  Url := Req.FullUrl;
  { the word data, the type, then the content }
  Unpack2(Url, ':', Scheme, Rest);
  Unpack2(Rest, ',', MediaType, Text);

  { Disallow control characters within mediatype. }
  { they could add lines to the headers }
  for I := 1 to Length(MediaType) do
    if MediaType[I] in [#0..#31, #127] then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(
        'Control characters not allowed in data: mediatype');

  { even base64 encoded data URLs might be quoted so unquote in any case: }
  Data := UnquoteToBytes(Text);
  if EndsWith(MediaType, ';base64') then
  begin
    { the content may have quoted characters inside base64 }
    Data := A2bBase64(Data);
    MediaType := Copy(MediaType, 1, Length(MediaType) - 7);
  end;
  if MediaType = '' then
    MediaType := 'text/plain;charset=US-ASCII';

  Result := TUrlResponse.Create(TBytesIO.Create(Data),
    HeadersOf(['Content-type', 'Content-length'], [MediaType,
    IntToStr(Length(Data))]), Url);
end;

{ ---- URLopener ---- }

type
  { response.fp of an answer that is an error: the bytes after the headers,
    just as they come }
  TRawBody = class(TBufferedIOBase)
  private
    FResp: THTTPResponse;
    function NeedFp(const What: string): TBinaryIOBase;
  protected
    function GetClosed: Boolean; override;
  public
    { takes over AResp }
    constructor Create(AResp: THTTPResponse);
    destructor Destroy; override;
    function PyClass: string; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function Readable: Boolean; override;
    procedure Close; override;
  end;

  { the io.StringIO of open_data }
  TDataText = class(TBytesIO);

const
  { how many connections the cache of open_ftp may have before it is
    pruned }
  MAXFTPCACHE = 10;

var
  { ftpcache }
  SharedFtpCache: TFtpCache = nil;

constructor TRawBody.Create(AResp: THTTPResponse);
begin
  inherited Create;
  FResp := AResp;
end;

destructor TRawBody.Destroy;
begin
  FResp.Free;
  inherited Destroy;
end;

function TRawBody.PyClass: string;
begin
  Result := '_io.BufferedReader';
end;

function TRawBody.GetClosed: Boolean;
begin
  Result := (FResp = nil) or (FResp.Fp = nil);
end;

function TRawBody.NeedFp(const What: string): TBinaryIOBase;
begin
  if GetClosed then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(What + ' of closed file');
  Result := FResp.Fp;
end;

function TRawBody.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := NeedFp('read').TryRead(Size, Data);
end;

function TRawBody.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := NeedFp('readinto').ReadInto(Buf, Count);
end;

function TRawBody.ReadLine(Limit: Int64): TByteArray;
begin
  Result := NeedFp('readline').ReadLine(Limit);
end;

function TRawBody.Readable: Boolean;
begin
  Result := True;
end;

procedure TRawBody.Close;
begin
  if FResp <> nil then
    FResp.Close;
end;

destructor TFtpCache.Destroy;
begin
  Clear;
  inherited Destroy;
end;

function TFtpCache.GetCount: Integer;
begin
  Result := Length(FKeys);
end;

procedure TFtpCache.Drop(I: Integer);
begin
  FConns[I].CloseConnection;
  Delete(FConns, I, 1);
  Delete(FKeys, I, 1);
end;

procedure TFtpCache.Clear;
begin
  while FKeys <> nil do
    Drop(High(FKeys));
end;

{ OSError(kind, text, filename), where kind is a text and no number }
function OpenerError(const Kind, Text: string; const FileRepr: string = ''):
  EPyOSError;
var
  Msg: string;
begin
  Msg := '[Errno ' + Kind + '] ' + Text;
  if FileRepr <> '' then
    Msg := Msg + ': ' + FileRepr;
  Result := EPyOSError.Create(Msg);
  Result.StrError := Text;
  Result.HasFilename := FileRepr <> '';
  Result.Filename := FileRepr;
end;

{ for a method of Python that has no parameter for data }
procedure NoDataFor(const Method: string; const Data: THTTPBody);
begin
  if Data.Kind <> bkNone then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('URLopener.' + Method +
      '() takes 2 positional arguments but 3 were given');
end;

{ base64 of a login, which is quoted in the URL }
function BasicLogin(const Quoted: string): string;
begin
  Result := Base64X.B64Encode(PyIO.BytesOf(UrlParser.Unquote(Quoted)));
end;

{ unwrap(_to_bytes(url)) }
function UnwrapAscii(const Url: string): string;
begin
  try
    Result := UrlParser.Unwrap(UrlParser.ToBytes(Url));
  except
    on E: EUrlParseError do
      { DOWNPORT: raise -> error code }
      raise EPyUnicodeError.Create(E.Message);
  end;
end;

procedure TUrlOpener.Init;
begin
  Warnings.Warn(StyleName + ' style of invoking requests is deprecated. ' +
    'Use newer urlopen functions/methods', EDeprecationWarning);
  AddHeaders.SetItem('User-Agent', 'Python-urllib/' + URLLIB_VERSION);
  AddHeaders.SetItem('Accept', '*/*');
  if SharedFtpCache = nil then
    SharedFtpCache := TFtpCache.Create;
  FtpCache := SharedFtpCache;
end;

constructor TUrlOpener.Create;
begin
  Create(GetProxies);
end;

constructor TUrlOpener.Create(const AProxies: TUrlDict; const AKeyFile,
  ACertFile: string);
begin
  inherited Create;
  Proxies := AProxies;
  KeyFile := AKeyFile;
  CertFile := ACertFile;
  Init;
end;

destructor TUrlOpener.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TUrlOpener.StyleName: string;
begin
  Result := 'URLopener';
end;

procedure TUrlOpener.Close;
begin
  Cleanup;
end;

procedure TUrlOpener.Cleanup;
var
  I: Integer;
begin
  for I := 0 to High(FTempFiles) do
    try
      Os.OsUnlink(FTempFiles[I]);
    except
      on E: EPyOSError do
        { it is gone already };
    end;
  FTempFiles := nil;
  for I := 0 to High(FCacheHeaders) do
    FCacheHeaders[I].Free;
  FCacheHeaders := nil;
  FCacheFiles := nil;
  FCacheUrls := nil;
end;

procedure TUrlOpener.AddHeader(const Name, Value: string);
begin
  AddHeaders.SetItem(Name, Value);
end;

function TUrlOpener.CacheIndex(const Url: string): Integer;
begin
  Result := High(FCacheUrls);
  while (Result >= 0) and (FCacheUrls[Result] <> Url) do
    Dec(Result);
end;

function TUrlOpener.OpenMethod(const AType: string): TOpenerMethod;
begin
  case AType of
    'http': Result := @OpenHttp;
    'https': Result := @OpenHttps;
    'file': Result := @OpenFile;
    'ftp': Result := @OpenFtp;
    'data': Result := @OpenData;
    { Python finds a method of this name, too }
    'unknown': Result := @OpenRest;
  else
    Result := nil;
  end;
end;

function TUrlOpener.OpenRest(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
begin
  Result := OpenUnknown(Url.Url, Data);
end;

function TUrlOpener.ErrorMethod(ErrCode: Integer): TOpenerErrorMethod;
begin
  Result := nil;
end;

function TUrlOpener.Open(const FullUrl: string): TUrlResponse;
begin
  Result := Open(FullUrl, NoBody);
end;

function TUrlOpener.Open(const FullUrl: string; const Data: THTTPBody):
  TUrlResponse;
var
  Url, UrlType, Rest, Proxy, ProxyHost, Selector: string;
  Found, HasProxy: Boolean;
  Target: TOpenerUrl;
  Method: TOpenerMethod;
  I: Integer;
begin
  Url := UnwrapAscii(FullUrl);
  Url := UrlParser.Quote(Url, '%/:=&?~#+!$,;''@()*[]|');
  { Retrieve has it already }
  I := CacheIndex(Url);
  if I >= 0 then
    Exit(TUrlResponse.Create(TBinaryIOBase(PyIO.IoOpen(FCacheFiles[I],
      'rb')), CopyHeaders(FCacheHeaders[I]), Url));
  Target := Default(TOpenerUrl);
  UrlParser.SplitType(Url, UrlType, Rest, Found);
  if not Found then
    UrlType := 'file';
  Target.Url := Rest;
  HasProxy := Proxies.TryGet(UrlType, Proxy);
  if HasProxy then
  begin
    UrlParser.SplitType(Proxy, UrlType, ProxyHost, Found);
    if not Found then
      { DOWNPORT: raise -> error code }
      raise EPyTypeError.Create(
        'can only concatenate str (not "NoneType") to str');
    { the methods see that a proxy is meant }
    Target.IsProxy := True;
    UrlParser.SplitHost(ProxyHost, Target.Host, Selector, Target.HasHost);
    Target.Url := Url;
  end;
  FKind := UrlType;
  Method := OpenMethod(StringReplace(UrlType, '-', '_', [rfReplaceAll]));
  if not Assigned(Method) then
  begin
    if HasProxy and (Proxy <> '') then
      Exit(OpenUnknownProxy(Proxy, Url, Data));
    Exit(OpenUnknown(Url, Data));
  end;
  try
    Result := Method(Target, Data);
  except
    on E: EURLError do
      raise;
    on E: EPyOSError do
      { DOWNPORT: raise -> error code }
      raise OpenerError('socket error', E.Message);
  end;
end;

{ Overridable interface to open unknown URL type. }
function TUrlOpener.OpenUnknown(const FullUrl: string;
  const Data: THTTPBody): TUrlResponse;
var
  UrlType, Rest: string;
  Found: Boolean;
begin
  Result := nil;
  UrlParser.SplitType(FullUrl, UrlType, Rest, Found);
  if Found then
    UrlType := StringX.PythonReprStr(UrlType);
  { DOWNPORT: raise -> error code }
  raise OpenerError('url error', 'unknown url type', UrlType);
end;

{ Overridable interface to open unknown URL type. }
function TUrlOpener.OpenUnknownProxy(const Proxy, FullUrl: string;
  const Data: THTTPBody): TUrlResponse;
var
  UrlType, Rest: string;
  Found: Boolean;
begin
  Result := nil;
  UrlParser.SplitType(FullUrl, UrlType, Rest, Found);
  if not Found then
    UrlType := 'None';
  { DOWNPORT: raise -> error code }
  raise OpenerError('url error', 'invalid proxy for ' + UrlType,
    StringX.PythonReprStr(Proxy));
end;

{ os.path.splitext(path)[1] }
function ExtensionOf(const Path: string): string;
var
  Lib: TPathLib;
begin
{$IFDEF WINDOWS}
  Lib := OsPath.NtPathLib;
{$ELSE}
  Lib := OsPath.PosixPathLib;
{$ENDIF}
  try
    Result := Lib.SplitExt(Path).Tail;
  finally
    Lib.Free;
  end;
end;

{ External interface }
function TUrlOpener.Retrieve(const Url, FileName: string;
  ReportHook: TReportHook; const Data: THTTPBody; out Headers:
  THTTPMessage): string;
const
  BLOCK = 1024 * 8;
var
  Address, UrlType, Rest, Host, Path, Query, Value: string;
  Attrs: TStringArray;
  Found: Boolean;
  Resp: TUrlResponse;
  Tfp: TBinaryIOBase;
  Chunk: TByteArray;
  Size, Got: Int64;
  BlockNum, I: Integer;
begin
  Headers := nil;
  Address := UnwrapAscii(Url);
  I := CacheIndex(Address);
  if I >= 0 then
  begin
    Headers := CopyHeaders(FCacheHeaders[I]);
    Exit(FCacheFiles[I]);
  end;
  UrlParser.SplitType(Address, UrlType, Rest, Found);
  if (FileName = '') and (not Found or (UrlType = 'file')) then
    try
      { a local file needs no copy }
      Resp := OpenLocalFile(Rest);
      try
        Headers := CopyHeaders(Resp.Info);
      finally
        Resp.Free;
      end;
      UrlParser.SplitHost(Rest, Host, Path, Found);
      Exit(Url2Pathname(Path));
    except
      on E: EPyOSError do
        { Open tells what is wrong with it };
    end;
  Resp := Open(Address, Data);
  try
    Result := FileName;
    if Result = '' then
    begin
      { the temporary file ends as the one of the URL does }
      UrlParser.SplitHost(Rest, Host, Path, Found);
      UrlParser.SplitQuery(Path, Rest, Query, Found);
      UrlParser.SplitAttr(Rest, Path, Attrs);
      Result := Tempfile.MkstempPath(ExtensionOf(Path));
      { Cleanup deletes it }
      AppendStr(FTempFiles, Result);
    end;
    Tfp := TBinaryIOBase(PyIO.IoOpen(Result, 'wb'));
    try
      if UseTempCache then
      begin
        AppendStr(FCacheUrls, Address);
        AppendStr(FCacheFiles, Result);
        SetLength(FCacheHeaders, Length(FCacheUrls));
        FCacheHeaders[High(FCacheHeaders)] := CopyHeaders(Resp.Info);
      end;
      { the size is not known }
      Size := -1;
      Got := 0;
      BlockNum := 0;
      if Resp.Info.TryGet('Content-Length', Value) then
        Size := ParseInt(Value);
      if Assigned(ReportHook) then
        ReportHook(BlockNum, BLOCK, Size);
      repeat
        Chunk := Resp.Read(BLOCK);
        if Chunk = nil then
          Break;
        if Resp.Fp is TDataText then
          { DOWNPORT: raise -> error code }
          raise EPyTypeError.Create(
            'a bytes-like object is required, not ''str''');
        Inc(Got, Length(Chunk));
        Tfp.Write(Chunk);
        Inc(BlockNum);
        if Assigned(ReportHook) then
          ReportHook(BlockNum, BLOCK, Size);
      until False;
      Tfp.Close;
    finally
      Tfp.Free;
    end;
    { raise exception if actual size does not match content-length header }
    if (Size >= 0) and (Got < Size) then
      { DOWNPORT: raise -> error code }
      raise EContentTooShortError.Create(Format('retrieval incomplete: ' +
        'got only %d out of %d bytes', [Got, Size]), Result);
    Headers := CopyHeaders(Resp.Info);
  finally
    Resp.Free;
  end;
end;

function TUrlOpener.Retrieve(const Url, FileName: string;
  ReportHook: TReportHook): string;
var
  Headers: THTTPMessage;
begin
  Result := Retrieve(Url, FileName, ReportHook, NoBody, Headers);
  Headers.Free;
end;

{ Each method named Open<Type> knows how to open that type of URL }

{ the first half of _open_generic_http. Auth and ProxyAuth are the logins in
  base64, RealHost goes into the header Host; '' stands for None. }
procedure TUrlOpener.SplitGenericUrl(const Url: TOpenerUrl; out Host,
  Selector, Rest, RealHost, Auth, ProxyAuth: string);
var
  UrlType, Login, ProxyLogin, Name: string;
  Found: Boolean;
begin
  Login := '';
  ProxyLogin := '';
  RealHost := '';
  if not Url.IsProxy then
  begin
    Rest := Url.Url;
    UrlParser.SplitHost(Rest, Host, Selector, Found);
    if Host <> '' then
    begin
      UrlParser.SplitUser(Host, Login, Name, Found);
      Host := UrlParser.Unquote(Name);
    end;
    RealHost := Host;
  end
  else
  begin
    if not Url.HasHost then
      { DOWNPORT: raise -> error code }
      raise EPyAttributeError.Create(
        '''NoneType'' object has no attribute ''rpartition''');
    Selector := Url.Url;
    { check whether the proxy contains authorization information }
    UrlParser.SplitUser(Url.Host, ProxyLogin, Host, Found);
    { now we proceed with the url we want to obtain }
    UrlParser.SplitType(Selector, UrlType, Rest, Found);
    if UrlType = 'http' then
    begin
      UrlParser.SplitHost(Rest, RealHost, Name, Found);
      { the login must not go to the proxy }
      if RealHost <> '' then
      begin
        UrlType := RealHost;
        UrlParser.SplitUser(UrlType, Login, RealHost, Found);
      end;
      if Login <> '' then
        Selector := 'http://' + RealHost + Name;
      if ProxyBypass(RealHost) then
        Host := RealHost;
    end;
  end;
  if Host = '' then
    { DOWNPORT: raise -> error code }
    raise OpenerError('http error', 'no host given');
  Auth := '';
  ProxyAuth := '';
  if ProxyLogin <> '' then
    ProxyAuth := BasicLogin(ProxyLogin);
  if Login <> '' then
    Auth := BasicLogin(Login);
end;

{ Make an HTTP connection using connection_class. Url is the url to
  retrieval or a host, relative-path pair. Data is payload for a POST
  request or NoBody. }
function TUrlOpener.OpenGenericHttp(Secure: Boolean; const Url: TOpenerUrl;
  const Data: THTTPBody): TUrlResponse;
var
  Host, Selector, Rest, RealHost, Auth, ProxyAuth: string;
  Conn: THTTPConnection;
  Resp: THTTPResponse;
  Fields: TUrlDict;
  Headers: array of THTTPHeader;
  Raw: TRawBody;
  I: Integer;
begin
  SplitGenericUrl(Url, Host, Selector, Rest, RealHost, Auth, ProxyAuth);
  if Secure then
    Conn := HttpsConnection(Host)
  else
    Conn := THTTPConnection.Create(Host);
  try
    Fields := Default(TUrlDict);
    if ProxyAuth <> '' then
      Fields.SetItem('Proxy-Authorization', 'Basic ' + ProxyAuth);
    if Auth <> '' then
      Fields.SetItem('Authorization', 'Basic ' + Auth);
    if RealHost <> '' then
      Fields.SetItem('Host', RealHost);
    { Add Connection:close as we don't support persistent connections yet.
      This helps in closing the socket and avoiding ResourceWarning }
    Fields.SetItem('Connection', 'close');
    for I := 0 to AddHeaders.Count - 1 do
      Fields.SetItem(AddHeaders.KeyAt(I), AddHeaders.ValueAt(I));
    if Data.Kind <> bkNone then
      Fields.SetItem('Content-Type', 'application/x-www-form-urlencoded');
    Headers := nil;
    SetLength(Headers, Fields.Count);
    for I := 0 to Fields.Count - 1 do
      Headers[I] := HttpClient.Header(Fields.KeyAt(I), Fields.ValueAt(I));
    if Data.Kind <> bkNone then
      Conn.Request('POST', Selector, Data, Headers)
    else
      Conn.Request('GET', Selector, NoBody, Headers);
    try
      Resp := Conn.GetResponse;
    except
      on E: Exception do
        if HttpClient.IsBadStatusLine(E) then
          { something went wrong with the HTTP status line }
          { DOWNPORT: raise -> error code }
          raise EURLError.Create('http protocol error: bad status line')
        else
          raise;
    end;
  finally
    Conn.Free;
  end;

  { According to RFC 2616, "2xx" code indicates that the client's request
    was successfully received, understood, and accepted. }
  if (Resp.Status >= 200) and (Resp.Status < 300) then
    Exit(TUrlResponse.CreateHttp(Resp, 'http:' + Rest));
  Result := nil;
  Raw := TRawBody.Create(Resp);
  try
    Result := HttpError(Rest, Raw, Resp.Status, Resp.Reason, Resp.Msg,
      Data);
  finally
    if (Result <> nil) and (Result.Fp = Raw) then
      { Python closes it when the HTTPResponse goes away }
      Raw.Close
    else
      Raw.Free;
  end;
end;

{ Use HTTP protocol. }
function TUrlOpener.OpenHttp(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
begin
  Result := OpenGenericHttp(False, Url, Data);
end;

function TUrlOpener.HttpError(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
var
  Method: TOpenerErrorMethod;
begin
  { First check if there's a specific handler for this error }
  Method := ErrorMethod(ErrCode);
  if Assigned(Method) then
  begin
    Result := Method(Url, Fp, ErrCode, ErrMsg, Headers, Data);
    if Result <> nil then
      Exit;
  end;
  Result := HttpErrorDefault(Url, Fp, ErrCode, ErrMsg, Headers, Data);
end;

{ URLopener.http_error_default: closes the connection and raises }
procedure RaiseHttpError(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage);
begin
  Fp.Close;
  { DOWNPORT: raise -> error code }
  raise EHTTPError.Create(Url, ErrCode, ErrMsg, Headers, nil);
end;

function TUrlOpener.HttpErrorDefault(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
begin
  Result := nil;
  RaiseHttpError(Url, Fp, ErrCode, ErrMsg, Headers);
end;

type
  { frees its SSL context, too }
  TOwnHttpsConnection = class(THTTPSConnection)
  private
    FOwn: TSSLContext;
  public
    destructor Destroy; override;
  end;

destructor TOwnHttpsConnection.Destroy;
begin
  inherited Destroy;
  FOwn.Free;
end;

function TUrlOpener.HttpsConnection(const Host: string): THTTPConnection;
var
  Context: TSSLContext;
begin
  { 11 is HTTP/1.1 }
  Context := HttpClient.CreateHttpsContext(11);
  try
    { cert and key file means the user wants to authenticate }
    if (KeyFile <> '') or (CertFile <> '') then
      Context.LoadCertChain(CertFile, KeyFile);
    Result := TOwnHttpsConnection.Create(Host, -1, TimeoutDefault, Context);
  except
    Context.Free;
    raise;
  end;
  TOwnHttpsConnection(Result).FOwn := Context;
end;

{ Use HTTPS protocol. }
function TUrlOpener.OpenHttps(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
begin
  Result := OpenGenericHttp(True, Url, Data);
end;

{ Use local file or FTP depending on form of URL. }
function TUrlOpener.OpenFile(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
begin
  NoDataFor('open_file', Data);
  if Url.IsProxy then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('file error: proxy support for file protocol ' +
      'currently not implemented');
  if (Copy(Url.Url, 1, 2) = '//') and (Copy(Url.Url, 3, 1) <> '/') and
    (LowerCase(Copy(Url.Url, 3, 10)) <> 'localhost/') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'file:// scheme is supported only on localhost');
  Result := OpenLocalFile(Url.Url);
end;

{ localhost() and thishost() }
function IsThisHost(const Address: string): Boolean;
var
  Names: TStringArray;
begin
  if Address = SocketX.GetHostByName('localhost') then
    Exit(True);
  try
    Names := SocketX.GetHostByNameEx(SocketX.GetHostName).Addresses;
  except
    on E: EPyGaiError do
      Names := SocketX.GetHostByNameEx('localhost').Addresses;
  end;
  Result := InStrings(Address, Names);
end;

{ Use local file. }
function TUrlOpener.OpenLocalFile(const Url: string): TUrlResponse;
var
  Host, FileName, LocalName, MType, UrlFile, Name, Port: string;
  Stats: TOsStatResult;
  Found: Boolean;
  Headers: THTTPMessage;
begin
  UrlParser.SplitHost(Url, Host, FileName, Found);
  LocalName := Url2Pathname(FileName);
  try
    Stats := Os.OsStat(LocalName);
  except
    on E: EPyOSError do
      { DOWNPORT: raise -> error code }
      raise EURLError.Create(E.StrError);
  end;
  MType := Mimetypes.GuessTypeOnly(Url);
  if MType = '' then
    MType := 'text/plain';
  UrlFile := FileName;
  if Copy(FileName, 1, 1) = '/' then
    UrlFile := 'file://' + FileName;
  if Host <> '' then
  begin
    UrlParser.SplitPort(Host, Name, Port, Found);
    if (Port <> '') or not IsThisHost(SocketX.GetHostByName(Name)) then
      { DOWNPORT: raise -> error code }
      raise EURLError.Create('local file error: not on local host');
  end;
  Headers := HeadersOf(['Content-Type', 'Content-Length', 'Last-modified'],
    [MType, IntToStr(Stats.st_size), HttpDate(Stats.st_mtime)]);
  try
    Result := TUrlResponse.Create(TBinaryIOBase(PyIO.IoOpen(LocalName,
      'rb')), Headers, UrlFile);
  except
    Headers.Free;
    raise;
  end;
end;

{ Use FTP protocol. }
function TUrlOpener.OpenFtp(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
var
  Host, Name, PortText, User, Passwd, Login, Path, FileName, FileType, Attr,
    Value, MType, Key: string;
  Port, I: Integer;
  Found: Boolean;
  Attrs, Dirs: TStringArray;
  Fp: TBinaryIOBase;
  Len: Int64;
  Headers: THTTPMessage;
  Conn: IFtpWrapper;
begin
  NoDataFor('open_ftp', Data);
  if Url.IsProxy then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('ftp error: proxy support for ftp protocol ' +
      'currently not implemented');
  UrlParser.SplitHost(Url.Url, Name, Path, Found);
  if Name = '' then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('ftp error: no host given');
  UrlParser.SplitPort(Name, Host, PortText, Found);
  UrlParser.SplitUser(Host, Login, Name, Found);
  User := '';
  Passwd := '';
  if Login <> '' then
  begin
    UrlParser.SplitPasswd(Login, User, Passwd, Found);
    if not Found then
      Passwd := '';
  end;
  User := UrlParser.Unquote(User);
  Passwd := UrlParser.Unquote(Passwd);
  Host := SocketX.GetHostByName(UrlParser.Unquote(Name));
  if PortText = '' then
    Port := FTP_PORT
  else
    Port := ParseInt(PortText);
  UrlParser.SplitAttr(Path, Value, Attrs);
  Dirs := SplitOn(UrlParser.Unquote(Value), '/');
  FileName := Dirs[High(Dirs)];
  SetLength(Dirs, Length(Dirs) - 1);
  { the path begins with a slash; with two, it starts at the root }
  if (Dirs <> nil) and (Dirs[0] = '') then
    Delete(Dirs, 0, 1);
  if (Dirs <> nil) and (Dirs[0] = '') then
    Dirs[0] := '/';
  Key := User + #0 + Host + #0 + IntToStr(Port) + #0 + JoinDirs(Dirs);
  { XXX thread unsafe! }
  if FtpCache.Count > MAXFTPCACHE then
    { Prune the cache, rather arbitrarily }
    for I := FtpCache.Count - 1 downto 0 do
      if FtpCache.FKeys[I] <> Key then
        FtpCache.Drop(I);
  try
    I := FtpCache.Count - 1;
    while (I >= 0) and (FtpCache.FKeys[I] <> Key) do
      Dec(I);
    if I >= 0 then
      Conn := FtpCache.FConns[I]
    else
    begin
      Conn := TFtpWrapper.Create(User, Passwd, Host, Port, Dirs,
        TimeoutNone, True);
      AppendStr(FtpCache.FKeys, Key);
      SetLength(FtpCache.FConns, FtpCache.Count);
      FtpCache.FConns[High(FtpCache.FConns)] := Conn;
    end;
    if FileName = '' then
      FileType := 'D'
    else
      FileType := 'I';
    for I := 0 to High(Attrs) do
    begin
      UrlParser.SplitValue(Attrs[I], Attr, Value, Found);
      if (LowerCase(Attr) = 'type') and Found and
        InStrings(Value, ['a', 'A', 'i', 'I', 'd', 'D']) then
        FileType := UpperCase(Value);
    end;
    Fp := Conn.RetrFile(FileName, FileType, Len);
    Headers := THTTPMessage.Create;
    MType := Mimetypes.GuessTypeOnly('ftp:' + Url.Url);
    if MType <> '' then
      Headers.SetRaw('Content-Type', MType);
    if Len >= 0 then
      Headers.SetRaw('Content-Length', IntToStr(Len));
    Result := TUrlResponse.Create(Fp, Headers, 'ftp:' + Url.Url);
    Result.SetCloseHook(Conn.FileCloser, Conn);
  except
    on E: Exception do
    begin
      if not Ftplib.FtpAllErrors(E) then
        raise;
      { DOWNPORT: raise -> error code }
      raise EURLError.Create('ftp error: ' + E.Message);
    end;
  end;
end;

{ Use "data" URL. Ignores POSTed data; see TDataHandler.DataOpen for the
  syntax. }
function TUrlOpener.OpenData(const Url: TOpenerUrl; const Data: THTTPBody):
  TUrlResponse;
var
  MediaType, Text, Date, Size: string;
  I, Semi: Integer;
  IsBase64: Boolean;
begin
  if Url.IsProxy then
    { DOWNPORT: raise -> error code }
    raise EURLError.Create('data error: proxy support for data protocol ' +
      'currently not implemented');
  I := Pos(',', Url.Url);
  if I = 0 then
    { DOWNPORT: raise -> error code }
    raise OpenerError('data error', 'bad data URL');
  MediaType := Copy(Url.Url, 1, I - 1);
  Text := Copy(Url.Url, I + 1, MaxInt);
  if MediaType = '' then
    MediaType := 'text/plain;charset=US-ASCII';
  Semi := Length(MediaType);
  while (Semi > 0) and (MediaType[Semi] <> ';') do
    Dec(Semi);
  IsBase64 := False;
  if (Semi > 0) and (Pos('=', Copy(MediaType, Semi, MaxInt)) = 0) then
  begin
    { other names than base64 are dropped }
    IsBase64 := Copy(MediaType, Semi + 1, MaxInt) = 'base64';
    MediaType := Copy(MediaType, 1, Semi - 1);
  end;
  if IsBase64 then
    { XXX is this encoding/decoding ok? }
    Text := HttpClient.Latin1Text(PyIO.BytesToRaw(Binascii.A2bBase64(
      PyIO.BytesOf(Text))))
  else
    Text := UrlParser.Unquote(Text);
  Date := HttpDate(TimeX.PyTime);
  Size := IntToStr(Length(HttpClient.CodePoints(Text)));
  { the text begins with the headers }
  Text := 'Date: ' + Date + #10'Content-type: ' + MediaType +
    #10'Content-Length: ' + Size + #10#10 + Text;
  Result := TUrlResponse.Create(TDataText.Create(PyIO.BytesOf(Text)),
    HeadersOf(['Date', 'Content-type', 'Content-Length'],
    [Date, MediaType, Size]), Url.Url);
end;

{ ---- FancyURLopener ---- }

constructor TFancyUrlOpener.Create;
begin
  Create(GetProxies);
end;

constructor TFancyUrlOpener.Create(const AProxies: TUrlDict; const AKeyFile,
  ACertFile: string);
begin
  inherited Create(AProxies, AKeyFile, ACertFile);
  MaxTries := 10;
end;

function TFancyUrlOpener.StyleName: string;
begin
  Result := 'FancyURLopener';
end;

function TFancyUrlOpener.ErrorMethod(ErrCode: Integer): TOpenerErrorMethod;
begin
  case ErrCode of
    301, 302, 303: Result := @HttpError302;
    307, 308: Result := @HttpError307;
    401: Result := @HttpError401;
    407: Result := @HttpError407;
  else
    Result := inherited ErrorMethod(ErrCode);
  end;
end;

{ Default error handling -- don't raise an exception. }
function TFancyUrlOpener.HttpErrorDefault(const Url: string;
  Fp: TBinaryIOBase; ErrCode: Integer; const ErrMsg: string;
  Headers: THTTPMessage; const Data: THTTPBody): TUrlResponse;
begin
  Result := TUrlResponse.Create(Fp, CopyHeaders(Headers), 'http:' + Url,
    ErrCode);
end;

{ Error 302 -- relocated (temporarily). }
function TFancyUrlOpener.HttpError302(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
const
  RECURSION = 'Internal Server Error: Redirect Recursion';
var
  Method: TOpenerErrorMethod;
begin
  Inc(Tries);
  try
    if (MaxTries <> 0) and (Tries >= MaxTries) then
    begin
      Method := ErrorMethod(500);
      if not Assigned(Method) then
        Method := @HttpErrorDefault;
      Exit(Method(Url, Fp, 500, RECURSION, Headers, NoBody));
    end;
    Result := RedirectInternal(Url, Fp, ErrCode, ErrMsg, Headers, Data);
  finally
    Tries := 0;
  end;
end;

function TFancyUrlOpener.RedirectInternal(const Url: string;
  Fp: TBinaryIOBase; ErrCode: Integer; const ErrMsg: string;
  Headers: THTTPMessage; const Data: THTTPBody): TUrlResponse;
var
  NewUrl, Scheme: string;
  Empty: TUrlResponse;
begin
  if not Headers.TryGet('location', NewUrl) and
    not Headers.TryGet('uri', NewUrl) then
    Exit(nil);
  Fp.Close;

  { In case the server sent a relative URL, join with original: }
  NewUrl := UrlParser.UrlJoin(FKind + ':' + Url, NewUrl);

  { For security reasons, we don't allow redirection to anything other than
    http, https and ftp. }
  Scheme := UrlParser.UrlParse(NewUrl).Scheme;
  if not InStrings(Scheme, ['http', 'https', 'ftp', '']) then
  begin
    { the error has a file, but a closed one }
    Empty := TUrlResponse.Create(TBytesIO.Create, CopyHeaders(Headers),
      NewUrl, ErrCode);
    Empty.Close;
    { DOWNPORT: raise -> error code }
    raise EHTTPError.Create(NewUrl, ErrCode, ErrMsg +
      ' Redirection to url ''' + NewUrl + ''' is not allowed.', Headers,
      Empty);
  end;

  Result := Open(NewUrl);
end;

{ Error 307 and 308 -- relocated, but turn POST into error. }
function TFancyUrlOpener.HttpError307(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
begin
  if Data.Kind = bkNone then
    Result := HttpError302(Url, Fp, ErrCode, ErrMsg, Headers, Data)
  else
    Result := HttpErrorDefault(Url, Fp, ErrCode, ErrMsg, Headers, Data);
end;

{ the realm of the header that asks for a login; everything that is not a
  basic login raises }
function TFancyUrlOpener.AuthRealm(const AHeader, Url: string;
  Fp: TBinaryIOBase; ErrCode: Integer; const ErrMsg: string;
  Headers: THTTPMessage): string;
var
  Stuff, Scheme: string;
  M: TReMatch;
begin
  if not Headers.TryGet(AHeader, Stuff) then
    RaiseHttpError(Url, Fp, ErrCode, ErrMsg, Headers);
  M := Re.ReMatch('[ \t]*([^ \t]+)[ \t]+realm="([^"]*)"', Stuff);
  if M = nil then
    RaiseHttpError(Url, Fp, ErrCode, ErrMsg, Headers);
  Scheme := M.Group(1);
  Result := M.Group(2);
  M.Free;
  if (LowerCase(Scheme) <> 'basic') or not RetryAuth then
    RaiseHttpError(Url, Fp, ErrCode, ErrMsg, Headers);
end;

{ Error 401 -- authentication required.
  This function supports Basic authentication only. }
function TFancyUrlOpener.HttpError401(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
begin
  Result := RetryAuth401(FKind, Url, AuthRealm('www-authenticate', Url, Fp,
    ErrCode, ErrMsg, Headers), Data);
end;

{ Error 407 -- proxy authentication required.
  This function supports Basic authentication only. }
function TFancyUrlOpener.HttpError407(const Url: string; Fp: TBinaryIOBase;
  ErrCode: Integer; const ErrMsg: string; Headers: THTTPMessage;
  const Data: THTTPBody): TUrlResponse;
begin
  Result := RetryProxyAuth(FKind, Url, AuthRealm('proxy-authenticate', Url,
    Fp, ErrCode, ErrMsg, Headers), Data);
end;

{ host with this login }
function WithLogin(const User, Passwd, Host: string): string;
begin
  Result := UrlParser.Quote(User, '') + ':' + UrlParser.Quote(Passwd, '') +
    '@' + Host;
end;

{ retry_proxy_http_basic_auth and retry_proxy_https_basic_auth }
function TFancyUrlOpener.RetryProxyAuth(const Scheme, Url, Realm: string;
  const Data: THTTPBody): TUrlResponse;
var
  Host, Selector, UrlType, ProxyHost, ProxySelector, Proxy, User, Passwd:
    string;
  Found: Boolean;
  I: Integer;
begin
  UrlParser.SplitHost(Url, Host, Selector, Found);
  if not Proxies.TryGet(Scheme, Proxy) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + Scheme + '''');
  UrlParser.SplitType(Proxy, UrlType, ProxySelector, Found);
  UrlParser.SplitHost(ProxySelector, ProxyHost, Proxy, Found);
  I := Pos('@', ProxyHost);
  ProxyHost := Copy(ProxyHost, I + 1, MaxInt);
  GetUserPasswd(ProxyHost, Realm, I > 0, User, Passwd);
  if (User = '') and (Passwd = '') then
    Exit(nil);
  Proxies.SetItem(Scheme, Scheme + '://' + WithLogin(User, Passwd,
    ProxyHost) + Proxy);
  Result := Open(Scheme + '://' + Host + Selector, Data);
end;

{ retry_http_basic_auth and retry_https_basic_auth }
function TFancyUrlOpener.RetryAuth401(const Scheme, Url, Realm: string;
  const Data: THTTPBody): TUrlResponse;
var
  Host, Selector, User, Passwd: string;
  Found: Boolean;
  I: Integer;
begin
  UrlParser.SplitHost(Url, Host, Selector, Found);
  I := Pos('@', Host);
  Host := Copy(Host, I + 1, MaxInt);
  { a login that is there already was wrong }
  GetUserPasswd(Host, Realm, I > 0, User, Passwd);
  if (User = '') and (Passwd = '') then
    Exit(nil);
  Result := Open(Scheme + '://' + WithLogin(User, Passwd, Host) + Selector,
    Data);
end;

procedure TFancyUrlOpener.GetUserPasswd(const Host, Realm: string;
  ClearCache: Boolean; out User, Passwd: string);
var
  Key: string;
  I: Integer;
begin
  Key := Realm + '@' + LowerCase(Host);
  I := High(FAuthKeys);
  while (I >= 0) and (FAuthKeys[I] <> Key) do
    Dec(I);
  if I >= 0 then
  begin
    if not ClearCache then
    begin
      User := FAuthUsers[I];
      Passwd := FAuthPasswds[I];
      Exit;
    end;
    Delete(FAuthKeys, I, 1);
    Delete(FAuthUsers, I, 1);
    Delete(FAuthPasswds, I, 1);
  end;
  PromptUserPasswd(Host, Realm, User, Passwd);
  if (User <> '') or (Passwd <> '') then
  begin
    AppendStr(FAuthKeys, Key);
    AppendStr(FAuthUsers, User);
    AppendStr(FAuthPasswds, Passwd);
  end;
end;

{ Override this in a GUI environment! }
procedure TFancyUrlOpener.PromptUserPasswd(const Host, Realm: string;
  out User, Passwd: string);
begin
  Write('Enter username for ', Realm, ' at ', Host, ': ');
  Flush(Output);
  if Eof(Input) then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('EOF when reading a line');
  ReadLn(User);
  Passwd := Getpass.GetPass('Enter password for ' + User + ' in ' + Realm +
    ' at ' + Host + ': ');
end;

{ ---- proxy settings ---- }

function GetProxiesEnvironment: TUrlDict;
var
  Names: TStringArray;
  I, L: Integer;
  Name, Value: string;

  function IsProxy(const S: string): Boolean;
  begin
    L := Length(S);
    { for example http_proxy, and at least one character in front }
    Result := (L > 5) and (S[L - 5] = '_') and
      (LowerCase(Copy(S, L - 4, 5)) = 'proxy');
  end;

begin
  { in order to prefer lowercase variables, process environment in two
    passes: first matches any, second pass matches lowercase only }
  Result := Default(TUrlDict);
  Names := OsEnviron.Keys;
  for I := 0 to High(Names) do
    if IsProxy(Names[I]) then
    begin
      Value := OsEnviron.Get(Names[I]);
      if Value <> '' then
        Result.SetItem(PyStrLower(Copy(Names[I], 1, L - 6)), Value);
    end;
  { CVE-2016-1000110 - If we are running as CGI script, forget HTTP_PROXY
    (non-all-lowercase) as it may be set from the web server by a "Proxy:"
    header from the client. If "proxy" is lowercase, it will still be used
    thanks to the next block }
  if OsEnviron.Contains('REQUEST_METHOD') then
    Result.Remove('http');
  for I := 0 to High(Names) do
    { not case-folded, checking here for lower-case env vars only }
    if IsProxy(Names[I]) and EndsWith(Names[I], '_proxy') then
    begin
      Value := OsEnviron.Get(Names[I]);
      Name := PyStrLower(Copy(Names[I], 1, L - 6));
      if Value <> '' then
        Result.SetItem(Name, Value)
      { an empty lower case variable switches the proxy off }
      else
        Result.Remove(Name);
    end;
end;

function ProxyBypassEnvironment(const Host: string): Boolean;
begin
  Result := ProxyBypassEnvironment(Host, GetProxiesEnvironment);
end;

function ProxyBypassEnvironment(const Host: string;
  const Proxies: TUrlDict): Boolean;
var
  NoProxy, LowHost, HostOnly, Port, Name: string;
  Found: Boolean;
  Parts: TStringArray;
  I: Integer;
begin
  { don't bypass, if no_proxy isn't specified }
  if not Proxies.TryGet('no', NoProxy) then
    Exit(False);
  { '*' is special case for always bypass }
  if NoProxy = '*' then
    Exit(True);
  LowHost := PyStrLower(Host);
  { strip port off host }
  SplitPort(LowHost, HostOnly, Port, Found);
  { check if the host ends with any of the DNS suffixes }
  Parts := SplitOn(NoProxy, ',');
  for I := 0 to High(Parts) do
  begin
    Name := StripText(Parts[I]);
    if Name = '' then
      Continue;
    { .example.org and example.org mean the same }
    while (Name <> '') and (Name[1] = '.') do  { ignore leading dots }
      Delete(Name, 1, 1);
    Name := PyStrLower(Name);
    { the host itself, or a host with its port }
    if (HostOnly = Name) or (LowHost = Name) then
      Exit(True);
    Name := '.' + Name;
    { a host below this domain }
    if EndsWith(HostOnly, Name) or EndsWith(LowHost, Name) then
      Exit(True);
  end;
  { otherwise, don't bypass }
  Result := False;
end;

function HostFnMatch(const Name, Pat: string): Boolean;
begin
{$IFDEF WINDOWS}
  Result := FnMatch.FnMatch(Name, Pat, pfNt);
{$ELSE}
  Result := FnMatch.FnMatch(Name, Pat, pfPosix);
{$ENDIF}
end;

function ProxyBypassMacosxSysconf(const Host: string;
  ExcludeSimple: Boolean; const Exceptions: array of string): Boolean;
var
  HostOnly, Port, Base, MaskText: string;
  Found, HasIP: Boolean;
  HostIP, BaseIP: LongWord;
  Mask, Dots, I, J: Integer;
  M: TReMatch;
  Parts: TStringArray;
  A: TIpAddress;
begin
  SplitPort(Host, HostOnly, Port, Found);

  { Check for simple host names: }
  if (Pos('.', Host) = 0) and ExcludeSimple then
    Exit(True);

  HasIP := False;
  HostIP := 0;
  try
    A := ParseIpv4Address(HostOnly);
    HasIP := True;
    { as a number, to compare the first bits }
    HostIP := LongWord(A.Lo);
  except
    on E: Exception do
      { it is a name };
  end;

  for I := 0 to High(Exceptions) do
  begin
    { Items in the list are strings like these: *.local, 169.254/16 }
    if Exceptions[I] = '' then
      Continue;
    { numbers with points, and perhaps the number of bits }
    M := ReMatch('(\d+(?:\.\d+)*)(/\d+)?', Exceptions[I]);
    if (M <> nil) and HasIP then
    begin
      Base := M.Group(1);
      MaskText := M.Group(2);
      M.Free;
      { ip2num }
      Parts := SplitOn(Base, '.');
      Dots := High(Parts);
      { missing parts are 0 }
      SetLength(Parts, 4);
      BaseIP := 0;
      for J := 0 to 3 do
        BaseIP := (BaseIP shl 8) or
          LongWord(StrToIntDef(Parts[J], 0) and $FF);
      if MaskText = '' then
        { 8 bits for each part that was given }
        Mask := 8 * (Dots + 1)
      else
        Mask := StrToIntDef(Copy(MaskText, 2, MaxInt), 33);
      { System libraries ignore invalid prefix lengths }
      if (Mask < 0) or (Mask > 32) then
        Continue;
      { all bits that count are the same }
      if (Mask = 0) or
        (HostIP shr (32 - Mask) = BaseIP shr (32 - Mask)) then
        Exit(True);
    end
    else
    begin
      M.Free;
      { a name with stars }
      if HostFnMatch(Host, Exceptions[I]) then
        Exit(True);
    end;
  end;
  Result := False;
end;

function ProxyBypassWinregOverride(const Host, Override_: string): Boolean;
var
  Name, Port, Test: string;
  Found: Boolean;
  Parts: TStringArray;
  I: Integer;
begin
  SplitPort(Host, Name, Port, Found);
  Parts := SplitOn(Override_, ';');
  for I := 0 to High(Parts) do
  begin
    { without the blanks around it }
    Test := StripText(Parts[I]);
    { "<local>" should bypass the proxy server for all intranet addresses }
    if Test = '<local>' then
    begin
      if Pos('.', Name) = 0 then
        Exit(True);
    end
    else if HostFnMatch(Name, Test) then
      Exit(True);
  end;
  Result := False;
end;

{$IFDEF WINDOWS}
{ winreg.QueryValueEx for the Internet Settings; False without the value }
function InternetSetting(const Name: UnicodeString; out Text: string;
  out Number: LongWord): Boolean;
var
  Key: HKEY;
  Kind, Size: DWORD;
  Buf: array[0..4095] of WideChar;
begin
  Result := False;
  Text := '';
  Number := 0;
  { the settings that the control panel of Windows makes }
  if RegOpenKeyExW(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\' +
    'CurrentVersion\Internet Settings', 0, KEY_QUERY_VALUE, Key) <>
    ERROR_SUCCESS then
    Exit;
  Kind := 0;
  FillChar(Buf, SizeOf(Buf), 0);
  { room for a zero at the end }
  Size := SizeOf(Buf) - SizeOf(WideChar);
  if RegQueryValueExW(Key, PWideChar(Name), nil, @Kind, @Buf[0], @Size) =
    ERROR_SUCCESS then
  begin
    Result := True;
    { a number or a text }
    if Kind = REG_DWORD then
      Number := PLongWord(@Buf[0])^
    else
      Text := UTF8Encode(UnicodeString(PWideChar(@Buf[0])));
  end;
  RegCloseKey(Key);
end;

function GetProxiesRegistry: TUrlDict;
var
  Server, Protocol, Address: string;
  Enabled, Dummy: LongWord;
  Parts: TStringArray;
  I, P: Integer;
begin
  Result := Default(TUrlDict);
  { switched off, or no server given }
  if not InternetSetting('ProxyEnable', Server, Enabled) or (Enabled = 0) or
    not InternetSetting('ProxyServer', Server, Dummy) then
    Exit;
  if (Pos('=', Server) = 0) and (Pos(';', Server) = 0) then
    { Use one setting for all protocols. }
    Server := 'http=' + Server + ';https=' + Server + ';ftp=' + Server;
  Parts := SplitOn(Server, ';');
  for I := 0 to High(Parts) do
  begin
    P := Pos('=', Parts[I]);
    { a value in an unexpected format ends it }
    if P = 0 then
      Exit;
    Protocol := Copy(Parts[I], 1, P - 1);
    Address := Copy(Parts[I], P + 1, MaxInt);
    { See if address has a type:// prefix }
    P := Pos('://', Address);
    { no scheme in front of the address }
    if (P <= 1) or (Pos('/', Copy(Address, 1, P - 1)) > 0) or
      (Pos(':', Copy(Address, 1, P - 1)) > 0) then
      { Add type:// prefix to address without specifying type }
      if InStrings(Protocol, ['http', 'https', 'ftp']) then
        { The default proxy type of Windows is HTTP }
        Address := 'http://' + Address
      else if Protocol = 'socks' then
        Address := 'socks://' + Address;
    Result.SetItem(Protocol, Address);
  end;
  { Use SOCKS proxy for HTTP(S) protocols }
  Address := Result.Get('socks');
  if Address <> '' then
  begin
    { The default SOCKS proxy type of Windows is SOCKS4 }
    if StartsWith(Address, 'socks://') then
      Address := 'socks4://' + Copy(Address, 9, MaxInt);
    if Result.Get('http') = '' then
      Result.SetItem('http', Address);
    if Result.Get('https') = '' then
      Result.SetItem('https', Address);
  end;
end;

function ProxyBypassRegistry(const Host: string): Boolean;
var
  Text: string;
  Enabled, Dummy: LongWord;
begin
  { only if the proxy is on and there are exceptions }
  Result := InternetSetting('ProxyEnable', Text, Enabled) and
    InternetSetting('ProxyOverride', Text, Dummy) and (Enabled <> 0) and
    (Text <> '') and ProxyBypassWinregOverride(Host, Text);
end;

function GetProxies: TUrlDict;
begin
  Result := GetProxiesEnvironment;
  { the environment wins over the registry }
  if Result.Count = 0 then
    Result := GetProxiesRegistry;
end;

function ProxyBypass(const Host: string): Boolean;
var
  Proxies: TUrlDict;
begin
  Proxies := GetProxiesEnvironment;
  { the same source as in GetProxies }
  if Proxies.Count > 0 then
    Result := ProxyBypassEnvironment(Host, Proxies)
  else
    Result := ProxyBypassRegistry(Host);
end;
{$ELSE}
function GetProxies: TUrlDict;
begin
  Result := GetProxiesEnvironment;
end;

function ProxyBypass(const Host: string): Boolean;
begin
  Result := ProxyBypassEnvironment(Host);
end;
{$ENDIF}

finalization
  FreeAndNil(GlobalOpener);
  FreeAndNil(SharedFtpCache);
end.
