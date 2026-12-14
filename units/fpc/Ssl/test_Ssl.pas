program test_Ssl;

{ Console test runner for Ssl. Expected values from
  real CPython 3.12 ssl probed 2026-12-14 (context
  configuration semantics; no TLS handshake backend).
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, Classes, PyTypes, StringX, Ssl;
var Acc: string;
var PassCount, FailCount: Integer;
var Ctx: TSSLContext;
var Purp: TPurpose;
var PackedIp: TByteArray;
function U64Str(V: UInt64): string;
var Tmp: string;
begin
  if V = 0 then Exit('0');
  Tmp := '';
  while V > 0 do
  begin
    Tmp := Chr(48 + Integer(V mod 10)) + Tmp;
    V := V div 10;
  end;
  Result := Tmp;
end;
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;
function CtxLog(C: TSSLContext): string;
begin
  Result := Format('proto=%d verify=%d hostcheck=%s opts=%d min=%d max=%d vflags=%s hncc=%s',
    [C.Protocol, C.VerifyMode, BoolStr(C.CheckHostname), C.Options,
     C.MinimumVersion, C.MaximumVersion, U64Str(C.VerifyFlags),
     BoolStr(C.HostnameChecksCommonName)]);
end;
function ErrCat(E: Exception): string;
begin
  if E is ESSLCertificateError then
    Result := 'SSLCertVerificationError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLEOFError then
    Result := 'SSLEOFError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLZeroReturnError then
    Result := 'SSLZeroReturnError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLWantReadError then
    Result := 'SSLWantReadError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLWantWriteError then
    Result := 'SSLWantWriteError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLSyscallError then
    Result := 'SSLSyscallError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLError then
    Result := 'SSLError (' + PythonReprStr(E.Message) + ',)'
  else if E is ESSLValueError then Result := 'ValueError ' + E.Message
  else if E is ESSLTypeError then Result := 'TypeError ' + E.Message
  else if E is ESSLOverflowError then Result := 'OverflowError ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;
function Hex2(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOf(const B: TByteArray): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 0 to High(B) do
  begin
    if B[J] = 39 then HasSq := True;
    if B[J] = 34 then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 0 to High(B) do
  begin
    V := B[J];
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + '\x' + Hex2(V);
  end;
  Result := Result + Q;
end;

const CERTPEM = '-----BEGIN CERTIFICATE-----' + Chr(10) + 'MIIDCTCCAfGgAwIBAgIUXjdspa3tSsGntm52HSERdgBc+lQwDQYJKoZIhvcNAQEL' + Chr(10) + 'BQAwFDESMBAGA1UEAwwJbG9jYWxob3N0MB4XDTI2MTIxNDA2MjE1NVoXDTM2MTIx' + Chr(10) + 'MTA2MjE1NVowFDESMBAGA1UEAwwJbG9jYWxob3N0MIIBIjANBgkqhkiG9w0BAQEF' + Chr(10) + 'AAOCAQ8AMIIBCgKCAQEAsq2FGrPWWVkCKNFQLaasToAa/fnIo93QjcD4zKz64Su3' + Chr(10) + '2CuAFfu4iIvstZu62CaaTAxEtyhNP0uMzsSkR+NTVDfo444Hw02pCUKmxr95JQfg' + Chr(10) + 'z32sqqNtjztKjZeNf/wzTAg2Zp+dgplA+6vpmzwwq13bbOG+y3l/pyxumCmXT12o' + Chr(10) + 'cb/54iyciLE4sFuaU/cqG0/Wlyl38qm6UY0I6XHMkXUljq9FSpHJ70IdTXUimNPX' + Chr(10) + 'IeOGH/pJIudS4lvXqhppz2gBiOM9A4H6OPrv/+1LnuzbukmAAm+BOl1ghOKN3VID' + Chr(10) + 'uQO5diaS0Hgt1l2p7bm7fnVN0ELrCUDqGKJbfrOWPQIDAQABo1MwUTAdBgNVHQ4E' + Chr(10) + 'FgQUdKGSUJGAlwShaYGIIlOVGL/i1w0wHwYDVR0jBBgwFoAUdKGSUJGAlwShaYGI' + Chr(10) + 'IlOVGL/i1w0wDwYDVR0TAQH/BAUwAwEB/zANBgkqhkiG9w0BAQsFAAOCAQEACJuy' + Chr(10) + '5s7MGIfm+ei7oUM6M+EKZjWt7WImIPKjoDn2u0qWPSLLxpc6xxR2kdHuRCPSJluZ' + Chr(10) + '/6G5VhRdv1G7FWEjl/mlBO+jJGTAekfAbSbXby/WosjmYb4wlUhEdxRfgQlxxetg' + Chr(10) + 'l2v2fxjHLd7K9FfeLmfpPH/gEgq1zH3yNkxm2j4RgNPGw7sprv9qbfK5lpFbETWb' + Chr(10) + 'BsRSdPJq77rE01ffjstif7uIRyvSPIDoQ3bc+mwUo2zIGNLuoIqcRm88h1MvgViL' + Chr(10) + 'fV6c3QiKSbf6bm5ejOuhbzFkKJPwiVIQQmar1wbDgA4syTM/yKVzFvUG+qdg+hKd' + Chr(10) + '2x8R+b2VtmUPdcSoAA==' + Chr(10) + '-----END CERTIFICATE-----' + Chr(10) + '';
const KEYPEM = '-----BEGIN PRIVATE KEY-----' + Chr(10) + 'MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQCyrYUas9ZZWQIo' + Chr(10) + '0VAtpqxOgBr9+cij3dCNwPjMrPrhK7fYK4AV+7iIi+y1m7rYJppMDES3KE0/S4zO' + Chr(10) + 'xKRH41NUN+jjjgfDTakJQqbGv3klB+DPfayqo22PO0qNl41//DNMCDZmn52CmUD7' + Chr(10) + 'q+mbPDCrXdts4b7LeX+nLG6YKZdPXahxv/niLJyIsTiwW5pT9yobT9aXKXfyqbpR' + Chr(10) + 'jQjpccyRdSWOr0VKkcnvQh1NdSKY09ch44Yf+kki51LiW9eqGmnPaAGI4z0Dgfo4' + Chr(10) + '+u//7Uue7Nu6SYACb4E6XWCE4o3dUgO5A7l2JpLQeC3WXantubt+dU3QQusJQOoY' + Chr(10) + 'olt+s5Y9AgMBAAECggEAFRxl294QLx3SYL68Xaxx8tN1fPkIgP36AGmiq9IrUTPw' + Chr(10) + 'ZJDdMRu89ZsstFdqR9QlymLvsoFHQTl8sUhwDZNZGtwBPvOezK9OD8tJd7WTS3IH' + Chr(10) + 'GJTldALbtL7hY+HaZNsIN41H2i+1NUNEt4ecEgyWRoUQIij4+UMJd1fLWFyfpU99' + Chr(10) + 'XXMBKDDgSqJt3V5MXUxGhmscBHtJjriBsjMFzNAOVFAoKu3vNNAbkSuFQSd6uJS4' + Chr(10) + 'XRh74c3XcvruX+XAGD5H6bWusnB0i/yFTyFl60cxXb78E79Gubtqm+eXDZzQW21y' + Chr(10) + 'NqUF8udYPTooiC3QNQBrI7ZAtAi8GfNPx8awiDghqQKBgQDzFvGYaVQTXJxnADa5' + Chr(10) + 'PhlWE3duqEJgnd+v8NM2ZCDfoWpHeqLd4H+eFQ5u7j4ivaqTB/Jlj1tFlmQq8nWw' + Chr(10) + 'HJ9yueIxgVoWPz2iaD8DfP4lfPICAM9rSXj8FYIMNfrHqV6yhcfoO159Sn/kb7Q0' + Chr(10) + 'auGdRW9jIsyZwFIEL4VfNNNf6QKBgQC8KtSkbkYCg6DCH30BCSZg2QjiRcspWWYs' + Chr(10) + 'kpuWiXQZCYQ14Joh2IBEwTJR4tkTvYYerI5iAg3zOxp7MuKGvFLdfsC9H2zzaIMV' + Chr(10) + 'SIQEGD4RthcOsnsl590X137eAlLmvDwQOVE83ty1nnzvhYvMe/z32/4syksghaC+' + Chr(10) + 'DXcAJKkDNQKBgQCTXNhOraNjLWQ+6JlECMoxLRHcyjGbAnmk3dgcg+yNxPt5o3Vy' + Chr(10) + 'DfMvMNKUGuceBl6OTWX7fUE2WSoWAu+nOGLMmLTvj9u92s6RUqLIiZBDx4+p+TXE' + Chr(10) + 'c0DdiGhS4LJLMXiPvpvmQ39Pcsc/Axx6HkTxIzOYJHNlzXmqwegXRB3TaQKBgBYr' + Chr(10) + 'zcZaH/Gn5Mc6wpXeqCD9MajHpHqIyBs0YxTHuWBB2MwoXMDkK6juQqmXWxCSYj03' + Chr(10) + 'A8fUiiRAsIwXoM1TX0gt6TPfggzkIZ3eX3/EA3w+wlS+/vembEyk3ZP3HiGFyGX4' + Chr(10) + '+vN7JvJXbE0kpSZA7buetkI8y8FXPWtnVsAzkZ6JAoGBAOZnQjYunOkLnsbeAvtm' + Chr(10) + 'r8SjugWj0JyH+3nlaBwNL+Rbwy0lD8WRpTXmViHnIXMxYUa2nai3/35kxNNfcQkt' + Chr(10) + 'PZC5XmH3cLi94c3ZAZONjEb8NaOLyulVIifwOBe2PybT+lpaotNNRBPbFxOu4s1t' + Chr(10) + 'AA6Znc7j9YFNeCt/19hx03rA' + Chr(10) + '-----END PRIVATE KEY-----' + Chr(10) + '';
var ServerCtx, ClientCtx: TSSLContext;
var ClientStream: TSSLStream;
var FdsT: array[0..1] of Longint;
type
  TServerThread = class(TThread)
    Ctx: TSSLContext;
    Fd: Longint;
    Got: string;
    ErrType: string;
    procedure Execute; override;
    function ReadExact(S: TSSLStream; N: Integer): string;
  end;
var Server: TServerThread;
function c_socketpairT(family: Longint; typ: Longint;
  proto: Longint; sv: Pointer): Longint;
  cdecl; external 'c' name 'socketpair';
function Hex2D(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOfStr(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + '\x' + Hex2D(V);
  end;
  Result := Result + Q;
end;
procedure WritePemFile(const Path, Content: string);
var F: TextFile;
begin
  AssignFile(F, Path);
  Rewrite(F);
  Write(F, Content);
  CloseFile(F);
end;
function TServerThread.ReadExact(S: TSSLStream;
  N: Integer): string;
var Buf: array[0..63] of Byte; R, Off: Integer;
begin
  Result := '';
  Off := 0;
  while Off < N do
  begin
    R := Integer(S.Read(Buf[Off], N - Off));
    if R <= 0 then
      Break;
    Inc(Off, R);
  end;
  SetLength(Result, Off);
  if Off > 0 then
    Move(Buf[0], Result[1], Off);
end;
procedure TServerThread.Execute;
var S: TSSLStream; Data, Reply: string;
begin
  ErrType := '';
  Got := '';
  try
    S := Ctx.WrapFd(Fd, True, '');
  except
    on E: Exception do
    begin
      ErrType := E.ClassName;
      Exit;
    end;
  end;
  try
    Data := ReadExact(S, 9);
    Got := Data;
    Reply := 'ack:' + Data;
    S.Write(Reply[1], System.Length(Reply));
  except
    on E: Exception do
      ErrType := E.ClassName;
  end;
  S.Free;
end;
begin
  PassCount := 0;
  FailCount := 0;
  Acc := '';
  try
    Ctx := TSSLContext.Create(2);
    AddLog(Format('defaults %d %s', [2, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(3);
    AddLog(Format('defaults %d %s', [3, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(4);
    AddLog(Format('defaults %d %s', [4, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(5);
    AddLog(Format('defaults %d %s', [5, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(16);
    AddLog(Format('defaults %d %s', [16, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(17);
    AddLog(Format('defaults %d %s', [17, CtxLog(Ctx)]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'defaults 2 proto=2 verify=0 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'defaults 3 proto=3 verify=0 hostcheck=False opts=2186412112 min=-2 max=-1 vflags=32768 hncc=True' + Chr(10) + 'defaults 4 proto=4 verify=0 hostcheck=False opts=2186412112 min=-2 max=-1 vflags=32768 hncc=True' + Chr(10) + 'defaults 5 proto=5 verify=0 hostcheck=False opts=2186412112 min=-2 max=-1 vflags=32768 hncc=True' + Chr(10) + 'defaults 16 proto=16 verify=2 hostcheck=True opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'defaults 17 proto=17 verify=0 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True');
  Acc := '';
  try
    Ctx := TSSLContext.Create(9999);
    AddLog('badprotocol ok');
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(0);
    AddLog('badprotocol ok');
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(6);
    AddLog('badprotocol ok');
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError invalid or unsupported protocol version 9999' + Chr(10) + 'ERR ValueError invalid or unsupported protocol version 0' + Chr(10) + 'ERR ValueError invalid or unsupported protocol version 6');
  Acc := '';
  try
    Ctx := CreateDefaultContext(PurposeServerAuth);
    AddLog('default_ctx ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := CreateDefaultContext(PurposeClientAuth);
    AddLog('default_ctx ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'default_ctx proto=16 verify=2 hostcheck=True opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'default_ctx proto=17 verify=0 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True');
  Acc := '';
  try
    Ctx := CreateUnverifiedContext(-9999, 0, False, PurposeServerAuth, '', '', '', '', '');
    AddLog('unverified ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := CreateUnverifiedContext(-9999, 1, False, PurposeClientAuth, '', '', '', '', '');
    AddLog('unverified ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := CreateUnverifiedContext(-9999, 0, True, PurposeServerAuth, '', '', '', '', '');
    AddLog('unverified ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := CreateUnverifiedContext(-9999, 0, False, PurposeServerAuth, '', 'k.pem', '', '', '');
    AddLog('unverified ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := CreateUnverifiedContext(17, 2, True, PurposeServerAuth, '', '', '', '', '');
    AddLog('unverified ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'unverified proto=16 verify=0 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'unverified proto=17 verify=1 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'ERR ValueError Cannot set verify_mode to CERT_NONE when check_hostname is enabled.' + Chr(10) + 'ERR ValueError certfile must be specified' + Chr(10) + 'unverified proto=17 verify=2 hostcheck=True opts=2186412112 min=771 max=-1 vflags=32768 hncc=True');
  Acc := '';
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.VerifyMode := 0;
    AddLog('set_verify ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.VerifyMode := 5;
    AddLog('set_verify ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.VerifyMode := -1;
    AddLog('set_verify ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.CheckHostname := False;
    Ctx.VerifyMode := 0;
    AddLog('hostcheck_off_verify ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(17);
    Ctx.CheckHostname := True;
    AddLog('hostcheck_on ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(2);
    Ctx.CheckHostname := True;
    AddLog('hostcheck_on ' + CtxLog(Ctx));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError Cannot set verify_mode to CERT_NONE when check_hostname is enabled.' + Chr(10) + 'ERR ValueError invalid value for verify_mode' + Chr(10) + 'ERR ValueError invalid value for verify_mode' + Chr(10) + 'hostcheck_off_verify proto=16 verify=0 hostcheck=False opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'hostcheck_on proto=17 verify=2 hostcheck=True opts=2186412112 min=771 max=-1 vflags=32768 hncc=True' + Chr(10) + 'hostcheck_on proto=2 verify=2 hostcheck=True opts=2186412112 min=771 max=-1 vflags=32768 hncc=True');
  Acc := '';
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := 768;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := 772;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := -1;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := -2;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := 999;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MinimumVersion := -5;
    AddLog(Format('set_min %d opts=%d', [Ctx.MinimumVersion, Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MaximumVersion := 768;
    AddLog(Format('set_max %d', [Ctx.MaximumVersion]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MaximumVersion := -2;
    AddLog(Format('set_max %d', [Ctx.MaximumVersion]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MaximumVersion := -1;
    AddLog(Format('set_max %d', [Ctx.MaximumVersion]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.MaximumVersion := 999;
    AddLog(Format('set_max %d', [Ctx.MaximumVersion]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'set_min 768 opts=2152857680' + Chr(10) + 'set_min 772 opts=2186412112' + Chr(10) + 'set_min 772 opts=2186412112' + Chr(10) + 'set_min -2 opts=2186412112' + Chr(10) + 'ERR ValueError Unsupported TLS/SSL version 0x3e7' + Chr(10) + 'ERR ValueError Unsupported TLS/SSL version 0xfffffffb' + Chr(10) + 'set_max 768' + Chr(10) + 'set_max 769' + Chr(10) + 'set_max -1' + Chr(10) + 'ERR ValueError Unsupported TLS/SSL version 0x3e7');
  Acc := '';
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.Options := 0;
    AddLog(Format('set_options %d', [Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.Options := -1;
    AddLog(Format('set_options %d', [Ctx.Options]));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.VerifyFlags := 0;
    AddLog('set_vflags ' + U64Str(Ctx.VerifyFlags));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.VerifyFlags := UInt64($FFFFFFFFFFFFFFFF);
    AddLog('set_vflags ' + U64Str(Ctx.VerifyFlags));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.HostnameChecksCommonName := False;
    AddLog('set_hncc ' + BoolStr(Ctx.HostnameChecksCommonName));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.HostnameChecksCommonName := True;
    AddLog('set_hncc ' + BoolStr(Ctx.HostnameChecksCommonName));
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'set_options 0' + Chr(10) + 'ERR OverflowError can''t convert negative int to unsigned' + Chr(10) + 'set_vflags 0' + Chr(10) + 'set_vflags 18446744073709551615' + Chr(10) + 'set_hncc False' + Chr(10) + 'set_hncc True');
  Acc := '';
  try
    AddLog('dns ' + PythonReprStr('www.example.com') + ' ' + BoolStr(DnsnameMatch('www.example.com', 'WWW.example.COM')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*.example.com') + ' ' + BoolStr(DnsnameMatch('*.example.com', 'a.example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*.example.com') + ' ' + BoolStr(DnsnameMatch('*.example.com', 'a.b.example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*.example.com') + ' ' + BoolStr(DnsnameMatch('*.example.com', 'example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('') + ' ' + BoolStr(DnsnameMatch('', 'example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*.example.com') + ' ' + BoolStr(DnsnameMatch('*.example.com', 'a')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*.*.com') + ' ' + BoolStr(DnsnameMatch('*.*.com', 'a.b.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('www*.example.com') + ' ' + BoolStr(DnsnameMatch('www*.example.com', 'www1.example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('dns ' + PythonReprStr('*') + ' ' + BoolStr(DnsnameMatch('*', 'example.com')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'dns ''www.example.com'' True' + Chr(10) + 'dns ''*.example.com'' True' + Chr(10) + 'dns ''*.example.com'' False' + Chr(10) + 'dns ''*.example.com'' False' + Chr(10) + 'dns '''' False' + Chr(10) + 'dns ''*.example.com'' False' + Chr(10) + 'ERR SSLCertVerificationError ("too many wildcards in certificate DNS name: ''*.*.com''.",)' + Chr(10) + 'ERR SSLCertVerificationError ("partial wildcards in leftmost label are not supported: ''www*.example.com''.",)' + Chr(10) + 'ERR SSLCertVerificationError ("sole wildcard without additional labels are not support: ''*''.",)');
  Acc := '';
  try
    PackedIp := InetPaton('127.0.0.1');
    AddLog('inet ' + BytesReprOf(PackedIp));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('127.1');
    AddLog('inet ' + BytesReprOf(PackedIp));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('::1');
    AddLog('inet ' + BytesReprOf(PackedIp));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('bogus');
    AddLog('inet ' + BytesReprOf(PackedIp));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('127.0.0.1');
    AddLog('ipmatch ' + PythonReprStr('127.0.0.1') + ' ' + BoolStr(IpaddressMatch('127.0.0.1', PackedIp)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('127.0.0.1');
    AddLog('ipmatch ' + PythonReprStr('127.0.0.2') + ' ' + BoolStr(IpaddressMatch('127.0.0.2', PackedIp)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('127.0.0.1');
    AddLog('ipmatch ' + PythonReprStr('127.0.0.1' + Chr(10) + '') + ' ' + BoolStr(IpaddressMatch('127.0.0.1' + Chr(10) + '', PackedIp)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    PackedIp := InetPaton('::1');
    AddLog('ipmatch ' + PythonReprStr('::1') + ' ' + BoolStr(IpaddressMatch('::1', PackedIp)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'inet b''' + Chr(92) + 'x7f' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x01''' + Chr(10) + 'ERR ValueError ''127.1'' is not a quad-dotted IPv4 address.' + Chr(10) + 'inet b''' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x00' + Chr(92) + 'x01''' + Chr(10) + 'ERR ValueError ''bogus'' is neither an IPv4 nor an IP6 address.' + Chr(10) + 'ipmatch ''127.0.0.1'' True' + Chr(10) + 'ipmatch ''127.0.0.2'' False' + Chr(10) + 'ipmatch ''127.0.0.1' + Chr(92) + 'n'' True' + Chr(10) + 'ipmatch ''::1'' True');
  Acc := '';
  try
    Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    Ctx.SetAlpnProtocols(['']);
    AddLog('alpn_bad ok');
    Ctx.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Purp := PurposeFromName('serverAuth');
    AddLog(Format('purpose nid=%d short=%s long=%s oid=%s', [Purp.Nid, PythonReprStr(Purp.ShortName), PythonReprStr(Purp.LongName), PythonReprStr(Purp.Oid)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Purp := PurposeFromName('1.3.6.1.5.5.7.3.2');
    AddLog(Format('purpose nid=%d short=%s long=%s oid=%s', [Purp.Nid, PythonReprStr(Purp.ShortName), PythonReprStr(Purp.LongName), PythonReprStr(Purp.Oid)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('consts OP_ALL=' + IntToStr(OP_ALL) + ' TLS_CLIENT=' + IntToStr(PROTOCOL_TLS_CLIENT) + ' HAS=' + BoolStr(HAS_TLSv1_3) + ' VERIFY=' + IntToStr(VERIFY_X509_TRUSTED_FIRST));
    AddLog('openssl ' + PythonReprStr(OpenSSLVersion));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR SSLError (''ALPN protocols must be 1 to 255 in length'',)' + Chr(10) + 'purpose nid=129 short=''serverAuth'' long=''TLS Web Server Authentication'' oid=''1.3.6.1.5.5.7.3.1''' + Chr(10) + 'purpose nid=130 short=''clientAuth'' long=''TLS Web Client Authentication'' oid=''1.3.6.1.5.5.7.3.2''' + Chr(10) + 'consts OP_ALL=2147483728 TLS_CLIENT=16 HAS=True VERIFY=32768' + Chr(10) + 'openssl ''OpenSSL 3.6.5 29 Sep 2026''');

  { Manual: backend-dependent operations raise SSLError
    (type-only log: messages differ with/without libssl). }
  Acc := '';
  Ctx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  try
    Ctx.LoadVerifyLocations('ca.pem');
    AddLog('loadverify ok');
  except
    on E: ESSLError do AddLog('ERR SSLError');
    on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if SslBackendAvailable then
  begin
    Ctx.SetCiphers('HIGH');
    AddLog('ciphers ok');
  end
  else
  begin
    try
      Ctx.SetCiphers('HIGH');
      AddLog('ciphers ok');
    except
      on E: ESSLError do AddLog('ERR SSLError');
      on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
  end;
  try
    Ctx.WrapFd(-1);
    AddLog('wrap ok');
  except
    on E: ESSLError do AddLog('ERR SSLError');
    on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if SslBackendAvailable then
    Chk(Acc, 'ERR SSLError' + Chr(10) + 'ciphers ok' + Chr(10) + 'ERR SSLError')
  else
    Chk(Acc, 'ERR SSLError' + Chr(10) + 'ERR SSLError' + Chr(10) + 'ERR SSLError');
  Ctx.Free;
  { Manual: unknown purpose name (documented deviation). }
  Acc := '';
  try
    Purp := PurposeFromName('bogus');
    AddLog('purpose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR ValueError unknown ASN.1 object name: ''bogus''');
  { Manual: create_default_context with cafile needs a
    readable CA file or the backend. }
  Acc := '';
  try
    Ctx := CreateDefaultContext(PurposeServerAuth, 'ca.pem');
    AddLog('ctx ok');
    Ctx.Free;
  except
    on E: ESSLError do AddLog('ERR SSLError');
    on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR SSLError');
  { Manual: TLS roundtrip over a socketpair (skipped
    when libssl is unavailable on this host). }
  Acc := '';
  if SslBackendAvailable then
  begin
    WritePemFile('/tmp/test_tls_cert.pem', CERTPEM);
    WritePemFile('/tmp/test_tls_key.pem', KEYPEM);
    ServerCtx := TSSLContext.Create(PROTOCOL_TLS_SERVER);
    ServerCtx.LoadCertChain('/tmp/test_tls_cert.pem',
      '/tmp/test_tls_key.pem');
    ClientCtx := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    ClientCtx.CheckHostname := False;
    ClientCtx.VerifyMode := CERT_NONE;
    c_socketpairT(1, 1, 0, @FdsT[0]);
    Server := TServerThread.Create(True);
    Server.Ctx := ServerCtx;
    Server.Fd := FdsT[1];
    Server.Start;
    ClientStream := ClientCtx.WrapFd(FdsT[0], False, 'localhost');
    AddLog('version ' + ClientStream.GetVersion);
    ClientStream.Write('hello tls'[1], 9);
    AddLog('recv ' + BytesReprOfStr(Server.ReadExact(ClientStream, 13)));
    ClientStream.Free;
    Server.WaitFor;
    AddLog('server got ' + BytesReprOfStr(Server.Got));
    Server.Free;
    ClientCtx.Free;
    ServerCtx.Free;
    Chk(Acc, 'version TLSv1.3' + Chr(10) + 'recv b''ack:hello tls''' + Chr(10) + 'server got b''hello tls''');
  end
  else
    Chk(Acc + 'tls skip', 'tls skip');
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
