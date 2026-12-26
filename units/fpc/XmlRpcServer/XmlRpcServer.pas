unit XmlRpcServer;

{ XmlRpcServer - Pascal port of CPython 3.12 Lib/xmlrpc/server.py: the
  dispatcher, the HTTP servers SimpleXMLRPCServer, MultiPathXMLRPCServer
  and DocXMLRPCServer, the CGI handlers and the HTML documentation. The
  client side, Lib/xmlrpc/client.py, is the unit XmlRpc.

    function Add(const Params: TXmlRpcValueArray): TXmlRpcValue;
    begin
      Result := XrMkInt(Params[0].AsInt + Params[1].AsInt);
    end;

    Server := TSimpleXmlRpcServer.Create('localhost', 8000);
    Server.RegisterFunction(@Add, 'add', '(x, y)');
    Server.RegisterIntrospectionFunctions;
    Server.ServeForever;

  A function takes the parameters of the call as an array and returns one
  value. What Python reads from the function itself is told when it is
  registered: the signature as inspect.signature prints it, for example
  '(x, y=2, *rest)', and the documentation string. With a signature, a call
  with the wrong number of arguments has the TypeError of Python; without
  one the function gets what was sent. A name in front of the parenthesis
  is the qualified name for that message, and a first parameter "self" is
  counted there but not shown.

  An instance is any object. Its published methods are those that Python
  finds with dir(): they must be functions of the type TXmlRpcFunction.
  With AllowDottedNames, 'a.b' is the method b of the object in the
  published property a. In place of the special methods of Python an
  instance can have these interfaces (CORBA style, without reference
  counts):

    _dispatch               IXmlRpcDispatch
    _listMethods            IXmlRpcListMethods
    _methodHelp             IXmlRpcMethodHelp
    _get_method_argstring   IXmlRpcMethodArgString

  DescribeMethod gives the signature and documentation of a published
  method.

  Differences from CPython:
  - Names are looked up with their case, as in Python, although Pascal
    ignores it.
  - Classes have one parent here, so that a server is not a dispatcher but
    has one: Server.Dispatcher. Its methods to register things are also
    methods of the server. The same goes for the documentation, which is in
    TXmlRpcDocGenerator.
  - The type in a fault, <class '...'>, is that of Python for the exceptions
    of this library; for others it is the name of the Pascal class.
  - A function without a documentation string has none; pydoc falls back on
    the comments in front of it in the source file.
  - A CGI handler reads CONTENT_LENGTH bytes; Python reads characters.
  - The style sheet is part of the unit.
  - The example server under __main__ is not ported. }

{$mode objfpc}{$H+}
{$interfaces corba}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, SocketX, SocketServer, HttpServer,
  XmlRpc;

type
  TXmlRpcFunction = function(const Params: TXmlRpcValueArray): TXmlRpcValue
    of object;
  TXmlRpcPlainFunction = function(const Params: TXmlRpcValueArray):
    TXmlRpcValue;
  { dispatches a call to a method }
  TXmlRpcDispatchMethod = function(const Method: string;
    const Params: TXmlRpcValueArray): TXmlRpcValue of object;

  IXmlRpcDispatch = interface
    ['XmlRpcDispatch']
    function DispatchCall(const Method: string;
      const Params: TXmlRpcValueArray): TXmlRpcValue;
  end;
  IXmlRpcListMethods = interface
    ['XmlRpcListMethods']
    function ListMethods: TStringArray;
  end;
  IXmlRpcMethodHelp = interface
    ['XmlRpcMethodHelp']
    function MethodHelp(const Method: string): string;
  end;
  IXmlRpcMethodArgString = interface
    ['XmlRpcMethodArgString']
    function GetMethodArgString(const Method: string): string;
  end;

  { a function with what is known of it }
  TXmlRpcRoutine = record
    Name: string;
    Method: TXmlRpcFunction;
    Plain: TXmlRpcPlainFunction;
    Signature, Doc: string;
  end;

  {$M+}
  { Mix-in class that dispatches XML-RPC requests.

    This class is used to register XML-RPC method handlers and then to
    dispatch them. This class doesn't need to be instanced directly when
    used by TSimpleXmlRpcServer, but it can be instanced when used in a
    server of another kind. }
  TXmlRpcDispatcher = class
  private
    FFuncs, FDescribed: array of TXmlRpcRoutine;
    FInstance: TObject;
    FAllowNone, FAllowDottedNames, FUseBuiltinTypes: Boolean;
    FEncoding: string;
    function Find(const Name: string): Integer;
    procedure Store(const R: TXmlRpcRoutine);
    function InstanceRoutine(const Name: string; AllowDotted: Boolean;
      out Obj: TObject): TXmlRpcRoutine;
  public
    constructor Create(AllowNone: Boolean = False;
      const Encoding: string = ''; UseBuiltinTypes: Boolean = False);
    { Registers an instance to respond to XML-RPC requests. Only one
      instance can be installed at a time; it stays the caller's.

      If a method is not found among the functions, the instance is asked:
      its DispatchCall if it has IXmlRpcDispatch, otherwise its published
      methods. Names that begin with '_' are not looked up. }
    procedure RegisterInstance(Instance: TObject;
      AllowDottedNames: Boolean = False);
    { Registers a function to respond to XML-RPC requests. }
    procedure RegisterFunction(Func: TXmlRpcFunction; const Name: string;
      const Signature: string = ''; const Doc: string = ''); overload;
    procedure RegisterFunction(Func: TXmlRpcPlainFunction;
      const Name: string; const Signature: string = '';
      const Doc: string = ''); overload;
    { the signature and documentation of a method of the instance }
    procedure DescribeMethod(const Name, Signature: string;
      const Doc: string = '');
    { Registers the XML-RPC introspection methods in the system namespace,
      see http://xmlrpc.usefulinc.com/doc/reserved.html }
    procedure RegisterIntrospectionFunctions;
    { Registers the XML-RPC multicall method in the system namespace, see
      http://www.xmlrpc.com/discuss/msgReader$1208 }
    procedure RegisterMulticallFunctions;
    { Dispatches an XML-RPC method from marshalled (XML) data, with
      DispatchMethod or else DispatchCall, and returns the result as
      marshalled data. IsText: Data is a str }
    function MarshaledDispatch(const Data: RawByteString;
      DispatchMethod: TXmlRpcDispatchMethod = nil; const Path: string = '';
      IsText: Boolean = False): RawByteString; virtual;
    function SystemListMethods: TStringArray;
    function SystemMethodHelp(const Name: string): string;
    { Dispatches the XML-RPC method. }
    function DispatchCall(const Method: string;
      const Params: TXmlRpcValueArray): TXmlRpcValue; virtual;
    property Instance: TObject read FInstance;
    property AllowNone: Boolean read FAllowNone write FAllowNone;
    property Encoding: string read FEncoding write FEncoding;
    property UseBuiltinTypes: Boolean read FUseBuiltinTypes
      write FUseBuiltinTypes;
  published
    function system_listMethods(const Params: TXmlRpcValueArray):
      TXmlRpcValue;
    function system_methodSignature(const Params: TXmlRpcValueArray):
      TXmlRpcValue;
    function system_methodHelp(const Params: TXmlRpcValueArray):
      TXmlRpcValue;
    function system_multicall(const Params: TXmlRpcValueArray):
      TXmlRpcValue;
  end;
  {$M-}

  { Simple XML-RPC request handler class. Handles all HTTP POST requests
    and attempts to decode them as XML-RPC requests. }
  TSimpleXmlRpcRequestHandler = class(TBaseHTTPRequestHandler)
  private
    FRpcPaths: TStringArray;
    FEncodeThreshold: Integer;
  protected
    procedure InitAttributes; override;
    { nil: the server dispatches }
    function DispatchMethod: TXmlRpcDispatchMethod; virtual;
  public
    { the value of q for gzip in Accept-Encoding, 0 without }
    function AcceptEncoding(const Coding: string): Double;
    function IsRpcPathValid: Boolean; virtual;
    { support gzip encoding of request; False: an answer has been sent }
    function DecodeRequestContent(var Data: RawByteString): Boolean; virtual;
    { Report a 404 error }
    procedure Report404; virtual;
    procedure LogRequest(const Code: string = '-'; const Size: string = '-');
      override;
    { Class attribute listing the accessible path components; paths not on
      this list will result in a 404 error. Empty: all are valid. }
    property RpcPaths: TStringArray read FRpcPaths write FRpcPaths;
    { if not -1, encode responses larger than this, if possible }
    property EncodeThreshold: Integer read FEncodeThreshold
      write FEncodeThreshold;
  published
    { Handles the HTTP POST request: attempts to interpret all HTTP POST
      requests as XML-RPC calls, which are forwarded to the dispatcher. }
    procedure do_POST;
  end;

  { Simple XML-RPC server that allows functions and a single instance to be
    installed to handle requests. }
  TSimpleXmlRpcServer = class(TTCPServer)
  private
    FDispatcher: TXmlRpcDispatcher;
    FLogRequests, FSendTracebackHeader: Boolean;
  protected
    procedure InitAttributes; override;
  public
    constructor Create(const Address: TSockAddress;
      HandlerClass: TRequestHandlerClass = nil; LogRequests: Boolean = True;
      AllowNone: Boolean = False; const Encoding: string = '';
      BindAndActivate: Boolean = True; UseBuiltinTypes: Boolean = False);
      overload;
    constructor Create(const Host: string; Port: Integer;
      HandlerClass: TRequestHandlerClass = nil; LogRequests: Boolean = True;
      AllowNone: Boolean = False; const Encoding: string = '';
      BindAndActivate: Boolean = True; UseBuiltinTypes: Boolean = False);
      overload;
    destructor Destroy; override;
    { the handler when none is given }
    class function StandardHandler: TRequestHandlerClass; virtual;
    function MarshaledDispatch(const Data: RawByteString;
      DispatchMethod: TXmlRpcDispatchMethod; const Path: string):
      RawByteString; virtual;
    procedure RegisterInstance(Instance: TObject;
      AllowDottedNames: Boolean = False);
    procedure RegisterFunction(Func: TXmlRpcFunction; const Name: string;
      const Signature: string = ''; const Doc: string = ''); overload;
    procedure RegisterFunction(Func: TXmlRpcPlainFunction;
      const Name: string; const Signature: string = '';
      const Doc: string = ''); overload;
    procedure RegisterIntrospectionFunctions;
    procedure RegisterMulticallFunctions;
    property Dispatcher: TXmlRpcDispatcher read FDispatcher;
    property LogRequests: Boolean read FLogRequests write FLogRequests;
    { Warning: this is for debugging purposes only! Never set this to True
      in production code, as will be sending out sensitive information
      (exception and stack trace details) when exceptions are raised inside
      do_POST }
    property SendTracebackHeader: Boolean read FSendTracebackHeader
      write FSendTracebackHeader;
  end;

  { Multipath XML-RPC Server: this specialization allows the user to create
    multiple dispatchers and assign them to different HTTP request paths.
    This makes it possible to run two or more 'virtual XML-RPC servers' at
    the same port. Make sure that the handler accepts the paths. }
  TMultiPathXmlRpcServer = class(TSimpleXmlRpcServer)
  private
    FPaths: TStringArray;
    FDispatchers: array of TXmlRpcDispatcher;
  public
    { the dispatcher stays the caller's }
    procedure AddDispatcher(const Path: string; ADispatcher:
      TXmlRpcDispatcher);
    function GetDispatcher(const Path: string): TXmlRpcDispatcher;
    function MarshaledDispatch(const Data: RawByteString;
      DispatchMethod: TXmlRpcDispatchMethod; const Path: string):
      RawByteString; override;
  end;

  { Simple handler for XML-RPC data passed through CGI. }
  TCgiXmlRpcRequestHandler = class(TXmlRpcDispatcher)
  protected
    { the standard input, Count bytes of it or -1 for all }
    function ReadInput(Count: Int64): RawByteString; virtual;
    { to the standard output }
    procedure WriteOutput(const Data: RawByteString); virtual;
    procedure WriteAnswer(const Headers: array of string;
      const Response: RawByteString);
  public
    { Handle a single XML-RPC request }
    procedure HandleXmlRpc(const RequestText: RawByteString);
    { Handle a single HTTP GET request. Default implementation indicates an
      error because XML-RPC uses the POST method. }
    procedure HandleGet; virtual;
    { Handle a single XML-RPC request passed through a CGI post method. If
      no XML data is given then it is read from stdin. The resulting XML-RPC
      response is printed to stdout along with the correct HTTP headers. }
    procedure HandleRequest; overload;
    procedure HandleRequest(const RequestText: RawByteString); overload;
  end;

  { Class used to generate pydoc HTML document for a server; with what it
    needs of pydoc.HTMLDoc. A function in Funcs is a link to #-name. }
  TXmlRpcHtmlDoc = class
  public
    { Mark up some plain text, given a context of symbols to look for. }
    function Markup(const Text: string; const Funcs: TStringArray): string;
      virtual;
    { Produce HTML documentation for a function or method object. }
    function DocRoutine(const Name, Signature, Doc: string;
      const Funcs: TStringArray): string; virtual;
    { Produce HTML documentation for an XML-RPC server. }
    function DocServer(const ServerName, PackageDocumentation: string;
      const Methods: array of TXmlRpcRoutine): string; virtual;
    { Format an HTML page. }
    function Page(const Title, Contents: string): string; virtual;
  end;

  { Generates documentation for an XML-RPC server. }
  TXmlRpcDocGenerator = class
  private
    FDispatcher: TXmlRpcDispatcher;
    FServerName, FServerDocumentation, FServerTitle: string;
  public
    constructor Create(ADispatcher: TXmlRpcDispatcher);
    { Generates HTML documentation for the server using introspection for
      installed functions and instances that do not implement
      DispatchCall. Alternatively, instances can choose to implement
      GetMethodArgString to provide the argument string used in the
      documentation and MethodHelp to provide the help text. }
    function GenerateHtmlDocumentation: string;
    { Set the HTML title of the generated server documentation }
    property ServerTitle: string read FServerTitle write FServerTitle;
    { Set the name of the generated HTML server documentation }
    property ServerName: string read FServerName write FServerName;
    { Set the documentation string for the entire server. }
    property ServerDocumentation: string read FServerDocumentation
      write FServerDocumentation;
  end;

  { XML-RPC and documentation request handler class. Handles all HTTP POST
    requests and attempts to decode them as XML-RPC requests. Handles all
    HTTP GET requests and interprets them as requests for web
    documentation. }
  TDocXmlRpcRequestHandler = class(TSimpleXmlRpcRequestHandler)
  published
    { Handles the HTTP GET request: interpret all HTTP GET requests as
      requests for server documentation. }
    procedure do_GET;
  end;

  { XML-RPC and HTML documentation server. Adds the ability to serve server
    documentation to the capabilities of TSimpleXmlRpcServer. }
  TDocXmlRpcServer = class(TSimpleXmlRpcServer)
  private
    FDocs: TXmlRpcDocGenerator;
  protected
    procedure InitAttributes; override;
  public
    destructor Destroy; override;
    class function StandardHandler: TRequestHandlerClass; override;
    property Docs: TXmlRpcDocGenerator read FDocs;
  end;

  { Handler for XML-RPC data and documentation requests passed through
    CGI }
  TDocCgiXmlRpcRequestHandler = class(TCgiXmlRpcRequestHandler)
  private
    FDocs: TXmlRpcDocGenerator;
  public
    constructor Create;
    destructor Destroy; override;
    { Handles the HTTP GET request. }
    procedure HandleGet; override;
    property Docs: TXmlRpcDocGenerator read FDocs;
  end;

{ Returns a list of attribute strings, found in the specified object, which
  represent callable attributes }
function ListPublicMethods(Obj: TObject): TStringArray;
{ Resolves a dotted attribute name to a method. Raises EPyAttributeError if
  any attribute in the chain starts with a '_'. If AllowDottedNames is
  False, dots are not supported. nil for an attribute that is an object. }
function ResolveDottedAttribute(Obj: TObject; const Attr: string;
  AllowDottedNames: Boolean = True): TXmlRpcFunction;
{ TypeError when Count arguments do not fit a function: see the header }
procedure CheckArguments(const Name, Signature: string; Count: Integer);

implementation

uses
  TypInfo, Codecs, Html, Csv, Re, StringX, Traceback;

{$I pydoc_css.inc}

{ ---- the methods of an object ---- }

type
  { what FPC writes for the published methods of a class }
  PMethodNameRec = ^TMethodNameRec;
  TMethodNameRec = packed record
    Name: PShortString;
    Addr: CodePointer;
  end;
  PMethodNameTable = ^TMethodNameTable;
  TMethodNameTable = packed record
    Count: DWord;
    Entries: packed array[0..0] of TMethodNameRec;
  end;

{ the table hangs in the class's method table; nil without published ones }
function MethodTableOf(C: TClass): PMethodNameTable;
begin
  Result := PMethodNameTable(PVmt(C)^.vMethodTable);
end;

{ each entry has the size of the record, so a pointer can step over them }
function EntryOf(Table: PMethodNameTable; I: Integer): PMethodNameRec;
begin
  Result := PMethodNameRec(@Table^.Entries) + I;
end;

{ whether the text is in the list }
function Contains(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

{ into a sorted set }
procedure Include(var A: TStringArray; const S: string);
var
  I: Integer;
begin
  if Contains(A, S) then
    Exit;
  I := Length(A);
  SetLength(A, I + 1);
  { move the larger names up to make room }
  while (I > 0) and (CompareStr(A[I - 1], S) > 0) do
  begin
    A[I] := A[I - 1];
    Dec(I);
  end;
  A[I] := S;
end;

{ list_public_methods: also the methods of the ancestors }
function ListPublicMethods(Obj: TObject): TStringArray;
var
  C: TClass;
  Table: PMethodNameTable;
  I: Integer;
  Name: string;
begin
  Result := nil;
  C := Obj.ClassType;
  while C <> nil do
  begin
    Table := MethodTableOf(C);
    if Table <> nil then
      for I := 0 to Integer(Table^.Count) - 1 do
      begin
        Name := EntryOf(Table, I)^.Name^;
        { a name with an underscore in front is private }
        if Name[1] <> '_' then
          Include(Result, Name);
      end;
    C := C.ClassParent;
  end;
end;

{ getattr: a published method, or an object in a published property }
procedure GetAttribute(Obj: TObject; const Name: string;
  out Child: TObject; out Method: TXmlRpcFunction);
var
  C: TClass;
  Table: PMethodNameTable;
  I: Integer;
  M: TMethod;
  Prop: PPropInfo;
begin
  Child := nil;
  Method := nil;
  C := Obj.ClassType;
  { methods of the class first, then those of its ancestors }
  while C <> nil do
  begin
    Table := MethodTableOf(C);
    if Table <> nil then
      for I := 0 to Integer(Table^.Count) - 1 do
        if EntryOf(Table, I)^.Name^ = Name then
        begin
          { code and object together make the method }
          M.Code := EntryOf(Table, I)^.Addr;
          M.Data := Obj;
          Method := TXmlRpcFunction(M);
          Exit;
        end;
    C := C.ClassParent;
  end;
  { no method: look for an object in a property }
  Prop := nil;
  if Obj.ClassInfo <> nil then
    Prop := GetPropInfo(PTypeInfo(Obj.ClassInfo), Name);
  { GetPropInfo ignores the case of letters; Python doesn't }
  if (Prop <> nil) and (Prop^.Name = Name) and
    (Prop^.PropType^.Kind = tkClass) then
    Child := GetObjectProp(Obj, Prop);
  if Child = nil then
    raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
      '''%s''', [Obj.ClassName, Name]);
end;

{ a method, or an object in Obj }
{ one attribute after the other, each in the object the last one gave }
function Resolve(var Obj: TObject; const Attr: string;
  AllowDottedNames: Boolean): TXmlRpcFunction;
var
  Rest, Name: string;
  I: Integer;
  Child: TObject;
begin
  Result := nil;
  Rest := Attr;
  repeat
    I := Pos('.', Rest);
    { without dotted names the whole text is one name }
    if not AllowDottedNames or (I = 0) then
      I := Length(Rest) + 1;
    Name := Copy(Rest, 1, I - 1);
    Rest := Copy(Rest, I, MaxInt);
    { private names must stay out of reach for a client }
    if Copy(Name, 1, 1) = '_' then
      raise EPyAttributeError.CreateFmt(
        'attempt to access private attribute "%s"', [Name]);
    { the last name was a method, and there is something behind it }
    if Obj = nil then
      raise EPyAttributeError.CreateFmt('''function'' object has no ' +
        'attribute ''%s''', [Name]);
    GetAttribute(Obj, Name, Child, Result);
    Obj := Child;
    if Rest = '' then
      Exit;
    Delete(Rest, 1, 1);
  until False;
end;

{ the public form, for a method only }
function ResolveDottedAttribute(Obj: TObject; const Attr: string;
  AllowDottedNames: Boolean): TXmlRpcFunction;
begin
  Result := Resolve(Obj, Attr, AllowDottedNames);
end;

{ ---- signatures ---- }

{ the parts of 'name(a, b=1) -> c': the name, the parameters and the rest }
procedure SplitSignature(const Signature: string; out Name: string;
  out Params: TStringArray; out Rest: string);
var
  I, Depth, Start: Integer;
  Quote: Char;
  Item: string;
begin
  Params := nil;
  Rest := '';
  I := Pos('(', Signature);
  Name := Copy(Signature, 1, I - 1);
  { count the brackets and leave texts alone, for a default value can hold }
  Depth := 0;
  { commas and parentheses }
  Quote := #0;
  Start := I + 1;
  while I <= Length(Signature) do
  begin
    if Quote <> #0 then
    begin
      { a backslash takes the next character with it }
      if Signature[I] = '\' then
        Inc(I)
      else if Signature[I] = Quote then
        Quote := #0;
    end
    else
      case Signature[I] of
        '''', '"': Quote := Signature[I];
        '(', '[', '{': Inc(Depth);
        { a comma at the first level or the last parenthesis ends a parameter
          }
        ')', ']', '}', ',':
          begin
            if Signature[I] <> ',' then
              Dec(Depth);
            if Depth = Ord(Signature[I] = ',') then
            begin
              Item := Trim(Copy(Signature, Start, I - Start));
              if Item <> '' then
              begin
                SetLength(Params, Length(Params) + 1);
                Params[High(Params)] := Item;
              end;
              Start := I + 1;
              { behind the last parenthesis stands the type of the result }
              if Depth = 0 then
              begin
                Rest := Copy(Signature, Start, MaxInt);
                Exit;
              end;
            end;
          end;
      end;
    Inc(I);
  end;
end;

{ str(inspect.signature(function)) }
function ShownSignature(const Signature: string): string;
var
  Name, Rest: string;
  Params: TStringArray;
  I: Integer;
begin
  if Signature = '' then
    { as for a function that Python knows nothing about }
    Exit('(...)');
  SplitSignature(Signature, Name, Params, Rest);
  Result := '';
  for I := 0 to High(Params) do
    { self is bound already, so it is not shown }
    if (I > 0) or (Params[I] <> 'self') then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + Params[I];
    end;
  Result := '(' + Result + ')' + Rest;
end;

{ raises the TypeError that Python gives for a wrong number of arguments }
procedure CheckArguments(const Name, Signature: string; Count: Integer);
var
  QualName, Rest, Item, Text: string;
  Params, Missing, MissingKw: TStringArray;
  I, J, N, Defaults: Integer;
  HasRest, KwOnly: Boolean;

  { the names in a sentence: 'a', 'b', and 'c' }
  procedure FailMissing(const Names: TStringArray; const Kind: string);
  var
    K: Integer;
  begin
    Text := '';
    for K := 0 to High(Names) do
    begin
      if K > 0 then
        if K < High(Names) then
          Text := Text + ', '
        else if K = 1 then
          Text := Text + ' and '
        else
          Text := Text + ', and ';
      Text := Text + '''' + Names[K] + '''';
    end;
    raise EPyTypeError.CreateFmt('%s() missing %d required %s argument%s: %s',
      [QualName, Length(Names), Kind, BoolToStr(Length(Names) = 1, '', 's'),
      Text]);
  end;

  procedure Push(var A: TStringArray; const S: string);
  begin
    SetLength(A, Length(A) + 1);
    A[High(A)] := S;
  end;

begin
  { nothing is known about the parameters }
  if Signature = '' then
    Exit;
  SplitSignature(Signature, QualName, Params, Rest);
  if QualName = '' then
    QualName := Name;
  { the object itself counts in the messages, as in Python }
  if (Params <> nil) and (Params[0] = 'self') then
    Inc(Count);
  { N counts the parameters by position }
  N := 0;
  Defaults := 0;
  HasRest := False;
  KwOnly := False;
  Missing := nil;
  MissingKw := nil;
  for I := 0 to High(Params) do
  begin
    Item := Params[I];
    { these take no argument by position }
    if (Item = '/') or (Copy(Item, 1, 2) = '**') then
      Continue;
    { *args takes all the rest; after it, or a lone *, only keywords count }
    if Item[1] = '*' then
    begin
      HasRest := Item <> '*';
      KwOnly := True;
      Continue;
    end;
    { the name ends at the type or the default }
    J := 1;
    while (J <= Length(Item)) and not (Item[J] in [':', '=', ' ']) do
      Inc(J);
    { a call from outside can't give a keyword, so a default is needed }
    if KwOnly then
    begin
      if Pos('=', Item) = 0 then
        Push(MissingKw, Copy(Item, 1, J - 1));
      Continue;
    end;
    Inc(N);
    if Pos('=', Item) > 0 then
      Inc(Defaults)
    else if N > Count then
      Push(Missing, Copy(Item, 1, J - 1));
  end;
  { too many comes first, as in Python }
  if (Count > N) and not HasRest then
  begin
    Text := IntToStr(N);
    if Defaults > 0 then
      Text := 'from ' + IntToStr(N - Defaults) + ' to ' + Text;
    raise EPyTypeError.CreateFmt('%s() takes %s positional argument%s but ' +
      '%d %s given', [QualName, Text, BoolToStr((N <> 1) or (Defaults > 0),
      's', ''), Count, BoolToStr(Count = 1, 'was', 'were')]);
  end;
  if Missing <> nil then
    FailMissing(Missing, 'positional');
  if MissingKw <> nil then
    FailMissing(MissingKw, 'keyword-only');
end;

{ checks the number of arguments, then calls }
function CallRoutine(const R: TXmlRpcRoutine;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  CheckArguments(R.Name, R.Signature, Length(Params));
  if Assigned(R.Method) then
    Result := R.Method(Params)
  else
    Result := R.Plain(Params);
end;

{ ---- documentation strings ---- }

{ str.expandtabs }
function ExpandTabs(const S: string): string;
var
  I, Column: Integer;
begin
  Result := '';
  Column := 0;
  for I := 1 to Length(S) do
    case S[I] of
      { up to the next multiple of 8 }
      #9:
        repeat
          Result := Result + ' ';
          Inc(Column);
        until Column mod 8 = 0;
      #10, #13:
        begin
          Result := Result + S[I];
          Column := 0;
        end;
    else
      Result := Result + S[I];
      { a character counts once, however many bytes it has }
      if Ord(S[I]) and $C0 <> $80 then
        Inc(Column);
    end;
end;

{ pydoc.getdoc for a documentation string: what inspect.cleandoc makes of
  it, without the first line if that is empty }
function CleanDoc(const Doc: string): string;
var
  Lines: TStringList;
  I, Margin, Indent: Integer;
begin
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.TrailingLineBreak := False;
    Lines.Text := ExpandTabs(Doc);
    { Find minimum indentation of any non-blank lines after first line. }
    { MaxInt: no line has shown an indentation yet }
    Margin := MaxInt;
    for I := 1 to Lines.Count - 1 do
      if TrimLeft(Lines[I]) <> '' then
      begin
        Indent := Length(Lines[I]) - Length(TrimLeft(Lines[I]));
        if Indent < Margin then
          Margin := Indent;
      end;
    { Remove indentation. }
    for I := 0 to Lines.Count - 1 do
      if I = 0 then
        Lines[I] := TrimLeft(Lines[I])
      else if Margin < MaxInt then
        Lines[I] := Copy(Lines[I], Margin + 1, MaxInt);
    { Remove any trailing or leading blank lines. }
    while (Lines.Count > 0) and (Lines[Lines.Count - 1] = '') do
      Lines.Delete(Lines.Count - 1);
    while (Lines.Count > 0) and (Lines[0] = '') do
      Lines.Delete(0);
    Result := TrimRight(Lines.Text);
  finally
    Lines.Free;
  end;
  { drop the first line when it has only blanks }
  I := 1;
  while Copy(Result, I, 1) = ' ' do
    Inc(I);
  if Copy(Result, I, 1) = #10 then
    Delete(Result, 1, I);
end;

{ ---- Dispatcher ---- }

{ str(type(e)) + ':' + str(e) }
function ErrorText(E: Exception): string;
var
  Name: string;
begin
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName;
  Result := '<class ''' + Name + '''>:' + E.Message;
end;

{ the encoding is utf-8 unless another one is given }
constructor TXmlRpcDispatcher.Create(AllowNone: Boolean;
  const Encoding: string; UseBuiltinTypes: Boolean);
begin
  inherited Create;
  FAllowNone := AllowNone;
  FEncoding := Encoding;
  if FEncoding = '' then
    FEncoding := 'utf-8';
  FUseBuiltinTypes := UseBuiltinTypes;
end;

{ the number of the function, or -1 }
function TXmlRpcDispatcher.Find(const Name: string): Integer;
begin
  Result := High(FFuncs);
  while (Result >= 0) and (FFuncs[Result].Name <> Name) do
    Dec(Result);
end;

{ a new function, or a new meaning for a name }
procedure TXmlRpcDispatcher.Store(const R: TXmlRpcRoutine);
var
  I: Integer;
begin
  I := Find(R.Name);
  if I < 0 then
  begin
    I := Length(FFuncs);
    SetLength(FFuncs, I + 1);
  end;
  FFuncs[I] := R;
end;

{ its published methods can be called; dotted names can reach further }
procedure TXmlRpcDispatcher.RegisterInstance(Instance: TObject;
  AllowDottedNames: Boolean);
begin
  FInstance := Instance;
  FAllowDottedNames := AllowDottedNames;
end;

{ a description that has no code yet }
function Routine(const Name, Signature, Doc: string): TXmlRpcRoutine;
begin
  Result := Default(TXmlRpcRoutine);
  Result.Name := Name;
  Result.Signature := Signature;
  Result.Doc := Doc;
end;

procedure TXmlRpcDispatcher.RegisterFunction(Func: TXmlRpcFunction;
  const Name, Signature, Doc: string);
var
  R: TXmlRpcRoutine;
begin
  R := Routine(Name, Signature, Doc);
  R.Method := Func;
  Store(R);
end;

procedure TXmlRpcDispatcher.RegisterFunction(Func: TXmlRpcPlainFunction;
  const Name, Signature, Doc: string);
var
  R: TXmlRpcRoutine;
begin
  R := Routine(Name, Signature, Doc);
  R.Plain := Func;
  Store(R);
end;

{ Pascal keeps no documentation in the program, so it is given here }
procedure TXmlRpcDispatcher.DescribeMethod(const Name, Signature,
  Doc: string);
var
  N: Integer;
begin
  N := Length(FDescribed);
  SetLength(FDescribed, N + 1);
  FDescribed[N] := Routine(Name, Signature, Doc);
end;

{ the texts are the documentation strings of Python's methods }
procedure TXmlRpcDispatcher.RegisterIntrospectionFunctions;
const
  Owner = 'SimpleXMLRPCDispatcher.';
begin
  RegisterFunction(@Self.system_listMethods, 'system.listMethods',
    Owner + 'system_listMethods(self)',
    'system.listMethods() => [''add'', ''subtract'', ''multiple'']'#10#10 +
    'Returns a list of the methods supported by the server.');
  RegisterFunction(@Self.system_methodSignature, 'system.methodSignature',
    Owner + 'system_methodSignature(self, method_name)',
    'system.methodSignature(''add'') => [double, int, int]'#10#10 +
    'Returns a list describing the signature of the method. In the'#10 +
    'above example, the add method takes two integers as arguments'#10 +
    'and returns a double result.'#10#10 +
    'This server does NOT support system.methodSignature.');
  RegisterFunction(@Self.system_methodHelp, 'system.methodHelp',
    Owner + 'system_methodHelp(self, method_name)',
    'system.methodHelp(''add'') => "Adds two integers together"'#10#10 +
    'Returns a string containing documentation for the specified method.');
end;

procedure TXmlRpcDispatcher.RegisterMulticallFunctions;
begin
  RegisterFunction(@Self.system_multicall, 'system.multicall',
    'SimpleXMLRPCDispatcher.system_multicall(self, call_list)',
    'system.multicall([{''methodName'': ''add'', ''params'': [2, 2]}, ' +
    '...]) => [[4], ...]'#10#10 +
    'Allows the caller to package multiple XML-RPC calls into a single'#10 +
    'request.'#10#10 +
    'See http://www.xmlrpc.com/discuss/msgReader$1208');
end;

{ the packet for a fault with the text of an exception }
function FaultPacket(E: Exception; const Encoding: string;
  AllowNone: Boolean): string;
var
  F: EXmlRpcFault;
begin
  { a fault goes out as it is, any other error as fault 1 }
  if E is EXmlRpcFault then
    Exit(XmlRpcDumps(EXmlRpcFault(E), '', Encoding, AllowNone));
  F := EXmlRpcFault.Create(1, ErrorText(E));
  try
    Result := XmlRpcDumps(F, '', Encoding, AllowNone);
  finally
    F.Free;
  end;
end;

{ _marshaled_dispatch: from the packet of the call to that of the answer }
function TXmlRpcDispatcher.MarshaledDispatch(const Data: RawByteString;
  DispatchMethod: TXmlRpcDispatchMethod; const Path: string;
  IsText: Boolean): RawByteString;
var
  Params: TXmlRpcValueArray;
  Method, Response: string;
  HasMethod: Boolean;
  Value: TXmlRpcValue;
begin
  try
    if IsText then
      Params := XmlRpcLoads(Data, Method, HasMethod, False,
        FUseBuiltinTypes)
    else
      Params := XmlRpcLoadsBytes(Data, Method, HasMethod, False,
        FUseBuiltinTypes);
    if not HasMethod then
      Method := 'None';
    { generate response }
    if Assigned(DispatchMethod) then
      Value := DispatchMethod(Method, Params)
    else
      Value := DispatchCall(Method, Params);
    { wrap response in a singleton tuple }
    Response := XmlRpcDumps([Value], '', True, FEncoding, FAllowNone);
  { whatever goes wrong becomes a fault for the client }
  except
    on E: Exception do
      Response := FaultPacket(E, FEncoding, FAllowNone);
  end;
  Result := XmlRpcEncode(Response, FEncoding);
end;

{ whether the object has this interface, without taking a reference }
function HasInterface(Obj: TObject; const Id: string): Boolean;
begin
  Result := (Obj <> nil) and (Obj.GetInterfaceEntryByStr(Id) <> nil);
end;

{ the names of all methods, sorted and each once }
function TXmlRpcDispatcher.SystemListMethods: TStringArray;
var
  I: Integer;
  Lister: IXmlRpcListMethods;
  Names: TStringArray;
begin
  Result := nil;
  for I := 0 to High(FFuncs) do
    Include(Result, FFuncs[I].Name);
  if FInstance = nil then
    Exit;
  Names := nil;
  { Instance can implement ListMethods to return a list of methods }
  if FInstance.GetInterface('XmlRpcListMethods', Lister) then
    Names := Lister.ListMethods
  { if the instance has a DispatchCall method then we don't have enough
    information to provide a list of methods }
  else if not HasInterface(FInstance, 'XmlRpcDispatch') then
    Names := ListPublicMethods(FInstance);
  for I := 0 to High(Names) do
    Include(Result, Names[I]);
end;

{ a method of the instance, with its description. Obj: what is not a
  method }
function TXmlRpcDispatcher.InstanceRoutine(const Name: string;
  AllowDotted: Boolean; out Obj: TObject): TXmlRpcRoutine;
var
  I: Integer;
  M: TXmlRpcFunction;
  Found: TObject;
begin
  Obj := nil;
  Found := FInstance;
  M := Resolve(Found, Name, AllowDotted);
  Obj := Found;
  Result := Routine(Name, '', '');
  { the last description of the name counts }
  for I := 0 to High(FDescribed) do
    if FDescribed[I].Name = Name then
      Result := FDescribed[I];
  Result.Method := M;
end;

{ the documentation of a method, or an empty text }
function TXmlRpcDispatcher.SystemMethodHelp(const Name: string): string;
var
  I: Integer;
  Helper: IXmlRpcMethodHelp;
  Other: TObject;
begin
  Result := '';
  I := Find(Name);
  if I >= 0 then
    Exit(CleanDoc(FFuncs[I].Doc));
  if FInstance = nil then
    Exit;
  { Instance can implement MethodHelp to return help for a method }
  if FInstance.GetInterface('XmlRpcMethodHelp', Helper) then
    Exit(Helper.MethodHelp(Name));
  { if the instance has a DispatchCall method then we don't have enough
    information to provide help }
  if not HasInterface(FInstance, 'XmlRpcDispatch') then
    try
      Result := CleanDoc(InstanceRoutine(Name, FAllowDottedNames,
        Other).Doc);
    except
      on EPyAttributeError do;
    end;
end;

{ the methods below are those that a client can call }
function TXmlRpcDispatcher.system_listMethods(
  const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  Names: TStringArray;
  I: Integer;
begin
  Names := SystemListMethods;
  Result := XrMkList;
  SetLength(Result.Items, Length(Names));
  for I := 0 to High(Names) do
    Result.Items[I] := XrMkStr(Names[I]);
end;

function TXmlRpcDispatcher.system_methodSignature(
  const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  { See http://xmlrpc.usefulinc.com/doc/sysmethodsig.html }
  Result := XrMkStr('signatures not supported');
end;

function TXmlRpcDispatcher.system_methodHelp(
  const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  { a name that isn't a text is just not found, or can't be looked up }
  case Params[0].Kind of
    xrStr: Result := XrMkStr(SystemMethodHelp(Params[0].StrValue));
    xrList, xrStruct, xrBinary, xrDateTime:
      raise EPyTypeError.Create('unhashable type: ''' +
        XrClassName(Params[0]) + '''');
  else
    Result := XrMkStr('');
  end;
end;

{ the elements of a value that is iterated over }
function Iterated(const V: TXmlRpcValue; const Message: string):
  TXmlRpcValueArray;
var
  I, N: Integer;
begin
  Result := nil;
  case V.Kind of
    { a list as it is, a struct by its keys, bytes as numbers, a text by }
    xrList: Result := XrItems(V);
    { its characters }
    xrStruct:
      begin
        SetLength(Result, Length(V.StructKeys));
        for I := 0 to High(Result) do
          Result[I] := XrMkStr(V.StructKeys[I]);
      end;
    xrBytes:
      begin
        SetLength(Result, Length(V.BytesValue));
        for I := 0 to High(Result) do
          Result[I] := XrMkInt(V.BytesValue[I]);
      end;
    xrStr:
      begin
        SetLength(Result, V.Count);
        N := -1;
        for I := 1 to Length(V.StrValue) do
        begin
          { the first byte of a character begins a new item }
          if Ord(V.StrValue[I]) and $C0 <> $80 then
          begin
            Inc(N);
            Result[N] := XrMkStr('');
          end;
          Result[N].StrValue := Result[N].StrValue + V.StrValue[I];
        end;
      end;
  else
    raise EPyTypeError.CreateFmt(Message, [XrClassName(V)]);
  end;
end;

function TXmlRpcDispatcher.system_multicall(
  const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  Calls, Args: TXmlRpcValueArray;
  I: Integer;
  Name, Item, Answer: TXmlRpcValue;
begin
  Result := XrMkList;
  Calls := Iterated(Params[0], '''%s'' object is not iterable');
  for I := 0 to High(Calls) do
  begin
    { errors in the form of the list end the whole call }
    Name := XrStructItem(Calls[I], 'methodName');
    Item := XrStructItem(Calls[I], 'params');
    { errors of a single call are part of the answer }
    try
      Args := Iterated(Item, 'Value after * must be an iterable, not %s');
      if Name.Kind <> xrStr then
        raise EPyError.Create('method "' + XrToStr(Name) +
          '" is not supported');
      { XXX A marshalling error in any response will fail the entire
        multicall. If someone cares they should fix this. }
      Item := DispatchCall(Name.StrValue, Args);
      { a result is put in a list, so that a fault can be told from it }
      Answer := XrMkList([Item]);
    except
      on E: EXmlRpcFault do
        Answer := XrMkStruct(['faultCode', 'faultString'],
          [E.FaultCode, E.FaultString]);
      on E: Exception do
        Answer := XrMkStruct(['faultCode', 'faultString'],
          [XrMkInt(1), XrMkStr(ErrorText(E))]);
    end;
    XrListAppend(Result, Answer);
  end;
end;

function TXmlRpcDispatcher.DispatchCall(const Method: string;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  I: Integer;
  R: TXmlRpcRoutine;
  Dispatcher: IXmlRpcDispatch;
  Obj: TObject;
begin
  { call the matching registered function }
  { a registered function comes before the instance }
  I := Find(Method);
  R := Routine('', '', '');
  if I >= 0 then
    R := FFuncs[I]
  else if FInstance <> nil then
  begin
    if FInstance.GetInterface('XmlRpcDispatch', Dispatcher) then
      { call the DispatchCall method on the instance }
      Exit(Dispatcher.DispatchCall(Method, Params));
    { call the instance's method directly }
    Obj := nil;
    try
      R := InstanceRoutine(Method, FAllowDottedNames, Obj);
    except
      { no such method: the error comes below }
      on EPyAttributeError do;
    end;
    { the name led to an object and not to a method }
    if Obj <> nil then
      raise EPyTypeError.CreateFmt('''%s'' object is not callable',
        [Obj.ClassName]);
  end;
  if not Assigned(R.Method) and not Assigned(R.Plain) then
    raise EPyError.Create('method "' + Method + '" is not supported');
  Result := CallRoutine(R, Params);
end;

{ ---- the request handler ---- }

procedure TSimpleXmlRpcRequestHandler.InitAttributes;
begin
  inherited InitAttributes;
  { the paths that calls may use, and the style sheet of the pages }
  FRpcPaths := nil;
  SetLength(FRpcPaths, 3);
  FRpcPaths[0] := '/';
  FRpcPaths[1] := '/RPC2';
  FRpcPaths[2] := '/pydoc.css';
  { a common MTU }
  FEncodeThreshold := 1400;
  { Override from StreamRequestHandler: full buffering of output }
  WBufSize := -1;
  DisableNagleAlgorithm := True;
end;

function TSimpleXmlRpcRequestHandler.DispatchMethod: TXmlRpcDispatchMethod;
begin
  Result := nil;
end;

{ q of a coding in the Accept-Encoding header; 0 when it isn't there }
function TSimpleXmlRpcRequestHandler.AcceptEncoding(const Coding: string):
  Double;
var
  Pattern: TRePattern;
  M: TReMatch;
  Rest: string;
  I: Integer;
  V: Double;
begin
  Result := 0;
  Pattern := ReCompile('\s*([^\s;]+)\s*(;\s*q\s*=\s*([0-9\.]+))?',
    RE_IGNORECASE);
  Rest := Headers.Get('Accept-Encoding', '') + ',';
  repeat
    I := Pos(',', Rest);
    M := Pattern.Match(Copy(Rest, 1, I - 1));
    Delete(Rest, 1, I);
    if M = nil then
      Continue;
    try
      { without q the coding is wanted fully }
      V := 1;
      if M.Start(3) >= 0 then
        try
          V := PyFloatFromStr(M.Group(3));
        except
          on E: ECsvValueError do
            raise EPyValueError.Create(E.Message);
        end;
      if M.Group(1) = Coding then
        Result := V;
    finally
      M.Free;
    end;
  until Rest = '';
end;

function TSimpleXmlRpcRequestHandler.IsRpcPathValid: Boolean;
begin
  { If .rpc_paths is empty, just assume all paths are legal }
  Result := (FRpcPaths = nil) or Contains(FRpcPaths, Path);
end;

{ int(self.headers["content-length"]) }
function ContentLength(Handler: TBaseHTTPRequestHandler): Int64;
begin
  if not Handler.Headers.Contains('content-length') then
    raise EPyTypeError.Create('int() argument must be a string, a ' +
      'bytes-like object or a real number, not ''NoneType''');
  Result := XrIntStr(Handler.Headers.Get('content-length', '')).AsInt;
end;

{ one call: read the body, run it, send the answer }
procedure TSimpleXmlRpcRequestHandler.do_POST;
const
  MaxChunkSize = 10 * 1024 * 1024;
var
  Remaining, Size: Int64;
  Data, Response: RawByteString;
  Chunk: TByteArray;
  Trace: TByteArray;
begin
  { Check that the path is legal }
  if not IsRpcPathValid then
  begin
    Report404;
    Exit;
  end;
  try
    { Get arguments by reading body of request. We read this in chunks to
      avoid straining the file; around the 10 or 15 MB mark, some platforms
      begin to have problems (bug #792570). }
    Remaining := ContentLength(Self);
    Data := '';
    while Remaining <> 0 do
    begin
      Size := Remaining;
      if Size > MaxChunkSize then
        Size := MaxChunkSize;
      Chunk := RFile.Read(Size);
      { the client has sent less than it promised }
      if Chunk = nil then
        Break;
      SetLength(Data, Length(Data) + Length(Chunk));
      Move(Chunk[0], Data[Length(Data) - Length(Chunk) + 1], Length(Chunk));
      Dec(Remaining, Length(Chunk));
    end;
    if not DecodeRequestContent(Data) then
      Exit; { response has been sent }
    { In previous versions of SimpleXMLRPCServer, _dispatch could be
      overridden in this class, instead of in SimpleXMLRPCDispatcher. To
      maintain backwards compatibility, check to see if a subclass
      implements _dispatch and dispatch using that method if present. }
    Response := (Server as TSimpleXmlRpcServer).MarshaledDispatch(Data,
      DispatchMethod, Path);
  except
    on E: Exception do
    begin
      { This should only happen if the module is buggy. Internal error,
        report as HTTP server error. }
      SendResponse(500);
      { Send information about the exception if requested }
      if (Server as TSimpleXmlRpcServer).SendTracebackHeader then
      begin
        SendHeader('X-exception', E.Message);
        Trace := CodecEncodeText(FormatExc, 'ascii', 'backslashreplace');
        SendHeader('X-traceback', Copy(PChar(Trace), 1, Length(Trace)));
      end;
      SendHeader('Content-length', '0');
      EndHeaders;
      Exit;
    end;
  end;
  SendResponse(200);
  SendHeader('Content-type', 'text/xml');
  { compress a long answer when the client can read it }
  if (FEncodeThreshold >= 0) and (Length(Response) > FEncodeThreshold) and
    (AcceptEncoding('gzip') <> 0) then
  begin
    Response := XmlRpcGzipEncode(Response);
    SendHeader('Content-Encoding', 'gzip');
  end;
  SendHeader('Content-length', IntToStr(Length(Response)));
  EndHeaders;
  WFile.WriteStr(Response);
end;

{ decode_request_content: False when an error has been sent }
function TSimpleXmlRpcRequestHandler.DecodeRequestContent(
  var Data: RawByteString): Boolean;
var
  Encoding: string;
begin
  { support gzip encoding of request }
  Encoding := LowerCase(Headers.Get('content-encoding', 'identity'));
  if Encoding = 'identity' then
    Exit(True);
  Result := False;
  if Encoding = 'gzip' then
    try
      Data := XmlRpcGzipDecode(Data);
      Exit(True);
    except
      on EPyValueError do
        SendResponse(400, 'error decoding gzip content');
    end
  else
    SendResponse(501, 'encoding ' + PythonReprStr(Encoding) +
      ' not supported');
  SendHeader('Content-length', '0');
  EndHeaders;
end;

procedure TSimpleXmlRpcRequestHandler.Report404;
const
  Response = 'No such page';
begin
  SendResponse(404);
  SendHeader('Content-type', 'text/plain');
  SendHeader('Content-length', IntToStr(Length(Response)));
  EndHeaders;
  WFile.WriteStr(Response);
end;

{ quiet unless the server has logging switched on }
procedure TSimpleXmlRpcRequestHandler.LogRequest(const Code: string;
  const Size: string);
begin
  { Selectively log an accepted request. }
  if (Server as TSimpleXmlRpcServer).LogRequests then
    inherited LogRequest(Code, Size);
end;

{ ---- the servers ---- }

procedure TSimpleXmlRpcServer.InitAttributes;
begin
  inherited InitAttributes;
  { the port can be used again at once after a restart }
  AllowReuseAddress := True;
  FDispatcher := TXmlRpcDispatcher.Create;
end;

constructor TSimpleXmlRpcServer.Create(const Address: TSockAddress;
  HandlerClass: TRequestHandlerClass; LogRequests: Boolean;
  AllowNone: Boolean; const Encoding: string; BindAndActivate: Boolean;
  UseBuiltinTypes: Boolean);
begin
  { the class says which handler belongs to it }
  if HandlerClass = nil then
    HandlerClass := StandardHandler;
  inherited Create(Address, HandlerClass, BindAndActivate);
  FLogRequests := LogRequests;
  FDispatcher.AllowNone := AllowNone;
  if Encoding <> '' then
    FDispatcher.Encoding := Encoding;
  FDispatcher.UseBuiltinTypes := UseBuiltinTypes;
end;

{ the same with host and port apart }
constructor TSimpleXmlRpcServer.Create(const Host: string; Port: Integer;
  HandlerClass: TRequestHandlerClass; LogRequests: Boolean;
  AllowNone: Boolean; const Encoding: string; BindAndActivate: Boolean;
  UseBuiltinTypes: Boolean);
begin
  Create(InetAddr(Host, Port), HandlerClass, LogRequests, AllowNone,
    Encoding, BindAndActivate, UseBuiltinTypes);
end;

destructor TSimpleXmlRpcServer.Destroy;
begin
  { the server may use the dispatcher until it has stopped }
  inherited Destroy;
  FDispatcher.Free;
end;

class function TSimpleXmlRpcServer.StandardHandler: TRequestHandlerClass;
begin
  Result := TSimpleXmlRpcRequestHandler;
end;

{ what follows is passed on to the dispatcher }
function TSimpleXmlRpcServer.MarshaledDispatch(const Data: RawByteString;
  DispatchMethod: TXmlRpcDispatchMethod; const Path: string): RawByteString;
begin
  Result := FDispatcher.MarshaledDispatch(Data, DispatchMethod, Path);
end;

procedure TSimpleXmlRpcServer.RegisterInstance(Instance: TObject;
  AllowDottedNames: Boolean);
begin
  FDispatcher.RegisterInstance(Instance, AllowDottedNames);
end;

procedure TSimpleXmlRpcServer.RegisterFunction(Func: TXmlRpcFunction;
  const Name, Signature, Doc: string);
begin
  FDispatcher.RegisterFunction(Func, Name, Signature, Doc);
end;

procedure TSimpleXmlRpcServer.RegisterFunction(Func: TXmlRpcPlainFunction;
  const Name, Signature, Doc: string);
begin
  FDispatcher.RegisterFunction(Func, Name, Signature, Doc);
end;

procedure TSimpleXmlRpcServer.RegisterIntrospectionFunctions;
begin
  FDispatcher.RegisterIntrospectionFunctions;
end;

procedure TSimpleXmlRpcServer.RegisterMulticallFunctions;
begin
  FDispatcher.RegisterMulticallFunctions;
end;

{ a dispatcher of its own for each path; a known path gets the new one }
procedure TMultiPathXmlRpcServer.AddDispatcher(const Path: string;
  ADispatcher: TXmlRpcDispatcher);
var
  I: Integer;
begin
  I := 0;
  while (I < Length(FPaths)) and (FPaths[I] <> Path) do
    Inc(I);
  if I = Length(FPaths) then
  begin
    SetLength(FPaths, I + 1);
    SetLength(FDispatchers, I + 1);
  end;
  FPaths[I] := Path;
  FDispatchers[I] := ADispatcher;
end;

{ KeyError for an unknown path, which becomes a fault below }
function TMultiPathXmlRpcServer.GetDispatcher(const Path: string):
  TXmlRpcDispatcher;
var
  I: Integer;
begin
  for I := 0 to High(FPaths) do
    if FPaths[I] = Path then
      Exit(FDispatchers[I]);
  raise EPyKeyError.Create(PythonReprStr(Path));
end;

function TMultiPathXmlRpcServer.MarshaledDispatch(const Data: RawByteString;
  DispatchMethod: TXmlRpcDispatchMethod; const Path: string): RawByteString;
begin
  try
    Result := GetDispatcher(Path).MarshaledDispatch(Data, DispatchMethod,
      Path);
  except
    on E: Exception do
      { report low level exception back to server (each dispatcher should
        have handled their own exceptions) }
      Result := XmlRpcEncode(FaultPacket(E, FDispatcher.Encoding,
        FDispatcher.AllowNone), FDispatcher.Encoding);
  end;
end;

{ ---- CGI ---- }

{ reads at most Count bytes, or up to the end when Count is negative }
function TCgiXmlRpcRequestHandler.ReadInput(Count: Int64): RawByteString;
var
  Used, Got, Room: LongInt;
begin
  Result := '';
  Used := 0;
  repeat
    Room := 65536;
    if (Count >= 0) and (Room > Count - Used) then
      Room := Count - Used;
    SetLength(Result, Used + Room);
    Got := 0;
    if Room > 0 then
      Got := FileRead(StdInputHandle, Result[Used + 1], Room);
    if Got > 0 then
      Inc(Used, Got);
  until Got <= 0;
  SetLength(Result, Used);
end;

{ a pipe can take less than it is given }
procedure TCgiXmlRpcRequestHandler.WriteOutput(const Data: RawByteString);
var
  Done, Put: LongInt;
begin
  Done := 0;
  while Done < Length(Data) do
  begin
    Put := FileWrite(StdOutputHandle, Data[Done + 1], Length(Data) - Done);
    if Put <= 0 then
      raise EPyOSError.Create('cannot write to the standard output');
    Inc(Done, Put);
  end;
end;

{ the headers, an empty line and the response }
procedure TCgiXmlRpcRequestHandler.WriteAnswer(
  const Headers: array of string; const Response: RawByteString);
var
  I: Integer;
  Text: string;
begin
  Text := '';
  for I := 0 to High(Headers) do
    Text := Text + Headers[I] + LineEnding;
  WriteOutput(Text + 'Content-Length: ' + IntToStr(Length(Response)) +
    LineEnding + LineEnding);
  WriteOutput(Response);
end;

{ one call, with the packet as a text }
procedure TCgiXmlRpcRequestHandler.HandleXmlRpc(
  const RequestText: RawByteString);
var
  Response: RawByteString;
begin
  Response := MarshaledDispatch(RequestText, nil, '', True);
  WriteAnswer(['Content-Type: text/xml'], Response);
end;

{ a GET is no call: the error page of http.server, with status 400 }
procedure TCgiXmlRpcRequestHandler.HandleGet;
const
  Code = 400;
var
  Message, Explain, Response: string;
begin
  TBaseHTTPRequestHandler.Responses(Code, Message, Explain);
  Response := StringReplace(DEFAULT_ERROR_MESSAGE, '%(code)d',
    IntToStr(Code), []);
  Response := StringReplace(Response, '%(code)s', IntToStr(Code), []);
  Response := StringReplace(Response, '%(message)s', Message, []);
  Response := StringReplace(Response, '%(explain)s', Explain, []);
  WriteAnswer(['Status: ' + IntToStr(Code) + ' ' + Message,
    'Content-Type: ' + DEFAULT_ERROR_CONTENT_TYPE], Response);
end;

procedure TCgiXmlRpcRequestHandler.HandleRequest;
var
  Size: Int64;
begin
  if GetEnvironmentVariable('REQUEST_METHOD') = 'GET' then
    HandleGet
  else
  begin
    { POST data is normally available through stdin }
    try
      Size := XrIntStr(GetEnvironmentVariable('CONTENT_LENGTH')).AsInt;
    except
      { no length or a bad one: read everything }
      on EPyValueError do
        Size := -1;
    end;
    HandleXmlRpc(ReadInput(Size));
  end;
end;

procedure TCgiXmlRpcRequestHandler.HandleRequest(
  const RequestText: RawByteString);
begin
  HandleXmlRpc(RequestText);
end;

{ ---- documentation ---- }

{ cgi.escape without the quotes, as pydoc does it }
function EscapeText(const S: string): string;
begin
  Result := HtmlEscape(S, False);
end;

{ Format literal preformatted text. }
function Preformat(const S: string): string;
begin
  Result := EscapeText(ExpandTabs(S));
  { twice, for three line ends in a row }
  Result := StringReplace(Result, #10#10, #10' '#10, [rfReplaceAll]);
  Result := StringReplace(Result, #10#10, #10' '#10, [rfReplaceAll]);
  Result := StringReplace(Result, ' ', '&nbsp;', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '<br>'#10, [rfReplaceAll]);
end;

{ '%0*d' % (Width, int(Digits)) }
function Number(const Digits: string; Width: Integer): string;
begin
  Result := XrIntStr(Digits).IntValue;
  while Length(Result) < Width do
    Result := '0' + Result;
end;

{ the documentation as HTML, with links for addresses, RFCs, PEPs and the }
function TXmlRpcHtmlDoc.Markup(const Text: string;
  { names of functions }
  const Funcs: TStringArray): string;
var
  Pattern: TRePattern;
  M: TReMatch;
  Matches: TReMatchList;
  I, Here: Integer;
  All, Name, Url: string;
begin
  Result := '';
  Here := 0;
  { XXX Note that this regular expression does not allow for the
    hyperlinking of arbitrary strings being used as method names. Only
    methods with names consisting of word characters and '.'s are
    hyperlinked. }
  Pattern := ReCompile('\b((http|https|ftp)://\S+[\w/]|' +
    'RFC[- ]?(\d+)|PEP[- ]?(\d+)|(self\.)?((?:\w|\.)+))\b');
  Matches := Pattern.FindIter(Text);
  try
    for I := 0 to High(Matches) do
    begin
      M := Matches[I];
      { the text in front of the match }
      Result := Result + Preformat(Copy(Text, Here + 1,
        M.ByteStart - Here));
      Here := M.ByteEnd;
      All := M.Group(1);
      Name := '';
      { group 6 is a name, with or without "self." before it }
      if M.Start(6) >= 0 then
        Name := M.Group(6);
      if M.Start(2) >= 0 then
      begin
        Url := StringReplace(Preformat(All), '"', '&quot;', [rfReplaceAll]);
        Result := Result + '<a href="' + Url + '">' + Url + '</a>';
      end
      else if M.Start(3) >= 0 then
        Result := Result + '<a href="https://www.rfc-editor.org/rfc/rfc' +
          Number(M.Group(3), 1) + '.txt">' + Preformat(All) + '</a>'
      else if M.Start(4) >= 0 then
        Result := Result + '<a href="https://peps.python.org/pep-' +
          Number(M.Group(4), 4) + '/">' + Preformat(All) + '</a>'
      { a name with a parenthesis behind it: a link when it is a method here }
      else if Copy(Text, Here + 1, 1) = '(' then
      begin
        if Contains(Funcs, Name) then
          Name := '<a href="#-' + Name + '">' + Name + '</a>';
        Result := Result + Name;
      end
      else if M.Start(5) >= 0 then
        Result := Result + 'self.<strong>' + Name + '</strong>'
      else
        Result := Result + Name;
    end;
  finally
    for I := 0 to High(Matches) do
      Matches[I].Free;
  end;
  { and the text after the last match }
  Result := Result + Preformat(Copy(Text, Here + 1, MaxInt));
end;

{ docroutine: name, parameters and text of one method }
function TXmlRpcHtmlDoc.DocRoutine(const Name, Signature, Doc: string;
  const Funcs: TStringArray): string;
var
  Text: string;
begin
  Result := '<a name="' + EscapeText('-' + Name) + '"><strong>' +
    EscapeText(Name) + '</strong></a>' + Signature;
  Text := Markup(Doc, Funcs);
  if Text <> '' then
    Text := '<dd><tt>' + Text + '</tt></dd>';
  Result := '<dl><dt>' + Result + '</dt>' + Text + '</dl>'#10;
end;

{ docserver: the heading, the text about the server and its methods }
function TXmlRpcHtmlDoc.DocServer(const ServerName,
  PackageDocumentation: string; const Methods: array of TXmlRpcRoutine):
  string;
var
  Funcs: TStringArray;
  I: Integer;
  Text, Contents: string;
begin
  Funcs := nil;
  SetLength(Funcs, Length(Methods));
  for I := 0 to High(Methods) do
    Funcs[I] := Methods[I].Name;
  { heading }
  Result := #10'<table class="heading">'#10 +
    '<tr class="heading-text decor">'#10 +
    '<td class="title">&nbsp;<br><big><big><strong>' +
    EscapeText(ServerName) + '</strong></big></big></td>'#10 +
    '<td class="extra">&nbsp;</td></tr></table>'#10'    ';
  Text := Markup(PackageDocumentation, Funcs);
  if Text <> '' then
    Text := '<tt>' + Text + '</tt>';
  Result := Result + '<p>' + Text + '</p>'#10;
  Contents := '';
  for I := 0 to High(Methods) do
    Contents := Contents + DocRoutine(Methods[I].Name, Methods[I].Signature,
      Methods[I].Doc, Funcs);
  { bigsection }
  Result := Result + '<p>'#10'<table class="section">'#10 +
    '<tr class="decor functions-decor heading-text">'#10 +
    '<td class="section-title" colspan=3>&nbsp;<br>' +
    '<strong class="bigsection">Methods</strong></td></tr>'#10'    '#10 +
    '<tr><td class="decor functions-decor"><span class="code">' +
    '&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</span></td><td>&nbsp;</td>'#10 +
    '<td class="singlecolumn">' + Contents + '</td></tr></table>';
end;

{ a whole page around the contents }
function TXmlRpcHtmlDoc.Page(const Title, Contents: string): string;
begin
  Result := '<!DOCTYPE>'#10'<html lang="en">'#10'<head>'#10 +
    '<meta charset="utf-8">'#10'<title>Python: ' + Title + '</title>'#10 +
    '<link rel="stylesheet" type="text/css" href="/pydoc.css">' +
    '</head><body>' + Contents + '</body></html>';
end;

constructor TXmlRpcDocGenerator.Create(ADispatcher: TXmlRpcDispatcher);
begin
  inherited Create;
  FDispatcher := ADispatcher;
  { setup variables used for HTML documentation }
  FServerName := 'XML-RPC Server Documentation';
  FServerDocumentation := 'This server exports the following methods ' +
    'through the XML-RPC protocol.';
  FServerTitle := 'XML-RPC Server Documentation';
end;

{ generate_html_documentation }
function TXmlRpcDocGenerator.GenerateHtmlDocumentation: string;
var
  Names: TStringArray;
  Methods: array of TXmlRpcRoutine;
  R: TXmlRpcRoutine;
  Obj, Other: TObject;
  I, J: Integer;
  ArgString: IXmlRpcMethodArgString;
  Help: IXmlRpcMethodHelp;
  HasArgs, HasHelp: Boolean;
  Documenter: TXmlRpcHtmlDoc;
begin
  Methods := nil;
  Names := FDispatcher.SystemListMethods;
  SetLength(Methods, Length(Names));
  Obj := FDispatcher.Instance;
  HasArgs := (Obj <> nil) and
    Obj.GetInterface('XmlRpcMethodArgString', ArgString);
  HasHelp := (Obj <> nil) and Obj.GetInterface('XmlRpcMethodHelp', Help);
  for I := 0 to High(Names) do
  { where the description comes from: registered, or from the instance }
  begin
    J := FDispatcher.Find(Names[I]);
    if J >= 0 then
      R := FDispatcher.FFuncs[J]
    else
    begin
      R := Routine(Names[I], '', '');
      if not HasArgs and not HasHelp then
      begin
        if not HasInterface(Obj, 'XmlRpcDispatch') then
          try
            R := FDispatcher.InstanceRoutine(Names[I], True, Other);
          except
            on EPyAttributeError do;
          end;
      end;
    end;
    { what the special methods say is taken as it is }
    if (J < 0) and (HasArgs or HasHelp) then
    begin
      R.Signature := '(...)';
      if HasArgs then
        R.Signature := ArgString.GetMethodArgString(Names[I]);
      if R.Signature = '' then
        R.Signature := '(...)';
      if HasHelp then
        R.Doc := Help.MethodHelp(Names[I]);
    end
    else
    begin
      R.Signature := ShownSignature(R.Signature);
      R.Doc := CleanDoc(R.Doc);
    end;
    R.Name := Names[I];
    Methods[I] := R;
  end;
  Documenter := TXmlRpcHtmlDoc.Create;
  try
    Result := Documenter.Page(HtmlEscape(FServerTitle),
      Documenter.DocServer(FServerName, FServerDocumentation, Methods));
  finally
    Documenter.Free;
  end;
end;

{ the page for a browser, or its style sheet }
procedure TDocXmlRpcRequestHandler.do_GET;
var
  ContentType, Response: string;
begin
  { Check that the path is legal }
  if not IsRpcPathValid then
  begin
    Report404;
    Exit;
  end;
  if Copy(Path, Length(Path) - 3, 4) = '.css' then
  begin
    ContentType := 'text/css';
    Response := PYDOC_CSS;
  end
  else
  begin
    ContentType := 'text/html';
    Response := (Server as TDocXmlRpcServer).Docs.GenerateHtmlDocumentation;
  end;
  SendResponse(200);
  SendHeader('Content-Type', ContentType + '; charset=UTF-8');
  SendHeader('Content-length', IntToStr(Length(Response)));
  EndHeaders;
  WFile.WriteStr(Response);
end;

procedure TDocXmlRpcServer.InitAttributes;
begin
  inherited InitAttributes;
  { the generator asks the dispatcher at each request }
  FDocs := TXmlRpcDocGenerator.Create(Dispatcher);
end;

destructor TDocXmlRpcServer.Destroy;
begin
  inherited Destroy;
  FDocs.Free;
end;

class function TDocXmlRpcServer.StandardHandler: TRequestHandlerClass;
begin
  Result := TDocXmlRpcRequestHandler;
end;

{ the CGI handler is a dispatcher itself }
constructor TDocCgiXmlRpcRequestHandler.Create;
begin
  inherited Create;
  FDocs := TXmlRpcDocGenerator.Create(Self);
end;

destructor TDocCgiXmlRpcRequestHandler.Destroy;
begin
  FDocs.Free;
  inherited Destroy;
end;

procedure TDocCgiXmlRpcRequestHandler.HandleGet;
begin
  WriteAnswer(['Content-Type: text/html'], FDocs.GenerateHtmlDocumentation);
end;

end.
