unit Poplib;

{ Poplib - Pascal port of CPython 3.12 Lib/poplib.py (POP3
  client) over an injected control TStream: the role of
  CPython's sock.makefile('rb').

  Deviations:
  - No socket creation (connect to a host) and no
    POP3_SSL/STLS (TLS backend): construct over a
    connected stream and call ConnectWelcome to read the
    greeting; stls() raises EPop3ErrorProto('-ERR TLS
    support missing'), mirroring a CPython build without
    ssl.
  - list()/uidl() split into ListAll/ListOne and
    UidlAll/UidlOne forms (Pascal has no optional-arg
    overloading by return shape).
  - close() frees the stream without CPython's socket
    shutdown sequence.
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EPop3ErrorProto = class(Exception);

const
  POP3_PORT = 110;
  POP3_SSL_PORT = 995;
  Pop3MaxLine = 2048;

type
  TPop3LongResult = record
    Resp: string;
    Lines: TStringArray;
    Octets: Integer;
  end;

  TPop3Caps = record
    Keys: TStringArray;
    Values: array of TStringArray;
  end;

  TPOP3Client = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FEof: Boolean;
    FWelcome: string;
    FDebugging: Integer;
    FEncoding: string;
    FClosed: Boolean;
    function FillOnce: Boolean;
    function ReadRawLineBytes(MaxLen: Integer;
      out Octets: Integer): string;
    procedure WriteAll(const Data: TByteArray);
    procedure PutLineBytes(const Line: TByteArray);
    procedure PutCmdLine(const Line: string);
    function GetLineBytes(out Octets: Integer): string;
    function GetResp: string;
    function GetLongResp: TPop3LongResult;
    function ShortCmd(const Line: string): string;
    function LongCmd(const Line: string): TPop3LongResult;
  public
    constructor Create(Stream: TStream;
      const Encoding: string = 'utf-8');
    destructor Destroy; override;
    property Welcome: string read FWelcome;
    property EncodingName: string read FEncoding write FEncoding;
    function ConnectWelcome: string;
    function GetWelcome: string;
    procedure SetDebuglevel(Level: Integer);
    function User(const AUser: string): string;
    function Pass_(const Pswd: string): string;
    function Stat(out NumMessages: Integer;
      out SizeMessages: Int64): Boolean;
    function ListAll: TPop3LongResult;
    function ListOne(const Which: string): string;
    function Retr(const Which: string): TPop3LongResult;
    function Dele(const Which: string): string;
    function Noop: string;
    function Rset: string;
    function Quit: string;
    procedure Close;
    function Rpop(const AUser: string): string;
    function Apop(const AUser, Password: string): string;
    function Top(const Which: string;
      Howmuch: Integer): TPop3LongResult;
    function UidlAll: TPop3LongResult;
    function UidlOne(const Which: string): string;
    function Utf8: string;
    function Capa: TPop3Caps;
    function Stls: string;
  end;

implementation

uses
  Codecs, HashLib, StringX;

function BytesReprForDebug(const B: TByteArray): string; forward;

function StrToBytesP(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesReprP(const B: string): string;
var
  I, V: Integer;
  Q: Char;
  HasSq, HasDq: Boolean;
begin
  HasSq := False;
  HasDq := False;
  for I := 1 to System.Length(B) do
  begin
    if B[I] = Chr(39) then
      HasSq := True;
    if B[I] = '"' then
      HasDq := True;
  end;
  if HasSq and (not HasDq) then
    Q := '"'
  else
    Q := Chr(39);
  Result := 'b' + Q;
  for I := 1 to System.Length(B) do
  begin
    V := Byte(B[I]);
    if V = Byte(Q) then
      Result := Result + '\' + Q
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + '\x' +
        '0123456789abcdef'[(V shr 4) + 1] +
        '0123456789abcdef'[(V and 15) + 1];
  end;
  Result := Result + Q;
end;

function BytesToStrP(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

constructor TPOP3Client.Create(Stream: TStream;
  const Encoding: string = 'utf-8');
begin
  inherited Create;
  FStream := Stream;
  FBuf := nil;
  FHead := 0;
  FEof := False;
  FWelcome := '';
  FDebugging := 0;
  FEncoding := Encoding;
  FClosed := False;
end;

destructor TPOP3Client.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TPOP3Client.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

function TPOP3Client.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N, AvailNow: Integer;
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

function TPOP3Client.ReadRawLineBytes(MaxLen: Integer;
  out Octets: Integer): string;
var
  Out: TByteArray;
  AvailNow, Take, I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := '';
  Octets := 0;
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
  Octets := System.Length(Out);
  Result := BytesToStrP(Out);
end;

procedure TPOP3Client.WriteAll(const Data: TByteArray);
begin
  if System.Length(Data) > 0 then
    FStream.Write(Data[0], System.Length(Data));
end;

procedure TPOP3Client.PutLineBytes(const Line: TByteArray);
var
  Full: TByteArray;
begin
  if FDebugging > 1 then
  begin
    WriteLn('*put* ', BytesReprForDebug(Line));
    Flush(Output);
  end;
  SetLength(Full, System.Length(Line) + 2);
  if System.Length(Line) > 0 then
    Move(Line[0], Full[0], System.Length(Line));
  Full[System.Length(Full) - 2] := 13;
  Full[System.Length(Full) - 1] := 10;
  WriteAll(Full);
end;

procedure TPOP3Client.PutCmdLine(const Line: string);
var
  Data: TByteArray;
begin
  if FDebugging <> 0 then
  begin
    WriteLn('*cmd* ', PythonReprStr(Line));
    Flush(Output);
  end;
  Data := CodecEncodeText(Line, FEncoding);
  PutLineBytes(Data);
end;

function TPOP3Client.GetLineBytes(out Octets: Integer): string;
var
  Line: string;
begin
  Line := ReadRawLineBytes(Pop3MaxLine + 1, Octets);
  if System.Length(Line) > Pop3MaxLine then
    raise EPop3ErrorProto.Create('line too long');
  if FDebugging > 1 then
  begin
    WriteLn('*get* ', BytesReprForDebug(StrToBytesP(Line)));
    Flush(Output);
  end;
  if Line = '' then
    raise EPop3ErrorProto.Create('-ERR EOF');
  if (System.Length(Line) >= 2) and
    (Copy(Line, System.Length(Line) - 1, 2) = #13#10) then
    Result := Copy(Line, 1, System.Length(Line) - 2)
  else if Line[1] = #13 then
    Result := Copy(Line, 2, System.Length(Line) - 2)
  else
    Result := Copy(Line, 1, System.Length(Line) - 1);
end;

function BytesReprForDebug(const B: TByteArray): string;
var
  S: string;
begin
  S := BytesToStrP(B);
  Result := PythonReprStr(S);
end;

function TPOP3Client.GetResp: string;
var
  O: Integer;
begin
  Result := GetLineBytes(O);
  if FDebugging > 1 then
  begin
    WriteLn('*resp* ', PythonReprStr(Result));
    Flush(Output);
  end;
  if (System.Length(Result) = 0) or (Result[1] <> '+') then
    raise EPop3ErrorProto.Create(BytesReprP(Result));
end;

function TPOP3Client.GetLongResp: TPop3LongResult;
var
  Line: string;
  O: Integer;
begin
  Result.Resp := GetResp;
  Result.Lines := nil;
  Result.Octets := 0;
  while True do
  begin
    Line := GetLineBytes(O);
    if Line = '.' then
      Break;
    if (System.Length(Line) >= 2) and
      (Copy(Line, 1, 2) = '..') then
    begin
      Dec(O);
      Line := Copy(Line, 2, System.Length(Line) - 1);
    end;
    Inc(Result.Octets, O);
    SetLength(Result.Lines, System.Length(Result.Lines) + 1);
    Result.Lines[High(Result.Lines)] := Line;
  end;
end;

function TPOP3Client.ShortCmd(const Line: string): string;
begin
  PutCmdLine(Line);
  Result := GetResp;
end;

function TPOP3Client.LongCmd(const Line: string): TPop3LongResult;
begin
  PutCmdLine(Line);
  Result := GetLongResp;
end;

function TPOP3Client.ConnectWelcome: string;
begin
  FWelcome := GetResp;
  Result := FWelcome;
end;

function TPOP3Client.GetWelcome: string;
begin
  Result := FWelcome;
end;

function TPOP3Client.User(const AUser: string): string;
begin
  Result := ShortCmd('USER ' + AUser);
end;

function TPOP3Client.Pass_(const Pswd: string): string;
begin
  Result := ShortCmd('PASS ' + Pswd);
end;

function SplitWsPop(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] in [' ', #9]) then
    begin
      if Cur <> '' then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else
      Cur := Cur + S[I];
  end;
end;

function ParsePopInt(const S: string;
  out V: Int64): Boolean;
var
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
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
    Inc(I);
  end;
  if I > System.Length(S) then
    Exit;
  Acc := 0;
  while I <= System.Length(S) do
  begin
    if (S[I] < '0') or (S[I] > '9') then
      Exit;
    Acc := Acc * 10 + UInt64(Ord(S[I]) - 48);
    Inc(I);
  end;
  if Neg then
    V := -Int64(Acc)
  else
    V := Int64(Acc);
  Result := True;
end;

function TPOP3Client.Stat(out NumMessages: Integer;
  out SizeMessages: Int64): Boolean;
var
  Retval: string;
  Rets: TStringArray;
  NM, SM: Int64;
begin
  Result := False;
  NumMessages := 0;
  SizeMessages := 0;
  Retval := ShortCmd('STAT');
  Rets := SplitWsPop(Retval);
  if FDebugging <> 0 then
  begin
    WriteLn('*stat* ', PythonReprStr(Retval));
    Flush(Output);
  end;
  if System.Length(Rets) < 3 then
    raise EPop3ErrorProto.Create(
      'Invalid STAT response format');
  if not (ParsePopInt(Rets[1], NM) and
    ParsePopInt(Rets[2], SM)) then
    raise EPop3ErrorProto.Create(
      'Invalid STAT response data: non-numeric values');
  NumMessages := Integer(NM);
  SizeMessages := SM;
  Result := True;
end;

function TPOP3Client.ListAll: TPop3LongResult;
begin
  Result := LongCmd('LIST');
end;

function TPOP3Client.ListOne(const Which: string): string;
begin
  Result := ShortCmd('LIST ' + Which);
end;

function TPOP3Client.Retr(const Which: string): TPop3LongResult;
begin
  Result := LongCmd('RETR ' + Which);
end;

function TPOP3Client.Dele(const Which: string): string;
begin
  Result := ShortCmd('DELE ' + Which);
end;

function TPOP3Client.Noop: string;
begin
  Result := ShortCmd('NOOP');
end;

function TPOP3Client.Rset: string;
begin
  Result := ShortCmd('RSET');
end;

function TPOP3Client.Quit: string;
begin
  Result := ShortCmd('QUIT');
  Close;
end;

procedure TPOP3Client.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FStream <> nil then
  begin
    FStream.Free;
    FStream := nil;
  end;
  FBuf := nil;
  FHead := 0;
end;

function TPOP3Client.Rpop(const AUser: string): string;
begin
  Result := ShortCmd('RPOP ' + AUser);
end;

function TPOP3Client.Apop(const AUser,
  Password: string): string;
var
  W, Secret, DigestIn: string;
  Lt, Gt, I: Integer;
  Group: string;
  DigestBytes: TByteArray;
  St: THashState;
  HexStr: string;
  H: string = '0123456789abcdef';
begin
  W := FWelcome;
  Group := '';
  if (System.Length(W) >= 4) and
    (Copy(W, 1, 3) = '+OK') then
  begin
    Lt := Pos('<', Copy(W, 5, System.Length(W) - 4)) + 4;
    if Lt >= 5 then
    begin
      Gt := 0;
      for I := System.Length(W) downto Lt do
        if W[I] = '>' then
        begin
          Gt := I;
          Break;
        end;
      if Gt > Lt then
        Group := Copy(W, Lt, Gt - Lt + 1);
    end;
  end;
  if Group = '' then
    raise EPop3ErrorProto.Create(
      '-ERR APOP not supported by server');
  Secret := Password;
  DigestIn := Group + Secret;
  St := Md5(StrToBytesP(DigestIn));
  DigestBytes := St.Digest;
  HexStr := '';
  for I := 0 to High(DigestBytes) do
    HexStr := HexStr + H[(DigestBytes[I] shr 4) + 1] +
      H[(DigestBytes[I] and 15) + 1];
  Result := ShortCmd('APOP ' + AUser + ' ' + HexStr);
end;

function TPOP3Client.Top(const Which: string;
  Howmuch: Integer): TPop3LongResult;
begin
  Result := LongCmd(Format('TOP %s %d', [Which, Howmuch]));
end;

function TPOP3Client.UidlAll: TPop3LongResult;
begin
  Result := LongCmd('UIDL');
end;

function TPOP3Client.UidlOne(const Which: string): string;
begin
  Result := ShortCmd('UIDL ' + Which);
end;

function TPOP3Client.Utf8: string;
begin
  Result := ShortCmd('UTF8');
end;

function TPOP3Client.Capa: TPop3Caps;
var
  R: TPop3LongResult;
  I, J: Integer;
  Toks: TStringArray;
begin
  Result.Keys := nil;
  Result.Values := nil;
  try
    R := LongCmd('CAPA');
  except
    on E: EPop3ErrorProto do
      raise EPop3ErrorProto.Create(
        '-ERR CAPA not supported by server');
  end;
  for I := 0 to High(R.Lines) do
  begin
    Toks := SplitWsPop(
      CodecDecodeBytes(StrToBytesP(R.Lines[I]), 'ascii'));
    if System.Length(Toks) = 0 then
      Continue;
    SetLength(Result.Keys, System.Length(Result.Keys) + 1);
    SetLength(Result.Values, System.Length(Result.Values) + 1);
    Result.Keys[High(Result.Keys)] := Toks[0];
    if System.Length(Toks) > 1 then
    begin
      SetLength(Result.Values[High(Result.Values)],
        System.Length(Toks) - 1);
      for J := 1 to System.Length(Toks) - 1 do
        Result.Values[High(Result.Values)][J - 1] := Toks[J];
    end
    else
      Result.Values[High(Result.Values)] := nil;
  end;
end;

function TPOP3Client.Stls: string;
begin
  Result := '';
  raise EPop3ErrorProto.Create(
    '-ERR TLS support missing');
end;

end.
