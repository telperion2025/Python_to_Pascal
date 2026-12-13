program test_XmlRpc;

{ Console test runner for XmlRpc. Expected values from
  real CPython 3.12 xmlrpc.client probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, PyTypes, StringX, Json, Pickle, XmlRpc;
var Total, Bad, CaseNo, I, NN: Integer;
var PArr: TXmlRpcValueArray;
var Vals: TXmlRpcValueArray;
var MName: string;
var HasMName: Boolean;
var Summ: string;
var PV0, PV1, PV2, PV3, PV4, PV5, PV6, PV7, PV8, PV9, PV10, PV11, PV12, PV13, PV14, PV15: TXmlRpcValue;
type
  TFakeTransport = class(TXmlRpcTransport)
  public
    Canned: string;
    LastHost, LastHandler, LastBodyHex: string;
    LastHeaders: TStringArray;
    function RequestRaw(const Host, Handler: string;
      const Body: TByteArray;
      const ExtraHeaders: TStringArray): TByteArray; override;
  end;
var Fake: TFakeTransport;
var Proxy: TXmlRpcServerProxy;
var MC: TXmlRpcMultiCall;
var MRes: TXmlRpcValueArray;
var Meth, Meth2: TXmlRpcMethod;
var MCM: TXmlRpcMultiCallMethod;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function FloatInfVal: Double;
var U: UInt64;
begin
  U := $7FF0000000000000;
  Move(U, Result, SizeOf(Result));
end;
function FloatNanVal: Double;
var U: UInt64;
begin
  U := $7FF8000000000000;
  Move(U, Result, SizeOf(Result));
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function TFakeTransport.RequestRaw(const Host, Handler: string;
  const Body: TByteArray;
  const ExtraHeaders: TStringArray): TByteArray;
begin
  LastHost := Host;
  LastHandler := Handler;
  LastBodyHex := HexOf(Body);
  LastHeaders := System.Copy(ExtraHeaders);
  Result := StrBytesOf(Canned);
end;
function ErrCat(E: Exception): string;
begin
  if E is EXmlRpcFault then Result := 'ERR Fault ' + EXmlRpcFault(E).ReprStr
  else if E is EXmlRpcResponseError then Result := 'ERR ResponseError ' + E.Message
  else if E is EXmlRpcAssertionError then Result := 'ERR AssertionError ' + E.Message
  else if E is EXmlRpcTypeError then Result := 'ERR TypeError ' + E.Message
  else if E is EXmlRpcValueError then Result := 'ERR ValueError ' + E.Message
  else if E is EXmlRpcOverflowError then Result := 'ERR OverflowError ' + E.Message
  else if E is EXmlRpcIndexError then Result := 'ERR IndexError ' + E.Message
  else if E is EXmlRpcOSError then Result := 'ERR OSError ' + E.Message
  else if E is EXmlRpcProtocolError then Result := 'ERR ' + EXmlRpcProtocolError(E).ReprStr
  else Result := 'ERR Other ' + E.ClassName + ' ' + E.Message;
end;
procedure Chk(const Got, Exp: string);
begin Inc(Total);
  if Got <> Exp then begin Inc(Bad); WriteLn('MISMATCH case=', CaseNo, #10, ' exp=[', Exp, ']', #10, ' got=[', Got, ']'); end;
end;
function SummVal(const V: TXmlRpcValue): string;
var J: Integer;
begin
  case V.Kind of
    xrNone: Result := 'None';
    xrBool: if V.BoolValue then Result := 'True' else Result := 'False';
    xrInt: Result := 'int:' + V.IntValue;
    xrFloat: Result := 'float:' + PythonFloatRepr(V.FloatValue);
    xrStr: Result := 'str:' + PythonReprStr(V.StrValue);
    xrBytes: Result := 'bytes:' + HexOf(V.BytesValue);
    xrBinary: Result := 'Binary:' + HexOf(V.BytesValue);
    xrDecimal: Result := 'Decimal(' + V.DecimalValue + ')';
    xrDateTime: Result := 'DateTime(' + V.DateTimeValue + ')';
    xrDateTimeObj: Result := 'datetime(' + XmlRpcDateTimeFormat(V) + ')';
    xrList:
      begin
        Result := 'list[';
        for J := 0 to High(V.Items) do
        begin
          if J > 0 then Result := Result + ',';
          Result := Result + SummVal(V.Items[J]);
        end;
        Result := Result + ']';
      end;
    xrStruct:
      begin
        Result := 'struct{';
        for J := 0 to High(V.StructKeys) do
          Result := Result + V.StructKeys[J] + '=' + SummVal(V.StructValues[J]) + ';';
        Result := Result + '}';
      end;
  else
    Result := '?';
  end;
end;

procedure Chunk0;
begin
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(42);
    SetLength(PArr, 1); PArr[0] := PV1;
    PV2 := XrMkStr('hello');
    SetLength(PArr, 2); PArr[1] := PV2;
    PV3 := XrMkFloat(3.5);
    SetLength(PArr, 3); PArr[2] := PV3;
    PV4 := XrMkBool(True);
    SetLength(PArr, 4); PArr[3] := PV4;
    PV5 := XrMkBool(False);
    SetLength(PArr, 5); PArr[4] := PV5;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'test.method', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e746573742e6d6574686f643c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34323c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c737472696e673e68656c6c6f3c2f737472696e673e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e332e353c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c626f6f6c65616e3e313c2f626f6f6c65616e3e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c626f6f6c65616e3e303c2f626f6f6c65616e3e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e746573742e6d6574686f643c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34323c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c737472696e673e68656c6c6f3c2f737472696e673e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e332e353c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c626f6f6c65616e3e313c2f626f6f6c65616e3e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c626f6f6c65616e3e303c2f626f6f6c65616e3e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkList;
    PV2 := XrMkInt(1);
    XrListAppend(PV1, PV2);
    PV3 := XrMkList;
    PV4 := XrMkInt(2);
    XrListAppend(PV3, PV4);
    PV5 := XrMkInt(3);
    XrListAppend(PV3, PV5);
    XrListAppend(PV1, PV3);
    PV6 := XrMkStruct;
    PV7 := XrMkStr('v');
    XrStructSet(PV6, 'k', PV7);
    XrListAppend(PV1, PV6);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e333c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6b3c2f6e616d653e0a3c76616c75653e3c737472696e673e763c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e333c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6b3c2f6e616d653e0a3c76616c75653e3c737472696e673e763c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(645);
    SetLength(PArr, 1); PArr[0] := PV1;
    PV2 := XrMkStruct;
    PV3 := XrMkStr('x&y>z');
    XrStructSet(PV2, 'a<b', PV3);
    PV4 := XrMkStr('a"b');
    XrStructSet(PV2, 'plain', PV4);
    SetLength(PArr, 2); PArr[1] := PV2;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e3634353c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e61266c743b623c2f6e616d653e0a3c76616c75653e3c737472696e673e7826616d703b792667743b7a3c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706c61696e3c2f6e616d653e0a3c76616c75653e3c737472696e673e6122623c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e3634353c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e61266c743b623c2f6e616d653e0a3c76616c75653e3c737472696e673e7826616d703b792667743b7a3c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706c61696e3c2f6e616d653e0a3c76616c75653e3c737472696e673e6122623c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkBytes(StrBytesOf('' + Chr(0) + '' + Chr(1) + '' + Chr(2) + '' + Chr(3) + '' + Chr(4) + '' + Chr(5) + '' + Chr(6) + '' + Chr(7) + '' + Chr(8) + '' + Chr(9) + '' + Chr(10) + '' + Chr(11) + '' + Chr(12) + '' + Chr(13) + '' + Chr(14) + '' + Chr(15) + '' + Chr(16) + '' + Chr(17) + '' + Chr(18) + '' + Chr(19) + '' + Chr(20) + '' + Chr(21) + '' + Chr(22) + '' + Chr(23) + '' + Chr(24) + '' + Chr(25) + '' + Chr(26) + '' + Chr(27) + '' + Chr(28) + '' + Chr(29) + '' + Chr(30) + '' + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + '' + Chr(128) + '' + Chr(129) + '' + Chr(130) + '' + Chr(131) + '' + Chr(132) + '' + Chr(133) + '' + Chr(134) + '' + Chr(135) + '' + Chr(136) + '' + Chr(137) + '' + Chr(138) + '' + Chr(139) + '' + Chr(140) + '' + Chr(141) + '' + Chr(142) + '' + Chr(143) + '' + Chr(144) + '' + Chr(145) + '' + Chr(146) + '' + Chr(147) + '' + Chr(148) + '' + Chr(149) + '' + Chr(150) + '' + Chr(151) + '' + Chr(152) + '' + Chr(153) + '' + Chr(154) + '' + Chr(155) + '' + Chr(156) + '' + Chr(157) + '' + Chr(158) + '' + Chr(159) + '' + Chr(160) + '' + Chr(161) + '' + Chr(162) + '' + Chr(163) + '' + Chr(164) + '' + Chr(165) + '' + Chr(166) + '' + Chr(167) + '' + Chr(168) + '' + Chr(169) + '' + Chr(170) + '' + Chr(171) + '' + Chr(172) + '' + Chr(173) + '' + Chr(174) + '' + Chr(175) + '' + Chr(176) + '' + Chr(177) + '' + Chr(178) + '' + Chr(179) + '' + Chr(180) + '' + Chr(181) + '' + Chr(182) + '' + Chr(183) + '' + Chr(184) + '' + Chr(185) + '' + Chr(186) + '' + Chr(187) + '' + Chr(188) + '' + Chr(189) + '' + Chr(190) + '' + Chr(191) + '' + Chr(192) + '' + Chr(193) + '' + Chr(194) + '' + Chr(195) + '' + Chr(196) + '' + Chr(197) + '' + Chr(198) + '' + Chr(199) + '' + Chr(200) + '' + Chr(201) + '' + Chr(202) + '' + Chr(203) + '' + Chr(204) + '' + Chr(205) + '' + Chr(206) + '' + Chr(207) + '' + Chr(208) + '' + Chr(209) + '' + Chr(210) + '' + Chr(211) + '' + Chr(212) + '' + Chr(213) + '' + Chr(214) + '' + Chr(215) + '' + Chr(216) + '' + Chr(217) + '' + Chr(218) + '' + Chr(219) + '' + Chr(220) + '' + Chr(221) + '' + Chr(222) + '' + Chr(223) + '' + Chr(224) + '' + Chr(225) + '' + Chr(226) + '' + Chr(227) + '' + Chr(228) + '' + Chr(229) + '' + Chr(230) + '' + Chr(231) + '' + Chr(232) + '' + Chr(233) + '' + Chr(234) + '' + Chr(235) + '' + Chr(236) + '' + Chr(237) + '' + Chr(238) + '' + Chr(239) + '' + Chr(240) + '' + Chr(241) + '' + Chr(242) + '' + Chr(243) + '' + Chr(244) + '' + Chr(245) + '' + Chr(246) + '' + Chr(247) + '' + Chr(248) + '' + Chr(249) + '' + Chr(250) + '' + Chr(251) + '' + Chr(252) + '' + Chr(253) + '' + Chr(254) + '' + Chr(255) + ''));
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a41414543417751464267634943516f4c4441304f4478415245684d554652595847426b6147787764486838674953496a4a43556d4a7967704b6973734c5334764d4445794d7a51314e6a63340a4f546f375044302b50304242516b4e4552555a4853456c4b5330784e546b395155564a54564656575631685a576c746358563566594746695932526c5a6d646f6157707262473175623342780a636e4e3064585a3365486c3665337839666e2b4167594b44684957476834694a696f754d6a5936506b4a47536b3553566c7065596d5a71626e4a32656e3643686f714f6b7061616e714b6d710a7136797472712b7773624b7a744c573274376935757275387662362f774d484377385446787366497963724c7a4d334f7a3944523074505531646258324e6e6132397a6433742f6734654c6a0a354f586d352b6a70367576733765377638504879382f5431397666342b6672372f50332b2f773d3d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a41414543417751464267634943516f4c4441304f4478415245684d554652595847426b6147787764486838674953496a4a43556d4a7967704b6973734c5334764d4445794d7a51314e6a63340a4f546f375044302b50304242516b4e4552555a4853456c4b5330784e546b395155564a54564656575631685a576c746358563566594746695932526c5a6d646f6157707262473175623342780a636e4e3064585a3365486c3665337839666e2b4167594b44684957476834694a696f754d6a5936506b4a47536b3553566c7065596d5a71626e4a32656e3643686f714f6b7061616e714b6d710a7136797472712b7773624b7a744c573274376935757275387662362f774d484377385446787366497963724c7a4d334f7a3944523074505531646258324e6e6132397a6433742f6734654c6a0a354f586d352b6a70367576733765377638504879382f5431397666342b6672372f50332b2f773d3d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkFloat(0.1);
    SetLength(PArr, 1); PArr[0] := PV1;
    PV2 := XrMkFloat(1E+20);
    SetLength(PArr, 2); PArr[1] := PV2;
    PV3 := XrMkFloat(-0.0);
    SetLength(PArr, 3); PArr[2] := PV3;
    PV4 := XrMkFloat(3.141592653589793);
    SetLength(PArr, 4); PArr[3] := PV4;
    PV5 := XrMkFloat(FloatInfVal);
    SetLength(PArr, 5); PArr[4] := PV5;
    PV6 := XrMkFloat(FloatNanVal);
    SetLength(PArr, 6); PArr[5] := PV6;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e302e313c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e31652b32303c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e2d302e303c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e332e3134313539323635333538393739333c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e696e663c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e6e616e3c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e302e313c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e31652b32303c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e2d302e303c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e332e3134313539323635333538393739333c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e696e663c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c646f75626c653e6e616e3c2f646f75626c653e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkNone;
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'ERR TypeError cannot marshal None unless allow_none is enabled');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR TypeError cannot marshal None unless allow_none is enabled'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkNone;
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', True))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6e696c2f3e3c2f76616c75653e3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6e696c2f3e3c2f76616c75653e3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(2147483647);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e323134373438333634373c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e323134373438333634373c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(2147483648);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'ERR OverflowError int exceeds XML-RPC limits');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR OverflowError int exceeds XML-RPC limits'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(-2147483648);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e2d323134373438333634383c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e2d323134373438333634383c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(-2147483649);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'ERR OverflowError int exceeds XML-RPC limits');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR OverflowError int exceeds XML-RPC limits'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkList;
    PV2 := XrMkInt(42);
    XrListAppend(PV1, PV2);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, '', True, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e34323c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e34323c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, '', True, '', False))), 'ERR AssertionError response tuple must be a singleton');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR AssertionError response tuple must be a singleton'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
end;

procedure Chunk1;
begin
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrDateTimeStr('20240102T03:04:05');
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkDateTimeObj(2024, 1, 2, 3, 4, 5);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkBinary(StrBytesOf('' + Chr(0) + '' + Chr(255) + 'binary data'));
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a4150396961573568636e6b675a47463059513d3d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a4150396961573568636e6b675a47463059513d3d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkInt(1);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, 'iso-8859-1', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e302720656e636f64696e673d2769736f2d383835392d31273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e302720656e636f64696e673d2769736f2d383835392d31273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkStruct;
    PV2 := XrMkInt(-32601);
    XrStructSet(PV1, 'faultCode', PV2);
    PV3 := XrMkStr('method not found');
    XrStructSet(PV1, 'faultString', PV3);
    SetLength(PArr, 1); PArr[0] := PV1;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, '', True, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6661756c74436f64653c2f6e616d653e0a3c76616c75653e3c696e743e2d33323630313c2f696e743e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e6661756c74537472696e673c2f6e616d653e0a3c76616c75653e3c737472696e673e6d6574686f64206e6f7420666f756e643c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6661756c74436f64653c2f6e616d653e0a3c76616c75653e3c696e743e2d33323630313c2f696e743e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e6661756c74537472696e673c2f6e616d653e0a3c76616c75653e3c737472696e673e6d6574686f64206e6f7420666f756e643c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  PArr := nil;
  try begin
    PV1 := XrMkList;
    SetLength(PArr, 1); PArr[0] := PV1;
    PV2 := XrMkStruct;
    SetLength(PArr, 2); PArr[1] := PV2;
    PV3 := XrMkStr('');
    SetLength(PArr, 3); PArr[2] := PV3;
    PV4 := XrMkBytes(StrBytesOf(''));
    SetLength(PArr, 4); PArr[3] := PV4;
    Chk('OK:' + HexOf(StrBytesOf(XmlRpcDumps(PArr, 'm', False, '', False))), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c737472696e673e3c2f737472696e673e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK:3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6d3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c737472696e673e3c2f737472696e673e3c2f76616c75653e0a3c2f706172616d3e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><int>42</int></value></param><param><value><string>hi</string></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=int:42|str:''hi'' redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=int:42|str:''hi'' redump=-'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><fault><value><struct><member><name>faultCode</name><value><int>-32601</int></value></member><member><name>faultString</name><value><string>method not found</string></value></member></struct></value></fault></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR Fault <Fault -32601: ''method not found''>');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR Fault <Fault -32601: ''method not found''>'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodCall><methodName>examples.getStateName</methodName><params><param><value><int>41</int></value></param></params></methodCall>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=''examples.getStateName'' vals=int:41 redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=''examples.getStateName'' vals=int:41 redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value>implicit string</value></param><param><value><array><data><value><int>1</int></value><value><boolean>1</boolean></value></data></array></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=str:''implicit string''|list[int:1,True] redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=str:''implicit string''|list[int:1,True] redump=-'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><i8>1234567890123</i8></value></param><param><value><double>2.5</double></value></param><param><value><base64>aGVsbG8=</base64></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=int:1234567890123|float:2.5|Binary:68656c6c6f redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=int:1234567890123|float:2.5|Binary:68656c6c6f redump=-'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><base64>aGVsbG8=</base64></value></param></params></methodResponse>', MName, HasMName, False, True);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=bytes:68656c6c6f redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a614756736247383d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=bytes:68656c6c6f redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6261736536343e0a614756736247383d0a3c2f6261736536343e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
end;

procedure Chunk2;
begin
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><dateTime.iso8601>20240102T03:04:05</dateTime.iso8601></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=DateTime(20240102T03:04:05) redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=DateTime(20240102T03:04:05) redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><dateTime.iso8601>20240102T03:04:05</dateTime.iso8601></value></param></params></methodResponse>', MName, HasMName, True, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=datetime(20240102T03:04:05) redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=datetime(20240102T03:04:05) redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c6461746554696d652e69736f383630313e32303234303130325430333a30343a30353c2f6461746554696d652e69736f383630313e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><boolean>2</boolean></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR TypeError bad boolean value');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR TypeError bad boolean value'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><bogus>x</bogus></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR ResponseError ResponseError("unknown tag ''bogus''")');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR ResponseError ResponseError("unknown tag ''bogus''")'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR ResponseError ResponseError()');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR ResponseError ResponseError()'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><struct><member><name>k</name></member></struct></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR IndexError list index out of range');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR IndexError list index out of range'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><int>abc</int></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR ValueError invalid literal for int() with base 10: ''abc''');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR ValueError invalid literal for int() with base 10: ''abc'''); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><double>inf</double></value></param><param><value><double>nan</double></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=float:inf|float:nan redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=float:inf|float:nan redump=-'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><bigdecimal>1.2300</bigdecimal></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'ERR TypeError cannot marshal <class ''decimal.Decimal''> objects');
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR TypeError cannot marshal <class ''decimal.Decimal''> objects'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><string>a &amp; &lt;b&gt; &#65;</string></value></param><param><value><string><![CDATA[x<y&z]]></string></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=str:''a & <b> A''|str:''x<y&z'' redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=str:''a & <b> A''|str:''x<y&z'' redump=-'); end;
end;

procedure Chunk3;
begin
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><nil/></value></param><param><value/></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=None|str:'''' redump=-');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=None|str:'''' redump=-'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><struct><member><name>nested</name><value><array><data><value><struct><member><name>x</name><value><int>1</int></value></member></struct></value></data></array></value></member></struct></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=struct{nested=list[struct{x=int:1;}];} redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6e65737465643c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e783c2f6e616d653e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=struct{nested=list[struct{x=int:1;}];} redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6e65737465643c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e783c2f6e616d653e0a3c76616c75653e3c696e743e313c2f696e743e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  try begin
    Vals := XmlRpcLoads('<methodResponse><params><param><value><int>  +1_000  </int></value></param></params></methodResponse>', MName, HasMName, False, False);
    if HasMName then Summ := 'OK method=' + PythonReprStr(MName) + ' vals=' else Summ := 'OK method=None vals=';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then Summ := Summ + '|';
      Summ := Summ + SummVal(Vals[I]);
    end;
    if System.Length(Vals) = 1 then
      Summ := Summ + ' redump=' + HexOf(StrBytesOf(XmlRpcDumps(Vals, '', True, '', False)))
    else Summ := Summ + ' redump=-';
    Chk(Summ, 'OK method=None vals=int:1000 redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e313030303c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a');
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK method=None vals=int:1000 redump=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f64526573706f6e73653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e313030303c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f64526573706f6e73653e0a'); end;
  Inc(CaseNo);
  try begin
    Fake := TFakeTransport.Create;
    Fake.Canned := '<methodResponse><params><param><value><string>South Carolina</string></value></param></params></methodResponse>';
    Proxy := TXmlRpcServerProxy.Create('http://example.com:8000/RPC2', Fake);
    Meth := Proxy.Method('examples');
    Meth2 := Meth.Method('getStateName'); Meth.Free; Meth := Meth2;
    PArr := nil;
    PV1 := XrMkInt(41);
    SetLength(PArr, 1); PArr[0] := PV1;
    Vals := Meth.Call(PArr);
    Meth.Free;
    Chk('OK result=' + SummVal(Vals[0]) + ' host=' + Fake.LastHost + ' handler=' + Fake.LastHandler + ' body=' + Fake.LastBodyHex, 'OK result=str:''South Carolina'' host=example.com:8000 handler=/RPC2 body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6578616d706c65732e67657453746174654e616d653c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
    Proxy.Free; Fake.Free;
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK result=str:''South Carolina'' host=example.com:8000 handler=/RPC2 body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e6578616d706c65732e67657453746174654e616d653c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c696e743e34313c2f696e743e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  try begin
    Fake := TFakeTransport.Create;
    Fake.Canned := '<methodResponse><fault><value><struct><member><name>faultCode</name><value><int>-32601</int></value></member><member><name>faultString</name><value><string>method not found</string></value></member></struct></value></fault></methodResponse>';
    Proxy := TXmlRpcServerProxy.Create('http://example.com:8000/RPC2', Fake);
    Meth := Proxy.Method('nope');
    PArr := nil;
    Vals := Meth.Call(PArr);
    Meth.Free;
    Chk('OK result=' + SummVal(Vals[0]) + ' host=' + Fake.LastHost + ' handler=' + Fake.LastHandler + ' body=' + Fake.LastBodyHex, 'ERR Fault <Fault -32601: ''method not found''>');
    Proxy.Free; Fake.Free;
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR Fault <Fault -32601: ''method not found''>'); end;
  Inc(CaseNo);
  try begin
    Fake := TFakeTransport.Create;
    Fake.Canned := '<methodResponse><params><param><value><int>7</int></value></param></params></methodResponse>';
    Proxy := TXmlRpcServerProxy.Create('http://example.com', Fake);
    Meth := Proxy.Method('ping');
    PArr := nil;
    Vals := Meth.Call(PArr);
    Meth.Free;
    Chk('OK result=' + SummVal(Vals[0]) + ' host=' + Fake.LastHost + ' handler=' + Fake.LastHandler + ' body=' + Fake.LastBodyHex, 'OK result=int:7 host=example.com handler=/RPC2 body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e70696e673c2f6d6574686f644e616d653e0a3c706172616d733e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
    Proxy.Free; Fake.Free;
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK result=int:7 host=example.com handler=/RPC2 body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e70696e673c2f6d6574686f644e616d653e0a3c706172616d733e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
  Inc(CaseNo);
  try begin
    Proxy := TXmlRpcServerProxy.Create('ftp://example.com/RPC2', nil);
    Chk('OK no-error', 'ERR OSError unsupported XML-RPC protocol');
    Proxy.Free;
  end;
  except on E: Exception do Chk(ErrCat(E), 'ERR OSError unsupported XML-RPC protocol'); end;
  Inc(CaseNo);
  try begin
    Fake := TFakeTransport.Create;
    Fake.Canned := '<methodResponse><params><param><value><array><data><value><array><data><value><int>5</int></value></data></array></value><value><struct><member><name>faultCode</name><value><int>-32601</int></value></member><member><name>faultString</name><value><string>no such method</string></value></member></struct></value></data></array></value></param></params></methodResponse>';
    Proxy := TXmlRpcServerProxy.Create('http://example.com/RPC2', Fake);
    MC := TXmlRpcMultiCall.Create(Proxy);
    MCM := MC.Method('add');
    SetLength(PArr, 2); PArr[0] := XrMkInt(2); PArr[1] := XrMkInt(3);
    MCM.Call(PArr); MCM.Free;
    MCM := MC.Method('pow');
    PArr[0] := XrMkInt(2); PArr[1] := XrMkInt(9);
    MCM.Call(PArr); MCM.Free;
    MRes := MC.Execute;
    try
      Summ := 'OK r0=' + SummVal(XmlRpcMultiCallItem(MRes, 0)) + ' r1=';
      try
        Summ := Summ + 'OK:' + SummVal(XmlRpcMultiCallItem(MRes, 1));
      except on E: Exception do Summ := Summ + ErrCat(E);
      end;
      Summ := Summ + ' body=' + Fake.LastBodyHex;
    except on E: Exception do Summ := ErrCat(E);
    end;
    Chk(Summ, 'OK r0=int:5 r1=ERR Fault <Fault -32601: ''no such method''> body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e73797374656d2e6d756c746963616c6c3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6d6574686f644e616d653c2f6e616d653e0a3c76616c75653e3c737472696e673e6164643c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706172616d733c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e333c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6d6574686f644e616d653c2f6e616d653e0a3c76616c75653e3c737472696e673e706f773c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706172616d733c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e393c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a');
    MC.Free; Proxy.Free; Fake.Free;
  end;
  except on E: Exception do Chk(ErrCat(E), 'OK r0=int:5 r1=ERR Fault <Fault -32601: ''no such method''> body=3c3f786d6c2076657273696f6e3d27312e30273f3e0a3c6d6574686f6443616c6c3e0a3c6d6574686f644e616d653e73797374656d2e6d756c746963616c6c3c2f6d6574686f644e616d653e0a3c706172616d733e0a3c706172616d3e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6d6574686f644e616d653c2f6e616d653e0a3c76616c75653e3c737472696e673e6164643c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706172616d733c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e333c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c76616c75653e3c7374727563743e0a3c6d656d6265723e0a3c6e616d653e6d6574686f644e616d653c2f6e616d653e0a3c76616c75653e3c737472696e673e706f773c2f737472696e673e3c2f76616c75653e0a3c2f6d656d6265723e0a3c6d656d6265723e0a3c6e616d653e706172616d733c2f6e616d653e0a3c76616c75653e3c61727261793e3c646174613e0a3c76616c75653e3c696e743e323c2f696e743e3c2f76616c75653e0a3c76616c75653e3c696e743e393c2f696e743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f6d656d6265723e0a3c2f7374727563743e3c2f76616c75653e0a3c2f646174613e3c2f61727261793e3c2f76616c75653e0a3c2f706172616d3e0a3c2f706172616d733e0a3c2f6d6574686f6443616c6c3e0a'); end;
end;

begin
  Total := 0; Bad := 0; CaseNo := 0;
  Chunk0;
  Chunk1;
  Chunk2;
  Chunk3;
  WriteLn('passed: ', Total - Bad, ' failed: ', Bad);
  if Bad > 0 then Halt(1);
end.
