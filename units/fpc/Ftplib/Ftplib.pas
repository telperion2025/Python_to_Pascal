unit Ftplib;

{ Ftplib - Pascal port of CPython 3.12 Lib/ftplib.py (FTP
  client protocol core) over injected stream seams.

  The control connection is a caller-supplied TStream
  (CPython's sock.makefile('r') role); data connections go
  through TFTPDataConnector (passive connect / active
  listen+accept), which is the backend seam: no socket
  implementation is provided in this unit, so transfers
  without a connector raise EFtpError. abort() writes ABOR
  as a normal write (CPython uses MSG_OOB urgent data).
  File/line callbacks are Pascal method pointers.

  Documented gaps:
  - FTP_TLS (TLS wrapping) is not ported (ssl backend).
  - connect() to a host/port (socket creation) is not
    ported; construct TFTPClient over a connected stream
    and call ConnectWelcome to read the greeting.
  - Invalid-encoding response bytes surface the Codecs
    UnicodeDecodeError (CPython raises it from the text
    wrapper as well).
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StringX, Re;

type
  EFtpError = class(Exception);
  EFtpErrorReply = class(EFtpError);
  EFtpErrorTemp = class(EFtpError);
  EFtpErrorPerm = class(EFtpError);
  EFtpErrorProto = class(EFtpError);
  EFtpEOFError = class(EFtpError);
  EFtpValueError = class(Exception);

const
  FTP_PORT = 21;
  FTP_MAXLINE = 8192;

function FtpParse150(const Resp: string;
  out ASize: Int64): Boolean;
function FtpParse227(const Resp: string;
  out Host: string; out Port: Integer): Boolean;
function FtpParse229(const Resp: string;
  const PeerHost: string;
  out Host: string; out Port: Integer): Boolean;
function FtpParse257(const Resp: string): string;

type
  TFTPDataCallback = procedure(const Data: TByteArray) of object;
  TFTPLineCallback = procedure(const Line: string) of object;

  TFTPClient = class;

  TFTPDataConnector = class
  public
    function ConnectPassive(const Host: string;
      Port: Integer): TStream; virtual;
    function BeginActive(Client: TFTPClient): TStream; virtual;
    function AcceptActive(ListenStream: TStream): TStream; virtual;
    procedure CloseData(Stream: TStream); virtual;
  end;

  TFTPMlsdEntry = record
    Name: string;
    FactKeys: TStringArray;
    FactValues: TStringArray;
  end;
  TFTPMlsdArray = array of TFTPMlsdEntry;

  TFTPClient = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FEof: Boolean;
    FHost: string;
    FPort: Integer;
    FPeerHost: string;
    FEncoding: string;
    FDebugging: Integer;
    FWelcome: string;
    FLastResp: string;
    FPassive: Boolean;
    FTrustPasv: Boolean;
    FAddressFamily: Integer;
    FConnector: TFTPDataConnector;
    FClosed: Boolean;
    FDataStream: TStream;
    function FillOnce: Boolean;
    function ReadRawLine(MaxLen: Integer): string;
    function ReadLineRaw: TByteArray;
    procedure WriteAll(const Data: TByteArray);
    procedure CloseDataStream;
    function TransferCmdInternal(const Cmd: string;
      const Rest: string; HasRest: Boolean;
      out ASize: Int64; out SizeKnown: Boolean): TStream;
  public
    constructor Create(Stream: TStream;
      const Host: string = '';
      Connector: TFTPDataConnector = nil;
      const Encoding: string = 'utf-8');
    destructor Destroy; override;
    property Host: string read FHost write FHost;
    property Port: Integer read FPort write FPort;
    property PeerHost: string read FPeerHost write FPeerHost;
    property Welcome: string read FWelcome;
    property LastResp: string read FLastResp;
    property Debugging: Integer read FDebugging;
    property PassiveServer: Boolean read FPassive write FPassive;
    property TrustPasvIPv4: Boolean read FTrustPasv write FTrustPasv;
    property AddressFamily: Integer read FAddressFamily write FAddressFamily;
    property EncodingName: string read FEncoding write FEncoding;
    function ConnectWelcome: string;
    procedure SetDebuglevel(Level: Integer);
    procedure SetPasv(Val: Boolean);
    function Sanitize(const S: string): string;
    procedure PutLine(const Line: string);
    procedure PutCmd(const Line: string);
    function GetLine: string;
    function GetMultiLine: string;
    function GetResp: string;
    function VoidResp: string;
    function Abort: string;
    function SendCmd(const Cmd: string): string;
    function VoidCmd(const Cmd: string): string;
    function SendPort(const AHost: string; APort: Integer): string;
    function SendEprt(const AHost: string; APort: Integer): string;
    function MakePort: TStream;
    procedure MakePasv(out AHost: string; out APort: Integer);
    function NTransferCmd(const Cmd: string;
      const Rest: string; HasRest: Boolean;
      out ASize: Int64; out SizeKnown: Boolean): TStream;
    function TransferCmd(const Cmd: string;
      const Rest: string; HasRest: Boolean): TStream;
    function Login(const User: string = '';
      const Passwd: string = '';
      const Acct: string = ''): string;
    function RetrBinary(const Cmd: string;
      Callback: TFTPDataCallback;
      BlockSize: Integer = 8192;
      const Rest: string = '';
      HasRest: Boolean = False): string;
    function RetrBinaryAll(const Cmd: string;
      BlockSize: Integer = 8192;
      const Rest: string = '';
      HasRest: Boolean = False): TByteArray;
    function RetrLines(const Cmd: string;
      Callback: TFTPLineCallback): string;
    function StorBinary(const Cmd: string;
      const Data: TByteArray;
      Callback: TFTPDataCallback = nil;
      BlockSize: Integer = 8192;
      const Rest: string = '';
      HasRest: Boolean = False): string;
    function StorLines(const Cmd: string;
      const Lines: TStringArray;
      Callback: TFTPLineCallback = nil): string;
    function Acct(const Password: string): string;
    function Nlst(const Args: TStringArray): TStringArray;
    function Dir(const Args: TStringArray;
      Callback: TFTPLineCallback = nil): string;
    function Mlsd(const Path: string = '';
      const Facts: TStringArray = nil): TFTPMlsdArray;
    function Rename(const FromName, ToName: string): string;
    function Delete(const Filename: string): string;
    function Cwd(const Dirname: string): string;
    function Size(const Filename: string;
      out ASize: Int64): Boolean;
    function Mkd(const Dirname: string): string;
    function Rmd(const Dirname: string): string;
    function Pwd: string;
    function Quit: string;
    procedure Close;
  end;

implementation

uses
  Codecs;

{ ---- parse helpers ---- }

function StrToBytesF(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrF(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function ParseDecInt(const S: string;
  out V: Int64): Boolean;
var
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
  Digits: Integer;
begin
  Result := False;
  V := 0;
  I := 1;
  Neg := False;
  if (System.Length(S) = 0) then
    Exit;
  if (S[1] = '+') or (S[1] = '-') then
  begin
    Neg := S[1] = '-';
    I := 2;
  end;
  if I > System.Length(S) then
    Exit;
  Acc := 0;
  Digits := 0;
  while I <= System.Length(S) do
  begin
    if (S[I] < '0') or (S[I] > '9') then
      Exit;
    Acc := Acc * 10 + UInt64(Ord(S[I]) - 48);
    Inc(Digits);
    Inc(I);
  end;
  if Digits = 0 then
    Exit;
  if Neg then
    V := -Int64(Acc)
  else
    V := Int64(Acc);
  Result := True;
end;

var
  G150Pat: TRePattern = nil;
  G227Pat: TRePattern = nil;

function FtpParse150(const Resp: string;
  out ASize: Int64): Boolean;
var
  M: TReMatch;
  V: Int64;
begin
  Result := False;
  ASize := 0;
  if Copy(Resp, 1, 3) <> '150' then
    raise EFtpErrorReply.Create(Resp);
  if G150Pat = nil then
    G150Pat := ReCompile('150 .* \((\d+) bytes\)',
      RE_IGNORECASE or RE_ASCII);
  M := G150Pat.Match(Resp);
  if M = nil then
    Exit(False);
  if ParseDecInt(M.Group(1), V) then
  begin
    ASize := V;
    Result := True;
  end;
  M.Free;
end;

function FtpParse227(const Resp: string;
  out Host: string; out Port: Integer): Boolean;
var
  M: TReMatch;
  P1, P2: Int64;
begin
  Result := False;
  Host := '';
  Port := 0;
  if Copy(Resp, 1, 3) <> '227' then
    raise EFtpErrorReply.Create(Resp);
  if G227Pat = nil then
    G227Pat := ReCompile('(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)',
      RE_ASCII);
  M := G227Pat.Search(Resp);
  if M = nil then
    raise EFtpErrorProto.Create(Resp);
  Host := M.Group(1) + '.' + M.Group(2) + '.' +
    M.Group(3) + '.' + M.Group(4);
  ParseDecInt(M.Group(5), P1);
  ParseDecInt(M.Group(6), P2);
  Port := Integer((P1 shl 8) + P2);
  M.Free;
  Result := True;
end;

function FtpParse229(const Resp: string;
  const PeerHost: string;
  out Host: string; out Port: Integer): Boolean;
var
  Left, Right, I: Integer;
  Delim: Char;
  Parts: TStringArray;
  Cur: string;
  PV: Int64;
begin
  Result := False;
  Host := '';
  Port := 0;
  if Copy(Resp, 1, 3) <> '229' then
    raise EFtpErrorReply.Create(Resp);
  Left := Pos('(', Resp);
  if Left < 1 then
    raise EFtpErrorProto.Create(Resp);
  Right := Pos(')', Copy(Resp, Left + 1,
    System.Length(Resp) - Left)) + Left;
  if Right <= Left + 1 then
    raise EFtpErrorProto.Create(Resp);
  Delim := Resp[Left + 1];
  if Resp[Right - 1] <> Delim then
    raise EFtpErrorProto.Create(Resp);
  Parts := nil;
  Cur := '';
  I := Left + 1;
  while I < Right do
  begin
    if Resp[I] = Delim then
    begin
      SetLength(Parts, System.Length(Parts) + 1);
      Parts[High(Parts)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + Resp[I];
    Inc(I);
  end;
  SetLength(Parts, System.Length(Parts) + 1);
  Parts[High(Parts)] := Cur;
  if System.Length(Parts) <> 5 then
    raise EFtpErrorProto.Create(Resp);
  if not ParseDecInt(Parts[3], PV) then
    raise EFtpValueError.Create(Format(
      'invalid literal for int() with base 10: %s',
      [PythonReprStr(Parts[3])]));
  Host := PeerHost;
  Port := Integer(PV);
  Result := True;
end;

function FtpParse257(const Resp: string): string;
var
  I, N: Integer;
  C: Char;
begin
  Result := '';
  if Copy(Resp, 1, 3) <> '257' then
    raise EFtpErrorReply.Create(Resp);
  if Copy(Resp, 4, 2) <> ' "' then
    Exit('');
  I := 6;
  N := System.Length(Resp);
  while I < N do
  begin
    C := Resp[I];
    Inc(I);
    if C = '"' then
    begin
      if (I >= N) or (Resp[I] <> '"') then
        Break;
      Inc(I);
    end;
    Result := Result + C;
  end;
end;

{ ---- data connector base ---- }

function TrimWsF(const S: string): string;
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

function LowerAsciiF(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function TFTPDataConnector.ConnectPassive(const Host: string;
  Port: Integer): TStream;
begin
  Result := nil;
  raise EFtpError.Create(
    'no data connector available (backend required)');
end;

function TFTPDataConnector.BeginActive(
  Client: TFTPClient): TStream;
begin
  Result := nil;
  raise EFtpError.Create(
    'no data connector available (backend required)');
end;

function TFTPDataConnector.AcceptActive(
  ListenStream: TStream): TStream;
begin
  Result := nil;
  raise EFtpError.Create(
    'no data connector available (backend required)');
end;

procedure TFTPDataConnector.CloseData(Stream: TStream);
begin
  Stream.Free;
end;

{ ---- client ---- }

constructor TFTPClient.Create(Stream: TStream;
  const Host: string = '';
  Connector: TFTPDataConnector = nil;
  const Encoding: string = 'utf-8');
begin
  inherited Create;
  FStream := Stream;
  FBuf := nil;
  FHead := 0;
  FEof := False;
  FHost := Host;
  FPeerHost := Host;
  FPort := FTP_PORT;
  FEncoding := Encoding;
  FDebugging := 0;
  FWelcome := '';
  FLastResp := '';
  FPassive := True;
  FTrustPasv := False;
  FAddressFamily := 2;
  FConnector := Connector;
  FClosed := False;
  FDataStream := nil;
end;

destructor TFTPClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TFTPClient.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N: Integer;
  AvailNow: Integer;
begin
  Result := False;
  if FEof then
    Exit;
  if FHead > 0 then
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow > 0 then
      Move(FBuf[FHead], FBuf[0], AvailNow);
    SetLength(FBuf, AvailNow);
    FHead := 0;
  end;
  SetLength(Tmp, 8192);
  N := FStream.Read(Tmp[0], 8192);
  if N <= 0 then
  begin
    FEof := True;
    Exit;
  end;
  SetLength(FBuf, System.Length(FBuf) + N);
  Move(Tmp[0], FBuf[System.Length(FBuf) - N], N);
  Result := True;
end;

function TFTPClient.ReadRawLine(MaxLen: Integer): string;
var
  Out: TByteArray;
  AvailNow, Take, I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := '';
  Out := nil;
  if MaxLen = 0 then
    Exit('');
  while True do
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow = 0 then
      if not FillOnce then
        Break;
    AvailNow := System.Length(FBuf) - FHead;
    ScanEnd := System.Length(FBuf);
    if (MaxLen > 0) and
      (FHead + (MaxLen - System.Length(Out)) < ScanEnd) then
      ScanEnd := FHead + (MaxLen - System.Length(Out));
    Found := False;
    I := FHead;
    while I < ScanEnd do
    begin
      if FBuf[I] = 10 then
      begin
        Inc(I);
        Found := True;
        Break;
      end;
      Inc(I);
    end;
    Take := I - FHead;
    if Take > 0 then
    begin
      SetLength(Out, System.Length(Out) + Take);
      Move(FBuf[FHead], Out[System.Length(Out) - Take], Take);
      Inc(FHead, Take);
    end;
    if Found then
      Break;
    if (MaxLen > 0) and
      (System.Length(Out) >= MaxLen) then
      Break;
  end;
  Result := BytesToStrF(Out);
end;

function TFTPClient.ReadLineRaw: TByteArray;
begin
  Result := StrToBytesF(ReadRawLine(FTP_MAXLINE + 1));
end;

procedure TFTPClient.WriteAll(const Data: TByteArray);
begin
  if System.Length(Data) > 0 then
    FStream.Write(Data[0], System.Length(Data));
end;

procedure TFTPClient.CloseDataStream;
begin
  if FDataStream <> nil then
  begin
    if FConnector <> nil then
      FConnector.CloseData(FDataStream)
    else
      FDataStream.Free;
    FDataStream := nil;
  end;
end;

function TFTPClient.ConnectWelcome: string;
begin
  FWelcome := GetResp;
  Result := FWelcome;
end;

procedure TFTPClient.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

procedure TFTPClient.SetPasv(Val: Boolean);
begin
  FPassive := Val;
end;

function TFTPClient.Sanitize(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  if (Length(S) >= 5) and
    ((Copy(S, 1, 5) = 'pass ') or
    (Copy(S, 1, 5) = 'PASS ')) then
  begin
    I := System.Length(S);
    while (I > 5) and (S[I] in [#13, #10]) do
      Dec(I);
    Result := Copy(S, 1, 5) +
      StringOfChar('*', I - 5) +
      Copy(S, I + 1, System.Length(S) - I);
  end;
  Result := PythonReprStr(Result);
end;

procedure TFTPClient.PutLine(const Line: string);
var
  Full: string;
  Data: TByteArray;
begin
  if (Pos(#13, Line) > 0) or (Pos(#10, Line) > 0) then
    raise EFtpValueError.Create(
      'an illegal newline character should not be contained');
  Full := Line + #13#10;
  if FDebugging > 1 then
    WriteLn('*put* ', Sanitize(Full));
  Data := CodecEncodeText(Full, FEncoding);
  WriteAll(Data);
end;

procedure TFTPClient.PutCmd(const Line: string);
begin
  if FDebugging <> 0 then
    WriteLn('*cmd* ', Sanitize(Line));
  PutLine(Line);
end;

function TFTPClient.GetLine: string;
var
  Raw: string;
  Bytes: TByteArray;
begin
  Raw := ReadRawLine(FTP_MAXLINE + 1);
  if System.Length(Raw) > FTP_MAXLINE then
    raise EFtpError.Create(Format(
      'got more than %d bytes', [FTP_MAXLINE]));
  if FDebugging > 1 then
    WriteLn('*get* ', Sanitize(Raw));
  if Raw = '' then
    raise EFtpEOFError.Create('EOF');
  Bytes := StrToBytesF(Raw);
  Result := CodecDecodeBytes(Bytes, FEncoding);
  if (System.Length(Result) >= 2) and
    (Copy(Result, System.Length(Result) - 1, 2) = #13#10) then
    SetLength(Result, System.Length(Result) - 2)
  else if (System.Length(Result) >= 1) and
    (Result[System.Length(Result)] in [#13, #10]) then
    SetLength(Result, System.Length(Result) - 1);
end;

function TFTPClient.GetMultiLine: string;
var
  Line, NextLine, Code: string;
begin
  Line := GetLine;
  if (System.Length(Line) >= 4) and (Line[4] = '-') then
  begin
    Code := Copy(Line, 1, 3);
    while True do
    begin
      NextLine := GetLine;
      Line := Line + #10 + NextLine;
      if (Copy(NextLine, 1, 3) = Code) and
        ((System.Length(NextLine) < 4) or
        (NextLine[4] <> '-')) then
        Break;
    end;
  end;
  Result := Line;
end;

function TFTPClient.GetResp: string;
var
  C: Char;
begin
  Result := GetMultiLine;
  if FDebugging <> 0 then
    WriteLn('*resp* ', Sanitize(Result));
  if System.Length(Result) >= 3 then
    FLastResp := Copy(Result, 1, 3)
  else
    FLastResp := Result;
  if Result = '' then
    raise EFtpErrorProto.Create(Result);
  C := Result[1];
  if (C = '1') or (C = '2') or (C = '3') then
    Exit;
  if C = '4' then
    raise EFtpErrorTemp.Create(Result);
  if C = '5' then
    raise EFtpErrorPerm.Create(Result);
  raise EFtpErrorProto.Create(Result);
end;

function TFTPClient.VoidResp: string;
begin
  Result := GetResp;
  if (System.Length(Result) = 0) or (Result[1] <> '2') then
    raise EFtpErrorReply.Create(Result);
end;

function TFTPClient.Abort: string;
var
  Line: string;
begin
  Line := 'ABOR' + #13#10;
  if FDebugging > 1 then
    WriteLn('*put urgent* ', Sanitize(Line));
  WriteAll(StrToBytesF(Line));
  Result := GetMultiLine;
  if (Copy(Result, 1, 3) <> '426') and
    (Copy(Result, 1, 3) <> '225') and
    (Copy(Result, 1, 3) <> '226') then
    raise EFtpErrorProto.Create(Result);
end;

function TFTPClient.SendCmd(const Cmd: string): string;
begin
  PutCmd(Cmd);
  Result := GetResp;
end;

function TFTPClient.VoidCmd(const Cmd: string): string;
begin
  PutCmd(Cmd);
  Result := VoidResp;
end;

function TFTPClient.SendPort(const AHost: string;
  APort: Integer): string;
var
  HB: TStringArray;
  I: Integer;
  Cmd: string;
begin
  HB := nil;
  Cmd := '';
  I := 1;
  while I <= System.Length(AHost) do
  begin
    if AHost[I] = '.' then
    begin
      SetLength(HB, System.Length(HB) + 1);
      HB[High(HB)] := Cmd;
      Cmd := '';
    end
    else
      Cmd := Cmd + AHost[I];
    Inc(I);
  end;
  SetLength(HB, System.Length(HB) + 1);
  HB[High(HB)] := Cmd;
  Cmd := 'PORT ';
  for I := 0 to High(HB) do
  begin
    if I > 0 then
      Cmd := Cmd + ',';
    Cmd := Cmd + HB[I];
  end;
  Cmd := Cmd + ',' + IntToStr(APort div 256) + ',' +
    IntToStr(APort mod 256);
  Result := VoidCmd(Cmd);
end;

function TFTPClient.SendEprt(const AHost: string;
  APort: Integer): string;
var
  Af: Integer;
  Cmd: string;
begin
  Af := 0;
  if FAddressFamily = 2 then
    Af := 1
  else if FAddressFamily = 10 then
    Af := 2;
  if Af = 0 then
    raise EFtpErrorProto.Create(
      'unsupported address family');
  Cmd := 'EPRT |' + IntToStr(Af) + '|' + AHost + '|' +
    IntToStr(APort) + '|';
  Result := VoidCmd(Cmd);
end;

function TFTPClient.MakePort: TStream;
begin
  if FConnector = nil then
    raise EFtpError.Create(
      'no data connector available (backend required)');
  Result := FConnector.BeginActive(Self);
end;

procedure TFTPClient.MakePasv(out AHost: string;
  out APort: Integer);
var
  Untrusted: string;
begin
  if FAddressFamily = 2 then
  begin
    FtpParse227(SendCmd('PASV'), Untrusted, APort);
    if FTrustPasv then
      AHost := Untrusted
    else
      AHost := FPeerHost;
  end
  else
  begin
    FtpParse229(SendCmd('EPSV'), FPeerHost, AHost, APort);
  end;
end;

function TFTPClient.TransferCmdInternal(const Cmd: string;
  const Rest: string; HasRest: Boolean;
  out ASize: Int64; out SizeKnown: Boolean): TStream;
var
  Resp: string;
  DHost: string;
  DPort: Integer;
  ListenStream: TStream;
begin
  ASize := 0;
  SizeKnown := False;
  Result := nil;
  if FPassive then
  begin
    MakePasv(DHost, DPort);
    if FConnector = nil then
      raise EFtpError.Create(
        'no data connector available (backend required)');
    Result := FConnector.ConnectPassive(DHost, DPort);
    FDataStream := Result;
    try
      if HasRest then
        SendCmd('REST ' + Rest);
      Resp := SendCmd(Cmd);
      if (System.Length(Resp) > 0) and (Resp[1] = '2') then
        Resp := GetResp;
      if (System.Length(Resp) = 0) or (Resp[1] <> '1') then
        raise EFtpErrorReply.Create(Resp);
    except
      CloseDataStream;
      raise;
    end;
  end
  else
  begin
    ListenStream := MakePort;
    try
      if HasRest then
        SendCmd('REST ' + Rest);
      Resp := SendCmd(Cmd);
      if (System.Length(Resp) > 0) and (Resp[1] = '2') then
        Resp := GetResp;
      if (System.Length(Resp) = 0) or (Resp[1] <> '1') then
        raise EFtpErrorReply.Create(Resp);
      Result := FConnector.AcceptActive(ListenStream);
      FDataStream := Result;
    finally
      if ListenStream <> nil then
        ListenStream.Free;
    end;
  end;
  if Copy(Resp, 1, 3) = '150' then
    SizeKnown := FtpParse150(Resp, ASize);
end;

function TFTPClient.NTransferCmd(const Cmd: string;
  const Rest: string; HasRest: Boolean;
  out ASize: Int64; out SizeKnown: Boolean): TStream;
begin
  Result := TransferCmdInternal(Cmd, Rest, HasRest,
    ASize, SizeKnown);
end;

function TFTPClient.TransferCmd(const Cmd: string;
  const Rest: string; HasRest: Boolean): TStream;
var
  Sz: Int64;
  Known: Boolean;
begin
  Result := TransferCmdInternal(Cmd, Rest, HasRest, Sz, Known);
end;

function TFTPClient.Login(const User: string = '';
  const Passwd: string = '';
  const Acct: string = ''): string;
var
  U, P, A: string;
  Resp: string;
begin
  U := User;
  P := Passwd;
  A := Acct;
  if U = '' then
    U := 'anonymous';
  if (U = 'anonymous') and ((P = '') or (P = '-')) then
    P := P + 'anonymous@';
  Resp := SendCmd('USER ' + U);
  if (System.Length(Resp) > 0) and (Resp[1] = '3') then
    Resp := SendCmd('PASS ' + P);
  if (System.Length(Resp) > 0) and (Resp[1] = '3') then
    Resp := SendCmd('ACCT ' + A);
  if (System.Length(Resp) = 0) or (Resp[1] <> '2') then
    raise EFtpErrorReply.Create(Resp);
  Result := Resp;
end;

function TFTPClient.RetrBinary(const Cmd: string;
  Callback: TFTPDataCallback;
  BlockSize: Integer = 8192;
  const Rest: string = '';
  HasRest: Boolean = False): string;
var
  Conn: TStream;
  Sz: Int64;
  Known: Boolean;
  Buf: TByteArray;
  N: Integer;
begin
  VoidCmd('TYPE I');
  Conn := TransferCmdInternal(Cmd, Rest, HasRest, Sz, Known);
  try
    SetLength(Buf, BlockSize);
    while True do
    begin
      N := Conn.Read(Buf[0], BlockSize);
      if N <= 0 then
        Break;
      SetLength(Buf, N);
      Callback(Buf);
      SetLength(Buf, BlockSize);
    end;
  finally
    CloseDataStream;
  end;
  Result := VoidResp;
end;

type
  TCollectData = class
  public
    Data: TByteArray;
    procedure OnData(const D: TByteArray);
  end;

procedure TCollectData.OnData(const D: TByteArray);
begin
  SetLength(Data, System.Length(Data) + System.Length(D));
  if System.Length(D) > 0 then
    Move(D[0], Data[System.Length(Data) -
      System.Length(D)], System.Length(D));
end;

function TFTPClient.RetrBinaryAll(const Cmd: string;
  BlockSize: Integer = 8192;
  const Rest: string = '';
  HasRest: Boolean = False): TByteArray;
var
  C: TCollectData;
begin
  C := TCollectData.Create;
  try
    RetrBinary(Cmd, @C.OnData, BlockSize, Rest, HasRest);
    Result := C.Data;
  finally
    C.Free;
  end;
end;

type
  TCollectLines = class
  public
    Lines: TStringArray;
    procedure OnLine(const L: string);
  end;

procedure TCollectLines.OnLine(const L: string);
begin
  SetLength(Lines, System.Length(Lines) + 1);
  Lines[High(Lines)] := L;
end;

function TFTPClient.RetrLines(const Cmd: string;
  Callback: TFTPLineCallback): string;
var
  Conn: TStream;
  Sz: Int64;
  Known: Boolean;
  Reader: TFTPClient;
  Line: string;
  RawBytes: TByteArray;
  SavedStream: TStream;
  SavedBuf: TByteArray;
  SavedHead: Integer;
  SavedEof: Boolean;
begin
  SendCmd('TYPE A');
  Conn := TransferCmdInternal(Cmd, '', False, Sz, Known);
  { read lines from the data stream with a temporary reader
    sharing this client's buffering fields swapped out }
  SavedStream := FStream;
  SavedBuf := FBuf;
  SavedHead := FHead;
  SavedEof := FEof;
  FStream := Conn;
  FBuf := nil;
  FHead := 0;
  FEof := False;
  try
    while True do
    begin
      Line := ReadRawLine(FTP_MAXLINE + 1);
      if System.Length(Line) > FTP_MAXLINE then
        raise EFtpError.Create(Format(
          'got more than %d bytes', [FTP_MAXLINE]));
      if FDebugging > 2 then
        WriteLn('*retr* ', PythonReprStr(Line));
      if Line = '' then
        Break;
      RawBytes := StrToBytesF(Line);
      Line := CodecDecodeBytes(RawBytes, FEncoding);
      if (System.Length(Line) >= 2) and
        (Copy(Line, System.Length(Line) - 1, 2) = #13#10) then
        SetLength(Line, System.Length(Line) - 2)
      else if (System.Length(Line) >= 1) and
        (Line[System.Length(Line)] = #10) then
        SetLength(Line, System.Length(Line) - 1);
      Callback(Line);
    end;
  finally
    FStream := SavedStream;
    FBuf := SavedBuf;
    FHead := SavedHead;
    FEof := SavedEof;
    CloseDataStream;
  end;
  Result := VoidResp;
end;

function TFTPClient.StorBinary(const Cmd: string;
  const Data: TByteArray;
  Callback: TFTPDataCallback = nil;
  BlockSize: Integer = 8192;
  const Rest: string = '';
  HasRest: Boolean = False): string;
var
  Conn: TStream;
  Sz: Int64;
  Known: Boolean;
  Off, N: Integer;
  Block: TByteArray;
  HasCb: Boolean;
begin
  VoidCmd('TYPE I');
  Conn := TransferCmdInternal(Cmd, Rest, HasRest, Sz, Known);
  HasCb := TMethod(Callback).Code <> nil;
  try
    Off := 0;
    while Off < System.Length(Data) do
    begin
      N := BlockSize;
      if Off + N > System.Length(Data) then
        N := System.Length(Data) - Off;
      SetLength(Block, N);
      Move(Data[Off], Block[0], N);
      Conn.Write(Block[0], N);
      if HasCb then
        Callback(Block);
      Inc(Off, N);
    end;
  finally
    CloseDataStream;
  end;
  Result := VoidResp;
end;

function TFTPClient.StorLines(const Cmd: string;
  const Lines: TStringArray;
  Callback: TFTPLineCallback = nil): string;
var
  Conn: TStream;
  Sz: Int64;
  Known: Boolean;
  I: Integer;
  Buf: string;
  Data: TByteArray;
  HasCb: Boolean;
begin
  SendCmd('TYPE A');
  Conn := TransferCmdInternal(Cmd, '', False, Sz, Known);
  HasCb := TMethod(Callback).Code <> nil;
  try
    for I := 0 to High(Lines) do
    begin
      Buf := Lines[I];
      if (System.Length(Buf) < 2) or
        (Copy(Buf, System.Length(Buf) - 1, 2) <> #13#10) then
      begin
        if (System.Length(Buf) > 0) and
          (Buf[System.Length(Buf)] in [#13, #10]) then
          SetLength(Buf, System.Length(Buf) - 1);
        Buf := Buf + #13#10;
      end;
      Data := CodecEncodeText(Buf, FEncoding);
      Conn.Write(Data[0], System.Length(Data));
      if HasCb then
        Callback(Buf);
    end;
  finally
    CloseDataStream;
  end;
  Result := VoidResp;
end;

function TFTPClient.Acct(const Password: string): string;
begin
  Result := VoidCmd('ACCT ' + Password);
end;

function TFTPClient.Nlst(const Args: TStringArray): TStringArray;
var
  Cmd: string;
  C: TCollectLines;
  I: Integer;
begin
  Cmd := 'NLST';
  for I := 0 to High(Args) do
    Cmd := Cmd + ' ' + Args[I];
  C := TCollectLines.Create;
  try
    RetrLines(Cmd, @C.OnLine);
    Result := C.Lines;
  finally
    C.Free;
  end;
end;

function TFTPClient.Dir(const Args: TStringArray;
  Callback: TFTPLineCallback = nil): string;
var
  Cmd: string;
  I: Integer;
  HasCb: Boolean;
  C: TCollectLines;
begin
  Cmd := 'LIST';
  for I := 0 to High(Args) do
    if Args[I] <> '' then
      Cmd := Cmd + ' ' + Args[I];
  HasCb := TMethod(Callback).Code <> nil;
  if HasCb then
    Result := RetrLines(Cmd, Callback)
  else
  begin
    { CPython default callback is print_line }
    C := TCollectLines.Create;
    try
      Result := RetrLines(Cmd, @C.OnLine);
      for I := 0 to High(C.Lines) do
        WriteLn(C.Lines[I]);
    finally
      C.Free;
    end;
  end;
end;

function TFTPClient.Mlsd(const Path: string = '';
  const Facts: TStringArray = nil): TFTPMlsdArray;
var
  Cmd, Line, FactsFound, Name, Rest, K, V: string;
  C: TCollectLines;
  I, J, P: Integer;
  Entry: TFTPMlsdEntry;
begin
  Result := nil;
  if System.Length(Facts) > 0 then
  begin
    Cmd := '';
    for I := 0 to High(Facts) do
    begin
      if I > 0 then
        Cmd := Cmd + ';';
      Cmd := Cmd + Facts[I];
    end;
    SendCmd('OPTS MLST ' + Cmd + ';');
  end;
  if Path <> '' then
    Cmd := 'MLSD ' + Path
  else
    Cmd := 'MLSD';
  C := TCollectLines.Create;
  try
    RetrLines(Cmd, @C.OnLine);
    SetLength(Result, System.Length(C.Lines));
    for I := 0 to High(C.Lines) do
    begin
      Line := C.Lines[I];
      P := Pos(' ', Line);
      if P < 1 then
      begin
        FactsFound := Line;
        Name := '';
      end
      else
      begin
        FactsFound := Copy(Line, 1, P - 1);
        Name := Copy(Line, P + 1, System.Length(Line) - P);
      end;
      Rest := FactsFound;
      Entry.Name := Name;
      Entry.FactKeys := nil;
      Entry.FactValues := nil;
      { facts_found[:-1].split(';') — last char dropped }
      if System.Length(Rest) > 0 then
        SetLength(Rest, System.Length(Rest) - 1);
      J := 1;
      while J <= System.Length(Rest) + 1 do
      begin
        K := '';
        while (J <= System.Length(Rest)) and
          (Rest[J] <> ';') and (Rest[J] <> '=') do
        begin
          K := K + Rest[J];
          Inc(J);
        end;
        V := '';
        if (J <= System.Length(Rest)) and (Rest[J] = '=') then
        begin
          Inc(J);
          while (J <= System.Length(Rest)) and
            (Rest[J] <> ';') do
          begin
            V := V + Rest[J];
            Inc(J);
          end;
        end;
        if J <= System.Length(Rest) then
          Inc(J);
        SetLength(Entry.FactKeys,
          System.Length(Entry.FactKeys) + 1);
        SetLength(Entry.FactValues,
          System.Length(Entry.FactValues) + 1);
        Entry.FactKeys[High(Entry.FactKeys)] :=
          LowerAsciiF(K);
        Entry.FactValues[High(Entry.FactValues)] := V;
        if Rest = '' then
          Break;
      end;
      Result[I] := Entry;
    end;
  finally
    C.Free;
  end;
end;

function TFTPClient.Rename(const FromName,
  ToName: string): string;
var
  Resp: string;
begin
  Resp := SendCmd('RNFR ' + FromName);
  if (System.Length(Resp) = 0) or (Resp[1] <> '3') then
    raise EFtpErrorReply.Create(Resp);
  Result := VoidCmd('RNTO ' + ToName);
end;

function TFTPClient.Delete(const Filename: string): string;
var
  Resp: string;
begin
  Resp := SendCmd('DELE ' + Filename);
  if (Copy(Resp, 1, 3) = '250') or
    (Copy(Resp, 1, 3) = '200') then
    Result := Resp
  else
    raise EFtpErrorReply.Create(Resp);
end;

function TFTPClient.Cwd(const Dirname: string): string;
var
  D: string;
begin
  D := Dirname;
  if D = '..' then
  begin
    try
      Result := VoidCmd('CDUP');
      Exit;
    except
      on E: EFtpErrorPerm do
      begin
        if Copy(E.Message, 1, 3) <> '500' then
          raise;
      end;
    end;
  end
  else if D = '' then
    D := '.';
  Result := VoidCmd('CWD ' + D);
end;

function TFTPClient.Size(const Filename: string;
  out ASize: Int64): Boolean;
var
  Resp: string;
  V: Int64;
begin
  Result := False;
  ASize := 0;
  Resp := SendCmd('SIZE ' + Filename);
  if Copy(Resp, 1, 3) = '213' then
  begin
    if ParseDecInt(TrimWsF(Copy(Resp, 4, System.Length(Resp) - 3)), V) then
    begin
      ASize := V;
      Result := True;
    end;
  end;
end;

function TFTPClient.Mkd(const Dirname: string): string;
var
  Resp: string;
begin
  Resp := VoidCmd('MKD ' + Dirname);
  if Copy(Resp, 1, 3) <> '257' then
    Exit('');
  Result := FtpParse257(Resp);
end;

function TFTPClient.Rmd(const Dirname: string): string;
begin
  Result := VoidCmd('RMD ' + Dirname);
end;

function TFTPClient.Pwd: string;
var
  Resp: string;
begin
  Resp := VoidCmd('PWD');
  if Copy(Resp, 1, 3) <> '257' then
    Exit('');
  Result := FtpParse257(Resp);
end;

function TFTPClient.Quit: string;
begin
  Result := VoidCmd('QUIT');
  Close;
end;

procedure TFTPClient.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  CloseDataStream;
  if FStream <> nil then
  begin
    FStream.Free;
    FStream := nil;
  end;
end;

end.
