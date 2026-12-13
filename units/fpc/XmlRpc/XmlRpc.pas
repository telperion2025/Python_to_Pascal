unit XmlRpc;

{ XmlRpc - Pascal port of CPython 3.12 Lib/xmlrpc/client.py:
  Marshaller/Unmarshaller (dumps/loads), DateTime and Binary
  wrappers, Fault/ProtocolError/ResponseError, MultiCall,
  and ServerProxy over an injected transport seam.

  Values are TXmlRpcValue trees (the marshalable subset:
  None, bool, int as decimal string, float, str, bytes,
  list, struct, dateTime.iso8601 wrapper, base64 Binary
  wrapper, bigdecimal, and datetime objects when
  use_datetime unpacking is requested). Conversion helpers
  to/from the Pickle unit's TPickleValue are provided.

  Documented gaps:
  - Transport is a seam: TXmlRpcTransport.RequestRaw
    returns the raw response body bytes; the built-in
    HTTP/HTTPS transports (socket backend) are not ported,
    and a nil transport raises EXmlRpcOSError. ServerProxy
    therefore needs a caller-supplied transport in this port.
  - Builtin TypeError/ValueError/OverflowError/IndexError
    conditions raise EXmlRpc* classes under EXmlRpcError
    with CPython's message texts.
  - Malformed XML raises the ElemTree parser's EParseError
    (CPython propagates xml.parsers.expat.Error with its
    own message format).
  - gzip_encode/gzip_decode and the _Method attribute
    magic are represented by explicit Pascal methods
    (Method/Call) instead of __getattr__ chaining;
    GzipDecodedResponse is not ported.
  - ServerProxy calls return the full parameter array
    instead of CPython's single-value unwrap.
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StringX, Json, ElemTree, Pickle;

type
  EXmlRpcError = class(Exception);
  EXmlRpcProtocolError = class(EXmlRpcError)
  public
    Url: string;
    ErrCode: Integer;
    ErrMsg: string;
    Headers: string;
    constructor Create(const AUrl: string;
      AErrCode: Integer;
      const AErrMsg, AHeaders: string);
    function ReprStr: string;
  end;
  EXmlRpcResponseError = class(EXmlRpcError)
  public
    constructor Create(const Msg: string = '');
  end;
  EXmlRpcFault = class(EXmlRpcError)
  public
    FaultCode: string; { decimal-normalized when int }
    FaultCodeIsInt: Boolean;
    FaultString: string;
    constructor Create(const ACode, AStr: string;
      AIsInt: Boolean = True);
    function ReprStr: string;
  end;
  EXmlRpcTypeError = class(EXmlRpcError);
  EXmlRpcValueError = class(EXmlRpcError);
  EXmlRpcOverflowError = class(EXmlRpcError);
  EXmlRpcIndexError = class(EXmlRpcError);
  EXmlRpcOSError = class(EXmlRpcError);
  EXmlRpcAssertionError = class(EXmlRpcError);

const
  XmlRpcMaxInt = 2147483647;
  XmlRpcMinInt = -2147483648;
  XmlRpcParseError = -32700;
  XmlRpcServerError = -32600;
  XmlRpcApplicationError = -32500;
  XmlRpcSystemError = -32400;
  XmlRpcTransportError = -32300;
  XmlRpcNotWellformedError = -32700;
  XmlRpcUnsupportedEncoding = -32701;
  XmlRpcInvalidEncodingChar = -32702;
  XmlRpcInvalidXmlRpc = -32600;
  XmlRpcMethodNotFound = -32601;
  XmlRpcInvalidMethodParams = -32602;
  XmlRpcInternalError = -32603;

type
  TXmlRpcValueKind = (xrNone, xrBool, xrInt, xrFloat, xrStr,
    xrBytes, xrList, xrStruct, xrDateTime, xrDateTimeObj,
    xrBinary, xrDecimal);

  TXmlRpcValue = record
    Kind: TXmlRpcValueKind;
    BoolValue: Boolean;
    IntValue: string; { normalized decimal }
    FloatValue: Double;
    StrValue: string;
    BytesValue: TByteArray;
    Items: array of TXmlRpcValue;
    StructKeys: TStringArray;
    StructValues: array of TXmlRpcValue;
    DateTimeValue: string; { xrDateTime raw string }
    DecimalValue: string; { xrDecimal raw string }
    DTYear, DTMonth, DTDay, DTHour, DTMinute, DTSecond: Integer;
  end;

  TXmlRpcValueArray = array of TXmlRpcValue;

function XrMkNone: TXmlRpcValue;
function XrMkBool(V: Boolean): TXmlRpcValue;
function XrMkInt(V: Int64): TXmlRpcValue;
function XrIntStr(const V: string): TXmlRpcValue;
function XrMkFloat(V: Double): TXmlRpcValue;
function XrMkStr(const V: string): TXmlRpcValue;
function XrMkBytes(const V: TByteArray): TXmlRpcValue;
function XrBytesStr(const V: string): TXmlRpcValue;
function XrMkList: TXmlRpcValue;
function XrMkStruct: TXmlRpcValue;
function XrDateTimeStr(const V: string): TXmlRpcValue;
function XrMkBinary(const V: TByteArray): TXmlRpcValue;
function XrDecimalStr(const V: string): TXmlRpcValue;
function XrMkDateTimeObj(Y, Mo, D, H, Mi, S: Integer): TXmlRpcValue;
procedure XrListAppend(var V: TXmlRpcValue;
  const Item: TXmlRpcValue);
procedure XrStructSet(var V: TXmlRpcValue;
  const Key: string; const Val: TXmlRpcValue);
function XrStructGet(const V: TXmlRpcValue;
  const Key: string; out Val: TXmlRpcValue): Boolean;
function XrEqual(const A, B: TXmlRpcValue): Boolean;
function XrTypeName(const V: TXmlRpcValue): string;

function XmlRpcEscape(const S: string): string;
function XmlRpcDateTimeFormat(const V: TXmlRpcValue): string;
function XmlRpcDateTimeFromTuple(Y, Mo, D, H, Mi, S: Integer): string;
function XmlRpcDateTimeParse(const S: string;
  var Y, Mo, D, H, Mi, Sec: Integer): Boolean;

procedure XrDateTimeCheck(const S: string;
  out Y, Mo, D, H, Mi, Sec: Integer);
function XmlRpcDateTimeCompare(const A, B: TXmlRpcValue): Integer;
function XmlRpcBinaryStr(const V: TXmlRpcValue): string;

function XmlRpcFromPickle(const P: TPickleValue): TXmlRpcValue;
function XmlRpcToPickle(const V: TXmlRpcValue): TPickleValue;

function XmlRpcDumps(const Params: TXmlRpcValueArray;
  const MethodName: string = '';
  MethodResponse: Boolean = False;
  const Encoding: string = '';
  AllowNone: Boolean = False): string;
function XmlRpcDumpsFault(F: EXmlRpcFault;
  const Encoding: string = ''): string;

type
  TXmlRpcUnmarshaller = class
  private
    FTypeSet: Boolean;
    FTypeIsFault: Boolean;
    FStack: TXmlRpcValueArray;
    FMarks: array of Integer;
    FData: TStringArray;
    FValue: Boolean;
    FMethodName: string;
    FHasMethodName: Boolean;
    FUseDateTime: Boolean;
    FUseBytes: Boolean;
    procedure StartTag(const Tag: string);
    procedure DataText(const Text: string);
    procedure EndTag(const Tag: string);
    procedure EndDispatch(const Tag, Data: string);
    procedure AppendVal(const V: TXmlRpcValue);
    function NormalizeTag(const Tag: string): string;
  public
    constructor Create(UseDateTime: Boolean;
      UseBuiltinTypes: Boolean);
    function CloseValues: TXmlRpcValueArray;
    property MethodName: string read FMethodName;
    property HasMethodName: Boolean read FHasMethodName;
    procedure FeedElement(Root: TElement);
  end;

function XmlRpcLoads(const Data: string;
  out MethodName: string;
  out HasMethodName: Boolean;
  UseDateTime: Boolean = False;
  UseBuiltinTypes: Boolean = False): TXmlRpcValueArray;

type
  TXmlRpcTransport = class
  public
    function RequestRaw(const Host, Handler: string;
      const Body: TByteArray;
      const ExtraHeaders: TStringArray): TByteArray; virtual;
    procedure CloseTransport; virtual;
  end;

  TXmlRpcServerProxy = class;

  TXmlRpcMethod = class
  private
    FProxy: TXmlRpcServerProxy;
    FName: string;
  public
    constructor Create(P: TXmlRpcServerProxy;
      const AName: string);
    function Method(const AName: string): TXmlRpcMethod;
    function Call(const Args: TXmlRpcValueArray): TXmlRpcValueArray;
    property Name: string read FName;
  end;

  TXmlRpcServerProxy = class
  private
    FTransport: TXmlRpcTransport;
    FOwnTransport: Boolean;
    FHost, FHandler, FEncoding: string;
    FAllowNone: Boolean;
    FUseDateTime, FUseBuiltinTypes: Boolean;
    FExtraHeaders: TStringArray;
    function DoRequest(const AMethodName: string;
      const Params: TXmlRpcValueArray): TXmlRpcValueArray;
  public
    constructor Create(const Uri: string;
      Transport: TXmlRpcTransport = nil;
      const Encoding: string = '';
      AllowNone: Boolean = False;
      UseDateTime: Boolean = False;
      UseBuiltinTypes: Boolean = False;
      const ExtraHeaders: TStringArray = nil);
    destructor Destroy; override;
    property Host: string read FHost;
    property Handler: string read FHandler;
    property TransportObj: TXmlRpcTransport read FTransport;
    function Method(const AName: string): TXmlRpcMethod;
    function CallMethod(const Name: string;
      const Args: TXmlRpcValueArray): TXmlRpcValueArray;
    procedure CloseProxy;
    function ReprStr: string;
  end;

  TXmlRpcMultiCall = class;

  TXmlRpcMultiCallMethod = class
  private
    FMultiCall: TXmlRpcMultiCall;
    FName: string;
  public
    constructor Create(M: TXmlRpcMultiCall;
      const AName: string);
    function Method(const AName: string): TXmlRpcMultiCallMethod;
    function Call(const Args: TXmlRpcValueArray): TXmlRpcValueArray;
    property Name: string read FName;
  end;

  TXmlRpcMultiCall = class
  private
    FProxy: TXmlRpcServerProxy;
    FNames: TStringArray;
    FArgsList: array of TXmlRpcValueArray;
  public
    constructor Create(P: TXmlRpcServerProxy);
    function Method(const AName: string): TXmlRpcMultiCallMethod;
    procedure AddRecordedCall(const Name: string;
      const Args: TXmlRpcValueArray);
    function Execute: TXmlRpcValueArray;
  end;

function XmlRpcMultiCallItem(const Results: TXmlRpcValueArray;
  I: Integer): TXmlRpcValue;

implementation

uses
  BigNum, Codecs;

{ ---- exceptions ---- }

constructor EXmlRpcResponseError.Create(const Msg: string = '');
begin
  inherited Create('');
  if Msg = '' then
    Message := 'ResponseError()'
  else
    Message := Format('ResponseError(%s)',
      [PythonReprStr(Msg)]);
end;

constructor EXmlRpcProtocolError.Create(const AUrl: string;
  AErrCode: Integer;
  const AErrMsg, AHeaders: string);
begin
  inherited Create('');
  Url := AUrl;
  ErrCode := AErrCode;
  ErrMsg := AErrMsg;
  Headers := AHeaders;
  Message := ReprStr;
end;

function EXmlRpcProtocolError.ReprStr: string;
begin
  Result := Format('<ProtocolError for %s: %d %s>',
    [Url, ErrCode, ErrMsg]);
end;

constructor EXmlRpcFault.Create(const ACode, AStr: string;
  AIsInt: Boolean = True);
begin
  inherited Create('');
  FaultCode := ACode;
  FaultCodeIsInt := AIsInt;
  FaultString := AStr;
  Message := ReprStr;
end;

function EXmlRpcFault.ReprStr: string;
begin
  Result := Format('<Fault %s: %s>',
    [FaultCode, PythonReprStr(FaultString)]);
end;

{ ---- value constructors ---- }

function BlankXr(K: TXmlRpcValueKind): TXmlRpcValue;
begin
  Result.Kind := K;
  Result.BoolValue := False;
  Result.IntValue := '';
  Result.FloatValue := 0;
  Result.StrValue := '';
  Result.BytesValue := nil;
  Result.Items := nil;
  Result.StructKeys := nil;
  Result.StructValues := nil;
  Result.DateTimeValue := '';
  Result.DecimalValue := '';
  Result.DTYear := 0;
  Result.DTMonth := 0;
  Result.DTDay := 0;
  Result.DTHour := 0;
  Result.DTMinute := 0;
  Result.DTSecond := 0;
end;

function XrMkNone: TXmlRpcValue;
begin
  Result := BlankXr(xrNone);
end;

function XrMkBool(V: Boolean): TXmlRpcValue;
begin
  Result := BlankXr(xrBool);
  Result.BoolValue := V;
end;

function NormalizeDecimalInt(const S: string;
  out Norm: string): Boolean;
var
  T: string;
  I, Start: Integer;
  Neg: Boolean;
begin
  Result := False;
  Norm := '';
  T := S;
  Neg := False;
  I := 1;
  if (System.Length(T) > 0) and
    ((T[1] = '+') or (T[1] = '-')) then
  begin
    Neg := T[1] = '-';
    I := 2;
  end;
  Start := I;
  while (I <= System.Length(T)) and
    (T[I] >= '0') and (T[I] <= '9') do
    Inc(I);
  if (I - Start) < 1 then
    Exit;
  if I <= System.Length(T) then
    Exit;
  while (Start < I) and (T[Start] = '0') do
    Inc(Start);
  if Start >= I then
  begin
    Norm := '0';
    Result := True;
    Exit;
  end;
  if Neg then
    Norm := '-' + Copy(T, Start, I - Start)
  else
    Norm := Copy(T, Start, I - Start);
  Result := True;
end;

function XrMkInt(V: Int64): TXmlRpcValue;
begin
  Result := BlankXr(xrInt);
  Result.IntValue := IntToStr(V);
end;

function XrIntStr(const V: string): TXmlRpcValue;
var
  N: string;
begin
  Result := BlankXr(xrInt);
  if NormalizeDecimalInt(V, N) then
    Result.IntValue := N
  else
    Result.IntValue := V;
end;

function XrMkFloat(V: Double): TXmlRpcValue;
begin
  Result := BlankXr(xrFloat);
  Result.FloatValue := V;
end;

function XrMkStr(const V: string): TXmlRpcValue;
begin
  Result := BlankXr(xrStr);
  Result.StrValue := V;
end;

function StrToBytesXr(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrXr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function XrMkBytes(const V: TByteArray): TXmlRpcValue;
begin
  Result := BlankXr(xrBytes);
  Result.BytesValue := System.Copy(V);
end;

function XrBytesStr(const V: string): TXmlRpcValue;
begin
  Result := XrMkBytes(StrToBytesXr(V));
end;

function XrMkList: TXmlRpcValue;
begin
  Result := BlankXr(xrList);
end;

function XrMkStruct: TXmlRpcValue;
begin
  Result := BlankXr(xrStruct);
end;

function XrDateTimeStr(const V: string): TXmlRpcValue;
begin
  Result := BlankXr(xrDateTime);
  Result.DateTimeValue := V;
end;

function XrMkBinary(const V: TByteArray): TXmlRpcValue;
begin
  Result := BlankXr(xrBinary);
  Result.BytesValue := System.Copy(V);
end;

function XrDecimalStr(const V: string): TXmlRpcValue;
begin
  Result := BlankXr(xrDecimal);
  Result.DecimalValue := V;
end;

function XrMkDateTimeObj(Y, Mo, D, H, Mi, S: Integer): TXmlRpcValue;
begin
  Result := BlankXr(xrDateTimeObj);
  Result.DTYear := Y;
  Result.DTMonth := Mo;
  Result.DTDay := D;
  Result.DTHour := H;
  Result.DTMinute := Mi;
  Result.DTSecond := S;
end;

procedure XrListAppend(var V: TXmlRpcValue;
  const Item: TXmlRpcValue);
begin
  SetLength(V.Items, System.Length(V.Items) + 1);
  V.Items[High(V.Items)] := Item;
end;

procedure XrStructSet(var V: TXmlRpcValue;
  const Key: string; const Val: TXmlRpcValue);
var
  I: Integer;
begin
  for I := 0 to High(V.StructKeys) do
    if V.StructKeys[I] = Key then
    begin
      V.StructValues[I] := Val;
      Exit;
    end;
  SetLength(V.StructKeys, System.Length(V.StructKeys) + 1);
  SetLength(V.StructValues, System.Length(V.StructValues) + 1);
  V.StructKeys[High(V.StructKeys)] := Key;
  V.StructValues[High(V.StructValues)] := Val;
end;

function XrStructGet(const V: TXmlRpcValue;
  const Key: string; out Val: TXmlRpcValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  Val := XrMkNone;
  if V.Kind <> xrStruct then
    Exit;
  for I := 0 to High(V.StructKeys) do
    if V.StructKeys[I] = Key then
    begin
      Val := V.StructValues[I];
      Exit(True);
    end;
end;

function XrTypeName(const V: TXmlRpcValue): string;
begin
  case V.Kind of
    xrNone: Result := '<class ''NoneType''>';
    xrBool: Result := '<class ''bool''>';
    xrInt: Result := '<class ''int''>';
    xrFloat: Result := '<class ''float''>';
    xrStr: Result := '<class ''str''>';
    xrBytes: Result := '<class ''bytes''>';
    xrList: Result := '<class ''list''>';
    xrStruct: Result := '<class ''dict''>';
    xrDateTime: Result := '<class ''xmlrpc.client.DateTime''>';
    xrDateTimeObj: Result := '<class ''datetime.datetime''>';
    xrBinary: Result := '<class ''xmlrpc.client.Binary''>';
    xrDecimal: Result := '<class ''decimal.Decimal''>';
  else
    Result := '<class ''object''>';
  end;
end;

function XmlRpcEscape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to System.Length(S) do
  begin
    case S[I] of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
    else
      Result := Result + S[I];
    end;
  end;
end;

function Pad2(V: Integer): string;
begin
  Result := Chr(48 + (V div 10) mod 10) +
    Chr(48 + V mod 10);
end;

function Pad4(V: Integer): string;
begin
  Result := Chr(48 + (V div 1000) mod 10) +
    Chr(48 + (V div 100) mod 10) +
    Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;

function XmlRpcDateTimeFormat(const V: TXmlRpcValue): string;
begin
  if V.Kind = xrDateTimeObj then
    Result := Pad4(V.DTYear) + Pad2(V.DTMonth) +
      Pad2(V.DTDay) + 'T' + Pad2(V.DTHour) + ':' +
      Pad2(V.DTMinute) + ':' + Pad2(V.DTSecond)
  else if V.Kind = xrDateTime then
    Result := V.DateTimeValue
  else
    Result := '';
end;

function XmlRpcDateTimeFromTuple(Y, Mo, D, H, Mi, S: Integer): string;
begin
  Result := Pad4(Y) + Pad2(Mo) + Pad2(D) + 'T' +
    Pad2(H) + ':' + Pad2(Mi) + ':' + Pad2(S);
end;

function DigitsAt(const S: string; Start, Count: Integer;
  out V: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := 0;
  if Start + Count - 1 > System.Length(S) then
    Exit;
  for I := Start to Start + Count - 1 do
  begin
    if (S[I] < '0') or (S[I] > '9') then
      Exit;
    V := V * 10 + (Ord(S[I]) - 48);
  end;
  Result := True;
end;

function XmlRpcDateTimeParse(const S: string;
  var Y, Mo, D, H, Mi, Sec: Integer): Boolean;
begin
  Result := False;
  Y := 0; Mo := 0; D := 0; H := 0; Mi := 0; Sec := 0;
  if System.Length(S) <> 17 then
    Exit;
  if (S[9] <> 'T') or (S[12] <> ':') or (S[15] <> ':') then
    Exit;
  Result := DigitsAt(S, 1, 4, Y) and DigitsAt(S, 5, 2, Mo) and
    DigitsAt(S, 7, 2, D) and DigitsAt(S, 10, 2, H) and
    DigitsAt(S, 13, 2, Mi) and DigitsAt(S, 16, 2, Sec);
end;

procedure XrDateTimeCheck(const S: string;
  out Y, Mo, D, H, Mi, Sec: Integer);
begin
  if not XmlRpcDateTimeParse(S, Y, Mo, D, H, Mi, Sec) then
    raise EXmlRpcValueError.Create(Format(
      'time data %s does not match format ''%%Y%%m%%dT%%H:%%M:%%S''',
      [PythonReprStr(S)]));
end;

function XmlRpcDateTimeCompare(const A, B: TXmlRpcValue): Integer;
var
  SA, SB: string;
begin
  SA := XmlRpcDateTimeFormat(A);
  SB := XmlRpcDateTimeFormat(B);
  if B.Kind = xrStr then
    SB := B.StrValue;
  if A.Kind = xrStr then
    SA := A.StrValue;
  if SA < SB then
    Result := -1
  else if SA > SB then
    Result := 1
  else
    Result := 0;
end;

function XmlRpcBinaryStr(const V: TXmlRpcValue): string;
begin
  if V.Kind = xrBinary then
    Result := BytesToStrXr(V.BytesValue)
  else if V.Kind = xrBytes then
    Result := BytesToStrXr(V.BytesValue)
  else
    Result := '';
end;

function XrEqual(const A, B: TXmlRpcValue): Boolean;
var
  I: Integer;
begin
  if (A.Kind = xrDateTime) and (B.Kind = xrDateTimeObj) then
    Exit(XmlRpcDateTimeCompare(A, B) = 0);
  if (B.Kind = xrDateTime) and (A.Kind = xrDateTimeObj) then
    Exit(XmlRpcDateTimeCompare(A, B) = 0);
  if ((A.Kind = xrBytes) or (A.Kind = xrBinary)) and
    ((B.Kind = xrBytes) or (B.Kind = xrBinary)) then
  begin
    if System.Length(A.BytesValue) <>
      System.Length(B.BytesValue) then
      Exit(False);
    for I := 0 to High(A.BytesValue) do
      if A.BytesValue[I] <> B.BytesValue[I] then
        Exit(False);
    Exit(True);
  end;
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    xrNone: Result := True;
    xrBool: Result := A.BoolValue = B.BoolValue;
    xrInt: Result := A.IntValue = B.IntValue;
    xrFloat: Result := A.FloatValue = B.FloatValue;
    xrStr: Result := A.StrValue = B.StrValue;
    xrBytes, xrBinary:
      begin
        if System.Length(A.BytesValue) <>
          System.Length(B.BytesValue) then
          Exit(False);
        for I := 0 to High(A.BytesValue) do
          if A.BytesValue[I] <> B.BytesValue[I] then
            Exit(False);
        Result := True;
      end;
    xrList:
      begin
        if System.Length(A.Items) <>
          System.Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not XrEqual(A.Items[I], B.Items[I]) then
            Exit(False);
        Result := True;
      end;
    xrStruct:
      begin
        if System.Length(A.StructKeys) <>
          System.Length(B.StructKeys) then
          Exit(False);
        for I := 0 to High(A.StructKeys) do
        begin
          if B.StructKeys[I] <> A.StructKeys[I] then
            Exit(False);
          if not XrEqual(A.StructValues[I],
            B.StructValues[I]) then
            Exit(False);
        end;
        Result := True;
      end;
    xrDateTime: Result := A.DateTimeValue = B.DateTimeValue;
    xrDecimal: Result := A.DecimalValue = B.DecimalValue;
    xrDateTimeObj:
      Result := XmlRpcDateTimeFormat(A) =
        XmlRpcDateTimeFormat(B);
  else
    Result := False;
  end;
end;

{ ---- TPickleValue conversions (veneer) ---- }

function PickleKindName(K: TPickleKind): string;
begin
  case K of
    pkNone: Result := 'NoneType';
    pkBool: Result := 'bool';
    pkInt: Result := 'int';
    pkFloat: Result := 'float';
    pkStr: Result := 'str';
    pkBytes: Result := 'bytes';
    pkByteArray: Result := 'bytearray';
    pkList: Result := 'list';
    pkTuple: Result := 'tuple';
    pkDict: Result := 'dict';
    pkSet: Result := 'set';
    pkFrozenSet: Result := 'frozenset';
    pkDateTime: Result := 'datetime.datetime';
    pkTimedelta: Result := 'datetime.timedelta';
    pkGlobal: Result := 'global';
    pkTZOffset: Result := 'tzoffset';
  else
    Result := 'object';
  end;
end;

function XmlRpcFromPickle(const P: TPickleValue): TXmlRpcValue;
var
  I: Integer;
begin
  case P.Kind of
    pkNone: Result := XrMkNone;
    pkBool: Result := XrMkBool(P.BoolValue);
    pkInt:
      begin
        Result := BlankXr(xrInt);
        Result.IntValue := BigToString(P.IntValue);
      end;
    pkFloat: Result := XrMkFloat(P.FloatValue);
    pkStr: Result := XrMkStr(P.StringValue);
    pkBytes, pkByteArray: Result := XrMkBytes(P.DataValue);
    pkList, pkTuple:
      begin
        Result := XrMkList;
        for I := 0 to High(P.Items) do
          XrListAppend(Result, XmlRpcFromPickle(P.Items[I]));
      end;
    pkDict:
      begin
        Result := XrMkStruct;
        for I := 0 to High(P.Keys) do
        begin
          if P.Keys[I].Kind <> pkStr then
            raise EXmlRpcTypeError.Create(
              'dictionary key must be string');
          XrStructSet(Result, P.Keys[I].StringValue,
            XmlRpcFromPickle(P.DictValues[I]));
        end;
      end;
    pkDateTime:
      if P.DTHasTZ then
        raise EXmlRpcTypeError.Create(
          'cannot marshal <class ''datetime.datetime''> objects')
      else
        Result := XrMkDateTimeObj(P.DTYear, P.DTMonth, P.DTDay,
          P.DTHour, P.DTMinute, P.DTSecond);
  else
    raise EXmlRpcTypeError.Create(Format(
      'cannot marshal <class ''%s''> objects',
      [PickleKindName(P.Kind)]));
  end;
end;

function XmlRpcToPickle(const V: TXmlRpcValue): TPickleValue;
var
  I: Integer;
  Y, Mo, D, H, Mi, Sec: Integer;
begin
  case V.Kind of
    xrNone: Result := PickleNone;
    xrBool: Result := PickleBool(V.BoolValue);
    xrInt:
      Result := PickleBigInt(BigFromString(V.IntValue));
    xrFloat: Result := PickleFloat(V.FloatValue);
    xrStr: Result := PickleStr(V.StrValue);
    xrBytes: Result := PickleBytes(V.BytesValue);
    xrBinary: Result := PickleBytes(V.BytesValue);
    xrList:
      begin
        Result := PickleList;
        for I := 0 to High(V.Items) do
          PickleListAppend(Result,
            XmlRpcToPickle(V.Items[I]));
      end;
    xrStruct:
      begin
        Result := PickleDict;
        for I := 0 to High(V.StructKeys) do
          PickleDictSet(Result, PickleStr(V.StructKeys[I]),
            XmlRpcToPickle(V.StructValues[I]));
      end;
    xrDateTime:
      begin
        Y := 0; Mo := 0; D := 0; H := 0; Mi := 0; Sec := 0;
        XrDateTimeCheck(V.DateTimeValue, Y, Mo, D, H, Mi, Sec);
        Result := PickleDateTime(Y, Mo, D, H, Mi, Sec, 0);
      end;
    xrDateTimeObj:
      Result := PickleDateTime(V.DTYear, V.DTMonth, V.DTDay,
        V.DTHour, V.DTMinute, V.DTSecond, 0);
    xrDecimal:
      Result := PickleStr(V.DecimalValue);
  else
    Result := PickleNone;
  end;
end;

{ ---- Marshaller ---- }

function IntExceedsXmlRpc(const Dec: string): Boolean;
var
  Digits: string;
  Neg: Boolean;
begin
  Digits := Dec;
  Neg := False;
  if (System.Length(Digits) > 0) and (Digits[1] = '-') then
  begin
    Neg := True;
    Digits := Copy(Digits, 2, System.Length(Digits) - 1);
  end;
  if System.Length(Digits) > 10 then
    Exit(True);
  if System.Length(Digits) < 10 then
    Exit(False);
  if Neg then
    Result := Digits > '2147483648'
  else
    Result := Digits > '2147483647';
end;

function Base64EncodeBytesText(const Data: TByteArray): string;
var
  Enc: TByteArray;
begin
  Enc := CodecEncodeBytes(Data, 'base64');
  Result := BytesToStrXr(Enc);
end;

procedure DumpValueStr(const V: TXmlRpcValue;
  var Out: string; AllowNone: Boolean);
var
  I: Integer;
  Enc: string;
begin
  case V.Kind of
    xrNone:
      begin
        if not AllowNone then
          raise EXmlRpcTypeError.Create(
            'cannot marshal None unless allow_none is enabled');
        Out := Out + '<value><nil/></value>';
      end;
    xrBool:
      begin
        Out := Out + '<value><boolean>';
        if V.BoolValue then
          Out := Out + '1'
        else
          Out := Out + '0';
        Out := Out + '</boolean></value>' + #10;
      end;
    xrInt:
      begin
        if IntExceedsXmlRpc(V.IntValue) then
          raise EXmlRpcOverflowError.Create(
            'int exceeds XML-RPC limits');
        Out := Out + '<value><int>' + V.IntValue +
          '</int></value>' + #10;
      end;
    xrFloat:
      Out := Out + '<value><double>' +
        PythonFloatRepr(V.FloatValue) +
        '</double></value>' + #10;
    xrStr:
      Out := Out + '<value><string>' +
        XmlRpcEscape(V.StrValue) + '</string></value>' + #10;
    xrBytes:
      begin
        Enc := Base64EncodeBytesText(V.BytesValue);
        Out := Out + '<value><base64>' + #10 + Enc +
          '</base64></value>' + #10;
      end;
    xrBinary:
      begin
        Enc := Base64EncodeBytesText(V.BytesValue);
        Out := Out + '<value><base64>' + #10 + Enc +
          '</base64></value>' + #10;
      end;
    xrList:
      begin
        Out := Out + '<value><array><data>' + #10;
        for I := 0 to High(V.Items) do
          DumpValueStr(V.Items[I], Out, AllowNone);
        Out := Out + '</data></array></value>' + #10;
      end;
    xrStruct:
      begin
        Out := Out + '<value><struct>' + #10;
        for I := 0 to High(V.StructKeys) do
        begin
          Out := Out + '<member>' + #10;
          Out := Out + '<name>' +
            XmlRpcEscape(V.StructKeys[I]) + '</name>' + #10;
          DumpValueStr(V.StructValues[I], Out, AllowNone);
          Out := Out + '</member>' + #10;
        end;
        Out := Out + '</struct></value>' + #10;
      end;
    xrDateTime, xrDateTimeObj:
      Out := Out + '<value><dateTime.iso8601>' +
        XmlRpcDateTimeFormat(V) +
        '</dateTime.iso8601></value>' + #10;
    xrDecimal:
      raise EXmlRpcTypeError.Create(Format(
        'cannot marshal %s objects', [XrTypeName(V)]));
  end;
end;


function XmlRpcDumps(const Params: TXmlRpcValueArray;
  const MethodName: string = '';
  MethodResponse: Boolean = False;
  const Encoding: string = '';
  AllowNone: Boolean = False): string;
var
  Data, EncName: string;
  I: Integer;
begin
  if MethodResponse and (System.Length(Params) <> 1) then
    raise EXmlRpcAssertionError.Create(
      'response tuple must be a singleton');
  Data := '<params>' + #10;
  for I := 0 to High(Params) do
  begin
    Data := Data + '<param>' + #10;
    DumpValueStr(Params[I], Data, AllowNone);
    Data := Data + '</param>' + #10;
  end;
  Data := Data + '</params>' + #10;
  EncName := Encoding;
  if EncName = '' then
    EncName := 'utf-8';
  if MethodName <> '' then
  begin
    if EncName <> 'utf-8' then
      Result := Format(
        '<?xml version=''1.0'' encoding=''%s''?>' + #10,
        [EncName])
    else
      Result := '<?xml version=''1.0''?>' + #10;
    Result := Result + '<methodCall>' + #10 +
      '<methodName>' + MethodName + '</methodName>' + #10 +
      Data + '</methodCall>' + #10;
  end
  else if MethodResponse then
  begin
    if EncName <> 'utf-8' then
      Result := Format(
        '<?xml version=''1.0'' encoding=''%s''?>' + #10,
        [EncName])
    else
      Result := '<?xml version=''1.0''?>' + #10;
    Result := Result + '<methodResponse>' + #10 +
      Data + '</methodResponse>' + #10;
  end
  else
    Result := Data;
end;

function XmlRpcDumpsFault(F: EXmlRpcFault;
  const Encoding: string = ''): string;
var
  S: TXmlRpcValue;
  Data, EncName: string;
begin
  S := XrMkStruct;
  XrStructSet(S, 'faultCode', XrIntStr(F.FaultCode));
  XrStructSet(S, 'faultString', XrMkStr(F.FaultString));
  Data := '<fault>' + #10;
  DumpValueStr(S, Data, False);
  Data := Data + '</fault>' + #10;
  EncName := Encoding;
  if EncName = '' then
    EncName := 'utf-8';
  if EncName <> 'utf-8' then
    Result := Format(
      '<?xml version=''1.0'' encoding=''%s''?>' + #10,
      [EncName])
  else
    Result := '<?xml version=''1.0''?>' + #10;
  Result := Result + '<methodResponse>' + #10 +
    Data + '</methodResponse>' + #10;
end;

{ ---- Unmarshaller ---- }

constructor TXmlRpcUnmarshaller.Create(UseDateTime: Boolean;
  UseBuiltinTypes: Boolean);
begin
  inherited Create;
  FTypeSet := False;
  FTypeIsFault := False;
  FStack := nil;
  FMarks := nil;
  FData := nil;
  FValue := False;
  FMethodName := '';
  FHasMethodName := False;
  FUseDateTime := UseBuiltinTypes or UseDateTime;
  FUseBytes := UseBuiltinTypes;
end;

procedure TXmlRpcUnmarshaller.AppendVal(const V: TXmlRpcValue);
begin
  SetLength(FStack, System.Length(FStack) + 1);
  FStack[High(FStack)] := V;
end;

function TXmlRpcUnmarshaller.NormalizeTag(const Tag: string): string;
var
  P: Integer;
begin
  Result := Tag;
  if (System.Length(Result) > 0) and (Result[1] = '{') then
  begin
    P := Pos('}', Result);
    if P > 0 then
      Result := Copy(Result, P + 1,
        System.Length(Result) - P);
  end;
  P := Pos(':', Result);
  if P > 0 then
    Result := Copy(Result, P + 1, System.Length(Result) - P);
  { CPython split(':')[-1]: take after last ':' }
  while Pos(':', Result) > 0 do
  begin
    P := Pos(':', Result);
    Result := Copy(Result, P + 1, System.Length(Result) - P);
  end;
end;

function IsDispatchTag(const Tag: string): Boolean;
begin
  Result := (Tag = 'nil') or (Tag = 'boolean') or
    (Tag = 'i1') or (Tag = 'i2') or (Tag = 'i4') or
    (Tag = 'i8') or (Tag = 'int') or
    (Tag = 'biginteger') or (Tag = 'double') or
    (Tag = 'float') or (Tag = 'bigdecimal') or
    (Tag = 'string') or (Tag = 'name') or
    (Tag = 'array') or (Tag = 'struct') or
    (Tag = 'base64') or (Tag = 'dateTime.iso8601') or
    (Tag = 'value') or (Tag = 'params') or
    (Tag = 'fault') or (Tag = 'methodName');
end;

procedure TXmlRpcUnmarshaller.StartTag(const Tag: string);
var
  NT: string;
begin
  NT := NormalizeTag(Tag);
  if (NT = 'array') or (NT = 'struct') then
  begin
    SetLength(FMarks, System.Length(FMarks) + 1);
    FMarks[High(FMarks)] := System.Length(FStack);
  end;
  FData := nil;
  if FValue and (not IsDispatchTag(NT)) then
    raise EXmlRpcResponseError.Create(Format(
      'unknown tag %s', [PythonReprStr(NT)]));
  FValue := NT = 'value';
end;

procedure TXmlRpcUnmarshaller.DataText(const Text: string);
begin
  SetLength(FData, System.Length(FData) + 1);
  FData[High(FData)] := Text;
end;

function JoinData(const Chunks: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Chunks) do
    Result := Result + Chunks[I];
end;

function TrimWsSimple(const S: string): string; forward;

function ParsePythonIntStr(const Data: string;
  out Norm: string): Boolean;
var
  T, Clean: string;
  I: Integer;
  PrevDigit: Boolean;
begin
  Result := False;
  Norm := '';
  T := TrimWsSimple(Data);
  if T = '' then
    Exit;
  Clean := '';
  I := 1;
  if (T[1] = '+') or (T[1] = '-') then
  begin
    Clean := T[1];
    Inc(I);
    if I > System.Length(T) then
      Exit;
  end;
  PrevDigit := False;
  while I <= System.Length(T) do
  begin
    if T[I] = '_' then
    begin
      if not PrevDigit then
        Exit;
      if (I + 1 > System.Length(T)) or
        (T[I + 1] < '0') or (T[I + 1] > '9') then
        Exit;
      PrevDigit := False;
      Inc(I);
      Continue;
    end;
    if (T[I] < '0') or (T[I] > '9') then
      Exit;
    PrevDigit := True;
    Clean := Clean + T[I];
    Inc(I);
  end;
  if not PrevDigit then
    Exit;
  Result := NormalizeDecimalInt(Clean, Norm);
end;

function TrimWsSimple(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9, #10, #13, #11, #12]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #10, #13, #11, #12]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function Base64DecodeLoose(const S: string): TByteArray;
var
  Clean: string;
  I: Integer;
  C: Char;
  V, Acc, AccBits, Rem: Integer;
begin
  Result := nil;
  Clean := '';
  for I := 1 to System.Length(S) do
  begin
    C := S[I];
    if ((C >= 'A') and (C <= 'Z')) or
      ((C >= 'a') and (C <= 'z')) or
      ((C >= '0') and (C <= '9')) or
      (C = '+') or (C = '/') then
      Clean := Clean + C;
  end;
  Acc := 0;
  AccBits := 0;
  for I := 1 to System.Length(Clean) do
  begin
    C := Clean[I];
    if (C >= 'A') and (C <= 'Z') then
      V := Ord(C) - 65
    else if (C >= 'a') and (C <= 'z') then
      V := Ord(C) - 97 + 26
    else if (C >= '0') and (C <= '9') then
      V := Ord(C) - 48 + 52
    else if C = '+' then
      V := 62
    else
      V := 63;
    Acc := (Acc shl 6) or V;
    AccBits := AccBits + 6;
    if AccBits >= 8 then
    begin
      Dec(AccBits, 8);
      Rem := (Acc shr AccBits) and 255;
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Byte(Rem);
    end;
  end;
end;

function TryParsePythonFloat(const Data: string;
  out V: Double): Boolean;
var
  T: string;
  Clean: string;
  I: Integer;
begin
  Result := False;
  V := 0;
  T := TrimWsSimple(Data);
  Clean := '';
  for I := 1 to System.Length(T) do
    if T[I] <> '_' then
      Clean := Clean + T[I];
  if (Clean = 'inf') or (Clean = '+inf') or
    (Clean = 'infinity') or (Clean = '+infinity') then
  begin
    V := 1.0 / 0.0;
    Exit(True);
  end;
  if (Clean = '-inf') or (Clean = '-infinity') then
  begin
    V := -1.0 / 0.0;
    Exit(True);
  end;
  if (Clean = 'nan') or (Clean = '+nan') or (Clean = '-nan') then
  begin
    V := 0.0 / 0.0;
    Exit(True);
  end;
  try
    V := PythonFloatParse(Clean);
    Result := True;
  except
    Result := False;
  end;
end;

procedure TXmlRpcUnmarshaller.EndDispatch(const Tag,
  Data: string);
var
  NT: string;
  Mark, I, J: Integer;
  V: TXmlRpcValue;
  Norm: string;
  Flt: Double;
  Y, Mo, D, H, Mi, Sec: Integer;
  Raw: TByteArray;
begin
  NT := NormalizeTag(Tag);
  if NT = 'nil' then
  begin
    AppendVal(XrMkNone);
    FValue := False;
  end
  else if NT = 'boolean' then
  begin
    if Data = '0' then
      AppendVal(XrMkBool(False))
    else if Data = '1' then
      AppendVal(XrMkBool(True))
    else
      raise EXmlRpcTypeError.Create('bad boolean value');
    FValue := False;
  end
  else if (NT = 'i1') or (NT = 'i2') or (NT = 'i4') or
    (NT = 'i8') or (NT = 'int') or
    (NT = 'biginteger') then
  begin
    if not ParsePythonIntStr(Data, Norm) then
      raise EXmlRpcValueError.Create(Format(
        'invalid literal for int() with base 10: %s',
        [PythonReprStr(Data)]));
    AppendVal(XrIntStr(Norm));
    FValue := False;
  end
  else if (NT = 'double') or (NT = 'float') then
  begin
    if not TryParsePythonFloat(Data, Flt) then
      raise EXmlRpcValueError.Create(Format(
        'could not convert string to float: %s',
        [PythonReprStr(Data)]));
    AppendVal(XrMkFloat(Flt));
    FValue := False;
  end
  else if NT = 'bigdecimal' then
  begin
    AppendVal(XrDecimalStr(TrimWsSimple(Data)));
    FValue := False;
  end
  else if (NT = 'string') or (NT = 'name') then
  begin
    AppendVal(XrMkStr(Data));
    FValue := False;
  end
  else if NT = 'array' then
  begin
    Mark := FMarks[High(FMarks)];
    SetLength(FMarks, System.Length(FMarks) - 1);
    V := XrMkList;
    for I := Mark to High(FStack) do
      XrListAppend(V, FStack[I]);
    SetLength(FStack, Mark + 1);
    FStack[Mark] := V;
    FValue := False;
  end
  else if NT = 'struct' then
  begin
    Mark := FMarks[High(FMarks)];
    SetLength(FMarks, System.Length(FMarks) - 1);
    V := XrMkStruct;
    I := Mark;
    while I <= High(FStack) do
    begin
      if I + 1 > High(FStack) then
        raise EXmlRpcIndexError.Create(
          'list index out of range');
      if FStack[I].Kind <> xrStr then
        raise EXmlRpcTypeError.Create(
          'dictionary key must be string');
      XrStructSet(V, FStack[I].StrValue, FStack[I + 1]);
      Inc(I, 2);
    end;
    SetLength(FStack, Mark + 1);
    FStack[Mark] := V;
    FValue := False;
  end
  else if NT = 'base64' then
  begin
    Raw := Base64DecodeLoose(Data);
    if FUseBytes then
      AppendVal(XrMkBytes(Raw))
    else
      AppendVal(XrMkBinary(Raw));
    FValue := False;
  end
  else if NT = 'dateTime.iso8601' then
  begin
    if FUseDateTime then
    begin
      XrDateTimeCheck(TrimWsSimple(Data), Y, Mo, D, H, Mi, Sec);
      AppendVal(XrMkDateTimeObj(Y, Mo, D, H, Mi, Sec));
    end
    else
      AppendVal(XrDateTimeStr(TrimWsSimple(Data)));
    FValue := False;
  end
  else if NT = 'value' then
  begin
    if FValue then
    begin
      AppendVal(XrMkStr(Data));
      FValue := False;
    end;
  end
  else if NT = 'params' then
  begin
    FTypeSet := True;
    FTypeIsFault := False;
  end
  else if NT = 'fault' then
  begin
    FTypeSet := True;
    FTypeIsFault := True;
  end
  else if NT = 'methodName' then
  begin
    FMethodName := Data;
    FHasMethodName := True;
    FTypeSet := True;
    FTypeIsFault := False;
  end
  else if (NT = 'methodCall') or (NT = 'methodResponse') or
    (NT = 'param') or (NT = 'member') or (NT = 'data') then
  begin
    { no handler in CPython dispatch: unknown tag ignored }
  end
  else
  begin
    { unknown tag: ignored (CPython end_dispatch returns) }
  end;
end;

procedure TXmlRpcUnmarshaller.EndTag(const Tag: string);
begin
  EndDispatch(Tag, JoinData(FData));
end;

procedure TXmlRpcUnmarshaller.FeedElement(Root: TElement);

  procedure Walk(Elem: TElement);
  var
    I: Integer;
    Child: TElement;
  begin
    StartTag(Elem.Tag);
    if Elem.Text <> '' then
      DataText(Elem.Text);
    for I := 0 to Elem.Len - 1 do
    begin
      Child := Elem.ChildAt(I);
      Walk(Child);
      if Child.Tail <> '' then
        DataText(Child.Tail);
    end;
    EndTag(Elem.Tag);
  end;

begin
  Walk(Root);
end;

function TXmlRpcUnmarshaller.CloseValues: TXmlRpcValueArray;
var
  V, CodeV, StrV: TXmlRpcValue;
  CodeStr: string;
  IsInt: Boolean;
begin
  Result := nil;
  if (not FTypeSet) or (System.Length(FMarks) > 0) then
    raise EXmlRpcResponseError.Create('');
  if FTypeIsFault then
  begin
    if System.Length(FStack) < 1 then
      raise EXmlRpcIndexError.Create(
        'list index out of range');
    V := FStack[0];
    if V.Kind <> xrStruct then
      raise EXmlRpcTypeError.Create(Format(
        'argument of type %s is not a mapping',
        [XrTypeName(V)]));
    if not XrStructGet(V, 'faultCode', CodeV) then
      raise EXmlRpcTypeError.Create(
        'Fault.__init__() missing 1 required positional argument: ''faultCode''');
    if not XrStructGet(V, 'faultString', StrV) then
      raise EXmlRpcTypeError.Create(
        'Fault.__init__() missing 1 required positional argument: ''faultString''');
    IsInt := CodeV.Kind = xrInt;
    if IsInt then
      CodeStr := CodeV.IntValue
    else if CodeV.Kind = xrStr then
      CodeStr := CodeV.StrValue
    else
      CodeStr := '';
    raise EXmlRpcFault.Create(CodeStr,
      StrV.StrValue, IsInt);
  end;
  Result := System.Copy(FStack);
end;

function XmlRpcLoads(const Data: string;
  out MethodName: string;
  out HasMethodName: Boolean;
  UseDateTime: Boolean;
  UseBuiltinTypes: Boolean): TXmlRpcValueArray;
var
  Root: TElement;
  U: TXmlRpcUnmarshaller;
begin
  Root := ParseXmlString(Data);
  try
    U := TXmlRpcUnmarshaller.Create(UseDateTime,
      UseBuiltinTypes);
    try
      U.FeedElement(Root);
      Result := U.CloseValues;
      MethodName := U.MethodName;
      HasMethodName := U.HasMethodName;
    finally
      U.Free;
    end;
  finally
    Root.Free;
  end;
end;

{ ---- transport seam / ServerProxy / MultiCall ---- }

function TXmlRpcTransport.RequestRaw(const Host,
  Handler: string; const Body: TByteArray;
  const ExtraHeaders: TStringArray): TByteArray;
begin
  Result := nil;
  raise EXmlRpcOSError.Create(
    'no XML-RPC transport available (backend required)');
end;

procedure TXmlRpcTransport.CloseTransport;
begin
end;

constructor TXmlRpcMethod.Create(P: TXmlRpcServerProxy;
  const AName: string);
begin
  inherited Create;
  FProxy := P;
  FName := AName;
end;

function TXmlRpcMethod.Method(const AName: string): TXmlRpcMethod;
begin
  Result := TXmlRpcMethod.Create(FProxy, FName + '.' + AName);
end;

function TXmlRpcMethod.Call(
  const Args: TXmlRpcValueArray): TXmlRpcValueArray;
begin
  Result := FProxy.CallMethod(FName, Args);
end;

function LowerAsciiX(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function ParseUrlParts(const Uri: string;
  out Host, Handler: string): Boolean;
var
  Rest, Authority: string;
  P, Slash: Integer;
begin
  P := Pos('://', Uri);
  if P < 1 then
    Exit(False);
  Rest := Copy(Uri, P + 3, System.Length(Uri) - P - 2);
  Slash := Pos('/', Rest);
  if Slash < 1 then
  begin
    Authority := Rest;
    Handler := '';
  end
  else
  begin
    Authority := Copy(Rest, 1, Slash - 1);
    Handler := Copy(Rest, Slash,
      System.Length(Rest) - Slash + 1);
  end;
  Host := Authority;
  if Handler = '' then
    Handler := '/RPC2';
  Result := True;
end;

constructor TXmlRpcServerProxy.Create(const Uri: string;
  Transport: TXmlRpcTransport = nil;
  const Encoding: string = '';
  AllowNone: Boolean = False;
  UseDateTime: Boolean = False;
  UseBuiltinTypes: Boolean = False;
  const ExtraHeaders: TStringArray = nil);
var
  Scheme: string;
  P: Integer;
begin
  inherited Create;
  P := Pos('://', Uri);
  if P < 1 then
    raise EXmlRpcOSError.Create(
      'unsupported XML-RPC protocol');
  Scheme := LowerAsciiX(Copy(Uri, 1, P - 1));
  if (Scheme <> 'http') and (Scheme <> 'https') then
    raise EXmlRpcOSError.Create(
      'unsupported XML-RPC protocol');
  if not ParseUrlParts(Uri, FHost, FHandler) then
    raise EXmlRpcOSError.Create(
      'unsupported XML-RPC protocol');
  FTransport := Transport;
  FOwnTransport := Transport = nil;
  FEncoding := Encoding;
  if FEncoding = '' then
    FEncoding := 'utf-8';
  FAllowNone := AllowNone;
  FUseDateTime := UseDateTime;
  FUseBuiltinTypes := UseBuiltinTypes;
  FExtraHeaders := System.Copy(ExtraHeaders);
end;

destructor TXmlRpcServerProxy.Destroy;
begin
  if FOwnTransport and (FTransport <> nil) then
    FTransport.Free;
  inherited Destroy;
end;

function TXmlRpcServerProxy.DoRequest(
  const AMethodName: string;
  const Params: TXmlRpcValueArray): TXmlRpcValueArray;
var
  BodyText: string;
  Body: TByteArray;
  Resp: TByteArray;
  MName: string;
  HasMName: Boolean;
  Headers: TStringArray;
  I: Integer;
begin
  BodyText := XmlRpcDumps(Params, AMethodName, False,
    FEncoding, FAllowNone);
  Body := StrToBytesXr(BodyText);
  Headers := System.Copy(FExtraHeaders);
  I := System.Length(Headers);
  { Authorization from userinfo in host is added only by
    real transports in CPython (make_connection); the seam
    receives the raw netloc host like Transport.request }
  if FTransport = nil then
    raise EXmlRpcOSError.Create(
      'no XML-RPC transport available (backend required)');
  Resp := FTransport.RequestRaw(FHost, FHandler, Body, Headers);
  Result := XmlRpcLoads(BytesToStrXr(Resp),
    MName, HasMName, FUseDateTime, FUseBuiltinTypes);
  if System.Length(Result) = 1 then
  begin
    SetLength(Result, 1);
  end;
end;

function TXmlRpcServerProxy.CallMethod(const Name: string;
  const Args: TXmlRpcValueArray): TXmlRpcValueArray;
begin
  Result := DoRequest(Name, Args);
end;

function TXmlRpcServerProxy.Method(
  const AName: string): TXmlRpcMethod;
begin
  Result := TXmlRpcMethod.Create(Self, AName);
end;

procedure TXmlRpcServerProxy.CloseProxy;
begin
  if FTransport <> nil then
    FTransport.CloseTransport;
end;

function TXmlRpcServerProxy.ReprStr: string;
begin
  Result := Format('<%s for %s%s>',
    [ClassName, FHost, FHandler]);
end;

function XrListFromArray(const A: TXmlRpcValueArray): TXmlRpcValue; forward;

constructor TXmlRpcMultiCall.Create(P: TXmlRpcServerProxy);
begin
  inherited Create;
  FProxy := P;
  FNames := nil;
  FArgsList := nil;
end;

function TXmlRpcMultiCall.Method(const AName: string): TXmlRpcMultiCallMethod;
begin
  Result := TXmlRpcMultiCallMethod.Create(Self, AName);
end;

constructor TXmlRpcMultiCallMethod.Create(M: TXmlRpcMultiCall;
  const AName: string);
begin
  inherited Create;
  FMultiCall := M;
  FName := AName;
end;

function TXmlRpcMultiCallMethod.Method(const AName: string): TXmlRpcMultiCallMethod;
begin
  Result := TXmlRpcMultiCallMethod.Create(FMultiCall,
    FName + '.' + AName);
end;

function TXmlRpcMultiCallMethod.Call(
  const Args: TXmlRpcValueArray): TXmlRpcValueArray;
begin
  FMultiCall.AddRecordedCall(FName, Args);
  Result := nil;
end;

procedure TXmlRpcMultiCall.AddRecordedCall(const Name: string;
  const Args: TXmlRpcValueArray);
begin
  SetLength(FNames, System.Length(FNames) + 1);
  SetLength(FArgsList, System.Length(FArgsList) + 1);
  FNames[High(FNames)] := Name;
  FArgsList[High(FArgsList)] := System.Copy(Args);
end;

function TXmlRpcMultiCall.Execute: TXmlRpcValueArray;
var
  Calls, One: TXmlRpcValue;
  Params: TXmlRpcValueArray;
  I: Integer;
begin
  Calls := XrMkList;
  for I := 0 to High(FNames) do
  begin
    One := XrMkStruct;
    XrStructSet(One, 'methodName', XrMkStr(FNames[I]));
    XrStructSet(One, 'params',
      XrListFromArray(FArgsList[I]));
    XrListAppend(Calls, One);
  end;
  SetLength(Params, 1);
  Params[0] := Calls;
  Result := FProxy.CallMethod('system.multicall', Params);
  { CPython __request unwraps a single response value;
    multicall results are that value (a list) }
  if (System.Length(Result) = 1) and
    (Result[0].Kind = xrList) then
    Result := System.Copy(Result[0].Items);
end;

function XrListFromArray(const A: TXmlRpcValueArray): TXmlRpcValue;
var
  I: Integer;
begin
  Result := XrMkList;
  for I := 0 to High(A) do
    XrListAppend(Result, A[I]);
end;

function XmlRpcMultiCallItem(const Results: TXmlRpcValueArray;
  I: Integer): TXmlRpcValue;
var
  Item, CodeV, StrV: TXmlRpcValue;
  CodeStr: string;
begin
  Item := Results[I];
  if Item.Kind = xrStruct then
  begin
    XrStructGet(Item, 'faultCode', CodeV);
    XrStructGet(Item, 'faultString', StrV);
    if CodeV.Kind = xrInt then
      CodeStr := CodeV.IntValue
    else if CodeV.Kind = xrStr then
      CodeStr := CodeV.StrValue
    else
      CodeStr := '';
    raise EXmlRpcFault.Create(CodeStr, StrV.StrValue,
      CodeV.Kind = xrInt);
  end;
  if Item.Kind = xrList then
  begin
    if System.Length(Item.Items) < 1 then
      raise EXmlRpcIndexError.Create(
        'list index out of range');
    Exit(Item.Items[0]);
  end;
  raise EXmlRpcValueError.Create(
    'unexpected type in multicall result');
end;

end.
