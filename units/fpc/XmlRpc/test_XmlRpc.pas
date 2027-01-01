program test_XmlRpc;

{ Console test runner for XmlRpc and XmlEvents. The steps in
  xmlrpc_goldens.inc are performed as src/xmlrpc_goldens.py did in real
  CPython 3.12; those of a client talk to the scripted server of ServerKit.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$interfaces corba}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyTypes, PyErrors, StringX,
  Csv, Ssl, TestKit, ServerKit, XmlEvents, XmlRpc, XmlRpcValues;

{$I xmlrpc_goldens.inc}

function Answer(const R: TXmlRpcValueArray; const Method: string;
  HasMethod: Boolean): string;
var
  V: TXmlRpcValue;
begin
  V := XrMkList(R);
  Result := XrRepr(V) + ' ';
  if HasMethod then
    Result := Result + PythonReprStr(Method)
  else
    Result := Result + 'None';
end;

{ ---- the objects of the steps ---- }

type
  TBig = Int64;

  {$M+}
  TPoint = class
  private
    FX: Integer;
    FName: string;
    FNext: TPoint;
    FBig: TBig;
    function GetY: Double;
    function GetOk: Boolean;
    function GetWhen: TDateTime;
  public
    constructor Create(AX: Integer; const AName: string; ANext: TPoint);
  published
    property x: Integer read FX;
    property y: Double read GetY;
    property name: string read FName;
    property ok: Boolean read GetOk;
    property big: TBig read FBig write FBig;
    property when: TDateTime read GetWhen;
    property next: TPoint read FNext write FNext;
  end;
  TEmpty = class
  end;
  {$M-}

  { an object with any attributes }
  TBag = class(TObject, IXmlRpcAttributes)
  public
    Attributes: TXmlRpcValue;
    function GetAttributes: TXmlRpcValue;
  end;

  { an object that writes itself }
  TOwn = class(TObject, IXmlRpcWrapper)
  public
    procedure Encode(Put: TXmlRpcWrite);
  end;

  { more types in the dispatch tables }
  TMoreMarshaller = class(TXmlRpcMarshaller)
  protected
    procedure DumpInt(const V: TXmlRpcValue); override;
    procedure DumpDecimal(const V: TXmlRpcValue); override;
  end;
  TMoreUnmarshaller = class(TXmlRpcUnmarshaller)
  protected
    function Dispatches(const Tag: string): Boolean; override;
    procedure HandleEnd(const Tag, Text: string); override;
  end;

constructor TPoint.Create(AX: Integer; const AName: string; ANext: TPoint);
begin
  inherited Create;
  FX := AX;
  FName := AName;
  FNext := ANext;
  FBig := TBig(AX) shl 40;
end;

function TPoint.GetY: Double;
begin
  Result := FX / 4;
end;

function TPoint.GetOk: Boolean;
begin
  Result := FX > 0;
end;

function TPoint.GetWhen: TDateTime;
begin
  Result := EncodeDate(2001, 2, 3) + EncodeTime(4, 5, 6, 0);
end;

function TBag.GetAttributes: TXmlRpcValue;
begin
  Result := Attributes;
end;

procedure TOwn.Encode(Put: TXmlRpcWrite);
begin
  Put('<value><own/></value>'#10);
end;

procedure TMoreMarshaller.DumpInt(const V: TXmlRpcValue);
begin
  Write('<value><i8>' + V.IntValue + '</i8></value>'#10);
end;

procedure TMoreMarshaller.DumpDecimal(const V: TXmlRpcValue);
begin
  Write('<value><bigdecimal>' + V.DecimalValue + '</bigdecimal></value>'#10);
end;

function TMoreUnmarshaller.Dispatches(const Tag: string): Boolean;
begin
  Result := (Tag = 'upper') or inherited Dispatches(Tag);
end;

procedure TMoreUnmarshaller.HandleEnd(const Tag, Text: string);
begin
  if Tag = 'upper' then
  begin
    Append(XmlRpc.XrMkStr(UpperCase(Text)));
    InValue := False;
  end
  else
    inherited HandleEnd(Tag, Text);
end;

function ObjectText(const A: TStringArray): string;
var
  First, Second: TObject;
  V, Loaded: TXmlRpcValue;
begin
  First := nil;
  Second := nil;
  case A[0] of
    'point', 'cycle':
      begin
        if A[0] = 'point' then
        begin
          Second := TPoint.Create(-3, '', nil);
          First := TPoint.Create(5, '<a>', TPoint(Second));
          TPoint(First).big := 7;
          TPoint(Second).big := 7;
        end
        else
        begin
          First := TPoint.Create(0, 'a', nil);
          Second := TPoint.Create(0, 'b', TPoint(First));
          TPoint(First).next := TPoint(Second);
        end;
      end;
    'big': First := TPoint.Create(5, 'a', nil);
    'empty': First := TEmpty.Create;
    'own': First := TOwn.Create;
    'bag':
      begin
        First := TBag.Create;
        TBag(First).Attributes := XmlRpcValues.XrValue(A[1]);
      end;
  end;
  try
    V := XmlRpc.XrMkObject(First);
    V := XmlRpc.XrMkList([V, V]);
    Result := XmlRpc.XmlRpcDumps([V], '', False, '', True);
    Loaded := XmlRpc.XrMkTuple(XmlRpc.XmlRpcLoads(StringReplace(Result,
      'own', 'nil', [rfReplaceAll])));
    Result := Result + XmlRpc.XrRepr(Loaded);
  finally
    First.Free;
    Second.Free;
  end;
end;

{ the last item of the value becomes the value itself }
function CycleText(const Kind, Spec: string): string;
var
  V, Other, Inner, Item: TXmlRpcValue;
begin
  V := XmlRpcValues.XrValue(Spec);
  Other := XmlRpcValues.XrValue(Spec);
  if Kind = 'dict' then
    V.StructValues[High(V.StructValues)] := V
  else if Kind = 'list' then
    V.Items[High(V.Items)] := V
  else
  begin
    Inner := XmlRpc.XrMkStruct(['v'], [V]);
    Item := XmlRpc.XrMkInt(1);
    V.Items[High(V.Items)] := XmlRpc.XrMkTuple([Item, Inner]);
  end;
  try
    ServerKit.KitPrint(XmlRpc.XrRepr(V));
    ServerKit.KitPrint(ServerKit.KitBool(XmlRpc.XrEqual(V, V)) + ' ' +
      ServerKit.KitBool(XmlRpc.XrEqual(V, Other)));
    Result := XmlRpc.XmlRpcDumps([V]);
  finally
    { so that it can be freed }
    if Kind = 'dict' then
      V.StructValues[High(V.StructValues)] := XmlRpc.XrMkNone
    else
      V.Items[High(V.Items)] := XmlRpc.XrMkNone;
  end;
end;

{ ---- the events of the XML parser ---- }

type
  TEvents = class
  public
    Kinds: string;
    Texts: TStringArray;
    procedure Add(Kind: Char; const Text: string);
    procedure Start(const Text: string);
    procedure Stop(const Text: string);
    procedure Data(const Text: string);
  end;

procedure TEvents.Add(Kind: Char; const Text: string);
var
  N: Integer;
begin
  N := Length(Kinds);
  if (Kind = 'D') and (N > 0) and (Kinds[N] = 'D') then
  begin
    Texts[N - 1] := Texts[N - 1] + Text;
    Exit;
  end;
  Kinds := Kinds + Kind;
  SetLength(Texts, N + 1);
  Texts[N] := Text;
end;

procedure TEvents.Start(const Text: string);
begin
  Add('S', Text);
end;

procedure TEvents.Stop(const Text: string);
begin
  Add('E', Text);
end;

procedure TEvents.Data(const Text: string);
begin
  Add('D', Text);
end;

function EventsOf(const Cut, Doc: string): string;
var
  Events: TEvents;
  Parser: TXmlEventParser;
  I, Size: Integer;
begin
  Events := TEvents.Create;
  Parser := TXmlEventParser.Create(Cut = 't');
  try
    Parser.OnStart := @Events.Start;
    Parser.OnEnd := @Events.Stop;
    Parser.OnData := @Events.Data;
    Size := StrToIntDef(Cut, 0);
    if Size = 0 then
      Size := Length(Doc) + 1;
    try
      I := 1;
      while I <= Length(Doc) do
      begin
        Parser.Feed(Copy(Doc, I, Size));
        Inc(I, Size);
      end;
      Parser.Close;
    except
      on E: EExpatError do
        Events.Add('!', Format('%s (%d, %d, %d)', [E.Message, E.Code, E.Line,
          E.Offset]));
    end;
    Result := '';
    for I := 0 to High(Events.Texts) do
    begin
      if I > 0 then
        Result := Result + ' ';
      Result := Result + Events.Kinds[I + 1] +
        PythonReprStr(Events.Texts[I]);
    end;
  finally
    Parser.Free;
    Events.Free;
  end;
end;

{ ---- values ---- }

function EqualTable(const V: TXmlRpcValueArray): string;
var
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(V) do
  begin
    if I > 0 then
      Result := Result + #10;
    for J := 0 to High(V) do
      Result := Result + Chr(Ord('0') + Ord(XrEqual(V[I], V[J])));
  end;
end;

function OrderText(const A, B: TXmlRpcValue): string;
const
  Ops: array[0..3] of string = ('<', '<=', '>', '>=');
var
  I, C: Integer;
  Yes: Boolean;
begin
  Result := '';
  for I := 0 to High(Ops) do
  begin
    if I > 0 then
      Result := Result + #10;
    try
      C := XrDateTimeCompare(A, B, Ops[I]);
      case I of
        0: Yes := C < 0;
        1: Yes := C <= 0;
        2: Yes := C > 0;
      else
        Yes := C >= 0;
      end;
      Result := Result + KitBool(Yes);
    except
      on E: EPyTypeError do
        Result := Result + E.Message;
    end;
  end;
end;

function TupleText(const V: TXmlRpcValue): string;
var
  D: TXmlRpcValue;
begin
  D := XrDateTimeTuple(V);
  Result := Format('(%d, %d, %d, %d, %d, %d)', [D.DTYear, D.DTMonth,
    D.DTDay, D.DTHour, D.DTMinute, D.DTSecond]);
end;

function FaultText(const A: TStringArray): string;
var
  F: EXmlRpcFault;
begin
  F := EXmlRpcFault.Create(XrValue(A[0]), XrValue(A[1]));
  try
    Result := XmlRpcDumps(F, KitArg(A, 2), KitArg(A, 3),
      KitArg(A, 4) = '1');
  finally
    F.Free;
  end;
end;

function LoadsText(const Opts, Doc: string): string;
var
  R: TXmlRpcValueArray;
  Method: string;
  HasMethod: Boolean;
begin
  if Pos('y', Opts) > 0 then
    R := XmlRpcLoadsBytes(Doc, Method, HasMethod, Pos('d', Opts) > 0,
      Pos('b', Opts) > 0)
  else
    R := XmlRpcLoads(Doc, Method, HasMethod, Pos('d', Opts) > 0,
      Pos('b', Opts) > 0);
  Result := Answer(R, Method, HasMethod);
end;

function AgainText(const Opts, Spec, Encoding: string): string;
var
  S: string;
begin
  S := XmlRpcDumps(XrValues(Spec), 'm', False, Encoding, True);
  if Encoding = '' then
    Result := LoadsText(Opts, S)
  else
    Result := LoadsText(Opts + 'y', XmlRpcEncode(S, Encoding));
end;

function UnmarshalText(const A: TStringArray): string;
var
  U: TXmlRpcUnmarshaller;
  I: Integer;
  R: TXmlRpcValueArray;
begin
  U := TXmlRpcUnmarshaller.Create(Pos('d', ServerKit.KitArg(A, 0)) > 0,
    Pos('b', ServerKit.KitArg(A, 0)) > 0);
  try
    for I := 1 to High(A) do
      case A[I][1] of
        '<': U.Start(Copy(A[I], 2, MaxInt));
        '>': U.EndTag(Copy(A[I], 2, MaxInt));
      else
        U.Data(A[I]);
      end;
    R := U.Close;
    Result := Answer(R, U.MethodName, U.HasMethodName);
  finally
    U.Free;
  end;
end;

function ZipText(const A: TStringArray): string;
var
  Data, Z, Back: string;
  I: Integer;
begin
  Data := '';
  SetLength(Data, StrToInt(A[0]) * Length(A[1]));
  for I := 1 to Length(Data) do
    Data[I] := A[1][(I - 1) mod Length(A[1]) + 1];
  Z := XmlRpcGzipEncode(Data);
  if Length(A) > 2 then
    Back := XmlRpcGzipDecode(Z, StrToInt(A[2]))
  else
    Back := XmlRpcGzipDecode(Z);
  Result := PythonReprBytes(Copy(Z, 1, 4) + Copy(Z, 9, 2)) + ' ' +
    KitBool(Back = Data);
end;

{ dumps and loads with the classes of this test }
function ExtendedText(const Spec: string): string;
begin
  XmlRpcMarshallerClass := TMoreMarshaller;
  XmlRpcUnmarshallerClass := TMoreUnmarshaller;
  try
    Result := XmlRpc.XmlRpcDumps(XmlRpcValues.XrValues(Spec));
    ServerKit.KitPrint(Result);
    Result := LoadsText('', StringReplace(Result, 'string>', 'upper>',
      [rfReplaceAll]));
  finally
    XmlRpcMarshallerClass := TXmlRpcMarshaller;
    XmlRpcUnmarshallerClass := TXmlRpcUnmarshaller;
  end;
end;

{ ---- a client ---- }

type
  TPrinter = class
    procedure Print(const Line: string);
  end;

var
  Proxy: TXmlRpcServerProxy;
  Transport: TXmlRpcTransport;
  Context: TSSLContext;
  Results: TXmlRpcMultiCallResult;
  Printer: TPrinter;

function WithoutPort(const S: string): string;
begin
  Result := S;
  if KitPort > 0 then
    Result := StringReplace(S, ':' + IntToStr(KitPort), ':<port>',
      [rfReplaceAll]);
end;

procedure TPrinter.Print(const Line: string);
begin
  KitPrint(WithoutPort(Line));
end;

procedure DropClient;
begin
  FreeAndNil(Proxy);
  FreeAndNil(Transport);
  FreeAndNil(Context);
end;

function MakeProxy(const A: TStringArray): string;
var
  Opts, Digits, Text, Item: string;
  Headers: TXmlRpcHeaders;
  C: Char;
  I: Integer;
begin
  DropClient;
  Opts := KitArg(A, 1);
  Headers := nil;
  Text := KitArg(A, 3);
  while Text <> '' do
  begin
    I := Pos(',', Text + ',');
    Item := Copy(Text, 1, I - 1);
    Delete(Text, 1, I);
    I := Pos('=', Item);
    SetLength(Headers, Length(Headers) + 1);
    Headers[High(Headers)] := XrHeader(Copy(Item, 1, I - 1),
      Copy(Item, I + 1, MaxInt));
  end;
  if Pos('s', Opts) > 0 then
    Context := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  if Pos('t', Opts) > 0 then
  begin
    Transport := TXmlRpcTransport.Create(Pos('d', Opts) > 0,
      Pos('b', Opts) > 0, Headers);
    Transport.UserAgent := 'own/1';
    Transport.AcceptGzipEncoding := Pos('z', Opts) = 0;
    Digits := '';
    for C in Opts do
      if C in ['0'..'9'] then
        Digits := Digits + C;
    if Digits <> '' then
      Transport.EncodeThreshold := StrToInt(Digits);
  end;
  Proxy := TXmlRpcServerProxy.Create(StringReplace(KitArg(A, 0), '%P',
    IntToStr(KitPort), []), Transport, KitArg(A, 2), Pos('v', Opts) > 0,
    Pos('n', Opts) > 0, Pos('d', Opts) > 0, Pos('b', Opts) > 0, Headers,
    Context);
  Proxy.Transport.OnVerbose := @Printer.Print;
  Result := WithoutPort(Proxy.Repr);
end;

function CallText(const Name, Spec: string): string;
var
  M: TXmlRpcMethod;
  Rest: string;
  I: Integer;
begin
  I := Pos('.', Name + '.');
  M := Proxy[Copy(Name, 1, I - 1)];
  Rest := Copy(Name, I + 1, MaxInt);
  while Rest <> '' do
  begin
    I := Pos('.', Rest + '.');
    M := M[Copy(Rest, 1, I - 1)];
    Delete(Rest, 1, I);
  end;
  Result := XrRepr(M.Call(XrValues(Spec)));
end;

procedure MultiCall(const A: TStringArray);
var
  Multi: TXmlRpcMultiCall;
  I: Integer;
begin
  Multi := TXmlRpcMultiCall.Create(Proxy);
  try
    I := 0;
    while I < High(A) do
    begin
      Multi.Add(A[I], XrValues(A[I + 1]));
      Inc(I, 2);
    end;
    Results := Multi.Execute;
  finally
    Multi.Free;
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Text: string;
  V: TXmlRpcValue;
begin
  Result := 'None';
  Text := KitArg(A, 0);
  case Verb of
    '': DropClient;
    'events': Result := EventsOf(Text, KitArg(A, 1));
    'value':
      begin
        V := XrValue(Text);
        KitPrint(XrRepr(V));
        KitPrint(XrToStr(V));
        KitPrint(XrTypeName(V));
        Result := KitBool(V.AsBool);
      end;
    'int': Result := XrIntStr(Text).IntValue;
    'equal': Result := EqualTable(XrValues(Text));
    'order': Result := OrderText(XrValue(Text), XrValue(A[1]));
    'tuple': Result := TupleText(XrValue(Text));
    'seconds': Result := Copy(XrMkDateTime(PyFloatFromStr(Text))
      .DateTimeValue, 15, MaxInt);
    'datetime': Result := XmlRpc.XrMkDateTime(XmlRpcValues.XrValue(Text))
      .DateTimeValue;
    'object': Result := ObjectText(A);
    'cycle': Result := CycleText(Text, A[1]);
    'extended': Result := ExtendedText(Text);
    'escape': Result := XmlRpcEscape(Text);
    'dumps': Result := XmlRpcDumps(XrValues(Text), KitArg(A, 1),
      KitArg(A, 2) = '1', KitArg(A, 3), KitArg(A, 4) = '1');
    'fault': Result := FaultText(A);
    'loads': Result := LoadsText(Text, KitArg(A, 1));
    'param': Result := LoadsText(Text, '<params><param>' + KitArg(A, 1) +
      '</param></params>');
    'again': Result := AgainText(Text, A[1], KitArg(A, 2));
    'unmarshal': Result := UnmarshalText(A);
    'gunzip': Result := PythonReprBytes(XmlRpcGzipDecode(Text,
      StrToInt(KitArg(A, 1, IntToStr(XmlRpcMaxDecode)))));
    'zip': Result := ZipText(A);
    'encode': Result := PythonReprBytes(XmlRpcEncode(A[1], Text));
    'proxy': Result := MakeProxy(A);
    'call': Result := CallText(Text, KitArg(A, 1, '[]'));
    'closeproxy': Proxy.Close;
    'multi': MultiCall(A);
    'result': Result := XrRepr(Results[StrToInt(Text)]);
  else
    Result := 'unknown verb';
  end;
end;

function HeadersText(const Headers: TXmlRpcHeaders): string;
var
  I, J: Integer;
  H: TXmlRpcHeaders;
  T: TXmlRpcHeader;
begin
  H := Copy(Headers);
  for I := 0 to High(H) do
    for J := I + 1 to High(H) do
      if CompareStr(H[J].Name, H[I].Name) < 0 then
      begin
        T := H[I];
        H[I] := H[J];
        H[J] := T;
      end;
  Result := '[';
  for I := 0 to High(H) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(H[I].Name) + ', ' +
      PythonReprStr(H[I].Value) + ')';
  end;
  Result := Result + ']';
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if not (E is EPyError) then
    Exit;
  Result := EPyError(E).PyName;
  if E is EPyConnectionRefusedError then
    Exit;
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt) + ': ' +
    WithoutPort(E.Message);
  if E is EXmlRpcProtocolError then
    Result := Result + ' ' + IntToStr(EXmlRpcProtocolError(E).ErrCode) +
      ' ' + HeadersText(EXmlRpcProtocolError(E).Headers);
  if E is EXmlRpcFault then
    Result := Result + ' ' + XrRepr(EXmlRpcFault(E).FaultCode) + ' ' +
      XrRepr(EXmlRpcFault(E).FaultString);
end;

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  Printer := TPrinter.Create;
  KitRun(STEPS, @Handle, @ErrorText);
  Printer.Free;
  Halt(TestFinish);
end.
